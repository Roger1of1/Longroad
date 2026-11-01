#if DEBUG
import AppCore
import Foundation

/// UI tests' background time for imports and exports (research BG-2; ruling R-P6-17): no system request and no assertion, so
/// the job runs as it would without background time and never expires.
struct NoopDataJobBackground: DataJobBackgroundProviding {
    @MainActor
    func submitContinuedProcessing(
        identifier: String,
        job: DataJob,
        started: @escaping @Sendable (any DataJobSystemTask) -> Void,
        expired: @escaping @Sendable () -> Void
    ) throws {}

    func cancelContinuedProcessing(identifier: String) {}

    @MainActor
    func beginBackgroundAssertion(job: DataJob, expired: @escaping @MainActor @Sendable () -> Void) -> (any DataJobBackgroundAssertion)? {
        nil
    }
}
#endif
