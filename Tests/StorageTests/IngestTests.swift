import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行。SwiftData 内存容器并发创建会段错误，见 Task 8 的结论。
@Suite("幂等 ingest 与重放", .serialized)
struct IngestTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func recovery(
        cycle: String, updatedAt: TimeInterval, hrv: Double
    ) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID("s-\(cycle)"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: hrv,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    private func cycle(_ id: String, startEpoch: TimeInterval, updatedAt: TimeInterval) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startEpoch),
            end: Date(timeIntervalSince1970: startEpoch + 86400),
            timezoneOffset: 0, strain: 12,
            scoreState: .scored, updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    @Test("首次写入返回 inserted")
    func firstIngestInserts() async throws {
        let store = try makeStore()
        let outcome = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        #expect(outcome == .inserted)
    }

    @Test("重复写入同一版本返回 unchanged，不产生第二条")
    func duplicateIngestIsNoOp() async throws {
        let store = try makeStore()
        let record = recovery(cycle: "1", updatedAt: 100, hrv: 61)
        _ = try await store.ingest(recovery: record, fetchedAt: Date(timeIntervalSince1970: 200))
        let second = try await store.ingest(recovery: record, fetchedAt: Date(timeIntervalSince1970: 300))

        #expect(second == .unchanged)
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.hrvRMSSD == 61)
    }

    @Test("来源更新更晚时覆盖并报告旧版本时刻")
    func laterUpdateReplaces() async throws {
        let store = try makeStore()
        _ = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        // 用户编辑了睡眠，WHOOP 重算 recovery
        let outcome = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 500, hrv: 58),
            fetchedAt: Date(timeIntervalSince1970: 600)
        )

        #expect(outcome == .replaced(previousUpdatedAt: Date(timeIntervalSince1970: 100)))
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.hrvRMSSD == 58)
    }

    @Test("来源更新更早时忽略，防乱序响应写坏数据")
    func earlierUpdateIsIgnored() async throws {
        let store = try makeStore()
        _ = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 500, hrv: 58),
            fetchedAt: Date(timeIntervalSince1970: 600)
        )
        let outcome = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61),
            fetchedAt: Date(timeIntervalSince1970: 700)
        )

        #expect(outcome == .unchanged)
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.hrvRMSSD == 58)
    }

    @Test("覆盖后作废该日之后的引擎状态，触发重放")
    func replaceInvalidatesDownstreamState() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)

        // 先放一个比该周期更晚的引擎状态
        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 900)
        ))
        try context.save()

        _ = try await store.ingest(
            cycle: cycle("1", startEpoch: 800, updatedAt: 100),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        let removed = try await store.invalidateDerivedState(
            fromCycleStart: Date(timeIntervalSince1970: 800)
        )
        #expect(removed == 1)
    }

    @Test("按时间范围取回周期，按开始时间升序")
    func fetchCyclesInRange() async throws {
        let store = try makeStore()
        for index in 0..<3 {
            _ = try await store.ingest(
                cycle: cycle("\(index)", startEpoch: TimeInterval(index) * 86400, updatedAt: 100),
                fetchedAt: Date(timeIntervalSince1970: 200)
            )
        }
        let fetched = try await store.cycles(
            from: Date(timeIntervalSince1970: 0),
            to: Date(timeIntervalSince1970: 2 * 86400)
        )
        #expect(fetched.map(\.cycleID) == [CycleID("0"), CycleID("1")])
    }

    @Test("observationCount(kind:before:)：只数该种类、observedAt 严格早于界限的行")
    func observationCountBefore() async throws {
        let store = try makeStore()
        for index in 0..<3 {
            _ = try await store.ingest(
                cycle: cycle("\(index)", startEpoch: TimeInterval(index) * 86400, updatedAt: 100),
                fetchedAt: Date(timeIntervalSince1970: 200)
            )
        }
        _ = try await store.ingest(recovery: recovery(cycle: "0", updatedAt: 10, hrv: 61), fetchedAt: Date(timeIntervalSince1970: 200))
        #expect(try await store.observationCount(kind: .cycle, before: Date(timeIntervalSince1970: 0)) == 0)
        #expect(try await store.observationCount(kind: .cycle, before: Date(timeIntervalSince1970: 86400)) == 1)
        #expect(try await store.observationCount(kind: .cycle, before: .distantFuture) == 3)
        #expect(try await store.observationCount(kind: .recovery, before: .distantFuture) == 1)
    }

    @Test("PENDING 的 recovery 也落盘，供后续覆盖")
    func pendingIsPersisted() async throws {
        let store = try makeStore()
        let pending = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil,
            spo2Percentage: nil, skinTempCelsius: nil,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        _ = try await store.ingest(recovery: pending, fetchedAt: Date(timeIntervalSince1970: 200))
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.scoreState == .pendingScore)
    }

    @Test("批量取 recovery：只返回有记录的周期，按 cycleID 键控，覆盖后拿到新版本")
    func recoveriesForCyclesReturnsOnlyStoredOnes() async throws {
        let store = try makeStore()
        _ = try await store.ingest(recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61), fetchedAt: Date(timeIntervalSince1970: 200))
        _ = try await store.ingest(recovery: recovery(cycle: "2", updatedAt: 100, hrv: 58), fetchedAt: Date(timeIntervalSince1970: 200))
        _ = try await store.ingest(recovery: recovery(cycle: "2", updatedAt: 300, hrv: 55), fetchedAt: Date(timeIntervalSince1970: 400))
        // 库里还有一条没被请求的周期 "9"：去掉 `ids.contains` 过滤就会把它带出来。
        _ = try await store.ingest(recovery: recovery(cycle: "9", updatedAt: 100, hrv: 50), fetchedAt: Date(timeIntervalSince1970: 200))

        let found = try await store.recoveries(forCycles: [CycleID("1"), CycleID("2"), CycleID("3")])
        #expect(Set(found.keys) == [CycleID("1"), CycleID("2")])
        #expect(found[CycleID("1")]?.hrvRMSSD == 61)
        #expect(found[CycleID("2")]?.hrvRMSSD == 55)
        #expect(found[CycleID("2")]?.updatedAt == Date(timeIntervalSince1970: 300))
    }

    @Test("批量取 recovery：空请求返回空字典，不查库也不抛")
    func recoveriesForNoCyclesIsEmpty() async throws {
        let store = try makeStore()
        _ = try await store.ingest(recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61), fetchedAt: Date(timeIntervalSince1970: 200))
        #expect(try await store.recoveries(forCycles: []).isEmpty)
    }

    @Test("结算记录 upsert 同一周期只留一条")
    func settlementUpsert() async throws {
        let store = try makeStore()
        let provisional = DailySettlementSnapshot(
            cycleID: "1", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.0, microlivesLower: 0, microlivesUpper: 2,
            baselineAgeLower: 35, baselineAgeUpper: 39, statusTier: 1,
            contextLabels: [], headline: "h", advice: "a",
            dataQuality: .partial, isProvisional: true
        )
        try await store.upsertSettlement(provisional)

        var final = provisional
        final.isProvisional = false
        final.microlives = 1.5
        final.dataQuality = .complete
        try await store.upsertSettlement(final)

        let latest = try await store.latestSettlement()
        #expect(latest?.microlives == 1.5)
        #expect(latest?.isProvisional == false)
        #expect(try await store.settlementCount() == 1)
    }

    @Test("最新结算按结算时刻取，不按周期号")
    func latestSettlementByTime() async throws {
        let store = try makeStore()
        for (index, settledAt) in [(0, 500.0), (1, 300.0)] {
            try await store.upsertSettlement(DailySettlementSnapshot(
                cycleID: "\(index)", sleepID: "s",
                sourceUpdatedAt: Date(timeIntervalSince1970: 0),
                settledAt: Date(timeIntervalSince1970: settledAt),
                microlives: Double(index), microlivesLower: 0, microlivesUpper: 0,
                baselineAgeLower: 0, baselineAgeUpper: 0, statusTier: 0,
                contextLabels: [], headline: "", advice: "",
                dataQuality: .complete, isProvisional: false
            ))
        }
        #expect(try await store.latestSettlement()?.cycleID == "0")
    }

    @Test("事件日志追加写")
    func appendEvent() async throws {
        let store = try makeStore()
        try await store.appendEvent(
            cycleID: "1", kind: "settlement", detail: Data(#"{"x":1}"#.utf8),
            at: Date(timeIntervalSince1970: 100)
        )
        try await store.appendEvent(
            cycleID: "1", kind: "randomization", detail: Data(),
            at: Date(timeIntervalSince1970: 200)
        )
        #expect(try await store.eventCount() == 2)
    }
}
