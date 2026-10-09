import Foundation

/// 周报 v2 的话题，句子按这个顺序（R-P7-30）。rawValue 是契约。
public enum DigestTopic: String, Sendable, Codable, CaseIterable {
    case weekVersusMonth
    case meaningfulTrends
    case sleepRegularity
    case experiment
    case oneSuggestion
}
