import Foundation
import VitalsCore

/// 一夜的睡眠真值（阶段 7 Task 1 的 SRI 通道）：计划的入睡、起床与小睡，**含没戴 WHOOP 的夜**（规格 4.3 的假设：没戴的夜人照样睡）。
/// 观测侧（给引擎与 `SleepRegularityIndex` 的 `SleepRecord`）不变，只有戴着的夜才有记录——两者之差就是漏戴造成的 SRI 偏差（U 表）。
///
/// 时刻取 `PhysiologyModel` 算出的观测（没戴的夜也照算，只是 `RecordAssembler` 不为它开周期）；小睡与 `RecordAssembler` 同一规则
///（起床后 6 小时、30 分钟），所以戴着的夜真值与记录逐秒相同。
public struct SleepTruth: Sendable, Equatable {
    /// 生活计划夜的下标。
    public let night: Int
    /// 入睡那晚的当地日序号（`NightPlan.dayNumber`）。
    public let dayNumber: Int
    public let onset: Date
    public let end: Date
    /// 当天小睡的开始时刻（至多一个）。
    public let napStarts: [Date]
    /// WHOOP 记录到了这一夜（没戴则没有这夜的睡眠记录，也没有小睡记录）。
    public let worn: Bool
    /// 这一夜的当地时区偏移（秒；与 `RecordAssembler` 给这夜的 `SleepRecord.timezoneOffset` 相同）。阶段 7 Task 6 起覆盖感知的 SRI 按记录自己的
    /// 偏移判夜锚点日，真值记录与观测记录要同一口径（3.3.0 的日历日口径不读它，第 16 节的 U 表逐位不变）。
    public let timezoneOffset: TimeInterval

    public init(night: Int, dayNumber: Int, onset: Date, end: Date, napStarts: [Date], worn: Bool, timezoneOffset: TimeInterval = 0) {
        self.night = night
        self.dayNumber = dayNumber
        self.onset = onset
        self.end = end
        self.napStarts = napStarts
        self.worn = worn
        self.timezoneOffset = timezoneOffset
    }

    /// 全部夜的真值（`observations` 与 `user.nights` 逐夜对齐）。
    public static func truths(user: SyntheticUser, observations: [NightObservation]) -> [SleepTruth] {
        zip(user.nights, observations).enumerated().map { night, pair in
            let (plan, observation) = pair
            return SleepTruth(
                night: night, dayNumber: plan.dayNumber, onset: observation.onset, end: observation.sleepEnd,
                napStarts: observation.hasNap ? [observation.sleepEnd.addingTimeInterval(RecordAssembler.napOffset)] : [],
                worn: observation.isRecorded, timezoneOffset: TimeInterval(observation.timezoneOffsetSeconds)
            )
        }
    }

    /// 这一夜（与小睡）的睡眠区间，形状与观测侧的 `SleepRecord` 相同（只有 SRI 要用的起止与是否小睡有意义）。
    public var records: [SleepRecord] {
        var result = [Self.record(id: "truth-\(night)", start: onset, end: end, isNap: false, timezoneOffset: timezoneOffset)]
        for (index, napStart) in napStarts.enumerated() {
            result.append(Self.record(
                id: "truth-nap-\(night)-\(index)", start: napStart, end: napStart.addingTimeInterval(RecordAssembler.napDuration),
                isNap: true, timezoneOffset: timezoneOffset
            ))
        }
        return result
    }

    private static func record(id: String, start: Date, end: Date, isNap: Bool, timezoneOffset: TimeInterval) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: start, end: end, timezoneOffset: timezoneOffset, isNap: isNap, scoreState: .scored,
            totalSleepTime: end.timeIntervalSince(start), remTime: nil, slowWaveTime: nil, awakeTime: nil,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: end
        )
    }
}
