import Foundation

/// 实验的结局（规格 9.2）：近端主结局自评、近端次要结局段心率抬升、远端次要结局当夜 d；另加自评的敏感性分析（阶段 7 Task 8）。
public enum OutcomeKind: String, Sendable, Codable {
    /// 读段结束时的自评 1–5（主结局；三态只看它）。阶段 7 Task 8 起（`analysis-v2`）只用主分析集：合格 ∩ 被提示 ∩ 窗内应答
    ///（`ExperimentUnit.answeredPrompt`，裁定 R-P7-9）。
    case rating
    /// 段心率抬升（bpm；只收覆盖 ≥ 60% 的单元；只报方向）。
    case heartRate
    /// 会话所在周期之后那个周期的 ln rMSSD `deviationFromLevel`（日级；只报方向）。
    case distalHRV
    /// 自评的敏感性分析（阶段 7 Task 8）：合格且有任何自评的单元——含会话结束的自评与窗外的分段自评，即 `analysis-v1` 的口径。
    /// 这些自评可能带停止的选择偏倚，所以只报方向，永不出态、不投票。
    case ratingSensitivity
}
