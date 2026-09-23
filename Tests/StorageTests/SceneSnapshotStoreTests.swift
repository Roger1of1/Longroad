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

    @Test("裁剪看得到本次还没 save 的那一行：新行最新 → 删最旧的一行；新行比已有的都旧 → 删的是它自己")
    func trimAccountsForTheUnsavedRow() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let keep = VitalsStore.keepSceneSnapshots
        for index in 1...keep {
            try await store.saveSceneSnapshot(snapshot(cycle: "c\(index)", generatedAt: TimeInterval(index * 10)))
        }

        // 第 keep+1 行最新：挤掉最旧的 c1。
        try await store.saveSceneSnapshot(snapshot(cycle: "newest", generatedAt: TimeInterval((keep + 1) * 10)))
        var remaining = Set(try ModelContext(container).fetch(FetchDescriptor<SceneSnapshotRecord>()).map(\.cycleID))
        #expect(remaining.count == keep)
        #expect(remaining.contains("newest"))
        #expect(!remaining.contains("c1"))

        // 再写一行比表里所有行都旧的：它排在第 keep+1 位，写进去又被裁掉，其余不动。
        try await store.saveSceneSnapshot(snapshot(cycle: "oldest", generatedAt: 1))
        remaining = Set(try ModelContext(container).fetch(FetchDescriptor<SceneSnapshotRecord>()).map(\.cycleID))
        #expect(remaining.count == keep)
        #expect(!remaining.contains("oldest"))
        #expect(remaining.contains("c2"))
        #expect(remaining.contains("newest"))
    }

    @Test("裁剪只取 generatedAt 一列：同一事务里被改写的既有行，没取的列（payload、reason、cycleID）照样落库、读回不被部分取回覆盖")
    func trimPartialFetchKeepsPendingUpdates() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let keep = VitalsStore.keepSceneSnapshots
        for index in 1...(keep + 2) {
            try await store.saveSceneSnapshot(snapshot(cycle: "c\(index)", generatedAt: TimeInterval(index * 10)))
        }
        // 表已满：改写中间一行（同 generatedAt、不同内容），同时触发裁剪。
        let rewritten = SceneSnapshotSnapshot(
            cycleID: "rewritten", generatedAt: Date(timeIntervalSince1970: 300),
            reason: "manual", payload: Data("new-payload".utf8)
        )
        try await store.saveSceneSnapshot(rewritten)
        // 再写一行新的挤出一行：此时被改写的行已保存，再经一次只取一列的裁剪。
        try await store.saveSceneSnapshot(snapshot(cycle: "newest", generatedAt: 100_000))
        let rows = try ModelContext(container).fetch(FetchDescriptor<SceneSnapshotRecord>())
        #expect(rows.count == keep)
        let row = try #require(rows.first { $0.generatedAt == Date(timeIntervalSince1970: 300) })
        #expect(SceneSnapshotSnapshot(row) == rewritten)
        // 同一个 store 读回也一样（actor 的 context 里那一行没有被部分取回覆盖）。
        let viaStore = try await store.exportEnvelope().sceneSnapshots.first { $0.generatedAt == Date(timeIntervalSince1970: 300) }
        #expect(viaStore?.payload == Data("new-payload".utf8))
        #expect(viaStore?.reason == "manual")
        #expect(viaStore?.cycleID == "rewritten")
    }

    @Test("没有任何场景快照时返回 nil")
    func noSnapshotIsNil() async throws {
        let store = try makeStore()
        #expect(try await store.latestSceneSnapshot() == nil)
    }
}
