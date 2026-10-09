import Foundation

/// haze：数据不全时画面变朦胧而不是猜（R-P7-3 的「画面与详情同源」的地基；`HazeResolver`）。
/// 编码为 `{kind, reasons}`（kind = clear / partial / full；reasons 按 `HazeReason.allCases` 顺序）。
public enum Haze: Sendable, Equatable, Codable {
    case clear
    /// 小人线稿 / 体型锁，坡度照常。
    case partial([HazeReason])
    /// 坡面虚线、档位不评估。
    case full([HazeReason])

    public var reasons: [HazeReason] {
        switch self {
        case .clear: []
        case .partial(let reasons), .full(let reasons): reasons
        }
    }

    public var isFull: Bool {
        if case .full = self { return true }
        return false
    }

    public var isPartial: Bool {
        if case .partial = self { return true }
        return false
    }

    private enum CodingKeys: String, CodingKey {
        case kind
        case reasons
    }

    private enum Kind: String, Codable {
        case clear
        case partial
        case full
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let reasons = try container.decodeIfPresent([HazeReason].self, forKey: .reasons) ?? []
        switch try container.decode(Kind.self, forKey: .kind) {
        case .clear: self = .clear
        case .partial: self = .partial(reasons)
        case .full: self = .full(reasons)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .clear: try container.encode(Kind.clear, forKey: .kind)
        case .partial: try container.encode(Kind.partial, forKey: .kind)
        case .full: try container.encode(Kind.full, forKey: .kind)
        }
        try container.encode(reasons, forKey: .reasons)
    }
}
