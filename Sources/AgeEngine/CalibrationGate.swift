import Foundation

/// 冷启动「校准中」徽章的门（规格 6.4、第 14 节；计划附录 B 第 6 条的 8 周豁免）。
///
/// 四门：VO2 max ≥3 次合格估计、打分夜 ≥21、SRI ≥4 个有效周、步速 ≥4 周。
/// - VO2 max：近 8 周窗内 ≥1 条且累计 ≥3 条。每 8 周只有 1–2 条户外估计的用户窗内计数永远到不了 3，只要累计够、
///   近期仍有样本就放行（60 日均值的后验 SD 已按 n 折算）。
/// - 步速：近 8 周内 ≥4 周有样本（累计即窗内计数）。
/// 豁免：VO2 max 与步速两门只在该指标近 8 周内有过 ≥1 个样本时生效；首个打分日起已满 8 周仍 0 样本 → 视为「不可用」，
/// 不再拦着（该项贡献由调用方标灰）。不满 8 周时 0 样本仍是校准中——还不能断言这个来源不存在。
/// 计数口径见 `AgeParameters.Display.CalibrationExit`。
///
/// 这里只判冷启动的**首次解除**：解除是一次性的，已经显示过年龄的用户由 `WeeklyAgeUpdater` 锁存为已解除
///（`DisplayLagState.displayedDelta != nil`），窗内计数之后跌破门槛也不回到校准中。
public enum CalibrationGate {

    /// `vo2MaxSamplesTotal` 是累计合格估计条数（含窗内的，≥ `vo2MaxSamples`）。
    public static func isCalibrating(
        vo2MaxSamples: Int,
        vo2MaxSamplesTotal: Int,
        scoredNights: Int,
        sriValidWeeks: Int,
        walkingSpeedWeeks: Int,
        daysSinceFirstScored: Int
    ) -> Bool {
        typealias Exit = AgeParameters.Display.CalibrationExit
        if scoredNights < Exit.scoredNights { return true }
        if sriValidWeeks < Exit.sriValidWeeks { return true }
        let windowElapsed = daysSinceFirstScored >= Exit.sampleWindowDays
        if !gatePasses(
            windowCount: vo2MaxSamples, totalCount: vo2MaxSamplesTotal, required: Exit.vo2MaxSamples, windowElapsed: windowElapsed
        ) { return true }
        if !gatePasses(
            windowCount: walkingSpeedWeeks, totalCount: walkingSpeedWeeks, required: Exit.walkingSpeedWeeks, windowElapsed: windowElapsed
        ) { return true }
        return false
    }

    /// 可豁免的门：窗内有样本且累计达标，或（窗已过且窗内无样本 → 不可用，不拦）。
    /// 累计就是窗内计数时（步速）等价于「窗内达标」。
    static func gatePasses(windowCount: Int, totalCount: Int, required: Int, windowElapsed: Bool) -> Bool {
        (windowCount >= 1 && totalCount >= required) || (windowCount == 0 && windowElapsed)
    }
}
