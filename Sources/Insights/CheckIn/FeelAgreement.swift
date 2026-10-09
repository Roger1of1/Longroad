import Foundation

/// 感觉档对显示档（R-P7-40：相邻即算一致）。rawValue 是契约。
public enum FeelAgreement: String, Sendable, Codable, CaseIterable {
    case agrees
    case feelsBetterThanData
    case feelsWorseThanData
    case noData
}
