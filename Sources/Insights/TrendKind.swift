import Foundation

/// 趋势陈述的来源：长期层的 8 周发现、满 52 周后的同比（R-P7-35）。
public enum TrendKind: String, Sendable, Codable, CaseIterable {
    case longTerm
    case yearOverYear
}
