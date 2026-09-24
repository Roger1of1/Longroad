import Foundation
import HealthKitSource
import ModelEngine
import Storage
import Synchronization
import Testing
import VitalsCore
import WhoopClient
@testable import Ingestion

/// 可设的时钟（两台设备各一个）。
final class GapClock: Sendable {
    private let value: Mutex<Date>

    init(_ start: Date) {
        value = Mutex(start)
    }

    var now: Date { value.withLock { $0 } }

    func set(_ date: Date) {
        value.withLock { $0 = date }
    }
}

/// 按时钟「长出来」的 WHOOP：`EngineFixtures` 的周期模型（第 d 天 23:00 入睡开周期、次日 23:00 闭合，主睡眠 23:00 → 07:00），
/// 每三天一次次日 14:00 的小睡，RHR / HRV / 劳损逐日变化。此刻之前开始的周期才看得见；没到结束时刻的是进行中（`end == nil`、
/// 未打分、`updated_at` = 开始），闭合后换成闭合版本（`updated_at` = 结束）；睡眠结束之后才看得见；recovery 在它那一觉结束之后才有。
/// 日常读取（`WhoopReading`）与回填的单页读取（`WhoopBackfillReading`）读同一份，都计请求数。
actor TimelineWhoop: WhoopReading, WhoopBackfillReading {
    private let clock: GapClock
    private let lastDay: Int
    private(set) var requests = 0

    init(clock: GapClock, lastDay: Int) {
        self.clock = clock
        self.lastDay = lastDay
    }

    static func rhr(_ day: Int) -> Double { 52 + 3 * sin(Double(day) / 5) + Double(day % 4) * 0.5 }
    static func hrv(_ day: Int) -> Double { 61 + 8 * cos(Double(day) / 7) - Double(day % 3) }

    private var now: Date { clock.now }

    private func cycle(day: Int) -> CycleRecord? {
        let closed = EngineFixtures.cycle(day: day, strain: 9 + Double(day % 7))
        guard closed.start <= now else { return nil }
        guard let end = closed.end, end <= now else {
            return EngineFixtures.cycle(day: day, isOpen: true, updatedAt: closed.start.timeIntervalSince1970)
        }
        return EngineFixtures.cycle(day: day, strain: 9 + Double(day % 7), updatedAt: end.timeIntervalSince1970)
    }

    private var visibleCycles: [CycleRecord] { (0...lastDay).compactMap(cycle(day:)) }

    private var visibleSleeps: [SleepRecord] {
        var sleeps: [SleepRecord] = []
        for day in 0...lastDay {
            sleeps.append(EngineFixtures.sleep(day: day, durationHours: 7.5 + Double(day % 3) * 0.25))
            if day % 3 == 0 {
                sleeps.append(EngineFixtures.sleep(day: day + 1, onsetHour: 14, durationHours: 0.5, isNap: true, id: "n\(day + 1)"))
            }
        }
        return sleeps.filter { $0.end <= now }
    }

    private func recoveryRecord(day: Int) -> RecoveryRecord? {
        let sleep = EngineFixtures.sleep(day: day, durationHours: 7.5 + Double(day % 3) * 0.25)
        guard sleep.end <= now else { return nil }
        return EngineFixtures.recovery(day: day, rhr: Self.rhr(day), hrv: Self.hrv(day))
    }

    // MARK: - WhoopReading（日常结算）

    func recentCycles() async throws -> [CycleRecord] {
        requests += 1
        return Array(visibleCycles.suffix(2))
    }

    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        requests += 1
        guard let number = Int(cycleID.rawValue) else { return nil }
        return recoveryRecord(day: number - 1)
    }

    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        requests += 1
        return visibleSleeps.filter { $0.start >= start && $0.start < (end ?? .distantFuture) }
    }

    func cycles(start: Date, end: Date?) async throws -> [CycleRecord] {
        requests += 1
        return visibleCycles.filter { $0.start >= start && $0.start < (end ?? .distantFuture) }
    }

    func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] {
        requests += 1
        return []
    }

    // MARK: - WhoopBackfillReading（回填）

    func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
        requests += 1
        return page(visibleCycles.filter { $0.start >= start && $0.start < end }.sorted { $0.start > $1.start }, "cycles", nextToken)
    }

    func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
        requests += 1
        return page(visibleSleeps.filter { $0.start >= start && $0.start < end }.sorted { $0.start > $1.start }, "sleeps", nextToken)
    }

    func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
        requests += 1
        let items = (0...lastDay)
            .filter { day in
                let cycleStart = EngineFixtures.cycle(day: day).start
                return cycleStart >= start && cycleStart < end
            }
            .sorted(by: >)
            .compactMap(recoveryRecord(day:))
        return page(items, "recoveries", nextToken)
    }

    func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
        requests += 1
        return WhoopPage(records: [], nextToken: nil)
    }

    private func page<Record: Sendable>(_ items: [Record], _ prefix: String, _ token: String?) -> WhoopPage<Record> {
        let offset = token.flatMap { Int($0.dropFirst(prefix.count + 1)) } ?? 0
        let slice = Array(items.dropFirst(offset).prefix(25))
        let next = offset + slice.count < items.count ? "\(prefix)-\(offset + slice.count)" : nil
        return WhoopPage(records: slice, nextToken: next)
    }
}

/// 确定的 Apple 日聚合：只取决于周期号与窗口（不论什么时候问），`fetchedAt` = 窗口终点。
struct DeterministicAppleHealth: HealthSummarising {
    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        let day = Int(cycleID.rawValue) ?? 0
        return AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: 7_000 + Double((day * 37) % 11) * 300, walkingSpeed: 1.3, vo2Max: nil, standHours: 11,
            heartSampleCount: 130, fetchedAt: window.upperBound, restingHeartRate: 58 + Double(day % 5)
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] { [] }
}

/// 解锁补齐（阶段 5 B 线，裁定 R-P5-B7）：锁定 N 天（这 N 个清晨一次触发都没有——代际闸挡住，`EntitlementGateTests` 钉住）之后解锁，
/// 走生产的顺序——重开回填（`BackfillService.rearm`）→ 前台结算（回填未完成，追赶被挡）→ 回填（拉齐、补日聚合、全量重放）→
/// `.backfill` 重结算——得到的引擎快照与**天天都在跑**的设备逐字节相同（N ≤ 90）。对照：不重开回填、只靠日常追赶，N = 30 时不同。
@Suite("解锁补齐：锁定 N 天后的引擎状态与天天在跑的设备相同", .serialized)
struct LockGapCatchUpTests {

    private static let lockStartDay = 10
    private static let gaps = [1, 7, 30, 90]
    private static let lastDay = lockStartDay + 90 + 2
    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    private let calendar = Calendar.deterministic(offset: 0)

    /// 第 d 个清晨（第 d 天的周期进行中、它的 recovery 刚到）。
    private static func morning(_ day: Int) -> Date { EngineFixtures.date(day: day + 1, hour: 7.5) }

    /// 一台设备：自己的库、引擎、回填、编排器，共用同一份 WHOOP 与 HealthKit。
    private struct Device {
        let store: VitalsStore
        let engine: EngineService
        let backfill: BackfillService
        let coordinator: SettlementCoordinator
        let whoop: TimelineWhoop

        /// 组合根的一次触发 2：结算，然后接着做回填，回填改变了历史就按 `.backfill` 重结算（`TriggerHub.appBecameActive` + `startBackfill`）。
        func foreground() async {
            _ = await coordinator.settle(trigger: .foreground)
            let result = await backfill.run(engine: engine)
            if result.requiresResettlement {
                _ = await coordinator.settle(trigger: .backfill)
            }
        }

        func snapshot() async throws -> Data? {
            try await store.loadEngineSnapshot()?.data
        }
    }

    private func device(clock: GapClock) throws -> Device {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let whoop = TimelineWhoop(clock: clock, lastDay: Self.lastDay)
        let health = DeterministicAppleHealth()
        let engine = EngineService(
            store: store, profile: profile, seed: seed, now: { clock.now }, engine: EngineRunnerDriver(calibrationSimulations: 200)
        )
        let backfill = BackfillService(whoop: whoop, store: store, health: health, now: { clock.now })
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health, engine: engine, age: nil, budgetStore: nil, backfill: backfill,
            now: { clock.now }, calendar: calendar
        )
        return Device(store: store, engine: engine, backfill: backfill, coordinator: coordinator, whoop: whoop)
    }

    /// 天天在跑的设备在各个解锁清晨的快照。
    private func alwaysOnSnapshots(at days: Set<Int>) async throws -> [Int: Data] {
        let clock = GapClock(Self.morning(0))
        let device = try device(clock: clock)
        var snapshots: [Int: Data] = [:]
        for day in 0...(days.max() ?? 0) {
            clock.set(Self.morning(day))
            await device.foreground()
            if days.contains(day) {
                snapshots[day] = try await device.snapshot()
            }
        }
        return snapshots
    }

    /// 锁定 `gap` 个清晨的设备：锁定开始（最后一次结算之后一小时）→ 解锁清晨。`rearm` 为 false 时是对照（只靠日常追赶）。
    private func lockedDevice(gap: Int, rearm: Bool) async throws -> (snapshot: Data, requestsDuringLock: Int, rearmed: Bool) {
        let clock = GapClock(Self.morning(0))
        let device = try device(clock: clock)
        for day in 0..<Self.lockStartDay {
            clock.set(Self.morning(day))
            await device.foreground()
        }
        let requestsBeforeLock = await device.whoop.requests
        let lockedSince = Self.morning(Self.lockStartDay - 1).addingTimeInterval(3_600)
        // 锁定的 gap 个清晨：代际闸不放行，什么都不发生。
        let unlockDay = Self.lockStartDay + gap
        clock.set(Self.morning(unlockDay))
        let requestsDuringLock = await device.whoop.requests - requestsBeforeLock
        var rearmed = false
        if rearm {
            rearmed = await device.backfill.rearm(lockedSince: lockedSince)
        }
        await device.foreground()
        let snapshot: Data? = try await device.snapshot()
        return (try #require(snapshot), requestsDuringLock, rearmed)
    }

    @Test("锁定 1 / 7 / 30 / 90 天后解锁：重开回填之后的引擎快照与天天在跑的设备逐字节相同", .timeLimit(.minutes(10)))
    func catchUpMatchesAlwaysOnDevice() async throws {
        let unlockDays = Set(Self.gaps.map { Self.lockStartDay + $0 })
        let expected = try await alwaysOnSnapshots(at: unlockDays)
        for gap in Self.gaps {
            let locked = try await lockedDevice(gap: gap, rearm: true)
            #expect(locked.requestsDuringLock == 0)
            #expect(locked.rearmed, "N = \(gap)：回填应重开")
            let reference = try #require(expected[Self.lockStartDay + gap])
            #expect(locked.snapshot == reference, "N = \(gap)：引擎快照与天天在跑的设备不同")
        }
    }

    @Test("对照：不重开回填、只靠日常追赶，锁定 30 天后引擎快照与天天在跑的设备不同（recovery 只补 14 天内）")
    func withoutRearmDiffers() async throws {
        let unlockDay = Self.lockStartDay + 30
        let expected = try await alwaysOnSnapshots(at: [unlockDay])
        let locked = try await lockedDevice(gap: 30, rearm: false)
        #expect(locked.snapshot != expected[unlockDay])
    }
}
