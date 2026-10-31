import Foundation
import SceneEngine

/// 活动识别的跨次持久化状态（规格 10.4；`ActivityRecognitionStore` 存到 App Group UserDefaults）。
///
/// **Final and recent buckets** (30 October 2026, `docs/research/2026-10-30-update-latency.md`): heart rate comes from the Watch,
/// whose samples reach the phone minutes, at worst about an hour, late (spec 11.5). A bucket read once, right after it ended, could
/// lack its samples for good. So `state` is advanced only over buckets that ended at least
/// `AppCoreConstants.Intraday.recognitionRereadWindow` ago (final), and every refresh advances a copy of it over the newer complete
/// buckets as HealthKit has them then (`recent`): late samples correct the posture. Without late data the two passes see the
/// same buckets in the same order as one pass did, so the state is the same. Snapshots saved before have no `recent` (nil).
public struct ActivityRecognitionSnapshot: Sendable, Equatable, Codable {
    /// `ActivityRecognizer.step` 的跨桶状态, through the final buckets (`lastProcessedBucketStart`).
    public var state: ActivityRecognizerState
    /// The start of the latest final bucket `state` has been advanced over (the JSON key predates the recent pass).
    public var lastProcessedBucketStart: Date?
    /// `state` advanced over the complete buckets after `lastProcessedBucketStart` at the latest refresh; nil before the first
    /// refresh that had any, and in snapshots saved before 30 October 2026.
    public var recent: ActivityRecognizerState?
    /// The start of the latest bucket `recent` has been advanced over.
    public var recentThrough: Date?

    public init(
        state: ActivityRecognizerState = .initial, lastProcessedBucketStart: Date? = nil,
        recent: ActivityRecognizerState? = nil, recentThrough: Date? = nil
    ) {
        self.state = state
        self.lastProcessedBucketStart = lastProcessedBucketStart
        self.recent = recent
        self.recentThrough = recentThrough
    }

    /// The state through the latest complete bucket: the picture and the session service read this one.
    public var current: ActivityRecognizerState {
        recent ?? state
    }
}
