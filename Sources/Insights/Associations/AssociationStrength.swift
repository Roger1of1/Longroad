import Foundation

/// clear：q ≤ 0.05 且过实际意义门；suggestive：q ≤ 0.10 且过门（R-P7-31）。
public enum AssociationStrength: String, Sendable, Codable, CaseIterable {
    case clear
    case suggestive
}
