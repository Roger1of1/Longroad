import Foundation
import os

/// A background refresh's time budget inside `TriggerHub` (type doc "Background time budget"): the deadline every step is cut
/// to, and the steps it skipped or that ran past the time they had, for the run's record (research BG-1). One per background
/// pipeline, created and used on the hub's actor only; each note is also a signpost event (`AppCoreSignposts.pipeline`).
final class BackgroundBudget {
    let deadline: Date
    private(set) var skipped: [PipelineStep] = []
    private(set) var pastLimit: [PipelineStep] = []

    init(deadline: Date) {
        self.deadline = deadline
    }

    /// `step` did not start for lack of time.
    func noteSkipped(_ step: PipelineStep) {
        skipped.append(step)
        AppCoreSignposts.pipeline.emitEvent("stepSkipped", "\(step.rawValue, privacy: .public)")
    }

    /// `step` started but did not finish within the time it had.
    func notePastLimit(_ step: PipelineStep) {
        pastLimit.append(step)
        AppCoreSignposts.pipeline.emitEvent("stepPastLimit", "\(step.rawValue, privacy: .public)")
    }

    /// The pipeline's result with these notes.
    func result(_ ending: BackgroundRefreshResult.Ending) -> BackgroundRefreshResult {
        BackgroundRefreshResult(ending: ending, skipped: skipped, pastLimit: pastLimit)
    }
}
