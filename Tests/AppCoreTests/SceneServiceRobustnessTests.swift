import FocusSession
import Foundation
import HealthKitSource
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 场景服务的边界情形：锁屏、起床时刻过期、栅格对齐、识别状态的并发、HR_base 的 RHR 契约与否定缓存、degraded 去重。
@Suite("场景服务：锁屏、陈旧起床、并发与缓存", .serialized)
struct SceneServiceRobustnessTests {
    typealias Harness = SceneServiceTests.Harness

    /// 7 夜睡眠、周期 cycle-0；今晨 recovery 未打分（无 RHR）、昨天的周期 cycle--1 recovery 已打分 RHR `yesterdayRHR`；临时结算。
    private static func seedProvisionalDay(_ harness: Harness, yesterdayRHR: Double?) async throws {
        for day in -6...0 {
            _ = try await harness.store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: Fixture.at(day: day, hour: 7.5))
        }
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: -1, id: "cycle--1"), fetchedAt: Fixture.at(day: -1, hour: 7.5))
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: 0, id: "cycle-0", isOpen: true), fetchedAt: Fixture.at(day: 0, hour: 7.5))
        if let yesterdayRHR {
            _ = try await harness.store.ingest(recovery: RecoveryRecord(
                cycleID: CycleID("cycle--1"), sleepID: SleepID("sleep--1"), scoreState: .scored, userCalibrating: false,
                restingHeartRate: yesterdayRHR, hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: Fixture.at(day: -1, hour: 7.4)
            ), fetchedAt: Fixture.at(day: -1, hour: 7.5))
        }
        _ = try await harness.store.ingest(recovery: RecoveryRecord(
            cycleID: CycleID("cycle-0"), sleepID: SleepID("sleep-0"), scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: Fixture.at(day: 0, hour: 7.4)
        ), fetchedAt: Fixture.at(day: 0, hour: 7.5))
        try await harness.store.upsertSettlement(try Fixture.settlement(isProvisional: true))
    }

    // MARK: - 锁屏

    @Test("设备锁定：刷新抛 healthDataLocked，不碰 HealthKit、不写快照、不 reload、不落 degraded；解锁后照常")
    func lockedDeviceSkipsSilently() async throws {
        let unlocked = TestFlag(false)
        let harness = try await Harness(protectedDataAvailable: { unlocked.isOn })
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)

        await #expect(throws: AppCoreError.healthDataLocked) {
            try await harness.service.refreshPosition(reason: .postureOrPosition)
        }
        await #expect(throws: AppCoreError.healthDataLocked) {
            try await harness.service.refreshAfterSettlement()
        }
        #expect(try await harness.store.latestSceneSnapshot() == nil, "锁屏时不画线稿快照")
        #expect(await harness.reloader.reloadCount == 0)
        #expect(try await harness.store.events(kind: EventLogEntry.degradedKind).isEmpty)
        #expect(await harness.querying.bucketStatisticsCalls.isEmpty)

        unlocked.set(true)
        try await harness.service.refreshAfterSettlement()
        let (_, snapshot) = try await harness.latestSnapshot()
        #expect(!snapshot.base.sketch.contains(.figureSketch), "解锁后读得到步数，小人不是线稿")
        #expect(await harness.reloader.reloadCount == 1)
    }

    @Test("读到一半才锁屏（开头检查时还解锁）：日内桶抛 protectedDataUnavailable，同样按 healthDataLocked 静默退出——不写线稿快照、不 reload、不落 degraded；解锁后照常")
    func lockedMidReadOfIntradayBucketsSkipsSilently() async throws {
        let harness = try await Harness()   // 开头检查恒为已解锁
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        await harness.querying.setBucketError(HealthSourceError.protectedDataUnavailable)

        await #expect(throws: AppCoreError.healthDataLocked) {
            try await harness.service.refreshPosition(reason: .postureOrPosition)
        }
        await #expect(throws: AppCoreError.healthDataLocked) {
            try await harness.service.refreshAfterSettlement()
        }
        #expect(try await harness.store.latestSceneSnapshot() == nil, "读不到步数也不画线稿快照")
        #expect(await harness.reloader.reloadCount == 0)
        #expect(try await harness.store.events(kind: EventLogEntry.degradedKind).isEmpty)
        #expect(await harness.service.recognitionState() == .initial)

        await harness.querying.setBucketError(nil)
        try await harness.service.refreshAfterSettlement()
        let (_, snapshot) = try await harness.latestSnapshot()
        #expect(!snapshot.base.sketch.contains(.figureSketch))
        #expect(await harness.reloader.reloadCount == 1)
    }

    @Test("读 HR_base 的 14 天桶或 Apple 锻炼时才锁屏：同样静默退出，HR_base 不缓存（解锁后重跑 14 天桶查询）")
    func lockedMidReadOfBaselineOrWorkoutsSkipsSilently() async throws {
        let harness = try await Harness()
        try await Self.seedProvisionalDay(harness, yesterdayRHR: 52)
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
        let windowFloor = Fixture.at(day: 0, hour: 10).addingTimeInterval(-13 * 86_400)
        func baselineQueries() async -> Int {
            await harness.querying.bucketStatisticsCalls.filter { $0.range.lowerBound < windowFloor }.count
        }

        // 当日日内桶读得到，HR_base 的 14 天桶读到一半锁上。
        await harness.querying.setBucketError(HealthSourceError.protectedDataUnavailable, forRangesStartingBefore: windowFloor)
        await #expect(throws: AppCoreError.healthDataLocked) {
            try await harness.service.refreshPosition(reason: .postureOrPosition)
        }
        #expect(await harness.service.heartRateBaseline() == nil, "成本四量现算时撞上锁屏：这次不给")
        #expect(await baselineQueries() > 0)

        // 锻炼查询时锁上（桶都读得到）。
        await harness.querying.setBucketError(nil)
        await harness.querying.setWorkoutError(HealthSourceError.protectedDataUnavailable)
        let beforeUnlock = await baselineQueries()
        await #expect(throws: AppCoreError.healthDataLocked) {
            try await harness.service.refreshPosition(reason: .postureOrPosition)
        }
        #expect(await baselineQueries() == beforeUnlock + 2, "锁屏时没缓存 HR_base：这次重跑了 14 天桶（步数、心率两列）")
        #expect(try await harness.store.latestSceneSnapshot() == nil)
        #expect(await harness.reloader.reloadCount == 0)
        #expect(try await harness.store.events(kind: EventLogEntry.degradedKind).isEmpty)

        // 解锁：HR_base 已在上一轮算出并缓存（RHR 52 + 8），刷新照常。
        await harness.querying.setWorkoutError(nil)
        let beforeRefresh = await baselineQueries()
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(await baselineQueries() == beforeRefresh)
        #expect(await harness.service.heartRateBaseline() == 60)
        #expect(try await harness.store.latestSceneSnapshot() != nil)
        #expect(await harness.reloader.reloadCount == 1)
    }

    // MARK: - 起床时刻

    @Test("起床已超过 20 小时的主睡眠不当今晨：新一夜没进库时，日内桶从当地零点起、预报从今天首个心率样本起")
    func staleWakeFallsBackToLocalMidnight() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        // 次日 06:00：距昨天 07:00 起床 23 小时（结算 22.5 小时前，未到 36 小时的陈旧阈值），昨夜没有新睡眠进库。
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 276, steps: 100, heartRate: 60)
        harness.clock.set(Fixture.at(day: 1, hour: 6))

        try await harness.service.refreshPosition(reason: .postureOrPosition)

        let starts = await harness.intradayQueryStarts(since: Fixture.at(day: 0, hour: 0))
        #expect(!starts.isEmpty)
        #expect(starts.allSatisfy { $0 == Fixture.at(day: 1, hour: 0) }, "昨天的步数不算进今天：\(starts)")
        let (_, snapshot) = try await harness.latestSnapshot()
        #expect(snapshot.weatherTimeline.first?.at == Fixture.at(day: 1, hour: 0), "预报的起床交给今天首个心率样本")
        #expect(AppCoreConstants.Scene.maximumAwakeSpan == 20 * 3_600)
    }

    @Test("日内桶栅格对齐当地日的 5 分钟格：07:03 起床也从 07:00 的格起，不随起床时刻平移")
    func intradayGridIsAlignedToLocalDay() async throws {
        let harness = try await Harness()
        for day in -6...(-1) {
            _ = try await harness.store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: Fixture.at(day: day, hour: 7.5))
        }
        let wake = Fixture.at(day: 0, hour: 7).addingTimeInterval(180)
        _ = try await harness.store.ingest(sleep: SleepRecord(
            sleepID: SleepID("sleep-0"), start: wake.addingTimeInterval(-8 * 3_600), end: wake,
            timezoneOffset: Fixture.offset, isNap: false, scoreState: .scored,
            totalSleepTime: 8 * 3_600 - 600, remTime: nil, slowWaveTime: nil, awakeTime: 600,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: wake
        ), fetchedAt: Fixture.at(day: 0, hour: 7.5))
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: 0, id: "cycle-0", isOpen: true), fetchedAt: Fixture.at(day: 0, hour: 7.5))
        try await harness.store.upsertSettlement(try Fixture.settlement())
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)

        try await harness.service.refreshPosition(reason: .postureOrPosition)

        let starts = await harness.intradayQueryStarts(since: Fixture.at(day: 0, hour: 0))
        #expect(!starts.isEmpty)
        #expect(starts.allSatisfy { $0 == Fixture.at(day: 0, hour: 7) }, "栅格起点 07:00，不是 07:03：\(starts)")
        let (_, snapshot) = try await harness.latestSnapshot()
        #expect(snapshot.weatherTimeline.first?.at == wake, "预报的起床仍是主睡眠 end")
    }

    // MARK: - 识别状态的并发

    @Test("识别状态的读—改—写不跨 await：位置刷新挂在锻炼查询上时并发写入的运动结束不被旧快照覆盖；每次刷新只查一次锻炼")
    func recognitionUpdateIsAtomicAcrossSuspension() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
        // 位置刷新的那一次锻炼查询慢 600 ms；运动结束路径上的查询立即返回。
        await harness.querying.setWorkoutDelays([.milliseconds(600)])
        let end = Fixture.at(day: 0, hour: 9.9)

        async let refresh: Void = harness.service.refreshPosition(reason: .postureOrPosition)
        try await Task.sleep(for: .milliseconds(150))
        try await harness.service.exerciseEnded(at: end)
        try await refresh

        #expect(await harness.service.recognitionState().lastExerciseEnd == end, "运动结束不被位置刷新挂起前读到的旧状态覆盖")
        let stored = ActivityRecognitionStore(defaults: harness.defaults).load()
        #expect(stored.recentThrough == Fixture.at(day: 0, hour: 10).addingTimeInterval(-300))
        #expect(await harness.querying.workoutsCallCount == 2, "两次刷新各查一次锻炼（断续与最近结束共用一次查询）")
    }

    // MARK: - Recognition when the bucket read fails

    @Test("A refresh whose intraday bucket read fails (HR_base still cached) keeps the stored recognition: Home, the widget and the session service stay on the latest posture, not on the final state up to an hour behind")
    func failedBucketReadKeepsRecentRecognition() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        // 07:00–10:00 sitting (0 steps, HR 60), then a walk in the last two buckets (09:50 and 09:55, 150 steps each).
        let dayStart = Fixture.at(day: 0, hour: 7)
        var steps: [Date: Double] = [:]
        var heartRate: [Date: Double] = [:]
        for index in 0..<36 {
            let start = dayStart.addingTimeInterval(Double(index) * 300)
            steps[start] = index >= 34 ? 150 : 0
            heartRate[start] = 60
        }
        await harness.querying.setBucketStatistics(steps, for: .stepCount)
        await harness.querying.setBucketStatistics(heartRate, for: .heartRate)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let walked = ActivityRecognitionStore(defaults: harness.defaults).load()
        #expect(walked.state.current == .sedentary, "the final state is through 08:55")
        #expect(walked.recent?.current == .walking)

        // 10:05: the intraday read fails; HR_base comes from today's cache, so recognition would still run.
        harness.clock.advance(by: 300)
        await harness.querying.setBucketError(FakeFailure(message: "unavailable"))
        try await harness.service.refreshPosition(reason: .postureOrPosition)

        let kept = ActivityRecognitionStore(defaults: harness.defaults).load()
        #expect(kept == walked, "the stored snapshot, its recent pass included, is kept")
        let state = await harness.service.recognitionState()
        #expect(state.current == .walking)
        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(row.generatedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(300))
        #expect(snapshot.base.posture == .walking)
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.sceneRefreshFailedKey) == 1)
    }

    // MARK: - HR_base

    @Test("HR_base 最后一级取近 7 天最晚一个已打分 recovery 的 RHR：今晨 recovery 未打分（临时结算）时用昨天的")
    func baselineUsesLatestScoredRestingHeartRate() async throws {
        let harness = try await Harness()
        try await Self.seedProvisionalDay(harness, yesterdayRHR: 52)
        // 只有今天的 36 个静止桶：14 天 / 7 天窗都不够 → 回退到睡眠 RHR + 8。
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)

        #expect(await harness.service.heartRateBaseline() == 60)
    }

    @Test("HR_base 不可得的否定结果按（当地日、结算周期）缓存：同一天同一结算不再重跑 14 天桶查询、degraded 只落一行；结算换了就重算")
    func unavailableBaselineIsCachedPerSettlement() async throws {
        let harness = try await Harness()
        try await Self.seedProvisionalDay(harness, yesterdayRHR: nil)
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
        let windowFloor = Fixture.at(day: 0, hour: 10).addingTimeInterval(-13 * 86_400)
        func baselineQueries() async -> Int {
            await harness.querying.bucketStatisticsCalls.filter { $0.range.lowerBound < windowFloor }.count
        }

        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(await baselineQueries() == 2, "步数、心率两列各一次")
        harness.clock.advance(by: 600)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(await baselineQueries() == 2, "同一天同一结算：否定结果命中缓存")
        #expect(await harness.service.recognitionState() == .initial, "没有 HR_base，识别不推进")
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.baselineUnavailableKey) == 1)

        // 新的结算周期（今晨 recovery 打完分）：重算，RHR 50 + 8。
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: 1, id: "cycle-1", isOpen: true), fetchedAt: Fixture.at(day: 0, hour: 10.2))
        _ = try await harness.store.ingest(recovery: RecoveryRecord(
            cycleID: CycleID("cycle-1"), sleepID: SleepID("sleep-0"), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 50, hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: Fixture.at(day: 0, hour: 10.2)
        ), fetchedAt: Fixture.at(day: 0, hour: 10.2))
        try await harness.store.upsertSettlement(try Fixture.settlement(cycleID: "cycle-1", settledAt: Fixture.at(day: 0, hour: 10.2)))
        harness.clock.advance(by: 600)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(await baselineQueries() == 4)
        #expect(await harness.service.heartRateBaseline() == 58)
    }

    // MARK: - degraded 去重

    @Test("degraded 每个键每个当地日只落一行：HealthKit 持续读不到、reload 持续被 10 分钟间隔挡住，都只记第一次；次日再记")
    func degradedEventsAreDedupedPerLocalDay() async throws {
        let harness = try await Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)

        try await harness.service.refreshPosition(reason: .postureOrPosition)   // 放行
        for round in 1...3 {
            harness.clock.advance(by: 120)
            // Each round the figure moves visibly (40 steps more per bucket), so only the 10-minute spacing stops the reload.
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50 + 40 * Double(round), heartRate: 60)
            try await harness.service.refreshPosition(reason: .postureOrPosition)   // 10 分钟内：被挡
        }
        #expect(await harness.reloader.reloadCount == 1)
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.reloadBudgetExceededKey) == 1)

        await harness.querying.setBucketError(FakeFailure(message: "未授权"))
        for _ in 0..<3 {
            harness.clock.advance(by: 60)
            try await harness.service.refreshPosition(reason: .postureOrPosition)
        }
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.sceneRefreshFailedKey) == 1)

        harness.clock.set(Fixture.at(day: 1, hour: 10))
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.sceneRefreshFailedKey) == 2, "新的当地日再记一行")
    }

    @Test("并发的刷新同时撞上同一个降级（手表一次同步同时交付心率与锻炼）：当日仍只落一行（跨组核验第 8 条）")
    func concurrentRefreshesRecordOneDegradationPerDay() async throws {
        for _ in 0..<10 {
            let harness = try await Harness()
            try await harness.seedNormalDay()
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)
            await harness.querying.setBucketError(FakeFailure(message: "未授权"))

            // heartRate 交付走位置刷新，workoutType 交付走 exerciseEnded，两条路径不经场景刷新合并，在场景服务里并发。
            async let position: Void = harness.service.refreshPosition(reason: .postureOrPosition)
            async let exercise: Void = harness.service.exerciseEnded(at: Fixture.at(day: 0, hour: 9.5))
            _ = try await (position, exercise)

            #expect(try await harness.degradedCount(key: AppCoreConstants.Events.sceneRefreshFailedKey) == 1)
        }
    }

    // MARK: - A settlement without a ladder

    @Test("A settlement without a ladder (restored from an older backup) draws with the reference ladder instead of failing, at the position a settlement carrying that ladder gets; a ladder that is there but does not decode still throws")
    func settlementWithoutLadderDrawsWithReferenceLadder() async throws {
        var bare = try Fixture.settlement()
        bare.ladderPayload = Data()
        let withoutLadder = try await Harness()
        try await withoutLadder.seedNormalDay(settlement: bare)
        await withoutLadder.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        try await withoutLadder.service.refreshAfterSettlement()
        let drawn = try await withoutLadder.latestSnapshot().snapshot
        #expect(drawn.base.position > 0)
        #expect(await withoutLadder.reloader.reloadCount == 1)

        // The reference ladder for this morning's main sleep (sleep-0, the settled one).
        let reference = try SceneInputsBuilder.referenceLadder(totalSleepTime: Fixture.sleep(endDay: 0).totalSleepTime)
        let withReference = try await Harness()
        try await withReference.seedNormalDay(settlement: try Fixture.settlement(ladder: reference))
        await withReference.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        try await withReference.service.refreshAfterSettlement()
        let expected = try await withReference.latestSnapshot().snapshot
        #expect(drawn.base.position == expected.base.position)

        var broken = try Fixture.settlement()
        broken.ladderPayload = Data("not a ladder".utf8)
        #expect(throws: AppCoreError.ladderUndecodable) {
            _ = try SceneInputsBuilder.ladder(settlement: broken, totalSleepTime: nil)
        }
    }
}
