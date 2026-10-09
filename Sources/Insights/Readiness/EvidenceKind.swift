import Foundation

/// 贡献因素的证据种类：测到的、用户记下的、情境标签。
public enum EvidenceKind: String, Sendable, Codable, CaseIterable {
    case measured
    case logged
    case label
}
