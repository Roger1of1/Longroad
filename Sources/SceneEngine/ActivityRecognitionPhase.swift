import Foundation

/// 逐桶推进活动识别的枚举状态机，把 `ActivityRecognizer.hasExerciseEnded`（必须在本桶更新**前**的快照上问）与
/// `ActivityRecognizer.step`（更新）绑成一次 `advance`，调用方拿不到「先 step 再问」的机会（Task 7 报告疑虑 2）。
///
/// - `.awaiting(state)`：持有下一桶更新前的快照。
/// - `.advanced(state:exerciseEnded:)`：本桶已推进；`exerciseEnded` 是在更新前快照上判定的「这一桶运动结束」，
///   `state` 是更新后的状态。再次 `advance` 就从这个 `state` 出发。
///
/// 用法（Task 12）：`var phase = ActivityRecognitionPhase(state: stored)`，逐桶 `phase.advance(...)`，
/// 每桶后读 `phase.exerciseEnded` 触发会话收尾，最后持久化 `phase.state`。
public enum ActivityRecognitionPhase: Sendable, Equatable {
    case awaiting(ActivityRecognizerState)
    case advanced(state: ActivityRecognizerState, exerciseEnded: Bool)

    public init(state: ActivityRecognizerState) {
        self = .awaiting(state)
    }

    /// 当前（最新）的识别状态。
    public var state: ActivityRecognizerState {
        switch self {
        case .awaiting(let state), .advanced(let state, _): state
        }
    }

    /// 最近一次 `advance` 是否判定了运动结束；尚未推进过为 false。
    public var exerciseEnded: Bool {
        if case .advanced(_, let ended) = self { return ended }
        return false
    }

    /// 推进一桶：先在更新前快照上判「运动结束」，再更新状态。返回本桶的识别状态。
    @discardableResult
    public mutating func advance(bucket: ActivityBucket, baseline: Double, isIntermittentWorkout: Bool) -> ActivityState {
        var next = state
        let ended = ActivityRecognizer.hasExerciseEnded(next, bucket: bucket, baseline: baseline)
        let current = ActivityRecognizer.step(&next, bucket: bucket, baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
        self = .advanced(state: next, exerciseEnded: ended)
        return current
    }
}
