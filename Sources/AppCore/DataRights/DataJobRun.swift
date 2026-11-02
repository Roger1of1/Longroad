import Foundation
import os
import Synchronization

/// One run of a data job and the background time it holds (research BG-2; the decisions are `DataJobCover`'s, the system calls
/// the provider's). Made on the main actor when the person starts the job (`DataJobBackground.begin`), before any work. The job
/// reports its stages (`enter`), stops at its safe points once its time is gone (`checkpoint`, `isExpired`) and ends the run on
/// every path (`finish`), which gives back whatever time it holds.
///
/// Safe points are places where stopping leaves the data as it would be after a failure the job already handles: before the
/// import writes anything; after the import's records and settings are in, where the replay is left to the next engine run
/// (`BackupImport.run`); between the export's stages, before its file is written. The in-app result is the one the job already
/// shows for a failure (Settings: nothing was imported, no file was saved; `DataJobInterrupted` maps to `BackupFailure.other`).
///
/// The registered launch handler keeps the run alive for the life of the process (a few hundred bytes per job), so that a task
/// that starts late is still completed.
public final class DataJobRun: Sendable {
    public let job: DataJob

    private struct State: Sendable {
        var cover: DataJobCover
        var task: (any DataJobSystemTask)?
        var assertion: (any DataJobBackgroundAssertion)?
        let startedAt: Date
        var stageStarts: [(stage: DataJobStage, at: Date)] = []
    }

    private let provider: any DataJobBackgroundProviding
    private let now: @Sendable () -> Date
    private let state: Mutex<State>
    private let logger = Logger(subsystem: "com.longroad.app", category: "backup")

    init(job: DataJob, provider: any DataJobBackgroundProviding, now: @escaping @Sendable () -> Date) {
        self.job = job
        self.provider = provider
        self.now = now
        state = Mutex(State(cover: DataJobCover(job: job), startedAt: now()))
    }

    /// The job's time is gone: it stops at its next safe point.
    public var isExpired: Bool {
        state.withLock { $0.cover.isExpired }
    }

    /// A safe point: throws `DataJobInterrupted` when the job's time is gone.
    public func checkpoint() throws {
        if isExpired { throw DataJobInterrupted(job: job) }
    }

    /// The job enters `stage`: the progress display moves to it.
    public func enter(_ stage: DataJobStage) {
        let at = now()
        let (effects, task) = state.withLock { state in
            state.stageStarts.append((stage, at))
            return (state.cover.entered(stage), state.task)
        }
        apply(effects, task: task, assertion: nil)
    }

    /// The job ended, with `success` when its work completed. Only the first call counts.
    public func finish(success: Bool) {
        let end = now()
        let (effects, task, assertion, summary) = state.withLock { state in
            let alreadyEnded = state.cover.outcome != nil
            let effects = state.cover.finished(success: success)
            let task = state.task
            let assertion = state.assertion
            state.task = nil
            state.assertion = nil
            return (effects, task, assertion, alreadyEnded ? nil : Self.summary(of: state, success: success, end: end))
        }
        apply(effects, task: task, assertion: assertion)
        if let summary {
            logger.notice("\(summary, privacy: .public)")
        }
    }

    // MARK: - The system's events

    /// Takes the assertion, then submits the continued-processing request (`DataJobBackground.begin`).
    @MainActor
    func start(identifier: String) {
        if let assertion = provider.beginBackgroundAssertion(job: job, expired: { self.assertionExpired() }) {
            let effects = state.withLock { state in
                let effects = state.cover.assertionBegun()
                if !effects.contains(.endAssertion) { state.assertion = assertion }
                return effects
            }
            apply(effects, task: nil, assertion: assertion)
        }
        state.withLock { $0.cover.willSubmit(identifier) }
        do {
            try provider.submitContinuedProcessing(
                identifier: identifier, job: job,
                started: { task in self.taskStarted(task) },
                expired: { self.taskExpired() }
            )
        } catch {
            state.withLock { $0.cover.submissionFailed() }
            logger.notice(
                "Data job \(self.job.rawValue, privacy: .public): continued processing not submitted (\(String(describing: error), privacy: .public)); the background assertion covers it"
            )
        }
    }

    private func taskStarted(_ task: any DataJobSystemTask) {
        let (effects, assertion) = state.withLock { state in
            let effects = state.cover.taskStarted()
            if state.cover.holdsTask { state.task = task }
            let assertion = effects.contains(.endAssertion) ? state.assertion : nil
            if assertion != nil { state.assertion = nil }
            return (effects, assertion)
        }
        apply(effects, task: task, assertion: assertion)
    }

    private func taskExpired() {
        let (effects, assertion, expired) = state.withLock { state in
            let wasExpired = state.cover.isExpired
            let effects = state.cover.taskExpired()
            state.task = nil
            let assertion = effects.contains(.endAssertion) ? state.assertion : nil
            if assertion != nil { state.assertion = nil }
            return (effects, assertion, !wasExpired && state.cover.isExpired)
        }
        apply(effects, task: nil, assertion: assertion)
        if expired {
            logger.notice("Data job \(self.job.rawValue, privacy: .public): the continued-processing task expired; the job stops at its next safe point")
        }
    }

    private func assertionExpired() {
        let (effects, expired) = state.withLock { state in
            let wasExpired = state.cover.isExpired
            let effects = state.cover.assertionExpired()
            if !state.cover.holdsAssertion { state.assertion = nil }
            return (effects, !wasExpired && state.cover.isExpired)
        }
        apply(effects, task: nil, assertion: nil)
        if expired {
            logger.notice("Data job \(self.job.rawValue, privacy: .public): the background assertion expired; the job stops at its next safe point")
        }
    }

    /// Carries out `effects` outside the lock (an adapter call may call back into the run).
    private func apply(_ effects: [DataJobCover.Effect], task: (any DataJobSystemTask)?, assertion: (any DataJobBackgroundAssertion)?) {
        for effect in effects {
            switch effect {
            case .show(let progress):
                task?.show(progress)
            case .completeTask(let success):
                task?.complete(success: success)
            case .endAssertion:
                assertion?.end()
            case .cancelRequest(let identifier):
                provider.cancelContinuedProcessing(identifier: identifier)
            }
        }
    }

    /// The job's log line: outcome, the time it ran on, whether it expired, and each stage's duration (field check 77 reads it).
    private static func summary(of state: State, success: Bool, end: Date) -> String {
        let cover = state.cover
        let time = cover.taskEverStarted ? "continued processing" : cover.assertionEverHeld ? "background assertion" : "none"
        var stages: [String] = []
        for (index, start) in state.stageStarts.enumerated() {
            let stop = index + 1 < state.stageStarts.count ? state.stageStarts[index + 1].at : end
            stages.append("\(start.stage.rawValue) " + String(format: "%.2f", stop.timeIntervalSince(start.at)) + " s")
        }
        let total = String(format: "%.2f", end.timeIntervalSince(state.startedAt))
        return "Data job \(cover.job.rawValue) ended: \(success ? "succeeded" : "failed"), time \(time), "
            + "expired \(cover.isExpired ? "yes" : "no"), \(total) s (\(stages.joined(separator: ", ")))"
    }
}

/// A data job stopped at a safe point because its background time ran out or the person stopped it in the system's progress
/// display (research BG-2). Nothing was written after the last safe point; the caller reports it as the failure it already
/// reports (`BackupFailure.other`: "nothing was imported", "no file was saved").
public struct DataJobInterrupted: Error, Sendable, Equatable {
    public let job: DataJob

    public init(job: DataJob) {
        self.job = job
    }
}
