import Foundation

/// 一个特征的「模型状态损坏」兜底状态（规格 12；阶段 4 收口，ModelEngine 2.9.0）。存在 `EngineSnapshot.stateGuards` 里，
/// 只由行与快照决定（行下标、当天一步是否被采纳、DLM 状态本身），所以全量重放与逐日推进、检查点续跑逐位相同。
///
/// R-2-2 让一天的坏步不进状态（回退到步前、当天无输出）。但步前状态本身坏了时（NaN、协方差非正定），此后每一步都会被拒，
/// 该特征从此停摆——2.7.0 回放里 35 / 120 个合成用户的睡眠 RHR 正是这样（`docs/replay-results.md` 第 11.3 节）。兜底：
/// - 每 `checkpointIntervalDays`（7）天、当天一步被采纳时记一份 DLM 状态，留最近 `retainedCheckpoints`（2）份；
/// - 连续 `corruptionStreakDays`（3）天一步被拒 → 回退到最近一份至少 `minimumCheckpointAgeDays`（7）天前的状态，
///   中间的天按缺失推进（后验 = 折扣先验，规格 5.1），比它新的记录丢掉（它们在正在变坏的那条轨迹上）；
/// - 没有这样一份 → 重新初始化为先验（规格 5.6），记下 `reinitializedAtDay`，此后 `recalibrationDays`（56）天是「校准中」。
/// 参数见 `EngineParameters.StateGuard`；执行在 `EngineRunner` 第 6 步（`EngineRunner+StateGuard.swift`）。
public struct FeatureStateGuard: Sendable, Equatable, Codable {
    /// 到上次处理的行为止，连续多少天该特征的一步被拒。一步被采纳即归零，回退或重新初始化后也归零。
    public var rejectedStreak: Int
    /// 最近几份健康状态，按 `day` 升序，至多 `retainedCheckpoints` 份。
    public var checkpoints: [FeatureStateCheckpoint]
    /// 最近一次重新初始化为先验的行下标；「校准中」过了（`recalibrationDays` 天）即清为 nil。
    public var reinitializedAtDay: Int?

    public init(rejectedStreak: Int = 0, checkpoints: [FeatureStateCheckpoint] = [], reinitializedAtDay: Int? = nil) {
        self.rejectedStreak = rejectedStreak
        self.checkpoints = checkpoints
        self.reinitializedAtDay = reinitializedAtDay
    }

    private typealias P = EngineParameters.StateGuard

    /// 第 t 行这一步被采纳：连续被拒归零；t 是记录日（`checkpointIntervalDays` 的倍数）就记下这份状态、只留最近几份。
    mutating func recordAccepted(_ dlm: DLMState, at t: Int) {
        rejectedStreak = 0
        guard t % P.checkpointIntervalDays == 0 else { return }
        checkpoints.append(FeatureStateCheckpoint(day: t, dlm: dlm))
        if checkpoints.count > P.retainedCheckpoints {
            checkpoints.removeFirst(checkpoints.count - P.retainedCheckpoints)
        }
    }

    /// 第 t 行回退可用的一份：`day ≤ t − minimumCheckpointAgeDays` 里最新的。没有时 nil。
    func restorableCheckpoint(at t: Int) -> FeatureStateCheckpoint? {
        checkpoints.last { t - $0.day >= P.minimumCheckpointAgeDays }
    }

    /// 第 t 行是否仍在重新初始化之后的「校准中」。public 给回放实验室离线重评长期层（裁定 R-F3 的网格，与引擎第 8 步同一判据）。
    public func isRecalibrating(at t: Int) -> Bool {
        reinitializedAtDay.map { t - $0 < P.recalibrationDays } ?? false
    }
}
