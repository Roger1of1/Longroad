import Foundation

/// `RedAttribution` 各项的计数（可跨用户相加）。
///
/// 同一套计数既数红色夜，也数确认层的全部残差夜（基线占比）：成因不互斥、而且饮酒、周末、训练本来就很常见，
/// 「占红色 70%」只有和「占全部残差夜多少」并排才看得出它是不是真的抬高了红色——基线也是 60% 的成因谈不上造成红色。
public struct AttributionCounts: Sendable, Equatable {
    public var total = 0
    public var drinking = 0
    public var multiNightDrinking = 0
    public var heavyTraining = 0
    public var luteal = 0
    public var travel = 0
    public var hotNight = 0
    public var holiday = 0
    public var lateOrWeekend = 0
    public var hasContextLabel = 0
    public var unexplained = 0
    public var calibratedWithZeroPhi = 0

    public init() {}

    public init(_ attributions: some Sequence<RedAttribution>) {
        for attribution in attributions {
            add(attribution)
        }
    }

    public mutating func add(_ attribution: RedAttribution) {
        total += 1
        if attribution.drinking { drinking += 1 }
        if attribution.multiNightDrinking { multiNightDrinking += 1 }
        if attribution.heavyTraining { heavyTraining += 1 }
        if attribution.luteal { luteal += 1 }
        if attribution.travel { travel += 1 }
        if attribution.hotNight { hotNight += 1 }
        if attribution.holiday { holiday += 1 }
        if attribution.lateOrWeekend { lateOrWeekend += 1 }
        if attribution.hasContextLabel { hasContextLabel += 1 }
        if attribution.unexplained { unexplained += 1 }
        if attribution.calibratedWithZeroPhi { calibratedWithZeroPhi += 1 }
    }

    /// 某项占全部的比例；没有夜为 nil。
    public func share(_ item: KeyPath<AttributionCounts, Int>) -> Double? {
        total > 0 ? Double(self[keyPath: item]) / Double(total) : nil
    }

    public static func + (lhs: AttributionCounts, rhs: AttributionCounts) -> AttributionCounts {
        var sum = lhs
        sum.total += rhs.total
        sum.drinking += rhs.drinking
        sum.multiNightDrinking += rhs.multiNightDrinking
        sum.heavyTraining += rhs.heavyTraining
        sum.luteal += rhs.luteal
        sum.travel += rhs.travel
        sum.hotNight += rhs.hotNight
        sum.holiday += rhs.holiday
        sum.lateOrWeekend += rhs.lateOrWeekend
        sum.hasContextLabel += rhs.hasContextLabel
        sum.unexplained += rhs.unexplained
        sum.calibratedWithZeroPhi += rhs.calibratedWithZeroPhi
        return sum
    }
}
