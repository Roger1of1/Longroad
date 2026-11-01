import os

/// HealthKitSource's signposter (research BG-1, 1 November 2026): an interval around each HealthKit read a trigger waits on
/// (the source lists, a night, a day's aggregate, the intraday and heart-rate buckets, the sleep-write check), for Instruments'
/// os_signpost instrument and for device timings against the background refresh's 25-second budget.
///
/// Subsystem `com.longroad.app`, category `healthkit`. A signposter that is not recording costs almost nothing; the intervals
/// sit around whole reads, never inside a loop over samples or buckets. On Linux the `os` stand-in
/// (`tools/linux-check/os-shim/os.swift`) makes every call a no-op.
enum HealthKitSignposts {
    static let healthKit = OSSignposter(subsystem: "com.longroad.app", category: "healthkit")
}
