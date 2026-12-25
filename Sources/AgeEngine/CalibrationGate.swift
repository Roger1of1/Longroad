import Foundation

/// 冷启动「校准中」徽章的门（规格 6.4、第 14 节）。Since AgeEngine 3.7.1 it decides when a body age stops being an *early* number;
/// whether there is a number at all is `BaselineAgeEstimate.Missing`'s question (`WeeklyAgeUpdater` asks both).
///
/// The gate is open with all of:
/// - 打分夜 ≥21；SRI ≥4 个有效周；
/// - VO2 max：近 8 周窗内 ≥1 条且累计 ≥3 条。每 8 周只有 1–2 条户外估计的用户窗内计数永远到不了 3，只要累计够、
///   近期仍有样本就放行（60 日均值的后验 SD 已按 n 折算）；
/// - from age 50, 步速：近 8 周内 ≥4 周有样本。Under 50 its weight is 0 (`AgeParameters.Metric.WalkingSpeed`), so it does not hold
///   the gate there. A person with no sample at all in the last 8 weeks, 8 weeks after the first scored night, has no source for it:
///   the gate stops waiting (appendix B, item 6) and the contribution stays greyed.
///
/// Until 3.7.0 walking speed held the gate at every age, and cardio fitness was waived after 8 weeks without a sample, which released
/// a body age that did not contain it. 3.7.1 has neither (the plan of 24 December 2026, 4.3).
/// 计数口径见 `AgeParameters.Display.CalibrationExit`。
///
/// 这里只判冷启动的**首次解除**：解除是一次性的，已经显示过年龄的用户由 `WeeklyAgeUpdater` 锁存为已解除
///（`DisplayLagState.displayedDelta != nil`），窗内计数之后跌破门槛也不回到校准中。
public enum CalibrationGate {

    /// `vo2MaxSamplesTotal` 是累计合格估计条数（含窗内的，≥ `vo2MaxSamples`）。
    public static func isCalibrating(
        ageYears: Double,
        vo2MaxSamples: Int,
        vo2MaxSamplesTotal: Int,
        scoredNights: Int,
        sriValidWeeks: Int,
        walkingSpeedWeeks: Int,
        daysSinceFirstScored: Int
    ) -> Bool {
        typealias Exit = AgeParameters.Display.CalibrationExit
        precondition(ageYears.isFinite && ageYears >= 0, "ageYears must be a finite number of years")
        if scoredNights < Exit.scoredNights { return true }
        if sriValidWeeks < Exit.sriValidWeeks { return true }
        if vo2MaxSamples < 1 || vo2MaxSamplesTotal < Exit.vo2MaxSamples { return true }
        guard ageYears >= AgeParameters.Metric.WalkingSpeed.weightAge50 else { return false }
        let hasNoSource = walkingSpeedWeeks == 0 && daysSinceFirstScored >= Exit.sampleWindowDays
        return walkingSpeedWeeks < Exit.walkingSpeedWeeks && !hasNoSource
    }
}
