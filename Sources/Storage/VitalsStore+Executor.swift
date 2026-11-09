import Foundation
import SwiftData

/// Where the store's work runs (D4, 8 November 2026).
///
/// The `@ModelActor` macro creates the actor's model context and its serial executor (`DefaultSerialModelExecutor`) in `init`.
/// SwiftData is widely reported to run such an actor's jobs on the main queue when the actor is created on the main thread, and
/// the composition root (`AppEnvironment`, `@MainActor`) used to create the app's one store there: every store call (scans,
/// saves, the export's fetch, the import's save, Delete All Data) would then block the UI. The app now creates its store with
/// `makeOffMainActor(modelContainer:)`: the same initializer in a detached task, so the context is made off the main thread. The
/// container, the store's state and every call's result are the same; only the thread its work runs on differs.
///
/// The check: DEBUG builds of the app log a fault when `executesOnMainThread()` answers true (`AppEnvironment.reportStoreThread`),
/// and `StoreExecutorThreadTests` (macOS) records where a store made either way runs.
extension VitalsStore {

    /// A store over `modelContainer` created in a detached task, so its work does not run on the main thread (type doc).
    public static func makeOffMainActor(modelContainer: ModelContainer) async -> VitalsStore {
        await Task.detached(priority: .userInitiated) { VitalsStore(modelContainer: modelContainer) }.value
    }

    /// Whether this actor's work runs on the main thread (the type doc's check; a diagnostic, nothing reads or writes the store).
    public func executesOnMainThread() -> Bool {
        Thread.isMainThread
    }
}
