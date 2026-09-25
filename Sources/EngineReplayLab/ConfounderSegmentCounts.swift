import Foundation

/// W 表一类段的计数（可相加）。窗 = 段内到段尾 + 2 夜（红色要两夜确认）。
public struct ConfounderSegmentCounts: Sendable, Equatable {
    public var segments = 0
    /// 段内的夜数（不含尾巴）。
    public var nights = 0
    /// 窗内开始的红色事件（7 天合并口径）= 窗内的无意义推送。
    public var redEvents = 0
    /// 成对对照在同一窗里的红色事件：高原行 = 成对空跑；夏令时 = 同一空跑里提前 28 夜的同长窗。
    public var controlRedEvents = 0
    /// 窗内开始的黄簇与对照。
    public var yellowClusters = 0
    public var controlYellowClusters = 0
    /// 段内打了 TRAVEL 的夜（生产序列器按时区变化打）。
    public var travelLabeledNights = 0
    /// 段内有行（真实或占位）的夜。
    public var nightsWithRows = 0

    public init() {}

    public static func + (lhs: ConfounderSegmentCounts, rhs: ConfounderSegmentCounts) -> ConfounderSegmentCounts {
        var sum = lhs
        sum.segments += rhs.segments
        sum.nights += rhs.nights
        sum.redEvents += rhs.redEvents
        sum.controlRedEvents += rhs.controlRedEvents
        sum.yellowClusters += rhs.yellowClusters
        sum.controlYellowClusters += rhs.controlYellowClusters
        sum.travelLabeledNights += rhs.travelLabeledNights
        sum.nightsWithRows += rhs.nightsWithRows
        return sum
    }
}
