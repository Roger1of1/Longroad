import Foundation

/// W 表的段（阶段 7 Task 2）：会被急性层当成「不对劲」的日常情境。
public enum ConfounderSegment: String, Sendable, CaseIterable, Comparable {
    /// 高原行、不跨时区（TRAVEL 标签不会来，只能靠 T15 的 ALTITUDE）。
    case altitudeSameZone
    /// 高原行、跨 2–6 个时区（生产序列器会打 TRAVEL）。
    case altitudeCrossZone
    /// 夏令时春季切换后 3–5 夜。
    case springForward
    /// 夏令时秋季切换那一夜。
    case fallBack

    public static func < (lhs: ConfounderSegment, rhs: ConfounderSegment) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }

    public var title: String {
        switch self {
        case .altitudeSameZone: "高原行·不跨时区"
        case .altitudeCrossZone: "高原行·跨时区"
        case .springForward: "夏令时·春季切换后"
        case .fallBack: "夏令时·秋季切换夜"
        }
    }
}
