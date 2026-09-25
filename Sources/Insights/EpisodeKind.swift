import Foundation

/// 导出里汇总的片段：负荷提醒、身体不适标签、出行、高原。
public enum EpisodeKind: String, Sendable, Codable, CaseIterable {
    case loadAlert
    case feelingUnwell
    case travel
    case altitude
}
