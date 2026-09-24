import Foundation

/// WHOOP API v2 的一次锻炼（`/v2/activity/workout`，scope `read:workout`；阶段 4 收口，动作引擎判断动作 D「今天别上强度」
/// 是否被遵守要用，规格 8.2）。原样落库为原始观测（`ObservationKind.whoopWorkout`，按 `updatedAt` 幂等）。
///
/// 字段以官方文档（developer.whoop.com/api，Workout v2，2026-09-24 读）为准：`score` 只在 `SCORED` 时有，里面的各量文档标为必有，
/// 这里一律可选（缺哪个记 nil，不让一条记录的缺项挡住整页）。心率、`percent_recorded` 文档是整数，按 Double 存（整数原样解得出）。
/// 实机要核的项（真实回包的字段与分页）见 `docs/field-validation.md`。
///
/// 与 Apple 锻炼去重用 `workoutRecord`（`WorkoutDeduplicator`，规格 4.2：重叠 ≥ 50% 且起始差 ≤ 10 分钟算同一次）。
public struct WhoopWorkoutRecord: Sendable, Codable, Equatable {
    /// WHOOP 的 workout id（v2 是 UUID 字符串），原样——与周期号、睡眠号一样作原始观测的 `externalID`。
    /// 跨源去重时加 `whoop:` 前缀（`workoutRecord`），与 Apple 的 `apple:<uuid>` 分开命名空间。
    public let workoutID: WorkoutID
    public let start: Date
    public let end: Date
    /// 相对 UTC 的秒数（`timezone_offset`，"+08:00" → 28 800；缺省 0，与周期、睡眠同一解析）。
    public let timezoneOffset: TimeInterval
    /// 运动名（`sport_name`，小写英文，如 "running"）。
    public let sportName: String?
    /// 旧版运动号（`sport_id`）。v2 文档仍列出；不参与任何判定，只留作核对。
    public let sportID: Int?
    public let scoreState: ScoreState
    /// 这次锻炼的 Strain（0–21）。
    public let strain: Double?
    /// 平均、最大心率，bpm。
    public let averageHeartRate: Double?
    public let maxHeartRate: Double?
    /// 能量消耗，千焦。
    public let kilojoule: Double?
    /// 这段时间里有心率数据的百分比（0–100）。
    public let percentRecorded: Double?
    /// 距离、累计爬升、净高度变化，米（有 GPS 的运动才有）。
    public let distanceMeter: Double?
    public let altitudeGainMeter: Double?
    public let altitudeChangeMeter: Double?
    /// 心率区间 0–5 的时长，秒；下标即区间号，6 个元素。没有 `zone_durations`（未打分）时为空数组。
    /// 规格 8.2 动作 D：无 Apple 锻炼区间时回退到它。
    public let zoneDurations: [TimeInterval]
    /// 来源的最后修改时刻（`updated_at`）：落库的版本戳（变了才覆盖，与周期、睡眠、recovery 同一幂等）。
    public let updatedAt: Date

    public init(
        workoutID: WorkoutID, start: Date, end: Date, timezoneOffset: TimeInterval,
        sportName: String?, sportID: Int?, scoreState: ScoreState,
        strain: Double?, averageHeartRate: Double?, maxHeartRate: Double?, kilojoule: Double?, percentRecorded: Double?,
        distanceMeter: Double?, altitudeGainMeter: Double?, altitudeChangeMeter: Double?,
        zoneDurations: [TimeInterval], updatedAt: Date
    ) {
        self.workoutID = workoutID
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.sportName = sportName
        self.sportID = sportID
        self.scoreState = scoreState
        self.strain = strain
        self.averageHeartRate = averageHeartRate
        self.maxHeartRate = maxHeartRate
        self.kilojoule = kilojoule
        self.percentRecorded = percentRecorded
        self.distanceMeter = distanceMeter
        self.altitudeGainMeter = altitudeGainMeter
        self.altitudeChangeMeter = altitudeChangeMeter
        self.zoneDurations = zoneDurations
        self.updatedAt = updatedAt
    }

    /// 跨源去重用的通用锻炼记录（`WorkoutDeduplicator.merge`）：id 加 `whoop:` 前缀，来源 `.whoop`，区间时长原样。
    public var workoutRecord: WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("whoop:\(workoutID.rawValue)"), start: start, end: end, sport: sportName,
            strain: strain, zoneDurations: zoneDurations, source: .whoop
        )
    }
}
