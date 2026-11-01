import Foundation
import HealthKitSource
import ModelEngine
import SwiftData
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 7 车道 I Task 32：Apple 夜按 WHOOP 的形状回答结算与回填（`AppleNightlyReader`）；结算协调器一行不改就能结算 Apple 夜；
/// 跨源检查不算 Apple 夜；档案设置的夜间来源解析。
@Suite("Apple 夜间来源（车道 I Task 32）", .serialized)
struct AppleNightlyReaderTests {

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// 第 k 夜（k 从 0 起）23:00 + 24k 入睡、睡 7.5 h；`synced` 为 false 的夜手表还没同步。`hours`: main sleep length. `onset`:
    /// another onset hour (on the same anchor day).
    static func night(
        _ k: Int, synced: Bool = true, sleepRHR: Double? = 52, fetchedAt: Double? = nil, hours: Double = 8, onset: Double? = nil,
        quality: AppleNightQuality? = nil
    ) -> AppleNightRecord {
        let start = onset ?? 23 + 24 * Double(k)
        let anchor = SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor),
            main: SleepSession(
                start: h(start), end: h(start + hours), timezoneOffset: 0, asleepTime: 7.5 * 3600,
                remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
            ),
            naps: [], sleepRHR: sleepRHR, heartBucketCount: 90, hrvRMSSD: 48, rmssdSampleCount: 10, hrvSDNN: 60, sdnnSampleCount: 4,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: "Watch7,1",
            isSyncedAfterWake: synced, fetchedAt: h(fetchedAt ?? (start + 9)), quality: quality
        )
    }

    /// 按窗返回预设的夜，记下每次被问的窗。`vouches`: the read comes with coverage, as `HealthKitSource.appleNightRead`
    /// (every preset night that starts between the lookback before the window and the end of the samples is formed,
    /// in progress or not, and HealthKit holds Watch heart rate through every night the double was ever given, as the heart
    /// rate of a sleep session deleted in Apple Health stays); without it the protocol's default (no coverage, nothing
    /// deleted).
    actor FakeAppleNights: AppleNightFetching {
        var nights: [AppleNightRecord]
        private(set) var calls: [Range<Date>] = []
        private let vouches: Bool
        /// Every night given so far (`init`, `set`): where this HealthKit holds Watch heart rate.
        private var held: [AppleNightRecord]
        /// Thrown by every read while set, after the call is recorded (a locked device: `HealthSourceError.protectedDataUnavailable`).
        private var failure: (any Error)?
        init(_ nights: [AppleNightRecord], vouches: Bool = false) {
            self.nights = nights
            self.vouches = vouches
            held = nights
        }
        func set(_ nights: [AppleNightRecord]) {
            self.nights = nights
            held += nights
        }
        func setFailure(_ error: (any Error)?) { failure = error }
        func appleNights(from: Date, to: Date, now: Date) async throws -> [AppleNightRecord] {
            calls.append(from..<to)
            if let failure { throw failure }
            return nights.filter { $0.main.start >= from && $0.main.start < to && $0.main.end <= now }
        }
        func appleNightRead(from: Date, to: Date, now: Date) async throws -> AppleNightRead {
            let returned = try await appleNights(from: from, to: to, now: now)
            guard vouches else { return AppleNightRead(nights: returned, coverage: nil) }
            let samplesTo = min(to, now)
            let formed = nights.filter {
                $0.main.start >= from.addingTimeInterval(-HealthKitSource.appleNightLookback) && $0.main.start < samplesTo
            }
            return AppleNightRead(nights: returned, coverage: AppleNightRead.Coverage(
                onsetsFrom: from, onsetsTo: to, samplesTo: samplesTo, formedCycleIDs: Set(formed.map(\.cycleID)),
                heartRateSpans: held.map { $0.main.start..<$0.main.end }
            ))
        }
    }

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    @Test("日常：最近 72 小时重读，落 appleNight，给最新两个合成周期（进行中的一个 + 刚闭合的一个）；恢复与睡眠按周期号 / 回看窗给")
    func recentCyclesShape() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1), Self.night(2)])
        let reader = AppleNightlyReader(health: health, store: store, now: { Self.h(80) })
        let cycles = try await reader.recentCycles()
        #expect(cycles.map(\.cycleID.rawValue) == ["aw-1970-01-02", "aw-1970-01-03"])
        #expect(cycles.last?.isOpen == true && cycles.first?.end == Self.h(71))
        #expect(await health.calls == [Self.h(8)..<Self.h(80)])
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 3)
        let recovery = try await reader.recovery(forCycle: CycleID("aw-1970-01-03"))
        #expect(recovery?.scoreState == .scored && recovery?.restingHeartRate == 52)
        let sleeps = try await reader.sleeps(start: Self.h(40), end: nil)
        #expect(sleeps.map(\.start) == [Self.h(47), Self.h(71)])
    }

    @Test("Two mornings in a row through the store: yesterday's open cycle is stored closed the next morning (29 October 2026)")
    func closedCycleReachesTheStore() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0)])
        // A lock-protected clock: the reader's `now` is `@Sendable`, which may not capture a `var` (Swift 6).
        let clock = SteppingClock(Self.h(33))
        let reader = AppleNightlyReader(health: health, store: store, now: { clock.now })
        // The settlement stores the reader's cycles as it stores WHOOP's (`SettlementCoordinator`, `ingest(cycle:)`).
        for cycle in try await reader.recentCycles() { _ = try await store.ingest(cycle: cycle, fetchedAt: clock.now) }
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).map(\.end) == [nil])

        await health.set([Self.night(0), Self.night(1)])
        clock.advance(by: 24 * 3_600)
        #expect(clock.now == Self.h(57))
        var outcomes: [IngestOutcome] = []
        for cycle in try await reader.recentCycles() { outcomes.append(try await store.ingest(cycle: cycle, fetchedAt: clock.now)) }
        #expect(outcomes == [.replaced(previousUpdatedAt: Self.h(32)), .inserted])
        let stored = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(stored.map(\.end) == [Self.h(47), nil])
        #expect(stored.first.map { !$0.isOpen } == true)
    }

    @Test("校准夜看整段历史：库里已有的旧夜让最近的夜不再算校准中")
    func calibrationUsesStoredHistory() async throws {
        let store = try makeStore()
        for k in 0..<5 { _ = try await store.ingest(appleNight: Self.night(k), fetchedAt: Self.h(200)) }
        let reader = AppleNightlyReader(health: FakeAppleNights([Self.night(5)]), store: store, now: { Self.h(23 + 24 * 5 + 10) })
        let cycles = try await reader.recentCycles()
        let latest = try #require(cycles.last)
        #expect(try await reader.recovery(forCycle: latest.cycleID)?.userCalibrating == false)
    }

    @Test("回填：同一窗只读一次 HealthKit，睡眠与恢复页从已合成的结果取；没有分页、没有锻炼")
    func backfillPages() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) })
        let reader = AppleNightlyReader(health: health, store: store, now: { Self.h(200) })
        let window = (Self.h(0), Self.h(120))
        let cycles = try await reader.cyclePage(start: window.0, end: window.1, nextToken: nil)
        let sleeps = try await reader.sleepPage(start: window.0, end: window.1, nextToken: nil)
        let recoveries = try await reader.recoveryPage(start: window.0, end: window.1, nextToken: nil)
        let workouts = try await reader.workoutPage(start: window.0, end: window.1, nextToken: nil)
        #expect(cycles.records.count == 4 && cycles.nextToken == nil)
        #expect(sleeps.records.count == 4 && recoveries.records.count == 4)
        #expect(workouts.records.isEmpty)
        #expect(await health.calls.count == 1)
    }

    @Test("手表还没同步：恢复 PENDING，结算等；同步之后同一周期打分")
    func pendingThenScored() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1, synced: false)])
        let reader = AppleNightlyReader(health: health, store: store, now: { Self.h(58) })
        _ = try await reader.recentCycles()
        #expect(try await reader.recovery(forCycle: CycleID("aw-1970-01-02"))?.scoreState == .pendingScore)
        await health.set([Self.night(0), Self.night(1, synced: true, fetchedAt: 58)])
        _ = try await reader.recentCycles()
        #expect(try await reader.recovery(forCycle: CycleID("aw-1970-01-02"))?.scoreState == .scored)
    }

    @Test("结算协调器一行不改：Apple 夜按 WHOOP 形状进来，进行中的 Apple 周期结算、引擎推进到它、Apple 日聚合落到上一周期")
    func coordinatorSettlesAppleNight() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1)])
        let now = Self.h(58)
        let reader = AppleNightlyReader(health: health, store: store, now: { now })
        let engine = FakeEngine()
        let summaries = FakeHealthSummary()
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let coordinator = SettlementCoordinator(
            whoop: reader, store: store, health: summaries, engine: engine, now: { now }, calendar: utc
        )
        let result = await coordinator.settle(trigger: .foreground)
        #expect(result == .settled(CycleID("aw-1970-01-02")))
        #expect(await engine.calls.last?.cycleID == CycleID("aw-1970-01-02"))
        #expect(await summaries.lastCycleID == CycleID("aw-1970-01-01"))
        #expect(await summaries.lastWindow == Self.h(31)..<Self.h(47))
        #expect(try await store.settlement(forCycle: CycleID("aw-1970-01-02")) != nil)
    }

    private func coordinator(_ reader: AppleNightlyReader, store: VitalsStore, now: Date) -> SettlementCoordinator {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return SettlementCoordinator(
            whoop: reader, store: store, health: FakeHealthSummary(), engine: FakeEngine(), now: { now }, calendar: utc
        )
    }

    @Test("T32 缺口 ⑥：手表到 14:00 还没同步完（PENDING）——之前等重试，过了 14:00 临时结算；同步之后正式结算覆盖临时（同 WHOOP）")
    func pendingAppleNightTurnsProvisionalAtCutoff() async throws {
        let store = try makeStore()
        // 第 1 夜 1970-01-02 23:00 入睡、01-03 07:00 起床，手表一直没把起床之后的心率同步上来。
        let health = FakeAppleNights([Self.night(0), Self.night(1, synced: false)])
        let morning = Self.h(58)
        let early = coordinator(AppleNightlyReader(health: health, store: store, now: { morning }), store: store, now: morning)
        guard case .pending = await early.settle(trigger: .foreground) else {
            Issue.record("14:00 之前应等重试")
            return
        }
        #expect(try await store.rowCounts()["DailySettlement"] == 0)

        // 01-03 15:00，过了当地 14:00。
        let afternoon = Self.h(63)
        let late = coordinator(AppleNightlyReader(health: health, store: store, now: { afternoon }), store: store, now: afternoon)
        #expect(await late.settle(trigger: .backgroundRefresh) == .provisional(CycleID("aw-1970-01-02")))
        let provisional = try #require(try await store.settlement(forCycle: CycleID("aw-1970-01-02")))
        #expect(provisional.isProvisional)
        #expect(provisional.dataQuality == .partial)

        // 晚上手表同步上来：同一周期正式结算，覆盖临时的那一行。
        await health.set([Self.night(0), Self.night(1, synced: true, fetchedAt: 64)])
        let evening = Self.h(64)
        let synced = coordinator(AppleNightlyReader(health: health, store: store, now: { evening }), store: store, now: evening)
        #expect(await synced.settle(trigger: .foreground) == .settled(CycleID("aw-1970-01-02")))
        #expect(try await store.settlement(forCycle: CycleID("aw-1970-01-02"))?.isProvisional == false)
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
    }

    @Test("T32 缺口 ⑥：结算之后 Apple 改了那一夜的内容（重读时数值变了）→ 已修正；内容没变的重读不算修正")
    func changedAppleNightIsCorrected() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1)])
        let first = Self.h(58)
        let settle = coordinator(AppleNightlyReader(health: health, store: store, now: { first }), store: store, now: first)
        #expect(await settle.settle(trigger: .foreground) == .settled(CycleID("aw-1970-01-02")))

        // 同样的内容、新的读取时刻：`appleNight` 不覆盖（内容幂等），合成记录的 updatedAt 不变 → 不是修正。
        await health.set([Self.night(0), Self.night(1, fetchedAt: 59)])
        let again = Self.h(59)
        let unchanged = coordinator(AppleNightlyReader(health: health, store: store, now: { again }), store: store, now: again)
        #expect(await unchanged.settle(trigger: .foreground) == .alreadySettled(CycleID("aw-1970-01-02")))

        // Apple 事后修订了这一夜（睡眠 RHR 变了）：恢复、睡眠、周期的 updatedAt 都换成新的读取时刻 → 已修正，结算行仍是一条。
        await health.set([Self.night(0), Self.night(1, sleepRHR: 55, fetchedAt: 60)])
        let later = Self.h(60)
        let corrected = coordinator(AppleNightlyReader(health: health, store: store, now: { later }), store: store, now: later)
        #expect(await corrected.settle(trigger: .foreground) == .corrected(CycleID("aw-1970-01-02")))
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
        #expect(try await store.recovery(forCycle: CycleID("aw-1970-01-02"))?.restingHeartRate == 55)
    }

    @Test("HK-4: nights stored before the quality record, read again with one, are not corrections: the settlement stays settled with its cycles and recovery as stored (no .replaced, so no replay); the stored nights carry the quality")
    func qualityAloneIsNoCorrection() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1)])
        let first = Self.h(58)
        let settle = coordinator(AppleNightlyReader(health: health, store: store, now: { first }), store: store, now: first)
        #expect(await settle.settle(trigger: .foreground) == .settled(CycleID("aw-1970-01-02")))
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let recovery = try await store.recovery(forCycle: CycleID("aw-1970-01-02"))

        let quality = AppleNightQuality(
            watchOSVersion: "26.1.0",
            heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: 0.4, firstHalf: 0.8, secondHalf: 0)
        )
        await health.set([Self.night(0, fetchedAt: 59, quality: quality), Self.night(1, fetchedAt: 59, quality: quality)])
        let again = Self.h(59)
        let reread = coordinator(AppleNightlyReader(health: health, store: store, now: { again }), store: store, now: again)
        #expect(await reread.settle(trigger: .foreground) == .alreadySettled(CycleID("aw-1970-01-02")))
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture) == cycles)
        #expect(try await store.recovery(forCycle: CycleID("aw-1970-01-02")) == recovery)
        let nights = try await store.appleNights(from: .distantPast, to: .distantFuture)
        #expect(nights.map(\.quality) == [quality, quality])
        #expect(nights.map(\.fetchedAt) == [Self.h(32), Self.h(56)], "the first reads' stamps")
    }

    @Test("Apple Watch reads are not WHOOP requests: a day of settlements leaves the request budget full, so catch-up, recovery refetch and workouts are never cut off (29 October 2026)")
    func appleReadsDoNotSpendTheWhoopBudget() async throws {
        let store = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1)])
        let now = Self.h(58)
        let reader = AppleNightlyReader(health: health, store: store, now: { now })
        #expect(reader.countsAgainstRequestBudget == false)
        let settle = coordinator(reader, store: store, now: now)
        // Each settlement used to count 4 (three main reads and the empty workouts read): three settlements used up the day's 12,
        // and from the fourth on the coordinator skipped catch-up, recovery refetch and workouts.
        #expect(await settle.settle(trigger: .foreground) == .settled(CycleID("aw-1970-01-02")))
        for _ in 0..<4 {
            #expect(await settle.settle(trigger: .foreground) == .alreadySettled(CycleID("aw-1970-01-02")))
        }
        let budget = await settle.requestBudget(at: now)
        #expect(budget.requests == 0 && budget.recoveryRefetches == 0)
        #expect(budget.remainingRequests == WhoopRequestBudget.dailyLimit)
        #expect(budget.remainingRecoveryRefetches == WhoopRequestBudget.recoveryRefetchLimit)
    }

    @Test("跨源检查不算 Apple 夜：Apple 行的睡眠 RHR 不进 WHOOP 一侧")
    func crossSourceIgnoresAppleNights() {
        let nights = (0..<3).map { Self.night($0) }
        let assembled = AppleNightAssembler.assemble(nights)
        let rows = FeatureRowBuilder.rows(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries, appleDailies: [:], labels: [:]
        )
        let days = CrossSourceRHRCheck.days(rows: rows, appleDailies: [:])
        #expect(!days.isEmpty)
        #expect(days.allSatisfy { $0.whoop == nil })
    }

    @Test("夜间来源：选过就用选的；没选过按 WHOOP 是否连接；编码省略 nil，旧 JSON 解出 nil")
    func nightSourceResolution() throws {
        #expect(ProfileSettings().resolvedNightSource(whoopConnected: true) == .whoop)
        #expect(ProfileSettings().resolvedNightSource(whoopConnected: false) == .appleWatch)
        #expect(ProfileSettings(nightSource: .appleWatch).resolvedNightSource(whoopConnected: true) == .appleWatch)
        #expect(ProfileSettings(nightSource: .whoop).resolvedNightSource(whoopConnected: false) == .whoop)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = String(decoding: try encoder.encode(ProfileSettings()), as: UTF8.self)
        #expect(!json.contains("nightSource"))
        let legacy = Data(#"{"isRegularlyTrained":false}"#.utf8)
        #expect(try JSONDecoder().decode(ProfileSettings.self, from: legacy).nightSource == nil)
        let chosen = try encoder.encode(ProfileSettings(nightSource: .appleWatch))
        #expect(try JSONDecoder().decode(ProfileSettings.self, from: chosen).nightSource == .appleWatch)
    }

    // MARK: - Nights deleted in Apple Health (29 October 2026)

    /// One settlement at `hour` with a fresh reader, as each trigger runs one (`coordinator(_:store:now:)`), recording the
    /// engine's calls in `engine`. Its day reads are stamped `hour`, as production stamps a read with the time of the read
    /// (`HealthKitSummaryAdapter`; 1 November 2026): with the fake's default stamp, the window's end, a day read again for a
    /// window that ends earlier (a moved onset) was older than the stored one and one that ends at the same instant (an earlier
    /// wake) was as old, so the store kept the old window (`VitalsStore.ingest(appleDaily:)` takes only a newer stamp).
    private func settle(
        _ health: FakeAppleNights, store: VitalsStore, engine: FakeEngine, at hour: Double
    ) async -> SettlementResult {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let now = Self.h(hour)
        let reader = AppleNightlyReader(health: health, store: store, now: { now })
        let coordinator = SettlementCoordinator(
            whoop: reader, store: store, health: FakeHealthSummary(fetchStamp: now), engine: engine, now: { now }, calendar: utc
        )
        return await coordinator.settle(trigger: .foreground)
    }

    @Test("A night deleted in Apple Health leaves the store with what the settlement stored from it; the cycle before it closes at the next night and the engine replays from it")
    func deletedNightLeavesTheStore() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        // Four mornings: 1970-01-02 08:00 (night 0) … 01-05 08:00 (night 3).
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: engine, at: hour) }
        let deletedID = CycleID("aw-1970-01-02")
        #expect(try await store.settlement(forCycle: deletedID) != nil)
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).count == 4)

        // Night 1 (01-02 23:00) was a false session the user deleted in Health.
        await health.set([Self.night(0), Self.night(2), Self.night(3)])
        let result = await settle(health, store: store, engine: engine, at: 105)
        #expect(result == .alreadySettled(CycleID("aw-1970-01-04")))

        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).map(\.cycleID.rawValue)
            == ["aw-1970-01-01", "aw-1970-01-03", "aw-1970-01-04"])
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-03", "aw-1970-01-04"])
        #expect(cycles.first?.end == Self.h(71), "night 0's cycle now ends at night 2")
        #expect(try await store.recovery(forCycle: deletedID) == nil)
        #expect(try await store.settlement(forCycle: deletedID) == nil)
        #expect(!(try await store.sleeps(from: .distantPast, to: .distantFuture)).contains { $0.sleepID.rawValue.hasPrefix("aw-1970-01-02-") })
        #expect(!(try await store.appleDailies(from: .distantPast, to: .distantFuture)).contains { $0.cycleID == deletedID })
        // Night 0's cycle is two cycles back, outside the daily page: the reader adds it, it is `.replaced`, and the engine
        // replays from it. Its restamped main sleep is stored with it (1 November 2026), a change noted half an hour before
        // its onset (`IngestChanges.noteSleepChange`).
        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("aw-1970-01-04"), forceReplay: true))
        #expect(await engine.earliestChanges.last == Self.h(22.5))

        // The next read finds nothing more to remove, and the page is the usual two cycles again.
        let again = AppleNightlyReader(health: health, store: store, now: { Self.h(106) })
        #expect(try await again.recentCycles().map(\.cycleID.rawValue) == ["aw-1970-01-03", "aw-1970-01-04"])
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 3)
    }

    @Test("The latest night deleted: its settlement goes and the cycle before it is open again in the store")
    func latestNightDeleted() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let health = FakeAppleNights([Self.night(0), Self.night(1)], vouches: true)
        for hour in [32.0, 56] { _ = await settle(health, store: store, engine: engine, at: hour) }
        await health.set([Self.night(0)])
        // Night 0's records are restamped, so its settlement is rewritten from them.
        #expect(await settle(health, store: store, engine: engine, at: 57) == .corrected(CycleID("aw-1970-01-01")))
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID.rawValue) == ["aw-1970-01-01"])
        #expect(cycles.first?.isOpen == true)
        #expect(try await store.settlement(forCycle: CycleID("aw-1970-01-02")) == nil)
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
    }

    @Test("Nothing is removed without coverage, for a night still in progress, or for a night that only ends after the samples")
    func nightsTheReadCannotSeeStay() async throws {
        // No coverage (the protocol default; also what a read without an Apple Watch sleep source gives).
        let store = try makeStore()
        let blind = FakeAppleNights([Self.night(0), Self.night(1)])
        _ = try await AppleNightlyReader(health: blind, store: store, now: { Self.h(56) }).recentCycles()
        await blind.set([Self.night(0)])
        _ = try await AppleNightlyReader(health: blind, store: store, now: { Self.h(57) }).recentCycles()
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 2)

        // Night 1 grew into a session that has not ended yet: formed, not returned, kept.
        let other = try makeStore()
        let health = FakeAppleNights([Self.night(0), Self.night(1)], vouches: true)
        _ = try await AppleNightlyReader(health: health, store: other, now: { Self.h(56) }).recentCycles()
        await health.set([Self.night(0), Self.night(1, hours: 12)])
        _ = try await AppleNightlyReader(health: health, store: other, now: { Self.h(57) }).recentCycles()
        #expect(try await other.appleNights(from: .distantPast, to: .distantFuture).count == 2)

        // A backfill window that ends before night 1 wakes: its samples cannot hold the whole night.
        await health.set([Self.night(0)])
        let reader = AppleNightlyReader(health: health, store: other, now: { Self.h(200) })
        _ = try await reader.cyclePage(start: Self.h(0), end: Self.h(50), nextToken: nil)
        #expect(try await other.appleNights(from: .distantPast, to: .distantFuture).count == 2)
        // The same reader over a window that holds it: removed.
        _ = try await reader.cyclePage(start: Self.h(0), end: Self.h(60), nextToken: nil)
        #expect(try await other.appleNights(from: .distantPast, to: .distantFuture).map(\.cycleID.rawValue) == ["aw-1970-01-01"])
    }

    @Test("A backup restored on a new iPhone keeps the nights this HealthKit never held; a night deleted in Apple Health after that still goes (31 October 2026)")
    func restoredNightsStay() async throws {
        // The old iPhone: four mornings, 1970-01-02 08:00 (night 0) … 01-05 08:00 (night 3), then an encrypted backup.
        let old = try makeStore()
        let oldHealth = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(oldHealth, store: old, engine: FakeEngine(), at: hour) }
        let backup = try await old.exportEnvelope()

        // The new iPhone: the Watch is paired again the same day and Health is not synced from iCloud, so this HealthKit has
        // night 4 (01-05 23:00) and nothing before it. The backup is imported, then the next morning settles.
        let store = try makeStore()
        _ = try await store.importEnvelope(backup)
        let health = FakeAppleNights([Self.night(4)], vouches: true)
        let engine = FakeEngine()
        #expect(await settle(health, store: store, engine: engine, at: 128) == .settled(CycleID("aw-1970-01-05")))
        // Nights 2 and 3 start inside the 72-hour read and the samples form neither, but HealthKit holds no Watch heart rate
        // from them: kept, with everything restored from them.
        let restored = (1...4).map { CycleID("aw-1970-01-0\($0)") }
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).map(\.cycleID) == restored + [CycleID("aw-1970-01-05")])
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).map(\.cycleID) == restored + [CycleID("aw-1970-01-05")])
        for cycleID in restored {
            #expect(try await store.settlement(forCycle: cycleID) != nil)
            #expect(try await store.recovery(forCycle: cycleID) != nil)
        }
        #expect(try await store.rowCounts()["DailySettlement"] == 5)

        // Night 5 comes in, and the user deletes night 4 (a false session) in Apple Health: its heart rate stays, so it goes;
        // the restored night 3 is still kept, and its cycle now runs to night 5.
        await health.set([Self.night(5)])
        #expect(await settle(health, store: store, engine: engine, at: 152) == .settled(CycleID("aw-1970-01-06")))
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).map(\.cycleID) == restored + [CycleID("aw-1970-01-06")])
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID) == restored + [CycleID("aw-1970-01-06")])
        #expect(cycles.first { $0.cycleID == CycleID("aw-1970-01-04") }?.end == Self.h(143))
        #expect(try await store.settlement(forCycle: CycleID("aw-1970-01-05")) == nil)
        #expect(try await store.rowCounts()["DailySettlement"] == 5)
    }

    @Test("A cycle restamped by a removal stays in the daily page until the store has it: from the same reader and from a new one (31 October 2026)")
    func restampedCycleStaysInThePage() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: FakeEngine(), at: hour) }
        await health.set([Self.night(0), Self.night(2), Self.night(3)])

        let reader = AppleNightlyReader(health: health, store: store, now: { Self.h(105) })
        let withRestamped = ["aw-1970-01-01", "aw-1970-01-03", "aw-1970-01-04"]
        #expect(try await reader.recentCycles().map(\.cycleID.rawValue) == withRestamped)
        // Nothing stored that page (the settlement threw after the read): the next page from the same reader, and one from a
        // reader made after a relaunch, carry the restamped cycle again.
        #expect(try await reader.recentCycles().map(\.cycleID.rawValue) == withRestamped)
        let relaunched = AppleNightlyReader(health: health, store: store, now: { Self.h(106) })
        let page = try await relaunched.recentCycles()
        #expect(page.map(\.cycleID.rawValue) == withRestamped)

        for cycle in page { _ = try await store.ingest(cycle: cycle, fetchedAt: Self.h(106)) }
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).first?.end == Self.h(71))
        #expect(try await reader.recentCycles().map(\.cycleID.rawValue) == ["aw-1970-01-03", "aw-1970-01-04"])
    }

    @Test("A cycle stored open is not added to the daily page: after a missed morning the catch-up still finds the gap from the last closed cycle and closes it (31 October 2026)")
    func openCycleIsLeftToTheCatchUp() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56] { _ = await settle(health, store: store, engine: FakeEngine(), at: hour) }
        // No settlement on 01-04 (night 2): the 01-05 morning's page is the latest two; night 1's cycle, stored open, is not in it.
        let page = try await AppleNightlyReader(health: health, store: store, now: { Self.h(104) }).recentCycles()
        #expect(page.map(\.cycleID.rawValue) == ["aw-1970-01-03", "aw-1970-01-04"])
        #expect(await settle(health, store: store, engine: FakeEngine(), at: 104) == .settled(CycleID("aw-1970-01-04")))
        #expect(await health.calls.contains(Self.h(23)..<Self.h(104)), "the catch-up read from night 0's cycle")
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.end) == [Self.h(47), Self.h(71), Self.h(95), nil])
    }

    @Test("A missed morning, then the 72-hour read finds a night's onset moved: the page stays the latest two, so the catch-up still pages from the last closed cycle and closes the open cycle at its new start, with both days read (1 November 2026)")
    func movedOnsetAfterAMissedMorning() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56] { _ = await settle(health, store: store, engine: FakeEngine(), at: hour) }
        // No settlement on 01-04. By 01-05 08:00 Apple has moved night 1's onset from 23:00 to 22:00 (hour 46): night 0's cycle,
        // stored closed at 47, now ends at 46, and night 1's is still stored open at 47.
        await health.set([Self.night(0), Self.night(1, fetchedAt: 100, onset: 46), Self.night(2), Self.night(3)])
        let page = try await AppleNightlyReader(health: health, store: store, now: { Self.h(104) }).recentCycles()
        #expect(page.map(\.cycleID.rawValue) == ["aw-1970-01-03", "aw-1970-01-04"], "night 0's re-closed cycle would hide the gap")

        #expect(await settle(health, store: store, engine: FakeEngine(), at: 104) == .settled(CycleID("aw-1970-01-04")))
        #expect(await health.calls.contains(Self.h(23)..<Self.h(104)), "the catch-up read from night 0's cycle")
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.start) == [Self.h(23), Self.h(46), Self.h(71), Self.h(95)])
        #expect(cycles.map(\.end) == [Self.h(46), Self.h(71), Self.h(95), nil])
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        #expect(sleeps.first { $0.sleepID.rawValue == "aw-1970-01-02-main" }?.start == Self.h(46))
        // A day runs from its wake to the next onset, at most 18 hours: night 0's is read again for 31–46 (stored 31–47), night
        // 1's is read by the catch-up for 54–71, and night 2's is yesterday's, 79–95.
        let days = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        #expect(days.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-02", "aw-1970-01-03"])
        #expect(days.map { $0.windowStart..<$0.windowEnd } == [Self.h(31)..<Self.h(46), Self.h(54)..<Self.h(71), Self.h(79)..<Self.h(95)])
    }

    @Test("A night's onset moves after its cycle and the one before were stored closed: both join the page and are stored with the moved sleep and their days read for the new windows, and the engine replays from the first (1 November 2026)")
    func movedOnsetStoresTheSleepAndDays() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: engine, at: hour) }
        await health.set([Self.night(0), Self.night(1, fetchedAt: 105, onset: 46), Self.night(2), Self.night(3)])
        let page = try await AppleNightlyReader(health: health, store: store, now: { Self.h(105) }).recentCycles()
        #expect(page.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-02", "aw-1970-01-03", "aw-1970-01-04"])

        #expect(await settle(health, store: store, engine: engine, at: 105) == .alreadySettled(CycleID("aw-1970-01-04")))
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.end) == [Self.h(46), Self.h(71), Self.h(95), nil])
        #expect(cycles.dropFirst().first?.start == Self.h(46))
        // Night 1's sleep starts before the main path's 48 hours (back from night 3's onset, hour 95): stored with its cycle.
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        #expect(sleeps.first { $0.sleepID.rawValue == "aw-1970-01-02-main" }?.start == Self.h(46))
        // Night 0's day is read again for 31–46 and night 1's for 54–71, its wake moved with its onset (stored 31–47 and 55–71).
        let days = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        #expect(days.map { $0.windowStart..<$0.windowEnd } == [Self.h(31)..<Self.h(46), Self.h(54)..<Self.h(71), Self.h(79)..<Self.h(95)])
        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("aw-1970-01-04"), forceReplay: true))
        #expect(await engine.earliestChanges.last == Self.h(23))
        // Stored, so the next page is the latest two again.
        let again = AppleNightlyReader(health: health, store: store, now: { Self.h(106) })
        #expect(try await again.recentCycles().map(\.cycleID.rawValue) == ["aw-1970-01-03", "aw-1970-01-04"])
    }

    @Test("A night deleted in Health: the cycle before it is stored with its day read for the window it now has (1 November 2026)")
    func restampedCycleRereadsItsDay() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: FakeEngine(), at: hour) }
        let before = try await store.appleDailies(from: .distantPast, to: .distantFuture).first
        #expect(before.map { $0.windowStart..<$0.windowEnd } == Self.h(31)..<Self.h(47))
        await health.set([Self.night(0), Self.night(2), Self.night(3)])
        #expect(await settle(health, store: store, engine: FakeEngine(), at: 105) == .alreadySettled(CycleID("aw-1970-01-04")))
        // Night 0's cycle now ends at night 2 (hour 71): its day runs 18 hours from the wake.
        let after = try await store.appleDailies(from: .distantPast, to: .distantFuture).first
        #expect(after?.cycleID == CycleID("aw-1970-01-01"))
        #expect(after.map { $0.windowStart..<$0.windowEnd } == Self.h(31)..<Self.h(49))
    }

    /// Day reads that fail as on a locked device until `unlock()`, stamped `fetchStamp` (the read's time, as `settle`).
    private actor LockableSummary: HealthSummarising {
        private var locked = true
        private let fetchStamp: Date
        init(fetchStamp: Date) { self.fetchStamp = fetchStamp }
        func unlock() { locked = false }
        func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
            if locked { throw HealthSourceError.protectedDataUnavailable }
            return AppleDailyRecord(
                cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound, steps: 8_200, walkingSpeed: nil,
                vo2Max: nil, standHours: nil, heartSampleCount: 150, fetchedAt: fetchStamp
            )
        }
        func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] { [] }
    }

    @Test("A re-closed cycle whose day cannot be read on a locked device is not stored either: the next page carries it until its day is read (1 November 2026)")
    func lockedDeviceKeepsTheReclosedCycle() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: FakeEngine(), at: hour) }
        await health.set([Self.night(0), Self.night(2), Self.night(3)])
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let now = Self.h(105)
        let summary = LockableSummary(fetchStamp: now)
        let coordinator = SettlementCoordinator(
            whoop: AppleNightlyReader(health: health, store: store, now: { now }), store: store, health: summary,
            engine: FakeEngine(), now: { now }, calendar: utc
        )
        _ = await coordinator.settle(trigger: .foreground)
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).first?.end == Self.h(47), "not stored without its day")
        let page = try await AppleNightlyReader(health: health, store: store, now: { now }).recentCycles()
        #expect(page.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-03", "aw-1970-01-04"])

        await summary.unlock()
        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("aw-1970-01-04")))
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).first?.end == Self.h(71))
        let day = try await store.appleDailies(from: .distantPast, to: .distantFuture).first
        #expect(day.map { $0.windowStart..<$0.windowEnd } == Self.h(31)..<Self.h(49))
    }

    @Test("Back to the Apple Watch after WHOOP: the earlier Apple segment's last cycle, which the store closes at the first WHOOP cycle, does not join the page, so the day back settles nothing instead of that old cycle (1 November 2026)")
    func switchBackLeavesTheEarlierSegment() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: FakeEngine(), at: hour) }
        // To WHOOP at hour 110, in effect from night 3's cycle + 12 h (hour 107); WHOOP's cycles from hour 118.5.
        #expect(try await store.recordNightSourceSwitch(to: .whoop, at: Self.h(110))?.at == Self.h(107))
        for (index, start) in [118.5, 142.5, 166.5].enumerated() {
            let whoop = CycleRecord(
                cycleID: CycleID("whoop-\(index)"), start: Self.h(start), end: index == 2 ? nil : Self.h(start + 24),
                timezoneOffset: 0, strain: 10, scoreState: .scored, updatedAt: Self.h(start + 9)
            )
            _ = try await store.ingest(cycle: whoop, fetchedAt: Self.h(start + 9))
        }
        // Back at hour 176, in effect from WHOOP's last cycle + 12 h (hour 178.5). The Watch was worn with WHOOP, so the 72-hour
        // read finds nights 4–6, all in the WHOOP segment; night 3's cycle, stored open, now closes at night 4.
        #expect(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(176))?.at == Self.h(178.5))
        await health.set((0..<7).map { Self.night($0) })
        let page = try await AppleNightlyReader(health: health, store: store, now: { Self.h(176) }).recentCycles()
        #expect(page.map(\.cycleID.rawValue) == ["aw-1970-01-06", "aw-1970-01-07"], "night 3's cycle looked re-closed")
        let engine = FakeEngine()
        #expect(await settle(health, store: store, engine: engine, at: 176) == .noData)
        #expect(await engine.calls.isEmpty)
    }

    /// The first backfill is still running, so the settlement does no catch-up (which could also restore the cycle).
    private struct BackfillStillRunning: BackfillGating {
        func blocksCatchUp() async -> Bool { true }
    }

    private struct SettlementFailedAfterRead: Error {}

    @Test("A night read that meets the lock (research HK-1): the settlement stores nothing of the page, removes no stored night, writes no row and returns noData; after the unlock the same morning settles")
    func lockedNightReadKeepsTheGap() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let health = FakeAppleNights((0..<3).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80] { _ = await settle(health, store: store, engine: engine, at: hour) }
        let nights = try await store.appleNights(from: .distantPast, to: .distantFuture)
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let engineCalls = await engine.calls.count
        #expect(nights.count == 3)

        // Night 3 is in Apple Health and night 1 is gone from it; the morning's read meets the lock.
        await health.set([Self.night(0), Self.night(2), Self.night(3)])
        await health.setFailure(HealthSourceError.protectedDataUnavailable)
        #expect(await settle(health, store: store, engine: engine, at: 104) == .noData)
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture) == nights, "nothing stored, nothing removed")
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture) == cycles)
        #expect(try await store.settlement(forCycle: CycleID("aw-1970-01-04")) == nil, "no row for a night the lock hid")
        #expect(await engine.calls.count == engineCalls)

        await health.setFailure(nil)
        await health.set((0..<4).map { Self.night($0) })
        #expect(await settle(health, store: store, engine: engine, at: 104) == .settled(CycleID("aw-1970-01-04")))
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 4)
    }

    @Test("The backfill of the Apple Watch night source on a locked device (research HK-1): it pauses at the page boundary as healthLocked with nothing stored, no longer as a store failure; after the unlock it reads the nights")
    func lockedBackfillPausesAtThePage() async throws {
        let store = try makeStore()
        let health = FakeAppleNights((0..<4).map { Self.night($0) })
        await health.setFailure(HealthSourceError.protectedDataUnavailable)
        let now = Self.h(105)
        let backfill = BackfillService(
            whoop: AppleNightlyReader(health: health, store: store, now: { now }), store: store,
            health: FakeHealthSummary(fetchStamp: now), now: { now }
        )
        guard case .inProgress(let paused) = await backfill.run(engine: FakeEngine()) else {
            Issue.record("a locked night page pauses the backfill")
            return
        }
        #expect(paused.phase == .whoop && paused.issue == .healthLocked)
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).isEmpty)
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).isEmpty)

        await health.setFailure(nil)
        let resumed = await backfill.run(engine: FakeEngine())
        if case .failed(let message) = resumed { Issue.record("unlocked, the backfill runs on: \(message)") }
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 4)
        #expect(await backfill.progress()?.issue != .healthLocked)
    }

    /// The Apple reader inside a settlement that throws once after the daily read, before it stores anything (the night
    /// source timeline, the reauthorization flag or an ingest failing).
    private actor FailsOnceAfterRead: WhoopReading {
        let reader: AppleNightlyReader
        private var failed = false
        init(_ reader: AppleNightlyReader) { self.reader = reader }
        func recentCycles() async throws -> [CycleRecord] {
            let page = try await reader.recentCycles()
            guard failed else {
                failed = true
                throw SettlementFailedAfterRead()
            }
            return page
        }
        func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? { try await reader.recovery(forCycle: cycleID) }
        func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] { try await reader.sleeps(start: start, end: end) }
        func cycles(start: Date, end: Date?) async throws -> [CycleRecord] { try await reader.cycles(start: start, end: end) }
        func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] { try await reader.workouts(start: start, end: end) }
        nonisolated var countsAgainstRequestBudget: Bool { false }
    }

    @Test("A settlement that throws after the read that removed a night: the next one still stores the restamped cycle and replays from it (31 October 2026)")
    func restampSurvivesAFailedSettlement() async throws {
        let store = try makeStore()
        let engine = FakeEngine()
        let health = FakeAppleNights((0..<4).map { Self.night($0) }, vouches: true)
        for hour in [32.0, 56, 80, 104] { _ = await settle(health, store: store, engine: engine, at: hour) }
        await health.set([Self.night(0), Self.night(2), Self.night(3)])

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let now = Self.h(105)
        let reading = FailsOnceAfterRead(AppleNightlyReader(health: health, store: store, now: { now }))
        let coordinator = SettlementCoordinator(
            whoop: reading, store: store, health: FakeHealthSummary(fetchStamp: now), engine: engine, age: nil,
            backfill: BackfillStillRunning(), now: { now }, calendar: utc
        )
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 3, "the read removed night 1")
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).first?.end == Self.h(47), "not stored yet")

        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("aw-1970-01-04")))
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).first?.end == Self.h(71))
        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("aw-1970-01-04"), forceReplay: true))
        // From night 0's restamped main sleep, stored with its cycle (`deletedNightLeavesTheStore`).
        #expect(await engine.earliestChanges.last == Self.h(22.5))
    }
}
