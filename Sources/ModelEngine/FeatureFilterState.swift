import Foundation

/// 一个特征的滤波器全部状态：DLM 的 (m, C, n, S) 加三个计数。
///
/// 规格 5.7（样本质量）、11.1（engineState 存储布局）。`EngineSnapshot.filters` 按 `FeatureKey` 各存一份，
/// 所以必须 `Codable`，且编解码往返后 `==` 成立（全局约束）。
public struct FeatureFilterState: Sendable, Equatable, Codable {
    /// 折扣 DLM 的后验状态。
    public var dlm: DLMState
    /// `isScored` 且该特征当夜观测非 nil 的累计夜数，与掩码无关（TRAVEL、协变量缺失的夜也计）。
    /// 供规格 5.6 的先验替换（第 15 夜起，R-4-6）、观测噪声重估（≥30 夜）、个人 β 准入（≥90 夜，规格 5.3）
    /// 与 `ColdStartGate.activeLayers(scoredNights:daysSinceFirstScored:)` 使用。
    /// 冷启动门控只读 `EngineParameters.Runner.gateFeatureKey`（`.sleepRHR`，确认层主通道；EXOGENOUS 夜 HRV/RHR 同时
    /// 置 nil，与 `.lnRMSSD` 计数相同）这一份；其余键（尤其 `vo2Max`、`walkingSpeed` 这类稀疏观测）的计数只供各自的
    /// 观测噪声重估与 β 准入用，不参与冷启动判定，避免稀疏性反复触发规格 5.7 的重置线。
    public var scoredNightCount: Int
    /// 规格 5.7：硬件更换后过程噪声 ×10 的剩余天数（日历天，缺失日也计）。
    /// 触发方把它置为 `EngineParameters.hardwareChangeDurationDays`，`FeatureFilter.step` 每推进一天递减一次，到 0 停止。
    /// 触发判定不在本类型里：阶段 4 Task 4 起由 `EngineRunner` 第 0 步在 `FeatureRow.hardwareChanged` 的行置位
    ///（`EngineSnapshot.applyHardwareChange`，用户在设置里登记的更换日期；自动检测不做）。
    /// 状态按特征各自一份，触发方只对 WHOOP 来源的特征（`EngineParameters.hardwareChangeFeatureKeys`）置位。
    public var hardwareChangeDaysRemaining: Int
    /// 该特征连续多少天没有可用观测（标签把观测置 nil、未打分、占位行都算；TRAVEL 与协变量缺失有观测，不算）。
    /// 供 `ColdStartGate.resetKind(consecutiveMissingDays:)`：>14 天重置检测器，>60 天重新冷启动（规格 5.7）。
    /// 重置判定只读 `EngineParameters.Runner.gateFeatureKey`（`.sleepRHR`）这一份，理由同 `scoredNightCount`。
    public var consecutiveMissing: Int

    public init(
        dlm: DLMState,
        scoredNightCount: Int = 0,
        hardwareChangeDaysRemaining: Int = 0,
        consecutiveMissing: Int = 0
    ) {
        self.dlm = dlm
        self.scoredNightCount = scoredNightCount
        self.hardwareChangeDaysRemaining = hardwareChangeDaysRemaining
        self.consecutiveMissing = consecutiveMissing
    }
}
