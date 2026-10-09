import Foundation

/// 一个指标的图表序列（B7；T3 定骨架，T23 的 `MetricSeriesBuilder` 实现）。样式取统一样式契约。
public struct MetricSeries: Sendable, Equatable, Codable {
    public let metric: MetricID
    public let style: MetricStyle
    public let days: ClosedRange<LocalDay>
    public let points: [SeriesPoint]
    public let annotations: [SeriesAnnotation]
    public let summary: SeriesSummary

    public init(
        metric: MetricID, style: MetricStyle, days: ClosedRange<LocalDay>, points: [SeriesPoint], annotations: [SeriesAnnotation],
        summary: SeriesSummary
    ) {
        self.metric = metric
        self.style = style
        self.days = days
        self.points = points
        self.annotations = annotations
        self.summary = summary
    }
}
