import Foundation
import VitalsCore

/// The earlier cycles the Apple night reader's daily page carries besides the latest two (`AppleNightlyReader.recentCycles()`).
/// Pure, so it runs on Linux.
///
/// A cycle is re-closed when the store holds it closed, with an older stamp and another start or end than the nights now give:
/// the cycle before a removed night, or one whose own or next night moved its onset (31 October 2026). A cycle whose stamp alone
/// moved (the one before a restamped night) is not, and a cycle the store holds open or does not hold is the catch-up's. Two bounds
/// since 1 November 2026:
/// - **None while the cycle just before the latest two is missing from the store or stored open** (a missed morning). The catch-up
///   measures its gap from the page's earliest start back to the last closed cycle (`CatchUpPlanner.cycleFetchStart`), so an
///   earlier cycle in the page hid that gap: the cycle stayed open for good, with a stale start, and its sleep and day were never
///   read again. The page is then the latest two; the catch-up pages from the last closed cycle and stores what it brings back,
///   the re-closed cycles among them with their days, and one before its start comes in a later page. While that cycle is stored
///   closed, the latest two show the catch-up no cycle to close, so the earlier ones hide nothing.
/// - **Only the current Apple segment** of the night-source timeline. The store joins the segments (`NightSourceTimeline.apply`),
///   so the last cycle of an earlier Apple segment reads closed at the first WHOOP cycle, an end the nights never give: on the day
///   back to Apple it looked re-closed, the settlement admitted only it (the latest two were nights of the WHOOP segment) and
///   settled that months-old cycle. Within the current segment the store's cycles are its rows. None while WHOOP is in effect.
enum ReclosedCycles {

    /// The cycles that may be re-closed: all but the latest two of `assembled` (ordered by start), from the start of the current
    /// Apple segment on; all of them when the timeline is empty, none when it has WHOOP in effect.
    static func candidates(_ assembled: [CycleRecord], timeline: NightSourceTimeline) -> [CycleRecord] {
        let earlier = assembled.dropLast(2)
        guard !timeline.isEmpty else { return Array(earlier) }
        guard timeline.current == .appleWatch, let segmentStart = timeline.starts(of: .appleWatch).last else { return [] }
        return earlier.filter { $0.start >= segmentStart }
    }

    /// The re-closed cycles among `candidates` (`candidates(_:timeline:)`), given the store's cycles from the first candidate's
    /// start on (`VitalsStore.cycles(from:to:)`).
    static func select(_ candidates: [CycleRecord], stored: [CycleRecord]) -> [CycleRecord] {
        var byID: [CycleID: CycleRecord] = [:]
        for cycle in stored { byID[cycle.cycleID] = cycle }
        guard let beforeLatest = candidates.last, byID[beforeLatest.cycleID]?.end != nil else { return [] }
        return candidates.filter { cycle in
            guard let old = byID[cycle.cycleID], old.end != nil, old.updatedAt < cycle.updatedAt else { return false }
            return old.start != cycle.start || old.end != cycle.end
        }
    }
}
