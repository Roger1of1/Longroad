import Foundation
import VitalsCore

/// V 表一格的计数（可相加）。暴露天数与 `NullTally` 同一口径（各层激活天）；事件按首夜的相位归格。
public struct CyclePhaseCounts: Sendable, Equatable {
    /// 确认层激活的天。
    public var cusumDays = 0
    /// 红色事件（7 天合并，按事件首个红色夜的相位归格）。
    public var redEvents = 0
    /// 急性规则激活的天。
    public var acuteRulesDays = 0
    /// 黄簇（按簇首夜的相位归格）。
    public var yellowClusters = 0
    /// SWC 带激活的天与其档位（`StatusItem.tier`）。
    public var swcDays = 0
    public var tierDays: [StatusTier: Int] = [:]
    public var missingTierDays = 0
    /// 急性注入里的感染簇（按簇首夜的相位归格）与其中被确认层红色检出的。
    public var infections = 0
    public var infectionsDetected = 0

    public init() {}

    /// 某档占 SWC 激活日的比例。
    public func share(_ tier: StatusTier) -> Double? {
        swcDays > 0 ? Double(tierDays[tier] ?? 0) / Double(swcDays) : nil
    }

    public static func + (lhs: CyclePhaseCounts, rhs: CyclePhaseCounts) -> CyclePhaseCounts {
        var sum = lhs
        sum.cusumDays += rhs.cusumDays
        sum.redEvents += rhs.redEvents
        sum.acuteRulesDays += rhs.acuteRulesDays
        sum.yellowClusters += rhs.yellowClusters
        sum.swcDays += rhs.swcDays
        sum.tierDays.merge(rhs.tierDays, uniquingKeysWith: +)
        sum.missingTierDays += rhs.missingTierDays
        sum.infections += rhs.infections
        sum.infectionsDetected += rhs.infectionsDetected
        return sum
    }
}
