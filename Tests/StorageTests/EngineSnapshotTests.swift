import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
@Suite("引擎快照读写", .serialized)
struct EngineSnapshotTests {

    // MARK: - 夹具

    private func makeContainer() throws -> ModelContainer {
        try VitalsSchema.container(inMemory: true)
    }

    /// 直接从底层上下文数快照行，不经 `loadEngineSnapshot()`——幂等性要看行数，
    /// 不能靠被测方法自己说。
    private func snapshotRows(in container: ModelContainer) throws -> [EngineStateRecord] {
        let key = EngineStateRecord.snapshotFeatureKey
        return try ModelContext(container).fetch(FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.featureKey == key }
        ))
    }

    // MARK: - 读写

    @Test("没有快照时返回 nil")
    func loadWithoutSnapshotIsNil() async throws {
        let store = VitalsStore(modelContainer: try makeContainer())
        #expect(try await store.loadEngineSnapshot() == nil)
    }

    @Test("保存后读回同样的数据与引擎版本")
    func saveThenLoad() async throws {
        let store = VitalsStore(modelContainer: try makeContainer())
        let payload = Data(#"{"lastDayIndex":41,"lastCycleID":"c41"}"#.utf8)
        try await store.saveEngineSnapshot(
            payload, engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 41 * 86_400)
        )
        let loaded = try #require(try await store.loadEngineSnapshot())
        #expect(loaded.data == payload)
        #expect(loaded.engineVersion == "2.0.0")
    }

    @Test("重复保存只留一行，读回的是最后一次的数据、版本与时刻；四个遗留列保持默认值")
    func repeatedSaveIsIdempotent() async throws {
        let container = try makeContainer()
        let store = VitalsStore(modelContainer: container)
        try await store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 100)
        )
        try await store.saveEngineSnapshot(
            Data([0x02, 0x03]), engineVersion: "2.1.0", at: Date(timeIntervalSince1970: 200)
        )

        let rows = try snapshotRows(in: container)
        #expect(rows.count == 1)
        let row = try #require(rows.first)
        #expect(row.payload == Data([0x02, 0x03]))
        #expect(row.engineVersion == "2.1.0")
        #expect(row.updatedAt == Date(timeIntervalSince1970: 200))
        // R-15-2：快照只用 payload，V1 的四个矩阵列对快照行是遗留列，保持默认值。
        #expect(row.mean == [])
        #expect(row.covariance == [])
        #expect(row.degreesOfFreedom == 0)
        #expect(row.scale == 0)

        let loaded = try #require(try await store.loadEngineSnapshot())
        #expect(loaded.data == Data([0x02, 0x03]))
        #expect(loaded.engineVersion == "2.1.0")
    }

    @Test("普通特征行与快照行互不干扰：读快照不会拿到特征行，写快照不会动特征行")
    func featureRowsAreUntouched() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // 特征行的 updatedAt 故意比后面的快照晚：若 load 不按 featureKey 过滤而按
        // updatedAt 取最新，第一处断言就红。
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "2.0.0",
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 12, scale: 0.0225,
            updatedAt: Date(timeIntervalSince1970: 5_000)
        ))
        try context.save()
        let store = VitalsStore(modelContainer: container)

        #expect(try await store.loadEngineSnapshot() == nil)

        try await store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 100)
        )
        let all = try ModelContext(container).fetch(FetchDescriptor<EngineStateRecord>())
        #expect(all.count == 2)
        let feature = try #require(all.first { $0.featureKey == "lnRMSSD" })
        #expect(feature.mean == [3.9])
        #expect(feature.updatedAt == Date(timeIntervalSince1970: 5_000))
        #expect(feature.payload == Data())
        let loaded = try #require(try await store.loadEngineSnapshot())
        #expect(loaded.data == Data([0x01]))
    }

    // MARK: - 与作废的关系（不改 invalidateDerivedState 的语义，只把它钉死）

    @Test("作废某周期起的派生状态时，覆盖到该周期的快照一并删除")
    func invalidateRemovesCoveringSnapshot() async throws {
        let store = VitalsStore(modelContainer: try makeContainer())
        // 快照最后处理到周期开始 = 900 的那一天
        try await store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 900)
        )
        // 周期开始 = 800 的观测被来源重算，从 800 起作废
        let removed = try await store.invalidateDerivedState(
            fromCycleStart: Date(timeIntervalSince1970: 800)
        )
        #expect(removed == 1)
        #expect(try await store.loadEngineSnapshot() == nil)
    }

    @Test("作废起点晚于快照最后处理的周期时，快照保留")
    func invalidateKeepsEarlierSnapshot() async throws {
        let store = VitalsStore(modelContainer: try makeContainer())
        try await store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 700)
        )
        let removed = try await store.invalidateDerivedState(
            fromCycleStart: Date(timeIntervalSince1970: 800)
        )
        #expect(removed == 0)
        let loaded = try #require(try await store.loadEngineSnapshot())
        #expect(loaded.data == Data([0x01]))
    }

    @Test("快照最后处理的周期恰好就是作废起点时，快照也删——那一天本身要重放")
    func invalidateBoundaryIsInclusive() async throws {
        let store = VitalsStore(modelContainer: try makeContainer())
        try await store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 800)
        )
        let removed = try await store.invalidateDerivedState(
            fromCycleStart: Date(timeIntervalSince1970: 800)
        )
        #expect(removed == 1)
        #expect(try await store.loadEngineSnapshot() == nil)
    }

    // MARK: - 其它派生状态行（阶段 3 Task 11：_ageLag / _bodyShape / _ageWeekly）

    @Test("saveState / loadState 按 featureKey 读写：没存过为 nil、重复保存只留一行、与 _snapshot 行互不干扰")
    func stateRowsAreKeyedAndIdempotent() async throws {
        let container = try makeContainer()
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.loadState(featureKey: "_ageLag") == nil)

        try await store.saveState(featureKey: "_ageLag", payload: Data("lag-1".utf8), engineVersion: "3.0.0", at: Date(timeIntervalSince1970: 100))
        try await store.saveState(featureKey: "_ageLag", payload: Data("lag-2".utf8), engineVersion: "3.0.1", at: Date(timeIntervalSince1970: 200))
        try await store.saveState(featureKey: "_bodyShape", payload: Data("body".utf8), engineVersion: "3.0.0", at: Date(timeIntervalSince1970: 100))
        try await store.saveEngineSnapshot(Data("snap".utf8), engineVersion: "2.1.0", at: Date(timeIntervalSince1970: 300))

        let lag = try #require(try await store.loadState(featureKey: "_ageLag"))
        #expect(lag.data == Data("lag-2".utf8))
        #expect(lag.engineVersion == "3.0.1")
        #expect(try await store.loadState(featureKey: "_bodyShape")?.data == Data("body".utf8))
        #expect(try await store.loadEngineSnapshot()?.data == Data("snap".utf8))
        let key = "_ageLag"
        let rows = try ModelContext(container).fetch(FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey == key }))
        #expect(rows.count == 1)
        #expect(rows.first?.updatedAt == Date(timeIntervalSince1970: 200))
        #expect(try ModelContext(container).fetchCount(FetchDescriptor<EngineStateRecord>()) == 3)
    }
}
