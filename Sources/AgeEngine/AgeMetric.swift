import Foundation

/// 进入基准年龄中心值的五个慢指标（规格 6.3 HR 表的五行）。
///
/// `allCases` 的顺序就是 `BaselineAgeCalculator.contributions` 的输出顺序，也是 UI 与持久化的稳定顺序；
/// 不要重排。步数、睡眠时长只进微生命（规格 6.6，Task 5），不在这里。
public enum AgeMetric: String, Sendable, Equatable, Codable, CaseIterable {
    /// VO2 max，mL/kg/min（Apple 估计，60 日均值）。
    case vo2Max
    /// 睡眠 RHR，bpm（WHOOP 夜间口径）。
    case sleepRHR
    /// 睡眠规律性指数 SRI，0–100 分。
    case sleepRegularity
    /// 步速，m/s（iPhone 产生）。
    case walkingSpeed
    /// 收缩压，mmHg（仅袖带数据）。
    case systolicBP
}

/// 让 `[AgeMetric: V]` 以键控容器（JSON 对象）而不是交替数组编码，持久化后可读且键可排序。
extension AgeMetric: CodingKeyRepresentable {}
