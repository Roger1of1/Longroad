import Foundation

/// 「有点不对劲」三级（R-P7-28；不推送）。rawValue 是契约。
public enum OffSignalGrade: Int, Sendable, Codable, Comparable, CaseIterable {
    case none = 0
    case possible = 1
    case likely = 2

    public static func < (lhs: OffSignalGrade, rhs: OffSignalGrade) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
