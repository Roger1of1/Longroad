import Foundation
import SwiftData

/// SwiftData's persistent history (Core Data's `ATRANSACTION` and `ACHANGE` tables): the store logs every insert, update and
/// delete, which row of which model and when, about 18 changes in 13 transactions a morning, and nothing in the app reads it
/// (research ST-3, `StoreHistoryTests` on Xcode Cloud build 9, 1 November 2026). "Delete All Data" removes all of it
/// (`deleteAllRows()`); the weekly `StoreHistoryPruneJob` (AppCore) keeps only the latest days with this method.
extension VitalsStore {

    /// Deletes the history transactions saved before `cutoff`, with their changes. A transaction's `timestamp` is the wall-clock
    /// time of its save, so a cutoff a week back leaves every transaction of the last week, whatever the dates of the rows it
    /// wrote. Nothing in the store's rows changes. Throws what SwiftData throws.
    public func pruneChangeHistory(before cutoff: Date) throws {
        let descriptor = HistoryDescriptor<DefaultHistoryTransaction>(
            predicate: #Predicate<DefaultHistoryTransaction> { transaction in transaction.timestamp < cutoff }
        )
        try modelContext.deleteHistory(descriptor)
    }
}
