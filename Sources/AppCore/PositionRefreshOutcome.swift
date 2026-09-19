import Foundation

/// `SceneService.refreshPosition` 的结果：本轮识别是否判定了运动结束。
public struct PositionRefreshOutcome: Sendable, Equatable {
    public let exerciseEnded: Bool
    public let lastExerciseEnd: Date?

    public init(exerciseEnded: Bool, lastExerciseEnd: Date?) {
        self.exerciseEnded = exerciseEnded
        self.lastExerciseEnd = lastExerciseEnd
    }
}
