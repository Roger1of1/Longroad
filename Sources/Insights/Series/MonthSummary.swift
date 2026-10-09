import Foundation

/// 一个指标一个月的汇总（导出用；存储单位）。
public struct MonthSummary: Sendable, Equatable, Codable {
    public let year: Int
    public let month: Int
    public let median: Double?
    public let lowerQuartile: Double?
    public let upperQuartile: Double?
    public let validDays: Int
    public let sources: [SourceDevice]

    public init(
        year: Int, month: Int, median: Double?, lowerQuartile: Double?, upperQuartile: Double?, validDays: Int, sources: [SourceDevice]
    ) {
        self.year = year
        self.month = month
        self.median = median
        self.lowerQuartile = lowerQuartile
        self.upperQuartile = upperQuartile
        self.validDays = validDays
        self.sources = sources
    }
}
