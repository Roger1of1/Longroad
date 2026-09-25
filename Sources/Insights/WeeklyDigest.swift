import Foundation

/// 周报 v2（B5；T24）：同一周的 ≤ 5 句结构化报告（落 `weeklyDigest` 事件）；第二句必须包含周日推送的那条发现（R-P7-30 的不变式）。
public struct WeeklyDigest: Sendable, Equatable, Codable {
    public let weekIndex: Int
    public let days: ClosedRange<LocalDay>
    /// ≤ 5，按 `DigestTopic` 顺序。
    public let sentences: [DigestSentence]
    /// 周日推送的那条。
    public let pushedFindingKey: String?
    /// 建议配的 12 个月图。
    public let charts: [MetricID]

    public init(weekIndex: Int, days: ClosedRange<LocalDay>, sentences: [DigestSentence], pushedFindingKey: String?, charts: [MetricID]) {
        self.weekIndex = weekIndex
        self.days = days
        self.sentences = sentences
        self.pushedFindingKey = pushedFindingKey
        self.charts = charts
    }
}
