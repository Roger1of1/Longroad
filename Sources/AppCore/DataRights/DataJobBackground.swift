import Foundation

/// Starts a data job's background time (research BG-2): the composition root holds one and calls `begin` when the person starts
/// an import or an export. The decisions are in `DataJobRun` and `DataJobCover`; the system calls behind `provider`.
public struct DataJobBackground: Sendable {
    private let provider: any DataJobBackgroundProviding
    private let now: @Sendable () -> Date
    private let makeSuffix: @Sendable () -> String

    /// - `makeSuffix`: the unique end of each run's request identifier (`DataJob.continuedProcessingIdentifier`); tests fix it.
    public init(
        provider: any DataJobBackgroundProviding,
        now: @escaping @Sendable () -> Date = { Date() },
        makeSuffix: @escaping @Sendable () -> String = { UUID().uuidString }
    ) {
        self.provider = provider
        self.now = now
        self.makeSuffix = makeSuffix
    }

    /// Starts covering `job`. Call it on the main actor in response to the person's tap, before any of the job's work: iOS takes
    /// a continued-processing request only from the app in the foreground, and only as the result of a person's action.
    @MainActor
    public func begin(_ job: DataJob) -> DataJobRun {
        let run = DataJobRun(job: job, provider: provider, now: now)
        run.start(identifier: job.continuedProcessingIdentifier(suffix: makeSuffix()))
        return run
    }
}

/// The system's side of a data job's background time (research BG-2): iOS 26's continued-processing task
/// (`BGContinuedProcessingTask`, with the system's progress display) and UIKit's background-task assertion
/// (`beginBackgroundTask`). The production implementation is the app target's `DataJobBackgroundAdapter`; AppCore imports neither
/// BackgroundTasks nor UIKit (the same split as `BackgroundTaskScheduling` for the refresh task). Tests use a fake.
public protocol DataJobBackgroundProviding: Sendable {
    /// Registers a launch handler for `identifier` and submits a continued-processing request for `job` that fails when the
    /// system cannot start it at once. The launch handler hands the running task to `started`; the task's expiration handler
    /// (the system needs the time back, or the person stopped the task in the progress display) completes it as unsuccessful and
    /// then calls `expired`. Both run on a queue of the system's choosing, `started` possibly before this returns. Throws when
    /// the request cannot be registered or submitted (identifier not permitted, no room to start it now, the app not in the
    /// foreground); then neither closure is called.
    @MainActor
    func submitContinuedProcessing(
        identifier: String,
        job: DataJob,
        started: @escaping @Sendable (any DataJobSystemTask) -> Void,
        expired: @escaping @Sendable () -> Void
    ) throws

    /// Withdraws the request `identifier` if its task has not started; does nothing otherwise.
    func cancelContinuedProcessing(identifier: String)

    /// Begins a background-task assertion for `job`; nil when the system grants no background time. Shortly before the time runs
    /// out the assertion is ended and `expired` runs, on the main actor.
    @MainActor
    func beginBackgroundAssertion(job: DataJob, expired: @escaping @MainActor @Sendable () -> Void) -> (any DataJobBackgroundAssertion)?
}

/// The running continued-processing task as `DataJobRun` drives it. Callable from any thread.
public protocol DataJobSystemTask: Sendable {
    /// Shows `progress`: the bar and the stage's subtitle under the job's title. Does nothing once the task is complete.
    func show(_ progress: DataJobProgress)
    /// Tells the system the task is complete (`setTaskCompleted(success:)`). Only the first call counts.
    func complete(success: Bool)
}

/// A granted background-task assertion. Callable from any thread.
public protocol DataJobBackgroundAssertion: Sendable {
    /// Ends the assertion (`endBackgroundTask`). Only the first call counts.
    func end()
}
