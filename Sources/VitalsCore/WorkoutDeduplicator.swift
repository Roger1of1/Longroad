import Foundation

/// 合并后的一次锻炼。
public struct MergedWorkout: Sendable, Equatable {
    public let start: Date
    public let end: Date
    public let sport: String?
    /// 只有 WHOOP 提供 strain。
    public let strain: Double?
    /// 只有 Apple 提供心率区间（iOS 27 的 `HKWorkout.zoneGroupsByType`）。
    public let zoneDurations: [TimeInterval]
    public let appleID: WorkoutID?
    public let whoopID: WorkoutID?
    /// 配到（或只有）WHOOP 记录时它的 `zone_durations`（秒，下标即区间号）；没有 WHOOP 记录或它没有区间时为空。
    /// 与 `zoneDurations`（Apple 的）分两个字段放，两种口径不混：规格 8.2 动作 D 先看 Apple 的，没有才回退到这里——回退由动作引擎
    /// 显式做（阶段 4 收口：WHOOP 锻炼接进来之前这一项一直为空）。
    public let whoopZoneDurations: [TimeInterval]

    public init(
        start: Date, end: Date, sport: String?, strain: Double?,
        zoneDurations: [TimeInterval], appleID: WorkoutID?, whoopID: WorkoutID?,
        whoopZoneDurations: [TimeInterval] = []
    ) {
        self.start = start
        self.end = end
        self.sport = sport
        self.strain = strain
        self.zoneDurations = zoneDurations
        self.appleID = appleID
        self.whoopID = whoopID
        self.whoopZoneDurations = whoopZoneDurations
    }

    /// 动作 D 的采纳判据需要区间数据；没有时要回退到 WHOOP 的 zone_durations（`whoopZoneDurations`）。
    public var hasZoneData: Bool { !zoneDurations.isEmpty }
}

/// 跨源锻炼去重。
///
/// WHOOP app 也会把锻炼写进 Apple Health，同一次训练会出现两条。
/// 规格 4.2：重叠 ≥50% 且起始差 ≤10 分钟视为同一次，保留 Apple 记录取区间，
/// WHOOP 记录只供 strain。
public enum WorkoutDeduplicator {
    /// 起始时刻允许的最大差异。
    public static let maximumStartDelta: TimeInterval = 10 * 60
    /// 重叠时长占较短那条时长的最小比例。
    public static let minimumOverlapFraction: Double = 0.5

    public static func isSameSession(_ lhs: WorkoutRecord, _ rhs: WorkoutRecord) -> Bool {
        let startDelta = abs(lhs.start.timeIntervalSince(rhs.start))
        guard startDelta <= maximumStartDelta else { return false }

        let overlapStart = max(lhs.start, rhs.start)
        let overlapEnd = min(lhs.end, rhs.end)
        let overlap = overlapEnd.timeIntervalSince(overlapStart)
        guard overlap > 0 else { return false }

        let shorter = min(lhs.duration, rhs.duration)
        guard shorter > 0 else { return false }
        return overlap / shorter >= minimumOverlapFraction
    }

    /// WHOOP 这边给库里落的原始记录（`WhoopWorkoutRecord`，日常结算与首次回填从 `/v2/activity/workout` 拉的）：转成通用记录再合并。
    public static func merge(apple: [WorkoutRecord], whoopWorkouts: [WhoopWorkoutRecord]) -> [MergedWorkout] {
        merge(apple: apple, whoop: whoopWorkouts.map(\.workoutRecord))
    }

    public static func merge(apple: [WorkoutRecord], whoop: [WorkoutRecord]) -> [MergedWorkout] {
        // 先到先得：一条 Apple 记录匹配到的第一条 WHOOP 记录即被取走。
        // 多条 Apple 记录竞争同一条 WHOOP 记录时，结果依赖 apple 数组的顺序。
        // 现实中同源且高度重叠的多条 Apple 记录概率极低，不做最优匹配。
        var unmatchedWhoop = whoop
        var results: [MergedWorkout] = []

        for appleWorkout in apple {
            if let index = unmatchedWhoop.firstIndex(where: { isSameSession(appleWorkout, $0) }) {
                let match = unmatchedWhoop.remove(at: index)
                results.append(MergedWorkout(
                    start: appleWorkout.start, end: appleWorkout.end,
                    sport: appleWorkout.sport ?? match.sport,
                    strain: match.strain,
                    zoneDurations: appleWorkout.zoneDurations,
                    appleID: appleWorkout.workoutID, whoopID: match.workoutID,
                    whoopZoneDurations: match.zoneDurations
                ))
            } else {
                results.append(MergedWorkout(
                    start: appleWorkout.start, end: appleWorkout.end,
                    sport: appleWorkout.sport, strain: nil,
                    zoneDurations: appleWorkout.zoneDurations,
                    appleID: appleWorkout.workoutID, whoopID: nil
                ))
            }
        }

        for leftover in unmatchedWhoop {
            results.append(MergedWorkout(
                start: leftover.start, end: leftover.end,
                sport: leftover.sport, strain: leftover.strain,
                // WHOOP 的 zone_durations 不填进 `zoneDurations`：动作 D 的判据优先用 Apple 的，
                // 回退逻辑在动作引擎里显式处理（读 `whoopZoneDurations`），避免两种口径被悄悄混用。
                zoneDurations: [],
                appleID: nil, whoopID: leftover.workoutID,
                whoopZoneDurations: leftover.zoneDurations
            ))
        }

        return results.sorted { $0.start < $1.start }
    }
}
