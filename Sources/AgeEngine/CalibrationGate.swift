import Foundation

/// 冷启动「校准中」徽章的门（规格 6.4、第 14 节；计划附录 B 第 6 条的 8 周豁免）。
///
/// 四门：VO2 max ≥3 次合格估计、打分夜 ≥21、SRI ≥4 个有效周、步速 ≥4 周。
/// 豁免：VO2 max 与步速两门只在该指标近 8 周内有过 ≥1 个样本时生效；首个打分日起已满 8 周仍 0 样本 → 视为「不可用」，
/// 不再拦着（该项贡献由调用方标灰）。不满 8 周时 0 样本仍是校准中——还不能断言这个来源不存在。
/// 计数口径见 `AgeParameters.Display.CalibrationExit`。
public enum CalibrationGate {

    public static func isCalibrating(
        vo2MaxSamples: Int,
        scoredNights: Int,
        sriValidWeeks: Int,
        walkingSpeedWeeks: Int,
        daysSinceFirstScored: Int
    ) -> Bool {
        typealias Exit = AgeParameters.Display.CalibrationExit
        if scoredNights < Exit.scoredNights { return true }
        if sriValidWeeks < Exit.sriValidWeeks { return true }
        let windowElapsed = daysSinceFirstScored >= Exit.sampleWindowDays
        if !gatePasses(count: vo2MaxSamples, required: Exit.vo2MaxSamples, windowElapsed: windowElapsed) { return true }
        if !gatePasses(count: walkingSpeedWeeks, required: Exit.walkingSpeedWeeks, windowElapsed: windowElapsed) { return true }
        return false
    }

    /// 可豁免的门：达标，或（窗已过且窗内无样本 → 不可用，不拦）。
    static func gatePasses(count: Int, required: Int, windowElapsed: Bool) -> Bool {
        count >= required || (count == 0 && windowElapsed)
    }
}
