import Foundation
import HealthKitSource
import ModelEngine
import SwiftData
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 可编排的假 WHOOP 源。
///
/// 修复轮次 1：记录 `sleeps(start:end:)` 的实际入参。复审发现假对象原先直接忽略
/// 这两个参数，导致编排器算错 48 小时回看窗口（符号写反、常量写错、传成
/// cycle.end）时 17 个测试会照常全绿——和 Task 11 里 `FakeHealthQuerying` 忽略
/// 量参数是同一类问题。
actor FakeWhoopSource: WhoopReading {
    /// 存一整批周期，而不是单条 —— 真机上 `/v2/cycle` 一次会返回进行中周期与
    /// 刚闭合的周期两条，挑选逻辑必须在这里被真实地走一遍。
    var cycles: [CycleRecord]
    var recoveryByCycle: [CycleID: RecoveryRecord] = [:]
    var sleepRecords: [SleepRecord] = []
    /// 阶段 3 Task 11 追赶：`cycles(start:end:)` 返回的历史周期（按 start 过滤后原样返回）。
    var historyCycles: [CycleRecord] = []
    var error: WhoopReadError?
    /// 一次性的睡眠拉取失败：下一次起点早于 `cutoff` 的 `sleeps(start:end:)` 抛 `error`，只抛一次（追赶的睡眠分页用它，主路径的回看窗不受影响）。
    private var sleepsFailure: (cutoff: Date, error: WhoopReadError)?
    /// 让 `recentCycles` 在返回前挂起一小段（模拟网络往返），并发合并测试靠它让第二个调用在第一个还在飞时进来。
    var recentCyclesDelay: Duration?
    private(set) var lastSleepsStart: Date?
    private(set) var lastSleepsEnd: Date?
    /// 阶段 1 教训：假对象记录实际调用参数。
    private(set) var recentCyclesCallCount = 0
    private(set) var sleepsStarts: [Date] = []
    private(set) var recoveryCalls: [CycleID] = []
    private(set) var cyclesCalls: [(start: Date, end: Date?)] = []
    /// 阶段 4 收口：`workouts(start:end:)` 返回的锻炼（按 start 过滤），与实际收到的参数。
    var workoutRecords: [WhoopWorkoutRecord] = []
    /// 只让锻炼这一个端点失败（缺 `read:workout`、离线）；主路径不受影响。
    var workoutsError: WhoopReadError?
    private(set) var workoutsCalls: [(start: Date, end: Date?)] = []

    init(cycle: CycleRecord?) { self.cycles = cycle.map { [$0] } ?? [] }
    init(cycles: [CycleRecord]) { self.cycles = cycles }

    func setRecovery(_ recovery: RecoveryRecord, for cycleID: CycleID) {
        recoveryByCycle[cycleID] = recovery
    }

    func setSleeps(_ sleeps: [SleepRecord]) { sleepRecords = sleeps }
    func setHistoryCycles(_ cycles: [CycleRecord]) { historyCycles = cycles }
    /// Task 17：测试中途换整页周期（模拟第二天清晨：上一周期闭合、新周期开启）。
    func setCycles(_ cycles: [CycleRecord]) { self.cycles = cycles }
    func setError(_ error: WhoopReadError?) { self.error = error }
    func failNextSleeps(startingBefore cutoff: Date, with error: WhoopReadError) { sleepsFailure = (cutoff, error) }
    func setRecentCyclesDelay(_ delay: Duration?) { recentCyclesDelay = delay }
    func setWorkouts(_ workouts: [WhoopWorkoutRecord]) { workoutRecords = workouts }
    func setWorkoutsError(_ error: WhoopReadError?) { workoutsError = error }

    /// Task 16：整页原样返回、不挑不排——挑「要结算的」与「上一个」都是编排器的事。
    func recentCycles() async throws -> [CycleRecord] {
        recentCyclesCallCount += 1
        if let recentCyclesDelay { try await Task.sleep(for: recentCyclesDelay) }
        if let error { throw error }
        return cycles
    }

    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        recoveryCalls.append(cycleID)
        if let error { throw error }
        return recoveryByCycle[cycleID]
    }

    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        lastSleepsStart = start
        lastSleepsEnd = end
        sleepsStarts.append(start)
        if let error { throw error }
        if let failure = sleepsFailure, start < failure.cutoff {
            sleepsFailure = nil
            throw failure.error
        }
        return sleepRecords.filter { $0.end >= start }
    }

    /// `/v2/activity/workout?start=`：开始时刻 ≥ start（且 < end）的锻炼。
    func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] {
        workoutsCalls.append((start, end))
        if let error { throw error }
        if let workoutsError { throw workoutsError }
        return workoutRecords.filter { record in
            guard record.start >= start else { return false }
            guard let end else { return true }
            return record.start < end
        }
    }

    /// 追赶：`start` 之后（含）的历史周期加这一页里 start ≥ start 的周期，模拟 `/v2/cycle?start=` 的分页结果。
    func cycles(start: Date, end: Date?) async throws -> [CycleRecord] {
        cyclesCalls.append((start, end))
        if let error { throw error }
        return (historyCycles + cycles).filter { record in
            guard record.start >= start else { return false }
            guard let end else { return true }
            return record.start < end
        }
    }
}

/// 假的 HealthKit 摘要（R-16-4 之后只有 `appleDaily(for:window:)` 一个要求）。
///
/// 是 actor 而不是 struct：要记录编排器**实际传来的**周期号与窗口——传成进行中周期
/// 或传错区间时，返回值一样、参数不一样，只有记下参数才测得出来（修复轮次 1 的教训）。
///
/// 三种可注入的状态对应编排器的分法：`heartSampleCount` 给整数是「读到了」（多少桶
/// 是数据，不是故障）；给 nil 是「读到了记录但没有手表来源」；`error` 非 nil 是「读不到」。
actor FakeHealthSummary: HealthSummarising {
    let heartSampleCount: Int?
    let error: (any Error)?
    /// The reads' version stamp (`fetchedAt`); nil = the window's end. Production stamps a read with the time of the read
    /// (`HealthKitSummaryAdapter`), and the store takes a day whose content changed only under a newer stamp than the stored
    /// one (`VitalsStore.ingest(appleDaily:)`): a test that reads a day again for a window ending earlier than, or at the same
    /// instant as, the stored one passes the read's time, or the store keeps the old window (as `FakeBackfillHealth.fetchStamp`).
    let fetchStamp: Date?
    private(set) var lastCycleID: CycleID?
    private(set) var lastWindow: Range<Date>?
    private(set) var callCount = 0

    /// 默认 150 桶 ≥ 120（R-16-1 的佩戴充分阈值），让不关心数据质量的测试拿到 complete。
    init(heartSampleCount: Int? = 150, error: (any Error)? = nil, fetchStamp: Date? = nil) {
        self.heartSampleCount = heartSampleCount
        self.error = error
        self.fetchStamp = fetchStamp
    }

    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        callCount += 1
        lastCycleID = cycleID
        lastWindow = window
        if let error { throw error }
        return AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: 8200, walkingSpeed: nil, vo2Max: nil, standHours: nil,
            heartSampleCount: heartSampleCount, fetchedAt: fetchStamp ?? window.upperBound
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        if let error { throw error }
        return []
    }
}

/// 模拟 HealthKit 侧抛出的任意错误。
struct FakeHealthFailure: Error, Equatable {
    let message: String
}

/// 可拨锁屏的 HealthKit 摘要：锁着时两个查询都抛 `HealthSourceError.protectedDataUnavailable`（`HealthKitQuerying` 归一后的锁屏错误），
/// 解锁后读到 `heartSampleCount` 桶（默认 150，佩戴充分）。
actor LockableHealthSummary: HealthSummarising {
    private(set) var locked: Bool
    private let heartSampleCount: Int?
    private(set) var callCount = 0

    init(locked: Bool, heartSampleCount: Int? = 150) {
        self.locked = locked
        self.heartSampleCount = heartSampleCount
    }

    func setLocked(_ locked: Bool) {
        self.locked = locked
    }

    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        callCount += 1
        if locked { throw HealthSourceError.protectedDataUnavailable }
        return AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: 8200, walkingSpeed: nil, vo2Max: nil, standHours: nil,
            heartSampleCount: heartSampleCount, fetchedAt: window.upperBound
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        if locked { throw HealthSourceError.protectedDataUnavailable }
        return []
    }
}

/// 假的引擎入口：记录每次 `run(upTo:forceReplay:)` 的实参，返回可配置的当日输出；不碰存储。
/// 是 actor 而不是 struct：结算完成后测试要读到同一份调用记录。
actor FakeEngine: EngineRunning {
    struct Call: Equatable {
        let cycleID: CycleID
        let forceReplay: Bool
    }

    private let labels: Set<ContextLabel>
    private let error: (any Error)?
    /// 阶段 7 Task 19：输出的带位置、带层是否激活、7 日均值（缺省带层未激活、`.unavailable`、nil——与之前逐位相同，报告的 haze 为全）。
    private let band: BandPosition
    private let swcBand: Bool
    private let rolling7Mean: Double?
    private(set) var calls: [Call] = []
    /// 审查第三步 S1：每次调用收到的 `earliestChange`，与 `calls` 一一对应（单列一张表，`Call` 的相等比较不变）。
    private(set) var earliestChanges: [Date?] = []

    init(
        labels: Set<ContextLabel> = [], error: (any Error)? = nil, band: BandPosition = .unavailable, swcBand: Bool = false,
        rolling7Mean: Double? = nil
    ) {
        self.labels = labels
        self.error = error
        self.band = band
        self.swcBand = swcBand
        self.rolling7Mean = rolling7Mean
    }

    func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? {
        try await run(upTo: cycleID, forceReplay: forceReplay, earliestChange: nil)
    }

    func run(upTo cycleID: CycleID, forceReplay: Bool, earliestChange: Date?) async throws -> DailyEngineOutput? {
        calls.append(Call(cycleID: cycleID, forceReplay: forceReplay))
        earliestChanges.append(earliestChange)
        if let error { throw error }
        return DailyEngineOutput(
            cycleID: cycleID, dayIndex: 0,
            activeLayers: ActiveLayers(acuteRules: false, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: swcBand),
            labels: labels, features: [:], baselineZ: [:],
            acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: band, swcRolling7Mean: rolling7Mean, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }
}

/// 模拟引擎内部抛出的任意错误。
struct FakeEngineFailure: Error {
    let message: String
}

/// 串行执行。SwiftData 内存容器并发创建会段错误，见 Task 8 的结论。
///
/// 夹具的时间布局（规格 4.3 的 WHOOP 模型，小时数 = 距 1970 的小时）：
/// 昨夜 23:00（`startHour: 23`）入睡开启周期 "1"，此刻它仍**进行中**（`endHour: nil`）；
/// 主睡眠 s1 = 23:00 → 次日 06:30（`30.5`）；结算触发在 07:00（`31`）。
/// 周期 "1" 的 recovery 由 s1 算出，`sleepID == "s1"`。单周期夹具里没有「昨天」，
/// 结算时会落一条 `previousCycle.missing` 的 degraded 事件、数据质量判 partial。
///
/// 两夜夹具（`twoCycleWhoop`）：前夜 s1 = 23:00 → 07:00（31）开启周期 P = [23, 47)，
/// 昨夜 s2 = 23:00（47）→ 06:30（54.5）开启周期 O = [47, nil)，此刻 07:00（55）。
/// 「昨天的白天」= P 的 [s1.end, P.end) = [31, 47)，Apple 聚合查的就是这一段（规格 4.3 / 4.4）。
@Suite("四级触发结算", .serialized)
struct SettlementCoordinatorTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// 两夜夹具里「昨天的白天」。
    private let previousDaytime = Date(timeIntervalSince1970: 31 * 3600)..<Date(timeIntervalSince1970: 47 * 3600)

    private func cycle(_ id: String, startHour: Double, endHour: Double?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startHour * 3600),
            end: endHour.map { Date(timeIntervalSince1970: $0 * 3600) },
            timezoneOffset: 0, strain: endHour == nil ? nil : 12,
            scoreState: endHour == nil ? .pendingScore : .scored,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func sleep(
        _ id: String, startHour: Double, endHour: Double, scoreState: ScoreState = .scored
    ) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: Date(timeIntervalSince1970: startHour * 3600),
            end: Date(timeIntervalSince1970: endHour * 3600), timezoneOffset: 0,
            isNap: false, scoreState: scoreState, totalSleepTime: 26400,
            remTime: 6600, slowWaveTime: 5400, awakeTime: 1800,
            respiratoryRate: 14.2, sleepNeeded: 28800,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func scoredRecovery(
        cycle: String, sleep: String, updatedAt: TimeInterval, hrv: Double = 61
    ) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID(sleep),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: hrv,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    private func pendingRecovery(cycle: String, sleep: String, updatedAt: TimeInterval) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID(sleep),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil,
            skinTempCelsius: nil, updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    private func makeCoordinator(
        whoop: FakeWhoopSource, health: any HealthSummarising = FakeHealthSummary(),
        engine: FakeEngine = FakeEngine(), now: Date
    ) throws -> (SettlementCoordinator, VitalsStore) {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine,
            now: { now }, calendar: utc
        )
        return (coordinator, store)
    }

    /// 两夜夹具：P 已闭合、O 进行中，两条 recovery、两条主睡眠都在。
    private func twoCycleWhoop(openFirst: Bool = true) async -> FakeWhoopSource {
        let open = cycle("O", startHour: 47, endHour: nil)
        let closed = cycle("P", startHour: 23, endHour: 47)
        let whoop = FakeWhoopSource(cycles: openFirst ? [open, closed] : [closed, open])
        await whoop.setRecovery(scoredRecovery(cycle: "P", sleep: "s1", updatedAt: 100), for: CycleID("P"))
        await whoop.setRecovery(scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 200), for: CycleID("O"))
        await whoop.setSleeps([
            sleep("s1", startHour: 23, endHour: 31),
            sleep("s2", startHour: 47, endHour: 54.5),
        ])
        return whoop
    }

    private func degradationDetails(in store: VitalsStore) async throws -> [DegradationDetail] {
        try await store.events(kind: EventLogEntry.degradedKind).map {
            try JSONDecoder().decode(DegradationDetail.self, from: $0.detail)
        }
    }

    @Test("拿到 SCORED 时结算进行中周期，cycleID 与 sleepID 都对得上")
    func settlesWhenScored() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        let result = await coordinator.settle(trigger: .foreground)

        #expect(result == .settled(CycleID("1")))
        let settlement = try await store.latestSettlement()
        #expect(settlement?.cycleID == "1")
        #expect(settlement?.sleepID == "s1")
        #expect(settlement?.isProvisional == false)
    }

    @Test("身体不适标签改了之后：引擎推进到最新的已结算周期、带那次结算的时刻作最早变化（观测没变，从检查点续跑而不是全量重放）；没有结算不跑")
    func rerunsEngineForLatestSettledCycle() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let engine = FakeEngine()
        let (coordinator, store) = try makeCoordinator(whoop: whoop, engine: engine, now: Date(timeIntervalSince1970: 31 * 3600))

        await coordinator.rerunEngineForLatestSettlement()
        #expect(await engine.calls.isEmpty, "还没有结算：不跑")

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))
        let settlement = try #require(try await store.latestSettlement())
        let before = await engine.calls.count
        await coordinator.rerunEngineForLatestSettlement()
        let calls = await engine.calls
        #expect(calls.count == before + 1)
        #expect(calls.last == FakeEngine.Call(cycleID: CycleID("1"), forceReplay: false))
        #expect(await engine.earliestChanges.last == settlement.settledAt)
    }

    @Test("同一周期重复触发不重复结算")
    func idempotentAcrossTriggers() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        #expect(await coordinator.settle(trigger: .healthKitSleepObserver) == .settled(CycleID("1")))
        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("1")))
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("1")))
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
    }

    @Test("PENDING 时返回下一次重试时刻，不结算；节奏按 recovery 指向的那段睡眠的 end 算")
    func pendingSchedulesRetry() async throws {
        // 分段睡眠：s1 23:00 → 02:00 与 cycle.start 重合，s2 02:30 → 06:30；PENDING 的
        // recovery 挂在 s2。若配对只信任已打分的 recovery，这里会退回到 s1，elapsed 从
        // 10 分钟变成 4 小时 40 分钟（16 800 s ≥ midWindow），落到 60 分钟档 → now + 3600。
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(pendingRecovery(cycle: "1", sleep: "s2", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([
            sleep("s1", startHour: 23, endHour: 26),
            sleep("s2", startHour: 26.5, endHour: 30.5),
        ])

        // 起床 30.5 小时（次日 06:30），此刻 06:40
        let now = Date(timeIntervalSince1970: 30.5 * 3600 + 600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: now)
        let result = await coordinator.settle(trigger: .foreground)

        guard case .pending(let nextAttempt) = result else {
            Issue.record("期望 pending，实际 \(result)")
            return
        }
        #expect(nextAttempt == now.addingTimeInterval(300))
        #expect(try await store.rowCounts()["DailySettlement"] == 0)
    }

    @Test("recovery 尚不存在（404）时按入睡时刻配主睡眠，仍能排出重试时刻")
    func pendingWithoutRecoveryPairsMainSleepByOnset() async throws {
        // WHOOP 还没为进行中周期产出 recovery：既没有 sleepID 可配，也不该 noData。
        // 这时那一觉本身多半也还是 PENDING_SCORE —— 配对不能要求睡眠已打分。
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5, scoreState: .pendingScore)])

        let now = Date(timeIntervalSince1970: 30.5 * 3600 + 600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: now)
        let result = await coordinator.settle(trigger: .foreground)

        guard case .pending(let nextAttempt) = result else {
            Issue.record("期望 pending，实际 \(result)")
            return
        }
        #expect(nextAttempt == now.addingTimeInterval(300))
        #expect(try await store.rowCounts()["DailySettlement"] == 0)
    }

    @Test("过了 14:00 仍未打分时转临时结算")
    func provisionalAfterCutoff() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(pendingRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        // 次日 15:00，已过当地 14:00
        let now = Date(timeIntervalSince1970: 39 * 3600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: now)
        let result = await coordinator.settle(trigger: .backgroundRefresh)

        #expect(result == .provisional(CycleID("1")))
        let settlement = try await store.latestSettlement()
        #expect(settlement?.isProvisional == true)
        #expect(settlement?.dataQuality == .partial)
    }

    @Test("临时结算后拿到 SCORED 会被覆盖")
    func scoredOverwritesProvisional() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(pendingRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let late = Date(timeIntervalSince1970: 39 * 3600)
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(),
            now: { late }, calendar: utc
        )
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .provisional(CycleID("1")))

        // WHOOP 后来打分了
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 500), for: CycleID("1"))
        let later = Date(timeIntervalSince1970: 40 * 3600)
        let coordinator2 = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(),
            now: { later }, calendar: utc
        )
        #expect(await coordinator2.settle(trigger: .foreground) == .settled(CycleID("1")))

        let settlement = try await store.latestSettlement()
        #expect(settlement?.isProvisional == false)
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
    }

    @Test("来源 updated_at 变化触发重算并标记已修正")
    func updatedAtChangeTriggersCorrection() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let now = Date(timeIntervalSince1970: 31 * 3600)
        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(), now: { now }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        // 用户编辑了睡眠，WHOOP 重算
        await whoop.setRecovery(
            scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 900, hrv: 55), for: CycleID("1")
        )
        let later = Date(timeIntervalSince1970: 33 * 3600)
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(), now: { later }, calendar: utc
        )
        #expect(await second.settle(trigger: .foreground) == .corrected(CycleID("1")))
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
        // 规格 6.6：骨架结算的微生命恒为 0，重算差不到 0.5 → 事件日志记 rescored，不记「已修正」。
        let events = try await store.events(kind: "settlement")
        let last = try JSONDecoder().decode(SettlementEvent.self, from: try #require(events.last).detail)
        #expect(last.outcome == "rescored")
    }

    @Test("Apple Watch 佩戴不足（桶数 <120）时数据质量降级为 partial，但不落 degraded 事件——这是数据，不是故障")
    func lowWearTimeDegradesQuality() async throws {
        let whoop = await twoCycleWhoop()
        // R-16-1：60 个 5 分钟桶 = 5 小时 < 10 小时。
        let health = FakeHealthSummary(heartSampleCount: 60)

        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 55 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).isEmpty)
        // 阶段 3 Task 11：两夜夹具里 P 的 recovery 库里没有 → 追赶补拉一次，多一条 catchUp 事件。
        #expect(try await store.events(kind: "settlement").count == 1)
        #expect(try await store.events(kind: SettlementCoordinator.catchUpEventKind).count == 1)
        #expect(try await store.eventCount() == 2)
    }

    @Test("周期的主睡眠还没同步到时不结算")
    func noMainSleepYieldsNoData() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setSleeps([])
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await store.rowCounts()["DailySettlement"] == 0)
    }

    @Test("没有任何周期时返回 noData")
    func noCycleYieldsNoData() async throws {
        let whoop = FakeWhoopSource(cycle: nil)
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
    }

    @Test("需要重新授权时如实上报，不吞错")
    func surfacesReauthorization() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setError(.needsReauthorization)
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .needsReauthorization)
    }

    @Test("限流时上报重试等待，不重试")
    func surfacesRateLimit() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setError(.rateLimited(resetAfter: 42))
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .rateLimited(retryAfter: 42))
    }

    @Test("每次结算都写一条 settlement 事件；一切正常时事件表里只有这一条（加上追赶补拉 P 的 recovery 那条 catchUp）")
    func writesEventLog() async throws {
        let whoop = await twoCycleWhoop()
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 55 * 3600)
        )
        _ = await coordinator.settle(trigger: .healthKitSleepObserver)
        #expect(try await store.events(kind: "settlement").count == 1)
        #expect(try await store.events(kind: SettlementCoordinator.catchUpEventKind).count == 1)
        #expect(try await store.eventCount() == 2)
    }

    @Test("单周期夹具（没有可补拉的周期）一切正常时事件表里只有 settlement 这一条")
    func writesOnlySettlementEventWithoutCatchUp() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        _ = await coordinator.settle(trigger: .healthKitSleepObserver)
        #expect(try await store.events(kind: "settlement").count == 1)
        #expect(try await store.events(kind: SettlementCoordinator.catchUpEventKind).isEmpty)
        #expect(await whoop.recoveryCalls == [CycleID("1")])
    }

    // 修复轮次 1：以下断言真实的调用参数，而不是只看假对象的返回值——
    // 假对象原先忽略 start/end/day 参数时，这些编排逻辑的错误不会被测出来。

    @Test("拉取睡眠用周期开始往前 48 小时的回看窗口，不是任意其它区间")
    func sleepsFetchUsesFortyEightHourLookback() async throws {
        let cycleRecord = cycle("1", startHour: 23, endHour: nil)
        let whoop = FakeWhoopSource(cycle: cycleRecord)
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let (coordinator, _) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        _ = await coordinator.settle(trigger: .foreground)

        #expect(await whoop.lastSleepsStart == cycleRecord.start.addingTimeInterval(-48 * 3600))
        #expect(await whoop.lastSleepsEnd == nil)
    }

    // Task 16（规格 4.3 / 4.4、R-16-4、承接清单第一节第 3 条）：结算进行中周期 O 时，
    // Apple 白天聚合查的是上一个周期 P 的白天 [s1.end, P.end)，读到就落库；
    // 读到 / 读不到 / 没有昨天 / 算不出白天窗分开落不同 key 的 degraded 事件。

    @Test("Apple 白天聚合查的是上一个周期的白天窗口，不是进行中周期；佩戴充分时 complete", arguments: [true, false])
    func appleDailyQueriesPreviousCycleDaytime(openFirst: Bool) async throws {
        let whoop = await twoCycleWhoop(openFirst: openFirst)
        let health = FakeHealthSummary(heartSampleCount: 150)
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 55 * 3600)
        )

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(await health.callCount == 1)
        #expect(await health.lastCycleID == CycleID("P"))
        // 进行中周期 O 没有白天窗口（end == nil）；传成 O 时这里根本查不到、callCount 为 0。
        #expect(await health.lastWindow == previousDaytime)
        let settlement = try await store.latestSettlement()
        #expect(settlement?.cycleID == "O")
        #expect(settlement?.dataQuality == .complete)
    }

    @Test("读到的 Apple 白天聚合按上一周期号落库，能从存储读回")
    func appleDailyIsPersisted() async throws {
        let whoop = await twoCycleWhoop()
        let health = FakeHealthSummary(heartSampleCount: 150)
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 55 * 3600)
        )
        _ = await coordinator.settle(trigger: .foreground)

        let dailies = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600)
        )
        #expect(dailies.count == 1)
        let record = try #require(dailies.first)
        #expect(record.cycleID == CycleID("P"))
        #expect(record.windowStart == previousDaytime.lowerBound)
        #expect(record.windowEnd == previousDaytime.upperBound)
        #expect(record.steps == 8200)
        #expect(record.heartSampleCount == 150)
    }

    @Test("limit=2 那一页的两条周期都落库：刚闭合的上一个周期在这里第一次带上 end 与最终 strain")
    func ingestsWholeCyclePage() async throws {
        let whoop = await twoCycleWhoop()
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 55 * 3600)
        )
        _ = await coordinator.settle(trigger: .foreground)

        let stored = try await store.cycles(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600)
        )
        #expect(stored.map(\.cycleID) == [CycleID("P"), CycleID("O")])
        #expect(stored.first?.end == Date(timeIntervalSince1970: 47 * 3600))
        #expect(stored.first?.strain == 12)
    }

    @Test("Apple 白天聚合读取失败时照常结算、判 partial、不落库，并落一条 degraded 事件写明原因")
    func appleDailyFailureRecordsDegradationAndStillSettles() async throws {
        let whoop = await twoCycleWhoop()
        // 读不到：例如来源缓存未就绪、未授权。阶段 1 的 `(try? …) ?? 0` 会把它当成佩戴不足。
        let health = FakeHealthSummary(error: FakeHealthFailure(message: "authorizationDenied"))
        let now = Date(timeIntervalSince1970: 55 * 3600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, health: health, now: now)

        // 照常结算：读不到佩戴时长不是拒绝结算的理由。
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
        // 没读到就没有可落库的记录。
        #expect(try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600)
        ).isEmpty)

        // 事件表：一条 settlement + 一条 degraded（+ 追赶补拉 P 的 recovery 的一条 catchUp），degraded 的 detail 写明 key 与理由。
        #expect(try await store.eventCount() == 3)
        let degraded = try await store.events(kind: EventLogEntry.degradedKind)
        #expect(degraded.count == 1)
        let entry = try #require(degraded.first)
        // 记在被降级的那次结算（O）名下，理由里带上被查的周期 P。
        #expect(entry.cycleID == "O")
        #expect(entry.recordedAt == now)
        let detail = try JSONDecoder().decode(DegradationDetail.self, from: entry.detail)
        #expect(detail.key == SettlementDegradation.heartSampleCountUnavailable)
        #expect(detail.key == "heartSampleCount.unavailable")
        // 理由里必须带原始错误、被查的周期与「按 partial 处理」的说明，复盘时才分得出成因。
        #expect(detail.reason.contains("authorizationDenied"))
        #expect(detail.reason.contains("周期 P"))
        #expect(detail.reason.contains("partial"))
    }

    @Test("锁屏读不到 Apple 日聚合（protectedDataUnavailable）：不写结算、不落降级、返回 noData；解锁后按完整数据正式结算（规格 11.5 / 第 12 节）")
    func lockedAppleDailyDefersSettlementUntilUnlock() async throws {
        let whoop = await twoCycleWhoop()
        let health = LockableHealthSummary(locked: true)
        let engine = FakeEngine()
        let now = Date(timeIntervalSince1970: 55 * 3600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, health: health, engine: engine, now: now)

        // 热进程锁屏时的 BG：WHOOP 与存储都能用，只有 HealthKit 读不到。
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .noData)
        #expect(try await store.settlement(forCycle: CycleID("O")) == nil, "锁屏读不到不是「昨天没戴表」，不能定稿成正式结算")
        #expect(try await degradationDetails(in: store).isEmpty, "锁屏不是读取故障，不落 heartSampleCount.unavailable")
        #expect(try await store.events(kind: SettlementCoordinator.settlementEventKind).isEmpty)
        // 这一次 ingest 带来的重放信号没丢：引擎照常跑过（它只读库，不读 HealthKit 的日聚合）。
        #expect(await engine.calls.map(\.cycleID) == [CycleID("O")])

        // 解锁（触发 3）：同一周期没有正式结算，按完整数据结算。
        await health.setLocked(false)
        #expect(await coordinator.settle(trigger: .protectedDataAvailable) == .settled(CycleID("O")))
        let settlement = try #require(try await store.settlement(forCycle: CycleID("O")))
        #expect(settlement.isProvisional == false)
        #expect(settlement.dataQuality == .complete)
        #expect(settlement.watchWornYesterday)
        #expect(try await degradationDetails(in: store).isEmpty)
        #expect(try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600)
        ).map(\.cycleID) == [CycleID("P")])
    }

    @Test("锁屏时来源重算（修正路径）：不覆盖既有结算、返回 noData；解锁后照常修正")
    func lockedAppleDailyDefersCorrectionUntilUnlock() async throws {
        let whoop = await twoCycleWhoop()
        let health = LockableHealthSummary(locked: false)
        let now = Date(timeIntervalSince1970: 55 * 3600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, health: health, now: now)
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        let settled = try #require(try await store.settlement(forCycle: CycleID("O")))

        // 用户编辑了睡眠、WHOOP 重算；此刻手机锁着。
        await whoop.setRecovery(scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 900, hrv: 55), for: CycleID("O"))
        await health.setLocked(true)
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .noData)
        #expect(try await store.settlement(forCycle: CycleID("O")) == settled, "既有结算原样保留")
        #expect(try await degradationDetails(in: store).isEmpty)

        await health.setLocked(false)
        #expect(await coordinator.settle(trigger: .protectedDataAvailable) == .corrected(CycleID("O")))
        let corrected = try #require(try await store.settlement(forCycle: CycleID("O")))
        #expect(corrected.sourceUpdatedAt == Date(timeIntervalSince1970: 900))
        #expect(corrected.dataQuality == .complete)
    }

    @Test("读到了记录但没有 Apple Watch 心率来源（桶数 nil）时判 partial、仍落库，并落 degraded 事件说明「没有来源」")
    func missingWatchSourceRecordsDegradation() async throws {
        let whoop = await twoCycleWhoop()
        let health = FakeHealthSummary(heartSampleCount: nil)
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 55 * 3600)
        )

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
        // 其余四个量照常落库，心率桶数字段是 nil。
        let dailies = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600)
        )
        #expect(dailies.map(\.heartSampleCount) == [nil])
        let details = try await degradationDetails(in: store)
        #expect(details.count == 1)
        let detail = try #require(details.first)
        #expect(detail.key == "heartSampleCount.unavailable")
        #expect(detail.reason.contains("来源"))
        #expect(detail.reason.contains("partial"))
    }

    @Test("这一页里没有上一个周期时不查 Apple、判 partial，落 previousCycle.missing 的 degraded 事件")
    func noPreviousCycleRecordsDegradation() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let health = FakeHealthSummary(heartSampleCount: 150)
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 31 * 3600)
        )

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))
        #expect(await health.callCount == 0)
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
        let details = try await degradationDetails(in: store)
        #expect(details.map(\.key) == [SettlementDegradation.previousCycleMissing])
        #expect(details.map(\.key) == ["previousCycle.missing"])
        #expect(try await store.eventCount() == 2)
    }

    @Test("上一个周期在但配不到它的主睡眠时不查 Apple、判 partial，落 previousDaytime.unavailable 的 degraded 事件——与「没有上一周期」分开")
    func previousCycleWithoutMainSleepRecordsDegradation() async throws {
        let open = cycle("O", startHour: 47, endHour: nil)
        let closed = cycle("P", startHour: 23, endHour: 47)
        let whoop = FakeWhoopSource(cycles: [open, closed])
        await whoop.setRecovery(scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 200), for: CycleID("O"))
        // 只有 O 的主睡眠 s2；P 的那一觉不在回看窗口里（例如 WHOOP 尚未同步）。
        await whoop.setSleeps([sleep("s2", startHour: 47, endHour: 54.5)])
        let health = FakeHealthSummary(heartSampleCount: 150)
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 55 * 3600)
        )

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(await health.callCount == 0)
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
        let details = try await degradationDetails(in: store)
        #expect(details.map(\.key) == [SettlementDegradation.previousDaytimeUnavailable])
        #expect(details.map(\.key) == ["previousDaytime.unavailable"])
        #expect(details.first?.reason.contains("P") == true)
    }

    // 规格 4.3 / 阶段 2 计划 R-1-1：以下两条锁死 WHOOP 周期模型下的挑选与配对。

    @Test("清晨结算进行中周期而不是刚闭合的上一个周期，升序降序都一样", arguments: [true, false])
    func settlesOpenCycleNotJustClosedOne(openFirst: Bool) async throws {
        // 两夜：前夜 s1 = 23:00 → 07:00，开启周期 P = [23, 47)（昨夜 23:00 闭合）；
        // 昨夜 s2 = 23:00 → 06:30，开启周期 O = [47, nil)，此刻 07:00（55）仍进行中。
        // P 的 recovery 由 s1 算出（前天早上那份），O 的 recovery 由 s2 算出（今早这份）。
        let whoop = await twoCycleWhoop(openFirst: openFirst)

        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 55 * 3600)
        )
        let result = await coordinator.settle(trigger: .healthKitSleepObserver)

        #expect(result == .settled(CycleID("O")))
        let settlement = try await store.latestSettlement()
        #expect(settlement?.cycleID == "O")
        #expect(settlement?.sleepID == "s2")
        #expect(settlement?.sourceUpdatedAt == Date(timeIntervalSince1970: 200))
        #expect(settlement?.isProvisional == false)
    }

    @Test("recovery.sleepID 指向另一条睡眠时以它为主睡眠，不取入睡时刻最接近的那条")
    func recoverySleepIDOverridesOnsetMatch() async throws {
        // 分段睡眠：s1 23:00 → 02:00 与 cycle.start 重合，s2 02:30 → 06:30。
        // WHOOP 把 recovery 挂在 s2 —— 承接清单第四节第 1 条的失败场景。
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s2", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([
            sleep("s1", startHour: 23, endHour: 26),
            sleep("s2", startHour: 26.5, endHour: 30.5),
        ])

        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))
        #expect(try await store.latestSettlement()?.sleepID == "s2")
    }

    @Test("来源重算但回退到未打分时，不写正式结算也不作废派生状态")
    func correctionRequiresScoredRecovery() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(),
            now: { Date(timeIntervalSince1970: 31 * 3600) }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        // 放一条落在该周期之后的引擎状态：修正分支一旦执行就会把它删掉。
        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 31 * 3600)
        ))
        try context.save()

        // 用户在 WHOOP app 里编辑了昨夜睡眠：updated_at 变新，但 score_state 回退。
        await whoop.setRecovery(pendingRecovery(cycle: "1", sleep: "s1", updatedAt: 900), for: CycleID("1"))

        // 次日 07:12，还没到当地 14:00 的截止线，所以应当落到「等重试」。
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(),
            now: { Date(timeIntervalSince1970: 31.2 * 3600) }, calendar: utc
        )
        let result = await second.settle(trigger: .foreground)

        // 故意不提前 return：即使结果判错，下面三条「没写坏数据」的断言也要照跑。
        if case .pending = result {} else {
            Issue.record("期望 pending（等重试），实际 \(result)")
        }
        let settlement = try await store.latestSettlement()
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
        #expect(settlement?.isProvisional == false)
        // 正式结算没有被这个中间态覆盖：版本戳仍是打分那一版的 100。
        #expect(settlement?.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        // 派生状态没被作废，不会白白触发一次重放。审查第三步 S1 起库里还有「需要重新授权」的标志行（编排器读标志时自愈写回，
        // updatedAt = distantPast，不是派生状态）：除它之外全表仍只有那一行——与原断言「全表 1 行」同一个意思，不放宽到只数一个键。
        let reauthKey = EngineStateRecord.whoopReauthFeatureKey
        #expect(try context.fetchCount(FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey != reauthKey })) == 1)
    }

    @Test("来源重算且仍是 SCORED 时照旧走修正路径")
    func correctionStillWorksWhenRescored() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(),
            now: { Date(timeIntervalSince1970: 31 * 3600) }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 31 * 3600)
        ))
        try context.save()

        await whoop.setRecovery(
            scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 900, hrv: 55), for: CycleID("1")
        )
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(),
            now: { Date(timeIntervalSince1970: 33 * 3600) }, calendar: utc
        )
        #expect(await second.settle(trigger: .foreground) == .corrected(CycleID("1")))
        #expect(try await store.latestSettlement()?.sourceUpdatedAt == Date(timeIntervalSince1970: 900))
        // 阶段 2（Task 17 风险闸裁定）：修正路径不再作废派生状态——重放由引擎的 forceReplay 保证，作废反而让引擎
        // 走 noSnapshot、把全部历史事件重写一遍（见 `correctionRewritesOnlyTargetDayEvents`）。这一行阶段 1 是 `== 0`。
        // 除重授权标志行之外全表仍只有那一行（审查第三步 S1 的标志行也在 EngineStateRecord 里，见上一条测试）。
        let reauthKey = EngineStateRecord.whoopReauthFeatureKey
        #expect(try context.fetchCount(FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey != reauthKey })) == 1)
    }

    // MARK: - 阶段 2 Task 17：引擎接线（R-17-1 / R-17-2 / R-17-5，承接清单 I1、I2）

    /// 与 `cycle(_:startHour:endHour:)` 同形，但能指定 `updatedAt`——模拟上一周期闭合时 WHOOP 更新了它。
    private func closedCycle(_ id: String, startHour: Double, endHour: Double, updatedAt: TimeInterval) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startHour * 3600),
            end: Date(timeIntervalSince1970: endHour * 3600),
            timezoneOffset: 0, strain: 14, scoreState: .scored,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    @Test("引擎在写结算之前运行，它输出的标签写进 contextLabels；首次结算不要求重放")
    func engineLabelsFlowIntoSettlement() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let engine = FakeEngine(labels: [.late, .weekend])
        let (coordinator, store) = try makeCoordinator(whoop: whoop, engine: engine, now: Date(timeIntervalSince1970: 31 * 3600))

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))
        #expect(try await store.settlement(forCycle: CycleID("1"))?.contextLabels == ["LATE", "WEEKEND"])
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("1"), forceReplay: false)])
    }

    @Test("引擎给出 TRAVEL 时数据质量为 unavailable（标签必须传给 DataQualityAssessor）")
    func travelLabelMakesQualityUnavailable() async throws {
        let whoop = await twoCycleWhoop()
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: FakeHealthSummary(heartSampleCount: 150),
            engine: FakeEngine(labels: [.travel]), now: Date(timeIntervalSince1970: 55 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        let settlement = try await store.settlement(forCycle: CycleID("O"))
        #expect(settlement?.dataQuality == .unavailable)
        #expect(settlement?.contextLabels == ["TRAVEL"])
    }

    @Test("I1：回看窗内的睡眠被编辑（ingest 返回 replaced）而 recovery 未变 → alreadySettled，但引擎以 forceReplay = true 重跑")
    func editedSleepForcesReplayEvenWhenAlreadySettled() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let engine = FakeEngine()
        let (coordinator, store) = try makeCoordinator(whoop: whoop, engine: engine, now: Date(timeIntervalSince1970: 31 * 3600))
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))

        // 用户在 WHOOP app 里改了这一夜的睡眠边界：sleep.updatedAt 变新，recovery 没变。
        let edited = SleepRecord(
            sleepID: SleepID("s1"), start: Date(timeIntervalSince1970: 23 * 3600),
            end: Date(timeIntervalSince1970: 30.5 * 3600), timezoneOffset: 0,
            isNap: false, scoreState: .scored, totalSleepTime: 25_000,
            remTime: 6_600, slowWaveTime: 5_400, awakeTime: 3_200,
            respiratoryRate: 14.2, sleepNeeded: 28_800,
            updatedAt: Date(timeIntervalSince1970: 900)
        )
        await whoop.setSleeps([edited])
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("1")))

        #expect(await engine.calls.map(\.forceReplay) == [false, true])
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
        // 事件表：首次结算的 settlement + 单周期夹具的 previousCycle.missing；alreadySettled 那次不再落任何事件。
        #expect(try await store.eventCount() == 2)

        // 再触发一次：历史没变，不重放也不重跑。
        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("1")))
        #expect(await engine.calls.count == 2)
    }

    @Test("上一周期闭合（同一页里它带上了 end 与最终 strain，ingest 返回 replaced）→ 本周期的引擎运行 forceReplay = true")
    func previousCycleClosureForcesReplay() async throws {
        // 第一天清晨：只有进行中的 P。第二天清晨：O 进行中，P 已闭合且 updatedAt 变新。
        // health 抛错 → Apple 日聚合不落库，隔离出「周期 replaced」这一条规则。
        let whoop = FakeWhoopSource(cycle: cycle("P", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "P", sleep: "s1", updatedAt: 100), for: CycleID("P"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 31)])
        let engine = FakeEngine()
        let health = FakeHealthSummary(error: FakeHealthFailure(message: "notReady"))
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let day1 = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine,
            now: { Date(timeIntervalSince1970: 32 * 3600) }, calendar: utc
        )
        #expect(await day1.settle(trigger: .foreground) == .settled(CycleID("P")))

        await whoop.setCycles([
            cycle("O", startHour: 47, endHour: nil),
            closedCycle("P", startHour: 23, endHour: 47, updatedAt: 47 * 3600),
        ])
        await whoop.setRecovery(scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 200), for: CycleID("O"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 31), sleep("s2", startHour: 47, endHour: 54.5)])
        let day2 = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine,
            now: { Date(timeIntervalSince1970: 55 * 3600) }, calendar: utc
        )
        #expect(await day2.settle(trigger: .foreground) == .settled(CycleID("O")))

        #expect(await engine.calls == [
            FakeEngine.Call(cycleID: CycleID("P"), forceReplay: false),
            FakeEngine.Call(cycleID: CycleID("O"), forceReplay: true),
        ])
    }

    @Test("上一周期的 Apple 白天聚合首次落库（inserted）也要求重放；WHOOP 三类都 unchanged 时只有它能触发")
    func firstAppleDailyIngestForcesReplay() async throws {
        let whoop = await twoCycleWhoop()
        let health = FakeHealthSummary(heartSampleCount: 150)
        let engine = FakeEngine()
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, engine: engine, now: Date(timeIntervalSince1970: 55 * 3600)
        )
        // 预先把 WHOOP 三类落进库（与假源返回的完全相同）→ 编排器的三处 ingest 都是 unchanged。
        let fetchedAt = Date(timeIntervalSince1970: 50 * 3600)
        for cycleRecord in [cycle("O", startHour: 47, endHour: nil), cycle("P", startHour: 23, endHour: 47)] {
            _ = try await store.ingest(cycle: cycleRecord, fetchedAt: fetchedAt)
        }
        for sleepRecord in [sleep("s1", startHour: 23, endHour: 31), sleep("s2", startHour: 47, endHour: 54.5)] {
            _ = try await store.ingest(sleep: sleepRecord, fetchedAt: fetchedAt)
        }
        _ = try await store.ingest(recovery: scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 200), fetchedAt: fetchedAt)

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(await engine.calls == [FakeEngine.Call(cycleID: CycleID("O"), forceReplay: true)])
        // Apple 聚合已落库：P 的白天窗口 [31, 47) 能按窗口起点读回。
        let dailies = try await store.appleDailies(from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600))
        #expect(dailies.map(\.cycleID) == [CycleID("P")])

        // 同日再触发：Apple 聚合内容相同 → unchanged，历史没变 → 不再调引擎。
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("O")))
        #expect(await engine.calls.count == 1)
        #expect(await health.callCount == 2)
    }

    @Test("PENDING 等重试时不推进目标周期；历史没变时根本不调引擎")
    func pendingDoesNotRunEngine() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(pendingRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let engine = FakeEngine()
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, engine: engine, now: Date(timeIntervalSince1970: 30.5 * 3600 + 600)
        )
        if case .pending = await coordinator.settle(trigger: .foreground) {} else {
            Issue.record("期望 pending")
        }
        #expect(await engine.calls.isEmpty)
    }

    @Test("PENDING 但上一周期刚闭合（replaced）：引擎先重放到上一周期，之后打分那次以 forceReplay = false 推进目标")
    func pendingWithChangedHistoryReplaysUpToPreviousCycle() async throws {
        // 第一天清晨结算 P。第二天清晨第一次触发：P 闭合（replaced）、O 的 recovery 还是 PENDING。
        // 若这里不跑引擎，replaced 这个只出现一次的信号就丢了；第二次触发（O 已打分）ingest 全是 unchanged，
        // 引擎会在已变的历史上增量推进（前置条件 iii 静默失效）。
        // health 抛错 → Apple 日聚合不落库，隔离出「周期 replaced」这一条规则。
        let whoop = FakeWhoopSource(cycle: cycle("P", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "P", sleep: "s1", updatedAt: 100), for: CycleID("P"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 31)])
        let engine = FakeEngine()
        let health = FakeHealthSummary(error: FakeHealthFailure(message: "notReady"))
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let day1 = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine,
            now: { Date(timeIntervalSince1970: 32 * 3600) }, calendar: utc
        )
        #expect(await day1.settle(trigger: .foreground) == .settled(CycleID("P")))

        await whoop.setCycles([
            cycle("O", startHour: 47, endHour: nil),
            closedCycle("P", startHour: 23, endHour: 47, updatedAt: 47 * 3600),
        ])
        await whoop.setRecovery(pendingRecovery(cycle: "O", sleep: "s2", updatedAt: 150), for: CycleID("O"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 31), sleep("s2", startHour: 47, endHour: 54.5)])
        // 06:40：起床 10 分钟，还在等 WHOOP 打分。
        let day2 = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine,
            now: { Date(timeIntervalSince1970: 54.5 * 3600 + 600) }, calendar: utc
        )
        if case .pending = await day2.settle(trigger: .foreground) {} else {
            Issue.record("期望 pending")
        }
        #expect(await engine.calls == [
            FakeEngine.Call(cycleID: CycleID("P"), forceReplay: false),
            FakeEngine.Call(cycleID: CycleID("P"), forceReplay: true),
        ])
        #expect(try await store.rowCounts()["DailySettlement"] == 1)

        // 07:00 打分了：目标自己的 recovery 是 replaced，但那不是历史；三类 WHOOP 里别的记录都 unchanged → 目标周期走增量。
        await whoop.setRecovery(scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 200), for: CycleID("O"))
        let later = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine,
            now: { Date(timeIntervalSince1970: 55 * 3600) }, calendar: utc
        )
        #expect(await later.settle(trigger: .foreground) == .settled(CycleID("O")))
        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("O"), forceReplay: false))
        #expect(await engine.calls.count == 3)
    }

    @Test("引擎抛错时照常结算：contextLabels 为空、结算 1 条、质量上限 partial、落一条 engine.failed 的 degraded 事件")
    func engineFailureStillSettlesWithDegradedEvent() async throws {
        // 两夜夹具、佩戴充分：degraded 只有 engine.failed 一条，没有别的 degraded 混进来。
        // 阶段 3 Task 11（承接清单第二节裁定）：引擎失败时 labels 为空进不了质量判定，质量上限 partial，不再判 complete。
        let whoop = await twoCycleWhoop()
        let now = Date(timeIntervalSince1970: 55 * 3600)
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: FakeHealthSummary(heartSampleCount: 150),
            engine: FakeEngine(error: FakeEngineFailure(message: "snapshot corrupt")), now: now
        )

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))
        let settlement = try await store.settlement(forCycle: CycleID("O"))
        #expect(settlement?.contextLabels == [])
        #expect(settlement?.dataQuality == .partial)
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
        #expect(try await store.events(kind: "settlement").count == 1)
        #expect(try await store.events(kind: SettlementCoordinator.catchUpEventKind).count == 1)
        #expect(try await store.eventCount() == 3)
        let degraded = try await store.events(kind: EventLogEntry.degradedKind)
        let entry = try #require(degraded.first)
        #expect(degraded.count == 1)
        #expect(entry.cycleID == "O")
        #expect(entry.recordedAt == now)
        let detail = try JSONDecoder().decode(DegradationDetail.self, from: entry.detail)
        #expect(detail.key == SettlementDegradation.engineFailed)
        #expect(detail.key == "engine.failed")
        #expect(detail.reason.contains("snapshot corrupt"))
        #expect(detail.reason.contains("标签"))
    }

    @Test("I2：幂等判定按周期查结算，不按最新一行——后结算的更早周期不会让本周期反复重写")
    func idempotencyLooksUpSettlementByCycle() async throws {
        let whoop = await twoCycleWhoop()
        let engine = FakeEngine()
        let (coordinator, store) = try makeCoordinator(whoop: whoop, engine: engine, now: Date(timeIntervalSince1970: 55 * 3600))
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("O")))

        // 回填：P 在 O 之后才被结算（settledAt 更晚）。用 latestSettlement() 会拿到 P，判成「不同周期」。
        try await store.upsertSettlement(DailySettlementSnapshot(
            cycleID: "P", sleepID: "s1", sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 56 * 3600),
            microlives: 0, microlivesLower: 0, microlivesUpper: 0,
            baselineAgeLower: 0, baselineAgeUpper: 0, statusTier: 0, contextLabels: [],
            headline: "校准中", advice: "", dataQuality: .partial, isProvisional: false
        ))
        #expect(try await store.latestSettlement()?.cycleID == "P")

        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("O")))
        #expect(try await store.rowCounts()["DailySettlement"] == 2)
        // settlement 一条 + 首次结算时追赶补拉 P 的 recovery 一条；第二次 P 已有 recovery，不再追赶、不再跑引擎。
        #expect(try await store.eventCount() == 2)
        #expect(await engine.calls.count == 1)
    }

    @Test("修正路径不作废快照：跑过 100 天之后编辑昨夜睡眠，engineRun 事件只多目标周期那一条，不是 100 条")
    func correctionRewritesOnlyTargetDayEvents() async throws {
        // 真实的 EngineService（事件与快照逻辑）套在记录调用的假引擎外壳上：100 行不必真算。
        // 第 0…98 天已在库里（闭合、已打分）；WHOOP 这一页 = 进行中的第 99 天 + 刚闭合的第 98 天。
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let history = EngineFixtures.consecutiveDays(99)
        let fetchedAt = EngineFixtures.date(day: 400)
        for record in history.cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
        for record in history.sleeps { _ = try await store.ingest(sleep: record, fetchedAt: fetchedAt) }
        for record in history.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt)
        }
        let whoop = FakeWhoopSource(cycles: [
            EngineFixtures.cycle(day: 99, isOpen: true),
            EngineFixtures.cycle(day: 98),
        ])
        await whoop.setSleeps([EngineFixtures.sleep(day: 98), EngineFixtures.sleep(day: 99)])
        await whoop.setRecovery(EngineFixtures.recovery(day: 99, updatedAt: 100), for: CycleID("100"))
        let now = EngineFixtures.date(day: 100, hour: 7.5)
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let engine = EngineService(
            store: store, profile: profile, seed: 20_260_918, now: { now }, engine: FakeEngineDriver()
        )
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: engine, now: { now }, calendar: utc
        )

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("100")))
        #expect(try await store.events(kind: EngineService.engineRunEventKind).count == 100)
        #expect(try await store.loadEngineSnapshot() != nil)

        // 用户在 WHOOP app 里编辑昨夜睡眠，recovery 重算：updated_at 变新、仍是 SCORED。
        await whoop.setRecovery(EngineFixtures.recovery(day: 99, hrv: 55, updatedAt: 900), for: CycleID("100"))
        #expect(await coordinator.settle(trigger: .foreground) == .corrected(CycleID("100")))

        // 快照还在（lastDayIndex = 99），重放理由是 forced 而不是 noSnapshot，所以只有目标日 100 再写一条。
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.count == 101)
        #expect(runs.filter { $0.cycleID == "100" }.count == 2)
        #expect(runs.filter { $0.cycleID == "1" }.count == 1)
        let replays = try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        #expect(replays.map(\.reason) == [.noSnapshot, .forced])
        #expect(replays.last?.previousLastDayIndex == 99)
    }

    @Test("A WHOOP transient error on the sleeps call after the cycle page was saved loses the history-changed signal; the next settlement's run still equals a full replay of the same records, byte for byte (30 October 2026)")
    func lostSignalAfterFailedSleepsEqualsFullReplay() async throws {
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let seed: UInt64 = 20_260_918
        let fetchedAt = EngineFixtures.date(day: 400)
        // Days 0…97 closed and scored; day 98 (cycle "99") still open: yesterday's target.
        let history = EngineFixtures.consecutiveDays(98)
        let yesterday = (
            cycle: EngineFixtures.cycle(day: 98, isOpen: true), sleep: EngineFixtures.sleep(day: 98), recovery: EngineFixtures.recovery(day: 98)
        )
        // This morning: day 98 closes (a newer updated_at, its final strain), day 99 opens with its sleep and recovery.
        let closed = EngineFixtures.cycle(day: 98, updatedAt: 500)
        let today = (
            cycle: EngineFixtures.cycle(day: 99, isOpen: true), sleep: EngineFixtures.sleep(day: 99),
            recovery: EngineFixtures.recovery(day: 99, updatedAt: 100)
        )
        func fill(_ store: VitalsStore, cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [RecoveryRecord]) async throws {
            for record in history.cycles + cycles { _ = try await store.ingest(cycle: record, fetchedAt: fetchedAt) }
            for record in history.sleeps + sleeps { _ = try await store.ingest(sleep: record, fetchedAt: fetchedAt) }
            let sorted = history.recoveries.values.sorted { $0.cycleID.rawValue < $1.cycleID.rawValue }
            for record in sorted + recoveries { _ = try await store.ingest(recovery: record, fetchedAt: fetchedAt) }
        }

        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await fill(store, cycles: [yesterday.cycle], sleeps: [yesterday.sleep], recoveries: [yesterday.recovery])
        let clock = SteppingClock(EngineFixtures.date(day: 99, hour: 7.5))
        let engine = EngineService(
            store: store, profile: profile, seed: seed, now: { clock.now }, engine: EngineRunnerDriver(calibrationSimulations: 200)
        )
        // Yesterday's run: a full replay that records checkpoints.
        _ = try await engine.run(upTo: CycleID("99"), forceReplay: false)

        let whoop = FakeWhoopSource(cycles: [today.cycle, closed])
        await whoop.setSleeps([yesterday.sleep, today.sleep])
        await whoop.setRecovery(today.recovery, for: CycleID("100"))
        await whoop.failNextSleeps(startingBefore: .distantFuture, with: .transient)
        // The health side fails, so no Apple daily reports the change either: only the cycle page could have.
        let health = FakeHealthSummary(error: FakeHealthFailure(message: "no Apple data"))
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine, now: { clock.now }, calendar: utc
        )
        // The page is saved (cycle "99" replaced), then the sleeps call throws: no settlement, no engine run.
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await store.events(kind: EngineService.replayEventKind).count == 1)

        // The next trigger: every cycle is unchanged now, so the coordinator does not force a replay.
        clock.advance(by: 600)
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("100")))
        let replays = try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        #expect(replays.map(\.reason) == [.noSnapshot, .processedRowsChanged])
        #expect(replays.last?.resumedFromCheckpoint == 97, "checkpoint 97 predates the closed cycle; the row after it is recomputed")

        // The same records on a fresh store, replayed in full.
        let fresh = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await fill(
            fresh, cycles: [closed, today.cycle], sleeps: [yesterday.sleep, today.sleep], recoveries: [yesterday.recovery, today.recovery]
        )
        _ = try await EngineService(
            store: fresh, profile: profile, seed: seed, now: { clock.now }, engine: EngineRunnerDriver(calibrationSimulations: 200)
        ).run(upTo: CycleID("100"), forceReplay: false)
        let full = try #require(try await fresh.loadEngineSnapshot())
        #expect(try await store.loadEngineSnapshot()?.data == full.data, "the increment after the lost signal equals a full replay")
    }

    @Test("来源重算走修正路径时引擎以 forceReplay = true 运行")
    func correctionForcesReplay() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let engine = FakeEngine(labels: [.late])
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: engine,
            now: { Date(timeIntervalSince1970: 31 * 3600) }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 900, hrv: 55), for: CycleID("1"))
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: engine,
            now: { Date(timeIntervalSince1970: 33 * 3600) }, calendar: utc
        )
        #expect(await second.settle(trigger: .foreground) == .corrected(CycleID("1")))
        #expect(await engine.calls.map(\.forceReplay) == [false, true])
        #expect(try await store.settlement(forCycle: CycleID("1"))?.contextLabels == ["LATE"])
    }
}

/// R-16-1：心率佩戴度量是「有样本的 5 分钟桶数」，阈值 120 桶 = 10 小时。
@Suite("数据质量判定")
struct DataQualityAssessorTests {

    @Test("全部齐备为 complete")
    func complete() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartBuckets: 150, labels: []
        ) == .complete)
    }

    @Test("旅行日为 unavailable")
    func travelIsUnavailable() {
        // 规格 6.6：TRAVEL 日整体记为"不可评估"，不计入 28 天滚动均值
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartBuckets: 150, labels: [.travel]
        ) == .unavailable)
    }

    @Test("没有 SCORED recovery 为 partial")
    func missingRecoveryIsPartial() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: false, hasMainSleep: true,
            appleHeartBuckets: 150, labels: []
        ) == .partial)
    }

    @Test("心率桶少于 120 个为 partial，恰好 120 个为 complete")
    func lowWearTimeIsPartial() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartBuckets: 119, labels: []
        ) == .partial)
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartBuckets: 120, labels: []
        ) == .complete)
    }

    @Test("心率桶数读不到（nil）为 partial，与读到 0 个桶同档但不是同一件事")
    func unavailableHeartBucketsIsPartial() {
        // 调用方对 nil 另落 degraded 事件；这里只保证判定档位。
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartBuckets: nil, labels: []
        ) == .partial)
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartBuckets: 0, labels: []
        ) == .partial)
    }

    @Test("阈值 120 桶 = 10 小时 ÷ 5 分钟桶长，与 HealthKitSource 的桶长绑定")
    func thresholdIsTenHoursOfBuckets() {
        // 规格 4.4「约 <10 小时佩戴」× 规格 4.5「5 分钟桶」；谁改了桶长而没改阈值，这里红。
        #expect(DataQualityAssessor.minimumHeartBuckets == 120)
        #expect(Double(DataQualityAssessor.minimumHeartBuckets) * HealthKitSource.heartRateBucketLength == 10 * 3600)
    }

    @Test("旅行标签优先于其他降级原因")
    func travelWins() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: false, hasMainSleep: false,
            appleHeartBuckets: 0, labels: [.travel, .training]
        ) == .unavailable)
    }
}

/// 规格 6.6：来源事后重算的事件日志只在微生命差 ≥ 0.5 时记「已修正」（结算照样覆盖）。
@Suite("已修正的门槛")
struct CorrectionOutcomeTests {

    @Test("差 ≥ 0.5 微生命记 corrected；差得更少、或读不到重写后的结算记 rescored")
    func threshold() {
        #expect(SettlementCoordinator.correctionOutcome(previous: 1, rewritten: 1.5) == "corrected")
        #expect(SettlementCoordinator.correctionOutcome(previous: 1, rewritten: 0.5) == "corrected")
        #expect(SettlementCoordinator.correctionOutcome(previous: 1, rewritten: 1.25) == "rescored")
        #expect(SettlementCoordinator.correctionOutcome(previous: 1, rewritten: nil) == "rescored")
    }
}
