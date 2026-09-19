import Foundation
import ModelEngine

/// 一次基准年龄计算的全部输入（规格 6.2–6.3）。纯值；同一输入两次计算逐位相同。
public struct AgeInputs: Sendable, Equatable, Codable {
    public let profile: UserProfile
    /// 缺失的指标不出现在字典里；出现但 `isStale` 的指标贡献为 0 并标灰。
    public let metrics: [AgeMetric: MetricObservation]
    /// 规格 6.3：实验室值 − 同期 Apple 60 日均值（mL/kg/min），加到 VO2 max 观测值上再截断；
    /// nil → 不加偏置，Task 4 显示 ±`uncalibratedBiasYears` 的偏置区间。
    public let vo2MaxCalibrationOffset: Double?
    /// 规格 16.4：睡眠 RHR 参照点设置页可调；nil → 按性别默认（60 男 / 64 女）。
    public let sleepRHRReferenceOverride: Double?
    /// 规格 6.3：90 日内有高血压提示事件。不改中心值；Task 4 把区间上界 +2 岁。
    public let hasRecentHypertensionEvent: Bool

    public init(
        profile: UserProfile,
        metrics: [AgeMetric: MetricObservation],
        vo2MaxCalibrationOffset: Double? = nil,
        sleepRHRReferenceOverride: Double? = nil,
        hasRecentHypertensionEvent: Bool = false
    ) {
        precondition(vo2MaxCalibrationOffset?.isFinite ?? true, "vo2MaxCalibrationOffset 必须是有限数")
        precondition(sleepRHRReferenceOverride?.isFinite ?? true, "sleepRHRReferenceOverride 必须是有限数")
        self.profile = profile
        self.metrics = metrics
        self.vo2MaxCalibrationOffset = vo2MaxCalibrationOffset
        self.sleepRHRReferenceOverride = sleepRHRReferenceOverride
        self.hasRecentHypertensionEvent = hasRecentHypertensionEvent
    }
}
