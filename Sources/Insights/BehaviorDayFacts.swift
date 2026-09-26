import Foundation

/// 一个行为日的原料（计划 Task 25「行为定义」：全部来自测到或记下的数据；AppCore 从库里取、回放实验室从真值取，交给 `BehaviorDays.table`）。
///
/// 行为日 d = 周期 N 的白天（醒来之后，`FeatureRow` 的对齐：主睡眠 → 醒来 → 白天）；它的「次夜」= 周期 N + 1 开头那一夜，「次晨」= 那一夜醒来的
/// 早上。字段为 nil = 不知道（没测到、没答），不当作「没有 / 否」。
public struct BehaviorDayFacts: Sendable, Equatable {
    /// 行为日（白天的当地日；日历序号给 Newey–West 的间隔）。
    public let day: LocalDay
    /// 这一天是休息日（周末或假日表里的休息日）。
    public let isRestDay: Bool
    /// 白天的活动步数（步当量优先，T7；没有就是步数）。
    public let steps: Double?
    /// WHOOP 的这个周期打过分（锻炼与小睡是「测到」的：没记到就是没有；没打分的周期两者都是不知道）。
    public let whoopDayKnown: Bool
    /// 白天窗里的锻炼结束时刻（无论长短）。
    public let workoutEnds: [Date]
    /// 白天窗里的小睡次数。
    public let naps: Int
    /// 行为日之前那一夜（周期 N 开头）的睡眠时长，小时。
    public let priorNightSleepHours: Double?
    /// 这一天的负荷（WHOOP 周期的 strain，只用作协变量与「训练特别重」的判据；不作任何数据产品的输出，R-P7-29）。
    public let strain: Double?
    /// 前一天的负荷。
    public let strainDayBefore: Double?
    /// 导入的 journal：饮酒、晚间咖啡因的答案（nil = 那天没答或没导入）。
    public let alcohol: Bool?
    public let lateCaffeine: Bool?
    /// 次夜：入睡时刻、有没有 LATE 标签（没有这一夜为 nil）、ln rMSSD 与睡眠 RHR 的 d_t（y − 先验水平）、睡眠时长（小时）。
    public let nextNightOnset: Date?
    public let nextNightLate: Bool?
    public let nextNightHRVDeviation: Double?
    public let nextNightRHRDeviation: Double?
    public let nextNightSleepHours: Double?
    /// 次晨的感觉打卡（1…5，早上时段的最后一条）。
    public let nextMorningFeel: Int?

    public init(
        day: LocalDay, isRestDay: Bool, steps: Double?, whoopDayKnown: Bool, workoutEnds: [Date], naps: Int,
        priorNightSleepHours: Double?, strain: Double?, strainDayBefore: Double?, alcohol: Bool?, lateCaffeine: Bool?,
        nextNightOnset: Date?, nextNightLate: Bool?, nextNightHRVDeviation: Double?, nextNightRHRDeviation: Double?,
        nextNightSleepHours: Double?, nextMorningFeel: Int?
    ) {
        self.day = day
        self.isRestDay = isRestDay
        self.steps = steps
        self.whoopDayKnown = whoopDayKnown
        self.workoutEnds = workoutEnds
        self.naps = naps
        self.priorNightSleepHours = priorNightSleepHours
        self.strain = strain
        self.strainDayBefore = strainDayBefore
        self.alcohol = alcohol
        self.lateCaffeine = lateCaffeine
        self.nextNightOnset = nextNightOnset
        self.nextNightLate = nextNightLate
        self.nextNightHRVDeviation = nextNightHRVDeviation
        self.nextNightRHRDeviation = nextNightRHRDeviation
        self.nextNightSleepHours = nextNightSleepHours
        self.nextMorningFeel = nextMorningFeel
    }
}
