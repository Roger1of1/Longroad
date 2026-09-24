import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 4 Task 3：`EngineService` 取假日表建行打标签，并对表外年份落 `holiday.yearNotCovered`。
/// 串行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("引擎服务：公共假日", .serialized)
struct EngineServiceHolidayTests {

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

    private func service(store: VitalsStore, engine: FakeEngineDriver, holidays: HolidayCalendar) -> EngineService {
        EngineService(
            store: store, profile: profile, seed: 1, now: { now }, engine: engine, holidays: { holidays }
        )
    }

    private func holidayEvents(in store: VitalsStore) async throws -> [(cycleID: String, reason: String)] {
        try await store.events(kind: EventLogEntry.degradedKind)
            .map { ($0.cycleID, try JSONDecoder().decode(DegradationDetail.self, from: $0.detail)) }
            .filter { $0.1.key == SettlementDegradation.holidayYearNotCovered }
            .map { ($0.0, $0.1.reason) }
    }

    private func calendar(covering years: [Int]) -> HolidayCalendar {
        HolidayCalendar(region: "CN", coveredYears: years, restDays: ["2026-10-01"], makeUpWorkdays: [], sources: [])
    }

    @Test("假日表进了喂给引擎的行：假期前夜带 WEEKEND、假日那一行 isWorkday == false；默认（不注入）只判星期")
    func holidaysReachEngineRows() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(45), into: store)
        let engine = FakeEngineDriver()
        _ = try await service(store: store, engine: engine, holidays: HolidayFixtures.autumn)
            .run(upTo: HolidayFixtures.id(44), forceReplay: false)
        let rows = engine.lastRows
        let eve = try #require(rows.first { $0.cycleID == HolidayFixtures.id(7) })
        let holiday = try #require(rows.first { $0.cycleID == HolidayFixtures.id(8) })
        #expect(eve.labels.contains(.weekend))
        #expect(holiday.isWorkday == false)
        #expect(!holiday.labels.contains(.weekend))

        let plainEngine = FakeEngineDriver()
        let plainStore = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(45), into: plainStore)
        _ = try await EngineService(store: plainStore, profile: profile, seed: 1, now: { now }, engine: plainEngine)
            .run(upTo: HolidayFixtures.id(44), forceReplay: false)
        let plainEve = try #require(plainEngine.lastRows.first { $0.cycleID == HolidayFixtures.id(7) })
        let plainHoliday = try #require(plainEngine.lastRows.first { $0.cycleID == HolidayFixtures.id(8) })
        #expect(!plainEve.labels.contains(.weekend))
        #expect(plainHoliday.isWorkday == true)
    }

    @Test("表外年份每个 (区域, 年) 只落一条 degraded：12 月 1 日那一夜提前落「CN:2027」，之后逐日推进、跨进 2027 都不重复")
    func uncoveredYearRecordedOncePerRegionYear() async throws {
        let store = try makeStore()
        let engine = FakeEngineDriver()
        let service = service(store: store, engine: engine, holidays: calendar(covering: [2026]))
        // 第 0…90 天 = 2026-09-01…11-30：表覆盖 2026，还没到 12 月 → 不落。
        try await ingest(EngineFixtures.consecutiveDays(91), into: store)
        _ = try await service.run(upTo: HolidayFixtures.id(90), forceReplay: false)
        #expect(try await holidayEvents(in: store).isEmpty)

        // 第 91 天 = 12-01：次年不在表内 → 一条，记在这一夜的周期上。
        try await ingest(EngineFixtures.consecutiveDays(1, from: 91), into: store)
        _ = try await service.run(upTo: HolidayFixtures.id(91), forceReplay: false)
        let first = try await holidayEvents(in: store)
        #expect(first.map(\.reason) == ["CN:2027"])
        #expect(first.map(\.cycleID) == [HolidayFixtures.id(91).rawValue])

        // 逐日推进、同日重跑（全量重放）、跨进 2027（中间缺的夜插占位行）：都不再落。
        for day in 92...95 {
            try await ingest(EngineFixtures.consecutiveDays(1, from: day), into: store)
            _ = try await service.run(upTo: HolidayFixtures.id(day), forceReplay: false)
        }
        _ = try await service.run(upTo: HolidayFixtures.id(95), forceReplay: true)
        try await ingest(EngineFixtures.consecutiveDays(3, from: 122), into: store)   // 2027-01-01…03
        _ = try await service.run(upTo: HolidayFixtures.id(124), forceReplay: false)
        #expect(try await holidayEvents(in: store).map(\.reason) == ["CN:2027"])
    }

    @Test("不同的 (区域, 年) 各一条：表只覆盖 2025 时 2026 的夜落「CN:2026」（12 月不再另提次年），2027 的夜落「CN:2027」；一次运行落了两条之后逐日推进也不重复；WORLD 一条都不落")
    func eachRegionYearOnce() async throws {
        let store = try makeStore()
        let engine = FakeEngineDriver()
        let service = service(store: store, engine: engine, holidays: calendar(covering: [2025]))
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        _ = try await service.run(upTo: HolidayFixtures.id(4), forceReplay: false)
        #expect(try await holidayEvents(in: store).map(\.reason) == ["CN:2026"])
        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        _ = try await service.run(upTo: HolidayFixtures.id(5), forceReplay: false)
        try await ingest(EngineFixtures.consecutiveDays(3, from: 91), into: store)   // 12-01…03
        _ = try await service.run(upTo: HolidayFixtures.id(93), forceReplay: false)
        #expect(try await holidayEvents(in: store).map(\.reason) == ["CN:2026"])
        try await ingest(EngineFixtures.consecutiveDays(2, from: 122), into: store)  // 2027-01-01…02
        _ = try await service.run(upTo: HolidayFixtures.id(123), forceReplay: false)
        #expect(Set(try await holidayEvents(in: store).map(\.reason)) == ["CN:2026", "CN:2027"])
        #expect(try await holidayEvents(in: store).count == 2)

        // 全新的库一次重放跨两个表外年份：两条共用一个 recordedAt，「最近一条」不唯一；之后逐日推进仍不重复。
        let spanningStore = try makeStore()
        let spanning = self.service(store: spanningStore, engine: FakeEngineDriver(), holidays: calendar(covering: [2025]))
        try await ingest(EngineFixtures.consecutiveDays(3, from: 120), into: spanningStore)   // 2026-12-30…2027-01-01
        _ = try await spanning.run(upTo: HolidayFixtures.id(122), forceReplay: false)
        for day in 123...125 {
            try await ingest(EngineFixtures.consecutiveDays(1, from: day), into: spanningStore)
            _ = try await spanning.run(upTo: HolidayFixtures.id(day), forceReplay: false)
        }
        #expect(try await holidayEvents(in: spanningStore).map(\.reason).sorted() == ["CN:2026", "CN:2027"])

        let worldStore = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(95), into: worldStore)
        _ = try await self.service(store: worldStore, engine: FakeEngineDriver(), holidays: .weekdayOnly)
            .run(upTo: HolidayFixtures.id(94), forceReplay: false)
        #expect(try await holidayEvents(in: worldStore).isEmpty)
    }
}
