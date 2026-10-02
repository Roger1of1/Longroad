import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// W2 表一格在一个用户上的计数（阶段 7 Task 15；可跨用户相加）。三次回放都是引擎按该格整段重跑（同一用户）：
/// 空跑给预算量、ALTITUDE 误标与夏令时两类段；急性注入给感染检出；高原行（对成对空跑）给高原段的红色与标签灵敏度。
public struct LabelVariantTally: Sendable, Equatable {
    public var null = NullTally()
    public var infections = DetectionTally()
    public var numericallyBrokenUsers = 0
    /// 高原段（`.altitudeTrips`，跨不跨时区两类）与夏令时两类段（空跑），W 表口径。
    public var confounders = ConfounderTally()
    /// 空跑：ALTITUDE 起段的次数（实时输出里一段连续带 ALTITUDE 的行算一次）、空跑的引擎行数（人年的分母）。
    public var nullAltitudeSegments = 0
    public var nullRows = 0

    public init() {}

    public init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?, altitudeTrace: UserRunTrace?) {
        null = NullTally(trace: nullTrace, user: user)
        confounders = ConfounderTally(user: user, nullTrace: nullTrace, altitudeTrace: altitudeTrace)
        nullRows = nullTrace.days.count
        var previous = false
        for day in nullTrace.days {
            let labeled = day.labels.contains(.altitude)
            if labeled, !previous { nullAltitudeSegments += 1 }
            previous = labeled
        }
        let broken = [nullTrace, acuteTrace, altitudeTrace].compactMap { $0 }.contains { trace in
            FeatureOutage(trace: trace).users.values.contains { $0 > 0 }
        }
        numericallyBrokenUsers = broken ? 1 : 0
        guard let acuteTrace else { return }
        let redNights = acuteTrace.days.filter(\.cusumIsRed).map(\.night)
        let nullRedNights = nullTrace.days.filter(\.cusumIsRed).map(\.night)
        for effect in acuteTrace.effects {
            guard let kind = EffectEvaluator.kind(of: effect), kind == .infection else { continue }
            let window = EffectEvaluator.window(of: effect)
            infections.record(
                delay: EffectEvaluator.delay(eventNights: redNights, window: window),
                backgroundHit: EffectEvaluator.delay(eventNights: nullRedNights, window: window) != nil
            )
        }
    }

    public static func + (lhs: LabelVariantTally, rhs: LabelVariantTally) -> LabelVariantTally {
        var sum = lhs
        sum.null = lhs.null + rhs.null
        sum.infections = lhs.infections + rhs.infections
        sum.numericallyBrokenUsers += rhs.numericallyBrokenUsers
        sum.confounders = lhs.confounders + rhs.confounders
        sum.nullAltitudeSegments += rhs.nullAltitudeSegments
        sum.nullRows += rhs.nullRows
        return sum
    }

    // MARK: - 选择与预算用的量（未取整的点估计，R-P7-C5）

    public var redEventRate: Double? { NullTally.rate(null.redEvents, perDays: null.cusumDays) }
    public var pushRate: Double? {
        guard let red = redEventRate, let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays) else { return nil }
        return red + weeks
    }
    public var longTermRate: Double? { NullTally.rate(null.longTermTotal, perDays: null.longTermDays) }
    public var behaviorRate: Double? { NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays) }
    public var detection: Double? { infections.total > 0 ? Double(infections.detected) / Double(infections.total) : nil }

    /// 高原段（两类合计）。
    public var altitudeSegments: ConfounderSegmentCounts {
        (confounders.segments[.altitudeSameZone] ?? ConfounderSegmentCounts()) + (confounders.segments[.altitudeCrossZone] ?? ConfounderSegmentCounts())
    }

    /// 目标：高原段的红色事件 / 100 段（越低越好）。
    public var altitudeRedPer100: Double? {
        let counts = altitudeSegments
        return counts.segments > 0 ? 100 * Double(counts.redEvents) / Double(counts.segments) : nil
    }

    /// 空跑的 ALTITUDE 起段 / 人年（空跑全部引擎行 ÷ 365.25）。
    public var nullAltitudeSegmentsPerYear: Double? {
        nullRows > 0 ? Double(nullAltitudeSegments) / (Double(nullRows) / 365.25) : nil
    }

    /// 某类段的红色事件 / 100 段。
    public func redPer100(_ segment: ConfounderSegment) -> Double? {
        guard let counts = confounders.segments[segment], counts.segments > 0 else { return nil }
        return 100 * Double(counts.redEvents) / Double(counts.segments)
    }
}
