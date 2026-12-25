import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// The words in the Home Screen widget's sky (25 December 2026, D-UI-25; `WidgetFacts`): the line at rest, one row per case of
/// section 3.10 (h)'s table, and the answers to a touch. Pure, so it runs on Linux too.
@Suite("The Home Screen widget's words")
struct WidgetFactsTests {

    /// A picture with the readings a row names and nothing else.
    static func picture(
        slope: SlopeTier = .steady, weather: Weather? = .clear, subtitle: String? = nil, advice: DayAdvice? = nil,
        age: FigureAgeLevel? = nil, cause: FigureAgeCause? = nil, sketch: SketchFlags = []
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: 0.4, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: subtitle ?? (advice == nil ? "" : "The day's sentence"), ageLine: "", sceneVersion: SceneEngine.version, figureAge: age,
            figureAgeCause: cause, advice: advice
        )
    }

    private static func words(
        _ picture: SceneParameters, whyFirst: Bool = false, until: Date? = nil, at now: Date = Fixture.at(hour: 10), _ language: CopyLanguage = .en
    ) -> WidgetFacts.Words {
        WidgetFacts.words(picture, saysWhyFirst: whyFirst, energyUntil: until, at: now, calendar: Fixture.calendar, language: language)
    }

    // MARK: - At rest

    /// One case of the table: what the picture says, and the two lines.
    private struct Row {
        let name: String
        let picture: SceneParameters
        var until: Date?
        var now: Date = Fixture.at(hour: 10)
        let en: String
        let zh: String
    }

    private static let walk = DayAdvice.walk(minutes: 25)
    private static let bed = DayAdvice.bedtime(minuteOfDay: 22 * 60 + 45)
    private static let earlier = DayAdvice.earlierNight(minutes: 30)

    private static let table: [Row] = [
        // An easy day: the reading the advice comes from, recovery, where the hill shows it low.
        Row(name: "easy day, low", picture: picture(slope: .care, weather: .rain, advice: .easyDay),
            en: "Low recovery: take it easy", zh: "恢复偏低，今天轻松点"),
        Row(name: "easy day, very low", picture: picture(slope: .recover, weather: .clear, advice: .easyDay),
            en: "Very low recovery: easy day", zh: "恢复很低，今天轻松点"),
        Row(name: "easy day, normal", picture: picture(slope: .steady, weather: .cloudy, advice: .easyDay),
            en: "Take it easy today", zh: "今天轻松点"),
        Row(name: "easy day, good", picture: picture(slope: .go, advice: .easyDay), en: "Take it easy today", zh: "今天轻松点"),
        Row(name: "easy day, no reading", picture: picture(slope: .care, weather: nil, advice: .easyDay, sketch: [.dashedGround, .emptySky]),
            en: "Take it easy today", zh: "今天轻松点"),
        // Low energy: the bedtime answers it; everything else gives way to how long it lasts.
        Row(name: "low, bedtime", picture: picture(weather: .rain, advice: bed), until: Fixture.at(hour: 17.25),
            en: "Low energy: bed by 10:45 PM", zh: "精力偏低，22:45 前睡"),
        Row(name: "low, a walk, ends today", picture: picture(weather: .rain, advice: walk), until: Fixture.at(hour: 17.2),
            en: "Low energy until 5:15 PM", zh: "精力偏低，到 17:15"),
        Row(name: "low, earlier night, ends today", picture: picture(weather: .rain, advice: earlier), until: Fixture.at(hour: 17.2),
            en: "Low energy until 5:15 PM", zh: "精力偏低，到 17:15"),
        Row(name: "low, carry on, all day", picture: picture(weather: .rain, advice: .carryOn), en: "Low energy today", zh: "今天精力偏低"),
        Row(name: "low, cardio, from five", picture: picture(weather: .rain, advice: .outdoorCardio), now: Fixture.at(hour: 17),
            en: "Low energy this evening", zh: "今晚精力偏低"),
        Row(name: "low, before five", picture: picture(weather: .rain), now: Fixture.at(hour: 16.98), en: "Low energy today", zh: "今天精力偏低"),
        Row(name: "low, after midnight", picture: picture(weather: .rain, advice: walk), now: Fixture.at(day: 1, hour: 1),
            en: "Low energy this evening", zh: "今晚精力偏低"),
        Row(name: "low from four", picture: picture(weather: .rain), now: Fixture.at(day: 1, hour: 4), en: "Low energy today", zh: "今天精力偏低"),
        // Energy to use: what it is good for, however long it lasts.
        Row(name: "high, a walk", picture: picture(advice: walk), until: Fixture.at(hour: 14.75),
            en: "High energy: walk 25 min", zh: "精力充足，走 25 分钟"),
        Row(name: "medium, a walk", picture: picture(weather: .cloudy, advice: walk), en: "Medium energy: walk 25 min", zh: "精力一般，走 25 分钟"),
        Row(name: "high, carry on", picture: picture(advice: .carryOn), en: "High energy: carry on", zh: "精力充足，照旧就好"),
        Row(name: "medium, carry on", picture: picture(weather: .cloudy, advice: .carryOn), en: "Medium energy: carry on", zh: "精力一般，照旧就好"),
        Row(name: "high, cardio", picture: picture(advice: .outdoorCardio), en: "High energy: get outside", zh: "精力充足，出门动动"),
        Row(name: "medium, cardio", picture: picture(weather: .cloudy, advice: .outdoorCardio),
            en: "Medium energy: get outside", zh: "精力一般，出门动动"),
        // The sleep advice of a day that is not low is for tonight: now, how long the energy lasts.
        Row(name: "high, bedtime, ends today", picture: picture(advice: bed), until: Fixture.at(hour: 14.7),
            en: "High energy until 2:45 PM", zh: "精力充足，到 14:45"),
        Row(name: "medium, earlier night, ends today", picture: picture(weather: .cloudy, advice: earlier), until: Fixture.at(hour: 19),
            en: "Medium energy until 7 PM", zh: "精力一般，到 19:00"),
        Row(name: "high, bedtime, all day", picture: picture(advice: bed), en: "High energy today", zh: "今天精力充足"),
        Row(name: "medium, no advice, in the evening", picture: picture(weather: .cloudy), now: Fixture.at(hour: 20),
            en: "Medium energy today", zh: "今天精力一般"),
        // No sky: the day's sentence as Home says it.
        Row(name: "no sky, a walk", picture: picture(weather: nil, subtitle: "Walk 25 min today", advice: walk),
            en: "Walk 25 min today", zh: "Walk 25 min today"),
        Row(name: "an empty sky, a bedtime", picture: picture(subtitle: "In bed by 11 PM", advice: bed, sketch: [.emptySky]),
            en: "In bed by 11 PM", zh: "In bed by 11 PM"),
        // A sentence that is no advice: a word about the connection, or an older day's words.
        Row(name: "about the system", picture: picture(slope: .care, weather: .rain, subtitle: "Reconnect WHOOP"),
            en: "Reconnect WHOOP", zh: "Reconnect WHOOP"),
        // Neither a sky nor a sentence: the line is never empty.
        Row(name: "the hill alone", picture: picture(slope: .care, weather: nil), en: "Uphill: low recovery", zh: "上坡：恢复偏低"),
        Row(name: "him alone", picture: picture(weather: nil, age: .old, cause: .sleepLength, sketch: [.dashedGround, .emptySky]),
            en: "Slept less, so old today", zh: "昨晚睡得少，今天显老"),
        Row(name: "nothing", picture: picture(weather: nil, sketch: [.dashedGround, .emptySky]),
            en: "Dashed road: no reading", zh: "虚线：今天没有读数"),
    ]

    @Test("The line at rest, case by case, in both languages")
    func theLineAtRest() {
        for row in Self.table {
            #expect(Self.words(row.picture, until: row.until, at: row.now).resting.text == row.en, "\(row.name)")
            #expect(Self.words(row.picture, until: row.until, at: row.now, .zhHans).resting.text == row.zh, "\(row.name)")
        }
    }

    /// Every slope, sky, advice and age there is, by day and in the evening: something is said, it is the state that is drawn, and no
    /// line claims a reading the picture does not have.
    @Test("No picture is without a line, and the line at rest never names another state than the one drawn")
    func everyPicture() {
        let advices: [DayAdvice?] = [nil, Self.walk, Self.bed, Self.earlier, .easyDay, .carryOn, .outdoorCardio]
        let names: [Weather: String] = [.clear: "High energy", .cloudy: "Medium energy", .rain: "Low energy"]
        for slope in SlopeTier.allCases {
            for weather in [Weather.clear, .cloudy, .rain, nil] {
                for advice in advices {
                    for hour in [8.0, 18.0] {
                        for until in [nil, Fixture.at(hour: 21)] {
                            let picture = Self.picture(slope: slope, weather: weather, advice: advice)
                            let said = Self.words(picture, until: until, at: Fixture.at(hour: hour)).resting
                            #expect(!said.text.isEmpty)
                            let named: [String] = names.values.filter { said.text.contains($0) }
                            if let weather, advice != .easyDay {
                                #expect(named == [names[weather] ?? ""], "\(slope) \(weather) \(String(describing: advice)): \(said.text)")
                            } else {
                                #expect(named.isEmpty, "\(slope) \(String(describing: weather)) \(String(describing: advice)): \(said.text)")
                            }
                        }
                    }
                }
            }
        }
    }

    @Test("An end is said to the quarter hour, never one that has passed, and written as the day's sentence writes a time")
    func quarterHours() {
        let now = Fixture.at(hour: 14)
        func said(_ end: Date, at now: Date = now) -> String {
            Self.words(Self.picture(weather: .rain), until: end, at: now).resting.text
        }
        #expect(said(Fixture.at(hour: 14.62)) == "Low energy until 2:30 PM", "2:37:12 is nearer to half past")
        #expect(said(Fixture.at(hour: 14.625)) == "Low energy until 2:45 PM", "halfway goes to the later quarter")
        #expect(said(Fixture.at(hour: 14.05)) == "Low energy until 2:15 PM", "2:00 is now, and an end is later than now")
        #expect(said(Fixture.at(hour: 14.9), at: Fixture.at(hour: 14.85)) == "Low energy until 3 PM", "2:45 has passed")
        #expect(said(Fixture.at(hour: 23.95)) == "Low energy until 12 AM")
        // A zone an hour and three quarters off the full hour keeps its own quarters.
        let nepal = Calendar.deterministic(offset: 5.75 * 3_600)
        let end = Date(timeIntervalSince1970: 1_772_294_400 + 3_600)
        #expect(WidgetFacts.quarterHour(end, after: end.addingTimeInterval(-7_200), calendar: nepal) == end)
    }

    // MARK: - After a touch

    @Test("The answers come in their order: why he looks so, the hill, the sky, each a word of the picture beside its meaning")
    func theAnswers() {
        let picture = Self.picture(slope: .care, weather: .rain, advice: Self.walk, age: .old, cause: .sleepLength)
        let words = Self.words(picture, until: Fixture.at(hour: 17.25))
        #expect(words.resting == WidgetFacts.Line(text: "Low energy until 5:15 PM", part: nil))
        #expect(words.answers == [
            WidgetFacts.Line(text: "Slept less, so old today", part: .person), WidgetFacts.Line(text: "Uphill: low recovery", part: .recovery),
            WidgetFacts.Line(text: "Rain: low energy", part: .energy),
        ])
        #expect(Self.words(picture, until: Fixture.at(hour: 17.25), .zhHans).answers.map(\.text) == [
            "昨晚睡得少，今天显老", "上坡：恢复偏低", "下雨：精力偏低",
        ])
    }

    @Test("Every reading of the hill and the sky has its answer, and a picture without one never claims it")
    func theReadings() {
        let hills: [(SlopeTier, String)] = [
            (.go, "Downhill: good recovery"), (.steady, "Flat: normal recovery"), (.care, "Uphill: low recovery"),
            (.recover, "Steep: very low recovery"),
        ]
        for (slope, text) in hills {
            #expect(Self.words(Self.picture(slope: slope)).answers.first { $0.part == .recovery }?.text == text)
            let dashed = Self.words(Self.picture(slope: slope, sketch: [.dashedGround]))
            #expect(dashed.answers.first { $0.part == .recovery }?.text == "Dashed road: no reading", "\(slope): the angle is no reading")
        }
        let skies: [(Weather, String)] = [
            (.clear, "Clear sky: high energy"), (.cloudy, "Clouds: medium energy"), (.rain, "Rain: low energy"),
        ]
        for (weather, text) in skies {
            #expect(Self.words(Self.picture(weather: weather)).answers.first { $0.part == .energy }?.text == text)
            #expect(!Self.words(Self.picture(weather: weather, sketch: [.emptySky])).answers.contains { $0.part == .energy })
        }
        #expect(!Self.words(Self.picture(weather: nil)).answers.contains { $0.part == .energy })
    }

    /// Every level and cause, as the app words them (`FigureAgeReadout.shownReason`): the causes a level cannot have say the age alone.
    @Test("Why he looks so: cause first, a known cause of a child or an old man; the age alone without one; nothing without an age")
    func whyHeLooksSo() {
        let known: [FigureAgeLevel: [FigureAgeCause: String]] = [
            .child: [
                .sleepLength: "Slept more, so a kid today", .nightHeart: "Rested well, so a kid today", .movement: "Moved more, so a kid today",
            ],
            .old: [
                .sleepLength: "Slept less, so old today", .nightHeart: "Poor rest, so old today", .lateBedtime: "Late to bed, so old today",
                .movement: "Moved less, so old today", .strain: "Hard nights, so old today", .unwell: "Unwell: rest today",
            ],
        ]
        let plain: [FigureAgeLevel: String] = [.child: "Like a kid today", .middle: "Your usual self today", .old: "Looking old today"]
        for level in FigureAgeLevel.allCases {
            for cause in FigureAgeCause.allCases {
                let said = Self.words(Self.picture(age: level, cause: cause)).answers.first { $0.part == .person }?.text
                let expected: String? = level == .middle && cause == .travel ? "Travelling today" : known[level]?[cause] ?? plain[level]
                #expect(said == expected, "\(level) \(cause)")
                let morning: Date? = WidgetFacts.whyLeadsUntil(
                    Self.picture(age: level, cause: cause), setAt: Fixture.at(hour: 7), calendar: Fixture.calendar
                )
                #expect((morning != nil) == (known[level]?[cause] != nil), "\(level) \(cause): the morning's line needs a known cause")
            }
        }
        #expect(Self.words(Self.picture(age: .old)).answers.first?.text == "Looking old today")
        #expect(Self.words(Self.picture(age: .middle)).answers.first?.part == .recovery, "body age turned off is no reason of the night")
        #expect(Self.words(Self.picture()).answers.first?.part == .recovery)
    }

    @Test("An answer never repeats the line that stands, nor another answer")
    func noLineTwice() {
        let hill = Self.words(Self.picture(slope: .care, weather: nil))
        #expect(hill.resting.text == "Uphill: low recovery" && hill.answers.isEmpty)
        let him = Self.words(Self.picture(weather: nil, age: .old, sketch: [.dashedGround, .emptySky]))
        #expect(him.resting.text == "Looking old today" && him.answers.map(\.text) == ["Dashed road: no reading"])
        // In the morning the day's own line falls back to the hill's, which is the next answer anyway.
        let morning = Self.words(Self.picture(slope: .care, weather: nil, age: .old, cause: .strain), whyFirst: true)
        #expect(morning.resting.text == "Hard nights, so old today" && morning.answers.map(\.text) == ["Uphill: low recovery"])
    }

    // MARK: - The morning

    @Test("In the morning's hours the line is why he looks so, and the first touch answers with the day's line")
    func theMorning() {
        let picture = Self.picture(slope: .care, advice: Self.walk, age: .old, cause: .sleepLength)
        let words = Self.words(picture, whyFirst: true)
        #expect(words.resting == WidgetFacts.Line(text: "Slept less, so old today", part: .person))
        #expect(words.answers.map(\.text) == ["High energy: walk 25 min", "Uphill: low recovery", "Clear sky: high energy"])
        #expect(words.answers.first?.part == nil, "the day is Home's headline and no part of the picture")
        // Without a known reason, and under a sentence about the system, the day's line stands in the morning too.
        for quiet in [
            Self.picture(advice: Self.walk, age: .old), Self.picture(advice: Self.walk, age: .middle, cause: .usual),
            Self.picture(advice: Self.walk, age: .middle, cause: .travel), Self.picture(advice: Self.walk),
        ] {
            #expect(Self.words(quiet, whyFirst: true) == Self.words(quiet))
        }
        let system = Self.words(Self.picture(subtitle: "Reconnect WHOOP", age: .old, cause: .sleepLength), whyFirst: true)
        #expect(system.resting.text == "Reconnect WHOOP" && system.answers.first?.text == "Slept less, so old today")
    }

    @Test("The morning's hours end at 11:00, or two hours after a settlement that came after 9:00")
    func theMorningEnds() {
        let picture = Self.picture(age: .child, cause: .movement)
        func end(_ hour: Double) -> Date? {
            WidgetFacts.whyLeadsUntil(picture, setAt: Fixture.at(hour: hour), calendar: Fixture.calendar)
        }
        #expect(end(5.5) == Fixture.at(hour: 11))
        #expect(end(9) == Fixture.at(hour: 11))
        #expect(end(9.5) == Fixture.at(hour: 11.5))
        #expect(end(14) == Fixture.at(hour: 16), "a day that begins late has its morning then")
    }

    // MARK: - The words themselves

    @Test("The catalogues: both languages, placeholders paired, no forbidden word, no digit typed in, no exclamation mark, no \"figure\"")
    func catalogues() {
        let catalogue = WidgetFacts.answerCatalog + WidgetFacts.restCatalog
        #expect(CopyRules.translationIssues(catalogue).isEmpty, "\(CopyRules.translationIssues(catalogue))")
        for entry in catalogue {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key): \(text)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
                #expect(!text.contains("!") && !text.contains("！"), "\(entry.key)")
            }
            #expect(!entry.copy.en.lowercased().contains("figure"), "\(entry.key): beside numbers it reads as \"number\"")
        }
    }

    @Test("The gallery's line is the one of an ordinary good day")
    func theGallery() {
        #expect(WidgetFacts.sample(.en) == "High energy: walk 25 min")
        #expect(WidgetFacts.sample(.zhHans) == "精力充足，走 25 分钟")
    }
}
