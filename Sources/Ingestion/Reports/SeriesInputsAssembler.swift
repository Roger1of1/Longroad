import AgeEngine
import Foundation
import Insights
import ModelEngine
import Storage
import VitalsCore

/// 从库里的记录组装 `Insights.SeriesInputs`（计划 Task 23）。纯函数：`InsightsService.series`（AppCore）读库后交给它，`lr-inspect` 第 12 节
/// 拿拷下来的库与本机重放的输出交给它——两处同一口径。放在 Ingestion：它要 `FeatureRowBuilder` 与主睡眠配对，`InspectCore` 又不依赖 AppCore。
///
/// - 行从库里**全部**周期建（下标与引擎的绝对下标一致，事后改标按下标并进去），标签取每个周期最后一条 `engineRun` 的输出
///   （`InsightsNightRows.rows`，与报告的夜数、行为日同一条规则）；只留夜锚点日落在 [窗起点 − `SeriesInputs.leadInDays`, 窗终点] 的夜。
/// - Apple 的白天按起床日（日聚合窗起点所在的当地日，周期自己的时区）；跨了多个白天的旧口径窗的步数按缺失（与 `FeatureRowBuilder` 同）。
///   高温日按引擎同一规则标（T18）；步当量（T7）这里还没接（`activityEquivalents` 恒 nil）。
/// - 周 SRI：每个周日（ISO 周末）按 `SleepRegularityIndex.weekly`（覆盖感知的口径，T6）；身体年龄：每个年龄周最后一次结算的
///   显示 Δ 与区间（校准中没有）；the weeks of an older formula are left out, and the series says where the present one begins
///   (`BodyAgeWeeks`).
/// - 标注：换 WHOOP 的日、公共假日（假日表里落在工作日的休息日）、报告带修订的日。身体不适（T15）、周期建模暂停（R-P7-G1）、实验定案日
///   这里还没接，空着。
public enum SeriesInputsAssembler {

    public static func inputs(
        days: ClosedRange<LocalDay>, cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord],
        appleDailies: [AppleDailyRecord], settlements: [DailySettlementSnapshot], outputs: [CycleID: DailyEngineOutput],
        relabels: [Int: ContextLabel], reports: [DailyReport], hardwareChanges: [Date], holidays: HolidayCalendar,
        baselineOptions: BaselineOptions, vo2SampleSD: Double
    ) -> SeriesInputs {
        let sorted = FeatureRowBuilder.sortedByStart(cycles)
        let cycleByID = Dictionary(sorted.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        let offset = sorted.last?.timezoneOffset ?? 0
        let calendar = Calendar.deterministic(offset: offset)
        let mainSleeps = MainSleepIndex(sleeps: sleeps)
        let dailies = Dictionary(appleDailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        let rows = InsightsNightRows.rows(
            cycles: sorted, mainSleeps: mainSleeps, recoveries: recoveries, appleDailies: dailies, outputs: outputs,
            relabels: relabels, hardwareChanges: hardwareChanges
        )
        // 阶段 7 车道 I T35：库里最新的周期是 Apple 合成的（`aw-`）→ 只戴 Apple Watch。
        let nightSource: NightSource = sorted.last.map { AppleNightRecord.isAppleNight($0.cycleID) } == true ? .appleWatch : .whoop
        let firstNight = days.lowerBound.adding(days: -SeriesInputs.leadInDays)
        var nights: [SeriesInputs.Night] = []
        for (index, row) in rows.enumerated() {
            let day = DailyReportBuilder.day(of: row)
            guard day >= firstNight, day <= days.upperBound else { continue }
            let mainSleep = cycleByID[row.cycleID].flatMap { mainSleeps.mainSleep(for: $0, recovery: recoveries[$0.cycleID]) }
            // Apple 夜没有 WHOOP 的睡眠需求：睡眠时长带的「需求」用个人近 28 夜 TST 中位（与动作 C 同一口径，车道 I T35）。
            let personalNeed = AppleNightRecord.isAppleNight(row.cycleID) ? PersonalSleepNeed.seconds(rows: rows, at: index) : nil
            nights.append(SeriesInputs.Night(
                day: day, row: row, output: outputs[row.cycleID],
                sleepNeedHours: row.sleepOnset == nil ? nil : (mainSleep?.sleepNeeded ?? personalNeed).map { $0 / 3_600 },
                bedtimeMinute: row.sleepOnset.map { minuteOfDay($0, offset: row.timezoneOffset) }
            ))
        }

        let appleFloor = days.lowerBound.adding(days: -(InsightsConstants.Series.vo2RollingDays + 1))
        var appleDays: [SeriesInputs.AppleDay] = []
        var vo2: [SeriesInputs.Sample] = []
        var recovery: [SeriesInputs.Sample] = []
        for daily in appleDailies.sorted(by: { $0.windowStart < $1.windowStart }) {
            let dayOffset = cycleByID[daily.cycleID]?.timezoneOffset ?? offset
            let day = LocalDay(date: daily.windowStart, calendar: Calendar.deterministic(offset: dayOffset))
            guard day >= appleFloor, day <= days.upperBound else { continue }
            let singleDay = daily.coversSingleWakingDay
            appleDays.append(SeriesInputs.AppleDay(
                day: day, steps: singleDay ? daily.steps : nil, activityEquivalents: nil, walkingSpeed: daily.walkingSpeed,
                walkingHeartRate: daily.walkingHeartRateAverage, zeroStepHeartRate: daily.zeroStepHeartRate,
                // 阶段 7 Task 18：与引擎同一条高温日规则（窗内锻炼气温 ≥ 30 °C 的步行心率不入滤波），图表标「高温剔除」。
                isHot: daily.isHot(threshold: EngineParameters.Cardio.heatExclusionCelsius)
            ))
            if let value = daily.vo2Max { vo2.append(SeriesInputs.Sample(day: day, value: value)) }
            if let value = daily.heartRateRecovery { recovery.append(SeriesInputs.Sample(day: day, value: value)) }
        }

        let bodyAge = weeklyBodyAge(days: days, settlements: settlements, cycles: cycleByID, offset: offset)
        let olderFormulaDays = BodyAgeWeeks.leftOut(settlements).map { settledDay($0, cycles: cycleByID, offset: offset) }
        return SeriesInputs(
            nights: nights, appleDays: appleDays, vo2Samples: vo2, heartRateRecoverySamples: recovery,
            sleepRegularity: weeklySRI(days: days, sleeps: sleeps, offset: offset),
            bodyAge: bodyAge,
            bodyAgeFormulaStart: BodyAgeWeeks.formulaStart(charted: bodyAge.map(\.day), leftOut: olderFormulaDays, days: days),
            baselineOptions: baselineOptions, vo2SampleSD: vo2SampleSD,
            whoopDeviceChanges: hardwareChanges.map { LocalDay(date: $0, calendar: calendar) }.sorted(),
            holidays: holidayDays(days: days, calendar: holidays),
            revisionDays: Set(reports.filter { $0.revision != nil }.map(\.day)),
            appleDataAvailable: !appleDailies.isEmpty,
            nightSource: nightSource
        )
    }

    // MARK: - 私有

    /// 周 SRI：窗起点前 8 周到窗终点里每个周日。
    static func weeklySRI(days: ClosedRange<LocalDay>, sleeps: [SleepRecord], offset: TimeInterval) -> [SeriesInputs.Weekly] {
        let calendar = Calendar.deterministic(offset: offset)
        let start = days.lowerBound.adding(days: -7 * InsightsConstants.Series.sriBandWeeks)
        var result: [SeriesInputs.Weekly] = []
        var day = start
        while day <= days.upperBound {
            if weekday(day) == 1, let value = SleepRegularityIndex.weekly(
                sleeps: sleeps, weekEnding: noon(of: day, offset: offset), calendar: calendar
            ) {
                result.append(SeriesInputs.Weekly(day: day, value: value))
            }
            day = day.adding(days: 1)
        }
        return result
    }

    /// 身体年龄：每个年龄周最后一次结算（校准中、没有显示 Δ 的不算；nor the weeks of an older formula, `BodyAgeWeeks`）；日 = 那次结算的当地日。
    static func weeklyBodyAge(
        days: ClosedRange<LocalDay>, settlements: [DailySettlementSnapshot], cycles: [CycleID: CycleRecord], offset: TimeInterval
    ) -> [SeriesInputs.Weekly] {
        let floor = days.lowerBound.adding(days: -InsightsConstants.Series.summaryPreviousDays - InsightsConstants.Series.summaryLatestDays)
        return BodyAgeWeeks.charted(settlements).compactMap { settlement -> SeriesInputs.Weekly? in
            guard let delta = settlement.ageDisplayDelta else { return nil }
            let day = settledDay(settlement, cycles: cycles, offset: offset)
            guard day >= floor, day <= days.upperBound else { return nil }
            let lower = min(settlement.baselineAgeLower, settlement.baselineAgeUpper)
            let upper = max(settlement.baselineAgeLower, settlement.baselineAgeUpper)
            return SeriesInputs.Weekly(day: day, value: Double(delta), interval: lower...upper)
        }
    }

    /// The local day of a settlement, in its cycle's own time zone.
    private static func settledDay(_ settlement: DailySettlementSnapshot, cycles: [CycleID: CycleRecord], offset: TimeInterval) -> LocalDay {
        let dayOffset = cycles[CycleID(settlement.cycleID)]?.timezoneOffset ?? offset
        return LocalDay(date: settlement.settledAt, calendar: Calendar.deterministic(offset: dayOffset))
    }

    /// 公共假日：假日表里是休息日、又不是周六日的日。
    static func holidayDays(days: ClosedRange<LocalDay>, calendar: HolidayCalendar) -> Set<LocalDay> {
        var result: Set<LocalDay> = []
        var day = days.lowerBound
        while day <= days.upperBound {
            let weekday = weekday(day)
            let kind = calendar.dayKind(year: day.year, month: day.month, day: day.day, weekday: weekday).kind
            if kind == .restDay, !HolidayCalendar.restWeekdays.contains(weekday) { result.insert(day) }
            day = day.adding(days: 1)
        }
        return result
    }

    /// 公历星期（1 = 周日 … 7 = 周六）：1970-01-01 是周四。
    static func weekday(_ day: LocalDay) -> Int {
        ((day.dayNumber + 4) % 7 + 7) % 7 + 1
    }

    /// 当地日的正午（固定偏移）。
    static func noon(of day: LocalDay, offset: TimeInterval) -> Date {
        Date(timeIntervalSince1970: TimeInterval(day.dayNumber) * 86_400 - offset + 12 * 3_600)
    }

    /// 当地钟面分钟 [0, 1440)（固定偏移，没有夏令时）。
    static func minuteOfDay(_ date: Date, offset: TimeInterval) -> Double {
        let seconds = (date.timeIntervalSince1970 + offset).truncatingRemainder(dividingBy: 86_400)
        return (seconds < 0 ? seconds + 86_400 : seconds) / 60
    }
}

extension DailySettlementSnapshot: BodyAgeSettled {}
