import Foundation

/// 锻炼记录的来源。规格 4.2：两边都有时保留 Apple 记录取心率区间，WHOOP 记录只供 strain。
public enum WorkoutSource: String, Sendable, Codable, CaseIterable {
    case whoop
    case appleWatch
}

/// 一次锻炼。区间时长按 zone 0 到 5 排列，单位秒。
public struct WorkoutRecord: Sendable, Codable, Equatable {
    public let workoutID: WorkoutID
    public let start: Date
    public let end: Date
    public let sport: String?
    public let strain: Double?
    /// 6 个元素，索引即 zone 编号。缺失时为空数组。
    public let zoneDurations: [TimeInterval]
    public let source: WorkoutSource

    public init(
        workoutID: WorkoutID, start: Date, end: Date, sport: String?,
        strain: Double?, zoneDurations: [TimeInterval], source: WorkoutSource
    ) {
        self.workoutID = workoutID
        self.start = start
        self.end = end
        self.sport = sport
        self.zoneDurations = zoneDurations
        self.strain = strain
        self.source = source
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }

    public func duration(inZone zone: Int) -> TimeInterval {
        guard zoneDurations.indices.contains(zone) else { return 0 }
        return zoneDurations[zone]
    }

    /// 规格 8.2 动作 D：zone 1-2 时长占总时长的比例。
    public var lowIntensityFraction: Double {
        let total = zoneDurations.reduce(0, +)
        guard total > 0 else { return 0 }
        return (duration(inZone: 1) + duration(inZone: 2)) / total
    }

    /// 规格 8.2 动作 D：zone 4-5 的秒数，判据要求 <300 秒。
    public var highIntensitySeconds: TimeInterval {
        duration(inZone: 4) + duration(inZone: 5)
    }
}
