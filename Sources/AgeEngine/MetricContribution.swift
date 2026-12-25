import Foundation

/// 一个指标对基准年龄总偏移的贡献（规格 6.2 的 r_i · w_i · ln(HR_i) / b 一项）。
///
/// `years` 是**未截断**的单项值；±10 截断只作用在总和上（`BaselineAgeCalculator.center`；until AgeEngine 3.7.1 so did the factor s(age)）。
public struct MetricContribution: Sendable, Equatable, Codable {
    public let metric: AgeMetric
    /// clampedValue(value + 校准偏置) − 参照，指标单位。缺失时 0；stale 时仍给出（信息用），但 `years` = 0。
    public let deviation: Double
    /// r × w × yearsPerUnit × deviation（VO2 max 的 deviation 先乘 `metPerMLKgMin` 换成 MET）。灰项为 0。
    public let years: Double
    /// The second factor in force beside r: c, or walking speed's weight at this age（3.7.1 and earlier: the discount w）。
    public let weight: Double
    /// 本次生效的保留比 r（所选集合）。
    public let retention: Double
    /// 缺失或 stale → true（规格 6.4「贡献标灰」）。
    public let isGreyed: Bool

    public init(metric: AgeMetric, deviation: Double, years: Double, weight: Double, retention: Double, isGreyed: Bool) {
        self.metric = metric
        self.deviation = deviation
        self.years = years
        self.weight = weight
        self.retention = retention
        self.isGreyed = isGreyed
    }
}
