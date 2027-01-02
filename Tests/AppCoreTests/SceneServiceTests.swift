import ActionEngine
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 场景服务：真实的内存 `VitalsStore` + 假 HealthKit 查询层 + 假组件刷新器。建 `ModelContainer` 的 suite 串行。
@Suite("场景服务（规格 10.6 刷新、11.2 数据流）", .serialized)
struct SceneServiceTests {

    /// 一套「一切正常」的环境：day 0 07:00 起床、07:30 结算（Steady）、7 夜 8 h 规律睡眠、23:00 入睡、recovery RHR 50。
    struct Harness {
        let store: VitalsStore
        let health: HealthKitSource
        let querying: FakeHealthQuerying
        let reloader: FakeWidgetReloader
        let budget: ReloadBudget
        let defaults: SharedDefaults
        let clock: TestClock
        let service: SceneService

        /// - `forecastParameters`：精神预报参数的来源（阶段 4 Task 11，读本 harness 的 defaults）；nil = 不注入（服务默认规格初值）。
        /// - `actionLines`：字幕行上的动作（阶段 4b Task 16）；nil = 不注入（字幕只有系统状态句）。`store` 给了就共用它（动作服务与场景服务同一个库）。
        /// - `writeFence`：数据删除的写入栅栏（R-P5-B16）；nil = 服务缺省的（没人推进，恒放行）。
        /// - `usualDay`: what is usual for the person seen from a day (`SceneService.init`); nil: not given.
        /// - `appInForeground`: whether the app counts as in the foreground (widget reloads as `.foreground`); default false.
        init(
            now: Date = Fixture.at(day: 0, hour: 10), sources: [SourceDescriptor] = [Fixture.watch, Fixture.phone],
            protectedDataAvailable: @escaping @Sendable () async -> Bool = { true },
            forecastParameters: (@Sendable (SharedDefaults) -> ForecastParameters)? = nil,
            store: VitalsStore? = nil,
            actionLines: (@Sendable (Date) async -> ActionLines)? = nil,
            usualDay: (@Sendable (LocalDay) async -> UsualDay?)? = nil,
            writeFence: ErasureWriteFence? = nil,
            appInForeground: @escaping @Sendable () -> Bool = { false }
        ) async throws {
            self.store = try store ?? Fixture.makeStore()
            querying = FakeHealthQuerying(sources: sources)
            health = HealthKitSource(querying: querying)
            try await health.refreshSourceCache()
            reloader = FakeWidgetReloader()
            let defaults = makeDefaults()
            self.defaults = defaults
            clock = TestClock(now)
            budget = ReloadBudget(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)
            if let forecastParameters {
                service = SceneService(
                    store: self.store, health: health, reloader: reloader, budget: budget,
                    defaults: defaults, now: clock.closure, calendar: Fixture.calendar,
                    protectedDataAvailable: protectedDataAvailable,
                    forecastParameters: { forecastParameters(defaults) },
                    actionLines: actionLines,
                    usualDay: usualDay,
                    writeFence: writeFence ?? ErasureWriteFence(),
                    language: .zhHans,
                    appInForeground: appInForeground
                )
            } else {
                service = SceneService(
                    store: self.store, health: health, reloader: reloader, budget: budget,
                    defaults: defaults, now: clock.closure, calendar: Fixture.calendar,
                    protectedDataAvailable: protectedDataAvailable,
                    actionLines: actionLines,
                    usualDay: usualDay,
                    writeFence: writeFence ?? ErasureWriteFence(),
                    language: .zhHans,
                    appInForeground: appInForeground
                )
            }
        }

        /// 库里放 7 夜睡眠、周期 cycle-0 与它的 recovery、一份结算。
        func seedNormalDay(settlement: DailySettlementSnapshot? = nil) async throws {
            for day in -6...0 {
                _ = try await store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: Fixture.at(day: day, hour: 7.5))
            }
            _ = try await store.ingest(cycle: Fixture.cycle(startDay: 0, id: "cycle-0", isOpen: true), fetchedAt: Fixture.at(day: 0, hour: 7.5))
            _ = try await store.ingest(recovery: RecoveryRecord(
                cycleID: CycleID("cycle-0"), sleepID: SleepID("sleep-0"), scoreState: .scored, userCalibrating: false,
                restingHeartRate: 50, hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: Fixture.at(day: 0, hour: 7.4)
            ), fetchedAt: Fixture.at(day: 0, hour: 7.5))
            try await store.upsertSettlement(try settlement ?? Fixture.settlement())
        }

        /// 从 `from` 起每桶 `steps` 步、心率 `heartRate`，连续 `count` 桶。
        func setBuckets(from: Date, count: Int, steps: Double?, heartRate: Double?) async {
            var stepTable: [Date: Double] = [:]
            var hrTable: [Date: Double] = [:]
            for index in 0..<count {
                let start = from.addingTimeInterval(Double(index) * 300)
                if let steps { stepTable[start] = steps }
                if let heartRate { hrTable[start] = heartRate }
            }
            await querying.setBucketStatistics(stepTable, for: .stepCount)
            await querying.setBucketStatistics(hrTable, for: .heartRate)
        }

        /// 键为 `key` 的 `degraded` 行数。
        func degradedCount(key: String) async throws -> Int {
            try await store.events(kind: EventLogEntry.degradedKind)
                .filter { String(decoding: $0.detail, as: UTF8.self).contains("\"\(key)\"") }
                .count
        }

        /// 日内桶查询（步数、心率各一次）的起点；14 天 HR_base 查询不算。
        func intradayQueryStarts(since floor: Date) async -> [Date] {
            await querying.bucketStatisticsCalls.map(\.range.lowerBound).filter { $0 >= floor }
        }

        func latestSnapshot() async throws -> (row: SceneSnapshotSnapshot, snapshot: SceneSnapshot) {
            let row = try #require(try await store.latestSceneSnapshot())
            return (row, try SceneSnapshotCodec.decode(row.payload))
        }
    }

    @Test("结算后快照含当日天气时刻表与 20:00 条目，reason 为 settlement，reload 一次并落 sceneReload 事件")
    func settlementSnapshotCarriesWeatherAndEvening() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)

        try await harness.service.refreshAfterSettlement()

        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.reason == "settlement")
        #expect(row.cycleID == "cycle-0")
        #expect(row.generatedAt == Fixture.at(day: 0, hour: 10))
        // 时刻表从起床瞬间起（Task 6 传下：首条总是起床瞬间），到 23:00 中位入睡。
        #expect(snapshot.weatherTimeline.first?.at == Fixture.at(day: 0, hour: 7))
        #expect(snapshot.weatherTimeline.count >= 2, "8 h 典型日至少晴→多云一次转换")
        #expect(snapshot.weatherTimeline.allSatisfy { $0.at <= Fixture.at(day: 0, hour: 23) })
        #expect(snapshot.eveningEntryAt == Fixture.at(day: 0, hour: 20))
        #expect(snapshot.postureTimeline.isEmpty)
        #expect(snapshot.ageLineUntil == nil)
        // 基参数：Steady 缓坡、有位置（36 桶 × 100 步 = 3600 步）、天空非空。
        #expect(snapshot.base.slopeTier == .steady)
        #expect(snapshot.base.sketch.isEmpty)
        #expect(snapshot.base.weather != nil)
        #expect(snapshot.base.position > 0)
        #expect(snapshot.base.subtitle == "")
        #expect(await harness.reloader.reloadCount == 1)
        let events = try await harness.store.events(kind: AppCoreConstants.Events.sceneReloadKind)
        #expect(events.count == 1)
        let detail = try JSONDecoder().decode(SceneReloadEvent.self, from: try #require(events.first?.detail))
        #expect(detail.reason == "settlement")
        #expect(detail.countsToday == ["settlement": 1])
    }

    @Test("Recognition: buckets older than the re-read window are final (rewriting them changes nothing), the last hour's are read again (a late-synced walk counts); the state persists")
    func positionRefreshRereadsOnlyTheLastHour() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        // 07:00–10:00 静止：0 步、HR 60（HR_base = RHR 50 + 8 = 58；14 天静止桶不足 24 个 → 走 RHR 回退）。
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)

        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let stored = ActivityRecognitionStore(defaults: harness.defaults).load()
        #expect(stored.state.lastExerciseEnd == nil)
        #expect(stored.state.current == .sedentary)
        #expect(stored.state.stateSince == Fixture.at(day: 0, hour: 7).addingTimeInterval(300), "第 2 桶确认静坐")
        #expect(stored.lastProcessedBucketStart == Fixture.at(day: 0, hour: 9).addingTimeInterval(-300), "final through the bucket that ended at 09:00")
        #expect(stored.recentThrough == Fixture.at(day: 0, hour: 10).addingTimeInterval(-300), "10:00 的桶不完整，最后处理的是 09:55")
        #expect(stored.current.current == .sedentary)

        // 10:10: the final history (07:00–08:55) is rewritten to exercise level, and the Watch syncs a walk late: 09:50 and 09:55
        // (read as still at 10:00) now have 150 steps, as do the new 10:00 and 10:05 buckets.
        harness.clock.advance(by: 600)
        var steps: [Date: Double] = [:]
        var heartRate: [Date: Double] = [:]
        for index in 0..<38 {
            let start = Fixture.at(day: 0, hour: 7).addingTimeInterval(Double(index) * 300)
            steps[start] = index < 24 ? 700 : (index >= 34 ? 150 : 0)
            heartRate[start] = 60
        }
        await harness.querying.setBucketStatistics(steps, for: .stepCount)
        await harness.querying.setBucketStatistics(heartRate, for: .heartRate)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let second = ActivityRecognitionStore(defaults: harness.defaults).load()
        #expect(second.state.current == .sedentary, "final buckets are not read again")
        #expect(second.state.stateSince == Fixture.at(day: 0, hour: 7).addingTimeInterval(300))
        #expect(second.state.lastExerciseEnd == nil, "re-reading the final history would pass through exercise → sitting")
        #expect(second.lastProcessedBucketStart == Fixture.at(day: 0, hour: 9).addingTimeInterval(300), "final through 09:05 (ended 09:10)")
        #expect(second.recent?.current == .walking)
        #expect(second.recent?.stateSince == Fixture.at(day: 0, hour: 10).addingTimeInterval(-600), "walking since the late-synced 09:50 bucket")
        #expect(second.recentThrough == Fixture.at(day: 0, hour: 10).addingTimeInterval(300))

        // 新实例读同一份 defaults：状态在。
        let reloaded = await harness.service.recognitionState()
        #expect(reloaded == second.current)
        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.reason == "postureOrPosition")
        #expect(snapshot.base.posture == .walking)
    }

    @Test("Recognition without late data: the final and recent passes give the state one pass over the same buckets gives")
    func splitRecognitionMatchesOnePass() {
        let start = Fixture.at(day: 0, hour: 7)
        let buckets = (0..<40).map { index in
            let walking = (10..<16).contains(index) || (30..<33).contains(index)
            return ActivityBucket(
                start: start.addingTimeInterval(Double(index) * 300), steps: walking ? 400 : 5, heartRate: walking ? 75 : 60
            )
        }
        var onePass = ActivityRecognizerState.initial
        for bucket in buckets {
            _ = ActivityRecognizer.advance(&onePass, bucket: bucket, baseline: 58, isIntermittentWorkout: false)
        }
        let end = start.addingTimeInterval(40 * 300)
        // One refresh at the end, or one every 25 minutes: the same state at the end.
        let once = SceneService.advanceRecognition(
            ActivityRecognitionSnapshot(), buckets: buckets, now: end, baseline: 58, isIntermittentWorkout: false
        )
        #expect(once.current == onePass)
        var stepwise = ActivityRecognitionSnapshot()
        var at = start
        while at < end {
            at = min(end, at.addingTimeInterval(25 * 60))
            stepwise = SceneService.advanceRecognition(stepwise, buckets: buckets, now: at, baseline: 58, isIntermittentWorkout: false)
        }
        #expect(stepwise.current == onePass)
        #expect(stepwise.lastProcessedBucketStart == end.addingTimeInterval(-AppCoreConstants.Intraday.recognitionRereadWindow - 300))
    }

    @Test("位置刷新按预算 reload：10 分钟内第二次（画面变了）跳过并落 degraded 事件；快照照写")
    func positionReloadRespectsBudget() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)

        try await harness.service.refreshPosition(reason: .postureOrPosition)
        harness.clock.advance(by: 300)
        // 1,000 more steps: the figure moves visibly along the road, so only the 10-minute spacing stops the reload.
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50 + 1_000.0 / 36, heartRate: 60)
        try await harness.service.refreshPosition(reason: .postureOrPosition)

        #expect(await harness.reloader.reloadCount == 1)
        let degraded = try await harness.store.latestDegradationReason(key: AppCoreConstants.Events.reloadBudgetExceededKey)
        #expect(degraded?.contains("postureOrPosition") == true)
        let (row, _) = try await harness.latestSnapshot()
        #expect(row.generatedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(300), "跳过 reload 不等于不写快照")
    }

    @Test("HR_base 三级回退：14 个当地日有心率取 14 天窗中位；只有 8 天退 7 天窗；只有 3 天取睡眠 RHR + 8；都没有为 nil")
    func baselineFallbackLadder() {
        let now = Fixture.at(day: 0, hour: 10)
        let calendar = Fixture.calendar
        /// `daysAgo` 天前的白天从 08:00 起 `count` 个静止桶（0 步、心率 `heartRate`）。
        func day(_ daysAgo: Int, count: Int = 4, heartRate: Double) -> [ActivityBucket] {
            let start = Fixture.at(day: -daysAgo, hour: 8)
            return (0..<count).map { ActivityBucket(start: start.addingTimeInterval(Double($0) * 300), steps: 0, heartRate: heartRate) }
        }
        // 14 天窗覆盖 14 个当地日（今天 + 前 13 天）、共 56 静止桶：前 7 天 70、近 7 天 60 → 中位 65。
        let fourteenDays = (0..<7).flatMap { day($0, heartRate: 60) } + (7..<14).flatMap { day($0, heartRate: 70) }
        let fourteen = HeartRateBaselineResolver.resolve(
            buckets: fourteenDays, sleeps: [], now: now, sleepRestingHeartRate: 50, calendar: calendar
        )
        #expect(fourteen == .init(value: 65, source: .fourteenDays))

        // 只有 8 个当地日：14 天窗不满 14 日 → 7 天窗（今天 + 前 6 天，每天 4 桶 = 28 ≥ 24）的中位 60，8 天前的 70 不进来。
        let eightDays = (0..<7).flatMap { day($0, heartRate: 60) } + day(7, count: 40, heartRate: 70)
        let seven = HeartRateBaselineResolver.resolve(
            buckets: eightDays, sleeps: [], now: now, sleepRestingHeartRate: 50, calendar: calendar
        )
        #expect(seven == .init(value: 60, source: .sevenDays))

        // 睡眠里的桶不算白天：14 日覆盖但近 7 天全落在（补记的）睡眠区间里 → 静止桶不够 → 7 天窗也不够 → RHR + 8。
        let napAllDay = (0..<7).map { Fixture.sleep(endDay: -$0, wakeHour: 12, hours: 6, id: "nap-\($0)", isNap: true) }
        let rhr = HeartRateBaselineResolver.resolve(
            buckets: fourteenDays, sleeps: napAllDay, now: now, sleepRestingHeartRate: 50, calendar: calendar
        )
        #expect(rhr == .init(value: 58, source: .sleepRestingHeartRate))

        // 只有 3 天 + 没有 RHR → nil。
        let none = HeartRateBaselineResolver.resolve(
            buckets: (0..<3).flatMap { day($0, heartRate: 60) }, sleeps: [], now: now, sleepRestingHeartRate: nil, calendar: calendar
        )
        #expect(none == nil)
    }

    @Test("字幕：临时结算 → 等待 WHOOP 打分（Apple 夜 → 等待昨晚的数据）；需重授权优先")
    func subtitleSystemSentences() {
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: false, language: .zhHans) == "")
        #expect(SubtitleComposer.subtitle(isProvisional: true, needsReauth: false, language: .zhHans) == "等待 WHOOP 打分")
        #expect(SubtitleComposer.subtitle(isProvisional: true, needsReauth: true, language: .zhHans) == "需要重新连接 WHOOP")
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: true, language: .zhHans) == "需要重新连接 WHOOP")
        // 结算的是只戴 Apple Watch 的夜（`aw-`）：不点名 WHOOP；动作行照样被系统状态句压住。
        #expect(SubtitleComposer.subtitle(isProvisional: true, needsReauth: false, awaited: .health, language: .zhHans) == "等待昨晚的数据")
        #expect(
            SubtitleComposer.subtitle(isProvisional: true, needsReauth: false, awaited: .health, action: "今晚 23:00 前躺下", language: .zhHans)
                == "等待昨晚的数据"
        )
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: false, awaited: .health, action: "今晚 23:00 前躺下", language: .zhHans) == "今晚 23:00 前躺下")
    }

    @Test("临时结算的快照字幕为等待打分且坡面虚线；需重授权事件在库里时字幕换成重新连接")
    func provisionalAndReauthSubtitles() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay(settlement: try Fixture.settlement(isProvisional: true))
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)

        try await harness.service.refreshAfterSettlement()
        let (_, provisional) = try await harness.latestSnapshot()
        #expect(provisional.base.subtitle == "等待 WHOOP 打分")
        #expect(provisional.base.sketch.contains(.dashedGround))
        #expect(provisional.base.weather != nil, "临时结算天空照常")

        try await harness.store.recordDegradation(
            cycleID: CycleID(""), key: EventLogEntry.whoopReauthKey, reason: "令牌失效", at: Fixture.at(day: 0, hour: 10.1)
        )
        harness.clock.advance(by: 600)
        try await harness.service.refreshAfterSettlement()
        let (_, reauth) = try await harness.latestSnapshot()
        #expect(reauth.base.subtitle == "需要重新连接 WHOOP")
    }

    @Test("新鲜度：库里出现更新的周期（今晨待打分）→ 未 SCORED 画虚线；结算超过 36 小时 → 天空空白、小人从起点出发")
    func freshnessRewritesFacts() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)

        // 次日 07:10：新周期 cycle-1 与 sleep-1 已拉回，结算仍是 cycle-0 的。
        harness.clock.set(Fixture.at(day: 1, hour: 7.17))
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: 1, id: "cycle-1", isOpen: true), fetchedAt: Fixture.at(day: 1, hour: 7.1))
        _ = try await harness.store.ingest(sleep: Fixture.sleep(endDay: 1), fetchedAt: Fixture.at(day: 1, hour: 7.1))
        await harness.setBuckets(from: Fixture.at(day: 1, hour: 7), count: 2, steps: 30, heartRate: 60)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let (_, pending) = try await harness.latestSnapshot()
        #expect(pending.base.sketch.contains(.dashedGround))
        #expect(!pending.base.sketch.contains(.emptySky), "主睡眠已在库里，天空照常")
        #expect(pending.base.subtitle == "等待 WHOOP 打分")
        #expect(pending.weatherTimeline.first?.at == Fixture.at(day: 1, hour: 7), "预报按今晨的睡眠")

        // 三天后：结算陈旧。
        harness.clock.set(Fixture.at(day: 3, hour: 10))
        await harness.setBuckets(from: Fixture.at(day: 3, hour: 0), count: 120, steps: 50, heartRate: 60)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let (_, stale) = try await harness.latestSnapshot()
        #expect(stale.base.sketch.contains(.emptySky))
        #expect(stale.base.sketch.contains(.dashedGround))
        #expect(stale.base.weather == nil)
    }

    @Test("HealthKit 读不到：小人停在起点（SceneEngine 3.10.0 起结算与今晨睡眠在就上色）、落 degraded 事件、刷新不失败")
    func healthFailureHoldsThePosition() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.querying.setBucketError(FakeFailure(message: "未授权"))

        try await harness.service.refreshAfterSettlement()

        let (_, snapshot) = try await harness.latestSnapshot()
        #expect(!snapshot.base.sketch.contains(.figureSketch), "a scored settlement and this morning's sleep are today's data")
        #expect(snapshot.base.position == 0)
        #expect(snapshot.base.projectedPosition == nil)
        let reason = try await harness.store.latestDegradationReason(key: AppCoreConstants.Events.sceneRefreshFailedKey)
        #expect(reason?.contains("未授权") == true)
    }

    @Test("还没有结算（车道 I T36）：照样写快照——周期号 unsettled、坡面虚线、体型锁、小人上色（SceneEngine 3.10.0）、按步数走到位置、没有年龄行；今晨主睡眠在则天空照画；reload 一次")
    func unsettledDrawsSketchWithPosition() async throws {
        let harness = try await Harness()
        for day in -6...0 {
            _ = try await harness.store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: Fixture.at(day: day, hour: 7.5))
        }
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)

        try await harness.service.refreshAfterSettlement()

        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.cycleID == AppCoreConstants.Scene.unsettledCycleID)
        #expect(snapshot.base.sketch.contains(.dashedGround))
        #expect(snapshot.base.sketch.contains(.lockedBody))
        #expect(!snapshot.base.sketch.contains(.figureSketch), "this morning's sleep and today's steps are in: the figure is in color")
        #expect(!snapshot.base.sketch.contains(.emptySky))
        #expect(snapshot.base.position > 0)
        #expect(snapshot.base.ageLine.isEmpty)
        #expect(snapshot.weatherTimeline.first?.at == Fixture.at(day: 0, hour: 7))
        // This morning's sleep is on record and only waits to be settled: nobody who wore the watch is told to wear it.
        #expect(snapshot.base.subtitle == "等待昨晚的数据" && snapshot.eveningSubtitle == nil)
        #expect(await harness.reloader.reloadCount == 1)
        // 会话路径同样不再因为没有结算而失败，返回的周期号是 unsettled。
        #expect(try await harness.service.refreshForSession(nil) == AppCoreConstants.Scene.unsettledCycleID)
    }

    @Test("还没有结算、也没有睡眠记录（新装第一天）：天空空白、坡面虚线，小人照样按今天的步数走")
    func unsettledWithoutSleepStillPlacesFigure() async throws {
        let harness = try await Harness()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 0), count: 120, steps: 50, heartRate: 62)

        try await harness.service.refreshPosition(reason: .postureOrPosition)

        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.cycleID == AppCoreConstants.Scene.unsettledCycleID)
        #expect(snapshot.base.sketch.contains(.emptySky) && snapshot.base.sketch.contains(.dashedGround))
        #expect(snapshot.base.position > 0)
        #expect(snapshot.base.subtitle == "等待昨晚的数据", "no WHOOP to somebody who has none (until 25 December 2026 everybody read it)")
    }

    /// D-UI-25: the widget's words of the first days. The picture made in the morning changes them by itself: nothing refreshes it at two.
    @Test("Before the first settled night, without this morning's sleep: the words wait for its data until 14:00 and ask for the night ahead from then on, past midnight too; at 04:00 they start over")
    func unsettledWordsOverTheDay() async throws {
        let harness = try await Harness()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 0), count: 120, steps: 50, heartRate: 62)
        func picture(at now: Date) async throws -> SceneSnapshot {
            harness.clock.set(now)
            try await harness.service.refreshPosition(reason: .postureOrPosition)
            return try await harness.latestSnapshot().snapshot
        }
        func words(_ snapshot: SceneSnapshot, at time: Date) -> String {
            SceneTimelineBuilder.parameters(at: time, snapshot: snapshot).subtitle
        }

        let morning = try await picture(at: Fixture.at(day: 0, hour: 10))
        #expect(morning.base.subtitle == "等待昨晚的数据" && morning.eveningEntryAt == Fixture.at(day: 0, hour: 14))
        #expect(words(morning, at: Fixture.at(day: 0, hour: 13.9)) == "等待昨晚的数据")
        for hour in [14.0, 20, 27.9] {
            #expect(words(morning, at: Fixture.at(day: 0, hour: hour)) == "今晚戴着表睡", "\(hour)")
        }
        for hour in [14.0, 22, 25] {
            let later = try await picture(at: Fixture.at(day: 0, hour: hour))
            #expect(later.base.subtitle == "今晚戴着表睡" && later.eveningSubtitle == nil, "\(hour)")
        }
        let nextDay = try await picture(at: Fixture.at(day: 1, hour: 5))
        #expect(nextDay.base.subtitle == "等待昨晚的数据" && nextDay.eveningEntryAt == Fixture.at(day: 1, hour: 14))
    }

    @Test("Before the first settled night WHOOP is named only where the nights come from it: by the person's choice, else by the latest cycle on record")
    func unsettledNamesTheRightSource() async throws {
        func subtitle(_ prepare: (Harness) async throws -> Void) async throws -> (now: String, later: String?) {
            let harness = try await Harness()
            try await prepare(harness)
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 0), count: 120, steps: 50, heartRate: 62)
            try await harness.service.refreshPosition(reason: .postureOrPosition)
            let snapshot = try await harness.latestSnapshot().snapshot
            return (snapshot.base.subtitle, snapshot.eveningSubtitle)
        }
        func choose(_ source: NightSource, in harness: Harness) {
            ProfileSettings(nightSource: source).save(to: harness.defaults.defaults)
        }
        let whoopCycle = Fixture.cycle(startDay: 0, id: "93845", isOpen: true)
        let appleCycle = Fixture.cycle(startDay: 0, id: AppleNightRecord.cycleIDPrefix + "2026-02-28", isOpen: true)

        let chosen = try await subtitle { choose(.whoop, in: $0) }
        #expect(chosen.now == "等待 WHOOP 打分" && chosen.later == nil, "and it stays: a WHOOP is no watch")
        let recorded = try await subtitle { _ = try await $0.store.ingest(cycle: whoopCycle, fetchedAt: Fixture.at(day: 0, hour: 8)) }
        #expect(recorded.now == "等待 WHOOP 打分")
        let apple = try await subtitle { _ = try await $0.store.ingest(cycle: appleCycle, fetchedAt: Fixture.at(day: 0, hour: 8)) }
        #expect(apple.now == "等待昨晚的数据" && apple.later == "今晚戴着表睡")
        let changed = try await subtitle { harness in
            _ = try await harness.store.ingest(cycle: whoopCycle, fetchedAt: Fixture.at(day: 0, hour: 8))
            choose(.appleWatch, in: harness)
        }
        #expect(changed.now == "等待昨晚的数据", "the choice counts, not an older cycle")
    }

    @Test("会话快照：读 / 走交替段进姿态时刻表，走动段 Δu > 0 且逐段累积，姿态覆盖为坐着读书，不 reload")
    func sessionSnapshotCarriesPostureTimeline() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let session = FocusSessionMachine.start(
            kind: .reading, at: Fixture.at(day: 0, hour: 10), statusTier: .steady, rhythm: Rhythm.standard(for: .steady), id: UUID()
        )

        try await harness.service.refreshForSession(session)

        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.reason == "session")
        #expect(snapshot.base.posture == .reading)
        #expect(snapshot.postureTimeline.count == session.plannedSegments.count)
        let walks = snapshot.postureTimeline.filter { $0.posture == .walking }
        #expect(!walks.isEmpty)
        #expect(walks.allSatisfy { $0.positionDelta > 0 })
        // 3600 步起点：第一段 5 min × 80 = 400 步，落在 [0, 4000] 段（斜率 0.2133/4000），第二段跨过 4000 节点斜率更大。
        #expect(walks[0].positionDelta < walks[1].positionDelta)
        #expect(snapshot.postureTimeline.filter { $0.posture == .reading }.allSatisfy { $0.positionDelta == 0 })
        #expect(await harness.reloader.reloadCount == 0)

        // 会话结束（传 nil）：姿态时刻表清空、姿态交回识别。
        try await harness.service.refreshForSession(nil)
        let (_, cleared) = try await harness.latestSnapshot()
        #expect(cleared.postureTimeline.isEmpty)
        #expect(cleared.base.posture != .reading || cleared.base.sketch.isEmpty)
    }

    @Test("会话中途写快照：已走完的走动段不再把预期步数算进后面各段的起点（stepsNow 已含实走步数）")
    func midSessionPostureTimelineStartsFromStepsNow() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        // 07:00–10:00 每桶 100 步：到 10:00 共 3,600 步。
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        // 09:00 开的读书会话（Steady 读 40 / 走 5）：第一个走动段 09:40–09:45 在 10:00 之前已走完。
        let session = FocusSessionMachine.start(
            kind: .reading, at: Fixture.at(day: 0, hour: 9), statusTier: .steady, rhythm: Rhythm.standard(for: .steady), id: UUID()
        )

        try await harness.service.refreshForSession(session)

        let (_, snapshot) = try await harness.latestSnapshot()
        let walks = snapshot.postureTimeline.filter { $0.posture == .walking }
        #expect(walks[0].end <= Fixture.at(day: 0, hour: 10))
        #expect(walks[1].start > Fixture.at(day: 0, hour: 10))
        // 下一段的起点就是 stepsNow（3,600），不是 3,600 + 400（已走完那段的预期步数）。
        #expect(walks[1].positionDelta == FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: Fixture.ladder, stepsAtStart: 3_600))
        #expect(walks[2].positionDelta == FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: Fixture.ladder, stepsAtStart: 4_000))
    }

    @Test("He rests from half an hour before the usual bedtime, and midnight does not get him up: at half past twelve he still rests, at 04:00 a new day begins")
    func restsThroughTheNight() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()   // asleep at 23:00 on every recorded night
        for (day, hour, posture) in [(0, 21.0, Posture.reading), (0, 23.5, .resting), (1, 0.5, .resting), (1, 2.5, .resting)] {
            let now = Fixture.at(day: day, hour: hour)
            harness.clock.set(now)
            let slots = Int(now.timeIntervalSince(Fixture.at(day: 0, hour: 7)) / 300)
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: slots, steps: 0, heartRate: 60)
            try await harness.service.refreshPosition(reason: .postureOrPosition)
            let (_, snapshot) = try await harness.latestSnapshot()
            #expect(snapshot.generatedAt == now && snapshot.base.posture == posture, "day \(day), \(hour) h: \(snapshot.base.posture)")
        }
    }

    @Test("运动结束：记下结束时刻让 E(t) 回落（长锻炼后静坐画歇着）、reason exerciseEnd、按 exerciseEnd 计数")
    func exerciseEndedRecomputesRecovery() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        // 阶段 7 Task 26（R-P7-32、R-P7-F3）：只有长（≥ 60 分钟）或高强度的运动之后才加阻力（E₀ +0.20）；一般锻炼 E₀ 缺省 0。
        // 这里记一次盖住识别结束时刻的 63 分钟 WHOOP 锻炼，让「运动后回落窗内 E(t) > 0.1」照旧成立。
        _ = try await harness.store.ingest(
            whoopWorkout: ForecastWorkoutIntensityTests.whoop("w-long", start: 8.85, end: 9.9, zones: []),
            fetchedAt: Fixture.at(day: 0, hour: 9.95)
        )
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
        try await harness.service.refreshPosition(reason: .postureOrPosition)   // 静坐 ≥ 10 min → 坐着读书
        let (_, before) = try await harness.latestSnapshot()
        #expect(before.base.posture == .reading)

        harness.clock.advance(by: 60)
        try await harness.service.exerciseEnded(at: Fixture.at(day: 0, hour: 9.9))

        let (row, after) = try await harness.latestSnapshot()
        #expect(row.reason == "exerciseEnd")
        #expect(after.base.posture == .resting, "运动后回落窗内 E(t) > 0.1 → 歇着")
        // SceneEngine 3.13.0: the same E(t) makes the body recovering, and the snapshot says when that ends (E(t) at 0.1).
        #expect(!before.base.recovering && before.recoveringUntil == nil)
        #expect(after.base.recovering)
        #expect(after.recoveringUntil.map { $0 > after.generatedAt } == true, "\(String(describing: after.recoveringUntil))")
        #expect(await harness.service.recognitionState().lastExerciseEnd == Fixture.at(day: 0, hour: 9.9))
        let counts = await harness.budget.countsToday()
        #expect(counts[.exerciseEnd] == 1)
        #expect(await harness.reloader.reloadCount == 2)
    }

    @Test("年龄行：快照带 ageLineUntil，reason ageLine")
    func ageLineSnapshot() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let until = Fixture.at(day: 0, hour: 10).addingTimeInterval(SceneConstants.Scene.ageLineDuration)

        try await harness.service.showAgeLine(until: until)

        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.reason == "ageLine")
        #expect(snapshot.ageLineUntil == until)
        #expect(snapshot.base.ageLine == "身体年龄 −3 岁")
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Fixture.at(day: 0, hour: 10), until: Fixture.at(day: 0, hour: 11))
        #expect(entries.first?.showsAgeLine == true)
        #expect(entries.dropFirst().first?.date == until)
    }

    /// SceneEngine 3.15.0: the widget says why he has today's age, for the morning after it was set and when he is touched, so the
    /// picture carries the reason and the time from the same record as the level. Another morning's record, whatever it says, reaches
    /// none of them.
    @Test("The figure's age: the snapshot carries the cycle's recorded level with its reason and its time, from no other morning's record")
    func recordedFigureAgeWithItsReason() async throws {
        func record(_ cycleID: String, dayIndex: Int, level: FigureAgeLevel, reason: DailyFigureAge.Reason) -> FigureAgeShadow {
            FigureAgeShadow(
                engineVersion: "test", cycleID: CycleID(cycleID), day: LocalDay(year: 2026, month: 9, day: 10 + dayIndex),
                dayIndex: dayIndex, recordedAt: Fixture.at(day: dayIndex - 2, hour: 7.5), settlementKind: .final, level: level, basis: .history,
                reason: reason, score: nil, night: nil, sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil, percentile: nil,
                historyDays: 40
            )
        }
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let yesterday = record("cycle-before", dayIndex: 1, level: .child, reason: .movement)
        try await harness.store.appendEvent(
            cycleID: "cycle-before", kind: FigureAgeShadow.eventKind, detail: try CanonicalJSON.encode(yesterday),
            at: Fixture.at(day: -1, hour: 7.5)
        )
        try await harness.service.refreshAfterSettlement()
        let without = try await harness.latestSnapshot().snapshot
        #expect(without.base.figureAge == nil && without.base.figureAgeCause == nil, "no record of this morning: no level and no reason")
        #expect(without.figureAgeSetAt == nil)
        #expect(without.base.drawnFigureAge == .child, "and he stays who he was the morning before, whatever day that record says: one may have flown")

        let today = record("cycle-0", dayIndex: 2, level: .old, reason: .lateBedtime)
        try await harness.store.appendEvent(
            cycleID: "cycle-0", kind: FigureAgeShadow.eventKind, detail: try CanonicalJSON.encode(today), at: Fixture.at(day: 0, hour: 7.6)
        )
        try await harness.service.refreshAfterSettlement()
        let snapshot = try await harness.latestSnapshot().snapshot
        #expect(snapshot.base.figureAge == .old && snapshot.base.figureAgeCause == .lateBedtime)
        #expect(snapshot.base.drawnFigureAge == .old && snapshot.base.lastFigureAge == nil)
        #expect(snapshot.figureAgeSetAt == Fixture.at(day: 0, hour: 7.5), "when it was recorded, not when this picture was made")
    }

    /// The usual days a test's scene service is told, and the days it asked for (`usualDay`).
    private actor UsualDays {
        private(set) var asked: [LocalDay] = []
        private var usual: UsualDay?

        init(_ usual: UsualDay?) { self.usual = usual }

        func set(_ newUsual: UsualDay?) { usual = newUsual }

        func read(_ day: LocalDay) -> UsualDay? {
            asked.append(day)
            return usual
        }
    }

    /// SceneEngine 3.15.0: the widget says the day in numbers, the ones Home prints. They are the settlement's own report's beside what is
    /// usual by the insights service, and a refresh every few minutes does not read five weeks of days each time.
    @Test("The day's numbers: the snapshot carries the report's own beside the usual day; the usual is read once a day and settlement, and asked again after a read that failed")
    func dayReadout() async throws {
        let usual = UsualDays(nil)
        let harness = try await Harness(
            actionLines: { _ in ActionLines(now: "出门走 25 分钟", fromEvening: nil, nowAdvice: .walk(minutes: 25)) },
            usualDay: { await usual.read($0) }
        )
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let report = ReportSceneConsistencyTests.report(haze: .complete, tier: .steady)
        try await DailyReportLog.append(report, at: Fixture.at(day: 0, hour: 7.5), store: harness.store)
        try await harness.service.refreshAfterSettlement()
        #expect(try await harness.latestSnapshot().snapshot.base.readout == nil, "the usual day could not be read")
        let failed = await usual.asked.count
        #expect(failed > 0)

        let known = UsualDay(night: UsualNight(hours: 7.6), steps: 5_780, ageYears: 41)
        await usual.set(known)
        try await harness.service.refreshAfterSettlement()
        let expected = try #require(DayReadout(report: report, usual: known, advice: .walk(minutes: 25), isAgeRepeated: false))
        #expect(expected.night?.asleepMinutes == 420 && expected.walkSteps?.typical == 5_800)
        #expect(try await harness.latestSnapshot().snapshot.base.readout == expected)
        let read = await usual.asked
        #expect(read.last == LocalDay(date: Fixture.at(day: 0, hour: 10), calendar: Fixture.calendar))

        harness.clock.advance(by: 600)
        try await harness.service.refreshAfterSettlement()
        #expect(try await harness.latestSnapshot().snapshot.base.readout == expected)
        #expect(await usual.asked.count == read.count, "one read for a day and settlement")
    }

    /// The widget's joke about an age is for its first morning (plan 3.13 (a)).
    @Test("The same age as the morning before, for the same reason: the snapshot says so; with body age off, or for another reason, it does not")
    func repeatedAge() async throws {
        func record(_ cycleID: String, day: Int, reason: DailyFigureAge.Reason) -> FigureAgeShadow {
            FigureAgeShadow(
                engineVersion: "test", cycleID: CycleID(cycleID), day: LocalDay(date: Fixture.at(day: day, hour: 7.5), calendar: Fixture.calendar),
                dayIndex: 40 + day, recordedAt: Fixture.at(day: day, hour: 7.5), settlementKind: .final, level: .old, basis: .history,
                reason: reason, score: nil, night: nil, sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil, percentile: nil,
                historyDays: 40
            )
        }
        for reason in [DailyFigureAge.Reason.sleepLength, .lateBedtime] {
            let harness = try await Harness()
            try await harness.seedNormalDay()
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
            for (cycleID, day, why) in [("cycle-before", -1, reason), ("cycle-0", 0, DailyFigureAge.Reason.sleepLength)] {
                let entry = record(cycleID, day: day, reason: why)
                try await harness.store.appendEvent(
                    cycleID: cycleID, kind: FigureAgeShadow.eventKind, detail: try CanonicalJSON.encode(entry), at: entry.recordedAt
                )
            }
            try await harness.service.refreshAfterSettlement()
            let told: Bool? = try await harness.latestSnapshot().snapshot.base.readout?.isAgeRepeated
            #expect(told == (reason == .sleepLength ? true : nil), "\(reason)")
            var preferences = AppPreferences.load(from: harness.defaults)
            preferences.bodyAgeOptOut = true
            preferences.save(to: harness.defaults)
            try await harness.service.refreshAfterSettlement()
            #expect(try await harness.latestSnapshot().snapshot.base.readout?.isAgeRepeated == nil, "\(reason)")
        }
    }

    @Test("断续活动：最近 20 分钟内有高尔夫锻炼时运动退出宽限 4 桶（识别状态在结束量级的桶上仍保持运动）")
    func intermittentWorkoutExtendsGrace() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        // 07:00–09:50 静止，09:50–10:00 两桶运动量级（进入运动），然后 10:00 起三桶结束量级。
        var steps: [Date: Double] = [:]
        var hr: [Date: Double] = [:]
        for index in 0..<40 {
            let start = Fixture.at(day: 0, hour: 7).addingTimeInterval(Double(index) * 300)
            let exercising = index == 34 || index == 35
            steps[start] = exercising ? 700 : 0
            hr[start] = exercising ? 95 : 60
        }
        await harness.querying.setBucketStatistics(steps, for: .stepCount)
        await harness.querying.setBucketStatistics(hr, for: .heartRate)
        await harness.querying.setWorkouts([WorkoutRecord(
            workoutID: WorkoutID("apple:golf"), start: Fixture.at(day: 0, hour: 9.5), end: Fixture.at(day: 0, hour: 10.2),
            sport: "golf", strain: nil, zoneDurations: [], source: .appleWatch
        )])
        harness.clock.set(Fixture.at(day: 0, hour: 10.3))

        try await harness.service.refreshPosition(reason: .postureOrPosition)

        let state = await harness.service.recognitionState()
        #expect(state.current == .exercising, "断续宽限 20 分钟：3 桶结束量级还没耗尽")
        #expect(state.lastExerciseEnd == nil)
        #expect(await harness.querying.workoutsCallCount == 1, "断续与最近运动结束共用一次锻炼查询")
    }
}
