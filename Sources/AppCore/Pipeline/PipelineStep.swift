import Foundation

/// The steps of a trigger's pipeline that a background refresh's time budget bounds (`TriggerHub` type doc "Background time
/// budget"), in their order. The raw values name them in the logs, in the `stepSkipped` / `stepPastLimit` signpost events and
/// in the background-refresh record (`BackgroundRefreshRun`, research BG-1); they are stored, so they never change.
public enum PipelineStep: String, Sendable, Equatable, CaseIterable {
    case settlement
    case actionDecision
    case report
    case sceneRefresh
    case notifications
    case lateFill
    case weeklyJobs
    case backfill
}
