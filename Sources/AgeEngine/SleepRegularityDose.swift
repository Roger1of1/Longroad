import Foundation
import VitalsCore

/// SRI 的剂量曲线（阶段 7 Task 6，AgeEngine 3.4.0；规格 6.3 SRI 行、裁定 R-P7-8、审计第 1 项）。纯函数、确定性。
///
/// ln HR(SRI) 在 Windred 2024 五分位中位的节点之间线性（**分段对数线性**），Q1 中位（65.10）以下与 Q5 中位（89.80）以上**平坦**：
/// 原文 Q4→Q5 已经变平，不外推（3.3.0 的「每 +10 分 HR 0.87」在中位以上一直往下走，高估「年轻」）。参照点是队列中位 81.0，
/// 那里年数恰为 0。节点、CI 与参照都在 `AgeParameters.Metric.SleepRegularity`（出处与页码在那里）。
///
/// 单项年数（未截断，与其余各项同一口径；w is c = 0.8 since 3.8.0）：
/// ```
/// years = r · w · (ln HR(SRI − s) − ln HR(参照)) / b
/// ```
/// 正数 = 偏老（SRI 低于参照 → ln HR 更大）。s 是处理方式的平移（节点与参照整体右移 s 分，等价于在 SRI − s 处求值、参照不动），
/// 中心取 s = 0；区间的系统项取 s = ±5（`processingShift`）。计划 Task 6 规则里的式子前面多了一个负号——那样 SRI 高反而偏老，
/// 与 U 表「SRI 偏低 → 偏老」相反，按正负号的本意实现（裁定 R-P7-A2）。
public enum SleepRegularityDose {

    private typealias P = AgeParameters.Metric.SleepRegularity

    /// 节点（SRI 分，HR 对 Q1）：Windred 2024 Table 1 五分位中位 × Table 2 全调整模型 HR。
    public static let knots: [(sri: Double, hazardRatio: Double)] = P.knots
    /// 参照点（队列中位，Δ = 0）。
    public static let referenceSRI: Double = P.reference

    /// 求值用哪条曲线：点估计，或 Table 2 的 95% CI 下沿 / 上沿逐节点连成的曲线（区间的「HR CI」一项，裁定 R-P7-A3）。
    public enum Curve: Sendable, CaseIterable {
        case point
        case lowerConfidence
        case upperConfidence
    }

    // MARK: - 曲线

    /// ln HR(SRI)（对 Q1）：节点间线性，两端平坦。NaN 落到首值（`PiecewiseLinear` 的约定）；调用方只传有限值。
    public static func lnHazardRatio(sri: Double) -> Double {
        lnHazardRatio(sri: sri, curve: .point)
    }

    public static func lnHazardRatio(sri: Double, curve: Curve) -> Double {
        let ys: [Double]
        switch curve {
        case .point: ys = pointLn
        case .lowerConfidence: ys = lowerConfidenceLn
        case .upperConfidence: ys = upperConfidenceLn
        }
        return PiecewiseLinear.interpolate(xs: knotSRI, ys: ys, at: sri)
    }

    // MARK: - 年数

    /// 单项年数：r · w · (ln HR(SRI) − ln HR(参照)) / b。参照处恰为 0；SRI 越高越负（越年轻），Q5 中位以上不再变。
    public static func years(sri: Double, retention: Double, weight: Double, b: Double) -> Double {
        years(sri: sri, retention: retention, weight: weight, b: b, curve: .point, shift: 0)
    }

    /// 同上，另选曲线与处理方式平移 `shift`（节点与参照整体右移 `shift` 分 ⇔ 在 SRI − `shift` 处求值、参照不动）。
    public static func years(sri: Double, retention: Double, weight: Double, b: Double, curve: Curve, shift: Double) -> Double {
        precondition(sri.isFinite && shift.isFinite, "SRI 与平移必须是有限数")
        precondition(b > 0 && b.isFinite, "b 必须是正有限数")
        let delta = lnHazardRatio(sri: sri - shift, curve: curve) - lnHazardRatio(sri: referenceSRI, curve: curve)
        return retention * weight * delta / b
    }

    /// AgeEngine 3.3.0 的线性剂量（每 +10 分 HR 0.87、参照 80、截断 [60, 95]）：r · w · ln(0.87) / b / 10 × (截断后的 SRI − 80)，
    /// 求值顺序与 3.3.0 的 `BaselineAgeCalculator.contributions` 相同。**只供对照**（回放实验室 U 表的「现行」行、lr-inspect 第 8 节）。
    public static func legacyLinearYears(sri: Double, retention: Double, weight: Double, b: Double) -> Double {
        typealias L = P.Legacy
        let deviation = min(max(sri, P.clampRange.lowerBound), P.clampRange.upperBound) - L.reference
        let yearsPerPoint = log(L.hazardRatioPer10Points) / b / L.unitPoints
        return retention * weight * yearsPerPoint * deviation
    }

    // MARK: - 节点表（ln 预先算好）

    static let knotSRI: [Double] = P.knots.map(\.sri)
    static let pointLn: [Double] = P.knots.map { log($0.hazardRatio) }
    static let lowerConfidenceLn: [Double] = P.knotHazardRatioCI.map { log($0.lowerBound) }
    static let upperConfidenceLn: [Double] = P.knotHazardRatioCI.map { log($0.upperBound) }
}
