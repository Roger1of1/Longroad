import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 换夜间来源（阶段 7 车道 I，裁定 R-P7-I10；T32 缺口 ②）在库这一层：记录只在库里数据换了来源时写、读的一侧（周期、最新周期、睡眠）
/// 按时间线只留生效来源并接上周期、记忆随写事件 / 导入 / 两种删除失效。没换过时逐位照旧。
/// 时间用「距 1970-01-01 00:00 UTC 的小时数」；第 k 夜 WHOOP 23:00 + 24k 入睡，同一夜 Apple 晚 6 分钟。串行（SwiftData 内存容器）。
@Suite("库：换夜间来源", .serialized)
struct NightSourceSwitchStoreTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }
    private static func whoopStart(_ k: Int) -> Double { 23 + 24 * Double(k) }
    private static func appleStart(_ k: Int) -> Double { 23.1 + 24 * Double(k) }

    private static func whoopCycle(_ k: Int, open: Bool = false) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID("whoop-\(k)"), start: h(whoopStart(k)), end: open ? nil : h(whoopStart(k + 1)), timezoneOffset: 0,
            strain: 10, scoreState: .scored, updatedAt: h(whoopStart(k) + 9)
        )
    }

    private static func appleCycle(_ k: Int, open: Bool = false) -> CycleRecord {
        CycleRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: "night-\(k)"), start: h(appleStart(k)),
            end: open ? nil : h(appleStart(k + 1)), timezoneOffset: 0, strain: nil, scoreState: .scored, updatedAt: h(appleStart(k) + 9)
        )
    }

    private static func sleep(_ id: String, start: Double) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: h(start), end: h(start + 8), timezoneOffset: 0, isNap: false, scoreState: .scored,
            totalSleepTime: 7 * 3600, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil, sleepNeeded: nil,
            updatedAt: h(start + 9)
        )
    }

    /// WHOOP 第 0–4 夜（最新一条开放）与它们的主睡眠。
    private func ingestWhoop(_ store: VitalsStore) async throws {
        for k in 0...4 {
            _ = try await store.ingest(cycle: Self.whoopCycle(k, open: k == 4), fetchedAt: Self.h(130))
            _ = try await store.ingest(sleep: Self.sleep("s-\(k)", start: Self.whoopStart(k) - 0.25), fetchedAt: Self.h(130))
        }
    }

    /// Apple 第 2–6 夜（回填把换之前的第 2–4 夜也读了进来）与它们的主睡眠。
    private func ingestApple(_ store: VitalsStore) async throws {
        for k in 2...6 {
            _ = try await store.ingest(cycle: Self.appleCycle(k, open: k == 6), fetchedAt: Self.h(200))
            _ = try await store.ingest(sleep: Self.sleep("aw-night-\(k)-main", start: Self.appleStart(k)), fetchedAt: Self.h(200))
        }
    }

    private func allCycles(_ store: VitalsStore) async throws -> [CycleRecord] {
        try await store.cycles(from: .distantPast, to: .distantFuture)
    }

    @Test("库里还没有周期、或数据本来就是这个来源：不记；没换过时周期与睡眠原样（两种混着也不动）")
    func noSwitchWithoutHistoryOrSameSource() async throws {
        let store = try makeStore()
        #expect(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(1)) == nil)
        try await ingestWhoop(store)
        #expect(try await store.recordNightSourceSwitch(to: .whoop, at: Self.h(130)) == nil)
        #expect(try await store.nightSourceTimeline().isEmpty)
        #expect(try await store.events(kind: EventLogEntry.nightSourceSwitchKind).isEmpty)
        // 没有记录时 Apple 的周期照样读得到（现状：没换过就不过滤）。
        try await ingestApple(store)
        #expect(try await allCycles(store).count == 10)
        #expect(try await store.sleeps(from: .distantPast, to: .distantFuture).count == 10)
    }

    @Test("WHOOP → Apple：生效时刻 = WHOOP 最新周期开始 + 12 h；之前只留 WHOOP、之后只留 Apple，接缝接上；同一来源再记一次不记")
    func switchToAppleFiltersReads() async throws {
        let store = try makeStore()
        try await ingestWhoop(store)
        let change = try #require(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(130)))
        #expect(change == NightSourceSwitch(at: Self.h(Self.whoopStart(4) + 12), from: .whoop, to: .appleWatch))
        #expect(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(131)) == nil)
        #expect(try await store.events(kind: EventLogEntry.nightSourceSwitchKind).count == 1)

        // 还没有 Apple 的夜：WHOOP 最新一条仍开放。
        #expect(try await allCycles(store).last?.cycleID.rawValue == "whoop-4")
        #expect(try await allCycles(store).last?.end == nil)

        try await ingestApple(store)
        let cycles = try await allCycles(store)
        #expect(cycles.map(\.cycleID.rawValue) == ["whoop-0", "whoop-1", "whoop-2", "whoop-3", "whoop-4", "aw-night-5", "aw-night-6"])
        #expect(cycles[4].end == Self.h(Self.appleStart(5)))
        #expect(cycles.last?.end == nil)
        // 区间查询与最新周期同一口径。
        let window = try await store.cycles(from: Self.h(100), to: Self.h(150))
        #expect(window.map(\.cycleID.rawValue) == ["whoop-4", "aw-night-5"])
        #expect(window.first?.end == Self.h(Self.appleStart(5)))
        #expect(try await store.latestCycle(before: .distantFuture)?.cycleID.rawValue == "aw-night-6")
        #expect(try await store.latestCycle(before: Self.h(140))?.cycleID.rawValue == "whoop-4")
        #expect(try await store.latestCycle(before: Self.h(140))?.end == Self.h(Self.appleStart(5)))
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        #expect(sleeps.map(\.sleepID.rawValue) == ["s-0", "s-1", "s-2", "s-3", "s-4", "aw-night-5-main", "aw-night-6-main"])
        // 原始观测都还在（落库不挑，读的一侧挑）。
        #expect(try await store.observationCount(kind: .cycle, before: .distantFuture) == 10)
    }

    @Test("同一天里换过去又换回来（还没有新来源的夜）：两条记录生效时刻相同，时间线合成没换；周期与没换过时相同")
    func sameDayToggleCancels() async throws {
        let store = try makeStore()
        try await ingestWhoop(store)
        let before = try await allCycles(store)
        _ = try #require(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(130)))
        let back = try #require(try await store.recordNightSourceSwitch(to: .whoop, at: Self.h(140)))
        #expect(back.at == Self.h(Self.whoopStart(4) + 12))
        #expect(try await store.nightSourceTimeline().isEmpty)
        #expect(try await allCycles(store) == before)
        // 合成没换之后，库里数据的来源按最新周期算回 WHOOP：再记一次换到 Apple 照样能记。
        #expect(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(150)) != nil)
    }

    @Test("导出再导入：换来源的记录随事件走，新库读到的周期相同；删除全部数据、断开 WHOOP 并删数据都清掉时间线")
    func timelineTravelsAndIsErased() async throws {
        let store = try makeStore()
        try await ingestWhoop(store)
        _ = try #require(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(130)))
        try await ingestApple(store)
        let expected = try await allCycles(store)

        let imported = try makeStore()
        // 先读一次让记忆落下（空时间线），导入必须让它失效。
        #expect(try await imported.nightSourceTimeline().isEmpty)
        _ = try await imported.importEnvelope(try await store.exportEnvelope())
        #expect(try await imported.nightSourceTimeline() == (try await store.nightSourceTimeline()))
        #expect(try await allCycles(imported) == expected)

        _ = try await imported.purgeWhoopData(retainingEventKinds: [])
        #expect(try await imported.nightSourceTimeline().isEmpty)
        _ = try await store.deleteAllRows()
        #expect(try await store.nightSourceTimeline().isEmpty)
        #expect(try await allCycles(store).isEmpty)
    }
}
