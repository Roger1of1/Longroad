import AgeEngine
import Foundation
import HealthKitSource
import ModelEngine
import SceneEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 只够 `AgeService` 用的假 HealthKit 摘要：VO2 max 样本可配，`appleDaily` 不在这条路径上被调。
private actor StubHealth: HealthSummarising {
    private var vo2: [(date: Date, value: Double)]
    private(set) var lastRange: Range<Date>?
    private(set) var vo2Calls = 0

    init(vo2: [(date: Date, value: Double)] = []) { self.vo2 = vo2 }

    func add(_ reading: (date: Date, value: Double)) { vo2.append(reading) }

    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: nil, fetchedAt: window.upperBound
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        lastRange = from..<to
        vo2Calls += 1
        return vo2
    }
}

/// 锻炼与窗内计数的替身（阶段 7 Task 7）：锻炼按 [from, to) 重叠筛；窗内计数按请求的量给固定值；`failing` 时一律抛。`fail(with:countsOnly:)`
/// throws a given error from then on (a locked device, research HK-1): from every read, or only from the counts inside the workouts.
private actor StubActivity: DaytimeActivityReading {
    struct Failure: Error {}
    private let workouts: [WorkoutRecord]
    private let countedPerWorkout: [CountedActivityQuantity: Double]
    private var error: (any Error)?
    private var countsOnly = false
    private(set) var countedRequests: [CountedActivityQuantity] = []

    init(workouts: [WorkoutRecord], countedPerWorkout: [CountedActivityQuantity: Double] = [:], failing: Bool = false) {
        self.workouts = workouts
        self.countedPerWorkout = countedPerWorkout
        error = failing ? Failure() : nil
    }

    func fail(with error: (any Error)?, countsOnly: Bool = false) {
        self.error = error
        self.countsOnly = countsOnly
    }

    func appleWorkouts(from: Date, to: Date) async throws -> [WorkoutRecord] {
        if let error, !countsOnly { throw error }
        return workouts.filter { $0.end > from && $0.start < to }
    }

    func countedTotal(_ quantity: CountedActivityQuantity, from: Date, to: Date) async throws -> Double? {
        if let error { throw error }
        countedRequests.append(quantity)
        return countedPerWorkout[quantity]
    }
}

/// `_ageWeekly` 负载的形状（`AgeService.WeeklyRecord` 是私有的，这里按键解）。
private struct WeeklyPayload: Decodable {
    let estimate: BaselineAgeEstimate
    let scoredNights: AgeInputsBuilder.ScoredNightsLedger
}

/// 串行执行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
///
/// 时间用 `EngineFixtures` 的天序：纪元 2026-09-01（周二）。第 d 天的周期 "\(d+1)" 23:00 开启。
@Suite("年龄服务：日更、周更、状态项", .serialized)
struct AgeServiceTests {

    private let calendar = Calendar.deterministic(offset: 0)
    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func makeService(
        store: VitalsStore, health: StubHealth = StubHealth(), settings: ProfileSettings = ProfileSettings(),
        activity: (any DaytimeActivityReading)? = nil, usesWheelchair: Bool = false
    ) throws -> AgeService {
        AgeService(
            store: store, profile: profile, settings: settings,
            lifeTable: try LifeTable.bundled(region: "US"), health: health, calendar: calendar,
            activity: activity, usesWheelchair: usesWheelchair
        )
    }

    /// 第 d 天清晨结算周期 "\(d+1)"（那一觉 = 第 d 天 23:00 → 第 d+1 天 07:00，结算在 07:30）。
    private func settle(
        _ service: AgeService, day: Int, output: DailyEngineOutput?, previousSteps: Double? = 8_000, row: FeatureRow? = nil
    ) async throws -> AgeSettlement {
        let cycle = EngineFixtures.cycle(day: day, isOpen: true)
        let mainSleep = EngineFixtures.sleep(day: day)
        let recovery = EngineFixtures.recovery(day: day)
        let builtRow = row ?? FeatureRow(cycle: cycle, mainSleep: mainSleep, recovery: recovery, labels: output?.labels ?? [])
        let previous = previousSteps.map { steps in
            AppleDailyRecord(
                cycleID: CycleID("\(day)"), windowStart: EngineFixtures.date(day: day, hour: 7),
                windowEnd: EngineFixtures.date(day: day, hour: 23), steps: steps, walkingSpeed: 1.3, vo2Max: nil,
                standHours: 11, heartSampleCount: 130, fetchedAt: EngineFixtures.date(day: day, hour: 23)
            )
        }
        return try await service.settle(
            cycle: cycle, mainSleep: mainSleep, output: output, row: output == nil ? nil : builtRow,
            previousDaytime: previous, at: EngineFixtures.date(day: day + 1, hour: 7.5)
        )
    }

    /// `heartRateObserved` false: the trend is still the prior, as in everybody's first two weeks.
    private func output(
        day: Int, labels: Set<ContextLabel> = [], band: BandPosition = .within, heartRateObserved: Bool = true
    ) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID("\(day + 1)"), dayIndex: day,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: labels,
            features: [
                .lnRMSSD: FeatureDailyOutput(level: 4.0, levelInterval: 3.8...4.2, deviationFromLevel: 0.1, standardizedInnovation: nil, logPredictiveDensity: nil),
                .sleepRHR: FeatureDailyOutput(
                    level: 52, levelInterval: 50...54, deviationFromLevel: heartRateObserved ? -1 : nil, standardizedInnovation: nil,
                    logPredictiveDensity: nil
                ),
            ],
            baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: band, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    /// Three cardio fitness readings in the 60 days before day 60: with `seededStore`, a person who has a number.
    private var fitnessReadings: [(date: Date, value: Double)] {
        [(EngineFixtures.date(day: 20), 44), (EngineFixtures.date(day: 40), 45), (EngineFixtures.date(day: 55), 46)]
    }

    private func weeklyEvents(in store: VitalsStore) async throws -> [AgeWeeklyEvent] {
        try await store.events(kind: AgeService.weeklyEventKind).map { try JSONDecoder().decode(AgeWeeklyEvent.self, from: $0.detail) }
    }

    // MARK: - 周更节拍

    @Test("同一周第二次结算复用周更估计（不再写 ageWeekly），跨周触发新周更并写第二条 ageWeekly 事件")
    func weeklyEstimateReusedWithinWeekAndRefreshedAcrossWeeks() async throws {
        // A person with a number (AgeEngine 3.7.1): without one there is nothing to reuse, see the tests below.
        let store = try await seededStore()
        let service = try makeService(store: store, health: StubHealth(vo2: fitnessReadings))
        // 第 60 天 = 2026-10-31（周六）清晨结算；第 61 天周日；第 62 天 = 11-02（周一）跨到下一周。
        let saturday = try await settle(service, day: 59, output: output(day: 59))
        #expect(saturday.weekly.displayedDelta != nil)
        let sunday = try await settle(service, day: 60, output: output(day: 60))
        #expect(sunday.weekly == saturday.weekly)
        #expect(try await weeklyEvents(in: store).count == 1)

        let nextWeek = try await settle(service, day: 61, output: output(day: 61))
        #expect(nextWeek.weekly.weekIndex == saturday.weekly.weekIndex + 1)
        let events = try await weeklyEvents(in: store)
        #expect(events.count == 2)
        #expect(events.map(\.weekIndex) == [saturday.weekly.weekIndex, nextWeek.weekly.weekIndex])
        #expect(events.last?.ageEngineVersion == AgeEngine.version)
        // 三份状态各一行。
        #expect(try await store.loadState(featureKey: AgeService.ageLagFeatureKey) != nil)
        #expect(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey) != nil)
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey)?.engineVersion == AgeEngine.version)
    }

    @Test("周更输入只在周更那一支加载：同一周复用估计的结算不查 HealthKit")
    func weeklySourcesLoadOnlyOnWeeklyBranch() async throws {
        let health = StubHealth(vo2: fitnessReadings)
        let service = try makeService(store: try await seededStore(), health: health)
        _ = try await settle(service, day: 59, output: output(day: 59))
        #expect(await health.vo2Calls == 1)
        _ = try await settle(service, day: 60, output: output(day: 60))
        #expect(await health.vo2Calls == 1, "同周复用不加载周更输入")
        _ = try await settle(service, day: 61, output: nil)
        #expect(await health.vo2Calls == 1, "引擎失败沿用也不加载")
        _ = try await settle(service, day: 62, output: output(day: 62))
        #expect(await health.vo2Calls == 2)
    }

    // MARK: - No number yet (AgeEngine 3.7.1; the plan of 24 December 2026, 4.3)

    @Test("Without a number every settlement asks again, and nothing is stored as shown: one event until the answer changes, no lag row, no body-shape row")
    func withoutANumberEverySettlementAsksAgain() async throws {
        let store = try makeStore()
        let health = StubHealth()
        let service = try makeService(store: store, health: health)
        // Settled on Thursday, 3 September 2026, and on Friday.
        for day in 1...2 {
            let settled = try await settle(service, day: day, output: output(day: day))
            #expect(settled.weekly.missing == .cardioFitness && settled.weekly.displayedDelta == nil && settled.weekly.isCalibrating)
            #expect(await health.vo2Calls == day)
        }
        // On Saturday the engine failed: nothing new to ask with.
        _ = try await settle(service, day: 3, output: nil)
        #expect(await health.vo2Calls == 2)
        #expect(try await weeklyEvents(in: store).count == 1, "the same answer twice is one event")
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) != nil)
        #expect(try await store.loadState(featureKey: AgeService.ageLagFeatureKey) == nil)
        #expect(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey) == nil)

        // The first cardio fitness reading, before the Sunday of the same week: the answer changes that morning. Heart rate and fitness
        // are there now; the store holds no night, so it is the week of nights that is missing.
        await health.add((EngineFixtures.date(day: 4), 45))
        let answered = try await settle(service, day: 4, output: output(day: 4))
        #expect(answered.weekly.missing == .nights)
        let events = try await weeklyEvents(in: store)
        #expect(events.map(\.estimate.missing) == [.cardioFitness, .nights])
        #expect(Set(events.map(\.weekIndex)).count == 1)
    }

    @Test("The first number comes the day the seventh night is in, in the middle of a week, and stands for the rest of it")
    func firstNumberOnTheDayOfTheSeventhNight() async throws {
        let store = try makeStore()
        let fetchedAt = EngineFixtures.date(day: 400)
        func ingest(_ days: Range<Int>) async throws {
            let set = EngineFixtures.consecutiveDays(days.count, from: days.lowerBound)
            for record in set.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
            for record in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
                _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
            }
        }
        let health = StubHealth(vo2: [(EngineFixtures.date(day: 4), 45)])
        let service = try makeService(store: store, health: health)

        // Six nights (days 2 to 7), settled on Wednesday, 9 September. The trend is still everybody's prior.
        try await ingest(2..<8)
        let six = try await settle(service, day: 7, output: output(day: 7, heartRateObserved: false))
        #expect(six.weekly.missing == .nights)
        #expect(six.ageLine == AgeLineFormatter.calibratingText)

        // The seventh, on Thursday: a number, an early one. Its heart rate is the mean of the nights, not the prior.
        try await ingest(8..<9)
        let seven = try await settle(service, day: 8, output: output(day: 8, heartRateObserved: false))
        #expect(seven.weekly.weekIndex == six.weekly.weekIndex)
        #expect(seven.weekly.missing == nil && seven.weekly.isCalibrating && seven.weekly.displayedDelta == nil)
        let heartRate = try #require(seven.weekly.contributions.first { $0.metric == .sleepRHR })
        #expect(!heartRate.isGreyed && heartRate.deviation == 52 - 60)
        #expect(try await weeklyEvents(in: store).map(\.estimate.missing) == [.nights, nil])

        // It is a number now: the week keeps it.
        let calls = await health.vo2Calls
        let friday = try await settle(service, day: 9, output: output(day: 9, heartRateObserved: false))
        #expect(friday.weekly == seven.weekly)
        #expect(await health.vo2Calls == calls)
    }

    @Test("A released number whose cardio fitness is gone: no number, and the integer last shown is left where it is, row and version")
    func aWeekWithoutANumberLeavesTheLagRow() async throws {
        let store = try await seededStore()
        let health = StubHealth(vo2: fitnessReadings)
        let service = try makeService(store: store, health: health)
        let released = try await settle(service, day: 60, output: output(day: 60))
        #expect(released.weekly.displayedDelta != nil)
        let lag = try #require(try await store.loadState(featureKey: AgeService.ageLagFeatureKey))
        let shape = try #require(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey))
        try await store.saveState(featureKey: AgeService.ageLagFeatureKey, payload: lag.data, engineVersion: "3.7.0", at: .distantPast)

        // Far enough on that no reading of the three counts.
        let empty = try await settle(service, day: 200, output: output(day: 200))
        #expect(empty.weekly.missing == .cardioFitness && empty.weekly.displayedDelta == nil && empty.weekly.isCalibrating)
        let kept = try #require(try await store.loadState(featureKey: AgeService.ageLagFeatureKey))
        #expect(kept.data == lag.data && kept.engineVersion == "3.7.0")
        #expect(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey)?.data == shape.data)
    }

    @Test("打分夜账本：第二次周更只取账本边界之后的周期，计数与首个打分日仍等于整表")
    func scoredNightsLedgerAcrossWeeklyUpdates() async throws {
        let store = try makeStore()
        let fetchedAt = EngineFixtures.date(day: 400)
        func ingest(_ days: Range<Int>) async throws {
            let set = EngineFixtures.consecutiveDays(days.count, from: days.lowerBound)
            for record in set.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
            for record in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
                _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
            }
        }
        let service = try makeService(store: store)

        try await ingest(0..<70)
        _ = try await settle(service, day: 69, output: output(day: 69))
        let firstPayload = try #require(try await store.loadState(featureKey: AgeService.weeklyFeatureKey))
        let firstLedger = try JSONDecoder().decode(WeeklyPayload.self, from: firstPayload.data).scoredNights
        // 第一次是空账本 = 整表；账本推进到 now − 60 天（第 10 天 07:30），第 0–9 天开启的 10 夜记账。
        #expect(firstLedger.settledBefore == EngineFixtures.date(day: 70, hour: 7.5).addingTimeInterval(-60 * 86_400))
        #expect(firstLedger.settledScoredNights == 10)
        #expect(firstLedger.settledFirstScoredStart == EngineFixtures.cycle(day: 0).start)

        try await ingest(70..<100)
        _ = try await settle(service, day: 99, output: output(day: 99))
        let events = try await weeklyEvents(in: store)
        #expect(events.count == 2)
        let second = try #require(events.last)
        #expect(second.gate.scoredNights == 100)
        #expect(second.gate.daysSinceFirstScored == 100)
        let secondPayload = try #require(try await store.loadState(featureKey: AgeService.weeklyFeatureKey))
        let secondRecord = try JSONDecoder().decode(WeeklyPayload.self, from: secondPayload.data)
        #expect(secondRecord.estimate == second.estimate)
        #expect(secondRecord.scoredNights.settledScoredNights == 40)
    }

    @Test("打分夜账本：周更之后导入把开始早于账本边界的周期并进库 → 下次周更数出边界前的周期数变了，整表重建，计数含新并进的夜（审查第三步 S1 第 5 条）")
    func scoredNightsLedgerRebuildsWhenOlderHistoryIsImported() async throws {
        let store = try makeStore()
        let fetchedAt = EngineFixtures.date(day: 400)
        let service = try makeService(store: store)
        let recent = EngineFixtures.consecutiveDays(70, from: 40)
        for record in recent.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
        for record in recent.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
        }
        _ = try await settle(service, day: 109, output: output(day: 109))
        let firstPayload = try #require(try await store.loadState(featureKey: AgeService.weeklyFeatureKey))
        let firstLedger = try JSONDecoder().decode(WeeklyPayload.self, from: firstPayload.data).scoredNights
        // 边界 = 第 110 天 07:30 − 60 天 = 第 50 天 07:30：库里开始早于它的是第 40–49 天的 10 个周期。
        #expect(firstLedger.settledBefore == EngineFixtures.date(day: 110, hour: 7.5).addingTimeInterval(-60 * 86_400))
        #expect(firstLedger.observedCyclesBefore == 10)

        // 换机恢复：备份里带着第 0–39 天（都早于账本边界）。导入不碰派生状态行。
        let source = try makeStore()
        let older = EngineFixtures.consecutiveDays(40)
        for record in older.cycles { _ = try await source.ingest(cycle: record, fetchedAt: fetchedAt) }
        for record in older.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await source.ingest(recovery: record, fetchedAt: fetchedAt)
        }
        let summary = try await store.importEnvelope(try await source.exportEnvelope())
        #expect(summary.inserted == 80)

        _ = try await settle(service, day: 116, output: output(day: 116))
        let events = try await weeklyEvents(in: store)
        #expect(events.count == 2)
        // 整表：第 0–109 天共 110 个打分夜（沿用旧账本只会数到 10 + 第 50–109 天的 60 = 70）；首个打分夜是第 0 天。
        let second = try #require(events.last)
        #expect(second.gate.scoredNights == 110)
        #expect(second.gate.daysSinceFirstScored == 117)
        let secondLedger = try JSONDecoder().decode(
            WeeklyPayload.self, from: try #require(try await store.loadState(featureKey: AgeService.weeklyFeatureKey)).data
        ).scoredNights
        #expect(secondLedger.observedCyclesBefore == 57)
    }

    @Test("空库：校准中（displayedDelta nil、年龄行「校准中」）、微生命仍按昨日行为项算、阶梯可用")
    func coldStartIsCalibratingButMicrolivesSettle() async throws {
        let store = try makeStore()
        let service = try makeService(store: store)
        let settlement = try await settle(service, day: 1, output: output(day: 1), previousSteps: 10_000)
        #expect(settlement.weekly.isCalibrating == true)
        #expect(settlement.weekly.displayedDelta == nil)
        #expect(settlement.ageLine == AgeLineFormatter.calibratingText)
        // 10,000 步 + 7.2 h 睡眠（夹具 8 h × 0.9）：步数项为正微生命、睡眠项 0。
        #expect(settlement.daily.stepsComponent > 0)
        #expect(settlement.daily.sleepComponent == 0)
        #expect(settlement.daily.isPartial == false)
        #expect(settlement.daily.isEvaluable == true)
        #expect(settlement.ladder.stepKnots == [0, 4_000, 6_000, 8_000, 10_000])
        // 状态项：带内、已打分 → steady。
        #expect(settlement.status.tier == .steady)
    }

    // MARK: - 引擎失败

    @Test("引擎失败（output nil）：状态项 unavailable；周更沿用上次估计、不写新事件；没有上次时才现算")
    func engineFailureFallsBackToPreviousWeekly() async throws {
        let store = try makeStore()
        let service = try makeService(store: store)
        // 没有上次：现算一份（校准中）。
        let first = try await settle(service, day: 1, output: nil)
        #expect(first.status == .unavailable)
        #expect(first.weekly.isCalibrating == true)
        #expect(try await weeklyEvents(in: store).count == 1)

        // 跨周但引擎失败：沿用第一周的估计，不写第二条事件。
        let failed = try await settle(service, day: 8, output: nil)
        #expect(failed.status == .unavailable)
        #expect(failed.weekly == first.weekly)
        #expect(try await weeklyEvents(in: store).count == 1)

        // 引擎回来了：同一周（第 8、9 天都是 09-09、09-10 所在周）现算新的一份。
        let recovered = try await settle(service, day: 9, output: output(day: 9))
        #expect(recovered.weekly.weekIndex == first.weekly.weekIndex + 1)
        #expect(recovered.status.tier == .steady)
        #expect(try await weeklyEvents(in: store).count == 2)
    }

    // MARK: - 日更细节

    @Test("TRAVEL 日：微生命照算但不可评估；状态项 unavailable；旅行标签来自引擎输出")
    func travelDayIsNotEvaluable() async throws {
        let store = try makeStore()
        let service = try makeService(store: store)
        let settlement = try await settle(service, day: 1, output: output(day: 1, labels: [.travel]))
        #expect(settlement.daily.isEvaluable == false)
        #expect(settlement.status == .unavailable)
    }

    @Test("上一周期的 Apple 聚合读不到（nil）→ 步数项缺失、isPartial；主睡眠未打分 → TST 按缺失、阶梯睡眠项 0")
    func missingInputsArePartial() async throws {
        let store = try makeStore()
        let service = try makeService(store: store)
        let cycle = EngineFixtures.cycle(day: 1, isOpen: true)
        let pendingSleep = EngineFixtures.sleep(day: 1, durationHours: 5, scoreState: .pendingScore)
        let settlement = try await service.settle(
            cycle: cycle, mainSleep: pendingSleep, output: output(day: 1),
            row: FeatureRow(cycle: cycle, mainSleep: pendingSleep, recovery: nil, labels: []),
            previousDaytime: nil, at: EngineFixtures.date(day: 2, hour: 7.5)
        )
        #expect(settlement.daily.isPartial == true)
        #expect(settlement.daily.stepsComponent == 0)
        #expect(settlement.daily.sleepComponent == 0)
        #expect(settlement.ladder.sleepMicrolives == 0)
        // 短睡（5 h）但未打分：TST 不进阶梯与结算；打分了才算短睡。
        let scoredShort = EngineFixtures.sleep(day: 1, durationHours: 5)
        let short = try await service.settle(
            cycle: cycle, mainSleep: scoredShort, output: output(day: 1),
            row: FeatureRow(cycle: cycle, mainSleep: scoredShort, recovery: nil, labels: []),
            previousDaytime: nil, at: EngineFixtures.date(day: 2, hour: 7.5)
        )
        #expect(short.daily.sleepComponent < 0)
        #expect(short.ladder.sleepMicrolives < 0)
    }

    // MARK: - 解除校准中之后

    @Test("库里数据够解除校准中：显示整数与年龄行出来、体型平滑推进、RHR 贡献来自 engineRun 事件的 DLM 水平")
    func exitsCalibrationWithEnoughHistory() async throws {
        let store = try makeStore()
        // 第 0–59 天三件套 + Apple 日聚合（步速）+ engineRun 事件（RHR 水平）。
        let history = EngineFixtures.consecutiveDays(60)
        let fetchedAt = EngineFixtures.date(day: 400)
        for record in history.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
        for record in history.sleeps { _ = try await store.ingest(sleep: record, fetchedAt: fetchedAt) }
        for record in history.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
        }
        for day in 0..<60 { _ = try await store.ingest(appleDaily: EngineFixtures.appleDaily(day: day), fetchedAt: fetchedAt) }
        let encoder = JSONEncoder()
        try await store.appendEvents((0..<60).map { day in
            (cycleID: "\(day + 1)", kind: EngineService.engineRunEventKind,
             detail: try encoder.encode(output(day: day)), at: EngineFixtures.date(day: 60, hour: 7))
        })
        // 近 8 周 3 条 VO2 max 样本（40 天前、20 天前、5 天前）。
        let health = StubHealth(vo2: fitnessReadings)
        let service = try makeService(store: store, health: health)

        let settlement = try await settle(service, day: 60, output: output(day: 60))
        #expect(settlement.weekly.isCalibrating == false)
        #expect(settlement.weekly.displayedDelta != nil)
        #expect(settlement.ageLine.hasPrefix("比实际"))
        let events = try await weeklyEvents(in: store)
        let event = try #require(events.first)
        #expect(event.gate.scoredNights == 60)
        #expect(event.gate.sriValidWeeks == 5)
        #expect(event.gate.vo2MaxSamples == 3)
        #expect(event.gate.vo2MaxSamplesTotal == 3)
        #expect(event.gate.walkingSpeedWeeks >= 4)
        #expect(event.gate.daysSinceFirstScored == 61)
        // RHR 贡献非灰：水平来自事件里的 DLM 输出（52 bpm，参照 60 → 偏年轻）。
        let rhr = try #require(event.estimate.contributions.first { $0.metric == .sleepRHR })
        #expect(rhr.isGreyed == false)
        #expect(rhr.years < 0)
        // 体型平滑：首次推进 = Δ。
        #expect(event.bodyShape.smoothedDelta == settlement.weekly.delta)
        #expect(event.bodyShape.lastWeekIndex == settlement.weekly.weekIndex)
        // VO2 样本查全部历史（观测只用近 60 日、至多 90 日，校准门还要累计条数）。
        #expect(await health.lastRange == Date.distantPast..<EngineFixtures.date(day: 61, hour: 7.5))
    }

    @Test("解除是一次性的：解除后 SRI 有效周跌到 3（门又判校准中），年龄行照出、体型照推进")
    func exitedUserStaysReleasedWhenCountsDrop() async throws {
        let store = try makeStore()
        // 第 0–59 天三件套 + Apple 日聚合 + engineRun 事件，之后没有新睡眠（例如摘表）。
        let history = EngineFixtures.consecutiveDays(60)
        let fetchedAt = EngineFixtures.date(day: 400)
        for record in history.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
        for record in history.sleeps { _ = try await store.ingest(sleep: record, fetchedAt: fetchedAt) }
        for record in history.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
        }
        for day in 0..<60 { _ = try await store.ingest(appleDaily: EngineFixtures.appleDaily(day: day), fetchedAt: fetchedAt) }
        let encoder = JSONEncoder()
        try await store.appendEvents((0..<60).map { day in
            (cycleID: "\(day + 1)", kind: EngineService.engineRunEventKind,
             detail: try encoder.encode(output(day: day)), at: EngineFixtures.date(day: 60, hour: 7))
        })
        let health = StubHealth(vo2: [
            (EngineFixtures.date(day: 20), 44), (EngineFixtures.date(day: 40), 45), (EngineFixtures.date(day: 55), 46),
        ])
        let service = try makeService(store: store, health: health)

        let exited = try await settle(service, day: 60, output: output(day: 60))
        #expect(exited.weekly.isCalibrating == false)
        let shownDelta = try #require(exited.weekly.displayedDelta)

        // 两周后（第 75 天清晨）：第 60 天之后没有睡眠，5 个周窗里末两个（第 60–67、67–74 天）不足 5 个有效日
        // → SRI 有效周 3 < 4，门按本周计数判校准中；其余三门仍过。
        let later = try await settle(service, day: 74, output: output(day: 74))
        let events = try await weeklyEvents(in: store)
        #expect(events.count == 2)
        let second = try #require(events.last)
        #expect(second.gate.sriValidWeeks == 3)
        #expect(later.weekly.isCalibrating == false, "已解除过：锁存")
        #expect(later.weekly.displayedDelta == shownDelta)
        #expect(later.ageLine.hasPrefix("比实际"))
        #expect(second.bodyShape.lastWeekIndex == later.weekly.weekIndex, "体型照推进")
    }

    /// 第 0–59 天三件套 + Apple 日聚合 + engineRun 事件（与 `exitsCalibrationWithEnoughHistory` 同一份库）。
    private func seededStore(days: Int = 60) async throws -> VitalsStore {
        let store = try makeStore()
        let history = EngineFixtures.consecutiveDays(days)
        let fetchedAt = EngineFixtures.date(day: 400)
        for record in history.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
        for record in history.sleeps { _ = try await store.ingest(sleep: record, fetchedAt: fetchedAt) }
        for record in history.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
        }
        for day in 0..<days { _ = try await store.ingest(appleDaily: EngineFixtures.appleDaily(day: day), fetchedAt: fetchedAt) }
        let encoder = JSONEncoder()
        try await store.appendEvents((0..<days).map { day in
            (cycleID: "\(day + 1)", kind: EngineService.engineRunEventKind,
             detail: try encoder.encode(output(day: day)), at: EngineFixtures.date(day: days, hour: 7))
        })
        return store
    }

    @Test("年龄账本在版本变化后重算一次、之后增量 = 全量（阶段 7 Task 6：AgeEngine 3.3.0 → 3.4.0）")
    func ledgerRecomputedOnceAfterVersionChange() async throws {
        let health = StubHealth(vo2: [
            (EngineFixtures.date(day: 20), 44), (EngineFixtures.date(day: 40), 45), (EngineFixtures.date(day: 55), 46),
        ])
        let store = try await seededStore()
        let service = try makeService(store: store, health: health)
        let first = try await settle(service, day: 60, output: output(day: 60))
        #expect(try await weeklyEvents(in: store).count == 1)

        // 把本周的 `_ageWeekly` 标成旧版本（升级前存下的）：同一周再结算 → 版本不等、整行作废，重算一次（账本从空重建）。
        let stored = try #require(try await store.loadState(featureKey: AgeService.weeklyFeatureKey))
        try await store.saveState(featureKey: AgeService.weeklyFeatureKey, payload: stored.data, engineVersion: "3.3.0", at: .distantPast)
        let lagBefore = try #require(try await store.loadState(featureKey: AgeService.ageLagFeatureKey)).data
        let shapeBefore = try #require(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey)).data
        let recomputed = try await settle(service, day: 60, output: output(day: 60))
        let events = try await weeklyEvents(in: store)
        #expect(events.count == 2, "版本变了：重算一次、落一条事件")
        #expect(events.last?.ageEngineVersion == AgeEngine.version)
        #expect(recomputed.weekly == first.weekly, "同一份输入：重算 = 原估计")
        // 滞后与体型同一周不推进第二次（显示不会因重算提前改）。
        #expect(try await store.loadState(featureKey: AgeService.ageLagFeatureKey)?.data == lagBefore)
        #expect(try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey)?.data == shapeBefore)

        // 同一周第三次结算（纪元 2026-09-01 周二：第 61 天清晨是周日）：新版本的记录照常复用，不再重算。
        _ = try await settle(service, day: 60, output: output(day: 60))
        #expect(try await weeklyEvents(in: store).count == 2)

        // 下一周（第 62 天清晨，周一）的增量周更（账本续用）= 一份全新库在同一时刻的全量周更（账本从空整表）。
        let nextWeek = try await settle(service, day: 61, output: output(day: 61))
        #expect(try await weeklyEvents(in: store).count == 3)
        let freshStore = try await seededStore()
        let freshService = try makeService(store: freshStore, health: health)
        let full = try await settle(freshService, day: 61, output: output(day: 61))
        #expect(nextWeek.weekly.delta == full.weekly.delta)
        #expect(nextWeek.weekly.interval == full.weekly.interval)
        #expect(nextWeek.weekly.contributions == full.weekly.contributions)
        let incrementalGate = try #require(try await weeklyEvents(in: store).last?.gate)
        let fullGate = try #require(try await weeklyEvents(in: freshStore).last?.gate)
        #expect(incrementalGate == fullGate)
    }

    // MARK: - A changed formula (AgeEngine 3.8.0; the preregistration of 25 December 2026)

    private func lagState(in store: VitalsStore) async throws -> (state: DisplayLagState, version: String) {
        let row = try #require(try await store.loadState(featureKey: AgeService.ageLagFeatureKey))
        return (try JSONDecoder().decode(DisplayLagState.self, from: row.data), row.engineVersion)
    }

    /// Turns this week's rows into what an older version would have left: its own number, in its own name.
    private func rewind(_ store: VitalsStore, to version: String, showing delta: Int) async throws {
        var lag = try await lagState(in: store).state
        lag.displayedDelta = delta
        lag.lastRounded = delta
        try await store.saveState(
            featureKey: AgeService.ageLagFeatureKey, payload: try JSONEncoder().encode(lag), engineVersion: version, at: .distantPast
        )
        let weekly = try #require(try await store.loadState(featureKey: AgeService.weeklyFeatureKey))
        try await store.saveState(featureKey: AgeService.weeklyFeatureKey, payload: weekly.data, engineVersion: version, at: .distantPast)
    }

    /// The week's estimate gone, as after a backfill: the next settlement works it out again.
    private func forgetTheWeek(in store: VitalsStore) async throws {
        try await store.saveState(
            featureKey: AgeService.weeklyFeatureKey, payload: Data("gone".utf8), engineVersion: AgeEngine.version, at: .distantPast
        )
    }

    @Test("On a store written by an older formula the first settlement shows the new number, within a week already counted, and only the first", arguments: ["3.6.0", "3.7.0", "3.7.1"])
    func theFirstSettlementAfterTheUpdateShowsTheNewNumber(oldVersion: String) async throws {
        let store = try await seededStore()
        let health = StubHealth(vo2: fitnessReadings)
        let service = try makeService(store: store, health: health)
        // Fitness 45, 4.90 above the median: −1.559735; heart rate 52, 8 under 60: −0.679972; sleep regularity 95: −0.520550.
        let saturday = try await settle(service, day: 59, output: output(day: 59))
        #expect(abs(saturday.weekly.delta + 2.760258) < 1e-5)
        #expect(saturday.weekly.displayedDelta == -3)

        // The update arrives that day, on a store where the week has been counted and 0 is shown.
        try await rewind(store, to: oldVersion, showing: 0)
        let sunday = try await settle(service, day: 60, output: output(day: 60))
        #expect(sunday.weekly.weekIndex == saturday.weekly.weekIndex)
        #expect(sunday.weekly.displayedDelta == -3)
        let stored = try await lagState(in: store)
        #expect(stored.state.displayedDelta == -3 && stored.version == AgeEngine.version)
        #expect(try await weeklyEvents(in: store).map(\.ageEngineVersion) == [AgeEngine.version, AgeEngine.version])

        // Not a second time: worked out again that Sunday with other readings, the centre is far from −3, and the lag holds the number.
        await health.add((EngineFixtures.date(day: 61, hour: 1), 75))
        await health.add((EngineFixtures.date(day: 61, hour: 2), 75))
        try await forgetTheWeek(in: store)
        let again = try await settle(service, day: 60, output: output(day: 60))
        #expect(again.weekly.delta < -5)
        #expect(again.weekly.displayedDelta == -3)
    }

    @Test("A version that does not change the formula leaves the lag to its two weeks: a row of 3.8.0 is not replaced at once")
    func aRowOfTheSameFormulaKeepsTheLag() async throws {
        let store = try await seededStore()
        let service = try makeService(store: store, health: StubHealth(vo2: fitnessReadings))
        _ = try await settle(service, day: 59, output: output(day: 59))
        try await rewind(store, to: "3.8.0", showing: 0)
        try await forgetTheWeek(in: store)
        #expect(try await settle(service, day: 60, output: output(day: 60)).weekly.displayedDelta == 0, "the same week")
        #expect(try await settle(service, day: 61, output: output(day: 61)).weekly.displayedDelta == 0, "the first week it crosses")
        #expect(try await settle(service, day: 68, output: output(day: 68)).weekly.displayedDelta == -3, "the second")
    }

    // MARK: - 阶段 7 Task 7：活动步数与 VO2 max 高温剔除

    /// 第 d 天白天（07:00–23:00，与 `settle` 的上一周期白天同一窗）里的一次锻炼。
    private func workout(
        day: Int, fromHour: Double, minutes: Double, kind: WorkoutActivityKind, mets: Double? = nil, celsius: Double? = nil
    ) -> WorkoutRecord {
        let start = EngineFixtures.date(day: day, hour: fromHour)
        return WorkoutRecord(
            workoutID: WorkoutID("w\(day)-\(fromHour)"), start: start, end: start.addingTimeInterval(minutes * 60), sport: nil,
            strain: nil, zoneDurations: [], source: .appleWatch, activityKind: kind, averageMETs: mets, weatherTemperatureCelsius: celsius
        )
    }

    private func activityEvents(in store: VitalsStore) async throws -> [ActivityEquivalentsEvent] {
        try await store.events(kind: ActivityEquivalentsEvent.kind).map {
            try JSONDecoder().decode(ActivityEquivalentsEvent.self, from: $0.detail)
        }
    }

    @Test("骑行日：微生命步数项读活动步数（步数 + 净当量），落一条 activityEquivalents 事件；步行锻炼不折、不落")
    func settlementUsesActivityTotal() async throws {
        let store = try makeStore()
        let activity = StubActivity(
            workouts: [
                workout(day: 3, fromHour: 9, minutes: 60, kind: .nonAmbulatory, mets: 8),     // 7800
                workout(day: 3, fromHour: 18, minutes: 40, kind: .ambulatory, mets: 4),       // 不折
            ],
            countedPerWorkout: [.steps: 300]
        )
        let service = try makeService(store: store, activity: activity)
        let settled = try await settle(service, day: 3, output: output(day: 3), previousSteps: 4_000)
        let expected = ActivityEquivalents.compute(
            steps: 4_000, stepsDuringWorkouts: 300, workouts: [workout(day: 3, fromHour: 9, minutes: 60, kind: .nonAmbulatory, mets: 8)],
            pushCount: nil, usesWheelchair: false
        )
        #expect(expected.total == 11_500)
        let reference = DailyMicrolifeSettler.settle(
            steps: 11_500, totalSleepTime: EngineFixtures.sleep(day: 3).totalSleepTime, labels: [], profile: profile,
            lifeTable: try LifeTable.bundled(region: "US")
        )
        #expect(settled.daily == reference)
        let events = try await activityEvents(in: store)
        #expect(events.count == 1)
        #expect(events.first?.equivalents == expected)
        #expect(events.first?.daytimeCycleID == CycleID("3"))
        #expect(events.first?.creditedWorkouts == 1)
        #expect(await activity.countedRequests == [.steps])

        // 只有步行锻炼的一天：活动步数 = 步数，与没有锻炼源逐位相同，不落事件。
        let walkStore = try makeStore()
        let walkOnly = StubActivity(workouts: [workout(day: 3, fromHour: 18, minutes: 40, kind: .ambulatory, mets: 4)])
        let walked = try await settle(try makeService(store: walkStore, activity: walkOnly), day: 3, output: output(day: 3), previousSteps: 4_000)
        let plain = try await settle(try makeService(store: try makeStore()), day: 3, output: output(day: 3), previousSteps: 4_000)
        #expect(walked.daily == plain.daily)
        #expect(try await activityEvents(in: walkStore).isEmpty)
    }

    @Test("锻炼读不到：不折（只看步数）、结算照常；轮椅使用者：推动 + 当量、扣窗内推动、每天落事件")
    func unreadableWorkoutsAndWheelchair() async throws {
        let failing = try makeService(store: try makeStore(), activity: StubActivity(workouts: [], failing: true))
        let failed = try await settle(failing, day: 3, output: output(day: 3), previousSteps: 4_000)
        let plain = try await settle(try makeService(store: try makeStore()), day: 3, output: output(day: 3), previousSteps: 4_000)
        #expect(failed.daily == plain.daily)

        let store = try makeStore()
        let activity = StubActivity(
            workouts: [workout(day: 3, fromHour: 10, minutes: 30, kind: .wheelchair, mets: 6.5)],   // 3900
            countedPerWorkout: [.pushes: 900, .steps: 50]
        )
        let service = try makeService(store: store, activity: activity, usesWheelchair: true)
        let cycle = EngineFixtures.cycle(day: 3, isOpen: true)
        let daytime = AppleDailyRecord(
            cycleID: CycleID("3"), windowStart: EngineFixtures.date(day: 3, hour: 7), windowEnd: EngineFixtures.date(day: 3, hour: 23),
            steps: 150, walkingSpeed: nil, vo2Max: nil, standHours: 9, heartSampleCount: 140,
            fetchedAt: EngineFixtures.date(day: 3, hour: 23), pushCount: 4_000
        )
        _ = try await service.settle(
            cycle: cycle, mainSleep: EngineFixtures.sleep(day: 3), output: output(day: 3), row: nil,
            previousDaytime: daytime, at: EngineFixtures.date(day: 4, hour: 7.5)
        )
        let event = try #require(try await activityEvents(in: store).first)
        #expect(event.equivalents.total == 7_000, "\(String(describing: event.equivalents))")
        #expect(event.equivalents.pushEquivalents == 4_000 && event.equivalents.lowConfidence)
        #expect(await activity.countedRequests == [.pushes])
    }

    @Test("A locked device (research HK-1): the day's workouts or the counts inside them throw the lock from settle, before the activity event is stored; unlocked, the same day settles with them")
    func lockedDayActivityThrows() async throws {
        let store = try await seededStore()
        let activity = StubActivity(
            workouts: [
                workout(day: 59, fromHour: 9, minutes: 60, kind: .nonAmbulatory, mets: 8),
                workout(day: 60, fromHour: 9, minutes: 60, kind: .nonAmbulatory, mets: 8),
            ],
            countedPerWorkout: [.steps: 300]
        )
        let service = try makeService(store: store, health: StubHealth(vo2: fitnessReadings), activity: activity)
        // Day 59 settles this week's number; day 60 (the same week) reuses it, so only the day's own reads are left.
        _ = try await settle(service, day: 59, output: output(day: 59), previousSteps: 4_000)
        #expect(try await activityEvents(in: store).count == 1)
        #expect(try await weeklyEvents(in: store).count == 1)

        for countsOnly in [false, true] {
            await activity.fail(with: HealthSourceError.protectedDataUnavailable, countsOnly: countsOnly)
            await #expect(throws: HealthSourceError.protectedDataUnavailable, "countsOnly \(countsOnly)") {
                try await settle(service, day: 60, output: output(day: 60), previousSteps: 4_000)
            }
            #expect(try await activityEvents(in: store).count == 1, "no activity event for a day read on a locked device")
        }

        await activity.fail(with: nil)
        _ = try await settle(service, day: 60, output: output(day: 60), previousSteps: 4_000)
        #expect(try await activityEvents(in: store).map(\.daytimeCycleID) == [CycleID("59"), CycleID("60")])
        #expect(try await weeklyEvents(in: store).count == 1)
    }

    @Test("A locked device (research HK-1): a heat-window workout read of the weekly update throws the lock before the week's estimate is stored; any other failure of it is still read as none")
    func lockedWeeklyReadsThrow() async throws {
        let store = try makeStore()
        let health = StubHealth()
        let activity = StubActivity(workouts: [])
        let service = try makeService(store: store, health: health, activity: activity)

        await activity.fail(with: HealthSourceError.protectedDataUnavailable)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) { try await settle(service, day: 3, output: output(day: 3)) }
        #expect(try await weeklyEvents(in: store).isEmpty, "no week's estimate from reads the lock hid")
        #expect(try await store.loadState(featureKey: AgeService.weeklyFeatureKey) == nil)

        // Not the lock (not authorized, a failed query): the workouts are read as none and the week settles, as before.
        await activity.fail(with: StubActivity.Failure())
        _ = try await settle(service, day: 3, output: output(day: 3))
        #expect(try await weeklyEvents(in: store).count == 1)
    }

    @Test("周更：近 180 天高温锻炼后的 VO2 样本剔除、个体 SD 进区间，证据随 ageWeekly 事件留痕；没有锻炼源时不剔除")
    func weeklyVO2EvidenceIsRecorded() async throws {
        let hotEnd = EngineFixtures.date(day: 50, hour: 19)
        let health = StubHealth(vo2: [
            (EngineFixtures.date(day: 20), 44), (EngineFixtures.date(day: 40), 45), (EngineFixtures.date(day: 55), 46),
            (hotEnd.addingTimeInterval(1_800), 39),
        ])
        let hot = WorkoutRecord(
            workoutID: WorkoutID("hot"), start: hotEnd.addingTimeInterval(-3_600), end: hotEnd, sport: "running", strain: nil,
            zoneDurations: [], source: .appleWatch, activityKind: .ambulatory, averageMETs: 9, weatherTemperatureCelsius: 33
        )
        let store = try await seededStore()
        let service = try makeService(store: store, health: health, activity: StubActivity(workouts: [hot]))
        _ = try await settle(service, day: 60, output: output(day: 60))
        let event = try #require(try await weeklyEvents(in: store).last)
        let vo2 = try #require(event.vo2)
        #expect(vo2.exclusions.map(\.sampleDate) == [hotEnd.addingTimeInterval(1_800)])
        #expect(vo2.consideredSamples == 4 && vo2.sdSamples == 3 && vo2.sampleSD == 1.2)
        let contribution = try #require(event.estimate.contributions.first { $0.metric == .vo2Max })
        // 均值只含三条：45（FRIEND 40 岁参照 40.10 → 偏差 +4.90；until AgeEngine 3.7.1 the HUNT mean, 48.15）。
        #expect(abs(contribution.deviation - (45 - 40.10)) < 1e-9)
        #expect(event.gate.vo2MaxSamplesTotal == 4, "校准门不看剔除")

        let plainStore = try await seededStore()
        _ = try await settle(try makeService(store: plainStore, health: health), day: 60, output: output(day: 60))
        let plainEvent = try #require(try await weeklyEvents(in: plainStore).last)
        #expect(plainEvent.vo2?.exclusions.isEmpty == true)
        #expect(plainEvent.estimate.contributions.first { $0.metric == .vo2Max }?.deviation != contribution.deviation)
    }

    @Test("旧 ageWeekly 事件（没有 vo2 键）照样解得开")
    func legacyWeeklyEventDecodes() async throws {
        let store = try makeStore()
        _ = try await settle(try makeService(store: store), day: 1, output: output(day: 1))
        let stored = try #require(try await store.events(kind: AgeService.weeklyEventKind).first)
        var object = try #require(try JSONSerialization.jsonObject(with: stored.detail) as? [String: Any])
        object.removeValue(forKey: "vo2")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        #expect(try JSONDecoder().decode(AgeWeeklyEvent.self, from: legacy).vo2 == nil)
    }

    @Test("状态行解不开时按空状态处理：不崩、照常周更")
    func corruptStateRowsAreIgnored() async throws {
        let store = try makeStore()
        try await store.saveState(featureKey: AgeService.ageLagFeatureKey, payload: Data("garbage".utf8), engineVersion: AgeEngine.version, at: .distantPast)
        try await store.saveState(featureKey: AgeService.weeklyFeatureKey, payload: Data("garbage".utf8), engineVersion: AgeEngine.version, at: .distantPast)
        let service = try makeService(store: store)
        let settlement = try await settle(service, day: 1, output: output(day: 1))
        #expect(settlement.weekly.isCalibrating == true)
        #expect(try await weeklyEvents(in: store).count == 1)
    }
}
