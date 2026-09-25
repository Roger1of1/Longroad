import Foundation

/// 「开始前要多少单元 / 多少天」（阶段 7 计划 Task 9，裁定 R-P7-11、R-P7-B8；规格 9.3 功效段）。纯函数。
///
/// p = 0.5 的中心化回归里主效应的 SE ≈ 2σ/√n（σ = 本人自评残差 SD），置信序列半宽 = m(n) · SE（`ConfidenceSequence.multiplier`）。
/// 对 n = 60…2,000 找最小的 n：
///
/// - **检出**（真效应 δ > 0）：(m(n) + z_π) · 2σ/√n ≤ δ，z_π = Φ⁻¹(π)——下界 > 0 的概率 ≥ π；与规格 9.3 功效段同一式
///  （σ = 1、π = 0.8 时 60 个约 1.0 SD、150 个约 0.64、365 个约 0.42）。
/// - **等价**（真效应 0）：(m(n) + z) · 2σ/√n < 0.5，z = Φ⁻¹((1 + π)/2)——整个置信序列落进 (−0.5, +0.5) 的概率 ≥ π
///  （|β̂| < 0.5 − m·SE）。π → 0 时 z → 0，就是计划原式 m(n) · 2σ/√n < 0.5 的「最早可达」点（σ = 1 时约 152 个单元，审计与
///   R-P7-11 说的「约 150 可达」）；给用户的「开始前要多少天」用 π = 0.8（σ = 1 时约 316 个单元，裁定 R-P7-B8）。
///
/// 只是按渐近式的估算：按日聚合的 Newey–West、取整的自评与协变量都会让实际需要略多，零假设模拟（`AttritionNullSimulationTests` 模拟 5）
/// 核对 σ ≈ 1 时 n = 365 的可达比例。
public enum ExperimentForecast {

    /// 所需单元数（该因子处理列非 0 的单元）；参数无效或 2,000 个之内达不到为 nil。`sd` 为本人自评残差 SD（不可得时用
    /// `ExperimentConstants.Equivalence.defaultResidualSD`）；`power` ∈ [0, 1)（检出要 > 0）。
    public static func unitsNeeded(sd: Double, goal: ForecastGoal, power: Double) -> Int? {
        guard sd.isFinite, sd > 0, power.isFinite, power >= 0, power < 1 else { return nil }
        let range = ExperimentConstants.Equivalence.forecastUnitRange
        switch goal {
        case .equivalence:
            let margin = ExperimentConstants.Equivalence.margin
            let z = power == 0 ? 0 : StandardNormal.quantile((1 + power) / 2)
            return range.first { n in (ConfidenceSequence.multiplier(n: n) + z) * standardError(sd: sd, n: n) < margin }
        case .detect(let effect):
            guard effect.isFinite, effect > 0, power > 0 else { return nil }
            let z = StandardNormal.quantile(power)
            return range.first { n in (ConfidenceSequence.multiplier(n: n) + z) * standardError(sd: sd, n: n) <= effect }
        }
    }

    /// 所需日历日：⌈单元 / 每日单元⌉，且不少于三态说话所需的 56 个有单元的日（`ExperimentConstants.Analysis.minimumClaimDays`）。
    /// `unitsPerDay` 是该因子每个日历日平均进主分析集的单元（含没读书的日）；≤ 0、非有限或单元为负时为 nil。
    public static func daysNeeded(units: Int, unitsPerDay: Double) -> Int? {
        guard units >= 0, unitsPerDay.isFinite, unitsPerDay > 0 else { return nil }
        let days = (Double(units) / unitsPerDay).rounded(.up)
        guard days.isFinite, days < Double(Int.max) else { return nil }
        return max(ExperimentConstants.Analysis.minimumClaimDays, Int(days))
    }

    /// 从一个主效应估计反推本人的自评残差 SD：SE ≈ 2σ/√n → σ ≈ SE · √n / 2（按日聚合 HAC 的 SE，已含日内相关）。n < 1 或 SE 无效为 nil。
    public static func impliedResidualSD(_ estimate: FactorEstimate) -> Double? {
        guard estimate.n >= 1, estimate.standardError.isFinite, estimate.standardError > 0 else { return nil }
        return estimate.standardError * Double(estimate.n).squareRoot() / 2
    }

    /// 2σ/√n。
    static func standardError(sd: Double, n: Int) -> Double {
        2 * sd / Double(n).squareRoot()
    }
}
