import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// The words over the Home Screen widget's picture (25 December 2026, D-UI-25; `WidgetFacts`,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13): the line at rest, one row per case, and what a touch turns it into.
/// Pure, so it runs on Linux too.
@Suite("The Home Screen widget's words")
struct WidgetFactsTests {

    // MARK: - Pictures

    private static let walk = DayAdvice.walk(minutes: 25)
    private static let bed = DayAdvice.bedtime(minuteOfDay: 22 * 60 + 45)

    /// Last night's hours beside the usual ones, in minutes.
    static func night(_ asleep: Int, _ usual: Int = 456) -> NightHours? {
        NightHours(asleepHours: Double(asleep) / 60, usualHours: Double(usual) / 60)
    }

    /// The person's numbers. As in the plan's examples: 5h 50m asleep against a usual 7h 36m.
    static func readout(
        night: NightHours? = night(350), percent: Int? = nil, steps: (typical: Double, goal: Double)? = nil, again: Bool = false
    ) -> DayReadout? {
        DayReadout(
            night: night, recoveryPercent: percent, walkSteps: steps.flatMap { WalkSteps(typical: $0.typical, goal: $0.goal) }, isAgeRepeated: again
        )
    }

    /// A picture with the readings a row names and nothing else. Advice comes with a sentence of Home's; its words are not the widget's
    /// business.
    static func picture(
        slope: SlopeTier = .steady, weather: Weather? = .clear, says subtitle: String? = nil, advice: DayAdvice? = nil,
        age: FigureAgeLevel? = nil, cause: FigureAgeCause? = nil, readout: DayReadout? = nil, sketch: SketchFlags = []
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: 0.4, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: subtitle ?? (advice == nil ? "" : "The day's sentence"), ageLine: "", sceneVersion: SceneEngine.version, figureAge: age,
            figureAgeCause: cause, advice: advice, readout: readout
        )
    }

    private static func said(
        _ picture: SceneParameters, morning: Bool = false, until: Date? = nil, at now: Date = Fixture.at(hour: 10), _ language: CopyLanguage = .en
    ) -> WidgetFacts.Saying {
        WidgetFacts.saying(picture, isMorning: morning, energyUntil: until, at: now, calendar: Fixture.calendar, language: language)
    }

    /// One case: what the picture says, the line at rest in both languages, and what a touch turns the line into (English; nil: it stays).
    private struct Row {
        let name: String
        let picture: SceneParameters
        var until: Date?
        var now: Date = Fixture.at(hour: 10)
        let en: String
        let zh: String
        var number: String?
        var about: WidgetFacts.Part?
    }

    private static func check(_ rows: [Row], morning: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
        for row in rows {
            let english = said(row.picture, morning: morning, until: row.until, at: row.now)
            #expect(english.rest == WidgetFacts.Words(line: row.en), "\(row.name)", sourceLocation: sourceLocation)
            #expect(english.about == row.about, "\(row.name)", sourceLocation: sourceLocation)
            #expect(english.answer?.line == row.number ?? row.en, "\(row.name)", sourceLocation: sourceLocation)
            let chinese = said(row.picture, morning: morning, until: row.until, at: row.now, .zhHans)
            #expect(chinese.rest == WidgetFacts.Words(line: row.zh), "\(row.name)", sourceLocation: sourceLocation)
        }
    }

    // MARK: - The morning: last night

    @Test("In the morning the line is last night: why he looks so with the hours, or how the night was, and a touch puts the hours beside the usual ones")
    func theMorning() {
        let pair = "Slept 5h 50m, usually 7h 36m"
        let short = Self.readout()
        let long = Self.readout(night: Self.night(500))
        Self.check([
            Row(name: "old, slept less", picture: Self.picture(advice: Self.walk, age: .old, cause: .sleepLength, readout: short),
                en: "Slept 5h 50m, so you look old", zh: "睡了 5 小时 50，显老", number: pair, about: .person),
            Row(name: "child, slept longer", picture: Self.picture(advice: Self.walk, age: .child, cause: .sleepLength, readout: long),
                en: "Slept 8h 20m, so you’re a kid", zh: "睡了 8 小时 20，像小孩", number: "Slept 8h 20m, usually 7h 36m", about: .person),
            // Funny once: the second morning of the same age for the same hours has the numbers, and a touch leaves them.
            Row(name: "old again", picture: Self.picture(age: .old, cause: .sleepLength, readout: Self.readout(again: true)),
                en: pair, zh: "睡了 5 小时 50，平常 7 小时 36", about: .person),
            Row(name: "child again", picture: Self.picture(age: .child, cause: .sleepLength, readout: Self.readout(night: Self.night(500), again: true)),
                en: "Slept 8h 20m, usually 7h 36m", zh: "睡了 8 小时 20，平常 7 小时 36", about: .person),
            Row(name: "usual self, a usual night", picture: Self.picture(advice: Self.walk, age: .middle, cause: .usual, readout: Self.readout(night: Self.night(450))),
                en: "Slept 7h 30m, as usual", zh: "睡了 7 小时 30，和平常一样", number: "Slept 7h 30m, usually 7h 36m", about: .person),
            Row(name: "usual self, half an hour less", picture: Self.picture(age: .middle, cause: .usual, readout: Self.readout(night: Self.night(426))),
                en: "Slept 7h 6m, as usual", zh: "睡了 7 小时 06，和平常一样", number: "Slept 7h 6m, usually 7h 36m", about: .person),
            Row(name: "usual self, more than that", picture: Self.picture(age: .middle, cause: .usual, readout: Self.readout(night: Self.night(425))),
                en: "Slept 7h 5m, usually 7h 36m", zh: "睡了 7 小时 05，平常 7 小时 36", about: .person),
            Row(name: "body age turned off", picture: Self.picture(advice: Self.walk, age: .middle, readout: Self.readout(night: Self.night(480))),
                en: "Slept 8h, as usual", zh: "睡了 8 小时，和平常一样", number: "Slept 8h, usually 7h 36m", about: .person),
        ], morning: true)
    }

    /// tools/widget-sim-check.sh touches the Internal build's words test (`Widget/DrawnFigure/WordsTestWidget.swift`) and looks for two
    /// sentences on the simulator's Home Screen. Neither the widget nor the UI test can be imported here, so their text is read: the made-up
    /// morning is this one, and the sentences are what it says.
    @Test("The simulator check looks for what the words test's made-up morning says")
    func theWordsTestsMorning() throws {
        let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let widget = try String(contentsOf: root.appendingPathComponent("Widget/DrawnFigure/WordsTestWidget.swift"), encoding: .utf8)
        #expect(widget.contains("figureAge: .old, figureAgeCause: .sleepLength"))
        #expect(widget.contains("readout: DayReadout(night: NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))"))
        let morning = Self.said(Self.picture(age: .old, cause: .sleepLength, readout: Self.readout()), morning: true)
        let answer: WidgetFacts.Words = try #require(morning.answer)
        let answered: String = answer.line
        let check = try String(contentsOf: root.appendingPathComponent("UITests/WidgetSimCheckTests.swift"), encoding: .utf8)
        #expect(check.contains("static let lineAtRest = \"\(morning.rest.line)\""))
        #expect(check.contains("static let lineAnswered = \"\(answered)\""))
        // At rest the control's value has the answer too, so the check may not take the answer's sentence alone for a touch that worked.
        let atRest: String = WidgetLine(words: morning.rest, answer: answer).spoken(.en)
        #expect(atRest.contains(morning.rest.line) && atRest.contains(answered))
        #expect(!WidgetLine(words: answer).spoken(.en).contains(morning.rest.line))
        #expect(check.contains("says.contains(lineAnswered) && !says.contains(lineAtRest)"))
    }

    @Test("Another reason is said without hours, and a touch does not claim the hours explain it; the same without the two numbers")
    func theOtherReasons() {
        let known: [(FigureAgeLevel, FigureAgeCause, String, String)] = [
            (.child, .nightHeart, "Rested well, so you’re a kid", "昨晚歇得好，今天像小孩"),
            (.child, .movement, "Moved more, so you’re a kid", "昨天动得多，今天像小孩"),
            (.old, .nightHeart, "Poor rest, so you look old", "昨晚没歇好，今天显老"),
            (.old, .lateBedtime, "Late to bed, so you look old", "昨晚睡得晚，今天显老"),
            (.old, .movement, "Moved less, so you look old", "昨天动得少，今天显老"),
            (.old, .strain, "Hard nights, so you look old", "这几晚没歇好，今天显老"),
        ]
        for (level, cause, en, zh) in known {
            for again in [false, true] {
                let picture = Self.picture(advice: Self.walk, age: level, cause: cause, readout: Self.readout(again: again))
                Self.check([Row(name: "\(level) \(cause)", picture: picture, en: en, zh: zh, about: .person)], morning: true)
            }
        }
        let bare: [Row] = [
            Row(name: "child, no numbers", picture: Self.picture(advice: Self.walk, age: .child, cause: .sleepLength),
                en: "Slept more, so you’re a kid", zh: "昨晚睡得多，今天像小孩", about: .person),
            Row(name: "old, no numbers", picture: Self.picture(advice: Self.walk, age: .old, cause: .sleepLength),
                en: "Slept less, so you look old", zh: "昨晚睡得少，今天显老", about: .person),
            // The report and the record are two readings of one night: where they disagree no number is printed.
            Row(name: "old, but the night was longer", picture: Self.picture(age: .old, cause: .sleepLength, readout: Self.readout(night: Self.night(480))),
                en: "Slept less, so you look old", zh: "昨晚睡得少，今天显老", about: .person),
            Row(name: "child, but the night was no longer", picture: Self.picture(age: .child, cause: .sleepLength, readout: Self.readout(night: Self.night(456))),
                en: "Slept more, so you’re a kid", zh: "昨晚睡得多，今天像小孩", about: .person),
        ]
        Self.check(bare, morning: true)
    }

    /// An outside review of 25 December 2026: 22 minutes under the usual was "as usual" one morning and "so you look old" on another. The
    /// record judges a night against its own baseline, the usual here is the last weeks' mean.
    @Test("The hours stand beside his reason only where they bear it out, by more than the half hour that is \"as usual\" on other mornings")
    func hoursThatBearTheReasonOut() {
        let less = "Slept less, so you look old"
        let more = "Slept more, so you’re a kid"
        let nights: [(level: FigureAgeLevel, asleep: Int, line: String, hours: String?)] = [
            (.old, 434, less, nil), (.old, 426, less, nil), (.old, 425, "Slept 7h 5m, so you look old", "Slept 7h 5m, usually 7h 36m"),
            (.child, 486, more, nil), (.child, 487, "Slept 8h 7m, so you’re a kid", "Slept 8h 7m, usually 7h 36m"),
        ]
        for (level, asleep, line, hours) in nights {
            for again in [false, true] {
                let readout = Self.readout(night: Self.night(asleep), again: again)
                let saying = Self.said(Self.picture(advice: Self.walk, age: level, cause: .sleepLength, readout: readout), morning: true)
                // The second morning of one age has the two numbers at rest, where they may be said at all.
                #expect(saying.rest.line == (again ? hours ?? line : line), "\(level), \(asleep) min, again \(again)")
                #expect(saying.answer?.line == hours ?? line && saying.about == .person, "\(level), \(asleep) min, again \(again)")
            }
        }
        // After the morning the hours do not come back with a touch either; under another reason they are only the night's.
        let day = Self.picture(says: "In bed by 11 PM", advice: Self.bed, age: .old, cause: .sleepLength, readout: Self.readout(night: Self.night(434)))
        #expect(Self.said(day).answer?.line == "In bed by 11 PM")
        let late = Self.picture(says: "In bed by 11 PM", advice: Self.bed, age: .old, cause: .lateBedtime, readout: Self.readout(night: Self.night(434)))
        #expect(Self.said(late).answer?.line == "Slept 7h 14m, usually 7h 36m")
    }

    @Test("A morning with nothing to say about the night has the day's line: no known reason, unwell, travelling, no numbers, a word about the system")
    func theQuietMorning() {
        let pair = "Slept 5h 50m, usually 7h 36m"
        let quiet: [(FigureAgeLevel, FigureAgeCause?)] = [
            (.old, nil), (.old, .unwell), (.old, .usual), (.child, nil), (.child, .strain), (.middle, .travel),
        ]
        for (age, cause) in quiet {
            let picture = Self.picture(says: "Take a 25-min walk", advice: Self.walk, age: age, cause: cause, readout: Self.readout())
            let saying = Self.said(picture, morning: true)
            #expect(saying.rest.line == "Take a 25-min walk" && saying.about == nil && saying.answer?.line == pair, "\(age) \(String(describing: cause))")
        }
        let noNumbers = Self.said(Self.picture(says: "Take a 25-min walk", advice: Self.walk, age: .middle, cause: .usual), morning: true)
        #expect(noNumbers.rest.line == "Take a 25-min walk")
        // Without a sentence of Home's he says who he is today, before the energy does.
        let plain: [(FigureAgeLevel, FigureAgeCause?, String, String)] = [
            (.child, nil, "Like a kid today", "今天像个小孩"), (.old, nil, "Looking old today", "今天有点显老"),
            (.old, .unwell, "Unwell: rest today", "身体不适，多休息"), (.middle, .travel, "Traveling today", "今天在路上"),
            (.middle, .usual, "Your usual self today", "今天和平常一样"),
        ]
        for (level, cause, en, zh) in plain {
            let picture = Self.picture(age: level, cause: cause)
            Self.check([Row(name: "\(level) \(String(describing: cause))", picture: picture, en: en, zh: zh, about: .person)], morning: true)
            #expect(Self.said(picture).rest.line == "High energy today", "\(level) \(String(describing: cause)): after the morning")
        }
        // A sentence that is no advice is about the connection or a night still awaited: it goes before last night, at any hour.
        let system = Self.picture(says: "Reconnect WHOOP", age: .old, cause: .sleepLength, readout: Self.readout())
        #expect(Self.said(system, morning: true).rest.line == "Reconnect WHOOP")
        #expect(Self.said(system).rest.line == "Reconnect WHOOP")
    }

    @Test("An easy day the hill asks for keeps its line on a usual morning; a child or an old man for a known reason goes before it")
    func theEasyMorning() {
        let night = Self.readout(night: Self.night(450), percent: -12)
        let usual = Self.said(Self.picture(slope: .care, advice: .easyDay, age: .middle, cause: .usual, readout: night), morning: true)
        #expect(usual.rest.line == "Low recovery: take it easy" && usual.about == .recovery)
        #expect(usual.answer?.line == "Your body needs more rest")
        let old = Self.said(Self.picture(slope: .care, advice: .easyDay, age: .old, cause: .sleepLength, readout: Self.readout(percent: -12)), morning: true)
        #expect(old.rest.line == "Slept 5h 50m, so you look old" && old.about == .person)
        // A good hill does not ask for it: the morning is last night.
        let good = Self.said(Self.picture(slope: .go, advice: .easyDay, age: .middle, cause: .usual, readout: night), morning: true)
        #expect(good.rest.line == "Slept 7h 30m, as usual")
    }

    @Test("The morning ends at 11:00, or two hours after a settlement that came after 9:00")
    func theMorningEnds() {
        func end(_ hour: Double) -> Date {
            WidgetFacts.morningEnds(setAt: Fixture.at(hour: hour), calendar: Fixture.calendar)
        }
        #expect(end(5.5) == Fixture.at(hour: 11))
        #expect(end(9) == Fixture.at(hour: 11))
        #expect(end(9.5) == Fixture.at(hour: 11.5))
        #expect(end(14) == Fixture.at(hour: 16), "a day that begins late has its morning then")
    }

    // MARK: - The day

    @Test("After the morning the line is Home's own sentence, and a touch puts the person's number in its place")
    func theDay() {
        let pair = "Slept 5h 50m, usually 7h 36m"
        let steps = Self.readout(steps: (5_834, 8_000))
        let walks = "Take a 25-min walk"
        Self.check([
            // The walk's own number: the steps that gave it its length, beside the goal.
            Row(name: "a walk", picture: Self.picture(says: walks, advice: Self.walk, age: .old, cause: .sleepLength, readout: steps),
                en: walks, zh: walks, number: "5,800 steps a day, goal 8,000"),
            Row(name: "a walk, no steps", picture: Self.picture(says: walks, advice: Self.walk, readout: Self.readout()),
                en: walks, zh: walks, number: pair),
            Row(name: "a walk, no numbers", picture: Self.picture(says: walks, advice: Self.walk), en: walks, zh: walks),
            // Everything else: last night, where it is known.
            Row(name: "a bedtime", picture: Self.picture(says: "In bed by 10:45 PM", advice: Self.bed, readout: steps),
                en: "In bed by 10:45 PM", zh: "In bed by 10:45 PM", number: pair),
            Row(name: "carry on", picture: Self.picture(says: "Keep it up", advice: .carryOn), en: "Keep it up", zh: "Keep it up"),
            Row(name: "about the system", picture: Self.picture(slope: .care, weather: .rain, says: "Reconnect WHOOP", readout: Self.readout()),
                en: "Reconnect WHOOP", zh: "Reconnect WHOOP", number: pair),
            // An easy day: the hill is why, where it is low, and its number is the recovery's.
            Row(name: "easy day, low", picture: Self.picture(slope: .care, weather: .rain, advice: .easyDay, readout: Self.readout(percent: -12)),
                en: "Low recovery: take it easy", zh: "恢复偏低，今天轻松点", number: "Your body needs more rest", about: .recovery),
            Row(name: "easy day, very low", picture: Self.picture(slope: .recover, advice: .easyDay, readout: Self.readout(percent: -23)),
                en: "Very low recovery: easy day", zh: "恢复很低，今天轻松点", number: "Your body needs a real rest", about: .recovery),
            Row(name: "easy day, low, near the usual", picture: Self.picture(slope: .care, advice: .easyDay, readout: Self.readout()),
                en: "Low recovery: take it easy", zh: "恢复偏低，今天轻松点", number: "Your body needs more rest", about: .recovery),
            Row(name: "easy day, low, above the usual", picture: Self.picture(slope: .care, advice: .easyDay, readout: Self.readout(percent: 8)),
                en: "Low recovery: take it easy", zh: "恢复偏低，今天轻松点", number: "Your body needs more rest", about: .recovery),
            Row(name: "easy day, normal", picture: Self.picture(says: "Easy day today", advice: .easyDay, readout: Self.readout()),
                en: "Easy day today", zh: "Easy day today", number: pair),
            Row(name: "easy day, a dashed road", picture: Self.picture(slope: .care, says: "Easy day today", advice: .easyDay, sketch: [.dashedGround]),
                en: "Easy day today", zh: "Easy day today"),
        ], morning: false)
    }

    @Test("Where Home has no sentence the line says the energy and how long it lasts; without a sky who he is, else the hill")
    func withoutASentence() {
        let pair = "Slept 5h 50m, usually 7h 36m"
        Self.check([
            Row(name: "low, ends today", picture: Self.picture(weather: .rain, readout: Self.readout()), until: Fixture.at(hour: 17.2),
                en: "Low energy until 5:15 PM", zh: "精力偏低，到 17:15", number: pair, about: .energy),
            Row(name: "high, ends today", picture: Self.picture(), until: Fixture.at(hour: 14.7),
                en: "High energy until 2:45 PM", zh: "精力充足，到 14:45", about: .energy),
            Row(name: "medium, ends today", picture: Self.picture(weather: .cloudy), until: Fixture.at(hour: 19),
                en: "Medium energy until 7 PM", zh: "精力一般，到 19:00", about: .energy),
            Row(name: "high", picture: Self.picture(), en: "High energy today", zh: "今天精力充足", about: .energy),
            Row(name: "medium, in the evening", picture: Self.picture(weather: .cloudy), now: Fixture.at(hour: 20),
                en: "Medium energy today", zh: "今天精力一般", about: .energy),
            Row(name: "low, before five", picture: Self.picture(weather: .rain), now: Fixture.at(hour: 16.98),
                en: "Low energy today", zh: "今天精力偏低", about: .energy),
            Row(name: "low, from five", picture: Self.picture(weather: .rain), now: Fixture.at(hour: 17),
                en: "Low energy this evening", zh: "今晚精力偏低", about: .energy),
            Row(name: "low, after midnight", picture: Self.picture(weather: .rain), now: Fixture.at(day: 1, hour: 1),
                en: "Low energy this evening", zh: "今晚精力偏低", about: .energy),
            Row(name: "low from four", picture: Self.picture(weather: .rain), now: Fixture.at(day: 1, hour: 4),
                en: "Low energy today", zh: "今天精力偏低", about: .energy),
            Row(name: "him, no sky", picture: Self.picture(weather: nil, age: .old, cause: .sleepLength, readout: Self.readout()),
                en: "Looking old today", zh: "今天有点显老", number: pair, about: .person),
        ], morning: false)
        // The hill alone: the line is the hill's own word, and the picture says it once.
        let hill = Self.said(Self.picture(slope: .care, weather: nil, readout: Self.readout()))
        #expect(hill.rest.line == "7-night recovery: low" && hill.about == .recovery)
        #expect(hill.answer == WidgetFacts.Words(line: pair, recovery: "7-night recovery: low"))
        let bare = Self.said(Self.picture(slope: .care, weather: nil))
        #expect(bare.rest.line == "7-night recovery: low" && bare.answer == nil, "nothing more to say, so nothing to touch")
        // No reading at all: the night is still on its way, as Details says. Until later on 25 December 2026 the line was
        // "No recovery reading", as if none would come.
        let nothing = Self.said(Self.picture(weather: nil, sketch: [.dashedGround, .emptySky]))
        #expect(nothing.rest.line == "Waiting on sleep data" && nothing.answer == nil, "the line is never empty")
        #expect(Self.said(Self.picture(weather: nil, sketch: [.dashedGround, .emptySky]), .zhHans).rest.line == "等待昨晚的数据")
    }

    /// Until an outside review of 25 December 2026 the nearest quarter hour stood there: "until 2:45 PM" at 2:49. Home names the same one
    /// (`ApproximateClock`, the one rule).
    @Test("An end is said to the quarter hour it falls on or the next one, so that the time has never passed while the line stands; written as the day's sentence writes a time")
    func quarterHours() {
        func line(_ end: Date, at now: Date = Fixture.at(hour: 9)) -> String {
            Self.said(Self.picture(weather: .rain), until: end, at: now).rest.line
        }
        #expect(line(Fixture.at(hour: 14 + 50.0 / 60)) == "Low energy until 3 PM")
        #expect(line(Fixture.at(hour: 14 + 50.0 / 60), at: Fixture.at(hour: 14 + 49.0 / 60)) == "Low energy until 3 PM", "the same all the time")
        #expect(line(Fixture.at(hour: 14.75)) == "Low energy until 2:45 PM", "a quarter hour is itself")
        #expect(line(Fixture.at(hour: 23.95)) == "Low energy until 12 AM")
        for minute in 541..<1_440 {
            let quarter: Int = (minute + 14) / 15 * 15
            let time: String = ClockText.text(minuteOfDay: quarter % 1_440, language: .en)
            #expect(line(Fixture.at(hour: Double(minute) / 60)) == "Low energy until \(time)", "\(minute) minutes into the day")
        }
    }

    // MARK: - A focus session

    /// An outside review of 25 December 2026: over somebody who sat and read, the line said "Take a 25-min walk".
    @Test("While a focus session runs the line is the session's, in the morning too; a touch leaves it, names the sky and the hill, and says nothing of last night")
    func aFocusSession() {
        let end = Fixture.at(hour: 10 + 22.0 / 60)
        let sessions: [(session: WidgetFacts.Session, en: String, zh: String)] = [
            (.focusing(until: end), "Focus until 10:22 AM", "专注到 10:22"), (.focusing(until: nil), "Focusing", "专注中"),
            (.walking(until: end), "Walk until 10:22 AM", "走到 10:22"), (.exercising, "Exercising", "在运动"),
        ]
        let readout = Self.readout(percent: -12, steps: (5_800, 8_000))
        let pictures: [SceneParameters] = [
            Self.picture(slope: .care, advice: Self.walk, age: .old, cause: .sleepLength, readout: readout),
            Self.picture(slope: .care, advice: .easyDay, age: .middle, cause: .usual, readout: readout),
            Self.picture(slope: .care, says: "Reconnect WHOOP", readout: readout), Self.picture(slope: .care, readout: readout),
        ]
        for (session, en, zh) in sessions {
            for (index, picture) in pictures.enumerated() {
                for morning in [true, false] {
                    func said(_ language: CopyLanguage) -> WidgetFacts.Saying {
                        WidgetFacts.saying(
                            picture, session: session, isMorning: morning, energyUntil: Fixture.at(hour: 14), at: Fixture.at(hour: 10),
                            calendar: Fixture.calendar, language: language
                        )
                    }
                    let english = said(.en)
                    #expect(english.rest == WidgetFacts.Words(line: en) && english.about == nil, "\(en), picture \(index)")
                    #expect(
                        english.answer == WidgetFacts.Words(line: en, energy: "High energy", recovery: "7-night recovery: low"),
                        "\(en), picture \(index)"
                    )
                    #expect(said(.zhHans).rest.line == zh, "\(zh), picture \(index)")
                }
            }
            // Before the first settled night the picture has no reading: nothing to touch, whatever the day's words would be.
            for words in [nil, "Waiting on sleep data"] {
                let blank = Self.picture(weather: nil, says: words, sketch: [.dashedGround, .emptySky])
                let saying = WidgetFacts.saying(
                    blank, session: session, isMorning: false, energyUntil: nil, at: Fixture.at(hour: 10), calendar: Fixture.calendar,
                    language: .en
                )
                #expect(saying.rest.line == en && saying.answer == nil, "\(en)")
            }
        }
    }

    // MARK: - After a touch

    @Test("One touch names the whole picture: the number along the top, energy by the sky's piece, recovery in the hill")
    func theAnswer() {
        let picture = Self.picture(slope: .care, weather: .cloudy, advice: Self.walk, age: .old, cause: .sleepLength, readout: Self.readout())
        let english = Self.said(picture, morning: true)
        #expect(english.answer == WidgetFacts.Words(
            line: "Slept 5h 50m, usually 7h 36m", energy: "Medium energy", recovery: "7-night recovery: low"
        ))
        #expect(english.answer?.spoken(.en) == "Slept 5h 50m, usually 7h 36m. Medium energy. 7-night recovery: low")
        #expect(english.rest.spoken(.en) == "Slept 5h 50m, so you look old")
        let chinese = Self.said(picture, morning: true, .zhHans)
        #expect(chinese.answer?.spoken(.zhHans) == "睡了 5 小时 50，平常 7 小时 36。精力一般。近 7 晚恢复：偏低")
    }

    @Test("Every reading of the hill and the sky has its word, and a picture without one never claims it")
    func theReadings() {
        let hills: [(SlopeTier, String)] = [
            (.go, "7-night recovery: good"), (.steady, "7-night recovery: normal"), (.care, "7-night recovery: low"),
            (.recover, "7-night recovery: very low"),
        ]
        for (slope, text) in hills {
            #expect(Self.said(Self.picture(slope: slope)).answer?.recovery == text)
            let dashed = Self.said(Self.picture(slope: slope, sketch: [.dashedGround]))
            #expect(dashed.answer?.recovery == "No recovery reading", "\(slope): the angle is no reading")
        }
        // A dashed road under an empty sky waits for last night, as Details says; under a sky there is no reading today.
        let awaited = Self.picture(weather: nil, says: "In bed by 11 PM", advice: Self.bed, sketch: [.dashedGround, .emptySky])
        #expect(Self.said(awaited).answer?.recovery == "7-night recovery: waiting")
        #expect(Self.said(awaited, .zhHans).answer?.recovery == "近 7 晚恢复：等数据")
        // A line that says why itself is not answered with "no reading".
        let pending = Self.picture(says: "Waiting on sleep data", sketch: [.dashedGround])
        #expect(Self.said(pending).answer == WidgetFacts.Words(line: "Waiting on sleep data", energy: "High energy"))
        for (weather, text) in [(Weather.clear, "High energy"), (.cloudy, "Medium energy"), (.rain, "Low energy")] {
            #expect(Self.said(Self.picture(weather: weather)).answer?.energy == text)
            #expect(Self.said(Self.picture(weather: weather, says: "In bed by 11 PM", advice: Self.bed, sketch: [.emptySky])).answer?.energy == nil)
        }
        #expect(Self.said(Self.picture(weather: nil, says: "In bed by 11 PM", advice: Self.bed)).answer?.energy == nil)
    }

    /// Every slope, sky, advice, age and cause there is, in the morning, by day and in the evening, with and without the numbers.
    @Test("No picture is without a line, no word names another state than the one drawn, and no number stands for a reason it does not explain")
    func everyPicture() {
        let advices: [DayAdvice?] = [nil, Self.walk, Self.bed, .easyDay, .outdoorCardio]
        var ages: [(level: FigureAgeLevel?, cause: FigureAgeCause?)] = [(nil, nil)]
        for level in FigureAgeLevel.allCases {
            ages.append((level, nil))
            for cause in FigureAgeCause.allCases { ages.append((level, cause)) }
        }
        var wrong: [String] = []
        let energies: [Weather: String] = [.clear: "High energy", .cloudy: "Medium energy", .rain: "Low energy"]
        let readouts: [DayReadout?] = [nil, Self.readout(percent: -12, steps: (5_800, 8_000)), Self.readout(night: Self.night(500), percent: 8, again: true)]
        for slope in SlopeTier.allCases {
            for weather in [Weather.clear, .cloudy, .rain, nil] {
                for advice in advices {
                    for (age, cause) in ages {
                        for readout in readouts {
                            let picture = Self.picture(slope: slope, weather: weather, advice: advice, age: age, cause: cause, readout: readout)
                            for (morning, hour) in [(true, 8.0), (false, 12), (false, 18)] {
                                let saying = Self.said(picture, morning: morning, at: Fixture.at(hour: hour))
                                let energy: String? = weather.flatMap { energies[$0] }
                                let lines: [String] = [saying.rest.line, saying.answer?.line ?? ""]
                                let hasLine: Bool = !saying.rest.line.isEmpty && saying.rest.energy == nil && saying.rest.recovery == nil
                                let isTrue: Bool = lines.allSatisfy { line in energies.values.allSatisfy { $0 == energy || !line.contains($0) } }
                                // The hours beside a reason that is not the hours would read as its proof.
                                let isOtherReason: Bool = saying.rest.line.contains("so you") && cause != .sleepLength
                                let isHonest: Bool = !isOtherReason || saying.answer?.line == saying.rest.line
                                if hasLine, isTrue, isHonest, saying.answer?.energy == energy || saying.answer == nil { continue }
                                wrong.append("\(slope), sky \(energy ?? "none"), \(String(describing: advice)), \(String(describing: age)), "
                                    + "\(String(describing: cause)) at \(hour): \(saying)")
                            }
                        }
                    }
                }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count) pictures, the first: \(wrong.prefix(3).joined(separator: "\n"))")
    }

    // MARK: - Numbers

    @Test("Hours read \"5h 50m\", in Chinese without the last unit and minutes with two digits; steps have a comma at the thousands")
    func numbers() {
        let hours: [(Int, String, String)] = [
            (350, "5h 50m", "5 小时 50"), (480, "8h", "8 小时"), (425, "7h 5m", "7 小时 05"), (45, "45 min", "45 分钟"), (60, "1h", "1 小时"),
            (0, "0 min", "0 分钟"),
        ]
        for (minutes, en, zh) in hours {
            #expect(WidgetFacts.hours(minutes, .en) == en)
            #expect(WidgetFacts.hours(minutes, .zhHans) == zh)
        }
        #expect(WidgetFacts.grouped(800) == "800" && WidgetFacts.grouped(5_800) == "5,800" && WidgetFacts.grouped(12_000) == "12,000")
        #expect(WidgetFacts.grouped(1_234_567) == "1,234,567")
    }

    // MARK: - The words themselves

    @Test("The catalogues: both languages, placeholders paired, no forbidden word, no digit typed in, no exclamation mark, no \"figure\"")
    func catalogues() {
        let catalogue: [CopyEntry] = WidgetFacts.lineCatalog + WidgetFacts.energyCatalog + WidgetFacts.recoveryCatalog
            + WidgetFacts.otherCatalog + WidgetFacts.galleryCatalog
        #expect(CopyRules.translationIssues(catalogue).isEmpty, "\(CopyRules.translationIssues(catalogue))")
        #expect(Set(catalogue.map(\.key)).count == catalogue.count)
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
        #expect(WidgetFacts.sample(.en) == "Take a 25-min walk")
        #expect(WidgetFacts.sample(.zhHans) == "出门走 25 分钟")
        let entry = SceneWidgetEntry.gallerySample(at: Fixture.at(hour: 10), language: .en)
        #expect(entry.line == WidgetLine(words: WidgetFacts.Words(line: "Take a 25-min walk")), "no control and no hint in the gallery")
        #expect(entry.parameters.projectedPosition == nil && entry.parameters.posture == .walking)
        // What WidgetKit shows on the Home Screen before the first timeline: the same picture, and no sentence that would be read as
        // the person's own.
        let placeholder = SceneWidgetEntry.gallerySamplePicture(at: Fixture.at(hour: 10))
        #expect(placeholder.line == nil && placeholder.parameters == entry.parameters)
    }

    @Test("The gallery says what the widget is, and says that it moves only where it does")
    func theGallerysSentence() {
        for (copy, moves) in [(WidgetFacts.galleryDescription, true), (WidgetFacts.stillGalleryDescription, false)] {
            #expect(copy.en.contains("moving") == moves && copy.zhHans.contains("会动") == moves)
            #expect(copy.en.hasSuffix(WidgetFacts.tapHint.en + ".") && copy.zhHans.hasSuffix(WidgetFacts.tapHint.zhHans + "。"))
        }
    }
}
