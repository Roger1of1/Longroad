import Foundation

/// 离群只标不删（R-P7-39；「永不改数据」）。
public enum OutlierReason: String, Sendable, Codable, CaseIterable {
    case extremeInnovation
    case baselineZ
    case excludedLabel
    case heatExcluded
    case userTagged
}
