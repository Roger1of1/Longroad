import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// His day (26 December 2026, D-UI-31; docs/handoffs/living-widget.md, "The day"), on the table that is in the widget: whatever his age, his
/// state and the hour, every part of it can be drawn, nothing jumps where one part follows another, and a touch is answered at once.
@Suite("The living widget: his day")
struct DrawnFigureProgrammeTests {

    /// The widget's own table (another one: LONGROAD_DRAWN_CLIPS).
    static let table: DrawnFigureClips = {
        let root = (0..<3).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let other: URL? = ProcessInfo.processInfo.environment["LONGROAD_DRAWN_CLIPS"].map { URL(fileURLWithPath: $0) }
        let file: URL = other ?? root.appendingPathComponent("Widget/DrawnFigure/drawn-clips.json")
        // swiftlint:disable:next force_try
        return try! DrawnFigureClips(json: Data(contentsOf: file))
    }()
    private static let seen = DrawnFigureLanesSeen(table)
    private static let seattle: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }()
    /// The start of a half hour, a second before it: 26 December 2026, midnight in Seattle.
    private static let midnight: Int = 17_982_720_000 + 8 * 36_000

    private typealias Moment = DrawnFigureProgramme.Moment
    private typealias Part = DrawnFigureProgramme.Part

    private static func programme(_ clips: DrawnFigureClips = table, isLight: Bool = false) -> DrawnFigureProgramme {
        DrawnFigureProgramme(clips: clips, calendar: seattle, isLight: isLight)
    }

    /// Everything he can be like with what is drawn (what he only does while a finger is on him is no state of his).
    private static let moods: [DrawnFigureMood] = FigureAgeLevel.allCases.flatMap { age in
        DrawnFigurePosture.allCases.filter { table.held(age, $0) != nil && !table.isLook($0) }.flatMap { posture in
            [false, true].map { DrawnFigureMood(age: age, posture: posture, isTired: $0) }
        }
    }

    /// What is wrong with the parts: over the budget, or another picture on either side of a change, from a second before it to ten after it.
    private func faults(_ parts: [Part], _ what: String) -> [String] {
        var found: [String] = parts.filter { !$0.minute.isWithinBudget }.map { "\(what): \($0.minute.texts) texts, \($0.minute.bytes) bytes at \($0.at)" }
        for (one, next) in zip(parts, parts.dropFirst()) {
            if next.at <= one.at { found.append("\(what): \(next.at) after \(one.at)") }
            for tenth in next.at - 10...next.at + 100 {
                let (before, after) = (one.minute.due(at: tenth), next.minute.due(at: tenth))
                guard before.pack != after.pack || before.picture != after.picture else { continue }
                found.append("\(what): at \(tenth - next.at) from the change at \(next.at) \(before) and \(after)")
                break
            }
        }
        return found
    }

    @Test("every age and state, days through the year with the clocks' changes among them: each part within what the phone draws, each change unseen",
          arguments: [false, true])
    func wholeDays(isLight: Bool) {
        #expect(!Self.moods.isEmpty)
        var laid: [DrawnFigureMinute] = []
        // Days 7 weeks apart, and the two on which Seattle's clocks change in 2027.
        let days: [Int] = stride(from: 0, to: 365, by: 49).map { $0 } + [78, 316]
        for (index, mood) in Self.moods.enumerated() {
            let programme = Self.programme(isLight: isLight)
            for day in [days[index % days.count], days[(index + 4) % days.count]] {
                let start: Int = Self.midnight + day * 864_000
                var now: Int = start
                while now < start + 864_000 {
                    let course = programme.course(from: now, until: now + 72_000, moments: [Moment(at: now, mood: mood)], atMost: 8)
                    #expect(faults(course.parts, "\(mood), day \(day)") == [])
                    #expect(!isLight || course.parts.allSatisfy(\.minute.isLight), "\(mood), day \(day): \(course.parts.map(\.minute.texts)) texts")
                    #expect(course.parts.count <= 8 && course.parts.last?.minute.isRound == true && course.ends > now)
                    laid += course.parts.map(\.minute)
                    guard course.ends > now else { Issue.record("nothing laid: \(mood) \(day) \(now - start) ends \(course.ends - now) parts \(course.parts.count) \(course.parts.first?.minute.stretches ?? []) \(programme.course(from: now - 9_000, until: now + 72_000, moments: [Moment(at: 0, mood: mood)], atMost: 40).parts.map { $0.at - now })"); return }
                    now = course.ends
                }
            }
        }
        // And on their lanes, every timer late by itself: of every hundredth.
        for minute in stride(from: 0, to: laid.count, by: 97).map({ laid[$0] }) {
            #expect(Self.seen.faults(minute) == [], "\(minute.age) \(minute.stretches)")
        }
    }

    /// A day as the widget has it: he wakes at six, walks, sits from eight on, sleeps from eleven on.
    private func day(_ age: FigureAgeLevel, isTired: Bool = false) -> [Moment] {
        func mood(_ posture: DrawnFigurePosture) -> DrawnFigureMood {
            DrawnFigureMood(age: age, posture: Self.table.held(age, posture) == nil ? .seat : posture, isTired: isTired)
        }
        return [(0, DrawnFigurePosture.sleep), (6, .walk), (20, .seat), (23, .sleep), (30, .walk)].map { hour, posture in
            Moment(at: Self.midnight + hour * 36_000, mood: mood(posture))
        }
    }

    @Test("asleep, up, walking, sitting, asleep: he goes from one to the next by himself wherever it is drawn, and nothing jumps")
    func fromOneToTheNext() {
        for age in [FigureAgeLevel.middle, .old] {
            let programme = Self.programme()
            let course = programme.course(from: Self.midnight, until: Self.midnight + 30 * 36_000 + 6_000, moments: day(age), atMost: 400)
            #expect(faults(course.parts, "\(age)") == [])
            let acts: [String] = course.parts.flatMap { $0.minute.stretches.compactMap { $0.act?.rawValue } }
            for name in ["wake", "rise", "start", "stop", "sit", "doze"] { #expect(acts.contains(name), "\(age) \(name)") }
            for (hour, posture) in [(3, DrawnFigurePosture.sleep), (12, .walk), (21, .seat), (24, .sleep)] {
                let shown = course.parts.last { $0.at <= Self.midnight + hour * 36_000 + 4_000 }
                #expect(shown?.minute.stretches.first?.posture == posture, "\(age) at \(hour)")
            }
        }
        // The child gets up and sits down only when that is drawn: until then the picture changes between two entries.
        let child = Self.programme().course(from: Self.midnight, until: Self.midnight + 24 * 36_000, moments: day(.child), atMost: 400)
        #expect(child.parts.allSatisfy { $0.minute.isWithinBudget })
    }

    @Test("whenever the widget is asked, the same moment shows the same: the day does not depend on when a timeline was made")
    func theSameDay() {
        let moments: [Moment] = day(.middle)
        let whole = Self.programme().course(from: Self.midnight + 60_000, until: Self.midnight + 864_000, moments: moments, atMost: 300)
        for begins in stride(from: Self.midnight + 100_000, to: Self.midnight + 760_000, by: 47_171) {
            let part = Self.programme().course(from: begins, until: begins + 72_000, moments: moments, atMost: 8)
            for tenth in stride(from: begins + 700, to: part.ends, by: 997) {
                let (one, other) = (whole.parts.last { $0.at <= tenth }, part.parts.last { $0.at <= tenth })
                #expect(one?.minute.due(at: tenth).pack == other?.minute.due(at: tenth).pack, "\(tenth) from \(begins)")
                #expect(one?.minute.due(at: tenth).picture == other?.minute.due(at: tenth).picture, "\(tenth) from \(begins)")
            }
        }
    }

    @Test("scenes: only his own, in their hours, a tired one on a tired day alone, not again before their time, and never twice in a row while there is another")
    func scenes() {
        for mood in Self.moods {
            let programme = Self.programme()
            let may: [DrawnFigureScene] = Self.table.scenes.filter { $0.on == mood.posture && $0.ages.contains(mood.age) }
            var last: [String: Int] = [:]
            var before: String?
            for spell in 0..<48 {
                let index: Int = Self.midnight / 18_000 + spell
                let choice = programme.choice(spell: index, mood: mood)
                let hour: Int = Self.seattle.component(.hour, from: Date(timeIntervalSince1970: Double(index) * 1_800))
                for laid in [choice.first, choice.second, choice.own].compactMap({ $0 }) {
                    guard let scene = may.first(where: { $0.name == laid.name }) else {
                        Issue.record("\(mood): \(laid.name) is not theirs")
                        continue
                    }
                    #expect(scene.days.contains(mood.isTired ? .tired : .fine) && scene.hours[0] <= hour && hour < scene.hours[1], "\(laid.name)")
                    // A new chain begins with the UTC day.
                    if let used = last[laid.name], index % 48 > used % 48 { #expect((index - used) * 30 > scene.cooldown, "\(laid.name)") }
                    last[laid.name] = index
                }
                #expect(choice.first == nil || choice.first?.name != choice.second?.name)
                if may.filter({ $0.weight > 0 && $0.cooldown == 0 && !$0.comesOnce && $0.hours[0] <= hour && hour < $0.hours[1] }).count > 2, index % 48 > 0 {
                    #expect(choice.first == nil || choice.first?.name != before, "\(mood) spell \(spell): \(before ?? "")")
                }
                before = choice.second?.name ?? choice.first?.name
            }
        }
    }

    /// The longest he keeps still in `posture` on a day he is in `mood`, in tenths of a second: nothing changes on the screen but his eyelids, which
    /// nobody sees there.
    static func stillAtMost(_ mood: DrawnFigurePosture, in posture: DrawnFigurePosture, isLight: Bool = false) -> Int {
        switch posture {
        case .seat: 245
        case .sleep: 320
        case .stand where mood == .stand: 280
        default: 135
        }
    }

    struct Still {
        var tenths: Int
        var at: Int
    }

    /// How long he keeps still at most in each posture in `parts`, the last of which goes on for two minutes, and when that begins.
    static func still(_ parts: [DrawnFigureProgramme.Part]) -> [DrawnFigurePosture: Still] {
        /// What is due but for his eyelids.
        func seen(_ minute: DrawnFigureMinute, _ tenth: Int) -> String {
            let due = minute.due(at: tenth)
            let isBlink: Bool = table.rests.values.contains { $0.blink == due.pack.action }
            return isBlink ? "\(minute.posture(at: tenth)) 0" : "\(due.pack.action.rawValue) \(due.picture)"
        }
        var longest: [DrawnFigurePosture: Still] = [:]
        var before: String?
        var since: Int = parts.first?.at ?? 0
        for (index, part) in parts.enumerated() {
            let ends: Int = index + 1 < parts.count ? parts[index + 1].at : part.at + 2 * DrawnFigureMinute.frames
            var tenth: Int = part.at
            while tenth < ends {
                // The minute comes again and again: two of them, and what is left over at the end.
                if tenth == part.at + 2 * DrawnFigureMinute.frames {
                    let skipped: Int = (ends - tenth) / DrawnFigureMinute.frames * DrawnFigureMinute.frames
                    tenth += skipped
                    since += skipped
                    guard tenth < ends else { break }
                }
                let now: String = seen(part.minute, tenth)
                if now != before { since = tenth }
                let posture: DrawnFigurePosture = part.minute.posture(at: tenth)
                if tenth - since > longest[posture]?.tenths ?? 0 { longest[posture] = Still(tenths: tenth - since, at: since) }
                before = now
                tenth += 1
            }
        }
        return longest
    }

    @Test("he is never still: whatever his age, his state and the hour, no more seconds go by than `stillAtMost` says in which nothing but his eyelids moves",
          arguments: [false, true])
    func neverStill(isLight: Bool) {
        for mood in Self.moods {
            let programme = Self.programme(isLight: isLight)
            let start: Int = Self.midnight + 5 * 864_000 - 10
            let course = programme.course(from: start, until: start + 864_000, moments: [Moment(at: start, mood: mood)], atMost: 400)
            #expect(course.ends >= start + 864_000)
            for (posture, found) in Self.still(course.parts) {
                let clock: Double = Double(found.at - Self.midnight) / 36_000
                let atMost: Int = Self.stillAtMost(mood.posture, in: posture, isLight: isLight)
                #expect(found.tenths <= atMost, "\(mood), \(posture): \(Double(found.tenths) / 10) s from \(clock) h on")
            }
        }
    }

    @Test("wherever he keeps still there are two scenes in every minute, whatever the hour", arguments: [false, true])
    func twoScenes(isLight: Bool) {
        for mood in Self.moods where Self.table.held(mood.age, mood.posture)?.kind == .rest {
            let programme = Self.programme(isLight: isLight)
            for spell in 0..<48 {
                let choice = programme.choice(spell: Self.midnight / 18_000 + spell, mood: mood)
                #expect(choice.first != nil && choice.second != nil, "\(mood), spell \(spell): \(choice.first?.name ?? "") \(choice.second?.name ?? "")")
            }
        }
    }

    @Test("a touch: he answers at the first join far enough after it and after the timeline is made (`touch.soonest`, `touch.margin`), in one breath with what is on the screen since the finger touched him, and goes back to his day; six in a row, slow and quick, are each answered")
    func answers() throws {
        var dice = SplitMix(seed: 31)
        let rule: DrawnFigureTouchRule = Self.table.touch
        for mood in Self.moods where !Self.table.answers.filter({ $0.on == mood.posture && $0.ages.contains(mood.age) }).isEmpty {
            let programme = Self.programme()
            for touch in 0..<12 {
                let start: Int = Self.midnight + 400_000 + dice.next(200_000)
                let moments: [Moment] = [Moment(at: 0, mood: mood)]
                var shown: Part = programme.course(from: start, until: start + 1, moments: moments, atMost: 1).parts[0]
                var said: [String] = []
                var touched: Int = start
                for row in 1...6 {
                    let now: Int = touched + 1 + dice.next(6)
                    guard let (answer, met) = programme.answered(row: row, touched: touched, now: now, shown: shown, mood: mood) else {
                        let doing: [String] = shown.minute.stretches.map { "\($0.begins)+\($0.frames) \($0.posture) \($0.act?.rawValue ?? "-")" }
                        Issue.record("\(mood), touch \(row) at \(touched % 600): no answer over \(doing)")
                        break
                    }
                    let what = "\(mood), touch \(row) of \(touch) at \(touched)"
                    #expect(answer.at == now && answer.minute.isWithinBudget, "\(what)")
                    // Until the answer begins he goes on with what the toggle shows since the touch; but he begins no clip while he looks at us,
                    // unless this timeline may come too late for that.
                    let join: Int = met.at
                    #expect(join >= max(touched + rule.soonest, now + rule.margin), "\(what)")
                    let apart: Int? = (now..<join).first { tenth in
                        Self.seen.picture(DrawnFigureLooks.due(at: tenth, in: shown.minute, clips: Self.table)) != Self.seen.picture(answer.minute.due(at: tenth))
                    }
                    if let apart {
                        #expect(shown.minute.stretch(at: apart)?.act != nil && Self.table.isLook(answer.minute.posture(at: apart)), "\(what)")
                    }
                    if let act = answer.minute.stretch(at: join)?.act { said.append(act.rawValue) }
                    // Then the day goes on by itself.
                    let after = programme.course(from: now, until: now + 72_000, moments: moments, shown: answer, atMost: 8)
                    // (A stand-in's one look can fall on his own blink: the same pictures, another minute.)
                    let kept: Bool = (now..<join + 20).allSatisfy { tenth in
                        let part: Part? = after.parts.last { $0.at <= tenth }
                        return part.map { $0.minute.due(at: tenth) == answer.minute.due(at: tenth) } ?? false
                    }
                    #expect(kept && after.parts.count > 1, "\(what)")
                    #expect(faults(after.parts, what) == [])
                    if touch == 0 { #expect(Self.seen.faults(answer.minute) == [], "\(what)") }
                    shown = answer
                    // Again at once, or some seconds later.
                    touched = now + (touch % 3 == 2 ? 3 + dice.next(12) : 20 + dice.next(90))
                }
                #expect(said.count == 6 || mood.posture == .run || mood.posture == .knees, "\(mood): \(said)")
            }
        }
    }

    @Test("every age is answered walking and sitting, and asleep where he can open his eyes")
    func everyoneAnswers() {
        for age in FigureAgeLevel.allCases {
            for posture in [DrawnFigurePosture.walk, .seat] {
                #expect(Self.table.answers.contains { $0.on == posture && $0.ages.contains(age) }, "\(age) \(posture)")
            }
            if Self.table.held(age, .sleep) != nil { #expect(Self.table.answers.contains { $0.on == .sleep && $0.ages.contains(age) }, "\(age)") }
        }
    }

    @Test("a scene that comes once is played though the system comes too late for its half hour, once, in one breath with what is on the screen; not where the last timeline has laid it, and not where nobody knows")
    func lateForAScene() throws {
        /// How often he stops and sits down in what begins before `end`. (Where he sits he may get up and sit down again.)
        func sits(_ parts: [Part], before end: Int) -> Int {
            parts.count { part in
                let acts: [String] = part.minute.stretches.compactMap { $0.act?.rawValue }
                return part.at < end && acts.contains("stop") && acts.contains("sit")
            }
        }
        var played = 0
        for age in [FigureAgeLevel.middle, .old] {
            let programme = Self.programme()
            let mood = DrawnFigureMood(age: age, posture: .walk)
            // Four days, from eight to ten.
            let spells: [Int] = [0, 1, 2, 3].flatMap { day in (16..<44).map { Self.midnight / 18_000 + 48 * day + $0 } }
            for spell in spells {
                guard programme.choice(spell: spell, mood: mood).own != nil else { continue }
                let begins: Int = spell * 18_000 - 10
                let over: Int = begins + 18_000
                let earlier = programme.course(from: begins - 4_000, until: begins, moments: [Moment(at: 0, mood: mood)], atMost: 8)
                let shown = try #require(earlier.parts.last)
                #expect(earlier.ends == begins)
                for late in [1, 9, 11, 14, 20, 90, 605, 1_830] {
                    let now: Int = begins + late
                    let what = "\(age), spell \(spell), \(late) tenths late"
                    func next(_ shown: Part, laid: Int?, at now: Int) -> DrawnFigureProgramme.Course {
                        programme.course(from: now, until: now + 18_000, moments: [Moment(at: now, mood: mood)], shown: shown, laid: laid, atMost: 8)
                    }
                    let course = next(shown, laid: earlier.ends, at: now)
                    #expect(sits(course.parts, before: over) == 1, "\(what)")
                    let first = try #require(course.parts.first)
                    let isAlike: Bool = (now...now + DrawnFigureProgramme.drawn).allSatisfy { first.minute.due(at: $0) == shown.minute.due(at: $0) }
                    #expect(first.at == now && isAlike, "\(what): another picture than on the screen")
                    #expect(faults(course.parts, what) == [])
                    played += 1
                    // The app writes while he sits, and when he walks again: he sat, and does not sit down once more.
                    for (index, part) in course.parts.enumerated() where part.at > now && part.at < over && part.minute.isRound {
                        let later: Int = part.at + 40
                        let again = next(part, laid: course.ends, at: later)
                        #expect(sits(again.parts, before: over) == 0, "\(what), asked again in part \(index)")
                    }
                    #expect(sits(next(shown, laid: over, at: now).parts, before: over) == 0, "\(what): the last timeline has laid it")
                    #expect(sits(next(shown, laid: nil, at: now).parts, before: over) == 0, "\(what): an older build's record")
                }
            }
        }
        // (The more scenes a table has, the rarer this one is: 40 cases with the forty-three actions of 26 December, over 50 without.)
        #expect(played >= 24, "\(played)")
    }

    @Test("a rest blinks at the same tenths in every minute, so the parts of a day agree: every two to five seconds, on four sets of lanes at most")
    func blinks() {
        for age in FigureAgeLevel.allCases {
            for posture in [DrawnFigurePosture.stand, .seat] {
                let moments: [Int] = Self.programme().blinks(age, posture)
                guard !moments.isEmpty else { continue }
                #expect(Set(moments.map { $0 % 60 }).count <= 4)
                let gaps: [Int] = zip(moments, moments.dropFirst() + [moments[0] + 300]).map { $1 - $0 }
                #expect(gaps.allSatisfy { (20...55).contains($0) }, "\(age) \(posture): \(gaps)")
            }
        }
    }
}
