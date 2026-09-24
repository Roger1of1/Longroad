import Foundation
import FocusSession

/// 2 × 2 的一个臂（规格 9.2）：四个臂都是可接受的节奏，对照是因子间的对比，没有「不显示」的对照臂。
public struct RhythmArm: Sendable, Equatable, Codable, Hashable {
    /// true = 走动 10 分钟（走动因子高水平）。
    public let longWalk: Bool
    /// true = 读段 25 分钟（间隔因子高水平）。
    public let shortInterval: Bool

    public init(longWalk: Bool, shortInterval: Bool) {
        self.longWalk = longWalk
        self.shortInterval = shortInterval
    }

    /// 该臂的节奏：(读段 25 / 50, 走动 10 / 5)。(低, 低) 与 (高, 高) 恰是规格 10.5 表的平地 50/5 与陡坡 25/10 两个锚点。
    public var rhythm: Rhythm {
        Rhythm(
            readingMinutes: ExperimentFactor.readingInterval.minutes(high: shortInterval),
            walkingMinutes: ExperimentFactor.walkLength.minutes(high: longWalk)
        )
    }

    /// 四臂，按 (longWalk, shortInterval) 的字典序。
    public static let allArms: [RhythmArm] = [false, true].flatMap { walk in
        [false, true].map { RhythmArm(longWalk: walk, shortInterval: $0) }
    }
}
