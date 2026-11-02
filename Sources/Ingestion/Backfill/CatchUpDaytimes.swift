import Foundation
import VitalsCore

/// The Apple daytimes a paged catch-up aggregates (31 October 2026, `SettlementCoordinator.performCatchUp`).
///
/// A cycle's daytime is read by the settlement that has it as "yesterday", the page's previous cycle, and only while it is that:
/// from the morning after its night until the next night arrives. When no settlement succeeded in that day (a missed or failed
/// morning), the paged catch-up brings the cycle back closed but nothing read its day, so its row kept no steps and, for the Apple
/// Watch night source, no daytime load in its strain slot (L1). Pure; the same rule as the backfill's HealthKit step
/// (`BackfillPlanner.dailyTargets`): a closed cycle whose main sleep is found and whose stored daily is missing or has another
/// window. The main sleep is matched by onset, as the main path matches yesterday's (`ingestPreviousDaytime`). The same rule picks
/// the days to read again for the earlier cycles of an Apple daily page (1 November 2026, `SettlementCoordinator.storeEarlierCycles`):
/// a removed night or a moved onset can change a cycle's window after its day was read.
public enum CatchUpDaytimes {

    public struct Target: Sendable, Equatable {
        public let cycleID: CycleID
        /// The cycle's start: where the change lies for the engine (`IngestChanges.earliestChange`).
        public let cycleStart: Date
        public let window: Range<Date>

        public init(cycleID: CycleID, cycleStart: Date, window: Range<Date>) {
            self.cycleID = cycleID
            self.cycleStart = cycleStart
            self.window = window
        }
    }

    /// - `cycles` / `sleeps`: what the paged catch-up fetched.
    /// - `page`: this settlement's page: its previous cycle's day is the main path's, its target is still open.
    /// - `storedDailies`: the store's dailies from the catch-up's start on.
    /// Ordered by cycle start.
    public static func targets(
        cycles: [CycleRecord], sleeps: [SleepRecord], page: [CycleRecord], storedDailies: [AppleDailyRecord]
    ) -> [Target] {
        let pageIDs = Set(page.map(\.cycleID))
        let candidates = cycles.filter { !pageIDs.contains($0.cycleID) }
        guard !candidates.isEmpty else { return [] }
        let existing = Dictionary(
            storedDailies.filter { $0.windowStart <= $0.windowEnd }.map { ($0.cycleID, $0.windowStart..<$0.windowEnd) },
            uniquingKeysWith: { _, newer in newer }
        )
        let starts = Dictionary(candidates.map { ($0.cycleID, $0.start) }, uniquingKeysWith: { first, _ in first })
        let planned = BackfillPlanner.dailyTargets(cycles: candidates, sleeps: sleeps, recoveries: [:], existingWindows: existing)
        return planned.targets.compactMap { target in
            starts[target.cycleID].map { Target(cycleID: target.cycleID, cycleStart: $0, window: target.window) }
        }
    }
}
