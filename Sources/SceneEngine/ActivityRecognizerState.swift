import Foundation

/// `ActivityRecognizer.step` 的跨桶状态（规格 10.4）。调用方每桶传入并接收更新后的值，逐日持久化。
///
/// 全部字段 `Codable`，往返后 `==`（阶段 3 计划 Global Constraints「识别器若有跨次调用的状态，
/// 状态类型 Codable 且往返 ==」）。
public struct ActivityRecognizerState: Sendable, Equatable, Codable {
    /// 当前已确认（结算）的识别状态。
    public var current: ActivityState
    /// 正在累积、尚未确认的候选态；nil = 没有候选在累积（当前态与本桶满足条件的最高态一致，或没有态满足条件，
    /// 例如慢走 20–100 步/5 min）。
    public var candidate: ActivityState?
    /// 候选态已连续满足的桶数。
    public var candidateBuckets: Int
    /// 当前态退出宽限剩余桶数；静坐与未知恒为 0（三态里最低层，没有更低层可回落）。
    public var exitGraceRemaining: Int
    /// 当前态自何时起（供 `PostureMapper` 的 `stateDuration` 用；`.initial` 为 nil）。
    public var stateSince: Date?
    /// 最近一次运动状态结束的时刻（供 10.5 运动会话收尾），无运动记录为 nil。
    public var lastExerciseEnd: Date?
    /// 最近一次有心率样本的桶起点；nil = 从未见过心率样本。
    public var lastHeartRateAt: Date?

    public init(
        current: ActivityState,
        candidate: ActivityState?,
        candidateBuckets: Int,
        exitGraceRemaining: Int,
        stateSince: Date?,
        lastExerciseEnd: Date?,
        lastHeartRateAt: Date?
    ) {
        self.current = current
        self.candidate = candidate
        self.candidateBuckets = candidateBuckets
        self.exitGraceRemaining = exitGraceRemaining
        self.stateSince = stateSince
        self.lastExerciseEnd = lastExerciseEnd
        self.lastHeartRateAt = lastHeartRateAt
    }

    /// 冷启动初值：未知态，没有候选、没有宽限、从未见过样本。
    public static let initial = ActivityRecognizerState(
        current: .unknown, candidate: nil, candidateBuckets: 0,
        exitGraceRemaining: 0, stateSince: nil, lastExerciseEnd: nil, lastHeartRateAt: nil
    )
}
