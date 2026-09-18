import Foundation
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
private actor FakeWhoopSource: WhoopReading {
    /// 存一整批周期，而不是单条 —— 真机上 `/v2/cycle` 一次会返回进行中周期与
    /// 刚闭合的周期两条，挑选逻辑必须在这里被真实地走一遍。
    var cycles: [CycleRecord]
    var recoveryByCycle: [CycleID: RecoveryRecord] = [:]
    var sleepRecords: [SleepRecord] = []
    var error: WhoopReadError?
    private(set) var lastSleepsStart: Date?
    private(set) var lastSleepsEnd: Date?

    init(cycle: CycleRecord?) { self.cycles = cycle.map { [$0] } ?? [] }
    init(cycles: [CycleRecord]) { self.cycles = cycles }

    func setRecovery(_ recovery: RecoveryRecord, for cycleID: CycleID) {
        recoveryByCycle[cycleID] = recovery
    }

    func setSleeps(_ sleeps: [SleepRecord]) { sleepRecords = sleeps }
    func setError(_ error: WhoopReadError?) { self.error = error }

    func latestCycle() async throws -> CycleRecord? {
        if let error { throw error }
        // 与 WhoopAPI 用同一个挑选函数，避免假对象和生产代码的规则各写一份。
        return CycleSelection.latest(in: cycles)
    }

    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        if let error { throw error }
        return recoveryByCycle[cycleID]
    }

    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        lastSleepsStart = start
        lastSleepsEnd = end
        if let error { throw error }
        return sleepRecords
    }
}

/// 修复轮次 1：改成 actor（原为 struct）以记录 `appleHeartSampleCount(on:)`
/// 的实际入参——同上，struct 版本忽略 `day` 参数，传错日期测不出来。
/// 用引用语义是因为结算完成后还要在测试里读到同一份记录。
private actor FakeHealthSummary: HealthSummarising {
    let heartSampleCount: Int
    let steps: Double
    private(set) var lastHeartSampleDay: Date?

    init(heartSampleCount: Int = 900, steps: Double = 8200) {
        self.heartSampleCount = heartSampleCount
        self.steps = steps
    }

    func appleHeartSampleCount(on day: Date) async throws -> Int {
        lastHeartSampleDay = day
        return heartSampleCount
    }

    func steps(in window: Range<Date>) async throws -> Double { steps }
}

/// 串行执行。SwiftData 内存容器并发创建会段错误，见 Task 8 的结论。
///
/// 夹具的时间布局（规格 4.3 的 WHOOP 模型，小时数 = 距 1970 的小时）：
/// 昨夜 23:00（`startHour: 23`）入睡开启周期 "1"，此刻它仍**进行中**（`endHour: nil`）；
/// 主睡眠 s1 = 23:00 → 次日 06:30（`30.5`）；结算触发在 07:00（`31`）。
/// 周期 "1" 的 recovery 由 s1 算出，`sleepID == "s1"`。
@Suite("四级触发结算", .serialized)
struct SettlementCoordinatorTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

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
        whoop: FakeWhoopSource, health: FakeHealthSummary = FakeHealthSummary(),
        now: Date
    ) throws -> (SettlementCoordinator, VitalsStore) {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health,
            now: { now }, calendar: utc
        )
        return (coordinator, store)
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

    @Test("同一周期重复触发不重复结算")
    func idempotentAcrossTriggers() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        #expect(await coordinator.settle(trigger: .healthKitSleepObserver) == .settled(CycleID("1")))
        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("1")))
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("1")))
        #expect(try await store.settlementCount() == 1)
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
        #expect(try await store.settlementCount() == 0)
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
        #expect(try await store.settlementCount() == 0)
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
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { late }, calendar: utc
        )
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .provisional(CycleID("1")))

        // WHOOP 后来打分了
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 500), for: CycleID("1"))
        let later = Date(timeIntervalSince1970: 40 * 3600)
        let coordinator2 = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { later }, calendar: utc
        )
        #expect(await coordinator2.settle(trigger: .foreground) == .settled(CycleID("1")))

        let settlement = try await store.latestSettlement()
        #expect(settlement?.isProvisional == false)
        #expect(try await store.settlementCount() == 1)
    }

    @Test("来源 updated_at 变化触发重算并标记已修正")
    func updatedAtChangeTriggersCorrection() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let now = Date(timeIntervalSince1970: 31 * 3600)
        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), now: { now }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        // 用户编辑了睡眠，WHOOP 重算
        await whoop.setRecovery(
            scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 900, hrv: 55), for: CycleID("1")
        )
        let later = Date(timeIntervalSince1970: 33 * 3600)
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), now: { later }, calendar: utc
        )
        #expect(await second.settle(trigger: .foreground) == .corrected(CycleID("1")))
        #expect(try await store.settlementCount() == 1)
    }

    @Test("Apple Watch 佩戴不足时数据质量降级为 partial")
    func lowWearTimeDegradesQuality() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        // 规格 4.4：当日心率样本 <600 条约等于佩戴 <10 小时
        let health = FakeHealthSummary(heartSampleCount: 400)

        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
    }

    @Test("周期的主睡眠还没同步到时不结算")
    func noMainSleepYieldsNoData() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setSleeps([])
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await store.settlementCount() == 0)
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

    @Test("每次结算都写一条事件日志")
    func writesEventLog() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        _ = await coordinator.settle(trigger: .healthKitSleepObserver)
        #expect(try await store.eventCount() == 1)
    }

    // 修复轮次 1：以下两条断言真实的调用参数，而不是只看假对象的返回值——
    // 假对象原先忽略 start/end/day 参数时，这两处编排逻辑的错误不会被测出来。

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

    @Test("心率样本数查询用的是周期开始那天（阶段 1 现状，Task 16/17 改为白天窗口桶计数）")
    func heartSampleQueryUsesCycleStartDay() async throws {
        let cycleRecord = cycle("1", startHour: 23, endHour: nil)
        let whoop = FakeWhoopSource(cycle: cycleRecord)
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let health = FakeHealthSummary()
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        _ = await coordinator.settle(trigger: .foreground)

        #expect(await health.lastHeartSampleDay == cycleRecord.start)
    }

    // 规格 4.3 / 阶段 2 计划 R-1-1：以下两条锁死 WHOOP 周期模型下的挑选与配对。

    @Test("清晨结算进行中周期而不是刚闭合的上一个周期，升序降序都一样", arguments: [true, false])
    func settlesOpenCycleNotJustClosedOne(openFirst: Bool) async throws {
        // 两夜：前夜 s1 = 23:00 → 07:00，开启周期 P = [23, 47)（昨夜 23:00 闭合）；
        // 昨夜 s2 = 23:00 → 06:30，开启周期 O = [47, nil)，此刻 07:00（55）仍进行中。
        // P 的 recovery 由 s1 算出（前天早上那份），O 的 recovery 由 s2 算出（今早这份）。
        let open = cycle("O", startHour: 47, endHour: nil)
        let closed = cycle("P", startHour: 23, endHour: 47)
        let whoop = FakeWhoopSource(cycles: openFirst ? [open, closed] : [closed, open])
        await whoop.setRecovery(scoredRecovery(cycle: "P", sleep: "s1", updatedAt: 100), for: CycleID("P"))
        await whoop.setRecovery(scoredRecovery(cycle: "O", sleep: "s2", updatedAt: 200), for: CycleID("O"))
        await whoop.setSleeps([
            sleep("s1", startHour: 23, endHour: 31),
            sleep("s2", startHour: 47, endHour: 54.5),
        ])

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
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { Date(timeIntervalSince1970: 31 * 3600) }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        // 放一条落在该周期之后的引擎状态：修正分支一旦执行就会把它删掉。
        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: VitalsSchema.engineVersion,
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 31 * 3600)
        ))
        try context.save()

        // 用户在 WHOOP app 里编辑了昨夜睡眠：updated_at 变新，但 score_state 回退。
        await whoop.setRecovery(pendingRecovery(cycle: "1", sleep: "s1", updatedAt: 900), for: CycleID("1"))

        // 次日 07:12，还没到当地 14:00 的截止线，所以应当落到「等重试」。
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { Date(timeIntervalSince1970: 31.2 * 3600) }, calendar: utc
        )
        let result = await second.settle(trigger: .foreground)

        // 故意不提前 return：即使结果判错，下面三条「没写坏数据」的断言也要照跑。
        if case .pending = result {} else {
            Issue.record("期望 pending（等重试），实际 \(result)")
        }
        let settlement = try await store.latestSettlement()
        #expect(try await store.settlementCount() == 1)
        #expect(settlement?.isProvisional == false)
        // 正式结算没有被这个中间态覆盖：版本戳仍是打分那一版的 100。
        #expect(settlement?.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        // 派生状态没被作废，不会白白触发一次重放。
        #expect(try context.fetchCount(FetchDescriptor<EngineStateRecord>()) == 1)
    }

    @Test("来源重算且仍是 SCORED 时照旧走修正路径")
    func correctionStillWorksWhenRescored() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 23, endHour: nil))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { Date(timeIntervalSince1970: 31 * 3600) }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: VitalsSchema.engineVersion,
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 31 * 3600)
        ))
        try context.save()

        await whoop.setRecovery(
            scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 900, hrv: 55), for: CycleID("1")
        )
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { Date(timeIntervalSince1970: 33 * 3600) }, calendar: utc
        )
        #expect(await second.settle(trigger: .foreground) == .corrected(CycleID("1")))
        #expect(try await store.latestSettlement()?.sourceUpdatedAt == Date(timeIntervalSince1970: 900))
        #expect(try context.fetchCount(FetchDescriptor<EngineStateRecord>()) == 0)
    }
}

@Suite("数据质量判定")
struct DataQualityAssessorTests {

    @Test("全部齐备为 complete")
    func complete() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 900, labels: []
        ) == .complete)
    }

    @Test("旅行日为 unavailable")
    func travelIsUnavailable() {
        // 规格 6.6：TRAVEL 日整体记为"不可评估"，不计入 28 天滚动均值
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 900, labels: [.travel]
        ) == .unavailable)
    }

    @Test("没有 SCORED recovery 为 partial")
    func missingRecoveryIsPartial() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: false, hasMainSleep: true,
            appleHeartSampleCount: 900, labels: []
        ) == .partial)
    }

    @Test("心率样本少于 600 条为 partial")
    func lowWearTimeIsPartial() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 599, labels: []
        ) == .partial)
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 600, labels: []
        ) == .complete)
    }

    @Test("旅行标签优先于其他降级原因")
    func travelWins() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: false, hasMainSleep: false,
            appleHeartSampleCount: 0, labels: [.travel, .training]
        ) == .unavailable)
    }
}
