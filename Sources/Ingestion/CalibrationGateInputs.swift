import Foundation

/// `AgeEngine.CalibrationGate.isCalibrating` 的六个计数（规格 6.4、第 14 节「基准年龄解除校准中」），
/// 由 `AgeInputsBuilder` 从打分夜账本、Apple 样本与睡眠算出，`AgeService` 在周更前交给门判定。
///
/// 计数口径（Task 4 传下）：`vo2MaxSamples` 与 `walkingSpeedWeeks` 是**近 8 周窗内**的计数，不是累计；
/// `daysSinceFirstScored ≥ 56` 才允许 0 样本豁免（`AgeParameters.Display.CalibrationExit.sampleWindowDays`）。
/// VO2 max 另有累计条数 `vo2MaxSamplesTotal`：门是「窗内 ≥1 且累计 ≥3」。
public struct CalibrationGateInputs: Sendable, Equatable, Codable {
    /// 近 8 周内合格的 Apple VO2 max 估计条数。
    public let vo2MaxSamples: Int
    /// HealthKit 里累计合格的 Apple VO2 max 估计条数（有限、在可信范围内、不晚于周更时刻；含窗内的）。
    public let vo2MaxSamplesTotal: Int
    /// 库里 `isScored` 的夜数（累计）。
    public let scoredNights: Int
    /// 近 35 天里 SRI 周值非 nil 的周数（≥5 有效日的 7 天窗）。
    public let sriValidWeeks: Int
    /// 近 8 周内至少有一条 iPhone 步速样本的周数。
    public let walkingSpeedWeeks: Int
    /// 首个打分周期开始到现在的整天数；没有打分周期为 0。
    public let daysSinceFirstScored: Int

    public init(
        vo2MaxSamples: Int, vo2MaxSamplesTotal: Int, scoredNights: Int,
        sriValidWeeks: Int, walkingSpeedWeeks: Int, daysSinceFirstScored: Int
    ) {
        self.vo2MaxSamples = vo2MaxSamples
        self.vo2MaxSamplesTotal = vo2MaxSamplesTotal
        self.scoredNights = scoredNights
        self.sriValidWeeks = sriValidWeeks
        self.walkingSpeedWeeks = walkingSpeedWeeks
        self.daysSinceFirstScored = daysSinceFirstScored
    }

    private enum CodingKeys: String, CodingKey {
        case vo2MaxSamples, vo2MaxSamplesTotal, scoredNights, sriValidWeeks, walkingSpeedWeeks, daysSinceFirstScored
    }

    /// AgeEngine 3.2.0 之前的 `ageWeekly` 事件没有 `vo2MaxSamplesTotal`：按窗内计数补（累计 ≥ 窗内，是下界）。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let windowCount = try container.decode(Int.self, forKey: .vo2MaxSamples)
        self.init(
            vo2MaxSamples: windowCount,
            vo2MaxSamplesTotal: try container.decodeIfPresent(Int.self, forKey: .vo2MaxSamplesTotal) ?? windowCount,
            scoredNights: try container.decode(Int.self, forKey: .scoredNights),
            sriValidWeeks: try container.decode(Int.self, forKey: .sriValidWeeks),
            walkingSpeedWeeks: try container.decode(Int.self, forKey: .walkingSpeedWeeks),
            daysSinceFirstScored: try container.decode(Int.self, forKey: .daysSinceFirstScored)
        )
    }
}
