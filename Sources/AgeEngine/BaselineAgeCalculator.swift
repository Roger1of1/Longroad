import Foundation
import ModelEngine

/// 基准年龄中心值（规格 6.2 换算框架、6.3 HR 表）。纯函数、确定性；不读时钟、不读日历。
///
/// Δ_base = clamp( Σ_i r_i · c_i · ln(HR_i) / b · deviation_i , ±10 )
///
/// r takes the overlap between the signals out, c says how well a watch reading stands for the true value (walking speed: the weight of
/// its evidence by age); both are in the HR table. Until AgeEngine 3.7.1 there was a general discount w in c's place, a factor s(age) on
/// the sum, and the HUNT means as the fitness reference: `Legacy` keeps that arithmetic for comparison (`BaselineAgeCalculator+Legacy`).
///
/// SRI 一项 3.4.0 起不是线性：r · w · (ln HR(SRI) − ln HR(参照)) / b（`SleepRegularityDose`，分段对数线性、两端平坦）。
///
/// 区间（HR CI ⊕ r 低/高集合 ⊕ b 区间 ⊕ 后验 SD ⊕ 偏置）、整数滞后、校准中、状态项在 Task 4；这里只算中心值与各项贡献。
public enum BaselineAgeCalculator {

    // MARK: - 换算

    /// 风险比 → 等效年龄偏移：ln(HR) / b（规格 6.2）。Spiegelhalter 2012 表值：b = 0.10、HR 1.3 → 2.62 岁。
    public static func equivalentYears(hazardRatio: Double, b: Double) -> Double {
        precondition(hazardRatio > 0 && hazardRatio.isFinite, "HR 必须是正有限数")
        precondition(b > 0 && b.isFinite, "b 必须是正有限数")
        return log(hazardRatio) / b
    }

    /// 每指标单位的年数：ln(HR_unit) / b / unitSize。只对线性剂量的三项有意义（SRI 3.4.0 起是分段曲线，走 `SleepRegularityDose`；
    /// 拿 SRI 调这里是编程错误）。
    /// VO2 max 的单位是 MET（`unitSize` = 1），调用方把 mL/kg/min 的偏差乘 `metPerMLKgMin` 后再乘本值。
    public static func yearsPerUnit(for metric: AgeMetric, b: Double) -> Double {
        guard let linear = AgeParameters.Metric.spec(for: metric).logLinear else {
            preconditionFailure("\(metric) 不是线性剂量，年数走它自己的曲线")
        }
        return equivalentYears(hazardRatio: linear.hazardRatioPerUnit, b: b) / linear.unitSize
    }

    // MARK: - 参照、权重、保留比、截断

    /// 参照个体 = 同龄同性别人群中位数（规格 6.2）。VO2 max: the FRIEND treadmill medians (3.8.0; the HUNT means before)，睡眠 RHR 按性别
    ///（可被 `AgeInputs` 覆盖，见 `reference(for:inputs:)`），SRI 取 Windred 2024 的队列中位 81.0（3.4.0 起；3.3.0 是 80）。
    public static func reference(for metric: AgeMetric, profile: UserProfile) -> Double {
        switch metric {
        case .vo2Max: AgeParameters.Norms.vo2Max(sex: profile.sex, ageYears: profile.ageYears)
        case .sleepRHR: AgeParameters.Metric.SleepRHR.reference(for: profile.sex)
        case .sleepRegularity: AgeParameters.Metric.SleepRegularity.reference
        case .walkingSpeed: AgeParameters.Metric.WalkingSpeed.reference
        }
    }

    /// 同上，但睡眠 RHR 用 `inputs.sleepRHRReferenceOverride ?? 按性别默认`。
    public static func reference(for metric: AgeMetric, inputs: AgeInputs) -> Double {
        if metric == .sleepRHR, let override = inputs.sleepRHRReferenceOverride {
            return override
        }
        return reference(for: metric, profile: inputs.profile)
    }

    /// The second factor beside r（规格 6.3）：步速 <50 岁 0、50–64 岁 0.3、≥65 岁 0.5；其余固定 (c = 0.8, 0.9, 0.8 since 3.8.0,
    /// `AgeParameters.Metric`).
    public static func weight(for metric: AgeMetric, profile: UserProfile) -> Double {
        let age = profile.ageYears
        switch metric {
        case .walkingSpeed:
            typealias W = AgeParameters.Metric.WalkingSpeed
            if age < W.weightAge50 { return W.weightUnder50 }
            if age < W.weightAge65 { return W.weight50To64 }
            return W.weightFrom65
        case .vo2Max, .sleepRHR, .sleepRegularity:
            return AgeParameters.Metric.spec(for: metric).baseWeight
        }
    }

    /// 保留比 r（规格 6.3「r（区间）」列）。
    public static func retention(for metric: AgeMetric, set: RetentionSet) -> Double {
        AgeParameters.Metric.spec(for: metric).retention[set]
    }

    /// 收缩系数 s(age)（规格 6.2，Pang & Hanley 2021）：分段常数，取年龄 ≥ 下界的最后一段。Microlives only (`MicrolifeConverter`);
    /// body age has not read it since 3.8.0.
    public static func shrinkage(ageYears: Double) -> Double {
        precondition(ageYears.isFinite && ageYears >= 0, "ageYears 必须是有限非负数")
        var factor = AgeParameters.Shrinkage.byAge[0].factor
        for segment in AgeParameters.Shrinkage.byAge where ageYears >= segment.lowerAge {
            factor = segment.factor
        }
        return factor
    }

    /// 把输入值截断到该指标的允许区间（规格 6.3 各行「截断」）。
    public static func clampedValue(for metric: AgeMetric, _ value: Double) -> Double {
        let range = AgeParameters.Metric.spec(for: metric).clampRange
        return min(max(value, range.lowerBound), range.upperBound)
    }

    // MARK: - 贡献与中心值

    /// 各指标贡献，固定按 `AgeMetric.allCases` 顺序；缺失或 stale 的项 years = 0、isGreyed = true。
    public static func contributions(_ inputs: AgeInputs, b: Double, retention set: RetentionSet) -> [MetricContribution] {
        contributions(
            inputs, b: b, retention: set,
            weight: { weight(for: $0, profile: inputs.profile) }, reference: { reference(for: $0, inputs: inputs) }
        )
    }

    /// The same with the second factor and the reference given: what differs between this arithmetic and `Legacy`'s.
    static func contributions(
        _ inputs: AgeInputs, b: Double, retention set: RetentionSet,
        weight: (AgeMetric) -> Double, reference: (AgeMetric) -> Double
    ) -> [MetricContribution] {
        AgeMetric.allCases.map { metric in
            let w = weight(metric)
            let r = retention(for: metric, set: set)
            guard let observation = inputs.metrics[metric] else {
                return MetricContribution(metric: metric, deviation: 0, years: 0, weight: w, retention: r, isGreyed: true)
            }
            let calibrated = metric == .vo2Max ? observation.value + (inputs.vo2MaxCalibrationOffset ?? 0) : observation.value
            let deviation = clampedValue(for: metric, calibrated) - reference(metric)
            if observation.isStale {
                return MetricContribution(metric: metric, deviation: deviation, years: 0, weight: w, retention: r, isGreyed: true)
            }
            let years: Double
            switch AgeParameters.Metric.spec(for: metric).dose {
            case .logLinear:
                let unitDeviation = metric == .vo2Max ? deviation * AgeParameters.Metric.VO2Max.metPerMLKgMin : deviation
                years = r * w * yearsPerUnit(for: metric, b: b) * unitDeviation
            case .sleepRegularityCurve:
                years = SleepRegularityDose.years(sri: clampedValue(for: metric, calibrated), retention: r, weight: w, b: b)
            }
            return MetricContribution(metric: metric, deviation: deviation, years: years, weight: w, retention: r, isGreyed: false)
        }
    }

    /// 曲线剂量那一项（SRI）的输入值：截断后的 SRI = 偏离 + 参照。偏离是 `截断值 − 81` 在 [60, 95] 上的差，两次运算都精确
    ///（Sterbenz），所以与 `contributions` 里求值用的截断值逐位相同。
    static func sleepRegularityValue(of contribution: MetricContribution) -> Double {
        precondition(contribution.metric == .sleepRegularity, "只对 SRI 一项")
        return contribution.deviation + AgeParameters.Metric.SleepRegularity.reference
    }

    /// 中心值：clamp( Σ years , ±10 )。
    public static func center(
        _ inputs: AgeInputs,
        b: Double = AgeParameters.Gompertz.b,
        retention set: RetentionSet = .mid
    ) -> Double {
        center(of: contributions(inputs, b: b, retention: set))
    }

    /// 同上，由已经算好的一组贡献出中心值：周更只算一趟 (b 0.09, r mid) 贡献，中心、区间与持久化的贡献出自同一趟。
    /// 按贡献的顺序求和（`contributions` 固定 `AgeMetric.allCases` 顺序），与 `center(_:b:retention:)` 逐位相同。
    public static func center(of contributions: [MetricContribution]) -> Double {
        clampedTotal(contributions.reduce(0) { $0 + $1.years })
    }

    /// A sum of years within the cap of ±10 (spec 6.2).
    static func clampedTotal(_ years: Double) -> Double {
        let range = AgeParameters.Clamp.totalDeltaYears
        return min(max(years, range.lowerBound), range.upperBound)
    }
}
