import Foundation
import VitalsCore

/// 走动节奏（规格 10.5 节奏表）：读段与走动段的分钟数。
///
/// 默认表由今晨坡度定（`standard(for:)`），可在设置页改（自定义 `init`）；阶段 4 实验期间由规格 9.2 的随机化覆盖——
/// 覆盖的入口是 `FocusSessionMachine.start(rhythms:)`（每对一个）与 `plannedSegments(kind:start:rhythms:)`，本类型不知道随机化。
public struct Rhythm: Sendable, Equatable, Codable, Hashable {
    public let readingMinutes: Int
    public let walkingMinutes: Int

    /// 两段都必须 ≥ 1 分钟（否则预排无法推进）；违反是调用方编程错误。
    public init(readingMinutes: Int, walkingMinutes: Int) {
        precondition(Self.isValid(readingMinutes: readingMinutes, walkingMinutes: walkingMinutes), "节奏的读段与走动段都必须 ≥ 1 分钟")
        self.readingMinutes = readingMinutes
        self.walkingMinutes = walkingMinutes
    }

    /// 坡度四档 → 节奏（规格 10.5 表）；nil（状态档缺失）→ Steady。
    public static func standard(for tier: StatusTier?) -> Rhythm {
        switch tier {
        case .go: FocusConstants.Rhythms.go
        case .steady, nil: FocusConstants.Rhythms.steady
        case .care: FocusConstants.Rhythms.care
        case .recover: FocusConstants.Rhythms.recover
        }
    }

    /// `count` pairs of this rhythm for a session, the first stretch `firstReadingMinutes` long: what the focus button said when it was
    /// pressed ("Focus 40 min", D-UI-25). nil: no button named one, and every stretch is this rhythm's own.
    public func pairs(_ count: Int, firstReadingMinutes: Int?) -> [Rhythm] {
        let first = Rhythm(readingMinutes: firstReadingMinutes ?? readingMinutes, walkingMinutes: walkingMinutes)
        return [first] + Array(repeating: self, count: max(count - 1, 0))
    }

    public var readingDuration: TimeInterval { TimeInterval(readingMinutes) * 60 }
    public var walkingDuration: TimeInterval { TimeInterval(walkingMinutes) * 60 }

    // MARK: - Codable（解码时校验）

    private enum CodingKeys: String, CodingKey {
        case readingMinutes, walkingMinutes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let reading = try container.decode(Int.self, forKey: .readingMinutes)
        let walking = try container.decode(Int.self, forKey: .walkingMinutes)
        guard Self.isValid(readingMinutes: reading, walkingMinutes: walking) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: container.codingPath, debugDescription: "Rhythm 分钟数非法")
            )
        }
        self.init(readingMinutes: reading, walkingMinutes: walking)
    }

    private static func isValid(readingMinutes: Int, walkingMinutes: Int) -> Bool {
        readingMinutes >= 1 && walkingMinutes >= 1
    }
}
