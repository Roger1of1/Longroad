import Foundation

/// 一条趋势陈述（导出用）：长期层与同比发现，自然单位与 90% 区间。
public struct TrendStatement: Sendable, Equatable, Codable {
    public let metric: MetricID
    public let kind: TrendKind
    public let direction: ChangeVerdict
    public let change: Double
    public let interval90: ClosedRange<Double>
    public let unit: MetricUnit
    public let weeks: Int

    public init(
        metric: MetricID, kind: TrendKind, direction: ChangeVerdict, change: Double, interval90: ClosedRange<Double>,
        unit: MetricUnit, weeks: Int
    ) {
        self.metric = metric
        self.kind = kind
        self.direction = direction
        self.change = change
        self.interval90 = interval90
        self.unit = unit
        self.weeks = weeks
    }
}
