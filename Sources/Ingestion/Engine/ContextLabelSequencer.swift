import Foundation
import ModelEngine
import VitalsCore

/// 把 `ContextLabeler`（规格 5.2，纯判定）按周期序列跑一遍，为每个真实周期准备它需要的统计量。
///
/// 统计量全部按**行下标**取，不按日历日（阶段 2 计划全局约束「时间用周期序号」）：
/// - TRAINING 的 P90：`rows[t−60..<t]` 里非 nil 的 strain，最少 14 个（R-17-3；窗与门槛与 Task 5 的 z 化同源）。
///   当夜看 `rows[t−1].strain`（`previousCycle`），次夜看 `rows[t−2].strain`（`strainTwoCyclesAgo`）。
/// - LATE 的 28 日中位入睡：`rows[t−28..<t]` 里有入睡时刻的行，最少 14 夜（R-5-2 同门槛），环形中位数复用
///   `CovariateBuilder.medianSleepOnsetSecondsOfDay`。
/// - TRAVEL 的余量：逐行递减；占位行没有标签但同样消耗一天。偏移差对着**最近的真实周期**算，
///   所以跨过缺失周期到达也能识别；`previousCycle` 只在 rows[t−1] 是真实周期时传入。倒计时是 `TravelCountdown`，
///   实验周分析判占位行是否在旅行里（`PlaceholderTravel`，裁定 R4-C-4）用同一份。
/// - 日历：`Calendar.deterministic(offset: cycle.timezoneOffset)`，LATE / WEEKEND 按周期自身时区判
///   （承接清单第四节第 3 条；WEEKEND 的锚点是 `ContextLabeler` 里的 cycleStart − 12h，R-1-13）。
///   按偏移记忆，一次调用里同一偏移只建一份。
/// - 主睡眠：`DayBoundary.mainSleep` 的规则，批量版 `MainSleepIndex`（逐项相等）。
///
/// - WEEKEND（阶段 4 Task 3）：`holidays` 下这一夜锚点日 D（`FeatureRow.nightAnchorDate`）的次日 D + 1 是否休息日，作为
///   `LabelInputs.nextDayIsRestDay` 交给 `ContextLabeler`（WEEKEND ⇔ D + 1 休息）。缺省 `.weekdayOnly`：D + 1 ∈ {周六, 周日}
///   ⇔ D ∈ {周五, 周六}，与 2.3.0 逐日相同。区域是居住地，旅行不换表。
/// - LUTEAL（阶段 3 Task 2）：传入 `anchor` 时，`anchor.isLuteal(at:)` 对这一夜的日历锚点（`FeatureRow.nightAnchorDate`，
///   R-1-13 规则 4：月经相位是夜间特征）为真就加 `.luteal`。锚点只给女性且有经期记录的用户构造，序列器不看档案。
///   阶段 7 Task 12（R-P7-17）：传入 `cycle`（锚定相位规则）时改由 `cycle.phase(atNight:)` 判——黄体窗 = 预测下次前 13 夜与超期第 1–7 天，
///   未知与门控的夜不打；`cycle` 非 nil 时 `anchor` 不看。
///
/// - CLOCK_SHIFT（阶段 7 Task 15）：`clockShift` 为 true 时按 `ClockShiftCountdown` 打（偏移差恰为 ±1 小时起 3 夜，与 TRAVEL 互斥）。
/// - FEELING_UNWELL（阶段 7 Task 15）：`unwellTags` 覆盖这一夜的锚点日（`UserStateTag.covers`，进行中的标签按 `today` 与 14 天收）时加。
/// - ALTITUDE 不在这里：它要在贴好其它标签的行上算基线，见 `AltitudeDetector`。
///
/// 占位行（`FeatureRow.missing`）在返回值里没有键。
public enum ContextLabelSequencer {

    /// 规格 5.2：前一日 Strain ≥ 个人 90 分位。
    public static let strainPercentile: Double = 0.9
    /// P90 的回看窗，周期数。R-17-3「P90 用 60 个周期」= 规格 5.3 的 60 日 z 化窗。
    public static let strainPercentileWindowCycles: Int = EngineParameters.Covariates.zScoreWindowCycles
    /// P90 最少样本数。R-17-3「最少 14 个样本」= Task 5 的 `zScoreMinimumCount`。
    public static let strainPercentileMinimumCount: Int = EngineParameters.Covariates.zScoreMinimumCount
    /// 中位入睡的回看窗，周期数。规格 5.2「28 日中位数」。
    public static let bedtimeMedianWindowCycles: Int = EngineParameters.Covariates.bedtimeMedianWindowCycles
    /// 中位入睡最少夜数。R-5-2。
    public static let bedtimeMedianMinimumCount: Int = EngineParameters.Covariates.bedtimeMedianMinimumCount

    /// `rows` 是 `FeatureRowBuilder.rows(… labels: [:])` 的第一遍产出（下标已连续）。`anchor` 与 `cycle` 都为 nil 时不打 LUTEAL。
    public static func labels(
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        rows: [FeatureRow],
        anchor: MenstrualAnchor? = nil,
        cycle: CycleModel? = nil,
        holidays: HolidayCalendar = .weekdayOnly,
        clockShift: Bool = false,
        unwellTags: [UserStateTag] = [],
        today: Date? = nil
    ) -> [CycleID: Set<ContextLabel>] {
        labels(
            cycles: cycles, mainSleeps: MainSleepIndex(sleeps: sleeps), recoveries: recoveries,
            rows: rows, anchor: anchor, cycle: cycle, holidays: holidays, clockShift: clockShift, unwellTags: unwellTags, today: today
        )
    }

    /// 同上，主睡眠用调用方建好的索引配（`EngineService` 与建行共用一份）。
    public static func labels(
        cycles: [CycleRecord],
        mainSleeps: MainSleepIndex,
        recoveries: [CycleID: RecoveryRecord],
        rows: [FeatureRow],
        anchor: MenstrualAnchor? = nil,
        cycle cycleModel: CycleModel? = nil,
        holidays: HolidayCalendar = .weekdayOnly,
        clockShift: Bool = false,
        unwellTags: [UserStateTag] = [],
        today: Date? = nil
    ) -> [CycleID: Set<ContextLabel>] {
        let cyclesByID = Dictionary(
            cycles.map { ($0.cycleID, $0) },
            uniquingKeysWith: { lhs, rhs in lhs.updatedAt >= rhs.updatedAt ? lhs : rhs }
        )
        var result: [CycleID: Set<ContextLabel>] = [:]
        var travel = TravelCountdown()
        var clockShifts = ClockShiftCountdown()
        // 偏移通常只有一两个取值，日历按偏移记一份（逐位相同，见 `DeterministicCalendarCache`）。
        var calendars = DeterministicCalendarCache()

        for (t, row) in rows.enumerated() {
            guard let cycle = cyclesByID[row.cycleID] else {
                // 占位行：没有观测也没有标签，但旅行余量照样过一天。
                travel.advancePlaceholderRow()
                clockShifts.advancePlaceholderRow()
                continue
            }
            let previousCycle: CycleRecord? = t >= 1 ? cyclesByID[rows[t - 1].cycleID] : nil
            let activeTravelDays = travel.advanceRealRow(timezoneOffset: cycle.timezoneOffset)
            let activeClockShiftNights = clockShifts.advanceRealRow(timezoneOffset: cycle.timezoneOffset)
            let recovery = recoveries[cycle.cycleID]
            // 行里没有入睡时刻（配不到主睡眠，或 sleepID 不一致被置 nil）时不给 LATE 任何依据，与行保持一致。
            let mainSleep = row.sleepOnset == nil
                ? nil
                : mainSleeps.mainSleep(for: cycle, recovery: recovery)

            let calendar = calendars.calendar(offset: cycle.timezoneOffset)
            let anchorDate = row.nightAnchorDate(calendar: calendar)
            let inputs = LabelInputs(
                cycle: cycle,
                previousCycle: previousCycle,
                mainSleep: mainSleep,
                strainPercentile90: strainPercentile90(rows: rows, at: t),
                strainTwoCyclesAgo: t >= 2 ? rows[t - 2].strain : nil,
                medianSleepOnsetSecondsOfDay: medianSleepOnset(rows: rows, at: t),
                activeTravelDaysRemaining: activeTravelDays,
                calendar: calendar,
                nextDayIsRestDay: isRestDay(dayAfter: anchorDate, holidays: holidays, calendar: calendar),
                activeClockShiftNightsRemaining: clockShift ? activeClockShiftNights : nil
            )
            var labels = ContextLabeler.labels(inputs)
            if let cycleModel {
                if cycleModel.phase(at: anchorDate).isLuteal {
                    labels.insert(.luteal)
                }
            } else if let anchor, anchor.isLuteal(at: anchorDate) {
                labels.insert(.luteal)
            }
            if unwellTags.contains(where: { $0.covers(anchorDate, today: today ?? .distantFuture, calendar: calendar) }) {
                labels.insert(.feelingUnwell)
            }
            result[cycle.cycleID] = labels
        }
        return result
    }

    /// 规格 5.2 WEEKEND 的依据：夜锚点日 `anchorDate`（当地零点）的次日在假日表下是否休息日。
    /// 次日取日历加一天（固定偏移日历没有夏令时，恰是 +24 h 的零点）；日历算不出时退回 +24 h。
    static func isRestDay(dayAfter anchorDate: Date, holidays: HolidayCalendar, calendar: Calendar) -> Bool {
        let nextDay = calendar.date(byAdding: .day, value: 1, to: anchorDate) ?? anchorDate.addingTimeInterval(86_400)
        return holidays.dayKind(of: nextDay, calendar: calendar).kind == .restDay
    }

    /// `rows[max(0, t−60) ..< t]` 里非 nil strain 的 90 分位；不足 14 个返回 nil。
    /// `t` 可以等于 `rows.count`（问「下一行」的阈值）。
    public static func strainPercentile90(rows: [FeatureRow], at t: Int) -> Double? {
        let upper = min(max(t, 0), rows.count)
        let lower = max(0, upper - strainPercentileWindowCycles)
        let strains = rows[lower..<upper].compactMap(\.strain)
        guard strains.count >= strainPercentileMinimumCount else { return nil }
        return DeterministicStats.percentile(strains, strainPercentile)
    }

    /// `rows[max(0, t−28) ..< t]` 里的环形中位入睡时刻（当地日内秒数）；有入睡时刻的行不足 14 个返回 nil。
    public static func medianSleepOnset(rows: [FeatureRow], at t: Int) -> TimeInterval? {
        let upper = min(max(t, 0), rows.count)
        let lower = max(0, upper - bedtimeMedianWindowCycles)
        let window = rows[lower..<upper]
        guard window.filter({ $0.sleepOnset != nil }).count >= bedtimeMedianMinimumCount else { return nil }
        return CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: window)
    }
}
