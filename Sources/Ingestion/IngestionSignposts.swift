import os

/// Ingestion's signposters (research BG-1, 1 November 2026): intervals for Instruments' os_signpost instrument and for device
/// timings against the background refresh's 25-second budget, all under the subsystem `com.longroad.app`.
///
/// - `pipeline`: a settlement as a whole (`settlement`, the trigger as its message, the result at its end) and the day's
///   report core (`reportAssembly`).
/// - `engine`: an engine run (`engineRun`), its store read and decode (`engineInputs`), the computation by mode (`engineReplay`,
///   `engineResume`, `engineAdvance`: replay against incremental) and its writes (`engineWrite`).
/// - `store`: the Apple nights assembled from the store (`nightAssembly`).
///
/// The HealthKit reads a settlement makes are HealthKitSource's (`HealthKitSignposts`, category `healthkit`). The intervals sit
/// around whole steps, never inside the engine's per-day loop; a signposter that is not recording costs almost nothing. This
/// file imports `os`, so the Linux check leaves it out with the other Ingestion files that do (`tools/linux-check`), and the
/// pure engines never see it (`SignpostGuardTests`).
enum IngestionSignposts {
    static let pipeline = OSSignposter(subsystem: "com.longroad.app", category: "pipeline")
    static let engine = OSSignposter(subsystem: "com.longroad.app", category: "engine")
    static let store = OSSignposter(subsystem: "com.longroad.app", category: "store")
}
