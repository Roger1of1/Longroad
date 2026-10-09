import Foundation
import SceneEngine

/// 活动识别的跨次持久化状态（规格 10.4；`ActivityRecognitionStore` 存到 App Group UserDefaults）。
public struct ActivityRecognitionSnapshot: Sendable, Equatable, Codable {
    /// `ActivityRecognizer.step` 的跨桶状态。
    public var state: ActivityRecognizerState
    /// 最近一次已推进的**完整**桶的起点；位置刷新只推进起点晚于它的桶（简报「逐桶推进只处理新桶」）。
    public var lastProcessedBucketStart: Date?

    public init(state: ActivityRecognizerState = .initial, lastProcessedBucketStart: Date? = nil) {
        self.state = state
        self.lastProcessedBucketStart = lastProcessedBucketStart
    }
}
