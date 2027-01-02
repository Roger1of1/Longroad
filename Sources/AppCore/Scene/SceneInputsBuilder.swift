import AgeEngine
import Foundation
import Insights
import ModelEngine
import SceneEngine
import Storage
import VitalsCore

/// 把结算行、睡眠记录与 HealthKit 读数拼成 SceneEngine 的输入（规格 10.1 / 10.3 / 10.6）。纯函数，时刻由调用方传入。
public enum SceneInputsBuilder {

    // MARK: - 事实位

    /// 结算 → `SettlementFacts`。`isScored` = 非临时结算（结算行只在 SCORED 或过截止转临时时写入，Task 11）；
    /// `isTravel` = 标签含 TRAVEL；`ageHalfWidth` = Δ 区间半宽（`baselineAgeLower/Upper` 是 Δ 的区间，Task 11）。
    /// 非 `.current` 的新鲜度改写事实位：未 SCORED（→ 坡面虚线、Steady），必要时无睡眠记录（→ 天空空白、睡眠项按睡够）。
    /// 年龄行：结算存的是冻结的存储形，这里按 `language` 渲染成显示的那一行（`AgeLine.display`，阶段 5 copy-en，裁定 R-P5-A6）。
    /// `bodyAgeOptOut`（阶段 7 Task 7，`AppPreferences.bodyAgeOptOut`）：年龄行空、事实位带上关闭（场景锁体型、不画年龄的线稿）；
    /// 结算里的年龄照旧（后台照算，关了再开历史都在）。
    /// `figureAge` (SceneEngine 3.12.0, the daily age's phase 2): the level of the settlement's cycle's `figureAgeShadow` record
    /// (`SceneService` reads it, while the settled night is last night, `LastNight`; never recomputed for display). It reaches the facts
    /// only while the settlement is current: a pending or stale picture keeps the reference figure, as its slope keeps the steady line.
    /// `figureAgeCause` (SceneEngine 3.15.0) is the same record's reason and goes with it. `lastFigureAge` (SceneEngine 3.16.0) is who he was
    /// last, whatever the freshness: it stands only while no `figureAge` reaches the facts.
    public static func facts(
        settlement: DailySettlementSnapshot, freshness: SettlementFreshness, language: CopyLanguage, bodyAgeOptOut: Bool = false,
        figureAge: FigureAgeLevel? = nil, figureAgeCause: FigureAgeCause? = nil, lastFigureAge: FigureAgeLevel? = nil
    ) -> SettlementFacts {
        let isScored: Bool
        let isProvisional: Bool
        let hasSleepRecord: Bool
        switch freshness {
        case .current:
            isScored = !settlement.isProvisional
            isProvisional = settlement.isProvisional
            hasSleepRecord = settlement.hasSleepRecord
        case .pendingNewerCycle(let hasSleep):
            isScored = false
            isProvisional = true
            hasSleepRecord = hasSleep
        case .stale:
            isScored = false
            isProvisional = true
            hasSleepRecord = false
        }
        return SettlementFacts(
            statusTier: StatusTier(rawValue: settlement.statusTier),
            isProvisional: isProvisional,
            isScored: isScored,
            hasSleepRecord: hasSleepRecord,
            watchWornYesterday: settlement.watchWornYesterday,
            isAgeCalibrating: settlement.ageIsCalibrating,
            ageDisplayDelta: settlement.ageDisplayDelta,
            ageHalfWidth: max(0, (settlement.baselineAgeUpper - settlement.baselineAgeLower) / 2),
            ageLine: bodyAgeOptOut ? "" : AgeLine.display(storedText: settlement.ageLine, language: language),
            isTravel: settlement.contextLabels.contains(ContextLabel.travel.rawValue),
            bodyAgeOptOut: bodyAgeOptOut,
            figureAge: freshness == .current ? figureAge : nil,
            figureAgeCause: freshness == .current ? figureAgeCause : nil,
            lastFigureAge: lastFigureAge
        )
    }

    /// 结算 + 这行结算自己的报告 → `SettlementFacts`（阶段 7 Task 19，裁定 R-P7-3：画面与详情读同一份）。有报告时档位与线稿态都按报告取：
    /// - `statusTier` = 报告的显示档（haze 全时 nil → 坡面虚线、Steady）；
    /// - 线稿态的事实位由报告的 haze 原因推出（`HazeResolver` 的逆映射）：等打分 → 临时；等打分或打不了分 → 未 SCORED；睡眠记录缺失；
    ///   出行不评估；佩戴不足或 HealthKit 读不到 → 手表未戴足；身体年龄校准中。带未建立、7 日窗太薄没有对应的事实位，它们靠显示档为 nil
    ///   画虚线坡。于是 `SceneComposer` 的线稿态恰是报告 haze 的映射（`ReportSceneConsistencyTests` 钉住）。Since SceneEngine 3.10.0
    ///   the mapping also reads whether any step sample is in today: the figure is sketched only when there is no sleep record, no
    ///   score and no steps, and the wear reasons no longer change the picture (they stay in the report's haze for the details).
    /// - 年龄行、Δ 区间、显示整数仍取结算（报告不存文字）；非 `.current` 的新鲜度照旧改写事实位（过期、待打分是读报告时才知道的）；
    ///   `bodyAgeOptOut` 与 `facts(settlement:freshness:language:bodyAgeOptOut:)` 同一处理（年龄行空、事实位带上关闭）。
    /// 没有报告（旧周期、报告核心没建成或还没落）→ 与 `facts(settlement:freshness:language:bodyAgeOptOut:)` 相同：两边都是结算写的那一档。
    public static func facts(
        settlement: DailySettlementSnapshot, report: DailyReport?, freshness: SettlementFreshness, language: CopyLanguage,
        bodyAgeOptOut: Bool = false, figureAge: FigureAgeLevel? = nil, figureAgeCause: FigureAgeCause? = nil,
        lastFigureAge: FigureAgeLevel? = nil
    ) -> SettlementFacts {
        guard let report else {
            return facts(
                settlement: settlement, freshness: freshness, language: language, bodyAgeOptOut: bodyAgeOptOut, figureAge: figureAge,
                figureAgeCause: figureAgeCause, lastFigureAge: lastFigureAge
            )
        }
        let reasons = Set(report.haze.reasons)
        var isProvisional = reasons.contains(.awaitingScore)
        var isScored = reasons.isDisjoint(with: [.awaitingScore, .unscorable])
        var hasSleepRecord = !reasons.contains(.noSleepRecord)
        switch freshness {
        case .current:
            break
        case .pendingNewerCycle(let hasSleep):
            isScored = false
            isProvisional = true
            hasSleepRecord = hasSleep
        case .stale:
            isScored = false
            isProvisional = true
            hasSleepRecord = false
        }
        return SettlementFacts(
            statusTier: report.displayTier,
            isProvisional: isProvisional,
            isScored: isScored,
            hasSleepRecord: hasSleepRecord,
            watchWornYesterday: reasons.isDisjoint(with: [.watchWearLow, .appleDataUnavailable]),
            isAgeCalibrating: reasons.contains(.bodyAgeCalibrating),
            ageDisplayDelta: settlement.ageDisplayDelta,
            ageHalfWidth: max(0, (settlement.baselineAgeUpper - settlement.baselineAgeLower) / 2),
            ageLine: bodyAgeOptOut ? "" : AgeLine.display(storedText: settlement.ageLine, language: language),
            isTravel: reasons.contains(.travelNotAssessed),
            bodyAgeOptOut: bodyAgeOptOut,
            isAcuteStrain: freshness == .current && isAcuteStrain(report),
            figureAge: freshness == .current ? figureAge : nil,
            figureAgeCause: freshness == .current ? figureAgeCause : nil,
            lastFigureAge: lastFigureAge
        )
    }

    /// An acute yellow or red day (LP4 Step C, SceneEngine 3.11.0; plan `docs/plans/2026-11-10-picture-combinations-plan.md` row R3):
    /// the report's sustained tier is Recover, which only the acute layer's yellow or a confirmed red gives (`StatusItem.tier`; band
    /// tiers are go, steady or care). Read from the current settlement's own report only; a report with no readiness (haze-full)
    /// is not a strain day. The figure's spirit is then drawn never above `SceneConstants.Scene.CurrentEnergy.strainCeiling`.
    public static func isAcuteStrain(_ report: DailyReport) -> Bool {
        report.readiness?.sustainedTier == .recover
    }

    /// 新鲜度判定：`latestCycle` 是库里 `start` 最新的周期（nil = 库里没周期）；比结算的周期新 → 今晨待打分；
    /// 结算距 `now` 超过 36 h → 陈旧。两者都成立时陈旧优先（更保守）。
    public static func freshness(
        settlement: DailySettlementSnapshot, latestCycle: CycleRecord?, sleeps: [SleepRecord], now: Date
    ) -> SettlementFreshness {
        if now.timeIntervalSince(settlement.settledAt) > AppCoreConstants.Scene.settlementStaleAfter {
            return .stale
        }
        if let latestCycle, latestCycle.cycleID.rawValue != settlement.cycleID,
           latestCycle.start > (sleeps.first { $0.sleepID.rawValue == settlement.sleepID }?.start ?? .distantPast) {
            let hasSleep = sleeps.contains { !$0.isNap && $0.start >= latestCycle.start.addingTimeInterval(-DayBoundary.onsetTolerance) && $0.end <= now }
            return .pendingNewerCycle(hasSleepRecord: hasSleep)
        }
        return .current
    }

    // MARK: - 还没有结算（阶段 7 车道 I T36）

    /// 还没有任何结算时的事实位：未 SCORED、临时（坡面虚线、Steady）、年龄校准中（体型锁）、没有档位与年龄行；
    /// 天空看库里有没有今晨的主睡眠（`hasSleepRecord`：只戴 Apple Watch 的人第一夜醒来就有，预报照算）。用形状说「今天还不知道」，
    /// 不编一个档位（规格 10.6「线稿态」）。位置照画（T36 的目的）：步数读得到就按步数走；读不到时 `stepsNow` 为 nil，`SceneComposer`
    /// 自己停在 0。Since SceneEngine 3.10.0 (9 November 2026, Roger) the figure is in color whenever this morning's main sleep or any
    /// step sample is in, and the gray sketch only when neither is (`SceneComposer.hasTodayData`; an unsettled snapshot is never scored).
    public static func unsettledFacts(hasSleepRecord: Bool, bodyAgeOptOut: Bool = false) -> SettlementFacts {
        SettlementFacts(
            statusTier: nil,
            isProvisional: true,
            isScored: false,
            hasSleepRecord: hasSleepRecord,
            watchWornYesterday: true,
            isAgeCalibrating: true,
            ageDisplayDelta: nil,
            ageHalfWidth: 0,
            ageLine: "",
            isTravel: false,
            bodyAgeOptOut: bodyAgeOptOut
        )
    }

    /// 还没有结算时画位置用的阶梯：参照档案（35 岁男、`LifeTable.fallbackRegion`）按今晨主睡眠时长建（没有睡眠按睡够，与结算阶梯同一口径）。
    /// 这是近似：阶梯的节点随年龄变，u 与本人的阶梯不完全相同（60 岁女在同样步数上可差到约 0.3，`UnsettledSceneTests`）。场景服务不持有
    /// 档案，第一份结算之后换成结算里本人的阶梯；在那之前位置只示意「今天走了多少」（年龄校准中，体型锁持平）。
    public static func referenceLadder(totalSleepTime: TimeInterval?) throws -> MicrolifeLadder {
        let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let table = try LifeTable.bundled(region: LifeTable.fallbackRegion)
        return MicrolifeLadderBuilder.ladder(profile: profile, lifeTable: table, totalSleepTime: totalSleepTime)
    }

    private static let ladderDecoder = JSONDecoder()

    /// 结算行里的阶梯 JSON（Task 11 用标准 `JSONEncoder()` 写入）。
    public static func ladder(settlement: DailySettlementSnapshot) throws -> MicrolifeLadder {
        do {
            return try ladderDecoder.decode(MicrolifeLadder.self, from: settlement.ladderPayload)
        } catch {
            throw AppCoreError.ladderUndecodable
        }
    }

    /// The ladder a settled scene draws with: the settlement's own (`ladder(settlement:)`), or the reference ladder
    /// (`referenceLadder(totalSleepTime:)`, for this morning's main sleep) when the row has none.
    ///
    /// A row has no ladder (`ladderPayload` empty, the column's default) when no age settlement wrote its age columns: a row
    /// restored from a backup written before backups carried them (29 October 2026) into a store without that cycle, or one
    /// `SettlementCoordinator` wrote without an age settlement. Throwing there would stop every scene refresh (settlement,
    /// position and session refreshes share `SceneService.loadContext`), freezing Home's picture and the widget until the row
    /// is rewritten. The reference ladder is the approximation the unsettled scene already draws (within about 0.3 of the
    /// person's own position, `UnsettledSceneTests`); the row's next settlement brings the person's ladder. A payload that is
    /// present but does not decode still throws `ladderUndecodable`: that is a fault to see, not a missing value.
    public static func ladder(settlement: DailySettlementSnapshot, totalSleepTime: TimeInterval?) throws -> MicrolifeLadder {
        if settlement.ladderPayload.isEmpty {
            return try referenceLadder(totalSleepTime: totalSleepTime)
        }
        return try ladder(settlement: settlement)
    }

    // MARK: - 预报输入

    /// `ForecastInputs`（规格 10.3）。`episodes` = 全部传入睡眠段（含小睡，引擎自己排序裁剪；35 日回看够慢性睡眠债的 14 天）；
    /// `wakeTime` = 主睡眠 end，缺失时用当天首个心率样本时刻并置 `usesSteadyStateStart`；两者都缺 → nil。
    /// `lastWorkoutIntensity`：最近一次运动的类别（`lastWorkoutIntensity(workouts:lastWorkoutEnd:)`，阶段 7 Task 26）。
    /// `travel`：跨时区之后还没走完的相位过渡，由同一份睡眠记录的各夜偏移推出（`CircadianTravel.current`，SceneEngine 3.6.0）。
    /// `issuedAt` (SceneEngine 3.8.0, LP1): the refresh or rating time. When given, nap records in `sleeps` that ended after the wake and
    /// by `issuedAt` become `daytimeSleep` (`ObservedDaytimeSleep.observed`, availability = `issuedAt`); nil or no such nap → nil, the
    /// 3.6.0 inputs. Both `SceneService` callers pass it; the nil default serves tests. `lr-inspect` does not use this builder (InspectCore
    /// does not depend on AppCore): `ForecastCalibration.dayInputs` builds its own `ForecastInputs` without `daytimeSleep`, so its W₀/τ_W
    /// sweep does not model 3.8.0 nap days.
    public static func forecastInputs(
        sleeps: [SleepRecord], mainSleep: SleepRecord?, firstHeartRateAt: Date?,
        habitualWakeSecondsOfDay: TimeInterval, lastWorkoutEnd: Date?, lastWorkoutIntensity: WorkoutIntensity? = nil,
        timezoneOffset: TimeInterval, issuedAt: Date? = nil
    ) -> ForecastInputs? {
        guard let wake = mainSleep?.end ?? firstHeartRateAt else { return nil }
        let daytimeSleep: ObservedDaytimeSleep? = issuedAt.flatMap { issued in
            ObservedDaytimeSleep.observed(sleeps: sleeps, wakeTime: wake, issuedAt: issued)
        }
        return ForecastInputs(
            episodes: sleeps.map { SleepEpisode(start: $0.start, end: $0.end) },
            wakeTime: wake,
            habitualWakeSecondsOfDay: habitualWakeSecondsOfDay,
            lastWorkoutEnd: lastWorkoutEnd,
            lastWorkoutIntensity: lastWorkoutIntensity,
            timezoneOffset: timezoneOffset,
            usesSteadyStateStart: mainSleep == nil,
            travel: CircadianTravel.current(sleeps: sleeps, wakeTime: wake),
            daytimeSleep: daytimeSleep
        )
    }

    /// 最近一次运动的类别（阶段 7 Task 26，裁定 R-P7-32、R-P7-F3）。纯函数，与 `workouts` 的顺序无关。
    ///
    /// - 没有 `lastWorkoutEnd`（没有运动）→ nil。
    /// - `workouts` = 这一天的 Apple 锻炼与 WHOOP 锻炼原始记录，按规格 4.2 合成「一次训练」（`WorkoutDeduplicator.merge`：重叠 ≥ 50%
    ///   且起始差 ≤ 10 分钟算同一次）。[开始, 结束 + `workoutClassMatchGrace`] 盖住 `lastWorkoutEnd` 的训练就是「最近一次」——
    ///   识别记下的运动结束比真实结束晚一两桶（退出宽限、整理活动）。
    /// - 这些训练里有一次长（≥ 60 分钟）或高强度（zone 4–5 ≥ 10 分钟；区间先看 Apple 的，不可用时回退同一次训练 WHOOP 的
    ///   `zone_durations`，与动作 D 同一回退）→ `longOrHard`；否则 `general`——包括没有任何记录盖住它（只被活动识别看到，
    ///   时长与区间都不可知）。WHOOP 锻炼只用来定类别，不挪 `lastWorkoutEnd`。
    public static func lastWorkoutIntensity(workouts: [WorkoutRecord], lastWorkoutEnd: Date?) -> WorkoutIntensity? {
        guard let end = lastWorkoutEnd else { return nil }
        let sorted = workouts.sorted {
            ($0.start, $0.end, $0.workoutID.rawValue) < ($1.start, $1.end, $1.workoutID.rawValue)
        }
        let sessions = WorkoutDeduplicator.merge(
            apple: sorted.filter { $0.source == .appleWatch }, whoop: sorted.filter { $0.source == .whoop }
        )
        let grace = AppCoreConstants.Scene.workoutClassMatchGrace
        let isLongOrHard = sessions.contains { session in
            guard session.start <= end, end <= session.end.addingTimeInterval(grace) else { return false }
            let high = WorkoutIntensity.highIntensitySeconds(zoneDurations: session.zoneDurations)
                ?? WorkoutIntensity.highIntensitySeconds(zoneDurations: session.whoopZoneDurations)
            return WorkoutIntensity.classify(duration: session.end.timeIntervalSince(session.start), highIntensitySeconds: high) == .longOrHard
        }
        return isLongOrHard ? .longOrHard : .general
    }

    // MARK: - 习惯起床 / 入睡（28 日中位）

    /// 习惯起床 = 近 `habitualMedianDays` 内非小睡睡眠 `end` 的当地钟点中位数（自当地 00:00 起的秒数）；没有记录 → nil。
    /// 「当地钟点」是各夜**自己的**偏移下的钟点（`sleepClock`，2026-10-08 起）：跨时区之后不会把出发地的 07:00 换算成目的地的 15:00
    /// 混进中位（之前按此刻的日历换算，落地后两周里中位停在出发地、再一下跳过来）；身体钟的落后另由 `CircadianTravel` 按标签天数过渡。
    /// 不跨时区时与按日历换算逐位相同（日历的偏移就是各夜的偏移）。`calendar` 只用来定 28 日窗。
    public static func habitualWakeSecondsOfDay(sleeps: [SleepRecord], now: Date, calendar: Calendar) -> TimeInterval? {
        let ends = recentMainSleeps(sleeps, now: now, calendar: calendar).map { sleepClock($0.end, of: $0) }
        return DeterministicStats.median(ends)
    }

    /// 习惯入睡 = 近 28 日非小睡睡眠 `start` 的当地钟点（各夜自己的偏移，同 `habitualWakeSecondsOfDay`）中位数；12:00 之前的入睡
    /// 按次日（+24 h）计再取中位、最后归回 [0, 24 h)（`AppCoreConstants.Scene.bedtimeWrapHour` 的圆周处理）。没有记录 → nil。
    public static func habitualBedtimeSecondsOfDay(sleeps: [SleepRecord], now: Date, calendar: Calendar) -> TimeInterval? {
        let wrap = TimeInterval(AppCoreConstants.Scene.bedtimeWrapHour) * 3_600
        let starts = recentMainSleeps(sleeps, now: now, calendar: calendar).map { sleep -> TimeInterval in
            let seconds = sleepClock(sleep.start, of: sleep)
            return seconds < wrap ? seconds + 86_400 : seconds
        }
        guard let value = DeterministicStats.median(starts) else { return nil }
        return value.truncatingRemainder(dividingBy: 86_400)
    }

    /// 今日（`now` 所在当地日）的习惯入睡时刻：钟点 < 12:00 视为次日凌晨。已过（now ≥ 它）也照给，调用方据此判「已过入睡前 30 分钟」。
    public static func habitualBedtime(secondsOfDay: TimeInterval, now: Date, calendar: Calendar) -> Date {
        let dayStart = calendar.startOfDay(for: now)
        let wrap = TimeInterval(AppCoreConstants.Scene.bedtimeWrapHour) * 3_600
        let offset = secondsOfDay < wrap ? secondsOfDay + 86_400 : secondsOfDay
        return dayStart.addingTimeInterval(offset)
    }

    /// The habitual bedtime of the scene day that holds `now`, which begins at 04:00 (`SceneHorizon`; 25 December 2026): between midnight and
    /// 04:00 the evening just gone, where `habitualBedtime` already gives the coming one. For his pose and for where the day is heading: he
    /// rests from half an hour before it until 04:00, and does not get up at midnight.
    public static func habitualBedtimeOfSceneDay(secondsOfDay: TimeInterval, now: Date, calendar: Calendar) -> Date {
        habitualBedtime(secondsOfDay: secondsOfDay, now: SceneHorizon.dayStart(containing: now, calendar: calendar), calendar: calendar)
    }

    /// 当地 20:00 晚间条目时刻（规格 10.6「20:00 晚间动作条目」）：`now` 所在当地日的**钟面** 20:00（按 `calendar` 的日期分量），
    /// 不是「零点 + 20 小时」——夏令时切换日两者差一小时（阶段 4b Task 16，与动作引擎的字幕时窗 `ActionSubtitle` 同一算法：
    /// 晚间动作的晚窗从当地 20:00 起，条目时刻必须与它对齐）。日历算不出时（不该发生）退回秒级算术。
    public static func eveningEntry(on now: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: now)
        let hour = SceneConstants.Scene.eveningEntryHour
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            ?? day.addingTimeInterval(TimeInterval(hour) * 3_600)
    }

    // MARK: - 日内桶的派生量

    /// stepsNow = Σ 桶步数；没有任何步数样本 → nil（HealthKit 读不到 / 无手表来源）。
    public static func stepsNow(buckets: [ActivityBucket]) -> Double? {
        let values = buckets.compactMap(\.steps)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +)
    }

    /// rate₁₂₀ = 最近 120 分钟（桶起点 ≥ now − 120 min）的步数 ÷ 120（步/分）；窗内没有步数样本 → nil。
    /// 窗长取 `SceneConstants.Scene.Projection.rateWindowMinutes`（规格 10.1「虚线投影」）。
    public static func stepRatePerMinute120(buckets: [ActivityBucket], now: Date) -> Double? {
        let minutes = SceneConstants.Scene.Projection.rateWindowMinutes
        let windowStart = now.addingTimeInterval(-(minutes * 60))
        let values = buckets.filter { $0.start >= windowStart && $0.start < now }.compactMap(\.steps)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / minutes
    }

    /// 按此刻步速推到习惯入睡的步数：steps_proj = min(阶梯步数上限, steps + rate × max(0, 剩余清醒分钟))——`PositionMapper.projection`
    /// 里的同一个式子，只是不换成位置（Field Notebook 的「By bedtime ~9,100 steps」，例外 E5）；速率、剩余分钟或步数非有限时不外推
    /// （等于 `steps`，与 `projection` 退回 `position` 同一取舍）。`PositionMapper.position(ladder:steps:)` 作用在它上面与
    /// `PositionMapper.projection` 逐位相同（`SceneTodayDetailTests` 钉住）。
    public static func projectedSteps(ladder: MicrolifeLadder, steps: Double, ratePerMinute: Double, minutesRemaining: Double) -> Double {
        guard ratePerMinute.isFinite, minutesRemaining.isFinite, steps.isFinite else { return steps }
        return Swift.min(ladder.stepCap, steps + ratePerMinute * Swift.max(0, minutesRemaining))
    }

    /// 当日天气时刻表的右端（场景刷新与 `SceneService.todayDetail(at:)` 共用）：习惯入睡在起床之后取它，否则起床 + `steadyWakeHours`。
    public static func forecastEnd(wakeTime: Date, habitualBedtime: Date?) -> Date {
        habitualBedtime.flatMap { $0 > wakeTime ? $0 : nil }
            ?? wakeTime.addingTimeInterval(SceneConstants.Forecast.steadyWakeHours * 3_600)
    }

    // MARK: - 私有

    private static func recentMainSleeps(_ sleeps: [SleepRecord], now: Date, calendar: Calendar) -> [SleepRecord] {
        let windowStart = calendar.date(byAdding: .day, value: -AppCoreConstants.Scene.habitualMedianDays, to: now) ?? now
        return sleeps.filter { !$0.isNap && $0.end >= windowStart && $0.end <= now }
    }

    static func secondsOfDay(_ date: Date, calendar: Calendar) -> TimeInterval {
        date.timeIntervalSince(calendar.startOfDay(for: date))
    }

    /// 睡眠记录里的时刻在那一夜自己的当地钟点（`SleepRecord.timezoneOffset` 的固定偏移日历，与 `secondsOfDay(_:calendar:)` 同一算法）。
    static func sleepClock(_ date: Date, of sleep: SleepRecord) -> TimeInterval {
        secondsOfDay(date, calendar: Calendar.deterministic(offset: sleep.timezoneOffset))
    }
}
