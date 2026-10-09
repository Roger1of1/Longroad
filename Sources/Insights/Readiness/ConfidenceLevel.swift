import Foundation

/// 置信三档（R-P7-5；`ConfidenceAssessor`）。rawValue 是契约。
public enum ConfidenceLevel: Int, Sendable, Codable, Comparable, CaseIterable {
    case low = 0
    case medium = 1
    case high = 2

    public static func < (lhs: ConfidenceLevel, rhs: ConfidenceLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
