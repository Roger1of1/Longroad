import os

/// Storage's signposter (research BG-1, 1 November 2026): subsystem `com.longroad.app`, category `store`, for Instruments'
/// os_signpost instrument. It marks the store compaction at launch (`compaction`, with its outcome at the end) and the index
/// step after it (`indexes`, with what it created; `VitalsStoreIndexes`), which run before the container opens and so before
/// the first trigger. A signposter that is not recording costs almost nothing.
enum StorageSignposts {
    static let store = OSSignposter(subsystem: "com.longroad.app", category: "store")
}
