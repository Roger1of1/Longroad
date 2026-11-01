import os

/// AppCore's signposters (research BG-1, 1 November 2026): intervals and events for Instruments' os_signpost instrument and
/// for device timings against the background refresh's 25-second budget, under the subsystem `com.longroad.app`.
///
/// - `pipeline`: each trigger as a whole (`TriggerHub`: one name per entry, e.g. `foreground`, `backgroundRefresh`,
///   `sleepObserver`), a step a background refresh skipped or cut short for lack of time (events `stepSkipped` and
///   `stepPastLimit`, the step as the message), the report's completion after a settlement (`reportCompletion`) and the scene
///   refresh (`sceneRefresh`, with `sceneContext` for its HealthKit and store reads and `sceneSnapshot` for the write).
/// - `widget`: each widget reload request (`widgetReload`, the reason as the message) and the reloads not sent (events
///   `reloadOverBudget`, `reloadUnchanged`). The widget's own timeline builds are WidgetCore's (`WidgetSignposts`).
///
/// The other subsystems' signposters: `IngestionSignposts` (settlement, engine, store), `HealthKitSignposts` (HealthKit reads),
/// `StorageSignposts` (compaction). They complement MetricKit's `WorkSignpost` intervals in the app target, which MetricKit
/// aggregates into the daily payload; these are for traces. A signposter that is not recording costs almost nothing, and no
/// interval sits inside a loop over days, buckets or samples.
enum AppCoreSignposts {
    static let pipeline = OSSignposter(subsystem: "com.longroad.app", category: "pipeline")
    static let widget = OSSignposter(subsystem: "com.longroad.app", category: "widget")
}
