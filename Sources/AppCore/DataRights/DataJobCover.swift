import Foundation

/// The decisions behind one data job's background time (research BG-2), as a value with no system calls, so that every path can
/// be tested: `DataJobRun` feeds it the events under its lock and carries out the effects it returns outside the lock.
///
/// A job can hold two kinds of time:
/// - **The continued-processing task** (iOS 26, `BGContinuedProcessingTask`): the system shows the job's progress and lets it run
///   until it ends, or until the system needs the time back or the person stops it in the progress display. It is the job's
///   once its launch handler runs, normally right after the submission.
/// - **A background-task assertion** (UIKit's `beginBackgroundTask`, about 30 seconds after the app leaves the foreground). It is
///   taken when the job starts, so that the job is covered while the submission is answered, and stays as the fallback when the
///   request cannot be submitted or its task never starts. It is given back as soon as the task starts.
///
/// Losing the time the job depends on marks it **expired**: the task's expiration, or the assertion's while no task runs. An
/// expired job stops at its next safe point (`DataJobRun.checkpoint`), whether or not the person has come back to the app by
/// then: the expiration may be the person's own stop, and the job cannot tell. Whatever the job holds is given back on every
/// path: the job's end completes the task (the whole bar first, when it succeeded), ends the assertion and withdraws a request
/// whose task has not started; a task that starts after the end, or after the job expired, is completed at once.
struct DataJobCover: Sendable, Equatable {
    enum Effect: Sendable, Equatable {
        /// Show this progress on the running task.
        case show(DataJobProgress)
        /// Complete the task (`setTaskCompleted(success:)`).
        case completeTask(success: Bool)
        /// End the background-task assertion.
        case endAssertion
        /// Withdraw the submitted request whose task has not started.
        case cancelRequest(String)
    }

    let job: DataJob
    /// The stage the job last entered; nil before the first.
    private(set) var stage: DataJobStage?
    /// The continued-processing task is running and the job's.
    private(set) var holdsTask = false
    /// The background-task assertion is granted and not yet ended.
    private(set) var holdsAssertion = false
    /// The request submitted (or being submitted) whose task has not started.
    private(set) var pendingRequest: String?
    /// The job's time is gone: it stops at its next safe point.
    private(set) var isExpired = false
    /// nil while the job runs; whether it succeeded once it has ended.
    private(set) var outcome: Bool?
    /// A continued-processing task ran for this job (for the job's log line).
    private(set) var taskEverStarted = false
    /// An assertion was granted for this job (for the job's log line).
    private(set) var assertionEverHeld = false

    init(job: DataJob) {
        self.job = job
    }

    /// What the progress display shows now.
    var currentProgress: DataJobProgress {
        job.progress(at: stage ?? job.stages[0])
    }

    /// The assertion was granted, at the job's start.
    mutating func assertionBegun() -> [Effect] {
        guard outcome == nil, !holdsTask, !isExpired else { return [.endAssertion] }
        holdsAssertion = true
        assertionEverHeld = true
        return []
    }

    /// The request `identifier` is about to be submitted (recorded first: its task can start before the submission returns).
    mutating func willSubmit(_ identifier: String) {
        guard outcome == nil, !holdsTask, !isExpired else { return }
        pendingRequest = identifier
    }

    /// The request could not be submitted: the assertion, if any, stays the job's only time.
    mutating func submissionFailed() {
        pendingRequest = nil
    }

    /// The task's launch handler ran.
    mutating func taskStarted() -> [Effect] {
        pendingRequest = nil
        taskEverStarted = true
        if let outcome { return [.completeTask(success: outcome)] }
        if isExpired { return [.completeTask(success: false)] }
        holdsTask = true
        var effects: [Effect] = [.show(currentProgress)]
        if holdsAssertion {
            holdsAssertion = false
            effects.append(.endAssertion)
        }
        return effects
    }

    /// The system needs the task's time back, or the person stopped it (its expiration handler, which has completed it).
    mutating func taskExpired() -> [Effect] {
        holdsTask = false
        guard outcome == nil else { return [] }
        isExpired = true
        var effects: [Effect] = []
        if holdsAssertion {
            holdsAssertion = false
            effects.append(.endAssertion)
        }
        if let pendingRequest {
            self.pendingRequest = nil
            effects.append(.cancelRequest(pendingRequest))
        }
        return effects
    }

    /// The assertion's time ran out (its expiration handler, which has ended it). An assertion that is no longer the job's (the
    /// task started, the job ended) or was never granted changes nothing.
    mutating func assertionExpired() -> [Effect] {
        guard holdsAssertion else { return [] }
        holdsAssertion = false
        guard outcome == nil, !holdsTask else { return [] }
        isExpired = true
        if let pendingRequest {
            self.pendingRequest = nil
            return [.cancelRequest(pendingRequest)]
        }
        return []
    }

    /// The job entered `stage`.
    mutating func entered(_ stage: DataJobStage) -> [Effect] {
        guard outcome == nil else { return [] }
        self.stage = stage
        return holdsTask ? [.show(job.progress(at: stage))] : []
    }

    /// The job ended, with `success` when its work completed.
    mutating func finished(success: Bool) -> [Effect] {
        guard outcome == nil else { return [] }
        outcome = success
        var effects: [Effect] = []
        if holdsTask {
            holdsTask = false
            if success { effects.append(.show(job.finished)) }
            effects.append(.completeTask(success: success))
        }
        if holdsAssertion {
            holdsAssertion = false
            effects.append(.endAssertion)
        }
        if let pendingRequest {
            self.pendingRequest = nil
            effects.append(.cancelRequest(pendingRequest))
        }
        return effects
    }
}
