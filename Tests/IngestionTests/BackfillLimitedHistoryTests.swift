import Foundation
import HealthKitSource
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 有限历史（iOS 27，裁定 R-P7-I17）：回填起点 = max(90 天前, 界)。合成历史同 `BackfillServiceTests`：100 天，窗内 90 个周期、89 个已闭合；
/// 第 d 天的周期号是 d + 1，它的白天窗起点是第 d + 1 天 07:00（`EngineFixtures`）。界 = 第 60 天 0 点 → 第 59–98 天的周期（周期号 60–99，
/// 40 个）读日聚合，第 10–58 天的（周期号 11–59，49 个）不读。
@Suite("回填：有限历史（R-P7-I17）", .serialized)
struct BackfillLimitedHistoryTests {

    static let now = BackfillServiceTests.now
    static let limit = EngineFixtures.date(day: 60)
    static let beforeLimit = Set((11...59).map { CycleID("\($0)") })
    static let afterLimit = Set((60...99).map { CycleID("\($0)") })

    struct Fixture {
        let store: VitalsStore
        let clock: GapClock
        let whoop: FakeBackfillWhoop
        let health: FakeBackfillHealth
        let engine: FakeEngine
        let service: BackfillService
    }

    private func fixture(limit: Date?, readsHealthKit: Bool = false) async throws -> Fixture {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let clock = GapClock(Self.now)
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.setReadsHealthKit(readsHealthKit)
        let health = FakeBackfillHealth()
        await health.setAuthorizedSince(limit)
        let service = BackfillService(whoop: whoop, store: store, health: health, now: { clock.now })
        return Fixture(store: store, clock: clock, whoop: whoop, health: health, engine: FakeEngine(), service: service)
    }

    /// 首次回填跑完，再把四项修订记成已做（`keepPending` 里的那项留着）——只看有限历史本身，不让修订的整读搅进调用计数。
    private func completed(_ fixture: Fixture, keepPending: Set<String> = []) async throws {
        guard case .completed = await fixture.service.run(engine: fixture.engine) else {
            Issue.record("首次回填应一次跑完")
            return
        }
        let stored = try #require(try await fixture.store.loadState(featureKey: BackfillService.featureKey))
        var progress = try JSONDecoder().decode(BackfillProgress.self, from: stored.data)
        if !keepPending.contains("windows") { progress.dailyWindowRevision = BackfillPlanner.dailyWindowRevision }
        if !keepPending.contains("sources") { progress.appleSourceRevision = BackfillPlanner.appleSourceRevision }
        if !keepPending.contains("resting") { progress.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision }
        if !keepPending.contains("fields") { progress.appleFieldsRevision = BackfillPlanner.appleFieldsRevision }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await fixture.store.saveState(
            featureKey: BackfillService.featureKey, payload: encoder.encode(progress), engineVersion: stored.engineVersion, at: .distantPast
        )
    }

    /// 库里的 `apple.limitedHistory` 降级事件（周期号, reason），按记录先后。
    private func limitedHistoryEvents(_ store: VitalsStore) async throws -> [(cycleID: String, reason: String)] {
        try await store.events(kind: EventLogEntry.degradedKind).compactMap { event in
            guard let detail = try? JSONDecoder().decode(DegradationDetail.self, from: event.detail),
                  detail.key == SettlementDegradation.limitedHistory else { return nil }
            return (cycleID: event.cycleID, reason: detail.reason)
        }
    }

    private func dailies(_ store: VitalsStore) async throws -> [CycleID: AppleDailyRecord] {
        Dictionary(
            try await store.appleDailies(from: .distantPast, to: .distantFuture).map { ($0.cycleID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    // MARK: - 首次回填

    @Test("首次回填时只给了有限历史：WHOOP 照拉近 90 天；界之前的 49 个周期一次都不查、不算失败，界之后的 40 个照读；进度与摘要事件记下界与跳过数；落一条 apple.limitedHistory（周期号空、reason = 界）；界不变不再落")
    func firstBackfillSkipsDailiesBeforeLimit() async throws {
        let f = try await fixture(limit: Self.limit)
        let result = await f.service.run(engine: f.engine)
        guard case .completed(let event) = result else {
            Issue.record("应一次跑完，实际 \(result)")
            return
        }
        #expect(event.cycles == 90, "WHOOP 与健康授权无关：周期照拉近 90 天")
        #expect(event.appleDailies == 40)
        #expect(event.appleDailiesFailed == 0, "界之前的不算失败")
        #expect(event.appleDailiesUnavailable == 0)
        #expect(event.appleDailiesBeforeAuthorizedHistory == 49)
        #expect(event.authorizedHistorySince == Self.limit)
        let queried = await f.health.calls
        #expect(queried.count == 40 && Set(queried) == Self.afterLimit, "只查界之后的周期")
        #expect(Set(try await dailies(f.store).keys) == Self.afterLimit)
        #expect(await f.engine.calls.count == 1, "照常全量重放一次，冷启动照常从第一夜数")

        let events = try await limitedHistoryEvents(f.store)
        #expect(events.map(\.reason) == [Self.limit.formatted(.iso8601)])
        #expect(events.allSatisfy { $0.cycleID.isEmpty }, "不属于哪个周期")

        // 界不变：不再落事件，也不记「修订跳过过」（界之前本来就没有日聚合）。
        f.clock.set(Self.now.addingTimeInterval(600))
        _ = await f.service.run(engine: f.engine)
        #expect(try await limitedHistoryEvents(f.store).count == 1)
        let progress = try #require(await f.service.progress())
        #expect(progress.authorizedHistorySince == Self.limit)
        #expect(progress.revisionsSkippedBeforeAuthorizedHistory == nil)
        #expect(Set(await f.health.calls.dropFirst(40)).isDisjoint(with: Self.beforeLimit), "修订也不去读界之前的")
    }

    @Test("查不到界（锁屏、查询出错）：沿用记下的界，不当成放开——不重开、不落事件、不读界之前的")
    func unknownKeepsRecordedLimit() async throws {
        let f = try await fixture(limit: Self.limit)
        try await completed(f)
        let queried = await f.health.calls.count
        let failures: [(minutes: Double, error: any Error)] = [
            (10, HealthSourceError.protectedDataUnavailable), (20, FakeHealthFailure(message: "查询失败")),
        ]
        for failure in failures {
            await f.health.setAuthorizedSince(nil, error: failure.error)
            f.clock.set(Self.now.addingTimeInterval(failure.minutes * 60))
            #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
        }
        #expect(await f.health.calls.count == queried)
        #expect(await f.whoop.widenedCalls == 0)
        #expect(try await limitedHistoryEvents(f.store).count == 1)
        #expect(try #require(await f.service.progress()).authorizedHistorySince == Self.limit)
    }

    @Test("界往后收（换成更晚的起点）：记下新界、落一条事件，不重开、不补读")
    func narrowedLimitIsRecordedOnly() async throws {
        let f = try await fixture(limit: Self.limit)
        try await completed(f)
        let queried = await f.health.calls.count
        let later = EngineFixtures.date(day: 80)
        await f.health.setAuthorizedSince(later)
        f.clock.set(Self.now.addingTimeInterval(600))
        #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
        #expect(await f.health.calls.count == queried)
        #expect(await f.whoop.widenedCalls == 0)
        #expect(try await limitedHistoryEvents(f.store).map(\.reason) == [Self.limit.formatted(.iso8601), later.formatted(.iso8601)])
        #expect(try #require(await f.service.progress()).authorizedHistorySince == later)
        #expect(try await dailies(f.store).count == 40, "已有的日聚合原样留着")
    }

    // MARK: - 放开

    @Test("WHOOP 档案放开成完整历史：已完成的回填回到 HealthKit 一步，只补读界之前的 49 个周期、不发 WHOOP 请求；补进来了就再全量重放一次；落一条 reason = full；之后不再重开")
    func liftReopensDailiesForWhoop() async throws {
        let f = try await fixture(limit: Self.limit)
        try await completed(f)
        let pages = await f.whoop.calls.count
        let queried = await f.health.calls.count
        await f.health.setAuthorizedSince(nil)
        f.clock.set(Self.now.addingTimeInterval(600))

        #expect(await f.service.blocksCatchUp() == false, "查界之前还是已完成")
        let result = await f.service.run(engine: f.engine)
        guard case .completed(let event) = result else {
            Issue.record("放开后应补完一次，实际 \(result)")
            return
        }
        let reread = Array(await f.health.calls.dropFirst(queried))
        #expect(reread.count == 49 && Set(reread) == Self.beforeLimit, "只补界之前没有日聚合的周期")
        #expect(await f.whoop.calls.count == pages, "不发 WHOOP 请求")
        #expect(await f.whoop.widenedCalls == 1)
        #expect(event.windowStart == BackfillServiceTests.windowStart, "按原窗口")
        #expect(event.appleDailies == 89)
        #expect(event.appleDailiesBeforeAuthorizedHistory == nil)
        #expect(event.authorizedHistorySince == nil)
        #expect(event.replayedUpTo == "99")
        #expect(try await dailies(f.store).count == 89)
        #expect(await f.engine.calls.count == 2, "补进来的日聚合改变了历史：再全量重放一次")
        #expect(try await limitedHistoryEvents(f.store).map(\.reason) == [
            Self.limit.formatted(.iso8601), SettlementDegradation.limitedHistoryLiftedReason,
        ])
        #expect(try await f.store.events(kind: BackfillService.eventKind).count == 2)

        f.clock.set(Self.now.addingTimeInterval(1_200))
        #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
        #expect(await f.health.calls.count == queried + 49)
        #expect(await f.engine.calls.count == 2)
    }

    @Test("Apple 夜间来源放开：读过的窗作废、回填从头再来（夜要重读，页读的是本机 HealthKit），窗口对齐到这次运行，补齐界之前的日聚合；修订版本带过去")
    func liftRestartsHealthKitBackedBackfill() async throws {
        let f = try await fixture(limit: Self.limit, readsHealthKit: true)
        try await completed(f)
        let pages = await f.whoop.calls.count
        let restartedAt = Self.now.addingTimeInterval(600)
        await f.health.setAuthorizedSince(nil)
        f.clock.set(restartedAt)

        let result = await f.service.run(engine: f.engine)
        guard case .completed(let event) = result else {
            Issue.record("放开后应从头跑完一次，实际 \(result)")
            return
        }
        #expect(await f.whoop.widenedCalls == 1)
        #expect(await f.whoop.calls.count == pages * 2, "页从头再读一遍")
        #expect(event.windowEnd == restartedAt)
        #expect(event.windowStart == BackfillPlanner.window(endingAt: restartedAt).lowerBound)
        #expect(event.appleDailies == 49, "界之后的 40 个已有、窗口没变，不重读")
        #expect(try await dailies(f.store).count == 89)
        let progress = try #require(await f.service.progress())
        #expect(!progress.revisionsPending, "修订版本带过去，不重做")
        #expect(progress.authorizedHistorySince == nil)
    }

    @Test("修订只重读界之后的日聚合，界之前的行原样留着并记下；放开之后四项修订整体再做一次，界之前的行也按现行口径重读")
    func revisionsSkipRowsBeforeLimitAndRedoAfterLift() async throws {
        // 先按完整历史回填完（89 条日聚合，没有补充字段），只留补充字段重读这一项没做。
        let f = try await fixture(limit: nil)
        try await completed(f, keepPending: ["fields"])
        await f.health.setPushCount(900)
        await f.health.setFetchStamp(Self.now)
        await f.health.setAuthorizedSince(Self.limit)
        let queried = await f.health.calls.count
        f.clock.set(Self.now.addingTimeInterval(600))

        _ = await f.service.run(engine: f.engine)
        let afterLimited = try await dailies(f.store)
        let rereadLimited = Set(await f.health.calls.dropFirst(queried))
        #expect(rereadLimited == Self.afterLimit, "补充字段只重读界之后的")
        let withPushes = Set(afterLimited.filter { $0.value.pushCount == 900 }.keys)
        #expect(withPushes == Self.afterLimit)
        let untouched = Self.beforeLimit.filter { afterLimited[$0] != nil && afterLimited[$0]?.pushCount == nil }
        #expect(untouched == Self.beforeLimit, "界之前的行原样留着，没被空读数盖掉")
        var progress = try #require(await f.service.progress())
        #expect(progress.appleFieldsRevision == BackfillPlanner.appleFieldsRevision)
        #expect(progress.revisionsSkippedBeforeAuthorizedHistory == true)

        // 放开：四项修订整体再做；来源分类从头整读覆盖补充字段，界之前的行也补上。
        await f.health.setAuthorizedSince(nil)
        f.clock.set(Self.now.addingTimeInterval(1_200))
        let reread = await f.health.calls.count
        _ = await f.service.run(engine: f.engine)
        #expect(await f.whoop.widenedCalls == 1)
        #expect(Set(await f.health.calls.dropFirst(reread)) == Self.beforeLimit.union(Self.afterLimit))
        #expect(try await dailies(f.store).values.allSatisfy { $0.pushCount == 900 })
        progress = try #require(await f.service.progress())
        #expect(!progress.revisionsPending)
        #expect(progress.revisionsSkippedBeforeAuthorizedHistory == nil)
        #expect(progress.phase == .completed, "第 2 步当初没跳过周期：不重开回填，只重做修订")
    }
}
