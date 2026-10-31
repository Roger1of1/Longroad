import Foundation
import Synchronization

/// When an observer query's completion handler is called (spec 11.5; 29 October 2026, `HealthKitBackgroundDelivery.observers`).
///
/// HealthKit backs off its background deliveries to an app that is suspended before it calls the handler. The handler used to wait
/// for the whole pipeline a delivery starts, with no limit: a sleep delivery settles, decides the day's action, assembles the report,
/// refreshes the scene, notifies, fills late outcomes and runs the weekly jobs, and may first wait up to 30 s for a generation
/// handover (`TriggerHub`). Now the handler is called when the work ends or after `limit` seconds, whichever comes first, exactly
/// once. The work is never cancelled: it runs on in its own task, and the hub's pipeline pass holds it as before, so a new
/// generation still waits for it.
public enum ObserverCompletion {
    /// The longest the handler waits for the work (seconds): the limit the background refresh gives its settlement
    /// (`AppCoreConstants.Background.networkTimeout`, which this package cannot import), within the roughly 30 s a background
    /// launch gets.
    public static let limit: TimeInterval = 20

    /// Starts `work` and calls `complete` once: when `work` returns, or after `limit` seconds if it has not by then. Returns the
    /// work's task (callers need not keep it; tests await it).
    @discardableResult
    public static func run(
        limit: TimeInterval = ObserverCompletion.limit,
        work: @escaping @Sendable () async -> Void,
        complete: @escaping @Sendable () -> Void
    ) -> Task<Void, Never> {
        let once = CallOnce(complete)
        let timer = Task {
            // Cancelled: the work ended first and has called it.
            guard (try? await Task.sleep(for: .seconds(limit))) != nil else { return }
            once.call()
        }
        return Task {
            await work()
            once.call()
            timer.cancel()
        }
    }
}

/// Runs its closure at the first `call()`, never again.
private final class CallOnce: Sendable {
    private let closure: Mutex<(@Sendable () -> Void)?>

    init(_ closure: @escaping @Sendable () -> Void) {
        self.closure = Mutex(closure)
    }

    func call() {
        let taken = closure.withLock { value -> (@Sendable () -> Void)? in
            defer { value = nil }
            return value
        }
        taken?()
    }
}
