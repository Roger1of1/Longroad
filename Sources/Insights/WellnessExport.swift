import Foundation

/// 给医生 / 教练 / 自己的导出结构（B5；T24）。只有数据与键，PDF 渲染不在本阶段。
public struct WellnessExport: Sendable, Equatable, Codable {
    public let generatedAt: Date
    public let days: ClosedRange<LocalDay>
    public let audience: ExportAudience
    /// 中位、四分位、有效天数、来源设备。
    public let monthly: [MetricID: [MonthSummary]]
    /// 长期层与同比发现（自然单位与 90% 区间）。
    public let trends: [TrendStatement]
    /// 负荷提醒次数、身体不适标签、出行、高原。
    public let episodes: [EpisodeSummary]
    public let coverage: [MetricID: Double]
    /// 键，渲染时取句子。
    public let methodNotes: [String]
    /// 用户关闭或受众为医生时 true。
    public let excludesBodyAge: Bool

    public init(
        generatedAt: Date, days: ClosedRange<LocalDay>, audience: ExportAudience, monthly: [MetricID: [MonthSummary]],
        trends: [TrendStatement], episodes: [EpisodeSummary], coverage: [MetricID: Double], methodNotes: [String],
        excludesBodyAge: Bool
    ) {
        self.generatedAt = generatedAt
        self.days = days
        self.audience = audience
        self.monthly = monthly
        self.trends = trends
        self.episodes = episodes
        self.coverage = coverage
        self.methodNotes = methodNotes
        self.excludesBodyAge = excludesBodyAge
    }
}
