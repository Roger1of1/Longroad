import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP4 Step B freshness check (`CurrentEnergyFreshness`; rules fixed before any stored answer is read).
@Suite("LP4: freshness check of explicit energy answers")
struct CurrentEnergyFreshnessTests {

    private typealias F = EnergyFixtures

    private static func episode(_ start: Date, _ end: Date) -> SleepEpisode { SleepEpisode(start: start, end: end) }

    /// Day 0: a corrected 09:00 answer, pairs at 57 min and 2.5 h, a pair split by a nap, a pair over 6 h. Day 1: a 3.5 h pair.
    /// Day 0 23:00 and day 1 08:00 lie in different scene days, so they never pair.
    private static let answers: [CurrentEnergyReport] = [
        F.report(4, at: F.at(9), id: "a"), F.report(2, at: F.at(9, 3), id: "b"),
        F.report(4, at: 10, id: "c"), F.report(2, at: F.at(12, 30), id: "d"),
        F.report(3, at: 14, id: "e"), F.report(5, at: 21, id: "f"),
        F.report(1, at: 23, id: "g"),
        F.report(3, at: F.at(8, day: 1), id: "h"), F.report(3, at: F.at(11, 30, day: 1), id: "i"),
        F.report(7, at: F.at(12, day: 1), id: "invalid"),
    ]
    private static let sleeps = [episode(F.at(13), F.at(13, 20)), episode(F.at(23, 30), F.at(31))]

    @Test("Pairs: corrections merged, sleep-split and cross-day pairs excluded, over 6 h counted but not tabled")
    func pairs() {
        let report = CurrentEnergyFreshness.report(answers: Self.answers, sleeps: Self.sleeps, calendar: F.calendar)
        #expect(report.answers == 8 && report.corrections == 1)
        #expect(report.sceneDays == 2 && report.daysWithAnswers == 2)
        // Day 0: (09:03, 10:00), (10:00, 12:30), (14:00, 21:00) over 6 h, (21:00, 23:00); (12:30, 14:00) is split by the nap.
        // Day 1: (08:00, 11:30).
        #expect(report.pairs == 5 && report.pairsBeyond6Hours == 1)
        let rows = Dictionary(uniqueKeysWithValues: report.rows.map { ($0.bucket, $0) })
        // ≤ 90 min: (09:03 → 10:00) 57 min, 2 → 4 (low → high, error 2); (21:00 → 23:00) is 2 h, not here.
        #expect(rows[.upTo90Minutes]?.hold == .init(pairs: 1, exactMatches: 0, absoluteErrorSum: 2))
        #expect(rows[.upTo90Minutes]?.fade == rows[.upTo90Minutes]?.hold, "no fade within 90 minutes")
        // 90 min–3 h: (10:00 → 12:30) 4 → 2 and (21:00 → 23:00) 5 → 1: hold errors 2 + 2; fade moves high to mid: 1 + 1.
        #expect(rows[.upTo3Hours]?.hold == .init(pairs: 2, exactMatches: 0, absoluteErrorSum: 4))
        #expect(rows[.upTo3Hours]?.fade == .init(pairs: 2, exactMatches: 0, absoluteErrorSum: 2))
        // 3–6 h: day 1 (08:00 → 11:30) 3 → 3: both rules match (mid stays mid).
        #expect(rows[.upTo6Hours]?.hold == .init(pairs: 1, exactMatches: 1, absoluteErrorSum: 0))
        #expect(rows[.upTo6Hours]?.fade == .init(pairs: 1, exactMatches: 1, absoluteErrorSum: 0))
        #expect(rows[.upTo3Hours]?.hold.exactMatchRate == 0 && rows[.upTo3Hours]?.fade.meanAbsoluteError == 1)
        #expect(!report.isReadable, "4 tabled pairs < 20: the defaults stand, only the counts are recorded")
    }

    @Test("Coverage: shown until validity, the next answer, the next sleep or 04:00; waking time excludes recorded sleep")
    func coverage() {
        let answers = [F.report(3, at: 9), F.report(4, at: 10), F.report(2, at: 14)]
        let sleeps = [Self.episode(F.at(-1), F.at(7)), Self.episode(F.at(13), F.at(13, 20)), Self.episode(F.at(23), F.at(31))]
        let report = CurrentEnergyFreshness.report(answers: answers, sleeps: sleeps, calendar: F.calendar)
        let shown = Dictionary(uniqueKeysWithValues: report.coverage.map { ($0.window, $0.shownSeconds) })
        // 90 min: 09:00–10:00, 10:00–11:30, 14:00–15:30 = 4 h. 3 h: 1 h + 3 h (to the nap) + 3 h = 7 h. Until sleep: 1 + 3 + 9 = 13 h.
        #expect(shown[.ninetyMinutes] == TimeInterval(4 * 3_600))
        #expect(shown[.threeHours] == TimeInterval(7 * 3_600))
        #expect(shown[.untilNextSleep] == TimeInterval(13 * 3_600))
        // Scene day 04:00–04:00 minus sleep 04:00–07:00, 13:00–13:20, 23:00–04:00 = 15 h 40 min. (A typed constant: the sum
        // inside the closure took about 3.2 s in the Linux type checker, tools/linux-check/typecheck-time.py.)
        let waking: TimeInterval = 15 * 3_600 + 40 * 60
        #expect(report.coverage.allSatisfy { $0.wakingSeconds == waking })
        #expect(report.coverage.first { $0.window == .untilNextSleep }?.share == 46_800.0 / 56_400.0)
    }

    @Test("Days without answers inside the span count as waking time with nothing shown")
    func emptyDaysCount() {
        let answers = [F.report(3, at: 9), F.report(3, at: F.at(9, day: 2))]
        let report = CurrentEnergyFreshness.report(answers: answers, sleeps: [], calendar: F.calendar)
        #expect(report.sceneDays == 3 && report.daysWithAnswers == 2)
        #expect(report.coverage.allSatisfy { $0.wakingSeconds == 3 * 86_400 })
        #expect(report.coverage.first { $0.window == .threeHours }?.shownSeconds == TimeInterval(2 * 3 * 3_600))
    }

    @Test("Readable from 20 tabled pairs; input order never matters; no answers gives an empty, unreadable report")
    func readableAndOrder() {
        var many: [CurrentEnergyReport] = []
        for day in 0..<10 {
            many.append(F.report(2, at: F.at(9, day: day)))
            many.append(F.report(4, at: F.at(10, day: day)))
            many.append(F.report(4, at: F.at(12, day: day)))
        }
        let report = CurrentEnergyFreshness.report(answers: many, sleeps: [], calendar: F.calendar)
        #expect(report.pairs == 20 && report.isReadable)
        #expect(CurrentEnergyFreshness.report(answers: many.reversed(), sleeps: [], calendar: F.calendar) == report)
        let shuffled = CurrentEnergyFreshness.report(answers: Self.answers.reversed(), sleeps: Self.sleeps.reversed(), calendar: F.calendar)
        #expect(shuffled == CurrentEnergyFreshness.report(answers: Self.answers, sleeps: Self.sleeps, calendar: F.calendar))
        let empty = CurrentEnergyFreshness.report(answers: [], sleeps: Self.sleeps, calendar: F.calendar)
        #expect(empty.pairs == 0 && empty.sceneDays == 0 && !empty.isReadable)
        #expect(empty.rows.allSatisfy { $0.hold.exactMatchRate == nil })
        #expect(empty.coverage.allSatisfy { $0.share == nil })
    }
}

/// `SceneHorizon`: the scene-day boundary (local 04:00) shared by the app and the widget.
@Suite("LP4: scene-day horizon")
struct SceneHorizonTests {

    private typealias F = EnergyFixtures

    @Test("after: the first 04:00 strictly after; dayStart: the latest 04:00 at or before")
    func fixedOffset() {
        #expect(SceneHorizon.after(F.at(10), calendar: F.calendar) == F.at(28))
        #expect(SceneHorizon.after(F.at(23, 59), calendar: F.calendar) == F.at(28))
        #expect(SceneHorizon.after(F.at(25), calendar: F.calendar) == F.at(28))
        #expect(SceneHorizon.after(F.at(4), calendar: F.calendar) == F.at(28), "strictly after")
        #expect(SceneHorizon.dayStart(containing: F.at(10), calendar: F.calendar) == F.at(4))
        #expect(SceneHorizon.dayStart(containing: F.at(4), calendar: F.calendar) == F.at(4))
        #expect(SceneHorizon.dayStart(containing: F.at(3, 59), calendar: F.calendar) == F.at(-20))
        #expect(SceneHorizon.dayStart(containing: F.at(26, 30), calendar: F.calendar) == F.at(4))
    }

    @Test("Across a daylight-saving change the scene day is 23 or 25 hours and both ends stay at local 04:00")
    func daylightSaving() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        // 8 March 2026: clocks go forward at 02:00 local. 10:00 on 7 March (EST, −5 h) is 15:00 UTC.
        let saturday = Date(timeIntervalSince1970: 1_772_895_600)
        let sunday4am = SceneHorizon.after(saturday, calendar: calendar)
        #expect(calendar.component(.hour, from: sunday4am) == 4)
        let mondayNoon = sunday4am.addingTimeInterval(32 * 3_600)
        let monday4am = SceneHorizon.after(sunday4am, calendar: calendar)
        #expect(monday4am.timeIntervalSince(sunday4am) == 24 * 3_600)
        #expect(SceneHorizon.dayStart(containing: mondayNoon, calendar: calendar) == monday4am)
        let saturday4am = SceneHorizon.dayStart(containing: saturday, calendar: calendar)
        #expect(sunday4am.timeIntervalSince(saturday4am) == 23 * 3_600)
    }
}
