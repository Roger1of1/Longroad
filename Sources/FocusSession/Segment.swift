import Foundation

/// 一段会话区间 `[start, end)`（规格 10.5）：读段、走动段或运动段。
public struct Segment: Sendable, Equatable, Codable, Hashable {
    public let kind: SegmentKind
    public let start: Date
    public let end: Date

    /// `end` 必须不早于 `start`；否则是调用方编程错误。
    public init(kind: SegmentKind, start: Date, end: Date) {
        precondition(end >= start, "Segment 终点不能早于起点")
        self.kind = kind
        self.start = start
        self.end = end
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }

    /// 段长（分钟，实数）。
    public var minutes: Double { duration / 60 }

    /// `[start, end)` 是否含 `date`（左闭右开）。
    public func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    // MARK: - Codable（解码时校验，坏 payload 抛错而不是崩溃）

    private enum CodingKeys: String, CodingKey {
        case kind, start, end
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(SegmentKind.self, forKey: .kind)
        let start = try container.decode(Date.self, forKey: .start)
        let end = try container.decode(Date.self, forKey: .end)
        guard end >= start else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: container.codingPath, debugDescription: "Segment 终点早于起点")
            )
        }
        self.init(kind: kind, start: start, end: end)
    }
}
