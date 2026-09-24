import Foundation
import ModelEngine

/// 一组候选参数（确认层变体 + 行为层变体，长期层保持现行），用来看「无意义推送」合计能否进规格 2 的 ≤6/年。
/// 推送 = 确认层红色事件（7 天合并）+ 含误报发现的周报（长期层现行发现 ∪ 行为层变体发现落在的周）。
/// 行为层的「红色后 14 天屏蔽」按本组合确认层变体的红色算（不是引擎现行的红色）。
public struct ReplayBundle: Sendable, Hashable {
    public let name: String
    public let acute: CUSUMVariant
    public let behavior: BehaviorVariant

    public init(name: String, acute: CUSUMVariant, behavior: BehaviorVariant) {
        self.name = name
        self.acute = acute
        self.behavior = behavior
    }

    static let noMonths = BehaviorVariant(name: "去掉月份项", dropsMonthDummies: true)

    public static let catalog: [ReplayBundle] = [
        ReplayBundle(name: "现行", acute: .current, behavior: .current),
        ReplayBundle(name: "门 z ≥ 2；行为层去掉月份项", acute: CUSUMVariant(name: "门 z ≥ 2", secondaryGateZ: 2), behavior: noMonths),
        ReplayBundle(
            name: "门 z ≥ 2 + h × 1.25；行为层去掉月份项",
            acute: CUSUMVariant(name: "门 z ≥ 2 + h × 1.25", thresholdScale: 1.25, secondaryGateZ: 2),
            behavior: noMonths
        ),
        ReplayBundle(
            name: "门 z ≥ 2 + h × 1.25；行为层去掉月份项 + 连续两周",
            acute: CUSUMVariant(name: "门 z ≥ 2 + h × 1.25", thresholdScale: 1.25, secondaryGateZ: 2),
            behavior: BehaviorVariant(name: "去掉月份项 + 连续两周", dropsMonthDummies: true, requiresConsecutiveWeeks: true)
        ),
    ]
}

/// 一组参数在空跑上的推送计数与在注入跑上的检出（可跨用户相加）。
public struct BundleTally: Sendable, Equatable {
    /// 原始红色次数（不合并）。规格 7.1 允许同一事件 7 天内再报 1 次升级，所以实际推送介于红色事件与它之间。
    public var reds = 0
    public var redEvents = 0
    public var cusumDays = 0
    public var findingWeeks = 0
    public var behaviorDays = 0
    public var detections: [EffectGroup: DetectionTally] = [:]

    public init() {}

    /// 无意义推送 / 人年 = 红色事件 / 确认层人年 + 含误报的周报 / 行为层人年（与结论表同一口径）。
    public var pushesPerYear: Double? {
        guard let red = NullTally.rate(redEvents, perDays: cusumDays),
              let weeks = NullTally.rate(findingWeeks, perDays: behaviorDays) else { return nil }
        return red + weeks
    }

    /// 上界：每次红色都推（含规格 7.1 允许的 7 天内升级）+ 含误报的周报。
    public var pushesUpperBoundPerYear: Double? {
        guard let red = NullTally.rate(reds, perDays: cusumDays),
              let weeks = NullTally.rate(findingWeeks, perDays: behaviorDays) else { return nil }
        return red + weeks
    }

    public static func + (lhs: BundleTally, rhs: BundleTally) -> BundleTally {
        var sum = lhs
        sum.reds += rhs.reds
        sum.redEvents += rhs.redEvents
        sum.cusumDays += rhs.cusumDays
        sum.findingWeeks += rhs.findingWeeks
        sum.behaviorDays += rhs.behaviorDays
        sum.detections.merge(rhs.detections, uniquingKeysWith: +)
        return sum
    }
}
