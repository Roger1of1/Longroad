import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import WidgetCore

/// He looks at you in the very picture the finger touches, and the timeline that answers goes on from it (26 December 2026,
/// docs/handoffs/living-widget.md, "The touch"), on the table that is in the widget.
@Suite("The living widget: he looks at you the moment a finger touches him")
struct DrawnFigureLooksTests {
    private typealias Part = DrawnFigureProgramme.Part

    private static let table: DrawnFigureClips = DrawnFigureProgrammeTests.table
    private static let seen = DrawnFigureLanesSeen(table)
    private static let postures: [DrawnFigurePosture] = [.walk, .stand, .seat]
    /// How he sets off again after he has stopped for us.
    private static let start = DrawnFigureAction(rawValue: "start")
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }()
    /// 26 December 2026, ten in the morning in Seattle.
    private static let ten: Int = 17_982_720_000 + 18 * 36_000

    private static func programme() -> DrawnFigureProgramme { DrawnFigureProgramme(clips: table, calendar: calendar) }

    /// The minutes of `quarters` quarters of an hour from `ten` on, each once, in which he does on the whole what `posture` says.
    private static func parts(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture, quarters: Int) -> [Part] {
        let mood = DrawnFigureMood(age: age, posture: posture)
        let programme = programme()
        return (0..<quarters).flatMap { quarter in
            let at: Int = ten + 9_000 * quarter - 10
            return programme.course(from: at, until: at + 9_000, moments: [.init(at: 0, mood: mood)], atMost: 12).parts
        }
    }

    @Test("every age looks at a finger out of the walk, the standing and the seated rest: the same kind of clip, as long, on the same road, and there is an answer from there to every touch in a row; nobody sleeps or runs with his head turned to us")
    func everyoneLooks() throws {
        for age in FigureAgeLevel.allCases {
            for posture in Self.postures {
                let look = try #require(Self.table.look(age, posture), "\(age) \(posture)")
                let own = try #require(Self.table.held(age, posture))
                let other = try #require(Self.table.held(age, look))
                #expect(own.kind == other.kind && own.frames == other.frames && own.road == other.road, "\(age) \(posture)")
                #expect(Self.table.isLook(look) && !Self.table.isLook(posture) && Self.table.look(age, look) == nil)
                for touch in 1...4 {
                    #expect(Self.table.answers.contains { $0.on == look && $0.touch == touch && $0.ages.contains(age) }, "\(age) \(look) \(touch)")
                }
            }
            for posture in [DrawnFigurePosture.run, .knees, .sleep] { #expect(Self.table.look(age, posture) == nil) }
        }
    }

    @Test("the toggle's other state on its lanes, every timer up to a tenth late by itself: wherever he can be covered he is seen on it, and where he looks at us there is one of him; within its texts, in a box no wider than high")
    func onItsLanes() throws {
        #expect(Self.seen.clashes == [])
        var most: [String: (texts: Int, bytes: Int)] = [:]
        for age in FigureAgeLevel.allCases {
            for posture in Self.postures {
                for part in Self.parts(age, posture, quarters: 12) {
                    let looks = try #require(DrawnFigureLooks(part.minute, clips: Self.table), "\(age) \(posture)")
                    let what = "\(age) \(posture) at \(part.at): \(looks.stays)"
                    #expect(Self.seen.faults(looks, over: part.minute) == [], "\(what)")
                    #expect(Self.seen.faults(looks, over: part.minute, late: false) == [], "\(what)")
                    #expect(looks.texts <= DrawnFigureLooks.textsAtMost && looks.box.widthPx <= looks.box.heightPx, "\(what)")
                    #expect(looks.sampledFonts.count == Set(looks.stays.map(\.posture)).count)
                    let key = "\(age) \(posture)"
                    most[key] = (max(most[key]?.texts ?? 0, looks.texts), max(most[key]?.bytes ?? 0, looks.bytes))
                    // A stay in a posture that has a look is one of its stays, or shorter than a look is worth.
                    for stretch in part.minute.stretches where stretch.act == nil && Self.table.look(age, stretch.posture) != nil && stretch.frames >= DrawnFigureLooks.least {
                        #expect(looks.stays.contains { $0.holds(stretch.begins) && $0.holds(stretch.begins + stretch.frames - 1) }, "\(what)")
                    }
                }
            }
        }
        for (key, value) in most.sorted(by: { $0.key < $1.key }) { print("looks, \(key): at most \(value.texts) texts, \(value.bytes / 1_000_000) MB") }
    }

    /// What a finger finds and what the timeline shows that answers it, for touches at every `every`-th tenth of the minute.
    private func answers(every: Int, delays: [Int], quarters: Int) throws {
        var touches = 0
        var looked = 0
        /// While he looks when the timeline is made: how often he goes on to a clip, because the timeline may be on the screen only after that, and
        /// how often he does not, because the phone would not draw an answer after it.
        var begun: (goesOn: Int, stays: Int) = (0, 0)
        var least: [String: Int] = [:]
        /// Where he comes out of a clip and only then looks: how often he says what the row has for him, and how often the phone would not draw it.
        var late: (own: Int, other: Int) = (0, 0)
        for age in FigureAgeLevel.allCases {
            for posture in Self.postures {
                let programme = Self.programme()
                let mood = DrawnFigureMood(age: age, posture: posture)
                let parts: [Part] = Self.parts(age, posture, quarters: quarters)
                for (index, part) in parts.enumerated() {
                    let looks: [DrawnFigureLooks.Stay] = DrawnFigureLooks.stays(of: part.minute, clips: Self.table)
                    /// What the toggle's other state shows at each tenth of the minute, asked once for all the touches in it.
                    let brought: [DrawnFigureLanesSeen.Picture] = (0..<DrawnFigureMinute.frames).map { tenth in
                        Self.seen.picture(DrawnFigureLooks.due(at: tenth, in: part.minute, clips: Self.table))
                    }
                    // While it is on the screen; the last one goes round.
                    let gone: Int = index + 1 < parts.count ? min(parts[index + 1].at, part.at + 620) : part.at + 620
                    for touched in stride(from: part.at + 20 + index % every, to: gone, by: every) {
                        for (number, delay) in delays.enumerated() {
                            let now: Int = touched + delay
                            let row: Int = 1 + (touched + number) % 4
                            let what = "\(age) \(posture), touch \(row) at \(touched % 600), the timeline \(delay) tenths later"
                            let best = try #require(programme.meetings(in: part, touched: touched, now: now).first, "\(what)")
                            let (answer, met) = try #require(programme.answered(row: row, touched: touched, now: now, shown: part, mood: mood), "\(what)")
                            #expect(answer.at == now && answer.minute.isWithinBudget, "\(what)")
                            touches += 1

                            // From its coming to the answer: at every tenth the picture the toggle's other state shows, unless that goes on to a clip
                            // that he does not begin, because he is looking at us: never one of the time a new timeline may take to be seen.
                            #expect(met.at >= max(touched + Self.table.touch.soonest, now + Self.table.touch.margin), "\(what)")
                            let first: Int? = (now..<met.at).first { tenth in
                                brought[DrawnFigureMinute.inMinute(tenth)] != Self.seen.picture(answer.minute.due(at: tenth))
                            }
                            let look: DrawnFigureLooks.Stay? = looks.first { $0.holds(now) }
                            if look != nil { looked += 1 }
                            if let first {
                                #expect(part.minute.stretch(at: first)?.act != nil && !looks.contains { $0.holds(first) }, "\(what): apart at \(first - now)")
                                #expect(Self.table.isLook(answer.minute.posture(at: first)), "\(what): apart at \(first - now)")
                                #expect(first - 1 > now + Self.table.touch.margin || met != best, "\(what): apart at \(first - now)")
                            }
                            if look != nil, met != best { begun.stays += 1 }
                            if look != nil, met.steps.contains(where: { if case .act = $0 { true } else { false } }) { begun.goesOn += 1 }

                            // Then the answer: every change of posture is a clip of the table, but for the head that turns to us, or away to the clip he
                            // begins, where the other state has it.
                            #expect(answer.minute.posture(at: met.at) == met.posture, "\(what)")
                            var was: DrawnFigurePosture?
                            for stretch in answer.minute.stretches {
                                if let was, was != stretch.posture {
                                    let at: Int = now + DrawnFigureMinute.inMinute(stretch.begins - now)
                                    let turnsToUs: Bool = Self.table.look(age, was) == stretch.posture && looks.contains { $0.begins == stretch.begins }
                                    let turnsAway: Bool = Self.table.look(age, stretch.posture) == was && stretch.act != nil
                                        && looks.contains { DrawnFigureMinute.inMinute($0.begins + $0.frames - stretch.begins) == 0 }
                                    #expect(at <= met.at && (turnsToUs || turnsAway), "\(what)")
                                }
                                was = stretch.act.flatMap { Self.table.clip(age, $0)?.to } ?? stretch.posture
                            }
                            let said: String = answer.minute.stretches.compactMap { $0.act?.rawValue }.filter { !$0.lowercased().contains("blink") }.joined(separator: " ")
                            least["\(age) \(posture) \(row): \(said)", default: 0] += 1
                            // Looking at us he says what the table's row has for him and nothing else; he sets off again there or in the day's next part.
                            if Self.table.isLook(met.posture) {
                                let own: DrawnFigureAnswer = try #require(Self.table.answers.first { $0.on == met.posture && $0.touch == row && $0.ages.contains(age) }, "\(what)")
                                let acts: [String] = own.steps.compactMap { if case .act(let action) = $0, action != Self.start { action.rawValue } else { nil } }
                                let isOwn: Bool = (" " + said + " ").contains(" " + acts.joined(separator: " ") + " ")
                                if look != nil { #expect(isOwn, "\(what): \(said)") } else if isOwn { late.own += 1 } else { late.other += 1 }
                            }
                        }
                    }
                }
            }
        }
        print("\(touches) touches, \(looked) while he looks when the timeline is made; just before a clip: \(begun.goesOn) finish it first, "
            + "\(begun.stays) do not begin it")
        print("out of a clip and then looking at us he says what the row has \(late.own) times, \(late.other) times what the phone still draws")
        for (key, count) in least.sorted(by: { $0.key < $1.key }) { print("  \(key): \(count)") }
    }

    @Test("a finger in the middle of a minute, the new timeline made 0.3 to 4 seconds later: from there to the answer it shows at every tenth what the toggle's other state shows, and then he answers by the table's clips")
    func inOneBreath() throws {
        try answers(every: 31, delays: [3, 9, 17, 40], quarters: 1)
    }

    @Test("the same for a finger at every tenth of a minute", .slowGate)
    func inOneBreathAtEveryTenth() throws {
        try answers(every: 1, delays: [3, 5, 8, 12, 17, 23, 31, 40], quarters: 2)
    }
}
