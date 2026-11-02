import AgeEngine
import Foundation
import HealthKitSource
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 记录调用参数、返回固定结果的假年龄引擎（阶段 1 教训：假对象要记下实际收到的参数）。
private actor FakeAge: AgeSettling {
    struct Call: Equatable {
        let cycleID: CycleID
        let sleepID: SleepID
        let hasOutput: Bool
        let hasRow: Bool
        let previousSteps: Double?
        let at: Date
    }

    private(set) var calls: [Call] = []
    let settlement: AgeSettlement

    init(settlement: AgeSettlement = FakeAge.sample) { self.settlement = settlement }

    func settle(
        cycle: CycleRecord, mainSleep: SleepRecord, output: DailyEngineOutput?, row: FeatureRow?,
        previousDaytime: AppleDailyRecord?, at: Date
    ) async throws -> AgeSettlement {
        calls.append(Call(
            cycleID: cycle.cycleID, sleepID: mainSleep.sleepID, hasOutput: output != nil, hasRow: row != nil,
            previousSteps: previousDaytime?.steps, at: at
        ))
        return settlement
    }

    static let sample = AgeSettlement(
        daily: DailyMicrolives(value: 1.5, lower: 0.5, upper: 2.5, sleepComponent: 0, stepsComponent: 1.5, isEvaluable: true, isPartial: false),
        ladder: MicrolifeLadder(sleepMicrolives: 0, sleepMinimum: -1, stepKnots: [0, 4_000, 6_000, 8_000, 10_000], microliveKnots: [-1.6, -1.2, 0, 0.9, 1.5]),
        weekly: BaselineAgeEstimate(
            delta: -2.4,
            interval: AgeInterval(systematic: -3.0...(-2.0), statisticalHalfWidth: 1, biasHalfWidth: 0, hypertensionUpperExtension: 0),
            displayedDelta: -2, isCalibrating: false, contributions: [], weekIndex: 350
        ),
        status: StatusAdjustment(years: 0.1, tier: .go),
        ageLine: "比实际 −2 岁 (36–40)"
    )

    static let tierless = AgeSettlement(
        daily: sample.daily, ladder: sample.ladder, weekly: sample.weekly, status: .unavailable, ageLine: sample.ageLine
    )
}

/// 内存里的预算存储：跨编排器实例保留计数（模拟 App Group UserDefaults）。
private final class MemoryBudgetStore: WhoopRequestBudgetStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: WhoopRequestBudget?

    init(_ initial: WhoopRequestBudget? = nil) { stored = initial }

    func load() -> WhoopRequestBudget? {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    func save(_ budget: WhoopRequestBudget) {
        lock.lock(); defer { lock.unlock() }
        stored = budget
    }
}

/// 串行执行（SwiftData 内存容器）。时间用 `EngineFixtures` 的天序：第 d 天的周期 "\(d+1)" 23:00 开启，次日 23:00 闭合。
/// 「第 d 天清晨」= 第 d+1 天 07:30，这一页 = 进行中的第 d 天周期 + 刚闭合的第 d−1 天周期。
@Suite("结算：年龄接线、追赶补拉、并发合并、预算与重新授权标志", .serialized)
struct SettlementAgeAndCatchUpTests {

    private let calendar = Calendar.deterministic(offset: 0)

    private func morning(day: Int) -> Date { EngineFixtures.date(day: day + 1, hour: 7.5) }

    /// 第 `day` 天清晨的 WHOOP 假源：页里两条、两条主睡眠、两条 recovery。
    private func whoop(day: Int) async -> FakeWhoopSource {
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: day, isOpen: true), EngineFixtures.cycle(day: day - 1)])
        await source.setSleeps([EngineFixtures.sleep(day: day - 1), EngineFixtures.sleep(day: day)])
        await source.setRecovery(EngineFixtures.recovery(day: day - 1), for: CycleID("\(day)"))
        await source.setRecovery(EngineFixtures.recovery(day: day, updatedAt: 100), for: CycleID("\(day + 1)"))
        return source
    }

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func coordinator(
        whoop: FakeWhoopSource, store: VitalsStore, health: FakeHealthSummary = FakeHealthSummary(),
        engine: FakeEngine = FakeEngine(), age: (any AgeSettling)?, budgetStore: (any WhoopRequestBudgetStoring)? = nil, now: Date
    ) -> SettlementCoordinator {
        SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine, age: age, budgetStore: budgetStore,
            now: { now }, calendar: calendar
        )
    }

    private func ingest(days: Range<Int>, recoveries: Bool, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for day in days {
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: day), fetchedAt: fetchedAt)
            if recoveries { _ = try await store.ingest(recovery: EngineFixtures.recovery(day: day), fetchedAt: fetchedAt) }
        }
    }

    // MARK: - 结算写入 28 字段

    @Test("结算写出 28 字段：AgeSettlement 逐项展开、阶梯 payload 可解码、事实位与版本号落库")
    func settlementWritesAllTwentyEightFields() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let age = FakeAge()
        let engine = FakeEngine(labels: [.weekend])
        let now = morning(day: 9)
        let coordinator = coordinator(whoop: whoop, store: store, engine: engine, age: age, now: now)

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        // 阶段 1/2 的 15 列
        #expect(settlement.cycleID == "10")
        #expect(settlement.sleepID == "s10")
        #expect(settlement.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        #expect(settlement.settledAt == now)
        #expect(settlement.microlives == 1.5)
        #expect(settlement.microlivesLower == 0.5)
        #expect(settlement.microlivesUpper == 2.5)
        #expect(settlement.baselineAgeLower == -4)
        #expect(settlement.baselineAgeUpper == -1)
        // 阶段 7 Task 19：列写报告的显示档，不再照抄年龄引擎的四档。假引擎的带层未激活 → 报告 haze 全（带未建立）、没有显示档 →
        // 列取缺省 steady（没有上一行可保持）；年龄引擎给的 .go 不进这一列（它是持续档，只在报告核心没建成时才退回它）。
        #expect(settlement.statusTier == StatusTier.steady.rawValue)
        #expect(settlement.contextLabels == ["WEEKEND"])
        #expect(settlement.headline == "比实际 −2 岁 (36–40)")
        #expect(settlement.advice == "")
        #expect(settlement.dataQuality == .complete)
        #expect(settlement.isProvisional == false)
        // Task 10 的 13 列
        #expect(settlement.ageDelta == -2.4)
        #expect(settlement.ageDisplayDelta == -2)
        #expect(settlement.ageIsCalibrating == false)
        #expect(settlement.ageLine == "比实际 −2 岁 (36–40)")
        #expect(settlement.ageWeekIndex == 350)
        #expect(settlement.statusAdjustmentYears == 0.1)
        #expect(settlement.microlivesSleepComponent == 0)
        #expect(settlement.microlivesStepsComponent == 1.5)
        #expect(settlement.microlivesIsEvaluable == true)
        #expect(try JSONDecoder().decode(MicrolifeLadder.self, from: settlement.ladderPayload) == FakeAge.sample.ladder)
        #expect(settlement.hasSleepRecord == true)
        #expect(settlement.watchWornYesterday == true)
        #expect(settlement.ageEngineVersion == AgeEngine.version)
        // 年龄引擎收到的参数：目标周期与主睡眠、引擎输出与行都在、昨日步数来自上一周期的 Apple 聚合、结算时刻。
        #expect(await age.calls == [FakeAge.Call(cycleID: CycleID("10"), sleepID: SleepID("s10"), hasOutput: true, hasRow: true, previousSteps: 8_200, at: now)])
    }

    @Test("编排器的 JSON 共用一个 sortedKeys 编码器：settlement 事件 detail 是固定字节（SettlementEvent），阶梯键按字母序")
    func settlementJSONUsesSortedKeys() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let coordinator = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9))
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))

        let events = try await store.events(kind: SettlementCoordinator.settlementEventKind)
        let detail = try #require(events.first?.detail)
        #expect(detail == Data(#"{"outcome":"settled","trigger":"foreground"}"#.utf8))
        #expect(try JSONDecoder().decode(SettlementEvent.self, from: detail) == SettlementEvent(trigger: "foreground", outcome: "settled"))

        let sorted = JSONEncoder()
        sorted.outputFormatting = [.sortedKeys]
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(settlement.ladderPayload == (try sorted.encode(FakeAge.sample.ladder)))
    }

    @Test("真实 AgeService 接线：冷启动结算写出「校准中」、阶梯可解码、微生命按昨日步数算")
    func realAgeServiceEndToEnd() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let health = FakeHealthSummary(heartSampleCount: 150)
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let age = AgeService(
            store: store, profile: profile, settings: ProfileSettings(),
            lifeTable: try LifeTable.bundled(region: "US"), health: health, calendar: calendar
        )
        let coordinator = coordinator(whoop: whoop, store: store, health: health, age: age, now: morning(day: 9))

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(settlement.ageIsCalibrating == true)
        #expect(settlement.ageLine == AgeLineFormatter.calibratingText)
        #expect(settlement.ageDisplayDelta == nil)
        #expect(settlement.microlivesStepsComponent > 0)   // 8,200 步 > 6,000 步平台点
        #expect(settlement.microlives == settlement.microlivesStepsComponent + settlement.microlivesSleepComponent)
        let ladder = try JSONDecoder().decode(MicrolifeLadder.self, from: settlement.ladderPayload)
        #expect(ladder.stepKnots == [0, 4_000, 6_000, 8_000, 10_000])
        #expect(settlement.ageEngineVersion == AgeEngine.version)
        #expect(try await store.events(kind: AgeService.weeklyEventKind).count == 1)
    }

    /// The day read as `FakeHealthSummary` reads it; the two blood-pressure reads of the weekly update meet the lock until
    /// `unlock()` (research HK-1).
    private actor BloodPressureLockedSummary: HealthSummarising {
        private var locked = true
        func unlock() { locked = false }
        func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
            AppleDailyRecord(
                cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound, steps: 8200, walkingSpeed: nil,
                vo2Max: nil, standHours: nil, heartSampleCount: 150, fetchedAt: window.upperBound
            )
        }
        func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] { [] }
        func systolicBloodPressureSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
            if locked { throw HealthSourceError.protectedDataUnavailable }
            return []
        }
        func hypertensionEventDates(from: Date, to: Date) async throws -> [Date] {
            if locked { throw HealthSourceError.protectedDataUnavailable }
            return []
        }
    }

    @Test("A lock met by the age service's own reads (blood pressure, research HK-1): no settlement row, no week's estimate, noData; after the unlock the morning settles")
    func lockedAgeReadDefersTheSettlement() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let health = BloodPressureLockedSummary()
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let age = AgeService(
            store: store, profile: profile, settings: ProfileSettings(),
            lifeTable: try LifeTable.bundled(region: "US"), health: health, calendar: calendar
        )
        let now = morning(day: 9)
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: FakeEngine(), age: age, now: { now }, calendar: calendar
        )

        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await store.settlement(forCycle: CycleID("10")) == nil, "no row from a day the lock left half read")
        #expect(try await store.events(kind: AgeService.weeklyEventKind).isEmpty)
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) == nil)

        await health.unlock()
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(try await store.settlement(forCycle: CycleID("10")) != nil)
        #expect(try await store.events(kind: AgeService.weeklyEventKind).count == 1)
    }

    @Test("hasSleepRecord 与 watchWornYesterday 事实位：119 桶 false、120 桶 true", arguments: [(119, false), (120, true)])
    func factBits(buckets: Int, worn: Bool) async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let coordinator = coordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(heartSampleCount: buckets), age: FakeAge(), now: morning(day: 9)
        )
        _ = await coordinator.settle(trigger: .foreground)
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(settlement.hasSleepRecord == true)
        #expect(settlement.watchWornYesterday == worn)
        #expect(settlement.dataQuality == (worn ? .complete : .partial))
    }

    @Test("引擎失败：年龄引擎收到 output/row 为 nil，状态项列保持上次（首次取 steady），质量不高于 partial")
    func engineFailureYieldsUnavailableStatusAndPartialQuality() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let age = FakeAge(settlement: FakeAge.tierless)
        let coordinator = coordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(heartSampleCount: 150),
            engine: FakeEngine(error: FakeEngineFailure(message: "boom")), age: age, now: morning(day: 9)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(await age.calls.map(\.hasOutput) == [false])
        #expect(await age.calls.map(\.hasRow) == [false])
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(settlement.dataQuality == .partial)
        #expect(settlement.statusTier == StatusTier.steady.rawValue)
        #expect(settlement.statusAdjustmentYears == 0)
    }

    @Test("显示档缺失时 statusTier 列保持最新一行的值（阶段 7 Task 19：列是报告的显示档）")
    func missingTierKeepsPreviousColumn() async throws {
        let store = try makeStore()
        // 25 个有效 HRV 夜的历史：基线不暂定、7 日窗 7 夜 → 置信 high，带上 → 显示档 Go。
        try await ingest(days: 0..<25, recoveries: true, into: store)
        let whoop = await whoop(day: 25)
        let go = coordinator(
            whoop: whoop, store: store, engine: FakeEngine(band: .above, swcBand: true, rolling7Mean: 4.2), age: FakeAge(),
            now: morning(day: 25)
        )
        _ = await go.settle(trigger: .foreground)
        #expect(try await store.settlement(forCycle: CycleID("26"))?.statusTier == StatusTier.go.rawValue)

        // 次日带层照旧激活、却没有 7 日均值（窗太薄）→ haze 全、没有显示档 → 列保持上一行的 Go；年龄引擎的持续档（nil）不进列。
        let whoopNext = await self.whoop(day: 26)
        let tierless = coordinator(
            whoop: whoopNext, store: store, engine: FakeEngine(swcBand: true), age: FakeAge(settlement: FakeAge.tierless),
            now: morning(day: 26)
        )
        _ = await tierless.settle(trigger: .foreground)
        #expect(try await store.settlement(forCycle: CycleID("27"))?.statusTier == StatusTier.go.rawValue)
    }

    @Test("临时结算也调年龄引擎（昨日行为项照算），质量 partial")
    func provisionalSettlementStillCallsAge() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        await whoop.setRecovery(EngineFixtures.recovery(day: 9, scoreState: .pendingScore, updatedAt: 100), for: CycleID("10"))
        let age = FakeAge()
        // 第 10 天 15:00，过了当地 14:00。
        let coordinator = coordinator(whoop: whoop, store: store, age: age, now: EngineFixtures.date(day: 10, hour: 15))
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .provisional(CycleID("10")))
        #expect(await age.calls.count == 1)
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(settlement.isProvisional == true)
        #expect(settlement.dataQuality == .partial)
        #expect(settlement.microlives == 1.5)
    }

    // MARK: - 追赶（承接清单第一节第 1 条）

    @Test("追赶：库里最后闭合周期是第 4 天、页里最早是第 8 天（缺 3 个）→ 从第 4 天周期的 start 起拉齐周期与睡眠并落库，缺 recovery 的也补拉")
    func gapTriggersPagedCatchUp() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<5, recoveries: true, into: store)
        let whoop = await whoop(day: 9)
        // 第 5–7 天在 WHOOP 那边都有，只是本地从没拉过（那几天没解锁手机）。
        await whoop.setHistoryCycles((5..<8).map { EngineFixtures.cycle(day: $0) })
        await whoop.setSleeps((5..<10).map { EngineFixtures.sleep(day: $0) })
        for day in 5..<9 { await whoop.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        let engine = FakeEngine()
        let now = morning(day: 9)
        let coordinator = coordinator(whoop: whoop, store: store, engine: engine, age: FakeAge(), now: now)

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        // 假 WhoopReading 记录的调用参数：分页从第 4 天周期的 start 起、end 为 nil；睡眠也从那里起再拉一次。
        let calls = await whoop.cyclesCalls
        #expect(calls.count == 1)
        #expect(calls.first?.start == EngineFixtures.cycle(day: 4).start)
        #expect(calls.first?.end == nil)
        #expect(await whoop.sleepsStarts.contains(EngineFixtures.cycle(day: 4).start))
        // 库里第 0–9 天的周期齐了；第 5–8 天的 recovery 也补齐（目标 "10" 走主路径）。
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID.rawValue) == (1...10).map(String.init))
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        #expect(Set(recoveries.keys.map(\.rawValue)) == Set((1...10).map(String.init)))
        #expect(await whoop.recoveryCalls == ["10", "6", "7", "8", "9"].map(CycleID.init))
        // 追赶结果进 historyChanged：引擎整段重放。
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("10"), forceReplay: true)])
        let events = try await store.events(kind: SettlementCoordinator.catchUpEventKind)
        let summary = try JSONDecoder().decode(CatchUpEvent.self, from: try #require(events.first?.detail))
        #expect(summary.cycleFetchStart == EngineFixtures.cycle(day: 4).start)
        #expect(summary.fetchedCycles == 5)   // 假源里第 5–7 天的历史 + 页里的第 8、9 天（都 ≥ 起点）
        #expect(summary.fetchedSleeps == 5)
        #expect(summary.recoveryRefetches == ["6", "7", "8", "9"])
        #expect(summary.recoveriesScored == 4)
        #expect(summary.historyChanged == true)
        #expect(summary.error == nil)
        #expect(events.first?.cycleID == "10")
    }

    @Test("Catch-up stores the Apple days of the cycles it brings back, which no settlement had as yesterday; a locked device keeps the gap for the next trigger (31 October 2026)")
    func catchUpStoresTheDaysItBringsBack() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<5, recoveries: true, into: store)
        let whoop = await whoop(day: 9)
        // Days 5–7 were never pulled (no settlement on those mornings).
        await whoop.setHistoryCycles((5..<8).map { EngineFixtures.cycle(day: $0) })
        await whoop.setSleeps((5..<10).map { EngineFixtures.sleep(day: $0) })
        for day in 5..<9 { await whoop.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        let health = LockableHealthSummary(locked: true)
        let engine = FakeEngine()
        let now = morning(day: 9)
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine, age: FakeAge(), now: { now }, calendar: calendar
        )

        // Locked: the catch-up stores nothing (the days could not be read), so the gap is still there.
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .noData)
        let afterLock = try await store.cycles(from: .distantPast, to: .distantFuture).map(\.cycleID.rawValue)
        #expect(afterLock == ["1", "2", "3", "4", "5", "9", "10"])
        #expect(try await store.appleDailies(from: .distantPast, to: .distantFuture).isEmpty)

        // Unlocked: the next trigger catches up with the days of the cycles it brings back, and yesterday's ("9").
        await health.setLocked(false)
        #expect(await coordinator.settle(trigger: .protectedDataAvailable) == .settled(CycleID("10")))
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID.rawValue) == (1...10).map(String.init))
        let dailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        #expect(dailies.map(\.cycleID.rawValue) == ["6", "7", "8", "9"])
        let expectedWindows = (5..<9).map { EngineFixtures.appleDaily(day: $0) }.map { $0.windowStart..<$0.windowEnd }
        #expect(dailies.map { $0.windowStart..<$0.windowEnd } == expectedWindows)
        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("10"), forceReplay: true))
        #expect(await engine.earliestChanges.last == EngineFixtures.sleep(day: 5).start.addingTimeInterval(-DayBoundary.onsetTolerance))
    }

    @Test("追赶：睡眠分页瞬时失败时周期也不落库——缺口还在，下一次触发整段重拉；这段睡眠不会因缺口按周期已闭合而永久缺失")
    func catchUpSleepFailureKeepsGapForRetry() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<5, recoveries: true, into: store)
        let whoop = await whoop(day: 9)
        await whoop.setHistoryCycles((5..<8).map { EngineFixtures.cycle(day: $0) })
        await whoop.setSleeps((5..<10).map { EngineFixtures.sleep(day: $0) })
        for day in 5..<9 { await whoop.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        // 只让追赶那次睡眠分页（起点早于主路径的 48 小时回看窗）瞬时失败一次；主路径照常。
        let mainWindowStart = EngineFixtures.cycle(day: 9).start.addingTimeInterval(-SettlementCoordinator.lookbackWindow)
        await whoop.failNextSleeps(startingBefore: mainWindowStart, with: .transient)
        let coordinator = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9))

        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .settled(CycleID("10")))
        // 追赶没拉成：周期一条也没落（第 5–7 天），缺口还在。
        let afterFailure = try await store.cycles(from: .distantPast, to: .distantFuture).map(\.cycleID.rawValue)
        #expect(afterFailure == ["1", "2", "3", "4", "5", "9", "10"])
        let failed = try await store.events(kind: SettlementCoordinator.catchUpEventKind)
        let failedSummary = try JSONDecoder().decode(CatchUpEvent.self, from: try #require(failed.last?.detail))
        #expect(failedSummary.error == String(describing: WhoopReadError.transient))
        #expect(failedSummary.historyChanged == false)

        // 下一次触发（同一清晨解锁）：缺口还在，整段重拉，周期与睡眠都齐了。
        #expect(await coordinator.settle(trigger: .protectedDataAvailable) == .alreadySettled(CycleID("10")))
        #expect(await whoop.cyclesCalls.count == 2)
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID.rawValue) == (1...10).map(String.init))
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        #expect(Set((0..<10).map { EngineFixtures.sleep(day: $0).sleepID }).isSubset(of: Set(sleeps.map(\.sleepID))))
    }

    @Test("追赶：离开 app 超过 92 天（查询窗内只有这一页、库里有更早的历史）→ 从 now − 90 天起拉齐周期与睡眠，不当成首次运行")
    func longAbsenceCatchesUpFromNinetyDayFloor() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<3, recoveries: true, into: store)   // 半年前用过三天
        let day = 199
        let now = morning(day: day)
        let floor = now.addingTimeInterval(-TimeInterval(CatchUpPlanner.maxCatchUpDays) * 86_400)
        let whoop = await whoop(day: day)
        // WHOOP 那边一直在记（第 105–197 天），本地从没拉过。
        await whoop.setHistoryCycles((105..<198).map { EngineFixtures.cycle(day: $0) })
        await whoop.setSleeps((105..<200).map { EngineFixtures.sleep(day: $0) })
        let engine = FakeEngine()
        let coordinator = coordinator(whoop: whoop, store: store, engine: engine, age: FakeAge(), now: now)

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("200")))
        let calls = await whoop.cyclesCalls
        #expect(calls.count == 1)
        #expect(calls.first?.start == floor)
        #expect(await whoop.sleepsStarts.contains(floor))
        // 下限 = 第 110 天 07:30：拉回第 110–197 天的历史 + 页里两条 = 90 条，全部落库。
        let fetched = try await store.cycles(from: floor, to: .distantFuture)
        #expect(fetched.map(\.cycleID.rawValue) == (111...200).map(String.init))
        let events = try await store.events(kind: SettlementCoordinator.catchUpEventKind)
        let summary = try JSONDecoder().decode(CatchUpEvent.self, from: try #require(events.first?.detail))
        #expect(summary.cycleFetchStart == floor)
        #expect(summary.fetchedCycles == 90)
        #expect(summary.historyChanged == true)
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("200"), forceReplay: true)])
    }

    @Test("追赶：库里只有这一页（真正的首次运行）→ 不分页追赶")
    func firstRunDoesNotCatchUp() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 199)
        await whoop.setHistoryCycles((105..<198).map { EngineFixtures.cycle(day: $0) })
        let coordinator = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 199))
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("200")))
        #expect(await whoop.cyclesCalls.isEmpty)
    }

    @Test("追赶：临时结算过的周期次日补拉 recovery，落库后引擎重放")
    func provisionalCycleGetsRecoveryRefetchedNextDay() async throws {
        let store = try makeStore()
        // 第 9 天：recovery 一整天 PENDING，15:00 转临时结算。
        let day9 = await whoop(day: 9)
        await day9.setRecovery(EngineFixtures.recovery(day: 9, scoreState: .pendingScore, updatedAt: 100), for: CycleID("10"))
        let first = coordinator(whoop: day9, store: store, age: FakeAge(), now: EngineFixtures.date(day: 10, hour: 15))
        #expect(await first.settle(trigger: .backgroundRefresh) == .provisional(CycleID("10")))
        #expect(try await store.recovery(forCycle: CycleID("10"))?.scoreState == .pendingScore)

        // 第 10 天清晨：页 = {11 进行中, 10 已闭合}；WHOOP 那边 10 的 recovery 已打分。
        let day10 = await whoop(day: 10)
        await day10.setRecovery(EngineFixtures.recovery(day: 9, updatedAt: 900), for: CycleID("10"))
        let engine = FakeEngine()
        let second = coordinator(whoop: day10, store: store, engine: engine, age: FakeAge(), now: morning(day: 10))
        #expect(await second.settle(trigger: .healthKitSleepObserver) == .settled(CycleID("11")))
        #expect(await day10.recoveryCalls == [CycleID("11"), CycleID("10")])
        #expect(try await store.recovery(forCycle: CycleID("10"))?.scoreState == .scored)
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("11"), forceReplay: true)])
    }

    @Test("追赶：每日补拉 ≤6 次——10 个候选，第一次触发拉 6 个，同日再触发一个也不拉，次日再拉剩下 4 个")
    func recoveryRefetchesCappedPerDay() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<10, recoveries: false, into: store)
        let whoop = await whoop(day: 10)
        for day in 0..<10 { await whoop.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        let coordinator = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 10))

        _ = await coordinator.settle(trigger: .foreground)
        let firstDayCalls: [CycleID] = ["11", "1", "2", "3", "4", "5", "6"].map { CycleID($0) }
        #expect(await whoop.recoveryCalls == firstDayCalls)
        #expect(await coordinator.requestBudget(at: morning(day: 10)).recoveryRefetches == 6)
        // 主路径 3 次 + 补拉 6 次 + 锻炼 1 次（排在追赶之后，还有余量）= 10。
        #expect(await coordinator.requestBudget(at: morning(day: 10)).requests == 10)
        #expect(await whoop.workoutsCalls.count == 1)

        _ = await coordinator.settle(trigger: .protectedDataAvailable)
        #expect(await whoop.recoveryCalls.count == 8)   // 只多了目标那一次

        // 次日（同一页也无妨）：清零后再拉剩下的 7…10。
        let nextDay = self.coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 11))
        _ = await nextDay.settle(trigger: .foreground)
        let nextDayCalls: [CycleID] = ["11", "7", "8", "9", "10"].map { CycleID($0) }
        let allCalls = await whoop.recoveryCalls
        #expect(Array(allCalls.suffix(5)) == nextDayCalls)
    }

    @Test("日预算 ≤12：当日已用 12 次时主路径照常结算，但不做分页追赶、不补拉；计数跨实例持久化并按日重置")
    func dailyBudgetBlocksCatchUpAndPersists() async throws {
        let store = try makeStore()
        try await ingest(days: 0..<5, recoveries: false, into: store)
        let whoop = await whoop(day: 9)
        await whoop.setHistoryCycles((5..<8).map { EngineFixtures.cycle(day: $0) })
        for day in 0..<9 { await whoop.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        let now = morning(day: 9)
        let budgetStore = MemoryBudgetStore(WhoopRequestBudget(dayKey: WhoopRequestBudget.dayKey(for: now, calendar: calendar), requests: 12))
        let exhausted = coordinator(whoop: whoop, store: store, age: FakeAge(), budgetStore: budgetStore, now: now)

        #expect(await exhausted.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(await whoop.cyclesCalls.isEmpty)
        #expect(await whoop.recoveryCalls == [CycleID("10")])
        #expect(await whoop.workoutsCalls.isEmpty, "预算用尽：锻炼与追赶一样不拉")
        #expect(budgetStore.load()?.requests == 15)
        #expect(try await store.events(kind: SettlementCoordinator.catchUpEventKind).isEmpty)

        // 次日、新实例：从持久化的计数起算，跨日清零后追赶照做。
        let tomorrow = now.addingTimeInterval(24 * 3600)
        let fresh = coordinator(whoop: whoop, store: store, age: FakeAge(), budgetStore: budgetStore, now: tomorrow)
        _ = await fresh.settle(trigger: .foreground)
        #expect(await whoop.cyclesCalls.count == 1)
        #expect(budgetStore.load()?.dayKey == WhoopRequestBudget.dayKey(for: tomorrow, calendar: calendar))
        #expect(WhoopRequestBudget.dailyLimit == 12)
    }

    // MARK: - 并发合并（承接清单第一节第 6 条）

    @Test("并发两次 settle 只执行一次拉取与一次引擎运行，两个调用得到同一结果")
    func concurrentSettlesAreMerged() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        await whoop.setRecentCyclesDelay(.milliseconds(80))
        let engine = FakeEngine()
        let coordinator = coordinator(whoop: whoop, store: store, engine: engine, age: FakeAge(), now: morning(day: 9))

        async let first = coordinator.settle(trigger: .healthKitSleepObserver)
        async let second = coordinator.settle(trigger: .foreground)
        let results = await (first, second)

        #expect(results.0 == .settled(CycleID("10")))
        #expect(results.1 == results.0)
        #expect(await whoop.recentCyclesCallCount == 1)
        #expect(await engine.calls.count == 1)
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
        #expect(try await store.events(kind: "settlement").count == 1)
    }

    @Test("在飞完成后再次 settle 正常执行（第二次真的又拉了一次）")
    func settleRunsAgainAfterInFlightCompletes() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        await whoop.setRecentCyclesDelay(.milliseconds(30))
        let coordinator = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9))

        async let first = coordinator.settle(trigger: .healthKitSleepObserver)
        async let second = coordinator.settle(trigger: .foreground)
        _ = await (first, second)
        #expect(await whoop.recentCyclesCallCount == 1)

        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("10")))
        #expect(await whoop.recentCyclesCallCount == 2)
    }

    // MARK: - 「需要重新授权」标志（Task 10 约定）

    @Test("需要重新授权时落一条 whoopReauthKey 的 degraded 事件，重复失败不再追加；令牌恢复后落一条 resolved")
    func reauthorizationFlagFlipsOnce() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        await whoop.setError(.needsReauthorization)
        // 每次触发一个时刻（事件表按 recordedAt 取「最近一条」，同一时刻分不出先后）。
        let first = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9))
        let second = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9).addingTimeInterval(600))
        #expect(await first.settle(trigger: .foreground) == .needsReauthorization)
        #expect(await second.settle(trigger: .backgroundRefresh) == .needsReauthorization)
        let reason = try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey)
        #expect(reason != nil && reason != EventLogEntry.whoopReauthResolvedReason)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).count == 1)

        await whoop.setError(nil)
        let third = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9).addingTimeInterval(1_200))
        #expect(await third.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == EventLogEntry.whoopReauthResolvedReason)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).count == 2)
        // 再成功一次不再追加 resolved。
        let fourth = coordinator(whoop: whoop, store: store, age: FakeAge(), now: morning(day: 9).addingTimeInterval(1_800))
        _ = await fourth.settle(trigger: .foreground)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).count == 2)
    }
}
