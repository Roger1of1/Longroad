import Foundation
import ModelEngine

/// 阶段 7 车道 I T33d 的网格点（预注册见车道 I 计划 T33d，2026-09-26，先于任何 T33d 回放）：Apple 档案的确认层次要门里**呼吸率那一条**的
/// 统计量 × 门阈。皮温一条（z ≥ 2）、窗 3 夜、热夜皮温不算、CUSUM 本身都与现行相同；用 `CUSUMVariant` 在同一份 Apple 轨迹上离线重算，引擎不改。
/// 依据：第 25 节——Apple 与 WHOOP 的检出差距里最大、而且几乎不花误报的一样是呼吸率噪声，作用在这道门上。
public struct AppleGatePoint: Sendable, Hashable, Comparable {
    /// 近 2 夜合并 z（`CUSUMVariant.mergesRespiratoryNights`）；false = 单夜 z（现行）。
    public let mergesTwoNights: Bool
    /// 呼吸率一条的门阈。
    public let threshold: Double

    public init(mergesTwoNights: Bool, threshold: Double) {
        self.mergesTwoNights = mergesTwoNights
        self.threshold = threshold
    }

    /// 现行（T33a，ModelEngine 2.14.0）：单夜 z ≥ 2。
    public static let current = AppleGatePoint(mergesTwoNights: false, threshold: 2.0)

    /// 预注册的 6 点：统计量 {单夜, 近 2 夜合并} × 门阈 {2.0, 1.75, 1.5}；按平局规则的「离现行的距离」排序，现行在第一。
    public static let grid: [AppleGatePoint] = [false, true]
        .flatMap { merges in [2.0, 1.75, 1.5].map { AppleGatePoint(mergesTwoNights: merges, threshold: $0) } }
        .sorted()

    /// 平局规则（预注册）：先比门阈离 2.0 的距离，再比统计量（单夜优先）。
    public static func < (lhs: AppleGatePoint, rhs: AppleGatePoint) -> Bool {
        let left = abs(lhs.threshold - current.threshold)
        let right = abs(rhs.threshold - current.threshold)
        if left != right { return left < right }
        return !lhs.mergesTwoNights && rhs.mergesTwoNights
    }

    /// 报告里的名字。
    public var title: String {
        (mergesTwoNights ? "近 2 夜合并 z" : "单夜 z") + " ≥ "
            + threshold.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")))
            + (self == .current ? "（现行）" : "")
    }

    /// 对应的确认层变体：现行的门（皮温 z ≥ 2、热夜皮温不算）只换呼吸率一条。
    public var variant: CUSUMVariant {
        CUSUMVariant(
            name: title, secondaryGateZ: EngineParameters.CUSUM.secondaryGateZ, excludesHotNightSkinTemp: true,
            respiratoryGateZ: threshold, mergesRespiratoryNights: mergesTwoNights
        )
    }
}

/// T33d 一个网格点在一个用户上的计数（可跨用户相加）：空跑的红色事件与含误报的周报（推送，计法同 `NullTally` 与 `ReplayBundle`）、
/// 急性注入跑的感染簇检出与检出延迟、提醒精度（急性注入跑的红色事件里首夜落在感染簇窗内的比例）。
public struct AppleGateTally: Sendable, Equatable {
    public var redEvents = 0
    public var cusumDays = 0
    public var findingWeeks = 0
    public var behaviorDays = 0
    public var infectionClusters = 0
    public var infectionDetected = 0
    /// 检出的感染簇从簇首夜到窗内第一个红夜的夜数（`EffectEvaluator.delay`）。
    public var detectionDelays: [Int] = []
    /// 急性注入跑的红色事件（7 天合并，同 `NullTally.redEvents`）与其中首夜落在感染簇窗内（簇首夜到末夜 + 2 夜，`EffectEvaluator.window`）的。
    public var acuteRedEvents = 0
    public var acuteRedEventsInInfection = 0

    public init() {}

    /// 在一对（空跑、急性注入）轨迹上用一个确认层变体重算。`nullTally` 给暴露天数（与 AJ 表同一分母）。
    public init(
        variant: CUSUMVariant, nullTrace: UserRunTrace, acuteTrace: UserRunTrace, nullTally: NullTally, user: SyntheticUser
    ) {
        func week(of night: Int) -> Int? {
            user.nights.indices.contains(night) ? (user.nights[night].dayNumber + 3) / 7 : nil
        }
        let nullReds = variant.redRows(in: nullTrace.days)
        redEvents = NullTally.mergedCount(rows: nullReds, windowRows: NullTally.redMergeRows)
        cusumDays = nullTally.cusumDays
        behaviorDays = nullTally.behaviorDays
        // 含误报的周报：长期层现行发现 ∪ 行为层现行规则按本变体的红色重评（「红色后 14 天屏蔽」跟变体的红色走），同 `ReplayLab.bundles`。
        let longTermWeeks = nullTrace.days.filter { !$0.longTermFindings.isEmpty }.compactMap { week(of: $0.night) }
        let behavior = BehaviorVariant.current.events(rows: nullTrace.rows, days: nullTrace.days, redRows: Set(nullReds))
        findingWeeks = Set(longTermWeeks + behavior.compactMap { week(of: $0.night) }).count

        let acuteReds = variant.redRows(in: acuteTrace.days)
        let redNights = acuteReds.map { acuteTrace.days[$0].night }
        let infectionWindows = acuteTrace.effects.compactMap { effect -> ClosedRange<Int>? in
            EffectEvaluator.kind(of: effect) == .infection ? EffectEvaluator.window(of: effect) : nil
        }
        for window in infectionWindows {
            infectionClusters += 1
            if let delay = EffectEvaluator.delay(eventNights: redNights, window: window) {
                infectionDetected += 1
                detectionDelays.append(delay)
            }
        }
        let starts = NullTally.mergedStarts(rows: acuteReds, windowRows: NullTally.redMergeRows)
        acuteRedEvents = starts.count
        acuteRedEventsInInfection = starts.filter { row in
            let night = acuteTrace.days[row].night
            return infectionWindows.contains { $0.contains(night) }
        }.count
    }

    /// 红色事件 / 激活人年（空跑）。
    public var redRate: Double? { NullTally.rate(redEvents, perDays: cusumDays) }

    /// 无意义推送 / 人年 = 红色事件 / 确认层人年 + 含误报的周报 / 行为层人年（与 AJ 表同一口径）。
    public var pushesPerYear: Double? {
        guard let red = redRate, let weeks = NullTally.rate(findingWeeks, perDays: behaviorDays) else { return nil }
        return red + weeks
    }

    /// 感染簇检出率。
    public var detection: Double? {
        infectionClusters > 0 ? Double(infectionDetected) / Double(infectionClusters) : nil
    }

    /// 提醒精度：急性注入跑的红色事件里落在感染簇窗内的比例。
    public var precision: Double? {
        acuteRedEvents > 0 ? Double(acuteRedEventsInInfection) / Double(acuteRedEvents) : nil
    }

    public static func + (lhs: AppleGateTally, rhs: AppleGateTally) -> AppleGateTally {
        var sum = lhs
        sum.redEvents += rhs.redEvents
        sum.cusumDays += rhs.cusumDays
        sum.findingWeeks += rhs.findingWeeks
        sum.behaviorDays += rhs.behaviorDays
        sum.infectionClusters += rhs.infectionClusters
        sum.infectionDetected += rhs.infectionDetected
        sum.detectionDelays += rhs.detectionDelays
        sum.acuteRedEvents += rhs.acuteRedEvents
        sum.acuteRedEventsInInfection += rhs.acuteRedEventsInInfection
        return sum
    }

    /// 一个用户的全部网格点（Apple 口径）与 WHOOP 口径的参照（现行门，同一批人）。配置里没有成对的 Apple 空跑与急性注入时为空。
    static func tallies(
        traces: [ReplayScenario: UserRunTrace], nullTallies: [ReplayScenario: NullTally], user: SyntheticUser
    ) -> (apple: [AppleGatePoint: AppleGateTally], whoop: AppleGateTally?) {
        var apple: [AppleGatePoint: AppleGateTally] = [:]
        if let null = traces[.appleNull], let acute = traces[.appleAcute], let tally = nullTallies[.appleNull] {
            for point in AppleGatePoint.grid {
                apple[point] = AppleGateTally(variant: point.variant, nullTrace: null, acuteTrace: acute, nullTally: tally, user: user)
            }
        }
        var whoop: AppleGateTally?
        if let null = traces[.null], let acute = traces[.acute], let tally = nullTallies[.null] {
            whoop = AppleGateTally(variant: .current, nullTrace: null, acuteTrace: acute, nullTally: tally, user: user)
        }
        return (apple, whoop)
    }
}
