import Foundation

/// 一个检测变体在空跑上的事件数、暴露天数，以及在注入跑上的检出（可跨用户相加）。
public struct VariantTally: Sendable, Equatable {
    public var nullEvents = 0
    /// 空跑事件按 7 天合并后的次数（只对确认层有意义：推送层的升级限流口径，同 `NullTally.redEvents`）。
    public var nullMergedEvents = 0
    public var nullExposureDays = 0
    public var detections: [EffectGroup: DetectionTally] = [:]

    public init() {}

    public static func + (lhs: VariantTally, rhs: VariantTally) -> VariantTally {
        var sum = lhs
        sum.nullEvents += rhs.nullEvents
        sum.nullMergedEvents += rhs.nullMergedEvents
        sum.nullExposureDays += rhs.nullExposureDays
        sum.detections.merge(rhs.detections, uniquingKeysWith: +)
        return sum
    }
}

/// 检出统计的分组：效应种类 × 注入场景（慢变化有两档幅度）。
public struct EffectGroup: Sendable, Hashable, Comparable {
    public let kind: EffectOutcome.Kind
    public let scenario: ReplayScenario

    public init(kind: EffectOutcome.Kind, scenario: ReplayScenario) {
        self.kind = kind
        self.scenario = scenario
    }

    public static func < (lhs: EffectGroup, rhs: EffectGroup) -> Bool {
        (lhs.kind, lhs.scenario) < (rhs.kind, rhs.scenario)
    }
}

/// 一类效应的检出统计。
public struct DetectionTally: Sendable, Equatable {
    public var total = 0
    public var detected = 0
    /// 检出者的延迟（夜）。
    public var delays: [Int] = []
    /// 成对空跑同窗命中。
    public var backgroundHits = 0

    public init() {}

    init(total: Int, detected: Int, delays: [Int], backgroundHits: Int) {
        self.total = total
        self.detected = detected
        self.delays = delays
        self.backgroundHits = backgroundHits
    }

    public mutating func record(delay: Int?, backgroundHit: Bool) {
        total += 1
        if let delay {
            detected += 1
            delays.append(delay)
        }
        if backgroundHit { backgroundHits += 1 }
    }

    public static func + (lhs: DetectionTally, rhs: DetectionTally) -> DetectionTally {
        DetectionTally(
            total: lhs.total + rhs.total,
            detected: lhs.detected + rhs.detected,
            delays: lhs.delays + rhs.delays,
            backgroundHits: lhs.backgroundHits + rhs.backgroundHits
        )
    }

    public var rate: Double? { total > 0 ? Double(detected) / Double(total) : nil }
    public var backgroundRate: Double? { total > 0 ? Double(backgroundHits) / Double(total) : nil }
}
