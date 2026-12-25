import Foundation

/// 点小人才出现的那一行年龄（规格 6.4「比实际 −3 岁 (35–39)」；规格 10.6 年龄行 3 秒）。This is the stored form; what the widget
/// shows has no range (`AgeLineText`, D-UI-25).
///
/// 区间端点 = actualAge + 区间端点 ⊕ 当日状态项（单侧：正加上界、负加下界）后四舍五入（half away from zero，与 Δ 的候选同规则）。
/// 显示点 actualAge + displayedDelta 总在括号里的区间内：整数滞后会让显示点落后于本周区间，若被挤到区间外就把该端拉到显示点。
/// 校准中 → `.calibrating`。纯函数、无 locale。
///
/// 阶段 5 copy-en（裁定 R-P5-A6）：算出的是语言中立的 `AgeLine`；结算表存它的存储形（`line(...)` = `AgeLine.storedText`，
/// 阶段 3 起逐字不变：负号 U+2212、区间 en dash），显示时由 `AgeLine.display(storedText:language:)` 按语言渲染。
public enum AgeLineFormatter {

    /// 校准中的存储形（结算骨架与默认值用）。
    public static let calibratingText = AgeLine.storedCalibrating

    /// 结构化的一行。
    public static func ageLine(actualAgeYears: Int, estimate: BaselineAgeEstimate, statusAdjustment: Double) -> AgeLine {
        guard !estimate.isCalibrating, let displayed = estimate.displayedDelta else {
            return .calibrating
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
        return .estimate(delta: displayed, lower: lowerInt, upper: upperInt)
    }

    /// 存储形（结算表的 `ageLine` 列）。
    public static func line(actualAgeYears: Int, estimate: BaselineAgeEstimate, statusAdjustment: Double) -> String {
        ageLine(actualAgeYears: actualAgeYears, estimate: estimate, statusAdjustment: statusAdjustment).storedText
    }

    /// −3 / +3 / ±0。
    static func signedDelta(_ delta: Int) -> String {
        AgeLine.signedDelta(delta)
    }
}
