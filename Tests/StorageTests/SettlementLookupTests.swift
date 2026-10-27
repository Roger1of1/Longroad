import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
///
/// 承接清单 I2：编排器需要的是「本周期的结算」，`latestSettlement()` 给的是
/// 「最新结算的那一行」。回填 90 天时先结算 N 再结算 N−1，两者就不是同一行。
@Suite("按周期查结算", .serialized)
struct SettlementLookupTests {

    // MARK: - 夹具

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func snapshot(
        cycle: String, settledAt: TimeInterval, microlives: Double
    ) -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: cycle, sleepID: "s-\(cycle)",
            sourceUpdatedAt: Date(timeIntervalSince1970: settledAt - 100),
            settledAt: Date(timeIntervalSince1970: settledAt),
            microlives: microlives,
            microlivesLower: microlives - 0.5, microlivesUpper: microlives + 0.5,
            baselineAgeLower: 35, baselineAgeUpper: 39, statusTier: 2,
            contextLabels: ["WEEKEND"], headline: "h-\(cycle)", advice: "a-\(cycle)",
            dataQuality: .complete, isProvisional: false
        )
    }

    // MARK: - 查询

    @Test("按周期号取回对应的结算，不受结算先后顺序影响")
    func lookupByCycleIgnoresSettlementOrder() async throws {
        let store = try makeStore()
        // 承接清单 I2 的失败场景：回填时先结算 N，再结算 N−1
        try await store.upsertSettlement(snapshot(cycle: "N", settledAt: 500, microlives: 1.0))
        try await store.upsertSettlement(snapshot(cycle: "N-1", settledAt: 700, microlives: 2.0))

        let forN = try #require(try await store.settlement(forCycle: CycleID("N")))
        #expect(forN.cycleID == "N")
        #expect(forN.microlives == 1.0)
        // 对照：latestSettlement 按结算时刻取，拿到的是 N−1——这正是编排器不能用它的原因。
        #expect(try await store.latestSettlement()?.cycleID == "N-1")
    }

    @Test("没有该周期的结算时返回 nil")
    func missingCycleIsNil() async throws {
        let store = try makeStore()
        try await store.upsertSettlement(snapshot(cycle: "N", settledAt: 500, microlives: 1.0))
        #expect(try await store.settlement(forCycle: CycleID("M")) == nil)
    }

    @Test("取回的快照与写入的 15 个字段逐字相等")
    func roundTripIsFieldExact() async throws {
        let store = try makeStore()
        let written = DailySettlementSnapshot(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "比实际 −3 岁", advice: "今天走 25 分钟",
            // .unavailable：既不是 snapshot(of:) 的回退值 .partial，也不与其它三条
            // 测试用的 .complete/.partial 重合——单条测试就能分辨「映射」与「回退」
            // （审查发现 #3：原先写 .partial 与回退值同值，这一列没有牙齿）。
            dataQuality: .unavailable, isProvisional: true
        )
        try await store.upsertSettlement(written)
        let read = try #require(try await store.settlement(forCycle: CycleID("93845")))
        #expect(read == written)
    }

    /// Moved from the V2 → V3 migration tests (removed on 27 October 2026): the 28-field mapping of `snapshot(of:)`.
    @Test("结算快照 28 字段（原 15 + 新 13）往返：写入与取回逐字段相等，取值全部取非默认值")
    func roundTripsAllTwentyEightFields() async throws {
        let store = try makeStore()
        let written = DailySettlementSnapshot(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "比实际 −3 岁", advice: "今天走 25 分钟",
            dataQuality: .unavailable, isProvisional: true,
            ageDelta: -3.2, ageDisplayDelta: -3, ageIsCalibrating: false,
            ageLine: "比实际 −3 岁 (32–36)", ageWeekIndex: 138,
            statusAdjustmentYears: -0.2, microlivesSleepComponent: 0.8,
            microlivesStepsComponent: 0.7, microlivesIsEvaluable: false,
            ladderPayload: Data(#"{"stepKnots":[0,4000]}"#.utf8),
            hasSleepRecord: true, watchWornYesterday: false, ageEngineVersion: "3.0.0"
        )
        try await store.upsertSettlement(written)
        let read = try #require(try await store.settlement(forCycle: CycleID("93845")))
        #expect(read == written)
    }

    @Test("同一周期被覆盖后，按周期取到的是最新的一份，且仍只有一行")
    func upsertThenLookupReturnsLatestVersion() async throws {
        let store = try makeStore()
        var provisional = snapshot(cycle: "N", settledAt: 500, microlives: 1.0)
        provisional.isProvisional = true
        provisional.dataQuality = .partial
        try await store.upsertSettlement(provisional)

        var final = provisional
        final.isProvisional = false
        final.dataQuality = .complete
        final.microlives = 1.5
        final.settledAt = Date(timeIntervalSince1970: 600)
        try await store.upsertSettlement(final)

        let read = try #require(try await store.settlement(forCycle: CycleID("N")))
        #expect(read == final)
        #expect(try await store.rowCounts()["DailySettlement"] == 1)
    }

    @Test("settlements(from:to:) 按 settledAt 落在 [from, to) 区间内取，升序排列——供 28 天滚动均值与周更输入")
    func settlementsRangeQueryIsAscendingBySettledAt() async throws {
        let store = try makeStore()
        try await store.upsertSettlement(snapshot(cycle: "late", settledAt: 3_000, microlives: 3))
        try await store.upsertSettlement(snapshot(cycle: "early", settledAt: 1_000, microlives: 1))
        try await store.upsertSettlement(snapshot(cycle: "outside", settledAt: 9_000, microlives: 9))

        let range = try await store.settlements(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 5_000)
        )
        #expect(range.map(\.cycleID) == ["early", "late"])
    }

    @Test("结算行与事件一次存（阶段 7 Task 19 风险名单审查第 2 条）：decide 读到这一周期此刻的事件、已有结算行与最新一行；抛错时两样都不落；成功时同在")
    func settlementAndEventsInOneStep() async throws {
        let store = try makeStore()
        let first = snapshot(cycle: "N", settledAt: 500, microlives: 1.0)
        try await store.upsertSettlement(first)
        try await store.upsertSettlement(snapshot(cycle: "N-1", settledAt: 400, microlives: 0.5))
        try await store.appendEvent(cycleID: "N", kind: "report", detail: Data("a".utf8), at: Date(timeIntervalSince1970: 500))
        try await store.appendEvent(cycleID: "M", kind: "report", detail: Data("m".utf8), at: Date(timeIntervalSince1970: 500))

        await #expect(throws: CocoaError.self) {
            try await store.upsertSettlement(cycleID: "N", reading: ["report"], at: Date(timeIntervalSince1970: 600)) { _, _, _ in
                throw CocoaError(.coderInvalidValue)
            }
        }
        #expect(try await store.settlement(forCycle: CycleID("N")) == first)
        #expect(try await store.events(kind: "report", cycleIDs: ["N"]).count == 1)

        let next = snapshot(cycle: "N", settledAt: 600, microlives: 3.0)
        let written = try await store.upsertSettlement(cycleID: "N", reading: ["report", "shown"], at: Date(timeIntervalSince1970: 600)) {
            existing, current, latest in
            #expect(existing["report"]?.map(\.detail) == [Data("a".utf8)], "只读这一周期")
            #expect(existing["shown"]?.isEmpty == true)
            #expect(current == first && latest == first)
            return (next, [(kind: "report", detail: Data("b".utf8))])
        }
        #expect(written.settlement == next && written.events.count == 1)
        #expect(try await store.settlement(forCycle: CycleID("N")) == next)
        #expect(try await store.rowCounts()["DailySettlement"] == 2)
        #expect(try await store.events(kind: "report", cycleIDs: ["N"]).map(\.detail) == [Data("a".utf8), Data("b".utf8)])
    }
}
