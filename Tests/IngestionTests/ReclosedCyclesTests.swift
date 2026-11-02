import Foundation
import Testing
import VitalsCore
@testable import Ingestion

/// The earlier cycles of the Apple night reader's daily page (1 November 2026, `ReclosedCycles`; through the store and the
/// coordinator: `AppleNightlyReaderTests`). Pure, so it runs on Linux. Night k starts at hour 23 + 24k, as in
/// `AppleNightlyReaderTests`; its cycle is "aw-k".
@Suite("Apple night reader: the re-closed cycles the daily page carries")
struct ReclosedCyclesTests {

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3_600) }

    private static func cycle(_ k: Int, start: Double? = nil, end: Double?, stamp: Double) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID("aw-\(k)"), start: h(start ?? 23 + 24 * Double(k)), end: end.map(h), timezoneOffset: 0,
            strain: nil, scoreState: .scored, updatedAt: h(stamp)
        )
    }

    /// Mornings at hours 32 and 56 settled, 80 was missed, and at 104 the 72-hour read finds night 1's onset moved from 47 to 46.
    private static let assembled = [
        cycle(0, end: 46, stamp: 104), cycle(1, start: 46, end: 71, stamp: 104), cycle(2, end: 95, stamp: 104),
        cycle(3, end: nil, stamp: 104),
    ]

    @Test("The cycle before the latest two stored open (a missed morning): no earlier cycle joins the page, even a re-closed one, so the catch-up still sees the gap from the last closed cycle")
    func openCycleBeforeTheLatestTwo() {
        let candidates = ReclosedCycles.candidates(Self.assembled, timeline: .empty)
        #expect(candidates.map(\.cycleID.rawValue) == ["aw-0", "aw-1"])
        let stored = [Self.cycle(0, end: 47, stamp: 56), Self.cycle(1, end: nil, stamp: 56)]
        #expect(ReclosedCycles.select(candidates, stored: stored).isEmpty)
        // Not stored at all (two missed mornings): the same.
        #expect(ReclosedCycles.select(candidates, stored: [Self.cycle(0, end: 47, stamp: 56)]).isEmpty)
    }

    @Test("The cycle before the latest two stored closed: each cycle stored closed with an older stamp and another start or end joins the page; one whose stamp alone moved, or whose stored stamp is not older, does not")
    func reclosedWhileTheCycleBeforeIsClosed() {
        let candidates = ReclosedCycles.candidates(Self.assembled, timeline: .empty)
        let stored = [Self.cycle(0, end: 47, stamp: 56), Self.cycle(1, end: 71, stamp: 80)]
        #expect(ReclosedCycles.select(candidates, stored: stored).map(\.cycleID.rawValue) == ["aw-0", "aw-1"])

        let unmoved = [Self.cycle(0, end: 46, stamp: 56), Self.cycle(1, start: 46, end: 71, stamp: 80)]
        #expect(ReclosedCycles.select(candidates, stored: unmoved).isEmpty, "stamps alone moved")
        let newerInStore = [Self.cycle(0, end: 47, stamp: 200), Self.cycle(1, end: 71, stamp: 200)]
        #expect(ReclosedCycles.select(candidates, stored: newerInStore).isEmpty)
    }

    @Test("Night 1 deleted in Health: night 0's cycle, restamped and now closed by night 2, is the cycle before the latest two and joins the page")
    func restampedCycleBeforeTheLatestTwo() {
        let assembled = [Self.cycle(0, end: 71, stamp: 105), Self.cycle(2, end: 95, stamp: 104), Self.cycle(3, end: nil, stamp: 104)]
        let candidates = ReclosedCycles.candidates(assembled, timeline: .empty)
        let stored = [Self.cycle(0, end: 47, stamp: 56), Self.cycle(2, end: 95, stamp: 104), Self.cycle(3, end: nil, stamp: 104)]
        #expect(ReclosedCycles.select(candidates, stored: stored).map(\.cycleID.rawValue) == ["aw-0"])
    }

    /// Apple Watch to hour 107 (night 3's cycle + 12 h), WHOOP to hour 179 (its last cycle, hour 167, + 12 h), Apple again.
    private static let switchedBack = NightSourceTimeline([
        NightSourceSwitch(at: h(107), from: .appleWatch, to: .whoop),
        NightSourceSwitch(at: h(179), from: .whoop, to: .appleWatch),
    ])

    @Test("Back to Apple after WHOOP: only cycles of the current Apple segment are candidates, so the last cycle of the earlier Apple segment, which the store closes at the first WHOOP cycle, never joins the page")
    func onlyTheCurrentAppleSegment() {
        // The day back: nights 4–6 (the Watch was worn with WHOOP) are in the WHOOP segment, nights 0–3 in the earlier Apple
        // segment.
        let switchDay = (0...6).map { Self.cycle($0, end: $0 == 6 ? nil : 23 + 24 * Double($0 + 1), stamp: 176) }
        #expect(ReclosedCycles.candidates(switchDay, timeline: Self.switchedBack).isEmpty)

        // Three Apple nights later. The store's night 3 cycle, stored open as the latest Apple one, reads closed at the first
        // WHOOP cycle (hour 118.5); the nights now close it at night 4 (hour 119). Night 7's cycle is the only candidate.
        let later = (0...9).map { Self.cycle($0, end: $0 == 9 ? nil : 23 + 24 * Double($0 + 1), stamp: 248) }
        let stored = (0...3).map { Self.cycle($0, end: $0 == 3 ? 118.5 : 23 + 24 * Double($0 + 1), stamp: 104) }
            + [Self.cycle(7, end: 215, stamp: 248)]
        let candidates = ReclosedCycles.candidates(later, timeline: Self.switchedBack)
        #expect(candidates.map(\.cycleID.rawValue) == ["aw-7"])
        #expect(ReclosedCycles.select(candidates, stored: stored).isEmpty)
        #expect(
            ReclosedCycles.select(ReclosedCycles.candidates(later, timeline: .empty), stored: stored).map(\.cycleID.rawValue) == ["aw-3"],
            "without the bound the months-old cycle joins the page"
        )
    }

    @Test("While WHOOP is in effect no cycle is a candidate; with no switch, every cycle but the latest two is")
    func timelineInEffect() {
        let cycles = (0...5).map { Self.cycle($0, end: $0 == 5 ? nil : 23 + 24 * Double($0 + 1), stamp: 150) }
        let toWhoop = NightSourceTimeline([NightSourceSwitch(at: Self.h(107), from: .appleWatch, to: .whoop)])
        #expect(ReclosedCycles.candidates(cycles, timeline: toWhoop).isEmpty)
        #expect(ReclosedCycles.candidates(cycles, timeline: .empty).map(\.cycleID.rawValue) == ["aw-0", "aw-1", "aw-2", "aw-3"])
        #expect(ReclosedCycles.candidates(Array(cycles.prefix(2)), timeline: .empty).isEmpty)
    }
}
