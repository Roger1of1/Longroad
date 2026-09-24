import Foundation
import SwiftData
import Testing
@testable import Storage

/// 实验单元表（V4，阶段 4 Task 8）：按 `unitID` upsert、按 `plannedStart` 区间与按会话取。
/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
@Suite("实验单元表（V4）", .serialized)
struct ExperimentUnitStoreTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// 会话 `session` 的第 `k` 个读段；`payload` 只是不透明字节（Storage 不解码）。
    private func unit(
        _ session: String, _ k: Int, start: TimeInterval, payload: String = "planned", updatedAt: TimeInterval = 100
    ) -> ExperimentUnitSnapshot {
        ExperimentUnitSnapshot(
            unitID: "\(session)#\(k)", sessionID: session, readingIndex: k, cycleID: "cycle-\(session)",
            plannedStart: Date(timeIntervalSince1970: start), payload: Data(payload.utf8),
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    @Test("upsert 按 unitID 幂等：同一批再写一遍不加行；改写某个单元只动那一行")
    func upsertIsIdempotentByUnitID() async throws {
        let store = try makeStore()
        // 一场会话四个读段（同一 sessionID）：按 sessionID 合并的实现会把它们压成一行。
        let planned = (0..<4).map { unit("A", $0, start: 1_000 + Double($0) * 3_300) }
        try await store.upsertExperimentUnits(planned)
        try await store.upsertExperimentUnits(planned)
        #expect(try await store.experimentUnits(sessionID: "A") == planned)

        // 结束时改写读段 1（payload 与 updatedAt 变了）：仍是四行，只有读段 1 变。
        var ended = planned
        ended[1] = unit("A", 1, start: planned[1].plannedStart.timeIntervalSince1970, payload: "ended", updatedAt: 200)
        try await store.upsertExperimentUnits([ended[1]])
        #expect(try await store.experimentUnits(sessionID: "A") == ended)

        // 批内同 unitID 两条：后一条为准，仍只有一行。
        let later = unit("A", 2, start: planned[2].plannedStart.timeIntervalSince1970, payload: "rated", updatedAt: 300)
        try await store.upsertExperimentUnits([ended[2], later])
        let rows = try await store.experimentUnits(sessionID: "A")
        try #require(rows.count == 4)
        #expect(rows[2] == later)

        // 空批什么也不做。
        try await store.upsertExperimentUnits([])
        #expect(try await store.experimentUnits(from: .distantPast, to: .distantFuture).count == 4)
    }

    @Test("按 plannedStart 区间查询升序：左闭右开，乱序写入照样按时间排，跨会话混排")
    func rangeQueryIsSortedByPlannedStart() async throws {
        let store = try makeStore()
        // 两场会话交错写入（B 在 A 之前开始）；时间序与写入序、字母序都不同。
        let a0 = unit("A", 0, start: 5_000)
        let a1 = unit("A", 1, start: 8_300)
        let b0 = unit("B", 0, start: 1_000)
        let b1 = unit("B", 1, start: 4_000)
        let c0 = unit("C", 0, start: 20_000)
        try await store.upsertExperimentUnits([a1, c0, b0])
        try await store.upsertExperimentUnits([a0, b1])

        #expect(try await store.experimentUnits(from: .distantPast, to: .distantFuture) == [b0, b1, a0, a1, c0])
        // 左闭右开：恰在 from 的在内，恰在 to 的不在。
        #expect(try await store.experimentUnits(
            from: Date(timeIntervalSince1970: 4_000), to: Date(timeIntervalSince1970: 8_300)
        ) == [b1, a0])
        #expect(try await store.experimentUnits(
            from: Date(timeIntervalSince1970: 30_000), to: Date(timeIntervalSince1970: 40_000)
        ).isEmpty)
        // 按会话取：读段序号升序，只含该会话。
        #expect(try await store.experimentUnits(sessionID: "B") == [b0, b1])
        #expect(try await store.experimentUnits(sessionID: "Z").isEmpty)
    }
}
