import Foundation

/// 规格给的误报 / 检出目标（原文出处写在 `source`），报告的结论表逐条对照。
public struct SpecTarget: Sendable, Equatable {

    public enum Comparison: Sendable, Equatable {
        /// 结果 ≤ 上限为达标。
        case atMost(Double)
        /// 结果 ≥ 下限为达标。
        case atLeast(Double)
    }

    public let metric: String
    /// 目标的文字表述（原文数值）。
    public let target: String
    public let source: String
    public let comparison: Comparison

    public init(metric: String, target: String, source: String, comparison: Comparison) {
        self.metric = metric
        self.target = target
        self.source = source
        self.comparison = comparison
    }

    public func isMet(by value: Double) -> Bool {
        switch comparison {
        case .atMost(let limit): value <= limit
        case .atLeast(let floor): value >= floor
        }
    }

    public static let acuteRed = SpecTarget(
        metric: "急性层红色事件 / 激活人年",
        target: "≤ 3（ARL0 120 天 ≈ 每年 3 次）",
        source: "规格 7.1 确认层、7.4 急性 ≤3/年",
        comparison: .atMost(3)
    )
    public static let longTerm = SpecTarget(
        metric: "长期层发现 / 激活人年",
        target: "≤ 2",
        source: "规格 7.4 长期 ≤2/年",
        comparison: .atMost(2)
    )
    public static let behavior = SpecTarget(
        metric: "行为层发现 / 激活人年",
        target: "≤ 4",
        source: "规格 7.4 行为 ≤4/年",
        comparison: .atMost(4)
    )
    public static let pushesSuccess = SpecTarget(
        metric: "无意义推送 / 人年（红色事件 + 含误报的周报）",
        target: "≤ 6",
        source: "规格 2 成功标准「健康期误报推送每年不超过 6 条」",
        comparison: .atMost(6)
    )
    public static let pushesBudget = SpecTarget(
        metric: "同上",
        target: "≤ 12（≤1 次/月）",
        source: "规格 7.4 全局预算",
        comparison: .atMost(12)
    )
    public static let infectionSensitivity = SpecTarget(
        metric: "感染簇检出率（红色）",
        target: "约 70–80%",
        source: "规格 7.1「预期表现」",
        comparison: .atLeast(0.70)
    )
}
