import Foundation

/// 导出期间一类片段的次数与天数。
public struct EpisodeSummary: Sendable, Equatable, Codable {
    public let kind: EpisodeKind
    public let count: Int
    public let days: Int

    public init(kind: EpisodeKind, count: Int, days: Int) {
        self.kind = kind
        self.count = count
        self.days = days
    }
}
