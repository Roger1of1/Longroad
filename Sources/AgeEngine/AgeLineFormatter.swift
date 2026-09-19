import Foundation

/// 点小人才出现的那一行年龄文案（规格 6.4「比实际 −3 岁 (35–39)」；规格 10.6 年龄行 3 秒）。
///
/// 区间端点 = actualAge + 区间端点 ⊕ 当日状态项（单侧：正加上界、负加下界）后四舍五入（half away from zero，与 Δ 的候选同规则）。
/// 显示点 actualAge + displayedDelta 总在括号里的区间内：整数滞后会让显示点落后于本周区间，若被挤到区间外就把该端拉到显示点。
/// 校准中 → 「校准中」。纯字符串、无 locale；负号用 U+2212、区间连字符用 en dash。
public enum AgeLineFormatter {

    public static let calibratingText = "校准中"

    public static func line(actualAgeYears: Int, estimate: BaselineAgeEstimate, statusAdjustment: Double) -> String {
        guard !estimate.isCalibrating, let displayed = estimate.displayedDelta else {
            return calibratingText
        }
        precondition(statusAdjustment.isFinite, "statusAdjustment 必须是有限数")
        var lower = Double(actualAgeYears) + estimate.interval.lower
        var upper = Double(actualAgeYears) + estimate.interval.upper
        if statusAdjustment > 0 {
            upper += statusAdjustment
        } else {
            lower += statusAdjustment
        }
        let point = actualAgeYears + displayed
        let lowerInt = min(Int(lower.rounded(.toNearestOrAwayFromZero)), point)
        let upperInt = max(Int(upper.rounded(.toNearestOrAwayFromZero)), point)
        return "比实际 \(signedDelta(displayed)) 岁 (\(lowerInt)–\(upperInt))"
    }

    /// −3 / +3 / ±0。
    static func signedDelta(_ delta: Int) -> String {
        if delta < 0 { return "−\(-delta)" }
        if delta > 0 { return "+\(delta)" }
        return "±0"
    }
}
