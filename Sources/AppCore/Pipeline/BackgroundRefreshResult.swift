import Foundation

/// What one background refresh did (research BG-1, 1 November 2026): how it ended, and the steps that had too little time.
/// `TriggerHub.backgroundRefreshResult` gives it, `BackgroundRefreshRunner.run` records it (`BackgroundRefreshStats`), and only
/// `succeeded` reaches `BGTask.setTaskCompleted(success:)`.
public struct BackgroundRefreshResult: Sendable, Equatable {
    /// How a background refresh ended. The raw values are stored in the record; they never change.
    public enum Ending: String, Sendable, Equatable, CaseIterable {
        /// The settlement came back in time; the steps after it ran, or were skipped or cut short (see the step lists).
        case succeeded
        /// The device was locked: a silent exit, the unlock trigger settles.
        case locked
        /// The generation gate did not admit the pipeline (superseded, paused, or a local import in progress).
        case gateClosed
        /// No time left for the settlement, or the settlement ran past its limit (`skipped` or `pastLimit` holds it).
        case outOfTime
        /// The composition root ended the task first: the HealthKit half was not ready (`AppEnvironment.runBackgroundRefresh`).
        case notReady
        /// The composition root ended the task first: the entitlement is locked or a deletion is in progress.
        case paused
    }

    public var ending: Ending
    /// Steps not started for lack of time: no time left, or an optional step under `AppCoreConstants.Background.optionalStepReserve`.
    public var skipped: [PipelineStep]
    /// Steps started but not finished within the time they had (their own limit or the time left); each runs on in its pass.
    public var pastLimit: [PipelineStep]

    public init(ending: Ending, skipped: [PipelineStep] = [], pastLimit: [PipelineStep] = []) {
        self.ending = ending
        self.skipped = skipped
        self.pastLimit = pastLimit
    }

    /// The value for `setTaskCompleted(success:)`.
    public var succeeded: Bool { ending == .succeeded }
}
