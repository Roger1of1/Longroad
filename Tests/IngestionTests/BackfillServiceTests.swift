import Foundation
import HealthKitSource
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 规格 11.3 首次启动回填：假 WHOOP 单页源 + 假 HealthKit 喂 100 天合成历史（窗内 90 天），内存库，假引擎。
///
/// 时刻：now = 第 100 天 07:30，回填窗 = [第 10 天 07:30, now)。窗内周期是第 10–99 天（90 个，第 99 天进行中），
/// 睡眠是 90 条主睡眠 + 30 条小睡（5 页），recovery 90 条（4 页），周期 4 页，锻炼（阶段 4 收口；合成历史缺省没有锻炼）1 页空页
/// → 14 次请求；已闭合周期 89 个 → 89 条日聚合。
@Suite("首次启动回填（规格 11.3）", .serialized)
struct BackfillServiceTests {

    static let now = EngineFixtures.date(day: 100, hour: 7.5)
    static let windowStart = EngineFixtures.date(day: 10, hour: 7.5)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func service(
        whoop: FakeBackfillWhoop, store: VitalsStore, health: FakeBackfillHealth,
        now: @escaping @Sendable () -> Date = { BackfillServiceTests.now }
    ) -> BackfillService {
        BackfillService(whoop: whoop, store: store, health: health, now: now)
    }

    private func all(_ store: VitalsStore) async throws -> (cycles: Int, sleeps: Int, recoveries: Int, dailies: Int) {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        return (
            cycles.count,
            try await store.sleeps(from: .distantPast, to: .distantFuture).count,
            try await store.recoveries(forCycles: cycles.map(\.cycleID)).count,
            try await store.appleDailies(from: .distantPast, to: .distantFuture).count
        )
    }

    // MARK: - 一次跑完

    @Test("90 天合成数据一次跑完：四类资源逐页落库（锻炼在周期之后）、每个已闭合周期一条日聚合（并发 ≤ 4）、引擎全量重放一次、落一条摘要事件")
    func completesInOneRun() async throws {
        let store = try makeStore()
        // 隔天一次锻炼：窗内第 11、13、…、99 天 18:00，共 45 条（2 页）。
        let whoop = FakeBackfillWhoop(.days(0..<100, workoutEvery: 2))
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: health)

        #expect(await service.blocksCatchUp(), "空库：回填未完成前挡住追赶")
        let result = await service.run(engine: engine)
        guard case .completed(let event) = result else {
            Issue.record("应一次跑完，实际 \(result)")
            return
        }
        #expect(result.requiresResettlement)

        // 摘要：拉了多少、用了多少请求。
        #expect(event.windowStart == Self.windowStart)
        #expect(event.windowEnd == Self.now)
        #expect(event.cycles == 90)
        #expect(event.sleeps == 120)
        #expect(event.naps == 30)
        #expect(event.recoveries == 90)
        #expect(event.workouts == 45)
        #expect(event.appleDailies == 89)
        #expect(event.appleDailiesUnavailable == 0)
        #expect(event.appleDailiesFailed == 0)
        #expect(event.requestsUsed == 15)
        #expect(event.requestAllotment == 20)
        #expect(event.truncatedResources.isEmpty)
        #expect(event.historyChanged)
        #expect(event.replayedUpTo == "99")
        #expect(event.runs == 1)

        // 请求：先睡眠、再 recovery、再周期、最后锻炼，窗口固定，游标逐页推进。
        let calls = await whoop.calls
        let expectedOrder: [BackfillResource] = Array(repeating: .sleeps, count: 5)
            + Array(repeating: .recoveries, count: 4) + Array(repeating: .cycles, count: 4) + Array(repeating: .workouts, count: 2)
        #expect(calls.map(\.resource) == expectedOrder)
        #expect(calls.allSatisfy { $0.start == Self.windowStart && $0.end == Self.now })
        #expect(await whoop.calls(for: .sleeps).map(\.nextToken) == [nil, "sleeps-25", "sleeps-50", "sleeps-75", "sleeps-100"])
        #expect(await whoop.calls(for: .workouts).map(\.nextToken) == [nil, "workouts-25"])
        #expect(try await store.whoopWorkouts(from: .distantPast, to: .distantFuture).count == 45)

        // 库：90 周期、120 睡眠、90 recovery、89 日聚合。
        let counts = try await all(store)
        #expect(counts.cycles == 90)
        #expect(counts.sleeps == 120)
        #expect(counts.recoveries == 90)
        #expect(counts.dailies == 89)

        // HealthKit：每个已闭合周期查一次，同时在飞的不超过 4 个（且确实并发了）。
        #expect(await health.calls.count == 89)
        #expect(await health.maxInFlight <= BackfillPlanner.healthConcurrency)
        #expect(await health.maxInFlight >= 2)

        // 引擎：只全量重放一次，目标 = 最后一个已闭合周期（进行中的周期留给结算），不带 earliestChange。
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true)])
        #expect(await engine.earliestChanges == [nil])

        // 事件表：一条 backfill 摘要，与返回值同一份。
        let events = try await store.events(kind: BackfillService.eventKind)
        #expect(events.count == 1)
        #expect(try JSONDecoder().decode(BackfillEvent.self, from: try #require(events.first).detail) == event)
        #expect(await service.progress()?.phase == .completed)

        // 完成之后：不再拉、不再重放，追赶放行。
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await whoop.calls.count == 15)
        #expect(await engine.calls.count == 1)
        #expect(await service.blocksCatchUp() == false)
    }

    // MARK: - 断点续拉

    @Test("断点续拉：睡眠第 3 页限流 → 停在页边界、存下游标与暂停时刻；重置前再触发不发请求；进程回收后新实例从游标接着拉，不重拉已拉的页")
    func resumesFromCursorAfterRateLimit() async throws {
        let store = try makeStore()
        let clock = SteppingClock(Self.now)
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.fail(.sleeps, onCall: 3, with: .rateLimited(resetAfter: 60))
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let first = service(whoop: whoop, store: store, health: health, now: { clock.now })

        guard case .inProgress(let paused) = await first.run(engine: engine) else {
            Issue.record("限流后应停在进行中")
            return
        }
        #expect(paused.phase == .whoop)
        #expect(paused.sleeps.pages == 2)
        #expect(paused.sleeps.nextToken == "sleeps-50")
        #expect(paused.pausedUntil == Self.now.addingTimeInterval(60))
        #expect(paused.issue == .whoopRateLimited)
        #expect(paused.requestsUsed == 3, "两页成功 + 一次 429")
        #expect(try await all(store).sleeps == 50, "拉到的两页已落库")
        #expect(await engine.calls.isEmpty)
        #expect(await first.blocksCatchUp())

        clock.advance(by: 30)
        guard case .inProgress = await first.run(engine: engine) else {
            Issue.record("重置之前应仍在进行中")
            return
        }
        #expect(await whoop.calls.count == 3, "限流重置之前不发请求")

        clock.advance(by: 31)
        let second = service(whoop: whoop, store: store, health: health, now: { clock.now })
        guard case .completed(let event) = await second.run(engine: engine) else {
            Issue.record("重置之后应接着拉完")
            return
        }
        #expect(await whoop.calls(for: .sleeps).map(\.nextToken) == [nil, "sleeps-25", "sleeps-50", "sleeps-50", "sleeps-75", "sleeps-100"])
        #expect(await whoop.calls.allSatisfy { $0.start == Self.windowStart && $0.end == Self.now }, "窗口在拉到第一页时定下，此后不变")
        #expect(event.requestsUsed == 15)
        #expect(event.sleeps == 120)
        #expect(event.runs == 3)
        #expect(event.elapsedSeconds == 61)
        #expect(try await all(store).sleeps == 120)
        #expect(await engine.calls.count == 1)
    }

    @Test("每页落库之后立即写回进度：请求在飞时进程被回收，库里的进度停在上一页之后，新进程从那里接着拉")
    func progressIsPersistedAfterEveryPage() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.hold(.recoveries, onCall: 2)
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())
        let running = Task { await service.run(engine: FakeEngine()) }
        for _ in 0..<2_000 where !(await whoop.isHolding) {
            try await Task.sleep(for: .milliseconds(1))
        }
        #expect(await whoop.isHolding)

        // 「新进程」只看库：睡眠 5 页已拉完，recovery 第 1 页已落、游标指向第 2 页。
        let stored = try #require(try await store.loadState(featureKey: BackfillService.featureKey))
        let progress = try JSONDecoder().decode(BackfillProgress.self, from: stored.data)
        #expect(progress.sleeps.isDone)
        #expect(progress.sleeps.pages == 5)
        #expect(progress.recoveries.pages == 1)
        #expect(progress.recoveries.nextToken == "recoveries-25")
        #expect(progress.requestsUsed == 6)

        await whoop.release()
        guard case .completed = await running.value else {
            Issue.record("放行后应跑完")
            return
        }
    }

    @Test("瞬时失败：不暂停，停在页边界；下一次触发从同一游标重试")
    func transientFailureRetriesSamePage() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.fail(.recoveries, onCall: 2, with: .transient)
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())

        guard case .inProgress(let progress) = await service.run(engine: FakeEngine()) else {
            Issue.record("瞬时失败后应停在进行中")
            return
        }
        #expect(progress.issue == .whoopTransient)
        #expect(progress.pausedUntil == nil)
        #expect(progress.sleeps.isDone)
        #expect(progress.recoveries.pages == 1)
        #expect(progress.requestsUsed == 6, "瞬时失败不计请求")

        guard case .completed = await service.run(engine: FakeEngine()) else {
            Issue.record("第二次应跑完")
            return
        }
        #expect(await whoop.calls(for: .recoveries).map(\.nextToken) == [nil, "recoveries-25", "recoveries-25", "recoveries-50", "recoveries-75"])
    }

    @Test("网络层失败（离线、超时、5xx）不计入连续失败：离线期间反复触发不丢游标、不放弃，网络恢复后从原游标接着拉完、不截断")
    func networkFailuresNeverResetOrAbandon() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        // recovery 第 2 页起连着 8 次触发都在离线（地铁、航班上每次解锁都是一次触发）。
        for call in 2...9 { await whoop.fail(.recoveries, onCall: call, with: .transient) }
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())

        for attempt in 1...8 {
            guard case .inProgress(let progress) = await service.run(engine: engine) else {
                Issue.record("离线的第 \(attempt) 次触发应停在进行中")
                return
            }
            #expect(progress.failureStreak == 0, "网络层失败说明不了游标坏了")
            #expect(progress.recoveries.nextToken == "recoveries-25", "游标一直留着")
            #expect(progress.recoveries.isTruncated == false)
            #expect(progress.issue == .whoopTransient)
        }
        guard case .completed(let event) = await service.run(engine: engine) else {
            Issue.record("网络恢复后应接着拉完")
            return
        }
        #expect(event.truncatedResources.isEmpty)
        #expect(event.recoveries == 90)
        #expect(event.cycles == 90)
        // Typed steps: the compiler was slow on the array arithmetic inside the macro (the type-check guard).
        var expectedTokens: [String?] = [nil]
        expectedTokens += Array(repeating: "recoveries-25", count: 9)
        expectedTokens += ["recoveries-50", "recoveries-75"]
        let recoveryTokens: [String?] = await whoop.calls(for: .recoveries).map(\.nextToken)
        #expect(recoveryTokens == expectedTokens)
        #expect(await engine.calls.count == 1)
    }

    @Test("WHOOP 连续拒绝同一处（4xx、解不开）：第 3 次丢掉游标从最新一页重拉；第 6 次只放弃这一类（记截断），后面的资源照拉，回填照样完成并重放")
    func rejectedCursorIsResetThenResourceAbandoned() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        // recovery 第 2 页起一直被拒（游标过期、或属于断开前的另一个账号——WHOOP 回 4xx）。
        for call in 2...7 { await whoop.fail(.recoveries, onCall: call, with: .rejected) }
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())

        for attempt in 1...2 {
            guard case .inProgress(let progress) = await service.run(engine: engine) else {
                Issue.record("第 \(attempt) 次应停在进行中")
                return
            }
            #expect(progress.failureStreak == attempt)
            #expect(progress.issue == .whoopRejected)
            #expect(progress.recoveries.nextToken == "recoveries-25", "前两次照原游标重试")
        }
        guard case .inProgress(let reset) = await service.run(engine: engine) else {
            Issue.record("第 3 次应停在进行中")
            return
        }
        #expect(reset.recoveries.nextToken == nil, "第 3 次被拒后丢掉游标")
        for _ in 4...5 { _ = await service.run(engine: engine) }
        guard case .completed(let event) = await service.run(engine: engine) else {
            Issue.record("第 6 次被拒后应放弃 recovery 这一类、接着拉周期并完成")
            return
        }
        #expect(event.truncatedResources == ["recoveries"], "只截断坏掉的那一类")
        #expect(await whoop.calls(for: .recoveries).map(\.nextToken) == [nil, "recoveries-25", "recoveries-25", "recoveries-25", nil, nil, nil])
        #expect(await whoop.calls(for: .cycles).count == 4, "周期照拉：放弃 recovery 不连累后面的资源")
        #expect(event.cycles == 90)
        #expect(event.recoveries == 25)
        #expect(event.replayedUpTo == "99")
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true)])
        #expect(await service.blocksCatchUp() == false)
    }

    @Test("等 WHOOP 连接的那几天不算进回填窗：一页都还没拉到之前，每次运行把窗口对齐到这次运行的时刻")
    func windowIsAnchoredWhenFetchingActuallyStarts() async throws {
        let store = try makeStore()
        let clock = SteppingClock(Self.now.addingTimeInterval(-10 * 86_400))
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.setStandingError(.notConnected)
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth(), now: { clock.now })

        // 首启引导里点了「稍后再连」：前台触发照样开了回填，停在等连接。
        guard case .inProgress(let waiting) = await service.run(engine: FakeEngine()) else {
            Issue.record("未连接应停在进行中")
            return
        }
        #expect(waiting.windowEnd == clock.now)
        let callsWhileWaiting = await whoop.calls.count

        // 十天后才连上 WHOOP：窗口 = 连上那一刻往前 90 天，不是第一次判定往前 90 天（否则前 10 天白拉、近 10 天留给追赶）。
        clock.advance(by: 10 * 86_400)
        await whoop.setStandingError(nil)
        guard case .completed(let event) = await service.run(engine: FakeEngine()) else {
            Issue.record("连上之后应跑完")
            return
        }
        #expect(event.windowStart == Self.windowStart)
        #expect(event.windowEnd == Self.now)
        #expect(await whoop.calls.dropFirst(callsWhileWaiting).allSatisfy { $0.start == Self.windowStart && $0.end == Self.now })
        #expect(event.cycles == 90)
        #expect(event.elapsedSeconds == 0, "历时从真正开始拉 WHOOP 算起")
        #expect(event.runs == 2)
    }

    @Test("全量重放连续失败 3 次：不再等，按没有重放完成（放开追赶；下一次结算的引擎会因行错位自己全量重放）")
    func replayGivesUpAfterThreeFailures() async throws {
        let store = try makeStore()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: FakeBackfillHealth())
        let broken = FakeEngine(error: FakeHealthFailure(message: "引擎坏了"))
        for _ in 1...2 {
            guard case .inProgress = await service.run(engine: broken) else {
                Issue.record("前两次失败应停在重放阶段")
                return
            }
        }
        guard case .completed(let event) = await service.run(engine: broken) else {
            Issue.record("第 3 次失败后应不再等")
            return
        }
        #expect(event.replayedUpTo == nil)
        #expect(event.historyChanged)
        #expect(await broken.calls.count == 3)
        #expect(await service.blocksCatchUp() == false)
    }

    @Test("WHOOP 未连接：零请求计数，停在 WHOOP 阶段等连接")
    func notConnectedWaits() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.setStandingError(.notConnected)
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())
        guard case .inProgress(let progress) = await service.run(engine: FakeEngine()) else {
            Issue.record("未连接应停在进行中")
            return
        }
        #expect(progress.phase == .whoop)
        #expect(progress.issue == .whoopNotConnected)
        #expect(progress.requestsUsed == 0)

        await whoop.setStandingError(nil)
        guard case .completed = await service.run(engine: FakeEngine()) else {
            Issue.record("连上之后应跑完")
            return
        }
    }

    // MARK: - 预算

    @Test("预算：每类资源有页数上限；小睡多到超过 8 页时睡眠截断、一天两练超过 4 页时锻炼截断，都标记，其余照拉，成功请求 ≤ 20")
    func pageCapsTruncateAndBoundRequests() async throws {
        let store = try makeStore()
        // 窗内睡眠 = 90 主睡眠 + 90 小睡 + 90 额外小睡 = 270 条，要 11 页；锻炼每天两次 = 180 条，要 8 页。
        var dataset = BackfillDataset.days(0..<100, napEvery: 1, extraNapsPerDay: 1, workoutEvery: 1)
        dataset.workouts += (0..<100).map { BackfillDataset.workout(day: $0 + 1, hour: 7, id: "m\($0 + 1)") }
        let whoop = FakeBackfillWhoop(dataset)
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())

        guard case .completed(let event) = await service.run(engine: FakeEngine()) else {
            Issue.record("截断也算完成")
            return
        }
        #expect(event.requestsUsed == BackfillPlanner.requestAllotment)
        #expect(event.truncatedResources == ["sleeps", "workouts"])
        #expect(event.sleeps == 200)
        #expect(event.workouts == 100)
        #expect(await whoop.calls(for: .workouts).count == 4)
        #expect(event.recoveries == 90)
        #expect(event.cycles == 90)
        #expect(await whoop.calls(for: .sleeps).count == 8)
        // 截掉的是最早的睡眠（降序分页）：最早那些天配不到主睡眠，日聚合记「不可用」，总数不变。
        #expect(event.appleDailies + event.appleDailiesUnavailable == 89)
        #expect(event.appleDailiesUnavailable > 0)
    }

    // MARK: - 已有历史

    @Test("换机导入过（库里有开始早于 now − 83 天的周期）：不回填（周期、睡眠、recovery 零请求）、不挡追赶，决定落库后不再重判；锻炼单独补拉一次（窗口对齐到那次运行）")
    func existingHistorySkipsBackfill() async throws {
        let store = try makeStore()
        let fetchedAt = EngineFixtures.date(day: 200)
        // 门槛 = now − 83 天 = 第 17 天 07:30；第 16 天 23:00 开始的周期早于它。
        _ = try await store.ingest(cycle: EngineFixtures.cycle(day: 16), fetchedAt: fetchedAt)
        let whoop = FakeBackfillWhoop(.days(0..<100))
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())

        #expect(await service.blocksCatchUp() == false)
        #expect(await service.run(engine: engine) == .notNeeded)
        #expect(await whoop.calls.isEmpty, "判定那一次不发请求")
        // 之后的触发：锻炼补拉（导入的备份若出自加锻炼之前，里面没有锻炼），一页空页就拉完；其余三类不碰。
        #expect(await service.run(engine: engine) == .notNeeded)
        #expect(await service.run(engine: engine) == .notNeeded)
        #expect(await whoop.calls.map(\.resource) == [.workouts])
        #expect(await whoop.calls.allSatisfy { $0.start == Self.windowStart && $0.end == Self.now })
        #expect(await engine.calls.isEmpty)
        #expect(await service.progress()?.phase == .notNeeded)
        #expect(await service.progress()?.workoutsPending == false)
        #expect(try await store.events(kind: BackfillService.eventKind).isEmpty)
        #expect(await service.blocksCatchUp() == false)
    }

    @Test("门槛边界：最早的周期恰好在 now − 83 天（不早于门槛）→ 仍回填")
    func thresholdBoundaryStillBackfills() async throws {
        let store = try makeStore()
        let threshold = BackfillPlanner.coverageThreshold(now: Self.now)
        let boundary = CycleRecord(
            cycleID: CycleID("edge"), start: threshold, end: threshold.addingTimeInterval(86_400), timezoneOffset: 0,
            strain: 10, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
        _ = try await store.ingest(cycle: boundary, fetchedAt: Self.now)
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: FakeBackfillHealth())
        #expect(await service.blocksCatchUp())
    }

    @Test("库里只有最近几天（日常路径拉进来的页、或旧版本装机后跑了几天）：照样回填，与已有的记录重叠处不算变化")
    func recentDaysOnlyStillBackfills() async throws {
        let store = try makeStore()
        let dataset = BackfillDataset.days(0..<100)
        let fetchedAt = Self.now
        for cycle in dataset.cycles where cycle.start >= EngineFixtures.date(day: 95) {
            _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt)
        }
        let service = service(whoop: FakeBackfillWhoop(dataset), store: store, health: FakeBackfillHealth())
        #expect(await service.blocksCatchUp())
        guard case .completed(let event) = await service.run(engine: FakeEngine()) else {
            Issue.record("应跑完")
            return
        }
        #expect(event.cycles == 90, "拉到的条数，含库里已有的 5 条")
        #expect(try await all(store).cycles == 90)
    }

    // MARK: - HealthKit 部分

    @Test("锁屏：WHOOP 部分照拉完，HealthKit 部分延后（不重放、不完成、仍挡追赶）；解锁后下一次触发只补日聚合，再重放一次并完成")
    func lockedHealthDefersDailies() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        let health = FakeBackfillHealth(locked: true)
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: health)

        guard case .inProgress(let progress) = await service.run(engine: engine) else {
            Issue.record("锁屏时应停在进行中")
            return
        }
        #expect(progress.phase == .health)
        #expect(progress.issue == .healthLocked)
        #expect(try await all(store).cycles == 90)
        #expect(try await all(store).dailies == 0)
        #expect(await engine.calls.isEmpty)
        #expect(await service.blocksCatchUp())
        #expect(await health.calls.count <= BackfillPlanner.healthConcurrency, "第一批读不到就不再发新的查询")

        await health.setLocked(false)
        guard case .completed(let event) = await service.run(engine: engine) else {
            Issue.record("解锁后应跑完")
            return
        }
        #expect(event.appleDailies == 89)
        #expect(await whoop.calls.count == 14, "WHOOP 部分不重拉")
        #expect(await engine.calls.count == 1)
        #expect(try await all(store).dailies == 89)
    }

    /// 实地核对 1 之后的库：来源分类重读已经做过（阶段 7 Task 4 起连同补充字段重读）。只测另外两项修订时用它隔离开——否则下一次触发
    /// 先把全部日聚合整条重读一遍，调用次数与返回的计数都混进这一项（它们自己的行为见「来源分类重读」「补充字段重读」几个用例）。
    private func markAppleSourcesRevised(_ store: VitalsStore) async throws {
        let stored = try #require(try await store.loadState(featureKey: BackfillService.featureKey))
        var progress = try JSONDecoder().decode(BackfillProgress.self, from: stored.data)
        progress.appleSourceRevision = BackfillPlanner.appleSourceRevision
        progress.appleFieldsRevision = BackfillPlanner.appleFieldsRevision
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.saveState(
            featureKey: BackfillService.featureKey, payload: encoder.encode(progress), engineVersion: stored.engineVersion, at: .distantPast
        )
    }

    /// 补充字段重读（阶段 7 Task 4）已经做过：只测来源分类重读的断点时用它隔离开。
    private func markAppleFieldsRevised(_ store: VitalsStore) async throws {
        let stored = try #require(try await store.loadState(featureKey: BackfillService.featureKey))
        var progress = try JSONDecoder().decode(BackfillProgress.self, from: stored.data)
        progress.appleFieldsRevision = BackfillPlanner.appleFieldsRevision
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.saveState(
            featureKey: BackfillService.featureKey, payload: encoder.encode(progress), engineVersion: stored.engineVersion, at: .distantPast
        )
    }

    // MARK: - 白天窗口径修订（2026-09-24：18 h 上限）

    /// 第 50 天周期（"51"）在旧口径下的多日窗：[第 51 天 07:00, 第 52 天 23:00)，40 h、两个白天的步数累加。
    /// 版本戳第 99 天：晚于回填落的那条（窗口终点第 51 天 23:00），才盖得上去（库按戳拒收乱序的旧版本）；
    /// 随后的重拉把假 HealthKit 的戳设到 now，再盖回来。
    private static func staleDaily() -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("51"),
            windowStart: EngineFixtures.date(day: 51, hour: 7), windowEnd: EngineFixtures.date(day: 52, hour: 23),
            steps: 16_000, walkingSpeed: 1.3, vo2Max: nil, standHours: 22, heartSampleCount: 280,
            fetchedAt: EngineFixtures.date(day: 99)
        )
    }

    @Test("白天窗口径修订：回填完成后的下一次触发，把窗口与现行不同的日聚合按现行窗重拉、全量重放一次、作废本周周更、要求重结算；记下修订版本后不再做")
    func completedBackfillRevisesStaleDailyWindows() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        try await markAppleSourcesRevised(store)
        // 旧版本落库的多日窗（真机上 2026-09-24 之前跑过的回填与日常结算）。
        #expect(try await store.ingest(appleDaily: Self.staleDaily(), fetchedAt: Self.now) != .unchanged)
        await health.setFetchStamp(Self.now)
        try await store.saveState(featureKey: AgeService.weeklyFeatureKey, payload: Data("{}".utf8), engineVersion: "x", at: Self.now)
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .revisedDailies(windows: 1, restingHeartRates: 0))
        #expect(BackfillRunResult.revisedDailies(windows: 1, restingHeartRates: 0).requiresResettlement)
        #expect(Array(await health.calls.dropFirst(queriedBefore)) == [CycleID("51")], "只重拉窗口不同的那一条")
        let revised = try #require(try await store.appleDailies(from: .distantPast, to: .distantFuture).first { $0.cycleID == CycleID("51") })
        #expect(revised.windowStart == EngineFixtures.date(day: 51, hour: 7))
        #expect(revised.windowEnd == EngineFixtures.date(day: 51, hour: 23))
        #expect(revised.coversSingleWakingDay)
        #expect(await engine.calls == [
            FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true), FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true),
        ])
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) == nil)
        let progress = try #require(await service.progress())
        #expect(progress.phase == .completed)
        #expect(progress.dailyWindowRevision == BackfillPlanner.dailyWindowRevision)
        #expect(progress.dailyWindowsRevised == 1)

        // 修订过了：再触发什么也不做。
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queriedBefore + 1)
        #expect(await engine.calls.count == 2)
    }

    @Test("白天窗口径修订遇锁屏或没有引擎：已读到的落库、不写修订版本；解锁、有了引擎后只补没做完的那一步")
    func dailyWindowRevisionResumes() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        try await markAppleSourcesRevised(store)
        #expect(try await store.ingest(appleDaily: Self.staleDaily(), fetchedAt: Self.now) != .unchanged)
        await health.setFetchStamp(Self.now)

        await health.setLocked(true)
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await service.progress()?.dailyWindowRevision == nil)
        #expect(await engine.calls.count == 1)

        // 解锁但档案缺失（没有引擎）：重拉落库、记「待重放」，不写修订版本。
        await health.setLocked(false)
        #expect(await service.run(engine: nil) == .alreadyCompleted)
        let pending = try #require(await service.progress())
        #expect(pending.dailyWindowRevision == nil)
        #expect(pending.dailyWindowReplayPending == true)
        let queried = await health.calls.count

        // 有了引擎：不再重拉（窗口已是现行的），只补一次全量重放。
        #expect(await service.run(engine: engine) == .revisedDailies(windows: 1, restingHeartRates: 0))
        #expect(await health.calls.count == queried)
        #expect(await engine.calls.count == 2)
        #expect(await service.progress()?.dailyWindowRevision == BackfillPlanner.dailyWindowRevision)
    }

    // MARK: - 日间静息心率补拉（阶段 4 收口）

    /// 阶段 4 之前的版本落库的日聚合：窗口与现行相同，没有日间 RHR。版本戳第 99 天（晚于回填落的那条，才盖得上去）。
    private static func legacyDaily(day: Int) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("\(day + 1)"),
            windowStart: EngineFixtures.date(day: day + 1, hour: 7), windowEnd: EngineFixtures.date(day: day + 1, hour: 23),
            steps: 8_000, walkingSpeed: 1.3, vo2Max: nil, standHours: 11, heartSampleCount: 140,
            fetchedAt: EngineFixtures.date(day: 99)
        )
    }

    private func dailies(_ store: VitalsStore) async throws -> [CycleID: AppleDailyRecord] {
        Dictionary(
            try await store.appleDailies(from: .distantPast, to: .distantFuture).map { ($0.cycleID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    @Test("日间 RHR 补拉：阶段 4 之前装机回填的库（日聚合全没有 RHR），下一次触发把窗内 89 条按原窗口各重拉一次、全量重放一次、要求重结算；记下版本后不再拉")
    func completedBackfillRefillsMissingRestingHeartRates() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        // 旧版本：HealthKit 那一步不取日间 RHR。
        await health.setRestingHeartRate(nil)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        try await markAppleSourcesRevised(store)
        #expect(try await dailies(store).values.allSatisfy { $0.restingHeartRate == nil })
        // 升级到阶段 4：读得到 RHR 终值；重拉的版本戳是此刻。
        await health.setRestingHeartRate(58)
        await health.setFetchStamp(Self.now)
        try await store.saveState(featureKey: AgeService.weeklyFeatureKey, payload: Data("{}".utf8), engineVersion: "x", at: Self.now)
        let windowsBefore = try await dailies(store).mapValues { $0.windowStart..<$0.windowEnd }
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .revisedDailies(windows: 0, restingHeartRates: 89))
        #expect(BackfillRunResult.revisedDailies(windows: 0, restingHeartRates: 89).requiresResettlement)
        let refilled = Array(await health.calls.dropFirst(queriedBefore))
        #expect(refilled.count == 89 && Set(refilled).count == 89, "每条重拉一次")
        let after = try await dailies(store)
        #expect(after.values.allSatisfy { $0.restingHeartRate == 58 })
        #expect(after.mapValues { $0.windowStart..<$0.windowEnd } == windowsBefore, "按原窗口重拉")
        #expect(await engine.calls == [
            FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true), FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true),
        ])
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) == nil)
        let progress = try #require(await service.progress())
        #expect(progress.restingHeartRateRevision == BackfillPlanner.restingHeartRateRevision)
        #expect(progress.restingHeartRatesRevised == 89)
        #expect(progress.dailyWindowReplayPending == nil)

        // 只做一次：之后的触发不再拉、不再重放。
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queriedBefore + 89)
        #expect(await engine.calls.count == 2)
    }

    @Test("日间 RHR 补拉只拉窗内缺 RHR 的：已有 RHR 的、回填窗之外的都不拉；窗口口径修订先做（它重拉的那条已带上 RHR，不拉第二遍），两项有变化只重放一次")
    func refillSkipsRecordsWithRestingHeartRate() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        try await markAppleSourcesRevised(store)
        // 回填落的 89 条都有 RHR；另有三条旧记录：窗内一条旧口径多日窗、窗内一条缺 RHR、窗外（第 5 天）一条缺 RHR。
        #expect(try await store.ingest(appleDaily: Self.staleDaily(), fetchedAt: Self.now) != .unchanged)
        #expect(try await store.ingest(appleDaily: Self.legacyDaily(day: 60), fetchedAt: Self.now) != .unchanged)
        #expect(try await store.ingest(appleDaily: Self.legacyDaily(day: 4), fetchedAt: Self.now) == .inserted)
        await health.setFetchStamp(Self.now)
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .revisedDailies(windows: 1, restingHeartRates: 1))
        #expect(Array(await health.calls.dropFirst(queriedBefore)) == [CycleID("51"), CycleID("61")])
        let after = try await dailies(store)
        #expect(after[CycleID("51")]?.restingHeartRate == 58)
        #expect(after[CycleID("61")]?.restingHeartRate == 58)
        #expect(after[CycleID("5")]?.restingHeartRate == nil, "回填窗之外的不补")
        #expect(await engine.calls.count == 2, "回填一次 + 修订一次")
        let progress = try #require(await service.progress())
        #expect(progress.dailyWindowRevision == BackfillPlanner.dailyWindowRevision)
        #expect(progress.restingHeartRateRevision == BackfillPlanner.restingHeartRateRevision)

        // 版本都记下了：再触发什么也不做。
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queriedBefore + 2)
    }

    @Test("日间 RHR 补拉遇锁屏：不写版本、不重放，返回照旧；解锁后补拉、重放；补拉没有变化（Apple 那天确实没有 RHR）不重放、照样记版本")
    func refillDefersWhileLocked() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        try await markAppleSourcesRevised(store)
        #expect(try await store.ingest(appleDaily: Self.legacyDaily(day: 60), fetchedAt: Self.now) != .unchanged)
        await health.setFetchStamp(Self.now)

        await health.setLocked(true)
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await service.progress()?.restingHeartRateRevision == nil)
        #expect(await engine.calls.count == 1)
        #expect(try await dailies(store)[CycleID("61")]?.restingHeartRate == nil)

        await health.setLocked(false)
        #expect(await service.run(engine: engine) == .revisedDailies(windows: 0, restingHeartRates: 1))
        #expect(await engine.calls.count == 2)
        #expect(try await dailies(store)[CycleID("61")]?.restingHeartRate == 58)

        // 另一个库：缺 RHR 的那天 Apple 确实没有（重拉仍是 nil、内容不变）→ 不重放、不要求重结算，版本照记，不再拉。
        let quietStore = try makeStore()
        let quietHealth = FakeBackfillHealth()
        let quietEngine = FakeEngine()
        let quiet = self.service(whoop: FakeBackfillWhoop(.days(0..<100)), store: quietStore, health: quietHealth)
        await quietHealth.setRestingHeartRate(nil)
        guard case .completed = await quiet.run(engine: quietEngine) else {
            Issue.record("应完成")
            return
        }
        try await markAppleSourcesRevised(quietStore)
        let queried = await quietHealth.calls.count
        #expect(await quiet.run(engine: quietEngine) == .alreadyCompleted)
        #expect(await quietHealth.calls.count == queried + 89)
        #expect(await quietEngine.calls.count == 1)
        #expect(await quiet.progress()?.restingHeartRateRevision == BackfillPlanner.restingHeartRateRevision)
        #expect(await quiet.run(engine: quietEngine) == .alreadyCompleted)
        #expect(await quietHealth.calls.count == queried + 89)
    }

    // MARK: - 来源分类重读（实地核对 1）

    /// 修好之前落库的一条回填窗外的旧记录（第 5 天，没有步速）：重读不限回填窗。
    private static func unclassifiedOldDaily() -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("5"),
            windowStart: EngineFixtures.date(day: 5, hour: 7), windowEnd: EngineFixtures.date(day: 5, hour: 23),
            steps: 8_000, walkingSpeed: nil, vo2Max: nil, standHours: 11, heartSampleCount: 140,
            fetchedAt: EngineFixtures.date(day: 99), restingHeartRate: 58
        )
    }

    @Test("来源分类重读：修好之前装机回填的库（日聚合全没有步速），下一次触发把库里全部日聚合（含回填窗外的）按原窗口各重读一次、全量重放一次、作废本周周更、要求重结算；同一趟的 RHR 补拉被它涵盖、不拉第二遍；记下版本后不再读")
    func appleSourceRevisionRereadsAllDailies() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        // 修好之前：iPhone 的步速被判成手表、被只收 iPhone 的白名单挡掉。
        await health.setWalkingSpeed(nil)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        #expect(try await store.ingest(appleDaily: Self.unclassifiedOldDaily(), fetchedAt: Self.now) == .inserted)
        #expect(try await dailies(store).values.allSatisfy { $0.walkingSpeed == nil })
        // 升级：按样本上的设备分类，读得到 iPhone 的步速；重读的版本戳是此刻。
        await health.setWalkingSpeed(1.3)
        await health.setFetchStamp(Self.now)
        try await store.saveState(featureKey: AgeService.weeklyFeatureKey, payload: Data("{}".utf8), engineVersion: "x", at: Self.now)
        let windowsBefore = try await dailies(store).mapValues { $0.windowStart..<$0.windowEnd }
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .revisedDailies(windows: 0, restingHeartRates: 0, appleSources: 90))
        #expect(BackfillRunResult.revisedDailies(windows: 0, restingHeartRates: 0, appleSources: 90).requiresResettlement)
        let reread = Array(await health.calls.dropFirst(queriedBefore))
        #expect(reread.count == 90 && Set(reread).count == 90, "每条（含窗外第 5 天那条）只读一次；RHR 补拉不再拉第二遍")
        let after = try await dailies(store)
        #expect(after.values.allSatisfy { $0.walkingSpeed == 1.3 })
        #expect(after.mapValues { $0.windowStart..<$0.windowEnd } == windowsBefore, "按原窗口重读")
        #expect(await engine.calls == [
            FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true), FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true),
        ])
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) == nil)
        let progress = try #require(await service.progress())
        #expect(progress.appleSourceRevision == BackfillPlanner.appleSourceRevision)
        #expect(progress.appleSourcesRevised == 90)
        #expect(progress.appleSourceCursor == nil)
        #expect(progress.restingHeartRateRevision == BackfillPlanner.restingHeartRateRevision)
        #expect(progress.dailyWindowRevision == BackfillPlanner.dailyWindowRevision)
        #expect(progress.dailyWindowReplayPending == nil)

        // 只做一次。
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queriedBefore + 90)
        #expect(await engine.calls.count == 2)
    }

    @Test("来源分类重读读到一半锁屏：已读到的落库、断点记在从头连续读完的最后一条，不写版本、不重放；解锁后从断点之后接着读，不从头再来，读完重放一次")
    func appleSourceRevisionResumesFromCursor() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        await health.setWalkingSpeed(nil)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        await health.setWalkingSpeed(1.3)
        await health.setFetchStamp(Self.now)
        // 只看来源分类重读的断点：补充字段重读（阶段 7 Task 4）在来源分类重读被打断过之后不跳过，会再把全部读一遍，这里先记成已做。
        try await markAppleFieldsRevised(store)
        let targets = BackfillPlanner.appleSourceTargets(
            dailies: try await store.appleDailies(from: .distantPast, to: .distantFuture), after: nil
        )
        #expect(targets.count == 89)
        // 读到第 11 条（下标 10）时锁屏。
        await health.setLockedCycles([targets[10].cycleID])
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .alreadyCompleted)
        let paused = try #require(await service.progress())
        #expect(paused.appleSourceRevision == nil)
        #expect(paused.appleSourceCursor == BackfillDailyCursor(windowStart: targets[9].window.lowerBound, cycleID: targets[9].cycleID))
        #expect(paused.dailyWindowReplayPending == true)
        #expect(await engine.calls.count == 1, "没读完不重放")
        let firstPass = Array(await health.calls.dropFirst(queriedBefore))
        #expect(Set(targets.prefix(10).map(\.cycleID)).isSubset(of: Set(firstPass)))
        #expect(firstPass.count < 20, "锁屏之后不再发新的查询（只等在飞的回来）")

        await health.setLockedCycles([])
        let queriedMid = await health.calls.count
        #expect(await service.run(engine: engine) == .revisedDailies(windows: 0, restingHeartRates: 0, appleSources: 89))
        let secondPass = Array(await health.calls.dropFirst(queriedMid))
        #expect(Set(secondPass) == Set(targets.dropFirst(10).map(\.cycleID)), "只读断点之后的")
        #expect(secondPass.count == 79)
        #expect(try await dailies(store).values.allSatisfy { $0.walkingSpeed == 1.3 })
        #expect(await engine.calls.count == 2)
        let done = try #require(await service.progress())
        #expect(done.appleSourceRevision == BackfillPlanner.appleSourceRevision)
        #expect(done.appleSourceCursor == nil)
        #expect(done.appleSourcesRevised == 89)
    }

    @Test("来源分类重读没有变化（这个库本来就读得到步速）：不重放、不要求重结算，照样记版本、不再读；解锁补齐重开的回填带着版本")
    func appleSourceRevisionWithoutChangesIsQuiet() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        let queried = await health.calls.count
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queried + 89)
        #expect(await engine.calls.count == 1)
        #expect(await service.progress()?.appleSourceRevision == BackfillPlanner.appleSourceRevision)
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queried + 89)

        #expect(await service.rearm(lockedSince: EngineFixtures.date(day: 95)))
        #expect(await service.progress()?.appleSourceRevision == BackfillPlanner.appleSourceRevision)
    }

    @Test("2026-09-24 之前的进度行（没有修订字段）照样解得开：修订版本为 nil，下一次触发做一次修订")
    func legacyProgressDecodes() throws {
        var progress = BackfillProgress(window: BackfillPlanner.window(endingAt: Self.now), startedAt: Self.now)
        progress.phase = .completed
        let encoder = JSONEncoder()
        var json = try #require(JSONSerialization.jsonObject(with: encoder.encode(progress)) as? [String: Any])
        json.removeValue(forKey: "dailyWindowRevision")
        json.removeValue(forKey: "dailyWindowReplayPending")
        json.removeValue(forKey: "dailyWindowsRevised")
        let decoded = try JSONDecoder().decode(BackfillProgress.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.dailyWindowRevision == nil)
        #expect(decoded.restingHeartRateRevision == nil)
        #expect(decoded.appleSourceRevision == nil)
        #expect(decoded.appleSourceCursor == nil)
        #expect(decoded.appleFieldsRevision == nil)
        #expect(decoded.appleFieldsCursor == nil)
        #expect(decoded.phase == .completed)
    }

    @Test("来源缓存未就绪（HealthKit 一半还没补齐）同样延后，不算失败")
    func sourceCacheNotReadyDefers() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        await health.setSourceCacheReady(false)
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .inProgress(let progress) = await service.run(engine: FakeEngine()) else {
            Issue.record("应延后")
            return
        }
        #expect(progress.phase == .health)
        #expect(progress.issue == .healthNotReady)
        #expect(progress.dailiesFailed == 0)
    }

    @Test("已有日聚合的周期不重查；配不到主睡眠的记「不可用」；单个周期读失败记「失败」不重试")
    func dailiesSkipExistingAndCountFailures() async throws {
        let store = try makeStore()
        _ = try await store.ingest(appleDaily: EngineFixtures.appleDaily(day: 50), fetchedAt: Self.now)
        var dataset = BackfillDataset.days(0..<100)
        dataset.sleeps.removeAll { $0.sleepID == SleepID("s61") }
        let health = FakeBackfillHealth(failing: [CycleID("71")])
        let service = service(whoop: FakeBackfillWhoop(dataset), store: store, health: health)

        guard case .completed(let event) = await service.run(engine: FakeEngine()) else {
            Issue.record("应跑完")
            return
        }
        #expect(event.appleDailies == 86)
        #expect(event.appleDailiesUnavailable == 1)
        #expect(event.appleDailiesFailed == 1)
        let queried = await health.calls
        #expect(!queried.contains(CycleID("51")))
        #expect(!queried.contains(CycleID("61")))
        #expect(queried.filter { $0 == CycleID("71") }.count == 1)
    }

    // MARK: - 引擎重放

    @Test("引擎未就绪（档案缺失）：拉完、聚合完后停在重放阶段；有了引擎只补一次全量重放，不重拉不重查")
    func waitsForEngine() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        let health = FakeBackfillHealth()
        let service = service(whoop: whoop, store: store, health: health)

        guard case .inProgress(let progress) = await service.run(engine: nil) else {
            Issue.record("没有引擎应停在重放阶段")
            return
        }
        #expect(progress.phase == .replay)
        #expect(progress.issue == .engineUnavailable)
        #expect(await service.blocksCatchUp())

        let engine = FakeEngine()
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("有了引擎应完成")
            return
        }
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true)])
        #expect(await whoop.calls.count == 14)
        #expect(await health.calls.count == 89)
    }

    @Test("重放抛错：停在重放阶段、记原因；下次触发只重试重放")
    func replayFailureRetries() async throws {
        let store = try makeStore()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: FakeBackfillHealth())
        guard case .inProgress(let progress) = await service.run(engine: FakeEngine(error: FakeHealthFailure(message: "引擎坏了"))) else {
            Issue.record("重放失败应停在进行中")
            return
        }
        #expect(progress.phase == .replay)
        #expect(progress.issue == .replayFailed)
        #expect(progress.issueDetail?.contains("引擎坏了") == true)

        let engine = FakeEngine()
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("第二次应完成")
            return
        }
        #expect(await engine.calls.count == 1)
    }

    @Test("WHOOP 账号是空的：四类各拉一页空页就完成，历史没变 → 不重放、不要求重结算")
    func emptyAccountCompletesWithoutReplay() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(BackfillDataset()), store: store, health: FakeBackfillHealth())
        let result = await service.run(engine: engine)
        guard case .completed(let event) = result else {
            Issue.record("应完成")
            return
        }
        #expect(event.requestsUsed == 4)
        #expect(event.historyChanged == false)
        #expect(event.replayedUpTo == nil)
        #expect(result.requiresResettlement == false)
        #expect(await engine.calls.isEmpty)
    }

    @Test("完成时作废本周的周更估计 _ageWeekly（下一次结算用回填后的整表账本重算本周），_ageLag / _bodyShape 不动")
    func completionInvalidatesWeeklyEstimate() async throws {
        let store = try makeStore()
        for key in [AgeService.weeklyFeatureKey, AgeService.ageLagFeatureKey, AgeService.bodyShapeFeatureKey] {
            try await store.saveState(featureKey: key, payload: Data("{}".utf8), engineVersion: "x", at: Self.now)
        }
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: FakeBackfillHealth())
        guard case .completed = await service.run(engine: FakeEngine()) else {
            Issue.record("应完成")
            return
        }
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) == nil)
        #expect(try await store.loadState(featureKey: AgeService.ageLagFeatureKey) != nil)
        #expect(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey) != nil)
    }

    @Test("The progress row is not cycle state: it is stamped Date.distantPast")
    func progressRowIsNotCycleState() async throws {
        let store = try makeStore()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: FakeBackfillHealth(locked: true))
        _ = await service.run(engine: FakeEngine())
        #expect(await service.progress()?.phase == .health)
        let rows = try await store.loadStates(featureKeyPrefix: BackfillService.featureKey)
        #expect(rows.map { $0.updatedAt } == [Date.distantPast])
    }

    @Test("并发两次 run 合并成一次（前台与解锁同时到）")
    func concurrentRunsMerge() async throws {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: FakeBackfillHealth())
        async let first = service.run(engine: engine)
        async let second = service.run(engine: engine)
        let results = await (first, second)
        #expect(results.0 == results.1)
        #expect(await whoop.calls.count == 14)
        #expect(await engine.calls.count == 1)
    }
}
