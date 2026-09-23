import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import os
import SceneEngine
import Storage
import VitalsCore

/// 场景服务（规格 11.2 数据流 Settlement → SceneEngine → SceneSnapshot → WidgetKit；10.6「刷新」）。
///
/// 每次刷新都走同一条路：读最新结算与 35 日睡眠 → 天气时刻表（Task 6）→ 日内桶与活动识别（Task 7，状态持久化在 App Group
/// defaults、只推进新桶）→ `SceneComposer.compose`（Task 8）→ 写一行 `SceneSnapshot`（含当日天气时刻表、会话姿态时刻表、
/// 20:00 晚间条目）→ 按预算 reload。快照每次都是**完整**的：widget 只读最新一行。
///
/// 读不到 HealthKit 不让刷新失败——步数 nil 让小人线稿（规格 10.6 线稿态表第三行），并落 `degraded` 事件；
/// 库里没有任何结算才抛 `AppCoreError.noSettlement`。
public actor SceneService {
    private let store: VitalsStore
    private let health: HealthKitSource
    private let reloader: any WidgetReloading
    private let budget: ReloadBudget
    private let recognition: ActivityRecognitionStore
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "scene")

    public init(
        store: VitalsStore, health: HealthKitSource, reloader: any WidgetReloading, budget: ReloadBudget,
        defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.store = store
        self.health = health
        self.reloader = reloader
        self.budget = budget
        self.recognition = ActivityRecognitionStore(defaults: defaults)
        self.now = now
        self.calendar = calendar
    }

    // MARK: - 公开入口

    /// 结算后：算天气时刻表、合成基参数、写 `SceneSnapshot`（reason "settlement"）、reload(.settlement)。
    public func refreshAfterSettlement() async throws {
        let context = try await loadContext(at: now())
        try await writeSnapshot(context, reason: ReloadBudget.Reason.settlement.rawValue, ageLineUntil: nil)
        await reload(.settlement, cycleID: context.settlement.cycleID)
    }

    /// 位置 / 姿态刷新：查日内桶、推进识别状态（只处理新桶、存回）、合成、写快照、按预算 reload。
    /// 返回本轮是否判定了运动结束（`ActivityRecognizer.advance`），供触发中枢交给会话服务。
    @discardableResult
    public func refreshPosition(reason: ReloadBudget.Reason) async throws -> PositionRefreshOutcome {
        let context = try await loadContext(at: now())
        try await writeSnapshot(context, reason: reason.rawValue, ageLineUntil: nil)
        await reload(reason, cycleID: context.settlement.cycleID)
        return PositionRefreshOutcome(exerciseEnded: context.exerciseEnded, lastExerciseEnd: context.activity.lastExerciseEnd)
    }

    /// 会话开始 / 结束：姿态时刻表 + 走动段 Δu 进快照（reason "session"）。不 reload——会话服务按状态机的 effect 调 `reload(_:)`。
    public func refreshForSession(_ session: FocusSessionState?) async throws {
        var context = try await loadContext(at: now())
        context.session = session
        try await writeSnapshot(context, reason: "session", ageLineUntil: nil)
    }

    /// 运动结束（HealthKit `workoutType` 交付或识别判定）：记下结束时刻让 E(t) 从这一刻回落，重算、写快照、reload(.exerciseEnd)。
    public func exerciseEnded(at end: Date) async throws {
        var snapshot = recognition.load()
        if snapshot.state.lastExerciseEnd.map({ end > $0 }) ?? true {
            snapshot.state.lastExerciseEnd = end
            recognition.save(snapshot)
        }
        let context = try await loadContext(at: now())
        try await writeSnapshot(context, reason: ReloadBudget.Reason.exerciseEnd.rawValue, ageLineUntil: nil)
        await reload(.exerciseEnd, cycleID: context.settlement.cycleID)
    }

    /// 点小人：年龄行显示到 `until`（3 秒收回条目由时间线展开自补），写快照、reload(.ageLine)。
    public func showAgeLine(until: Date) async throws {
        let context = try await loadContext(at: now())
        try await writeSnapshot(context, reason: ReloadBudget.Reason.ageLine.rawValue, ageLineUntil: until)
        await reload(.ageLine, cycleID: context.settlement.cycleID)
    }

    /// 经预算的 reload：放行 → 真 reload + `sceneReload` 事件；超预算 → 跳过 + `degraded` 事件。
    public func reload(_ reason: ReloadBudget.Reason) async {
        let cycleID = (try? await store.latestSettlement()?.cycleID) ?? ""
        await reload(reason, cycleID: cycleID)
    }

    /// 当前持久化的识别状态（会话服务判运动收尾用）。
    public func recognitionState() -> ActivityRecognizerState {
        recognition.load().state
    }

    /// 当前 HR_base（成本四量用）；今日尚未算出 → 现算（走三级回退），都不可得 → nil。
    public func heartRateBaseline() async -> Double? {
        let at = now()
        if let cached = recognition.loadBaseline(dayKey: ReloadBudget.dayKey(for: at, calendar: calendar)) {
            return cached.value
        }
        guard let settlement = try? await store.latestSettlement() else { return nil }
        let sleeps = (try? await store.sleeps(from: at.addingTimeInterval(-Double(AppCoreConstants.Scene.sleepLookbackDays) * 86_400), to: at.addingTimeInterval(86_400))) ?? []
        return await resolveBaseline(settlement: settlement, sleeps: sleeps, at: at)?.value
    }

    // MARK: - 上下文

    /// 一次刷新读到的全部东西。
    struct Context {
        var settlement: DailySettlementSnapshot
        var facts: SettlementFacts
        var ladder: MicrolifeLadder
        var forecast: ForecastInputs?
        var weatherTimeline: [WeatherTransition]
        var habitualBedtime: Date?
        var buckets: [ActivityBucket]
        var activity: ActivityRecognizerState
        var exerciseEnded: Bool
        var body: BodyShapeState
        var needsReauth: Bool
        var session: FocusSessionState?
        var now: Date
    }

    private func loadContext(at now: Date) async throws -> Context {
        guard let settlement = try await store.latestSettlement() else {
            throw AppCoreError.noSettlement
        }
        let lookback = now.addingTimeInterval(-Double(AppCoreConstants.Scene.sleepLookbackDays) * 86_400)
        let sleeps = try await store.sleeps(from: lookback, to: now.addingTimeInterval(86_400))
        let latestCycle = try await store.cycles(from: now.addingTimeInterval(-3 * 86_400), to: now.addingTimeInterval(86_400)).last
        let freshness = SceneInputsBuilder.freshness(settlement: settlement, latestCycle: latestCycle, sleeps: sleeps, now: now)
        let facts = SceneInputsBuilder.facts(settlement: settlement, freshness: freshness)
        let ladder = try SceneInputsBuilder.ladder(settlement: settlement)

        // 今晨主睡眠：结算的那一觉；待打分 / 陈旧时取库里最新的非小睡记录（已结束的）。
        let settledSleep = sleeps.first { $0.sleepID.rawValue == settlement.sleepID }
        let latestMainSleep = sleeps.filter { !$0.isNap && $0.end <= now }.max { $0.end < $1.end }
        let mainSleep: SleepRecord? = {
            switch freshness {
            case .current: return settledSleep ?? latestMainSleep
            case .pendingNewerCycle(let hasSleep): return hasSleep ? latestMainSleep : nil
            case .stale: return nil
            }
        }()
        // 起床太久（> 36 h）的主睡眠不当今晨的：起床时刻交给首个心率样本。
        let wakeSleep = mainSleep.flatMap { now.timeIntervalSince($0.end) <= AppCoreConstants.Scene.settlementStaleAfter ? $0 : nil }

        // 日内桶：从主睡眠 end（或当地日零点）到现在。读不到 → 空桶 + degraded，不中断。
        let intradayStart = wakeSleep?.end ?? calendar.startOfDay(for: now)
        var buckets: [ActivityBucket] = []
        do {
            buckets = try await health.intradayBuckets(from: intradayStart, to: now)
        } catch {
            logger.error("日内桶读不到：\(String(describing: error), privacy: .public)")
            try await store.recordDegradation(
                cycleID: CycleID(settlement.cycleID), key: AppCoreConstants.Events.sceneRefreshFailedKey,
                reason: "日内桶读不到，小人按线稿：\(String(describing: error))", at: now
            )
        }

        // 识别：HR_base（当日缓存）→ 只推进新的完整桶 → 存回。
        var activity = recognition.load()
        var exerciseEnded = false
        if let baseline = await resolveBaseline(settlement: settlement, sleeps: sleeps, at: now) {
            let intermittent = await isIntermittentWorkout(at: now)
            var state = activity.state
            let completeBuckets = buckets.filter { bucket in
                bucket.start.addingTimeInterval(AppCoreConstants.Intraday.bucketLength) <= now
                    && (activity.lastProcessedBucketStart.map { bucket.start > $0 } ?? true)
            }
            for bucket in completeBuckets {
                if ActivityRecognizer.advance(&state, bucket: bucket, baseline: baseline.value, isIntermittentWorkout: intermittent).exerciseEnded {
                    exerciseEnded = true
                }
                activity.lastProcessedBucketStart = bucket.start
            }
            activity.state = state
            recognition.save(activity)
        } else {
            logger.notice("HR_base 三级回退都不可得，识别状态不推进")
            try await store.recordDegradation(
                cycleID: CycleID(settlement.cycleID), key: AppCoreConstants.Events.baselineUnavailableKey,
                reason: "14 天 / 7 天静止桶不足且无睡眠 RHR，活动识别本轮不推进", at: now
            )
        }

        // 预报：起床时刻、习惯起床 / 入睡、最近运动结束。
        let lastWorkoutEnd = await lastWorkoutEnd(since: intradayStart, until: now, recognized: activity.state.lastExerciseEnd)
        let habitualWake = SceneInputsBuilder.habitualWakeSecondsOfDay(sleeps: sleeps, now: now, calendar: calendar)
            ?? wakeSleep.map { SceneInputsBuilder.secondsOfDay($0.end, calendar: calendar) }
            ?? TimeInterval(AppCoreConstants.Scene.fallbackWakeHour) * 3_600
        let forecast = SceneInputsBuilder.forecastInputs(
            sleeps: sleeps, mainSleep: wakeSleep,
            firstHeartRateAt: buckets.first { $0.heartRate != nil }?.start
                ?? calendar.startOfDay(for: now).addingTimeInterval(TimeInterval(AppCoreConstants.Scene.fallbackWakeHour) * 3_600),
            habitualWakeSecondsOfDay: habitualWake, lastWorkoutEnd: lastWorkoutEnd,
            timezoneOffset: TimeInterval(calendar.timeZone.secondsFromGMT(for: now))
        )
        let habitualBedtime = SceneInputsBuilder.habitualBedtimeSecondsOfDay(sleeps: sleeps, now: now, calendar: calendar)
            .map { SceneInputsBuilder.habitualBedtime(secondsOfDay: $0, now: now, calendar: calendar) }
        var timeline: [WeatherTransition] = []
        if let forecast {
            let end = habitualBedtime.flatMap { $0 > forecast.wakeTime ? $0 : nil }
                ?? forecast.wakeTime.addingTimeInterval(SceneConstants.Forecast.steadyWakeHours * 3_600)
            timeline = WeatherForecaster.timeline(
                from: forecast.wakeTime, until: end, step: SceneConstants.Forecast.timelineStep,
                inputs: forecast, parameters: .initial
            )
        }

        let body = try await loadBodyShape()
        let needsReauth = try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey)
            .map { $0 != EventLogEntry.whoopReauthResolvedReason } ?? false
        let session = try await store.activeFocusSession().flatMap(FocusSessionRecordMapper.state)

        return Context(
            settlement: settlement, facts: facts, ladder: ladder, forecast: forecast, weatherTimeline: timeline,
            habitualBedtime: habitualBedtime, buckets: buckets, activity: activity.state, exerciseEnded: exerciseEnded,
            body: body, needsReauth: needsReauth, session: session, now: now
        )
    }

    // MARK: - 合成与写入

    private func writeSnapshot(_ context: Context, reason: String, ageLineUntil: Date?) async throws {
        let now = context.now
        let stepsNow = SceneInputsBuilder.stepsNow(buckets: context.buckets)
        let sessionPhase = context.session.map { FocusSessionMachine.phase(of: $0, at: now) }
        let override: SessionOverride? = {
            switch sessionPhase {
            case .reading: return .reading
            case .walking: return .walking
            case .exercising: return .exercising
            case .ended, nil: return nil
            }
        }()
        let inputs = SceneInputs(
            facts: context.facts,
            ladder: context.ladder,
            stepsNow: stepsNow,
            stepRatePerMinute120: SceneInputsBuilder.stepRatePerMinute120(buckets: context.buckets, now: now),
            minutesUntilHabitualBedtime: context.habitualBedtime.map { max(0, $0.timeIntervalSince(now) / 60) },
            activity: context.activity,
            exerciseRecovery: exerciseRecovery(context, at: now),
            weather: context.weatherTimeline.last { $0.at <= now }?.weather,
            body: context.body,
            session: override,
            subtitle: SubtitleComposer.subtitle(isProvisional: context.facts.isProvisional, needsReauth: context.needsReauth),
            now: now,
            habitualBedtime: context.habitualBedtime
        )
        let base = SceneComposer.compose(inputs)
        let snapshot = SceneSnapshot(
            base: base,
            generatedAt: now,
            weatherTimeline: context.weatherTimeline,
            postureTimeline: postureTimeline(
                session: context.session, ended: sessionPhase?.isEnded ?? true, ladder: context.ladder, stepsNow: stepsNow, now: now
            ),
            eveningEntryAt: SceneInputsBuilder.eveningEntry(on: now, calendar: calendar),
            ageLineUntil: ageLineUntil
        )
        try await store.saveSceneSnapshot(SceneSnapshotSnapshot(
            cycleID: context.settlement.cycleID, generatedAt: now, reason: reason,
            payload: try SceneSnapshotCodec.encode(snapshot)
        ))
    }

    /// E(now)：预报输入存在时按两过程模型算（`lastWorkoutEnd` 已含识别到的运动结束），否则 0。
    private func exerciseRecovery(_ context: Context, at now: Date) -> Double {
        guard let forecast = context.forecast else { return 0 }
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: forecast, parameters: .initial)
        return TwoProcessModel.components(at: now, inputs: forecast, s0: s0, parameters: .initial).e
    }

    /// 会话的读 / 走交替段 → 姿态区间；走动段 Δu 按节奏表的预期步数（80 步/分）经阶梯换算，逐段累积起点步数。
    ///
    /// 起点步数从 `stepsNow` 起，只累积 `now` 之后才结束的走动段：会话中途写快照时，已走完的段实走步数已经在 `stepsNow` 里，
    /// 再加一遍预期步数会把后面各段的起点推高（阶梯非线性下 Δu 就错了）。这些已走完的段在时间线展开时也不再累积 Δu
    ///（`SceneTimelineBuilder` 以快照生成时刻为原点）。会话开始时写的快照所有段都在 `now` 之后，结果与逐段全累积相同。
    private func postureTimeline(
        session: FocusSessionState?, ended: Bool, ladder: MicrolifeLadder, stepsNow: Double?, now: Date
    ) -> [PostureInterval] {
        guard let session, !ended else { return [] }
        var steps = stepsNow ?? 0
        return session.plannedSegments.map { segment in
            switch segment.kind {
            case .reading:
                return PostureInterval(start: segment.start, end: segment.end, posture: .reading, positionDelta: 0)
            case .exercising:
                return PostureInterval(start: segment.start, end: segment.end, posture: .running, positionDelta: 0)
            case .walking:
                let minutes = Int(segment.minutes.rounded())
                let delta = FocusSessionMachine.walkPositionDelta(walkingMinutes: minutes, ladder: ladder, stepsAtStart: steps)
                if segment.end > now {
                    steps += FocusConstants.walkStepsPerMinute * Double(minutes)
                }
                return PostureInterval(start: segment.start, end: segment.end, posture: .walking, positionDelta: delta)
            }
        }
    }

    // MARK: - reload

    private func reload(_ reason: ReloadBudget.Reason, cycleID: String) async {
        let at = now()
        guard await budget.permit(reason) else {
            logger.notice("reload(\(reason.rawValue, privacy: .public)) 超预算，跳过")
            try? await store.recordDegradation(
                cycleID: CycleID(cycleID), key: AppCoreConstants.Events.reloadBudgetExceededKey,
                reason: "reload 超预算跳过：\(reason.rawValue)", at: at
            )
            return
        }
        await reloader.reloadAll()
        let counts = await budget.countsToday().reduce(into: [String: Int]()) { $0[$1.key.rawValue] = $1.value }
        let event = SceneReloadEvent(reason: reason.rawValue, at: at, countsToday: counts)
        do {
            try await store.appendEvent(
                cycleID: cycleID, kind: AppCoreConstants.Events.sceneReloadKind,
                detail: try JSONEncoder().encode(event), at: at
            )
        } catch {
            logger.error("sceneReload 事件写入失败：\(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - 私有：HR_base、锻炼、体型

    private func resolveBaseline(settlement: DailySettlementSnapshot, sleeps: [SleepRecord], at now: Date) async -> HeartRateBaselineResolver.Resolution? {
        let dayKey = ReloadBudget.dayKey(for: now, calendar: calendar)
        if let cached = recognition.loadBaseline(dayKey: dayKey) { return cached }
        let windowStart = now.addingTimeInterval(-Double(AppCoreConstants.Intraday.baselineWindowDays) * 86_400)
        let buckets = (try? await health.intradayBuckets(from: windowStart, to: now)) ?? []
        let rhr = try? await store.recovery(forCycle: CycleID(settlement.cycleID))?.restingHeartRate
        guard let resolution = HeartRateBaselineResolver.resolve(
            buckets: buckets, sleeps: sleeps, now: now, sleepRestingHeartRate: rhr ?? nil, calendar: calendar
        ) else { return nil }
        recognition.saveBaseline(resolution, dayKey: dayKey)
        logger.info("HR_base = \(resolution.value, privacy: .public)（\(resolution.source.rawValue, privacy: .public)）")
        return resolution
    }

    /// 最近 20 分钟内有 Apple 锻炼且类型属断续活动（高尔夫、网球、球类）。读不到按 false。
    private func isIntermittentWorkout(at now: Date) async -> Bool {
        let from = now.addingTimeInterval(-AppCoreConstants.Intraday.intermittentWorkoutLookback)
        guard let workouts = try? await health.appleWorkouts(from: from, to: now) else { return false }
        return workouts.contains { workout in
            workout.sport.map { SceneConstants.Activity.intermittentSports.contains($0) } ?? false
        }
    }

    /// 最近一次运动结束：识别到的与 HealthKit 已结束的 Apple 锻炼取较晚者（只传已结束的，Task 6 传下）。
    private func lastWorkoutEnd(since: Date, until now: Date, recognized: Date?) async -> Date? {
        let fromHealth = (try? await health.workoutsEndedAfter(since, until: now))?.last?.end
        return [recognized, fromHealth].compactMap { $0 }.max()
    }

    private func loadBodyShape() async throws -> BodyShapeState {
        guard let row = try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey) else { return BodyShapeState() }
        do {
            return try JSONDecoder().decode(BodyShapeState.self, from: row.data)
        } catch {
            logger.error("体型状态行解不开，按初值：\(String(describing: error), privacy: .public)")
            return BodyShapeState()
        }
    }
}
