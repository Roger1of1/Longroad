import Foundation

/// `UnivariateCUSUM.step` 一夜的输出。纯值，不持久化（持久化的是 `CUSUMState`）。
public struct CUSUMStep: Sendable, Equatable {
    /// 更新后的统计量 S_t（缺失夜 = 更新前的值，或 >14 夜重置后的 0）。
    public let statistic: Double
    /// S_t > threshold × thresholdMultiplier（严格大于，与 Task 10 模拟里的判定一致）。缺失夜恒为 false——没有观测就没有判定（R-9-1）。
    public let isOverThreshold: Bool
    /// 规格 7.1 推送规则的前半：「确认层越阈且次夜仍越阈」——确认成立。当夜越阈且上一夜（dayIndex − 1）也是越阈观测夜。
    /// 2.2.0 起确认成立还要过次要通道门才是红，门由 `EngineRunner` 第 5 步判（本类型不看呼吸率与皮温）；门没开时调用方
    /// 不清零，`alarmDay` 留在当夜，次夜仍越阈就再确认一次。
    /// `step` 在红色后不清零统计量；Task 14 在红色当夜调 `resetDetector()` 并写 `AcuteRuleState.lastRedDay`（引擎内只有行为层的
    /// 14 天屏蔽读它）。规格 7.1「红色后 7 天内最多再报 1 次升级」的限流**引擎不做**：清零后持续 z ≈ 3 的病程每 3–4 天会再出一次
    /// 红，限流在推送层：阶段 4 Task 12 的 `AppCore.AcutePushPolicy` 按逐夜 `cusumIsRed` 把红夜按 7 天链式分事件、以首推日分窗限流升级
    ///（`EngineParameters.AcuteRules.redEscalationWindowDays`）。
    public let isConfirmedRed: Bool
    /// S_t > 0 且本段连续 > 0 的天数不超过冻结上限 L。规格 7.1：「CUSUM 统计量 > 0 期间冻结第 5 节 DLM 的水平更新」，
    /// 冻结至多 L 天（控制者裁定 R4-5-1：缓慢持续的上升让统计量长期 > 0 时，水平不能被永久冻住）。接
    /// `FeatureFilter.step(..., cusumFrozen:)`，按键区分（哪些特征受冻结）在 Task 6 的 `FeatureFilter.mask` 里做。
    /// 缺失夜也按当前统计量与本段天数给：缺失不解冻，本段天数照计。
    public let freezesLevel: Bool

    public init(statistic: Double, isOverThreshold: Bool, isConfirmedRed: Bool, freezesLevel: Bool) {
        self.statistic = statistic
        self.isOverThreshold = isOverThreshold
        self.isConfirmedRed = isConfirmedRed
        self.freezesLevel = freezesLevel
    }
}
