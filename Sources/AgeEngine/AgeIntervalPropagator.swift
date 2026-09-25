import Foundation
import ModelEngine

/// 规格 6.4 区间的五源联合传播（纯函数、确定性）：
///
/// - **系统项**（`AgeInterval.systematic`）：b ∈ {0.085, 0.10} × r 盒子。中心值对每个 r_i 是线性的，所以固定 b 时
///   Σ r_i · w_i · ln(HR_i) / b · deviation_i 在 r 盒子上的极值在「按贡献符号逐项取端」的顶点上：正项取 r 高端、负项取 r 低端
///   得最大，反过来得最小。不假设五个 r 完全相关（五个 r 同时推到 low 或 high 的四角在贡献正负混合时互相抵消，会低报
///   「指标重叠」）。两个 b 的极值各自收缩、截断 ±10 后取 [min, max]。Σ 对 r 线性、与 1/b 成正比，中心 (b 0.09, r mid)
///   必在其内，不需要再与中心取凸包。
/// - **统计项**（`statisticalHalfWidth`）：每指标 hw_HRCI = max(|years(HR_hi) − years(HR_mid)|, |years(HR_lo) − years(HR_mid)|)，
///   hw_post = 1.96 × posteriorSD × |r · w · yearsPerUnit|（VO2 max 的 yearsPerUnit 先换到 mL/kg/min），
///   然后 s(age) × √Σ(hw_HRCI² + hw_post²)。各指标的 HR 抽样误差与后验误差视为独立。
/// - **偏置项**：VO2 max 在算且未校准 → ±2.6 岁。
/// - **高血压事件**：只加上界 +2 岁。
///
/// **SRI 一项**（3.4.0 起分段曲线，`SleepRegularityDose`；裁定 R-P7-8、R-P7-A3）：系统项的盒子多一维处理方式平移 s ∈ {−5, 0, +5}
///（节点横坐标整体平移，R-P7-8），与 r 端一起逐项取极值；hw_HRCI 用 Table 2 的 95% CI 下沿 / 上沿逐节点连成的两条曲线；
/// hw_post 用有限差分 max(|years(SRI ± 1.96·SD) − years(SRI)|)——曲线在两端平坦，局部斜率会把 Q5 以上的后验不确定性算成 0。
/// 其余四项的式子与 3.3.0 逐位相同。
///
/// 统计项在 (b = 0.09, r = mid) 上算，然后与系统项线性相加——系统项是「哪套参数」的不确定，统计项是「数据」的不确定，
/// 两者不是同一分布的随机量，不做平方和合成。整个传播只用一趟 (b 0.09, r mid) 贡献：系统项的每一项由它的偏差、权重
/// 与 r 表重算（偏差与 b、r 无关）。
public enum AgeIntervalPropagator {

    public static func interval(_ inputs: AgeInputs) -> AgeInterval {
        interval(inputs, midContributions: BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid))
    }

    /// 同上，复用调用方已经算好的 (b 0.09, r mid) 贡献（`WeeklyAgeUpdater` 一趟算完、与持久化的贡献同一份）。
    /// `midContributions` 必须是 `BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)`。
    public static func interval(_ inputs: AgeInputs, midContributions: [MetricContribution]) -> AgeInterval {
        precondition(midContributions.map(\.metric) == AgeMetric.allCases, "midContributions 必须按 AgeMetric.allCases 顺序齐全")
        let shrinkage = BaselineAgeCalculator.shrinkage(ageYears: inputs.profile.ageYears)

        var components: [Double] = []
        for contribution in midContributions where !contribution.isGreyed {
            components.append(hrCIHalfWidth(for: contribution))
            components.append(posteriorHalfWidth(for: contribution, inputs: inputs))
        }

        return AgeInterval(
            systematic: systematicRange(midContributions: midContributions, shrinkage: shrinkage),
            statisticalHalfWidth: statisticalHalfWidth(components: components, shrinkage: shrinkage),
            biasHalfWidth: biasHalfWidth(inputs),
            hypertensionUpperExtension: inputs.hasRecentHypertensionEvent ? AgeParameters.Hypertension.upperExtensionYears : 0
        )
    }

    // MARK: - 分项（测试可见）

    /// 系统项（见类型注释）：每个 b 上逐项取 r 端的 Σ 极小与极大，收缩、截断 ±10，再取两个 b 的 [min, max]。
    /// 每项按 `BaselineAgeCalculator.contributions` 的同一表达式 r × w × yearsPerUnit(b) × unitDeviation 求值，
    /// 所以只有一个在算的指标（或各项同号）时，端点与 `center(inputs, b:, retention: .low / .high)` 逐位相同。灰项不计。
    static func systematicRange(midContributions: [MetricContribution], shrinkage: Double) -> ClosedRange<Double> {
        let clamp = AgeParameters.Clamp.totalDeltaYears
        func shrunkAndClamped(_ sum: Double) -> Double {
            min(max(shrinkage * sum, clamp.lowerBound), clamp.upperBound)
        }
        let bRange = AgeParameters.Gompertz.bRange
        var lower = Double.infinity
        var upper = -Double.infinity
        for b in [bRange.lowerBound, bRange.upperBound] {
            var boxMin = 0.0
            var boxMax = 0.0
            for contribution in midContributions where !contribution.isGreyed {
                let rLow = BaselineAgeCalculator.retention(for: contribution.metric, set: .low)
                let rHigh = BaselineAgeCalculator.retention(for: contribution.metric, set: .high)
                if contribution.metric == .sleepRegularity {
                    let corners = sleepRegularityCorners(contribution, retentions: [rLow, rHigh], b: b)
                    boxMin += corners.min
                    boxMax += corners.max
                    continue
                }
                let yearsPerUnit = BaselineAgeCalculator.yearsPerUnit(for: contribution.metric, b: b)
                let deviation = unitDeviation(for: contribution)
                let atLow = rLow * contribution.weight * yearsPerUnit * deviation
                let atHigh = rHigh * contribution.weight * yearsPerUnit * deviation
                boxMin += min(atLow, atHigh)
                boxMax += max(atLow, atHigh)
            }
            lower = min(lower, shrunkAndClamped(boxMin))
            upper = max(upper, shrunkAndClamped(boxMax))
        }
        return lower...upper
    }

    /// s × √Σ components²。`components` 是各指标的 hw_HRCI 与 hw_post 混排，顺序无关。
    static func statisticalHalfWidth(components: [Double], shrinkage: Double) -> Double {
        shrinkage * components.reduce(0) { $0 + $1 * $1 }.squareRoot()
    }

    /// 该指标在 HR CI 两端的年数与中心年数之差，取较大者（简报 `hrCIHalfWidthRule`：ln 是凹函数、两侧不对称，取较大者偏保守）。
    /// 灰项为 0（`years` 已是 0，偏差也不该进区间）。
    static func hrCIHalfWidth(for contribution: MetricContribution) -> Double {
        guard !contribution.isGreyed else { return 0 }
        let mid = contribution.years
        guard let spec = AgeParameters.Metric.spec(for: contribution.metric).logLinear else {
            // SRI：Table 2 的 CI 下沿 / 上沿两条曲线，同一 r、w、b 0.09。
            let sri = BaselineAgeCalculator.sleepRegularityValue(of: contribution)
            func years(_ curve: SleepRegularityDose.Curve) -> Double {
                SleepRegularityDose.years(
                    sri: sri, retention: contribution.retention, weight: contribution.weight, b: AgeParameters.Gompertz.b,
                    curve: curve, shift: 0
                )
            }
            return max(abs(years(.lowerConfidence) - mid), abs(years(.upperConfidence) - mid))
        }
        let unitDeviation = unitDeviation(for: contribution)
        // years(HR) = r · w · ln(HR) / b / unitSize · unitDeviation；HR_mid 处恰为 contribution.years。
        func years(atHazardRatio hazardRatio: Double) -> Double {
            contribution.retention * contribution.weight
                * BaselineAgeCalculator.equivalentYears(hazardRatio: hazardRatio, b: AgeParameters.Gompertz.b)
                / spec.unitSize * unitDeviation
        }
        let upperSide = abs(years(atHazardRatio: spec.hazardRatioCI.upperBound) - mid)
        let lowerSide = abs(years(atHazardRatio: spec.hazardRatioCI.lowerBound) - mid)
        return max(upperSide, lowerSide)
    }

    /// 1.96 × posteriorSD × |r · w · yearsPerUnit|；VO2 max 的 yearsPerUnit（每 MET）先乘 `metPerMLKgMin` 换到每 mL/kg/min。
    static func posteriorHalfWidth(for contribution: MetricContribution, inputs: AgeInputs) -> Double {
        guard !contribution.isGreyed, let observation = inputs.metrics[contribution.metric] else { return 0 }
        if contribution.metric == .sleepRegularity {
            // 有限差分：曲线两端平坦，局部斜率会把 Q5 中位以上的后验不确定性算成 0。
            let sri = BaselineAgeCalculator.sleepRegularityValue(of: contribution)
            let step = AgeParameters.Display.posteriorZ * observation.posteriorSD
            func years(_ value: Double) -> Double {
                SleepRegularityDose.years(
                    sri: value, retention: contribution.retention, weight: contribution.weight, b: AgeParameters.Gompertz.b
                )
            }
            return max(abs(years(sri + step) - contribution.years), abs(years(sri - step) - contribution.years))
        }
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

    /// SRI 一项在 r ∈ `retentions` × 处理方式平移 s ∈ {−5, 0, +5} 上的年数极值（同一 w、给定 b）。曲线单调，s 的极值在两端；
    /// s = 0 一并算上，保证中心那一项落在盒子里。
    static func sleepRegularityCorners(
        _ contribution: MetricContribution, retentions: [Double], b: Double
    ) -> (min: Double, max: Double) {
        let sri = BaselineAgeCalculator.sleepRegularityValue(of: contribution)
        let shift = AgeParameters.Metric.SleepRegularity.processingShift
        var lower = Double.infinity
        var upper = -Double.infinity
        for retention in retentions {
            for s in [-shift, 0, shift] {
                let years = SleepRegularityDose.years(
                    sri: sri, retention: retention, weight: contribution.weight, b: b, curve: .point, shift: s
                )
                lower = min(lower, years)
                upper = max(upper, years)
            }
        }
        return (lower, upper)
    }

    private static func unitDeviation(for contribution: MetricContribution) -> Double {
        contribution.metric == .vo2Max
            ? contribution.deviation * AgeParameters.Metric.VO2Max.metPerMLKgMin
            : contribution.deviation
    }
}
