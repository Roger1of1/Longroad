import Experiment
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import SceneEngine
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 调用计数（触发中枢的补填回调）。
final class CallCounter: Sendable {
    private let value = Mutex(0)

    var count: Int { value.withLock { $0 } }

    func increment() {
        value.withLock { $0 += 1 }
    }
}

/// 可拨的 HR_base：测试里闭包读它，`set` 改它（nil = 不可得）。
final class BaselineBox: Sendable {
    private let value: Mutex<Double?>

    init(_ initial: Double?) {
        value = Mutex(initial)
    }

    var current: Double? { value.withLock { $0 } }

    func set(_ baseline: Double?) {
        value.withLock { $0 = baseline }
    }
}

/// 实验数据通路（阶段 4 Task 8）：真实内存库 + 真场景服务 + 真会话服务 + `ExperimentUnitService`，假 HealthKit。
/// 会话都在 day 0 10:00 开始（缓坡档、周期 cycle-0），HR_base 注入 58。
@Suite("实验数据通路：单元入库、段结局、自评归属、迟到补填（规格 9.2、13、18）", .serialized)
struct ExperimentUnitServiceTests {
    static let seed: UInt64 = 0x5EED_0000_0000_2026
    /// 两因子都固定：走动 10（高）、读段 50（低）→ 每对 50 / 10，段表确定（读 10:00–10:50 走 –11:00 读 –11:50 走 –12:00 读 –12:50 走 –13:00）。
    static let fixed: [ExperimentFactor: FactorMode] = [.walkLength: .fixedHigh, .readingInterval: .fixedLow]

    struct Harness {
        let scene: SceneServiceTests.Harness
        let experiment: ExperimentUnitService
        let service: FocusSessionService
        let notifications: FakeNotificationScheduler
        let baseline: BaselineBox
        let sessionID: UUID
        let lifecycle: [ExperimentFactor: FactorMode]

        /// - `recordsForecastLabels`：分段自评是否落精神预报标签（阶段 4 Task 11；组合根传场景服务的预报输入）。
        init(
            lifecycle: [ExperimentFactor: FactorMode] = [:], baseline: Double? = 58, preferences: AppPreferences? = nil,
            sessionID: UUID = UUID(uuidString: "0E5E7A10-0000-4000-8000-000000002026") ?? UUID(),
            recordsForecastLabels: Bool = false
        ) async throws {
            scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
            preferences?.save(to: scene.defaults)
            let box = BaselineBox(baseline)
            self.baseline = box
            self.lifecycle = lifecycle
            self.sessionID = sessionID
            if recordsForecastLabels {
                let sceneService = scene.service
                experiment = ExperimentUnitService(
                    store: scene.store, health: scene.health, seed: ExperimentUnitServiceTests.seed, defaults: scene.defaults,
                    lifecycle: { lifecycle }, isRestDay: { _ in false }, heartRateBaseline: { box.current },
                    now: scene.clock.closure, forecastInputs: { await sceneService.currentForecastInputs() }
                )
            } else {
                experiment = ExperimentUnitService(
                    store: scene.store, health: scene.health, seed: ExperimentUnitServiceTests.seed, defaults: scene.defaults,
                    lifecycle: { lifecycle }, isRestDay: { _ in false }, heartRateBaseline: { box.current },
                    now: scene.clock.closure
                )
            }
            let notifications = FakeNotificationScheduler()
            self.notifications = notifications
            service = Self.service(scene: scene, notifications: notifications, planner: experiment, sessionID: sessionID)
        }

        private static func service(
            scene: SceneServiceTests.Harness, notifications: FakeNotificationScheduler, planner: ExperimentUnitService, sessionID: UUID
        ) -> FocusSessionService {
            FocusSessionService(
                store: scene.store, scene: scene.service, health: scene.health,
                activity: FakeLiveActivityPresenter(), notifications: notifications,
                now: scene.clock.closure, idGenerator: { sessionID }, planner: planner
            )
        }

        /// 与 `service` 共用库、场景服务、时钟与规划者的会话服务（重启后的进程用它）。
        func makeService() -> FocusSessionService {
            Self.service(scene: scene, notifications: notifications, planner: experiment, sessionID: sessionID)
        }

        /// 本场的单元（读段序号升序）。
        func units() async throws -> [ExperimentUnit] {
            try await scene.store.experimentUnits(sessionID: sessionID.uuidString).map { try ExperimentCodec.decodeUnit($0.payload) }
        }

        /// 起点 10:00 后 `minutes` 分钟。
        func at(_ minutes: Double) -> Date {
            Fixture.at(day: 0, hour: 10).addingTimeInterval(minutes * 60)
        }

        /// 以 10:00 为零点的 5 分钟桶：心率与步数两张表整张换掉。
        func setBuckets(heartRate: [Double: Double], steps: [Double: Double] = [:]) async {
            await scene.querying.setBucketStatistics(
                Dictionary(uniqueKeysWithValues: heartRate.map { (at($0.key), $0.value) }), for: .heartRate
            )
            await scene.querying.setBucketStatistics(
                Dictionary(uniqueKeysWithValues: steps.map { (at($0.key), $0.value) }), for: .stepCount
            )
        }

        /// 走动 0 两桶各 450 步、走动 1 两桶各 150 步（以 10:00 为零点的分钟 → 步数）。
        static let standardSteps: [Double: Double] = [50: 450, 55: 450, 110: 150, 115: 150]

        /// 读段 0 满 10 桶心率 70；走动 0 心率 95；读段 1 只有 11:00 一桶心率 72；步数见 `standardSteps`。
        func standardBuckets() async {
            var heartRate: [Double: Double] = [:]
            for minute in stride(from: 0.0, through: 45, by: 5) { heartRate[minute] = 70 }
            heartRate[50] = 95
            heartRate[55] = 95
            heartRate[60] = 72
            await setBuckets(heartRate: heartRate, steps: Self.standardSteps)
        }
    }

    // MARK: - 开始

    @Test("开始读书会话按计划写单元：单元数 = 预排读段数，每个读段恰好一条（规格 13）")
    func startWritesOneUnitPerPlannedReading() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)

        // 与直接调用计划器（同一上下文：缓坡、周期 cycle-0、无引擎输出、实验开）逐位相同。
        let context = ExperimentContextBuilder.context(
            kind: .reading, tier: .steady, explicitRhythm: nil, preferences: AppPreferences(), latestOutput: nil,
            cycleID: "cycle-0", seed: Self.seed, factorModes: [:], isRestDay: false
        )
        let expected = ExperimentPlanner.plan(sessionID: harness.sessionID, start: harness.at(0), context: context)
        #expect(expected.experimentTag == Experiment.protocolTag)
        #expect(state.plannedSegments == FocusSessionMachine.plannedSegments(kind: .reading, start: harness.at(0), rhythms: expected.rhythms))
        #expect(state.experimentArm == Experiment.protocolTag)
        #expect(state.rhythm == expected.rhythms[0])

        let units = try await harness.units()
        let readings = state.plannedSegments.filter { $0.kind == .reading }
        #expect(units == expected.units)
        #expect(units.count == readings.count)
        #expect(units.map(\.readingIndex) == Array(0..<readings.count))
        #expect(units.map(\.plannedStart) == readings.map(\.start))
        #expect(units.map(\.plannedEnd) == readings.map(\.end))
        #expect(Set(units.map(\.unitID)).count == units.count)
        #expect(units.allSatisfy { $0.skipReason == nil && $0.cycleID == "cycle-0" && $0.isRestDay == false && $0.statusTier == .steady })
        #expect(units.dropFirst().allSatisfy { $0.pWalk == 0.5 } && units.allSatisfy { $0.pInterval == 0.5 || $0.readingIndex >= 6 })
        // 结局在开始时全空；行的键列是单元字段的副本。
        #expect(units.allSatisfy { $0.effectiveMinutes == nil && $0.rating == nil && $0.hrCoverage == nil })
        let rows = try await harness.scene.store.experimentUnits(sessionID: harness.sessionID.uuidString)
        #expect(rows.map(\.unitID) == units.map(\.unitID))
        #expect(rows.allSatisfy { $0.cycleID == "cycle-0" && $0.updatedAt == harness.at(0) })
        // 记录列带实验标签；走动通知每段按自己的分钟数。
        #expect(try await harness.scene.store.activeFocusSession()?.experimentArm == Experiment.protocolTag)
        let walks = state.plannedSegments.filter { $0.kind == .walking }.prefix(FocusConstants.notificationCap)
        #expect(await harness.notifications.scheduled.map(\.body) == walks.map { "走 \(Int($0.minutes)) 分钟" })

        // 「重启」：新的会话服务从库里载入，每对节奏（由段表反推）与标签不变。
        let restarted = try #require(try await harness.makeService().currentSession())
        #expect(restarted == state)
        #expect(restarted.pairRhythms == state.pairRhythms)
        #expect(restarted.pairRhythms.first == expected.rhythms.first)
        #expect(restarted.pairRhythms.count == state.plannedSegments.filter { $0.kind == .walking }.count)
    }

    @Test("显式节奏开始：不随机化、单元 skipReason = explicitRhythm")
    func explicitRhythmSkipsRandomization() async throws {
        let harness = try await Harness()
        let explicit = Rhythm(readingMinutes: 30, walkingMinutes: 6)   // 36 分钟一对，3 小时恰好 5 对
        let state = try await harness.service.start(kind: .reading, rhythm: explicit)

        #expect(state.rhythm == explicit)
        #expect(state.pairRhythms.allSatisfy { $0 == explicit } && !state.pairRhythms.isEmpty)
        #expect(state.experimentArm == nil)
        let units = try await harness.units()
        #expect(units.count == state.plannedSegments.filter { $0.kind == .reading }.count)
        #expect(units.allSatisfy { $0.skipReason == .explicitRhythm })
        #expect(units.allSatisfy { $0.pWalk == nil && $0.pInterval == nil && $0.walkBeforeHigh == nil && $0.intervalHigh == nil })
        #expect(units.allSatisfy { $0.assignedReadingMinutes == 30 })
        #expect(units.dropFirst().allSatisfy { $0.walkBeforeMinutes == 6 })
    }

    @Test("急性候选日：单元 skipReason = acuteCandidate、节奏为表值；关掉实验与覆盖了该档同样不随机化")
    func acuteCandidateDayUsesTableRhythm() async throws {
        let harness = try await Harness()
        // 今晨（周期 cycle-0）的引擎输出：R2 黄、当日 WEEKEND。更早一条同周期的输出不是黄——取记录时刻最新的一条。
        let calm = DailyEngineOutput(
            cycleID: CycleID("cycle-0"), dayIndex: 30,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: false),
            labels: [], features: [:], baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: .unavailable, longTermFindings: [], behaviorFindings: [], degradations: []
        )
        let yellow = DailyEngineOutput(
            cycleID: CycleID("cycle-0"), dayIndex: 30,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: false),
            labels: [.weekend], features: [:], baselineZ: [:], acute: .illnessCandidate, acuteIsYellow: true, cusumStatistic: 0,
            cusumIsRed: false, band: .unavailable, longTermFindings: [], behaviorFindings: [], degradations: []
        )
        try await harness.scene.store.appendEvent(
            cycleID: "cycle-0", kind: EngineService.engineRunEventKind, detail: JSONEncoder().encode(calm), at: Fixture.at(day: 0, hour: 7.4)
        )
        try await harness.scene.store.appendEvent(
            cycleID: "cycle-0", kind: EngineService.engineRunEventKind, detail: JSONEncoder().encode(yellow), at: Fixture.at(day: 0, hour: 7.5)
        )

        let state = try await harness.service.start(kind: .reading)
        #expect(state.experimentArm == nil)
        #expect(state.pairRhythms.allSatisfy { $0 == FocusConstants.Rhythms.steady } && !state.pairRhythms.isEmpty)
        let units = try await harness.units()
        #expect(!units.isEmpty)
        #expect(units.allSatisfy { $0.skipReason == .acuteCandidate && $0.pInterval == nil && $0.assignedReadingMinutes == 40 })
        #expect(units.allSatisfy { $0.labelsAtStart == ["WEEKEND"] })

        // 实验关掉：单元照样落库，记 disabled；覆盖了缓坡档：用覆盖值，记 userOverride。
        let override = Rhythm(readingMinutes: 45, walkingMinutes: 6)
        for (preferences, reason, rhythm) in [
            (AppPreferences(experimentEnabled: false), SkipReason.disabled, FocusConstants.Rhythms.steady),
            (AppPreferences(rhythmOverrides: RhythmOverrides(steady: override)), SkipReason.userOverride, override),
        ] {
            let other = try await Harness(preferences: preferences)
            let started = try await other.service.start(kind: .reading)
            #expect(started.experimentArm == nil && started.rhythm == rhythm)
            let skipped = try await other.units()
            #expect(!skipped.isEmpty && skipped.allSatisfy { $0.skipReason == reason })
        }

        // 运动会话没有单元。
        let exercise = try await Harness()
        _ = try await exercise.service.start(kind: .exercise)
        #expect(try await exercise.units().isEmpty)
    }

    // MARK: - 结束

    @Test("结束填有效时长与段心率；覆盖不足留待补填")
    func endFillsEffectiveMinutesAndSegmentHeartRate() async throws {
        let harness = try await Harness(lifecycle: Self.fixed)
        _ = try await harness.service.start(kind: .reading)
        await harness.standardBuckets()
        harness.scene.clock.set(harness.at(80))   // 11:20，读段 1 读了 20 分钟
        _ = try await harness.service.end(reason: .user)

        let units = try await harness.units()
        try #require(units.count == 3)
        // 读段 0：读满 50 分钟，10 桶全有心率 70 → 抬升 12、覆盖 1，当即定稿。
        #expect(units[0].effectiveMinutes == 50 && units[0].truncatedByTimeout == false)
        #expect(units[0].hrCoverage == 1 && units[0].hrElevationBPM == 12 && units[0].hrBaselineBPM == 58)
        #expect(units[0].hrFinalizedAt == harness.at(80))
        // 读段 1：读了 20 分钟，4 桶只有 1 桶有心率 → 覆盖 25% < 60%，抬升照记、不定稿（留给迟到补填）。
        #expect(units[1].effectiveMinutes == 20 && units[1].truncatedByTimeout == false)
        #expect(units[1].hrCoverage == 0.25 && units[1].hrElevationBPM == 14)
        #expect(units[1].hrFinalizedAt == nil)
        // 读段 2：没开始，没有心率窗口，当即定稿、结局为空。
        #expect(units[2].effectiveMinutes == 0 && units[2].hrCoverage == nil && units[2].hrElevationBPM == nil)
        #expect(units[2].hrFinalizedAt == harness.at(80))
        // 合格判定：读段 0、1 合格（≥ 10 分钟、未兜底），读段 2 过短。
        #expect(units.map { UnitEligibility.evaluate(unit: $0, dayLabels: [], acuteCandidateActive: false).eligible } == [true, true, false])
        let rows = try await harness.scene.store.experimentUnits(sessionID: harness.sessionID.uuidString)
        #expect(rows.allSatisfy { $0.updatedAt == harness.at(80) })

        // 兜底收尾的会话：整场都记被兜底截断（裁定 R4-7-1），前面完整的读段也不合格。
        let timedOut = try await Harness(lifecycle: Self.fixed)
        _ = try await timedOut.service.start(kind: .reading)
        timedOut.scene.clock.set(timedOut.at(185))
        try await timedOut.service.checkTimeout()
        let truncated = try await timedOut.units()
        #expect(truncated.map(\.effectiveMinutes) == [50, 50, 50])
        #expect(truncated.allSatisfy { $0.truncatedByTimeout == true })
        #expect(truncated.allSatisfy { !UnitEligibility.evaluate(unit: $0, dayLabels: [], acuteCandidateActive: false).eligible })
    }

    @Test("走动段步数与采纳标志")
    func walkStepsAndAdoption() async throws {
        let harness = try await Harness(lifecycle: Self.fixed)
        _ = try await harness.service.start(kind: .reading)
        await harness.standardBuckets()
        harness.scene.clock.set(harness.at(125))   // 12:05，读段 2 读了 5 分钟
        _ = try await harness.service.end(reason: .user)

        let units = try await harness.units()
        try #require(units.count == 3)
        // k = 0 前面没有走动段。
        #expect(units[0].walkBeforeSteps == nil && units[0].walkAdopted == nil)
        // 走动 0（10:50–11:00，10 分钟）900 步 ≥ 80 × 10 → 采纳。
        #expect(units[1].walkBeforeMinutes == 10 && units[1].walkBeforeSteps == 900 && units[1].walkAdopted == true)
        // 走动 1（11:50–12:00）300 步 < 800 → 未采纳。
        #expect(units[2].walkBeforeSteps == 300 && units[2].walkAdopted == false)

        // 会话在走动段里结束：那段只数到结束时刻，它后面的读段没开始。
        let early = try await Harness(lifecycle: Self.fixed)
        _ = try await early.service.start(kind: .reading)
        await early.standardBuckets()
        early.scene.clock.set(early.at(55))   // 10:55，走动 0 走了 5 分钟
        _ = try await early.service.end(reason: .user)
        let cut = try await early.units()
        try #require(cut.count == 3)
        #expect(cut[1].effectiveMinutes == 0 && cut[1].walkBeforeSteps == 450 && cut[1].walkAdopted == false)
        #expect(cut[2].walkBeforeSteps == nil)
    }

    // MARK: - 自评

    @Test("会话自评归属到结束所在读段")
    func sessionRatingIsAttributedToReading() async throws {
        let rating = try #require(SelfRating(rawValue: 4))
        // 在走动 0 里（10:53）结束：自评归前一读段 0，延迟 = 走动已过 3 分钟。
        let inWalk = try await Harness(lifecycle: Self.fixed)
        _ = try await inWalk.service.start(kind: .reading)
        inWalk.scene.clock.set(inWalk.at(53))
        _ = try await inWalk.service.end(reason: .user)
        inWalk.scene.clock.set(inWalk.at(56))
        try await inWalk.service.rate(rating)
        let walkUnits = try await inWalk.units()
        try #require(walkUnits.count == 3)
        #expect(walkUnits[0].rating == 4 && walkUnits[0].ratingSource == .sessionEnd)
        #expect(walkUnits[0].ratingAt == inWalk.at(56) && walkUnits[0].ratingDelayMinutes == 3)
        #expect(walkUnits.dropFirst().allSatisfy { $0.rating == nil })

        // 在读段 1 里（11:20，读了 20 分钟）结束：归读段 1，延迟 0。
        let inReading = try await Harness(lifecycle: Self.fixed)
        _ = try await inReading.service.start(kind: .reading)
        inReading.scene.clock.set(inReading.at(80))
        _ = try await inReading.service.end(reason: .user)
        try await inReading.service.rate(rating)
        let readingUnits = try await inReading.units()
        try #require(readingUnits.count == 3)
        #expect(readingUnits.map(\.rating) == [nil, 4, nil])
        #expect(readingUnits[1].ratingDelayMinutes == 0 && readingUnits[1].ratingSource == .sessionEnd)

        // 读段 1 只读了 5 分钟就结束：不合格单位，自评不进实验（会话记录照常有自评）。
        let short = try await Harness(lifecycle: Self.fixed)
        _ = try await short.service.start(kind: .reading)
        short.scene.clock.set(short.at(65))
        _ = try await short.service.end(reason: .user)
        try await short.service.rate(rating)
        #expect(try await short.units().allSatisfy { $0.rating == nil })
        #expect(try await short.service.currentSession()?.selfRating == rating)
    }

    @Test("分段自评写对应单元且不覆盖已有自评")
    func segmentRatingWritesUnitWithoutOverwriting() async throws {
        let harness = try await Harness(lifecycle: Self.fixed)
        _ = try await harness.service.start(kind: .reading)
        let two = try #require(SelfRating(rawValue: 2))
        let five = try #require(SelfRating(rawValue: 5))
        let four = try #require(SelfRating(rawValue: 4))

        // 读段 0 结束（10:50）后 2 分钟起身时点了 2：写读段 0，延迟 2 分钟（会话未结束，按预排终点算）。
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 0, rating: two, at: harness.at(52))
        var units = try await harness.units()
        try #require(units.count == 3)
        #expect(units[0].rating == 2 && units[0].ratingSource == .segmentPrompt && units[0].ratingDelayMinutes == 2)
        #expect(units[0].ratingAt == harness.at(52))
        // 再点一次：首击为准。
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 0, rating: five, at: harness.at(53))
        #expect(try await harness.units()[0].rating == 2)

        // 会话在走动 0 里结束、结束自评归到读段 0：已有分段自评，不覆盖。
        harness.scene.clock.set(harness.at(54))
        _ = try await harness.service.end(reason: .user)
        try await harness.service.rate(four)
        units = try await harness.units()
        #expect(units[0].rating == 2 && units[0].ratingSource == .segmentPrompt)
        #expect(units[0].effectiveMinutes == 50, "结束写有效时长时保留了先前的分段自评")
        #expect(try await harness.service.currentSession()?.selfRating == four)

        // 另一个读段的分段自评照写；不存在的会话什么也不做。
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 1, rating: five, at: harness.at(60))
        #expect(try await harness.units()[1].rating == 5)
        await harness.experiment.segmentRated(sessionID: UUID(), readingIndex: 0, rating: five, at: harness.at(60))
        #expect(try await harness.units().map(\.rating) == [2, 5, nil])
    }

    @Test("分段自评落精神预报标签：参考时刻 = 该读段结束，首击为准；没接预报输入时不落")
    func segmentRatingRecordsForecastLabel() async throws {
        let harness = try await Harness(lifecycle: Self.fixed, recordsForecastLabels: true)
        _ = try await harness.service.start(kind: .reading)
        let two = try #require(SelfRating(rawValue: 2))
        let five = try #require(SelfRating(rawValue: 5))

        // 读段 0（10:00–10:50）结束后 2 分钟点了 2；再点一次不算。
        harness.scene.clock.set(harness.at(52))
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 0, rating: two, at: harness.at(52))
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 0, rating: five, at: harness.at(53))
        let events = try await harness.scene.store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind)
        try #require(events.count == 1)
        let label = try CanonicalJSON.decode(ForecastLabel.self, from: events[0].detail)
        #expect(label.referenceTime == harness.at(50))
        #expect(label.rating == 2)
        #expect(label.inputs == (await harness.scene.service.currentForecastInputs()))
        #expect(events[0].recordedAt == harness.at(52))

        // 找不到单元的分段自评什么也不落。
        await harness.experiment.segmentRated(sessionID: UUID(), readingIndex: 0, rating: five, at: harness.at(60))
        #expect(try await harness.scene.store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind).count == 1)

        // 默认（组合根没接预报输入）：分段自评照写单元，不落标签。
        let plain = try await Harness(lifecycle: Self.fixed)
        _ = try await plain.service.start(kind: .reading)
        await plain.experiment.segmentRated(sessionID: plain.sessionID, readingIndex: 0, rating: two, at: plain.at(52))
        #expect(try await plain.units()[0].rating == 2)
        #expect(try await plain.scene.store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind).isEmpty)
    }

    // MARK: - 迟到补填

    @Test("迟到补填：48 h 内覆盖升到 ≥ 60% 写入；超过 48 h 定稿不再动")
    func lateFillWithinWindowAndFinalizeAfter() async throws {
        let harness = try await Harness(lifecycle: Self.fixed)
        _ = try await harness.service.start(kind: .reading)
        await harness.standardBuckets()
        harness.scene.clock.set(harness.at(80))
        _ = try await harness.service.end(reason: .user)
        let atEnd = try await harness.units()
        try #require(atEnd.count == 3)
        #expect(atEnd[1].hrCoverage == 0.25 && atEnd[1].hrFinalizedAt == nil)

        // +2 h：手表补上了 11:05 一桶（2 / 4 = 50%，仍 < 60%）→ 写入改善、不定稿。HR_base 已变也不影响（沿用结束时的 58）。
        harness.baseline.set(61)
        var heartRate: [Double: Double] = [60: 72, 65: 74]
        for minute in stride(from: 0.0, through: 45, by: 5) { heartRate[minute] = 70 }
        await harness.setBuckets(heartRate: heartRate, steps: Harness.standardSteps)
        harness.scene.clock.set(harness.at(80 + 120))
        await harness.experiment.fillLateOutcomes()
        var units = try await harness.units()
        #expect(units[1].hrCoverage == 0.5 && units[1].hrElevationBPM == 15 && units[1].hrFinalizedAt == nil)
        #expect(units[0] == atEnd[0], "已定稿的读段 0 不动")

        // +3 h：11:10 也到了（3 / 4 = 75% ≥ 60%）→ 写入并定稿。
        heartRate[70] = 76
        await harness.setBuckets(heartRate: heartRate, steps: Harness.standardSteps)
        harness.scene.clock.set(harness.at(80 + 180))
        await harness.experiment.fillLateOutcomes()
        units = try await harness.units()
        #expect(units[1].hrCoverage == 0.75 && units[1].hrElevationBPM == 16 && units[1].hrBaselineBPM == 58)
        #expect(units[1].hrFinalizedAt == harness.at(80 + 180))
        let rows = try await harness.scene.store.experimentUnits(sessionID: harness.sessionID.uuidString)
        #expect(rows[1].updatedAt == harness.at(80 + 180) && rows[0].updatedAt == harness.at(80))

        // 另一场：结束后 48 h 内一直没补上，过了 48 h 以当时值定稿；之后再到的数据不再动它。
        let stale = try await Harness(lifecycle: Self.fixed)
        _ = try await stale.service.start(kind: .reading)
        await stale.standardBuckets()
        stale.scene.clock.set(stale.at(80))
        _ = try await stale.service.end(reason: .user)
        await stale.setBuckets(heartRate: [60: 72, 65: 74, 70: 76, 75: 78])
        stale.scene.clock.set(stale.at(80).addingTimeInterval(AppCoreConstants.ExperimentData.lateFillWindow + 60))
        await stale.experiment.fillLateOutcomes()
        let finalized = try await stale.units()
        try #require(finalized.count == 3)
        #expect(finalized[1].hrCoverage == 0.25 && finalized[1].hrElevationBPM == 14)
        #expect(finalized[1].hrFinalizedAt == stale.at(80).addingTimeInterval(AppCoreConstants.ExperimentData.lateFillWindow + 60))
        stale.scene.clock.advance(by: 3_600)
        await stale.experiment.fillLateOutcomes()
        #expect(try await stale.units() == finalized)
    }

    @Test("HR_base 结束时不可得：抬升留空、不定稿；补填时取当时的 HR_base 算出并定稿")
    func missingBaselineIsFilledLater() async throws {
        let harness = try await Harness(lifecycle: Self.fixed, baseline: nil)
        _ = try await harness.service.start(kind: .reading)
        await harness.standardBuckets()
        harness.scene.clock.set(harness.at(40))
        _ = try await harness.service.end(reason: .user)
        var units = try await harness.units()
        try #require(units.count == 3)
        #expect(units[0].hrCoverage == 1 && units[0].hrElevationBPM == nil && units[0].hrBaselineBPM == nil && units[0].hrFinalizedAt == nil)

        harness.baseline.set(60)
        harness.scene.clock.set(harness.at(100))
        await harness.experiment.fillLateOutcomes()
        units = try await harness.units()
        #expect(units[0].hrElevationBPM == 10 && units[0].hrBaselineBPM == 60 && units[0].hrFinalizedAt == harness.at(100))
    }

    @Test("迟到补填由触发中枢在结算成功后调：settled / provisional / corrected 调，已结算、待打分不调")
    func triggerHubRunsLateFillAfterSuccessfulSettlement() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let calls = CallCounter()
        let coordinator = FakeSettlementPerformer(result: .alreadySettled(CycleID("cycle-0")))
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
            lateOutcomes: { calls.increment() }
        )
        await hub.appBecameActive()
        await coordinator.setResult(.pending(nextAttempt: nil))
        await hub.protectedDataAvailable()
        #expect(calls.count == 0)

        for (index, result) in [SettlementResult.settled(CycleID("cycle-0")), .provisional(CycleID("cycle-0")), .corrected(CycleID("cycle-0"))].enumerated() {
            await coordinator.setResult(result)
            await hub.appBecameActive()
            #expect(calls.count == index + 1)
        }
        #expect(await hub.backgroundRefresh(timeout: 5, backfillTimeout: 1))
        #expect(calls.count == 4)
    }
}
