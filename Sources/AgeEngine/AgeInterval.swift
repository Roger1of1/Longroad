import Foundation

/// 基准年龄偏移 Δ 的显示区间（规格 6.4）：五个来源联合传播的结果，字段按来源分离，方法页可以分别标出
/// 「HR 置信区间」（`statisticalHalfWidth` 的一部分）、「指标重叠」（`systematic` 的 r 角）、「Gompertz 斜率」（`systematic` 的 b 角）。
///
/// lower = systematic.lowerBound − statisticalHalfWidth − biasHalfWidth
/// upper = systematic.upperBound + statisticalHalfWidth + biasHalfWidth + hypertensionUpperExtension
///
/// 已知偏窄之处（Task 3 传下、写进方法页）：睡眠 RHR 的 HR「CI」1.09–1.17 是 Zhang 2016 与 Johansen 2013 两篇的点估计区间，
/// 不是真正的 95% CI，它贡献的 hw_HRCI 比真 CI 小；SBP 的 1.2–1.6 则是拍的宽区间。
public struct AgeInterval: Sendable, Equatable, Codable {
    public let lower: Double
    public let upper: Double
    /// b ∈ {0.085, 0.10} × r ∈ {low, high} 四角上 `BaselineAgeCalculator.center` 的 [min, max]（含收缩与 ±10 截断），
    /// 并与中心值 (b 0.09, r mid) 取凸包——五项正负混合时四角不保证夹住中心（各 r 同时移动、各项系数异号），凸包保证区间含中心。
    public let systematic: ClosedRange<Double>
    /// s(age) × √Σ_i (hw_HRCI,i² + hw_post,i²)；灰项（缺失 / stale）不计。
    public let statisticalHalfWidth: Double
    /// VO2 max 在算且未做实验室 / 跑步测试校准（`AgeInputs.vo2MaxCalibrationOffset == nil`）→ 2.6，否则 0（规格 6.3）。
    public let biasHalfWidth: Double
    /// 90 日内有高血压提示事件 → 2，否则 0；只加上界（规格 6.3 末行）。
    public let hypertensionUpperExtension: Double

    /// (upper − lower) / 2。
    public var halfWidth: Double { (upper - lower) / 2 }

    /// 由四个来源合成端点；`lower` / `upper` 是派生值，单一真相在这里。
    public init(
        systematic: ClosedRange<Double>,
        statisticalHalfWidth: Double,
        biasHalfWidth: Double,
        hypertensionUpperExtension: Double
    ) {
        precondition(statisticalHalfWidth.isFinite && statisticalHalfWidth >= 0, "statisticalHalfWidth 必须是有限非负数")
        precondition(biasHalfWidth.isFinite && biasHalfWidth >= 0, "biasHalfWidth 必须是有限非负数")
        precondition(hypertensionUpperExtension.isFinite && hypertensionUpperExtension >= 0, "hypertensionUpperExtension 必须是有限非负数")
        self.systematic = systematic
        self.statisticalHalfWidth = statisticalHalfWidth
        self.biasHalfWidth = biasHalfWidth
        self.hypertensionUpperExtension = hypertensionUpperExtension
        self.lower = systematic.lowerBound - statisticalHalfWidth - biasHalfWidth
        self.upper = systematic.upperBound + statisticalHalfWidth + biasHalfWidth + hypertensionUpperExtension
    }
}
