import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
@Suite("场景快照存取", .serialized)
struct SceneSnapshotStoreTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func snapshot(cycle: String, generatedAt: TimeInterval, reason: String = "settlement") -> SceneSnapshotSnapshot {
        SceneSnapshotSnapshot(
            cycleID: cycle, generatedAt: Date(timeIntervalSince1970: generatedAt),
            reason: reason, payload: Data("payload-\(cycle)".utf8)
        )
    }

    @Test("写入一行场景快照，读回逐字段相等")
    func saveAndReadBack() async throws {
        let store = try makeStore()
        let written = snapshot(cycle: "93845", generatedAt: 1_000, reason: "settlement")
        try await store.saveSceneSnapshot(written)
        let read = try #require(try await store.latestSceneSnapshot())
        #expect(read == written)
    }

    @Test("最新场景快照按 generatedAt，不按写入顺序")
    func latestByGeneratedAtNotWriteOrder() async throws {
        let store = try makeStore()
        // 故意乱序写入：先写"更晚"的一条，再写"更早"的一条。
        try await store.saveSceneSnapshot(snapshot(cycle: "later", generatedAt: 2_000))
        try await store.saveSceneSnapshot(snapshot(cycle: "earlier", generatedAt: 1_000))
        #expect(try await store.latestSceneSnapshot()?.cycleID == "later")
    }

    @Test("场景快照追加并只保留最近 keepSceneSnapshots 行，其余按 generatedAt 从旧到新删除")
    func trimmedCountIsExactlyTheLimit() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let total = VitalsStore.keepSceneSnapshots + 5
        for index in 0..<total {
            try await store.saveSceneSnapshot(snapshot(cycle: "c\(index)", generatedAt: TimeInterval(index)))
        }
        let context = ModelContext(container)
        let remaining = try context.fetch(FetchDescriptor<SceneSnapshotRecord>())
        #expect(remaining.count == VitalsStore.keepSceneSnapshots)
        // 剩下的都是最近写入的那些（cycleID 从 "c5" 到 "c<total-1>"）。
        let remainingIDs = Set(remaining.map(\.cycleID))
        let expectedIDs = Set((5..<total).map { "c\($0)" })
        #expect(remainingIDs == expectedIDs)
    }

    @Test("没有任何场景快照时返回 nil")
    func noSnapshotIsNil() async throws {
        let store = try makeStore()
        #expect(try await store.latestSceneSnapshot() == nil)
    }
}
