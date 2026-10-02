import Foundation
import VitalsCore

/// W 表（阶段 7 Task 2）：高原行与夏令时这两种日常情境里，急性层报了多少红 / 黄（= 无意义推送），与成对对照比。可相加。
///
/// - 高原行：`.altitudeTrips` 场景的每一段，窗 = 段首到段尾 + 2 夜；对照 = 成对空跑的同一窗（同一人、同一噪声，只差高原效应）。
///   另数段内打了 TRAVEL 的夜：跨时区的段生产序列器会打（阈值 ×1.5、不单独触发），不跨时区的段没有任何标签——T15 的 ALTITUDE 要补的就是这里。
/// - 夏令时：生产口径空跑里的每次切换（`ClockShift`），窗同上；对照 = 同一空跑里提前 28 夜的同长窗（夏令时效应在空跑里，没有成对的「不切换」跑）。
/// - 红色事件与黄簇按「窗内开始」计（红色 7 天合并，与结论表同一口径）。ALTITUDE 标签的灵敏度与空跑误标由 T15 加列。
public struct ConfounderTally: Sendable, Equatable {
    public var segments: [ConfounderSegment: ConfounderSegmentCounts] = [:]

    public init() {}

    /// 对照窗往前挪的夜数（夏令时）。
    static let controlShiftNights = 28
    /// 窗尾：段尾之后再看几夜（红色要连续两夜越阈）。
    static let tailNights = 2

    public init(user: SyntheticUser, nullTrace: UserRunTrace, altitudeTrace: UserRunTrace?) {
        let null = Self.eventStarts(nullTrace.days)
        if let altitudeTrace {
            let altitude = Self.eventStarts(altitudeTrace.days)
            for effect in altitudeTrace.effects {
                guard case .altitude(let trip) = effect else { continue }
                let kind: ConfounderSegment = trip.timezoneShiftHours == 0 ? .altitudeSameZone : .altitudeCrossZone
                let window = trip.nights.lowerBound...(trip.nights.upperBound + Self.tailNights)
                var counts = segments[kind] ?? ConfounderSegmentCounts()
                Self.record(
                    &counts, nights: trip.nights, window: window, events: altitude, control: null, controlWindow: window,
                    days: altitudeTrace.days
                )
                segments[kind] = counts
            }
        }
        let shift = ClockShift.generate(user: user)
        let dst: [(ConfounderSegment, ClosedRange<Int>)] = shift.springSegments.map { (.springForward, $0) }
            + shift.autumnNights.map { (.fallBack, $0...$0) }
        for (kind, nights) in dst {
            let window = nights.lowerBound...(nights.upperBound + Self.tailNights)
            guard window.lowerBound - Self.controlShiftNights >= 0 else { continue }
            let controlWindow = (window.lowerBound - Self.controlShiftNights)...(window.upperBound - Self.controlShiftNights)
            var counts = segments[kind] ?? ConfounderSegmentCounts()
            Self.record(
                &counts, nights: nights, window: window, events: null, control: null, controlWindow: controlWindow,
                days: nullTrace.days
            )
            segments[kind] = counts
        }
    }

    public static func + (lhs: ConfounderTally, rhs: ConfounderTally) -> ConfounderTally {
        var sum = lhs
        sum.segments.merge(rhs.segments, uniquingKeysWith: +)
        return sum
    }

    /// 红色事件（7 天合并）与黄簇各自开始的夜。
    struct EventStarts {
        let reds: [Int]
        let yellows: [Int]
    }

    static func eventStarts(_ days: [DayTrace]) -> EventStarts {
        var reds: [Int] = []
        var yellows: [Int] = []
        var lastRedRow: Int?
        var previousYellow = false
        for day in days {
            if day.cusumIsRed {
                if lastRedRow.map({ day.row - $0 > NullTally.redMergeRows }) ?? true { reds.append(day.night) }
                lastRedRow = day.row
            }
            if day.isYellow, !previousYellow { yellows.append(day.night) }
            previousYellow = day.isYellow
        }
        return EventStarts(reds: reds, yellows: yellows)
    }

    private static func record(
        _ counts: inout ConfounderSegmentCounts, nights: ClosedRange<Int>, window: ClosedRange<Int>, events: EventStarts,
        control: EventStarts, controlWindow: ClosedRange<Int>, days: [DayTrace]
    ) {
        counts.segments += 1
        counts.nights += nights.count
        counts.redEvents += events.reds.filter(window.contains).count
        counts.controlRedEvents += control.reds.filter(controlWindow.contains).count
        counts.yellowClusters += events.yellows.filter(window.contains).count
        counts.controlYellowClusters += control.yellows.filter(controlWindow.contains).count
        for day in days where nights.contains(day.night) {
            counts.nightsWithRows += 1
            if day.labels.contains(.travel) { counts.travelLabeledNights += 1 }
            if day.labels.contains(.altitude) { counts.altitudeLabeledNights += 1 }
        }
        let early = nights.lowerBound...(nights.lowerBound + 1)
        if days.contains(where: { early.contains($0.night) && $0.labels.contains(.altitude) }) { counts.segmentsLabeledEarly += 1 }
    }
}
