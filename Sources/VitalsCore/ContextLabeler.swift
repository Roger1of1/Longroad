import Foundation

/// 打标签所需的全部输入。调用方负责准备统计量，本类型只做判定。
public struct LabelInputs: Sendable {
    public let cycle: CycleRecord
    /// 紧挨着的前一个周期（引擎行 rows[t−1] 对应的周期）；中间缺了周期时为 nil。
    /// TRAVEL 看它的时区偏移，TRAINING 看它的 strain（= 本夜之前那个白天的劳损，规格 4.3 / R-1-1）。
    public let previousCycle: CycleRecord?
    public let mainSleep: SleepRecord?
    /// 个人 Strain 的 90 分位。样本不足时传 nil，此时不打 TRAINING。
    public let strainPercentile90: Double?
    /// 再往前一个周期（rows[t−2]）的 strain；缺周期或未打分为 nil。
    /// 规格 5.2 的 TRAINING 覆盖训练**当夜与次夜**（高强度后副交感恢复需 ≥48 小时，规格 16.16）：
    /// 当夜看 `previousCycle.strain`，次夜看这一项。阶段 2 计划 R-17-3。
    public let strainTwoCyclesAgo: Double?
    /// 28 日中位入睡时刻，表示为"当地日内秒数"（0 到 86399）。样本不足时 nil。
    public let medianSleepOnsetSecondsOfDay: TimeInterval?
    /// 上一次旅行还剩多少天未消化。由调用方按前一日结果递减后传入。
    public let activeTravelDaysRemaining: Double
    public let calendar: Calendar
    /// 这一夜的锚点日 D（`FeatureRow.nightAnchorDate`，R-1-13）的**次日** D + 1 是否休息日（阶段 4 Task 3：
    /// `HolidayCalendar.dayKind`，Ingestion 的 `ContextLabelSequencer` 按居住地假日表算好传入）。
    /// WEEKEND ⇔ 它为 true。nil = 旧规则（D 是周五或周六），与 ModelEngine 2.3.0 逐位相同。
    public let nextDayIsRestDay: Bool?
    /// 上一次时钟拨动还剩几夜（阶段 7 Task 15 的 CLOCK_SHIFT；由序列器按前一行递减后传入）。nil = 不判 CLOCK_SHIFT（T15 之前的口径）。
    public let activeClockShiftNightsRemaining: Int?

    public init(
        cycle: CycleRecord, previousCycle: CycleRecord?, mainSleep: SleepRecord?,
        strainPercentile90: Double?, strainTwoCyclesAgo: Double? = nil,
        medianSleepOnsetSecondsOfDay: TimeInterval?,
        activeTravelDaysRemaining: Double, calendar: Calendar,
        nextDayIsRestDay: Bool? = nil, activeClockShiftNightsRemaining: Int? = nil
    ) {
        self.cycle = cycle
        self.previousCycle = previousCycle
        self.mainSleep = mainSleep
        self.strainPercentile90 = strainPercentile90
        self.strainTwoCyclesAgo = strainTwoCyclesAgo
        self.medianSleepOnsetSecondsOfDay = medianSleepOnsetSecondsOfDay
        self.activeTravelDaysRemaining = activeTravelDaysRemaining
        self.calendar = calendar
        self.nextDayIsRestDay = nextDayIsRestDay
        self.activeClockShiftNightsRemaining = activeClockShiftNightsRemaining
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
    /// CLOCK_SHIFT（阶段 7 Task 15）：时区偏移恰好变了这么多（夏令时切换）。
    public static let clockShiftOffsetChange: TimeInterval = 3600
    /// CLOCK_SHIFT 覆盖的夜数（含拨动那一夜）。
    public static let clockShiftNights = 3

    /// 这一行与前一个真实周期的偏移差是不是一次时钟拨动（恰为 ±1 小时）。
    public static func isClockShift(offsetChangeSeconds: TimeInterval) -> Bool {
        abs(offsetChangeSeconds) == clockShiftOffsetChange
    }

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
        if !result.contains(.travel), isClockShifted(inputs) { result.insert(.clockShift) }

        return result
    }

    /// CLOCK_SHIFT：还在上一次拨动的 3 夜里，或这一行与前一周期的偏移差恰为 ±1 小时。`activeClockShiftNightsRemaining` 为 nil 时不判。
    private static func isClockShifted(_ inputs: LabelInputs) -> Bool {
        guard let remaining = inputs.activeClockShiftNightsRemaining else { return false }
        if remaining > 0 { return true }
        guard let previous = inputs.previousCycle else { return false }
        return isClockShift(offsetChangeSeconds: inputs.cycle.timezoneOffset - previous.timezoneOffset)
    }

    private static func isTravelling(_ inputs: LabelInputs) -> Bool {
        if inputs.activeTravelDaysRemaining > 0 { return true }
        guard let previous = inputs.previousCycle else { return false }
        let change = inputs.cycle.timezoneOffset - previous.timezoneOffset
        return travelDurationDays(offsetChangeSeconds: change) > 0
    }

    /// 规格 5.2：训练当夜（前一周期的白天劳损）与次夜（前两周期的）都打标签。
    /// 承接清单第三节第 2 条：阶段 1 只看 `previousCycle`，漏掉了次夜。
    private static func isTraining(_ inputs: LabelInputs) -> Bool {
        guard let threshold = inputs.strainPercentile90 else { return false }
        let candidates = [inputs.previousCycle?.strain, inputs.strainTwoCyclesAgo].compactMap { $0 }
        return candidates.contains { $0 >= threshold }
    }

    /// 判定用的只是入睡时刻的**时钟时间**（时分秒），与它落在哪个日历日无关；环上取最短方向的
    /// wraparound 本身就实现了「以正午为界分夜」的锚点约定（R-1-13、R-4-7），所以这里不需要再对
    /// `onset` 做 −12 小时位移——`isWeekend` 需要位移是因为它要看**日历日/星期几**，`isLate` 只看
    /// 时钟时间，两者用的是同一个"夜"的概念，只是各自需要的粒度不同。
    ///
    /// 时钟时间 = `inputs.calendar` 时区下的时分秒（亚秒截掉）。用 `Calendar.localSecondsOfDay` 按该时区在 `onset`
    /// 那一刻的偏移做整数算术，与 `calendar.component(.hour / .minute / .second)` 三次取分量换算逐位相同
    ///（固定偏移日历见 `LocalSecondsOfDayTests` 的对拍；命名时区取的是 `onset` 那一刻含夏令时的偏移，与日历一致），
    /// 但不做三次日历分解（第二波 D 组）。
    private static func isLate(_ inputs: LabelInputs) -> Bool {
        guard let onset = inputs.mainSleep?.start,
              let median = inputs.medianSleepOnsetSecondsOfDay else { return false }
        let offset = TimeInterval(inputs.calendar.timeZone.secondsFromGMT(for: onset))
        let secondsOfDay = Calendar.localSecondsOfDay(onset, offset: offset)
        // 入睡时刻跨午夜，差值要在环上取最短方向再判断是否"更晚"。
        var delta = secondsOfDay - median
        if delta < -43200 { delta += 86400 }
        if delta > 43200 { delta -= 86400 }
        return delta >= lateOnsetThreshold
    }

    /// 规格 5.2 WEEKEND「周五、周六夜及公共假日」的可执行形式（阶段 4 Task 3）：**夜 D 打标签 ⇔ D + 1 是休息日**。
    /// `nextDayIsRestDay` 由调用方按假日表算好；nil 时走下面的旧规则（D ∈ {周五, 周六}）——只判星期时
    /// D + 1 ∈ {周六, 周日} ⇔ D ∈ {周五, 周六}，两条路逐日相同（`HolidayLabelingTests.weekdayOnlyMatchesLegacyRule`）。
    private static func isWeekend(_ inputs: LabelInputs) -> Bool {
        if let nextDayIsRestDay = inputs.nextDayIsRestDay { return nextDayIsRestDay }
        // R-1-13(2026-09-18 地基闸修正):`cycle.start` 是入睡时刻(WHOOP 模型,周期以主睡眠入睡划界，
        // 不是旧模型里的"醒来")。凌晨入睡时直接取 `cycle.start` 的当地日会把这一夜系统性错记到下一天——
        // 周六 00:30 入睡的当地日期是周日、漏打 WEEKEND；周四 00:30 入睡的当地日期是周五、误打。
        // 往回移 12 小时再取当地日，与 `FeatureRow.nightAnchorDate` / R-4-7「以正午为零点」同一约定：
        // 23:00 与次日 00:30 入睡都归到同一个"夜"。
        let anchor = inputs.cycle.start.addingTimeInterval(-12 * 3600)
        let weekday = inputs.calendar.component(.weekday, from: anchor)
        // Gregorian: 1 = 周日, 6 = 周五, 7 = 周六
        return weekday == 6 || weekday == 7
    }
}
