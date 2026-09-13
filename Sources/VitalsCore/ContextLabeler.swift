import Foundation

/// 打标签所需的全部输入。调用方负责准备统计量，本类型只做判定。
public struct LabelInputs: Sendable {
    public let cycle: CycleRecord
    public let previousCycle: CycleRecord?
    public let mainSleep: SleepRecord?
    /// 个人 Strain 的 90 分位。样本不足时传 nil，此时不打 TRAINING。
    public let strainPercentile90: Double?
    /// 28 日中位入睡时刻，表示为"当地日内秒数"（0 到 86399）。样本不足时 nil。
    public let medianSleepOnsetSecondsOfDay: TimeInterval?
    /// 上一次旅行还剩多少天未消化。由调用方按前一日结果递减后传入。
    public let activeTravelDaysRemaining: Double
    public let calendar: Calendar

    public init(
        cycle: CycleRecord, previousCycle: CycleRecord?, mainSleep: SleepRecord?,
        strainPercentile90: Double?, medianSleepOnsetSecondsOfDay: TimeInterval?,
        activeTravelDaysRemaining: Double, calendar: Calendar
    ) {
        self.cycle = cycle
        self.previousCycle = previousCycle
        self.mainSleep = mainSleep
        self.strainPercentile90 = strainPercentile90
        self.medianSleepOnsetSecondsOfDay = medianSleepOnsetSecondsOfDay
        self.activeTravelDaysRemaining = activeTravelDaysRemaining
        self.calendar = calendar
    }
}

/// 规格 5.2 的标签判定。纯函数，无状态。
public enum ContextLabeler {

    /// 触发 TRAVEL 所需的最小时区偏移变化。夏令时切换是 1 小时，不应触发。
    public static let minimumTravelOffsetChange: TimeInterval = 2 * 3600
    /// 旅行影响的封顶天数。
    public static let maximumTravelDays: Double = 7
    /// 入睡比中位数晚多少才算 LATE。
    public static let lateOnsetThreshold: TimeInterval = 60 * 60

    /// 旅行影响持续多少天。东向每时区 1 天，西向每时区 0.5 天，封顶 7 天。
    ///
    /// 这是经验法则而非实证：文献里旅行后 RHR/HRV 偏离持续时间差异极大
    /// （西向跨 6 时区有报告持续 11 天，东向跨 8 时区未见变化）。规格 16.16。
    public static func travelDurationDays(offsetChangeSeconds: TimeInterval) -> Double {
        let magnitude = abs(offsetChangeSeconds)
        guard magnitude >= minimumTravelOffsetChange else { return 0 }
        let zones = magnitude / 3600
        let daysPerZone = offsetChangeSeconds > 0 ? 1.0 : 0.5
        return min(zones * daysPerZone, maximumTravelDays)
    }

    public static func labels(_ inputs: LabelInputs) -> Set<ContextLabel> {
        var result: Set<ContextLabel> = []

        if isTravelling(inputs) { result.insert(.travel) }
        if isTraining(inputs) { result.insert(.training) }
        if isLate(inputs) { result.insert(.late) }
        if isWeekend(inputs) { result.insert(.weekend) }

        return result
    }

    private static func isTravelling(_ inputs: LabelInputs) -> Bool {
        if inputs.activeTravelDaysRemaining > 0 { return true }
        guard let previous = inputs.previousCycle else { return false }
        let change = inputs.cycle.timezoneOffset - previous.timezoneOffset
        return travelDurationDays(offsetChangeSeconds: change) > 0
    }

    private static func isTraining(_ inputs: LabelInputs) -> Bool {
        guard let threshold = inputs.strainPercentile90,
              let previousStrain = inputs.previousCycle?.strain else { return false }
        return previousStrain >= threshold
    }

    private static func isLate(_ inputs: LabelInputs) -> Bool {
        guard let onset = inputs.mainSleep?.start,
              let median = inputs.medianSleepOnsetSecondsOfDay else { return false }
        let secondsOfDay = TimeInterval(
            inputs.calendar.component(.hour, from: onset) * 3600
                + inputs.calendar.component(.minute, from: onset) * 60
                + inputs.calendar.component(.second, from: onset)
        )
        // 入睡时刻跨午夜，差值要在环上取最短方向再判断是否"更晚"。
        var delta = secondsOfDay - median
        if delta < -43200 { delta += 86400 }
        if delta > 43200 { delta -= 86400 }
        return delta >= lateOnsetThreshold
    }

    private static func isWeekend(_ inputs: LabelInputs) -> Bool {
        // 周期从醒来开始，所以"周五夜"落在周五这个周期里。
        let weekday = inputs.calendar.component(.weekday, from: inputs.cycle.start)
        // Gregorian: 1 = 周日, 6 = 周五, 7 = 周六
        return weekday == 6 || weekday == 7
    }
}
