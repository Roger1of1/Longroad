import ActionEngine
import AgeEngine
import AppCore
import Foundation
import Ingestion
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The scene Home's three sample days (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2, 3.12 and 3.13): each is one coherent
/// story. What a tap on the hill, the sky, the person or a card would read is checked against the others and against the rules a
/// real day follows (the tier from the 7-night mean, the place on the road from the steps, the figure's age from the night, body
/// age from the formula), so a value changed in one place cannot leave the day contradicting itself. The models read the day as Home
/// does; the calendar is UTC, the language English.
@Suite("The scene Home's three sample days")
@MainActor
struct ExampleSampleDayTests {

    /// What a day has to say, in the words of the plan's table.
    struct Story: Sendable {
        let day: SampleDay
        let tier: StatusTier
        let band: SlopeReadout.BandWord
        /// Mornings in a row, today included, that the 7-night mean has been there.
        let mornings: Int
        /// How far the 7 nights stand from his usual, in whole per cent: the number under the hill's answer.
        let percentOffUsual: Int
        let sky: Weather
        /// The next changes of the sky, with the clock they come at.
        let next: [(weather: Weather, clock: [Int])]
        let energy: SpiritBand
        let age: FigureAgeLevel
        let reason: DailyFigureAge.Reason
        let week: [FigureAgeLevel]
        let asleepMinutes: Double
        let steps: Double
        let stepsByBedtime: Double
        let sentence: (action: ActionID, parameters: ActionParameters, variant: Int)
        let posture: Posture
    }

    static let stories: [Story] = [
        Story(
            day: .rested, tier: .go, band: .above, mornings: 4, percentOffUsual: 9, sky: .clear, next: [(.cloudy, [14, 45]), (.rain, [20, 30])],
            energy: .high, age: .child, reason: .sleepLength, week: [.middle, .middle, .old, .middle, .middle, .child, .child],
            asleepMinutes: 500, steps: 3_240, stepsByBedtime: 5_800,
            sentence: (.walk, ActionParameters(walkMinutes: 25), 1), posture: .walking
        ),
        Story(
            day: .usual, tier: .steady, band: .within, mornings: 14, percentOffUsual: 0, sky: .cloudy, next: [(.clear, [11, 30]), (.rain, [20, 30])],
            energy: .steady, age: .middle, reason: .usual, week: [.middle, .child, .middle, .old, .middle, .middle, .middle],
            asleepMinutes: 450, steps: 2_610, stepsByBedtime: 5_800,
            sentence: (.walk, ActionParameters(walkMinutes: 25), 1), posture: .walking
        ),
        Story(
            day: .wornOut, tier: .recover, band: .below, mornings: 7, percentOffUsual: -21, sky: .rain, next: [(.cloudy, [12, 15])],
            energy: .low, age: .old, reason: .sleepLength, week: [.middle, .middle, .child, .middle, .middle, .old, .old],
            asleepMinutes: 350, steps: 1_180, stepsByBedtime: 5_000,
            sentence: (.easyDay, .none, 0), posture: .resting
        ),
    ]

    /// `story`'s day with Home's two models over it, read as Home, the detail pages and the last seven days read it.
    static func load(_ story: Story) async throws -> (home: ExampleHome, drawn: SceneSnapshot, readouts: HomeReadoutsModel) {
        let domain = try ExampleHomeTests.Domain()
        defer { domain.remove() }
        let home = try ExampleHomeTests.strictHome(.sample(story.day), domain: domain)
        let (scene, readouts) = try await ExampleHomeTests.loadEverything(home)
        await readouts.loadWeek()
        #expect(scene.hasSettledSnapshot, "\(story.day): the sample is a settled picture")
        return (home, try #require(scene.drawnSnapshot), readouts)
    }

    static func clock(_ date: Date) throws -> [Int] {
        let calendar = try ExampleHomeTests.calendar()
        return [calendar.component(.hour, from: date), calendar.component(.minute, from: date)]
    }

    @Test("The three stories are the sample's three days, in the order of its choices, with three hills, three skies and three ages")
    func coversEveryDay() {
        #expect(Self.stories.map(\.day) == SampleDay.allCases)
        #expect(Set(Self.stories.map(\.tier)).count == 3 && Set(Self.stories.map(\.sky)).count == 3)
        #expect(Set(Self.stories.map(\.age)).count == 3 && Set(Self.stories.map(\.energy)).count == 3)
    }

    @Test("The hill is a week of nights: every morning's level follows that morning's 7-night mean, for as many mornings as the day says")
    func hill() async throws {
        for story in Self.stories {
            let (home, drawn, readouts) = try await Self.load(story)
            guard case .reading(let slope)? = readouts.slope(drawn: drawn, firstRun: false, hrv: readouts.series(.hrv)) else {
                Issue.record("\(story.day): the hill has a reading")
                continue
            }
            #expect(slope.tier == story.tier && slope.slope == SlopeTier(tier: story.tier), "\(story.day)")
            #expect(drawn.base.slopeTier == slope.slope, "\(story.day): the picture's hill is the reading's")
            #expect(slope.bandWord == story.band, "\(story.day)")
            var words: [SlopeReadout.BandWord] = []
            for report in home.sample.reports {
                let readiness = try #require(report.readiness)
                let mean = try #require(readiness.rolling7LnRMSSD)
                let band = try #require(readiness.band)
                let word: SlopeReadout.BandWord = mean > band.upperBound ? .above : mean < band.lowerBound ? .below : .within
                let fits: Bool = switch word {
                case .above: readiness.displayTier == .go
                case .within: readiness.displayTier == .steady
                case .below: readiness.displayTier == .care || readiness.displayTier == .recover
                }
                #expect(fits, "\(story.day) \(report.day): \(readiness.displayTier) with the mean \(word) the usual range")
                words.append(word)
            }
            #expect(words.reversed().prefix { $0 == story.band }.count == story.mornings, "\(story.day): \(words)")
            // By the one rule every surface prints the number with, so the sample cannot say another one than its own pages.
            let today = try #require(home.sample.reports.last?.readiness)
            #expect(today.percentOffUsual() == story.percentOffUsual, "\(story.day): \(today.shareOffUsual() ?? .nan)")
        }
    }

    @Test("The sky is the energy, now and later: the sky's sentence names these times")
    func sky() async throws {
        for story in Self.stories {
            let (home, drawn, readouts) = try await Self.load(story)
            guard case .forecast(let weather)? = readouts.weather(drawn: drawn, at: home.now),
                  case .reading(let energy)? = readouts.energy(drawn: drawn, at: home.now) else {
                Issue.record("\(story.day): the sky and the energy have a reading")
                continue
            }
            #expect(weather.current == story.sky && drawn.base.weather == story.sky, "\(story.day)")
            #expect(energy.band == story.energy, "\(story.day): \(energy.band)")
            #expect(weather.next.map(\.weather) == story.next.map(\.weather), "\(story.day)")
            #expect(try weather.next.map { try Self.clock($0.start) } == story.next.map(\.clock), "\(story.day)")
        }
    }

    @Test("The person has the age of the night: the reason in the record, in the picture and in the words is one, and today's head is the one drawn")
    func person() async throws {
        for story in Self.stories {
            let (home, drawn, readouts) = try await Self.load(story)
            guard case .reading(let age)? = readouts.figureAge(drawn: drawn), let page = readouts.figureAgePage(drawn: drawn) else {
                Issue.record("\(story.day): he has an age")
                continue
            }
            #expect(age.level == story.age && age.shownReason == story.reason, "\(story.day)")
            #expect(drawn.base.figureAge == story.age && drawn.base.figureAgeCause == story.reason.cause, "\(story.day)")
            #expect(page.week.map(\.level) == story.week, "\(story.day)")
            #expect(page.week.last?.isToday == true && page.week.last?.level == drawn.base.figureAge, "\(story.day): today's head")
            #expect(drawn.base.posture == story.posture, "\(story.day)")
            // Each of the seven heads is what that night's sleep would make of him, column by column of the last seven days.
            let week = try #require(readouts.notebookWeek)
            let sleep = try #require(week.sleep)
            let usual = try #require(sleep.usual)
            #expect(week.people(page.week).map(\.level) == story.week, "\(story.day): the heads stand over their own nights")
            let nights: [Double] = sleep.values.compactMap { $0 }
            #expect(nights.count == story.week.count, "\(story.day): every night of the week is on record")
            for (level, hours) in zip(story.week, nights) {
                let fits: Bool = switch level {
                case .child: hours >= usual + 0.7
                case .middle: abs(hours - usual) <= 0.5 + 1e-9
                case .old: hours <= usual - 1
                }
                #expect(fits, "\(story.day): \(level) after \(hours) h")
            }
            #expect(home.sample.figureAgeRecords.allSatisfy { $0.level != .child || $0.reason == .sleepLength }, "\(story.day)")
        }
    }

    @Test("Last night's hours are the same wherever they are read, against the person's usual 7 h 36 min")
    func night() async throws {
        for story in Self.stories {
            let (_, drawn, readouts) = try await Self.load(story)
            let hours = try #require(readouts.sleptHours(drawn: drawn))
            #expect(abs(hours * 60 - story.asleepMinutes) < 1e-6, "\(story.day): \(hours)")
            let sleep = try #require(readouts.notebookWeek?.sleep)
            #expect(sleep.values.last == hours && sleep.usual == 7.6, "\(story.day)")
            let report = try #require(readouts.todayReport(drawn: drawn))
            #expect(try #require(report.coverage.inBedHours) > hours, "\(story.day): in bed longer than asleep")
        }
    }

    @Test("His place on the road follows from the steps, as on a real day; by bedtime about the number the plan gives")
    func steps() async throws {
        for story in Self.stories {
            let (_, drawn, readouts) = try await Self.load(story)
            let today = try #require(readouts.todayDetail)
            #expect(today.stepsNow == story.steps, "\(story.day)")
            let projected = try #require(today.projectedSteps)
            #expect((projected / 100).rounded() * 100 == story.stepsByBedtime, "\(story.day): \(projected)")
            let asleep = try #require(readouts.sleptHours(drawn: drawn))
            let ladder = try SceneInputsBuilder.referenceLadder(totalSleepTime: asleep * 3_600)
            #expect(drawn.base.position == PositionMapper.position(ladder: ladder, steps: story.steps), "\(story.day)")
            let ahead = try #require(drawn.base.projectedPosition)
            #expect(abs(ahead - PositionMapper.position(ladder: ladder, steps: projected)) < 1e-9, "\(story.day)")
            let week = try #require(readouts.notebookWeek?.steps)
            #expect(week.values.last == story.steps && week.usual == 5_800, "\(story.day): the week's last column is today")
        }
    }

    /// The day's own number leaves the walk out: until later on 25 December 2026 both days headed for 8,300 by themselves, and the walk's
    /// line named the same 8,300.
    @Test("The walk is as long as his typical day makes it (goal 8,000); the day heads for that same number, and with the walk for 8,300")
    func walk() async throws {
        let calendar = try ExampleHomeTests.calendar()
        for story in Self.stories {
            let (home, _, _) = try await Self.load(story)
            // The rule Home and the widget say these steps with (`TypicalSteps`): the median of the four weeks before today.
            let today = LocalDay(date: home.now, calendar: calendar)
            let typical = try #require(TypicalSteps.of(home.sample.series[.steps], today: today))
            #expect(typical == 5_800, "\(story.day)")
            guard story.sentence.action == .walk else { continue }
            let minutes = try #require(story.sentence.parameters.walkMinutes)
            let steps = TypicalSteps.behindWalk(minutes: minutes, typical: typical, ageYears: 40)
            #expect(steps == WalkSteps(typical: 5_800, goal: 8_000), "\(story.day): his steps gave the walk its length")
            #expect(story.stepsByBedtime == typical, "\(story.day): an ordinary day's steps, without the walk")
            #expect(story.stepsByBedtime + 100 * Double(minutes) == 8_300, "\(story.day): what the walk's line says (`partsSay`)")
        }
    }

    @Test("The day's sentence is the action engine's own, and an easy day comes with a hill that asks for one")
    func sentence() async throws {
        for story in Self.stories {
            let (home, _, _) = try await Self.load(story)
            let scene = home.sceneModel()
            await scene.load()
            guard case .subtitle(let line) = scene.chrome else {
                Issue.record("\(story.day): the words are the day's sentence, not \(scene.chrome)")
                continue
            }
            let expected = ActionCopy.render(
                story.sentence.action, parameters: story.sentence.parameters, variant: story.sentence.variant, language: .en
            )
            #expect(line == expected, "\(story.day)")
            #expect((story.sentence.action == .easyDay) == (story.tier == .recover), "\(story.day)")
        }
    }

    /// What each part of the picture says on each day, in the words a person reads (the plan's 3.4, 3.10 b and 3.13 g): the sky, the hill
    /// and the person, each with the fact behind it, and last the fact behind the day's sentence. Until later on 25 December 2026 a
    /// touch on Home said them (D-UI-29); what the pages say first is made of them.
    static let partsSay: [SampleDay: [String]] = [
        .rested: [
            "Clear sky: high energy until about 2:45 PM", "Then medium until about 8:30 PM",
            "Downhill: your body is well rested", "Recovery 9% above your usual, last 7 nights",
            "You slept longer. You may feel like a kid today", "8 h 20 asleep, usually 7 h 36",
            "That brings today to about 8,300 steps",
        ],
        .usual: [
            "Clouds: medium energy until about 11:30 AM", "Then high until about 8:30 PM",
            "Flat road: your body is rested as usual", "Recovery about your usual, last 7 nights",
            "You slept as usual. You're your usual self", "7 h 30 asleep, usually 7 h 36",
            "That brings today to about 8,300 steps",
        ],
        .wornOut: [
            "Rain: low energy until about 12:15 PM", "Then medium for the rest of the day",
            "Steep hill: your body needs a real rest", "Recovery 21% below your usual, last 7 nights",
            "You slept less. You may feel old today", "5 h 50 asleep, usually 7 h 36",
            "Steep hill: your body needs a real rest",
        ],
    ]

    @Test("What the sky, the hill and the person say on each sample day, word for word, from the same readings its pages have: no part of the three waits or has nothing to say")
    func whatEachPartSays() async throws {
        let calendar = try ExampleHomeTests.calendar()
        for story in Self.stories {
            let (home, drawn, readouts) = try await Self.load(story)
            let scene = home.sceneModel()
            await scene.load()
            guard case .subtitle(let sentence) = scene.chrome else {
                Issue.record("\(story.day): the words are the day's sentence, not \(scene.chrome)")
                continue
            }
            let sky = try #require(readouts.weather(drawn: drawn, at: home.now))
            let energy = try #require(readouts.energy(drawn: drawn, at: home.now))
            let slope = try #require(readouts.slope(drawn: drawn, firstRun: false, hrv: nil))
            let age = try #require(readouts.figureAge(drawn: drawn))
            // As Home puts them together (`HomeFrame.answer`, `HomeReadouts.make`).
            let answers: [SceneAnswer] = [
                SceneAnswer.sky(sky, spirit: energy, at: home.now, calendar: calendar),
                SceneAnswer.hill(slope, percent: readouts.recoveryPercent(drawn: drawn)),
                SceneAnswer.you(age, sleep: readouts.sleepAgainstUsual(drawn: drawn)),
            ]
            let steps = try #require(readouts.todayDetail)
            let advice = SceneDayAdvice.make(
                sentence: sentence, action: readouts.todayReport(drawn: drawn)?.action, slope: slope,
                road: RoadReadout.make(parameters: drawn.base, stepsNow: steps.stepsNow, projection: steps.stepsProjection),
                typicalSteps: readouts.typicalSteps, pages: HomeLayout.Entry.allCases
            )
            var lines: [CatalogLine] = answers.flatMap { [$0.sentence, $0.link] }
            lines.append(try #require(advice.fact, "\(story.day): the day's sentence has its reason"))
            let words: [String] = lines.map { CatalogText.shared.words($0, .english) }
            #expect(words == Self.partsSay[story.day], "\(story.day)")
            #expect(answers.allSatisfy { $0.said == nil }, "\(story.day): the sample person has said nothing")
        }
    }

    @Test("Body age is the formula's for the sample person, the same on every sample day and on the classic example")
    func bodyAge() async throws {
        let calendar = try ExampleHomeTests.calendar()
        let domain = try ExampleHomeTests.Domain()
        defer { domain.remove() }
        for day in ExampleHome.Day.allCases {
            let home = try ExampleHomeTests.strictHome(day, domain: domain)
            let (scene, readouts) = try await ExampleHomeTests.loadEverything(home)
            guard case .released(let figures)? = readouts.bodyAge(drawn: scene.drawnSnapshot) else {
                Issue.record("\(day): there is a body age")
                continue
            }
            // Worked out here once more from the measurements: a number typed into the sample would show at the next formula.
            let facts = ExamplePerson.healthFacts
            let profile = try #require(UserProfileBuilder.profile(
                sex: facts.sex, dateOfBirth: facts.dateOfBirth, settings: ProfileSettings(nightSource: .appleWatch),
                menstrualCycleLengthDays: nil, on: home.now, calendar: calendar, nightSource: .appleWatch
            ))
            let delta = BaselineAgeCalculator.center(AgeInputs(profile: profile, metrics: ExamplePerson.measurements))
            #expect(figures.delta == IntegerLag.roundedCandidate(delta), "\(day)")
            #expect(figures.actualAge == 40 && figures.point == 40 + figures.delta, "\(day)")
            let factors: [BodyAgeFigures.Factor] = readouts.bodyAgeFactors
            #expect(factors.contains { $0.effect == .younger }, "\(day): something to be glad about")
            #expect(!factors.contains { $0.metric == .walkingSpeed }, "\(day): walking speed does not count under 50, so it has no row")
        }
    }
}
