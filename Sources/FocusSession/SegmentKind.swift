import Foundation

/// 会话段的种类（规格 10.5）：读段 / 走动段交替构成读书专注；运动专注只有一个运动段。
public enum SegmentKind: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case reading
    case walking
    case exercising
}
