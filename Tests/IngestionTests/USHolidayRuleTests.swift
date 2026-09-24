import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 5 C 线（裁定 R-P5-C1，修订 R4-C-1）：US 假日从 2024–2027 的静态表换成规则日历之后——
/// - 假日表身份：静态表的身份逐字节不变（CN / GB / JP 的用户不重放）；US 从旧表到规则恰好重放一次；规则升版本再恰好一次；
/// - 覆盖年份上的数值不变：同一段历史按旧表与按规则建的行逐字段相同，引擎整段重放逐位相同；
/// - 规则日历没有「表外年份」：跨年不再落 `holiday.yearNotCovered`。
/// 串行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("US 假日规则化：身份、重放与数值不变（R-P5-C1）", .serialized)
struct USHolidayRuleTests {

    /// main `cc1adbf` 的 `Holidays.json` US 表（与 `USFederalHolidaysTests.legacyOPMTable` 同一份，测试 target 不同故各留一份）。
    static let legacyUS = HolidayCalendar(
        region: "US", coveredYears: [2024, 2025, 2026, 2027],
        restDays: [
            "2024-01-01", "2024-01-15", "2024-02-19", "2024-05-27", "2024-06-19", "2024-07-04", "2024-09-02", "2024-10-14",
            "2024-11-11", "2024-11-28", "2024-12-25",
            "2025-01-01", "2025-01-20", "2025-02-17", "2025-05-26", "2025-06-19", "2025-07-04", "2025-09-01", "2025-10-13",
            "2025-11-11", "2025-11-27", "2025-12-25",
            "2026-01-01", "2026-01-19", "2026-02-16", "2026-05-25", "2026-06-19", "2026-07-03", "2026-09-07", "2026-10-12",
            "2026-11-11", "2026-11-26", "2026-12-25",
            "2027-01-01", "2027-01-18", "2027-02-15", "2027-05-31", "2027-06-18", "2027-07-05", "2027-09-06", "2027-10-11",
            "2027-11-11", "2027-11-25", "2027-12-24", "2027-12-31",
        ],
        makeUpWorkdays: [], sources: []
    )

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func service(store: VitalsStore, engine: any EngineDriving, holidays: HolidayCalendar) -> EngineService {
        EngineService(store: store, profile: profile, seed: 1, now: { now }, engine: engine, holidays: { holidays })
    }

    private func replayReasons(in store: VitalsStore) async throws -> [EngineReplayReason] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail).reason }
    }

    // MARK: - 身份

    @Test("身份：静态表的 JSON 里没有 rule 键、摘要与加规则之前相同；US 规则身份 = 空覆盖年份 + 规则标识 + 钉住的摘要（Python hashlib 独立算出）")
    func identities() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let legacy = HolidayTableIdentity(Self.legacyUS)
        #expect(legacy.rule == nil)
        #expect(legacy.contentDigest == "28ccede4c21ea5c1b627a01871ee407ba1d0edfc9d021e06af36fc430ae9cbc8")
        let legacyJSON = String(decoding: try encoder.encode(legacy), as: UTF8.self)
        #expect(!legacyJSON.contains("rule"))
        // 旧版本写下的身份行（没有 rule 键）解出来与现在按同一张静态表算的身份相等：CN / GB / JP 的库不会因为这一版重放。
        let stored = Data(#"{"contentDigest":"28ccede4c21ea5c1b627a01871ee407ba1d0edfc9d021e06af36fc430ae9cbc8","coveredYears":[2024,2025,2026,2027],"region":"US"}"#.utf8)
        #expect(try JSONDecoder().decode(HolidayTableIdentity.self, from: stored) == legacy)
        for region in ["CN", "GB", "JP"] {
            let calendar = try HolidayCalendar.bundled(region: region)
            let identity = HolidayTableIdentity(calendar)
            #expect(identity.rule == nil)
            #expect(try JSONDecoder().decode(HolidayTableIdentity.self, from: try encoder.encode(identity)) == identity)
        }

        let ruled = HolidayTableIdentity(try HolidayCalendar.bundled(region: "US"))
        #expect(ruled.region == "US" && ruled.coveredYears.isEmpty)
        #expect(ruled.rule == "US-federal-observed.v1")
        #expect(ruled.contentDigest == "1fa459d85581a5ad0d94e0a35a2a2d9ba92b3ee66e478e600829b5bbc39c3449")
        #expect(ruled != legacy)
        #expect(try JSONDecoder().decode(HolidayTableIdentity.self, from: try encoder.encode(ruled)) == ruled)

        let bumped = HolidayCalendar(
            region: "US", coveredYears: [], restDays: [], makeUpWorkdays: [], sources: [],
            rule: HolidayRule(kind: .usFederalObserved, version: 2, firstYear: 1986)
        )
        #expect(HolidayTableIdentity(bumped) != ruled, "规则升版本 → 身份变")
        #expect(HolidayTableIdentity(bumped).rule == "US-federal-observed.v2")
    }

    // MARK: - 重放次数

    @Test("旧 US 表的库升级到规则日历：恰好全量重放一次（holidayTableChanged），之后增量；规则升版本再恰好一次；只改出处不重放")
    func upgradeReplaysExactlyOnce() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(14), into: store)
        let engine = FakeEngineDriver()
        _ = try await service(store: store, engine: engine, holidays: Self.legacyUS).run(upTo: HolidayFixtures.id(8), forceReplay: false)
        _ = try await service(store: store, engine: engine, holidays: Self.legacyUS).run(upTo: HolidayFixtures.id(9), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 9), .advance(at: 9)])

        let ruled = USFederalHolidays.calendar
        _ = try await service(store: store, engine: engine, holidays: ruled).run(upTo: HolidayFixtures.id(10), forceReplay: false)
        _ = try await service(store: store, engine: engine, holidays: ruled).run(upTo: HolidayFixtures.id(11), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 9), .advance(at: 9), .replay(rows: 11), .advance(at: 11)])

        let recited = HolidayCalendar(
            region: "US", coveredYears: [], restDays: [], makeUpWorkdays: [],
            sources: [HolidaySource(title: "新出处", url: "https://example.invalid", retrievedOn: "2026-12-01")],
            rule: USFederalHolidays.rule
        )
        _ = try await service(store: store, engine: engine, holidays: recited).run(upTo: HolidayFixtures.id(12), forceReplay: false)
        #expect(engine.calls.last == .advance(at: 12))

        let bumped = HolidayCalendar(
            region: "US", coveredYears: [], restDays: [], makeUpWorkdays: [], sources: [],
            rule: HolidayRule(kind: .usFederalObserved, version: 2, firstYear: 1986)
        )
        _ = try await service(store: store, engine: engine, holidays: bumped).run(upTo: HolidayFixtures.id(13), forceReplay: false)
        #expect(engine.calls.last == .replay(rows: 14))
        #expect(try await replayReasons(in: store) == [.noSnapshot, .holidayTableChanged, .holidayTableChanged])
    }

    // MARK: - 表外年份

    @Test("规则日历没有表外年份：跨进 12 月与次年都不给 holiday.yearNotCovered；同一段行在旧 US 表下 2028 会提醒")
    func noUncoveredYearsUnderRule() {
        // EngineFixtures 第 d 天 = 2026-09-(1+d)；第 480 天 = 2027-12-25，第 500 天 = 2028-01-14。
        let set = EngineFixtures.consecutiveDays(501)
        let rows = FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
        )
        #expect(HolidayRegion.uncoveredYears(rows: rows, holidays: USFederalHolidays.calendar).isEmpty)
        #expect(HolidayRegion.uncoveredYears(rows: rows, holidays: Self.legacyUS).map(\.reason) == ["US:2028"])
    }

    // MARK: - 数值不变

    /// 生产顺序建行：按假日表建无标签行 → 序列器打标签 → 贴上去（与 `EngineService.run` 前半段相同）。
    private func rows(days: [SyntheticDay], holidays: HolidayCalendar) -> [FeatureRow] {
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var dailies: [CycleID: AppleDailyRecord] = [:]
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for (index, day) in days.enumerated() {
            let end = index + 1 < days.count ? days[index + 1].onset : day.onset.addingTimeInterval(86_400)
            cycles.append(day.closedCycle(end: end))
            sleeps.append(day.sleep())
            recoveries[day.cycleID] = day.recovery()
            dailies[day.cycleID] = day.appleDaily(end: end, fetchedAt: fetchedAt)
        }
        let unlabeled = FeatureRowBuilder.rows(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: dailies, labels: [:], holidays: holidays
        )
        let labels = ContextLabelSequencer.labels(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, rows: unlabeled, holidays: holidays
        )
        return unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
    }

    @Test("覆盖年份（2026-09…2027-10，400 天）：按旧 US 表与按规则建的行逐字段相同（工作日二值项、WEEKEND），引擎整段重放逐位相同")
    func coveredYearsNumericsUnchanged() {
        let days = SyntheticHistory.days(400, seed: 5_150)
        let legacy = rows(days: days, holidays: Self.legacyUS)
        let ruled = rows(days: days, holidays: USFederalHolidays.calendar)
        #expect(legacy == ruled)
        // 夹具确实碰到了假日：只判星期时是工作日、按假日表是休息日的行（否则这条对拍没有意义）。
        let weekdayOnly = rows(days: days, holidays: .weekdayOnly)
        #expect(zip(weekdayOnly, ruled).filter { $0.isWorkday == true && $1.isWorkday == false }.count >= 10)

        let profile = UserProfile(sex: .female, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let lhs = EngineRunner.replay(rows: Array(legacy.prefix(200)), profile: profile, seed: 20_260_924, calibrationSimulations: 200)
        let rhs = EngineRunner.replay(rows: Array(ruled.prefix(200)), profile: profile, seed: 20_260_924, calibrationSimulations: 200)
        #expect(lhs.outputs == rhs.outputs)
        #expect(lhs.snapshot == rhs.snapshot)
    }
}
