import Foundation
import ModelEngine

/// 规格 6.4 区间的五源联合传播（纯函数、确定性）：
///
/// - **系统项**（`AgeInterval.systematic`）：b ∈ {0.085, 0.10} × r ∈ {low, high} 四角上的 `center`，取 [min, max] 并与中心值取凸包。
///   四角走的是 `BaselineAgeCalculator.center` 本身，所以收缩与 ±10 截断都在里面。
/// - **统计项**（`statisticalHalfWidth`）：每指标 hw_HRCI = max(|years(HR_hi) − years(HR_mid)|, |years(HR_lo) − years(HR_mid)|)，
///   hw_post = 1.96 × posteriorSD × |r · w · yearsPerUnit|（VO2 max 的 yearsPerUnit 先换到 mL/kg/min），
///   然后 s(age) × √Σ(hw_HRCI² + hw_post²)。各指标的 HR 抽样误差与后验误差视为独立。
/// - **偏置项**：VO2 max 在算且未校准 → ±2.6 岁。
/// - **高血压事件**：只加上界 +2 岁。
///
/// 统计项在 (b = 0.09, r = mid) 上算，然后与系统项线性相加——系统项是「哪套参数」的不确定，统计项是「数据」的不确定，
/// 两者不是同一分布的随机量，不做平方和合成。
public enum AgeIntervalPropagator {

    public static func interval(_ inputs: AgeInputs) -> AgeInterval {
        interval(inputs, midContributions: BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid))
    }

    /// 同上，复用调用方已经算好的 (b 0.09, r mid) 贡献（`WeeklyAgeUpdater` 一趟算完、与持久化的贡献同一份）。
    /// `midContributions` 必须是 `BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)`。
    public static func interval(_ inputs: AgeInputs, midContributions: [MetricContribution]) -> AgeInterval {
        precondition(midContributions.map(\.metric) == AgeMetric.allCases, "midContributions 必须按 AgeMetric.allCases 顺序齐全")
        let center = BaselineAgeCalculator.center(of: midContributions, ageYears: inputs.profile.ageYears)
        let bRange = AgeParameters.Gompertz.bRange
        var systematicLower = center
        var systematicUpper = center
        for b in [bRange.lowerBound, bRange.upperBound] {
            for set in [RetentionSet.low, .high] {
                let corner = BaselineAgeCalculator.center(inputs, b: b, retention: set)
                systematicLower = min(systematicLower, corner)
                systematicUpper = max(systematicUpper, corner)
            }
        }

        var components: [Double] = []
        for contribution in midContributions where !contribution.isGreyed {
            components.append(hrCIHalfWidth(for: contribution))
            components.append(posteriorHalfWidth(for: contribution, inputs: inputs))
        }
        let statistical = statisticalHalfWidth(
            components: components,
            shrinkage: BaselineAgeCalculator.shrinkage(ageYears: inputs.profile.ageYears)
        )

        return AgeInterval(
            systematic: systematicLower...systematicUpper,
            statisticalHalfWidth: statistical,
            biasHalfWidth: biasHalfWidth(inputs),
            hypertensionUpperExtension: inputs.hasRecentHypertensionEvent ? AgeParameters.Hypertension.upperExtensionYears : 0
        )
    }

    // MARK: - 分项（测试可见）

    /// s × √Σ components²。`components` 是各指标的 hw_HRCI 与 hw_post 混排，顺序无关。
    static func statisticalHalfWidth(components: [Double], shrinkage: Double) -> Double {
        shrinkage * components.reduce(0) { $0 + $1 * $1 }.squareRoot()
    }

    /// 该指标在 HR CI 两端的年数与中心年数之差，取较大者（简报 `hrCIHalfWidthRule`：ln 是凹函数、两侧不对称，取较大者偏保守）。
    /// 灰项为 0（`years` 已是 0，偏差也不该进区间）。
    static func hrCIHalfWidth(for contribution: MetricContribution) -> Double {
        guard !contribution.isGreyed else { return 0 }
        let spec = AgeParameters.Metric.spec(for: contribution.metric)
        let unitDeviation = unitDeviation(for: contribution)
        // years(HR) = r · w · ln(HR) / b / unitSize · unitDeviation；HR_mid 处恰为 contribution.years。
        func years(atHazardRatio hazardRatio: Double) -> Double {
            contribution.retention * contribution.weight
                * BaselineAgeCalculator.equivalentYears(hazardRatio: hazardRatio, b: AgeParameters.Gompertz.b)
                / spec.unitSize * unitDeviation
        }
        let mid = contribution.years
        let upperSide = abs(years(atHazardRatio: spec.hazardRatioCI.upperBound) - mid)
        let lowerSide = abs(years(atHazardRatio: spec.hazardRatioCI.lowerBound) - mid)
        return max(upperSide, lowerSide)
    }

    /// 1.96 × posteriorSD × |r · w · yearsPerUnit|；VO2 max 的 yearsPerUnit（每 MET）先乘 `metPerMLKgMin` 换到每 mL/kg/min。
    static func posteriorHalfWidth(for contribution: MetricContribution, inputs: AgeInputs) -> Double {
        guard !contribution.isGreyed, let observation = inputs.metrics[contribution.metric] else { return 0 }
        var yearsPerUnit = BaselineAgeCalculator.yearsPerUnit(for: contribution.metric, b: AgeParameters.Gompertz.b)
        if contribution.metric == .vo2Max {
            yearsPerUnit *= AgeParameters.Metric.VO2Max.metPerMLKgMin
        }
        return AgeParameters.Display.posteriorZ * observation.posteriorSD
            * abs(contribution.retention * contribution.weight * yearsPerUnit)
    }

    /// VO2 max 在算（在字典里且未 stale）且没有校准偏置 → `uncalibratedBiasYears`；否则 0。
    static func biasHalfWidth(_ inputs: AgeInputs) -> Double {
        guard let vo2 = inputs.metrics[.vo2Max], !vo2.isStale, inputs.vo2MaxCalibrationOffset == nil else { return 0 }
        return AgeParameters.Metric.VO2Max.uncalibratedBiasYears
    }

    private static func unitDeviation(for contribution: MetricContribution) -> Double {
        contribution.metric == .vo2Max
            ? contribution.deviation * AgeParameters.Metric.VO2Max.metPerMLKgMin
            : contribution.deviation
    }
}
