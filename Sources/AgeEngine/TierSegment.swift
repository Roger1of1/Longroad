import Foundation
import VitalsCore

/// 一段相同的档位（`StatusTierStability` 的段）：档位与它连续的有档日数（中间的缺档日跳过、不计长度）。
public struct TierSegment: Sendable, Equatable {
    public let tier: StatusTier
    public let length: Int

    public init(tier: StatusTier, length: Int) {
        self.tier = tier
        self.length = length
    }
}
