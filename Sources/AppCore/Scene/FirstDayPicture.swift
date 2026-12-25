import Foundation
import Storage
import VitalsCore

/// The first day's only settled picture, where it is of a day long over (25 December 2026, D-UI-25).
///
/// The first import settles the newest night on record, however old (`AppleNightlyReader.recentCycles()`). Installed on Friday with the watch
/// last worn from Monday to Tuesday, it settled Tuesday's night: the person had just read "Wear your watch tonight. Your own day comes
/// tomorrow", and then their own page took the sample's place with "Last night: slept less" (a review, 25 December 2026). Such a picture is
/// not the first one of their own yet: the sample stands, and the sentence, until a night of their first day is settled.
public enum FirstDayPicture {

    /// Whether the night was over for longer than a waking day (`AppCoreConstants.Scene.maximumAwakeSpan`) when the history was first
    /// read, the span after which the sentence says "tomorrow" as well (`FirstPictureOutlook.lastNightWindow`). Judged at that moment, not
    /// now: a person who had their own picture on the first day and leaves the watch off the night after keeps it.
    public static func isOfADayLongOver(nightEnd: Date, historyReadAt: Date) -> Bool {
        historyReadAt.timeIntervalSince(nightEnd) > AppCoreConstants.Scene.maximumAwakeSpan
    }

    /// The same of the store's only settled night; false as soon as there are two. Everyone but a person on their first day costs one
    /// count here. `historyReadAt`: when the backfill's window was set (`BackfillProgress.startedAt`), asked for only then; nil: not yet,
    /// an unlock has settled before it, and the time of that settlement stands in.
    public static func isOfADayLongOver(
        in store: VitalsStore, historyReadAt: @Sendable () async -> Date?
    ) async throws -> Bool {
        guard try await store.settlementCount() == 1, let settlement = try await store.latestSettlement() else { return false }
        let readAt: Date = await historyReadAt() ?? settlement.settledAt
        let nights: [SleepRecord] = try await store.sleeps(from: .distantPast, to: readAt)
        guard let night = nights.last(where: { $0.sleepID.rawValue == settlement.sleepID }) else { return false }
        return isOfADayLongOver(nightEnd: night.end, historyReadAt: readAt)
    }
}
