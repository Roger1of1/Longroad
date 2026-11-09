import Foundation
import Testing
@testable import Storage

/// Where a `VitalsStore`'s work runs (D4, 8 November 2026; `VitalsStore+Executor.swift`). The app's composition root is
/// `@MainActor`; it creates its store with `makeOffMainActor(modelContainer:)`. Serialized: creating SwiftData in-memory
/// containers concurrently crashes.
@Suite("Where the store's work runs (D4)", .serialized)
struct StoreExecutorThreadTests {

    @Test("A store made with makeOffMainActor works off the main thread, even when the main actor makes it and calls it")
    @MainActor
    func madeOffTheMainActor() async throws {
        let store = await VitalsStore.makeOffMainActor(modelContainer: try VitalsSchema.container(inMemory: true))
        #expect(await store.executesOnMainThread() == false)
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).isEmpty, "the same store, it reads as before")
    }

    /// The reason for D4, recorded rather than asserted: what SwiftData does with a model actor made on the main thread is its
    /// choice and may change. A known issue here means it runs that actor's work on the main thread (the widely reported
    /// behaviour); none means it no longer does, and `makeOffMainActor` is then only a precaution.
    @Test("A store made on the main actor: where SwiftData runs its work (recorded)")
    @MainActor
    func madeOnTheMainActor() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let onMainThread = await store.executesOnMainThread()
        withKnownIssue("SwiftData runs a model actor made on the main thread on the main queue", isIntermittent: true) {
            #expect(!onMainThread)
        }
    }
}
