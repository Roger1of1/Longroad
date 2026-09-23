import Foundation

/// `AgeEngine.CalibrationGate.isCalibrating` 的五个计数（规格 6.4、第 14 节「基准年龄解除校准中」），
/// 由 `AgeInputsBuilder` 从打分夜账本、Apple 样本与睡眠算出，`AgeService` 在周更前交给门判定。
///
/// 计数口径（Task 4 传下）：`vo2MaxSamples` 与 `walkingSpeedWeeks` 是**近 8 周窗内**的计数，不是累计；
/// `daysSinceFirstScored ≥ 56` 才允许 0 样本豁免（`AgeParameters.Display.CalibrationExit.sampleWindowDays`）。
public struct CalibrationGateInputs: Sendable, Equatable, Codable {
    /// 近 8 周内合格的 Apple VO2 max 估计条数。
    public let vo2MaxSamples: Int
    /// 库里 `isScored` 的夜数（累计）。
    public let scoredNights: Int
    /// 近 35 天里 SRI 周值非 nil 的周数（≥5 有效日的 7 天窗）。
    public let sriValidWeeks: Int
    /// 近 8 周内至少有一条 iPhone 步速样本的周数。
    public let walkingSpeedWeeks: Int
    /// 首个打分周期开始到现在的整天数；没有打分周期为 0。
    public let daysSinceFirstScored: Int

    public init(vo2MaxSamples: Int, scoredNights: Int, sriValidWeeks: Int, walkingSpeedWeeks: Int, daysSinceFirstScored: Int) {
        self.vo2MaxSamples = vo2MaxSamples
        self.scoredNights = scoredNights
        self.sriValidWeeks = sriValidWeeks
        self.walkingSpeedWeeks = walkingSpeedWeeks
        self.daysSinceFirstScored = daysSinceFirstScored
    }
}
