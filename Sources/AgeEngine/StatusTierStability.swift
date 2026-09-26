import Foundation
import VitalsCore

/// 一串逐日档位的稳定性计数（阶段 7 Task 16 的 Z 表与 lr-inspect 第 3 节共用，裁定 R-P7-H3）。纯值。
///
/// 口径按用户看到的：nil 是缺档日（TRAVEL、未打分、带未建立或 7 日均值不可评估——画面是朦胧 / 虚线，不是一个档），
/// 比较时跳过，拿当天的档与**上一个有档日**的档比：
/// - 翻档 = 当天的档与上一个有档日不同（四档都算，含急性 Recover 的进出）；
/// - 段 = 相同档位的最长连续（跳过缺档日），长度 = 段里的有档日数；序列首尾的段照算（各变体同样截断）；
/// - Care → Go = 上一个有档日是 Care、当天是 Go（中间可以隔着缺档日：用户周一看到上坡、周三直接看到平地）；
/// - 相邻 Care → Go = 序列里紧挨着的前一项是 Care、当天是 Go（回放第 16 节 P 表的旧口径，缺档日隔开的不算）。
public struct StatusTierStability: Sendable, Equatable {
    /// 有档日数。
    public var tieredDays = 0
    public var flips = 0
    public var segments: [TierSegment] = []
    public var careToGo = 0
    public var careToGoAdjacent = 0

    public init() {}

    public init(tiers: [StatusTier?]) {
        var lastSeen: StatusTier?
        var previous: StatusTier?
        var runLength = 0
        for entry in tiers {
            if entry == .go, previous == .care { careToGoAdjacent += 1 }
            previous = entry
            guard let tier = entry else { continue }
            tieredDays += 1
            if let seen = lastSeen, seen != tier {
                flips += 1
                if seen == .care, tier == .go { careToGo += 1 }
                segments.append(TierSegment(tier: seen, length: runLength))
                runLength = 0
            }
            runLength += 1
            lastSeen = tier
        }
        if let lastSeen {
            segments.append(TierSegment(tier: lastSeen, length: runLength))
        }
    }

    /// 某档的段长（天），按出现顺序。
    public func segmentLengths(of tier: StatusTier? = nil) -> [Int] {
        segments.filter { tier == nil || $0.tier == tier }.map(\.length)
    }
}
