import Foundation
import Synchronization
import Testing
@testable import HealthKitSource

/// The observer query's completion handler (29 October 2026): called once, when the work ends or at the time limit, whichever
/// comes first; the work is never cancelled.
@Suite("Observer completion handler: once, after the work or at the time limit")
struct ObserverCompletionTests {

    /// Counts calls from any task.
    final class Counter: Sendable {
        private let count = Mutex(0)

        func record() {
            count.withLock { $0 += 1 }
        }

        var value: Int { count.withLock { $0 } }
    }

    @Test("Work that ends within the limit: the handler is called once, after the work")
    func workWithinLimit() async throws {
        let calls = Counter()
        let work = Counter()
        let task = ObserverCompletion.run(limit: 5, work: { work.record() }, complete: { calls.record() })
        await task.value
        #expect(work.value == 1)
        #expect(calls.value == 1)
        try await Task.sleep(for: .milliseconds(50))
        #expect(calls.value == 1, "the timer was cancelled and calls nothing")
    }

    @Test("Work past the limit: the handler is called at the limit while the work runs on, and not again when it ends", .timeLimit(.minutes(1)))
    func workPastLimit() async throws {
        let calls = Counter()
        let finished = Counter()
        let clock = ContinuousClock()
        let started = clock.now
        let task = ObserverCompletion.run(
            limit: 0.1,
            work: {
                try? await Task.sleep(for: .milliseconds(800))
                finished.record()
            },
            complete: { calls.record() }
        )
        while calls.value == 0, clock.now - started < .seconds(5) {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(calls.value == 1)
        #expect(clock.now - started < .milliseconds(700), "called at the limit, not after the work")
        #expect(finished.value == 0, "the work is not cancelled: it is still running")
        await task.value
        #expect(finished.value == 1)
        #expect(calls.value == 1, "exactly once")
    }

    @Test("The limit is the background refresh's settlement limit")
    func limitMatchesBackgroundSettlement() {
        #expect(ObserverCompletion.limit == 20)
    }
}
