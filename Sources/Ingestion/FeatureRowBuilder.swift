import Foundation
import ModelEngine
import VitalsCore

/// 把存储里的原始 WHOOP / Apple 记录组装成引擎的输入行——规格 11.2「Feature Store → ModelEngine」的接缝。
///
/// 只做三件事：按周期开始时刻排序；按 Task 0 的 `DayBoundary.mainSleep` 规则配主睡眠（批量版 `MainSleepIndex`，
/// 逐项相等）；在相邻周期之间的空洞里
/// 插占位行让下标连续（阶段 2 计划全局约束「时间用周期序号」；Task 14 风险闸的调用约定：行从库里第 0 个周期起、
/// 下标连续、一直到目标周期，`advance` 的 `t` 是绝对下标）。字段落位与量纲换算在 `FeatureRow.init(cycle:…)`。
/// 标签由调用方传入（`ContextLabelSequencer`），本类型不判定标签。
///
/// 工作日（阶段 4 Task 3）：每一行（含占位行）的 `isWorkday` = 行自己的夜锚点日 D（`FeatureRow.nightAnchorDate`，行自己时区的
/// `Calendar.deterministic`）在 `holidays` 下是否工作日（`HolidayCalendar.dayKind`）。缺省 `.weekdayOnly`：D 为周一至周五，
/// 与 `isWorkday == nil` 的旧规则逐日相同。
///
/// 硬件更换（阶段 4 Task 4，规格 5.7）：`hardwareChanges`（设置里登记的 WHOOP 更换时刻，`ProfileSettings.whoopHardwareChanges`）里
/// 每个时刻标记 `cycleStart ≥ 该时刻` 的第一行（含占位行）为 `FeatureRow.hardwareChanged`；那一行若是第 0 行则不标（库里没有旧设备
/// 的夜，没有要适应的阶跃；标了只会在冷启动里白白放宽 14 天过程噪声）。时刻晚于最后一行的开始时暂不标，等那一行进库。
/// 行按开始时刻升序、追加新周期不改变已有行的位置，所以同一时刻在全量重放与逐日推进里标在同一行（「增量 = 全量」）。
public enum FeatureRowBuilder {

    /// 相邻周期开始时刻相差超过此值视为中间缺了周期。
    // 裁定值，规格未给：周期名义 24 小时，晚睡早起的伸缩通常在 ±6 小时内；36 小时 = 1.5 个名义周期，
    // 超过它说明至少整整一夜没有记录。规格 4.4 缺失不插值，但引擎要求下标连续，所以插占位而不是插值。（2026-09-18）
    public static let missingCycleGapThreshold: TimeInterval = 36 * 3600
    /// 占位行之间的名义间隔（一个周期 ≈ 一天）。
    public static let nominalCycleLength: TimeInterval = 24 * 3600
    /// 占位行 cycleID 的前缀，后面跟前一周期时区下的本地日历日（`missing-2026-09-03`）。
    public static let missingCycleIDPrefix = "missing-"

    /// 行的顺序 = 周期时间顺序 = 引擎的「第 t 天」。
    /// - `recoveries` / `appleDailies` / `labels` 都按 `cycleID` 键控，没有的周期对应字段为 nil / 空集。
    /// - 白天字段只代表一个清醒日（2026-09-24）：日聚合的窗长超过 `DayBoundary.maximumDaytimeLength`（旧口径落库的多日窗）时，
    ///   步数与站立按缺失（`AppleDailyRecord.coversSingleWakingDay`）。
    /// - 占位行**不**承接被截掉的白天（没戴 WHOOP 的夜之后那一天）：它没有主睡眠，窗口起点无从锚定，只能编一个；
    ///   它的周期号由前一周期推出，WHOOP 之后补上那一夜时会消失，按它落库的日聚合会成孤儿；规格 4.4 缺失不插值。
    ///   代价是每个没戴的夜丢一个白天的步数（行为层、微生命都是多日平均，按缺失处理）。
    /// - 缺主睡眠或缺 recovery 的周期仍出一行（字段 nil）。
    /// - 相邻周期开始时刻相差 > `missingCycleGapThreshold` 时，从前一周期开始每隔 `nominalCycleLength`
    ///   插一条 `FeatureRow.missing`，直到与下一周期的距离 ≤ 阈值；占位行沿用前一周期的时区（风险闸约定）。
    /// - 只戴 Apple Watch 的周期（`aw-`，车道 I T33b，裁定 R-P7-I24）：`appleLoad.feedsStrainSlot` 时把日聚合的白天负荷（活动能量）
    ///   填进 strain 槽，规则同 WHOOP 的 strain（周期已打分、已结束）与步数（窗只含一个白天）；WHOOP 周期不动。缺省生产设置。
    public static func rows(
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [CycleID: AppleDailyRecord],
        labels: [CycleID: Set<ContextLabel>],
        holidays: HolidayCalendar = .weekdayOnly,
        hardwareChanges: [Date] = [],
        appleLoad: AppleLoadUse = EngineParameters.Covariates.appleLoadProduction
    ) -> [FeatureRow] {
        rows(
            cycles: cycles, mainSleeps: MainSleepIndex(sleeps: sleeps), recoveries: recoveries,
            appleDailies: appleDailies, labels: labels, holidays: holidays, hardwareChanges: hardwareChanges,
            appleLoad: appleLoad
        )
    }

    /// 同上，主睡眠用调用方建好的索引配（`EngineService` 一次运行里建行、配对检查、标签序列器共用一份）。
    /// 与传 `sleeps:` 的版本逐位相同（`MainSleepIndex` 与 `DayBoundary.mainSleep` 逐项相等）。
    public static func rows(
        cycles: [CycleRecord],
        mainSleeps: MainSleepIndex,
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [CycleID: AppleDailyRecord],
        labels: [CycleID: Set<ContextLabel>],
        holidays: HolidayCalendar = .weekdayOnly,
        hardwareChanges: [Date] = [],
        appleLoad: AppleLoadUse = EngineParameters.Covariates.appleLoadProduction
    ) -> [FeatureRow] {
        let sorted = sortedByStart(cycles)
        var rows: [FeatureRow] = []
        rows.reserveCapacity(sorted.count)
        var previous: CycleRecord?
        // 阶段 7 Task 13：上一行的白天零步心率（上一行是占位行时 nil）。
        var previousZeroStep: Double?
        var calendars = DeterministicCalendarCache()

        for cycle in sorted {
            if let previous {
                var cursor = previous.start
                while cycle.start.timeIntervalSince(cursor) > missingCycleGapThreshold {
                    cursor = cursor.addingTimeInterval(nominalCycleLength)
                    let calendar = calendars.calendar(offset: previous.timezoneOffset)
                    let placeholder = FeatureRow.missing(
                        cycleID: missingCycleID(at: cursor, calendar: calendar),
                        cycleStart: cursor,
                        timezoneOffset: previous.timezoneOffset
                    )
                    rows.append(placeholder.withWorkday(isWorkday(placeholder, holidays: holidays, calendar: calendar)))
                    previousZeroStep = nil
                }
            }
            let recovery = recoveries[cycle.cycleID]
            let mainSleep = mainSleeps.mainSleep(for: cycle, recovery: recovery)
            let daily = appleDailies[cycle.cycleID]
            // 一行的白天字段只代表一个清醒日：跨了多个白天的旧口径窗，按窗累加的量（步数、站立）按缺失；
            // 均值（步速）与窗起点那天的 VO2 max 估计照用。
            let singleDay = daily?.coversSingleWakingDay == true ? daily : nil
            // 阶段 7 Task 18：步行平均心率与心率恢复同 VO2 max 的配对（均值，旧口径的长窗照用）；高温日（窗内锻炼气温 ≥ 30 °C）的步行心率
            // 不入滤波（置 nil，图表按同一份日聚合标「高温剔除」）。
            let hot = daily?.isHot(threshold: EngineParameters.Cardio.heatExclusionCelsius) == true
            let built = FeatureRow(
                cycle: cycle, mainSleep: mainSleep, recovery: recovery,
                steps: singleDay?.steps, walkingSpeed: daily?.walkingSpeed,
                vo2Max: daily?.vo2Max, standHours: singleDay?.standHours,
                labels: labels[cycle.cycleID] ?? [],
                walkingHeartRate: hot ? nil : daily?.walkingHeartRateAverage,
                heartRateRecovery: daily?.heartRateRecovery
            )
            // 车道 I T33b：只戴 Apple Watch 的周期没有 WHOOP strain，按设置把白天负荷填进 strain 槽（与 WHOOP strain 同一条
            // 「已打分、已结束」规则，R-1-13；窗只含一个白天，同步数）。
            let row = appleLoad.feedsStrainSlot && AppleNightRecord.isAppleNight(cycle.cycleID)
                ? built.withStrain((cycle.scoreState.hasScore && !cycle.isOpen) ? singleDay?.daytimeLoad : nil)
                : built
            let calendar = calendars.calendar(offset: cycle.timezoneOffset)
            let paired = previousZeroStep == nil ? row : row.withPrecedingDaytimeZeroStepHR(previousZeroStep)
            rows.append(paired.withWorkday(isWorkday(paired, holidays: holidays, calendar: calendar)))
            previousZeroStep = singleDay?.zeroStepHeartRate
            previous = cycle
        }
        return markingHardwareChanges(rows, at: hardwareChanges)
    }

    /// 类型注释「硬件更换」：每个时刻标记开始时刻不早于它的第一行；第 0 行不标，同一行只标一次。没有时刻时原样返回。
    static func markingHardwareChanges(_ rows: [FeatureRow], at changes: [Date]) -> [FeatureRow] {
        guard !changes.isEmpty else { return rows }
        var marked = rows
        for change in changes {
            guard let index = rows.firstIndex(where: { $0.cycleStart >= change }), index > 0 else { continue }
            marked[index] = marked[index].withHardwareChanged(true)
        }
        return marked
    }

    /// 规格 5.1 工作日二值项的来源：行的夜锚点日（R-1-13，只在 `nightAnchorDate` 一处算）在假日表下是否工作日。
    /// `calendar` 必须是 `Calendar.deterministic(offset: row.timezoneOffset)`。
    static func isWorkday(_ row: FeatureRow, holidays: HolidayCalendar, calendar: Calendar) -> Bool {
        holidays.dayKind(of: row.nightAnchorDate(calendar: calendar), calendar: calendar).kind == .workday
    }

    /// 按 `start` 升序；`start` 相同（不该发生）按 `cycleID` 字典序，保证与输入顺序无关。
    public static func sortedByStart(_ cycles: [CycleRecord]) -> [CycleRecord] {
        cycles.sorted { ($0.start, $0.cycleID.rawValue) < ($1.start, $1.cycleID.rawValue) }
    }

    /// `missing-yyyy-MM-dd`，日期取 `start` 在 `timezoneOffset` 下的本地日历日（`Calendar.deterministic`，与引擎同一套日历）。
    public static func missingCycleID(at start: Date, timezoneOffset: TimeInterval) -> CycleID {
        missingCycleID(at: start, calendar: Calendar.deterministic(offset: timezoneOffset))
    }

    /// 同上，`calendar` 由调用方给（必须是 `Calendar.deterministic(offset: timezoneOffset)`；`rows` 按偏移记忆一份）。
    static func missingCycleID(at start: Date, calendar: Calendar) -> CycleID {
        let components = calendar.dateComponents([.year, .month, .day], from: start)
        let year = padded(components.year ?? 0, width: 4)
        let month = padded(components.month ?? 0, width: 2)
        let day = padded(components.day ?? 0, width: 2)
        return CycleID("\(missingCycleIDPrefix)\(year)-\(month)-\(day)")
    }

    /// recovery 指向的睡眠不是配到的主睡眠的那些周期（承接清单第四节第 1 条）。
    /// `FeatureRow.init(cycle:…)` 对这种行把六个睡眠字段置 nil；degraded 事件由 `EngineService` 只对新处理的行记（R-17-4）。
    /// 没有 recovery、或配不到主睡眠的周期不算不一致。结果按周期开始时刻升序。
    public static func pairingMismatches(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord]
    ) -> [SleepPairingMismatch] {
        pairingMismatches(cycles: cycles, mainSleeps: MainSleepIndex(sleeps: sleeps), recoveries: recoveries)
    }

    /// 同上，主睡眠用调用方建好的索引配。
    public static func pairingMismatches(
        cycles: [CycleRecord], mainSleeps: MainSleepIndex, recoveries: [CycleID: RecoveryRecord]
    ) -> [SleepPairingMismatch] {
        sortedByStart(cycles).compactMap { cycle in
            guard let recovery = recoveries[cycle.cycleID],
                  let mainSleep = mainSleeps.mainSleep(for: cycle, recovery: recovery),
                  recovery.sleepID != mainSleep.sleepID else { return nil }
            return SleepPairingMismatch(
                cycleID: cycle.cycleID, recoverySleepID: recovery.sleepID, mainSleepID: mainSleep.sleepID
            )
        }
    }

    private static func padded(_ value: Int, width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }
}

/// 一个周期的 recovery 与主睡眠配对不一致的记录。
public struct SleepPairingMismatch: Sendable, Equatable {
    public let cycleID: CycleID
    public let recoverySleepID: SleepID
    public let mainSleepID: SleepID

    public init(cycleID: CycleID, recoverySleepID: SleepID, mainSleepID: SleepID) {
        self.cycleID = cycleID
        self.recoverySleepID = recoverySleepID
        self.mainSleepID = mainSleepID
    }
}
