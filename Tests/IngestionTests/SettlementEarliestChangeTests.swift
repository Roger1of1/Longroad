import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 审查第三步 S1：编排器交给引擎的 `earliestChange`（`IngestChanges.earliestChange`）与「需要重新授权」标志行。
///
/// 时间用 `EngineFixtures` 的天序：第 d 天的周期 "\(d+1)" 在第 d 天 23:00 开启，「第 d 天清晨」= 第 d+1 天 07:30，
/// 这一页 = 进行中的第 d 天周期 + 刚闭合的第 d−1 天周期。
@Suite("结算：最早变化时刻与重授权标志行", .serialized)
struct SettlementEarliestChangeTests {

    private let calendar = Calendar.deterministic(offset: 0)
    private func morning(day: Int) -> Date { EngineFixtures.date(day: day + 1, hour: 7.5) }

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func coordinator(
        whoop: FakeWhoopSource, store: VitalsStore, health: FakeHealthSummary = FakeHealthSummary(),
        engine: FakeEngine, now: Date
    ) -> SettlementCoordinator {
        SettlementCoordinator(whoop: whoop, store: store, health: health, engine: engine, now: { now }, calendar: calendar)
    }

    /// 第 `day` 天清晨的页：进行中的第 day 天 + 已闭合的第 day−1 天，两条主睡眠、两条 recovery。
    private func whoop(day: Int) async -> FakeWhoopSource {
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: day, isOpen: true), EngineFixtures.cycle(day: day - 1)])
        await source.setSleeps([EngineFixtures.sleep(day: day - 1), EngineFixtures.sleep(day: day)])
        await source.setRecovery(EngineFixtures.recovery(day: day - 1), for: CycleID("\(day)"))
        await source.setRecovery(EngineFixtures.recovery(day: day, updatedAt: 100), for: CycleID("\(day + 1)"))
        return source
    }

    private func ingest(days: Range<Int>, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for day in days {
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: EngineFixtures.recovery(day: day), fetchedAt: fetchedAt)
        }
    }

    // MARK: - earliestChange

    @Test("正常的一天：昨天的目标闭合（replaced）+ 它的 Apple 日聚合首次落库 → forceReplay，earliestChange = 昨天那个周期的开始")
    func dailyClosureReportsPreviousCycleStart() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        // 第 4 天清晨：第 4 天周期进行中，第 3 天已闭合。
        _ = await coordinator(whoop: await whoop(day: 4), store: store, engine: engine, now: morning(day: 4))
            .settle(trigger: .foreground)
        // 第 5 天清晨：第 4 天周期闭合（updatedAt 变新 → replaced），第 5 天开启。
        let next = await whoop(day: 5)
        await next.setCycles([EngineFixtures.cycle(day: 5, isOpen: true), EngineFixtures.cycle(day: 4, updatedAt: 50)])
        #expect(await coordinator(whoop: next, store: store, engine: engine, now: morning(day: 5)).settle(trigger: .foreground)
            == .settled(CycleID("6")))

        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("6"), forceReplay: true))
        #expect(await engine.earliestChanges.last == EngineFixtures.cycle(day: 4).start)
    }

    @Test("回看窗内的睡眠被编辑（I1，目标已结算）：earliestChange = 那觉的入睡时刻 − onsetTolerance（它可能配给早半小时开始的周期）")
    func editedSleepReportsOnsetMinusTolerance() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let source = await whoop(day: 4)
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4)).settle(trigger: .foreground)
            == .settled(CycleID("5")))
        // 前一夜（第 3 天 23:00 开始的那觉，是上一周期的主睡眠）被编辑：睡长改了、updatedAt 变新——不是目标自己的，算历史。
        let edited = EngineFixtures.sleep(day: 3, durationHours: 7, updatedAt: 900)
        await source.setSleeps([edited, EngineFixtures.sleep(day: 4)])
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4).addingTimeInterval(3_600))
            .settle(trigger: .foreground) == .alreadySettled(CycleID("5")))

        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("5"), forceReplay: true))
        #expect(await engine.earliestChanges.last == edited.start.addingTimeInterval(-DayBoundary.onsetTolerance))
    }

    @Test("WHOOP 三类都 unchanged、只有上一周期的 Apple 日聚合首次落库：earliestChange = 上一周期的开始")
    func appleDailyAloneReportsPreviousCycleStart() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        // 预先把这一页的 WHOOP 三类原样落库 → 编排器的三处 ingest 都 unchanged。
        let fetchedAt = EngineFixtures.date(day: 300)
        for record in [EngineFixtures.cycle(day: 4, isOpen: true), EngineFixtures.cycle(day: 3)] {
            _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt)
        }
        for record in [EngineFixtures.sleep(day: 3), EngineFixtures.sleep(day: 4)] {
            _ = try await store.ingest(sleep: record, fetchedAt: fetchedAt)
        }
        _ = try await store.ingest(recovery: EngineFixtures.recovery(day: 4, updatedAt: 100), fetchedAt: fetchedAt)
        // 上一周期的 recovery 也在库里（已打分）：追赶不补拉它，唯一的变化只剩 Apple 日聚合。
        _ = try await store.ingest(recovery: EngineFixtures.recovery(day: 3), fetchedAt: fetchedAt)

        #expect(await coordinator(whoop: await whoop(day: 4), store: store, engine: engine, now: morning(day: 4))
            .settle(trigger: .foreground) == .settled(CycleID("5")))
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("5"), forceReplay: true)])
        #expect(await engine.earliestChanges == [EngineFixtures.cycle(day: 3).start])
    }

    @Test("追赶补拉到更早周期的 recovery（PENDING → SCORED，replaced）：earliestChange = 那个周期的开始，早于这一页")
    func recoveryRefetchReportsItsCycleStart() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<10, into: store)
        // 第 7 天（周期 "8"）的 recovery 一直 PENDING、结算是临时的 → 追赶要补拉它。
        _ = try await store.ingest(
            recovery: EngineFixtures.recovery(day: 7, scoreState: .pendingScore, updatedAt: 10), fetchedAt: EngineFixtures.date(day: 401)
        )
        let source = await whoop(day: 10)
        await source.setRecovery(EngineFixtures.recovery(day: 7, updatedAt: 900), for: CycleID("8"))
        let engine = FakeEngine()
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 10)).settle(trigger: .foreground)
            == .settled(CycleID("11")))

        #expect(await source.recoveryCalls.contains(CycleID("8")))
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("11"), forceReplay: true)])
        #expect(await engine.earliestChanges == [EngineFixtures.cycle(day: 7).start])
    }

    @Test("只有这一页里上一周期被来源修改（劳损重算，replaced）、睡眠与 Apple 日聚合都 unchanged：earliestChange = 那个周期的开始")
    func revisedPreviousCycleAloneReportsItsStart() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let source = await whoop(day: 4)
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4)).settle(trigger: .foreground)
            == .settled(CycleID("5")))
        // 一小时后同一页再拉：第 3 天周期的劳损被 WHOOP 重算（updatedAt 变新）；白天窗不变，Apple 日聚合原样 unchanged。
        await source.setCycles([EngineFixtures.cycle(day: 4, isOpen: true), EngineFixtures.cycle(day: 3, strain: 15, updatedAt: 60)])
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4).addingTimeInterval(3_600))
            .settle(trigger: .foreground) == .alreadySettled(CycleID("5")))

        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("5"), forceReplay: true))
        #expect(await engine.earliestChanges.last == EngineFixtures.cycle(day: 3).start)
    }

    /// 追赶夹具（与 `SettlementAgeAndCatchUpTests.gapTriggersPagedCatchUp` 同一形状）：库里第 0–4 天齐全，WHOOP 那边第 5–7 天
    /// 的周期本地从没拉过，这一页是第 9 天清晨（进行中的第 9 天 + 已闭合的第 8 天）。
    private func gapSource() async -> FakeWhoopSource {
        let source = await whoop(day: 9)
        await source.setHistoryCycles((5..<8).map { EngineFixtures.cycle(day: $0) })
        await source.setSleeps((5..<10).map { EngineFixtures.sleep(day: $0) })
        for day in 5..<9 { await source.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        return source
    }

    @Test("分页追赶拉回更早的周期与睡眠：earliestChange = 最早那觉的入睡时刻 − onsetTolerance（早于它自己的周期开始）")
    func pagedCatchUpReportsEarliestSleepMinusTolerance() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<5, into: store)
        let engine = FakeEngine()
        #expect(await coordinator(whoop: await gapSource(), store: store, engine: engine, now: morning(day: 9)).settle(trigger: .foreground)
            == .settled(CycleID("10")))
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("10"), forceReplay: true)])
        #expect(await engine.earliestChanges == [EngineFixtures.sleep(day: 5).start.addingTimeInterval(-DayBoundary.onsetTolerance)])
    }

    @Test("分页追赶只拉回新的周期（那几天的睡眠与 recovery 早已在库里、unchanged）：earliestChange = 最早拉回的周期的开始")
    func pagedCatchUpReportsEarliestFetchedCycleStart() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<5, into: store)
        // 第 5–7 天的睡眠与 recovery 与 WHOOP 那边逐字段相同地先落库：追赶里只有这三个周期是新的。
        let fetchedAt = EngineFixtures.date(day: 400)
        for day in 5..<8 {
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: EngineFixtures.recovery(day: day), fetchedAt: fetchedAt)
        }
        let engine = FakeEngine()
        #expect(await coordinator(whoop: await gapSource(), store: store, engine: engine, now: morning(day: 9)).settle(trigger: .foreground)
            == .settled(CycleID("10")))
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("10"), forceReplay: true)])
        #expect(await engine.earliestChanges == [EngineFixtures.cycle(day: 5).start])
    }

    @Test("首次结算、历史没变：forceReplay = false；earliestChange 只反映本次新落库的记录（目标周期与它的主睡眠）")
    func firstSettlementReportsOnlyNewRecords() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: 4, isOpen: true)])
        await source.setSleeps([EngineFixtures.sleep(day: 4)])
        await source.setRecovery(EngineFixtures.recovery(day: 4, updatedAt: 100), for: CycleID("5"))
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4)).settle(trigger: .foreground)
            == .settled(CycleID("5")))
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("5"), forceReplay: false)])
        #expect(await engine.earliestChanges == [
            EngineFixtures.sleep(day: 4).start.addingTimeInterval(-DayBoundary.onsetTolerance),
        ])
    }

    // MARK: - 重授权标志行（第 4 条）

    @Test("重授权标志：翻转时先落 degraded 事件再写标志行（true），恢复后落 resolved 并写 false；读标志 O(1) 走标志行")
    func reauthorizationFlagWritesStateRow() async throws {
        let store = try makeStore()
        let source = await whoop(day: 4)
        await source.setError(.needsReauthorization)
        let engine = FakeEngine()
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4)).settle(trigger: .foreground)
            == .needsReauthorization)
        let flag = try #require(try await store.loadState(featureKey: EngineStateRecord.whoopReauthFeatureKey))
        #expect(try JSONDecoder().decode(Bool.self, from: flag.data) == true)
        #expect(try await store.whoopReauthorizationNeeded() == true)
        let events = try await store.events(kind: EventLogEntry.degradedKind)
        #expect(events.count == 1)

        await source.setError(nil)
        _ = await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4).addingTimeInterval(600))
            .settle(trigger: .foreground)
        let cleared = try #require(try await store.loadState(featureKey: EngineStateRecord.whoopReauthFeatureKey))
        #expect(try JSONDecoder().decode(Bool.self, from: cleared.data) == false)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == EventLogEntry.whoopReauthResolvedReason)
    }

    @Test("WHOOP 未连接（没填凭据或已在设置里断开）：不落「需要重新授权」；库里挂着的标志解除，组件字幕不误报「需要重新连接」")
    func notConnectedClearsReauthorizationFlag() async throws {
        let store = try makeStore()
        let source = await whoop(day: 4)
        let engine = FakeEngine()
        await source.setError(.needsReauthorization)
        _ = await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4)).settle(trigger: .foreground)
        #expect(try await store.whoopReauthorizationNeeded() == true)

        // 本人在设置里断开：之后每次结算 WHOOP 读取都是「未连接」。
        await source.setError(.notConnected)
        #expect(await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4).addingTimeInterval(600))
            .settle(trigger: .foreground) == .noData)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == EventLogEntry.whoopReauthResolvedReason)
        #expect(try await store.rowCounts()["DailySettlement"] == 0)

        // 再结算一次：标志已是 false，不再追加事件。
        let before = try await store.events(kind: EventLogEntry.degradedKind).count
        _ = await coordinator(whoop: source, store: store, engine: engine, now: morning(day: 4).addingTimeInterval(1_200))
            .settle(trigger: .foreground)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).count == before)
        #expect(try await store.whoopReauthorizationNeeded() == false)
    }

    @Test("从没连过 WHOOP：结算是 noData，不落任何「需要重新授权」事件")
    func neverConnectedRecordsNothing() async throws {
        let store = try makeStore()
        let source = await whoop(day: 4)
        await source.setError(.notConnected)
        #expect(await coordinator(whoop: source, store: store, engine: FakeEngine(), now: morning(day: 4)).settle(trigger: .foreground)
            == .noData)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).isEmpty)
    }
}
