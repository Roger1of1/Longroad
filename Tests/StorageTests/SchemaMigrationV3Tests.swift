import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
///
/// 阶段 3 Task 10：`DailySettlement` 从 15 列扩到 28 列（V2 冻结、V3 新增 13 列），
/// 新增 `SceneSnapshotRecord`/`FocusSessionRecord`。这组测试是「加 V3 时必须同时加
/// 真实迁移测试」的落点，前提与 `SchemaMigrationTests`（V1→V2）完全同款：V2 的
/// `DailySettlement` 是冻结的嵌套类 `VitalsSchema.V2.DailySettlement`（15 列），V3 的是
/// `VitalsSchema.V3.DailySettlement`（28 列，顶层 `DailySettlement` 是它的别名）。
@Suite("Schema V2 → V3 迁移与结算 28 字段", .serialized)
struct SchemaMigrationV3Tests {

    // MARK: - 夹具

    private func makeStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchemaMigrationV3Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
    }

    private func removeStore(at storeURL: URL) {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    /// 用 V2 的 Schema（不带 V3、不带迁移计划）在 `storeURL` 建库，写一条 15 列的结算与
    /// 一条原始观测。下一次用生产工厂（V3 + 迁移计划）打开就是真实的「V2 库被新版本
    /// app 打开」。
    private func seedV2Store(at storeURL: URL) throws {
        let schema = Schema(versionedSchema: VitalsSchema.V2.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(VitalsSchema.V2.DailySettlement(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "比实际 −3 岁", advice: "今天走 25 分钟",
            dataQuality: DataQuality.partial.rawValue, isProvisional: true
        ))
        context.insert(RawObservation(
            kind: ObservationKind.recovery.rawValue, externalID: "93845",
            payload: Data(#"{"a":1}"#.utf8),
            observedAt: Date(timeIntervalSince1970: 1_000),
            fetchedAt: Date(timeIntervalSince1970: 2_000),
            sourceUpdatedAt: Date(timeIntervalSince1970: 1_500)
        ))
        try context.save()
    }

    // MARK: - 版本与计划

    @Test("当前 schema 是 V3（3.0.0），迁移计划最后一段是 V2→V3 轻量迁移")
    func planDeclaresV2ToV3() throws {
        #expect(VitalsSchema.V3.versionIdentifier == Schema.Version(3, 0, 0))
        #expect(VitalsSchema.schema.version == Schema.Version(3, 0, 0))
        #expect(VitalsSchema.MigrationPlan.stages.count == 2)
        let stage = try #require(VitalsSchema.MigrationPlan.stages.last)
        guard case .lightweight(let fromVersion, let toVersion) = stage else {
            Issue.record("V2 → V3 应当是轻量迁移，实际是 \(stage)")
            return
        }
        #expect(fromVersion.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(toVersion.versionIdentifier == Schema.Version(3, 0, 0))
    }

    @Test("V2 与 V3 的实体集合只差两张新表：V2 的 5 个都在 V3 里，V3 另有 SceneSnapshotRecord 与 FocusSessionRecord")
    func v3AddsTwoTablesAndExtendsSettlement() throws {
        let v2 = Schema(versionedSchema: VitalsSchema.V2.self)
        let v3 = Schema(versionedSchema: VitalsSchema.V3.self)
        #expect(v2.entities.count == 5)
        #expect(v3.entities.count == 7)
        let v2Names = Set(v2.entities.map(\.name))
        let v3Names = Set(v3.entities.map(\.name))
        #expect(v2Names.isSubset(of: v3Names))
        #expect(v3Names.subtracting(v2Names) == ["SceneSnapshotRecord", "FocusSessionRecord"])

        // DailySettlement：V2 冻结 15 列，V3 加 13 列，其余实体列数不变。
        let v2Settlement = try #require(v2.entitiesByName["DailySettlement"])
        let v3Settlement = try #require(v3.entitiesByName["DailySettlement"])
        let v2Columns = Set(v2Settlement.attributesByName.keys)
        let v3Columns = Set(v3Settlement.attributesByName.keys)
        #expect(v2Columns.count == 15)
        #expect(v3Columns.count == 28)
        #expect(v3Columns == v2Columns.union([
            "ageDelta", "ageDisplayDelta", "ageIsCalibrating", "ageLine", "ageWeekIndex",
            "statusAdjustmentYears", "microlivesSleepComponent", "microlivesStepsComponent",
            "microlivesIsEvaluable", "ladderPayload", "hasSleepRecord", "watchWornYesterday",
            "ageEngineVersion",
        ]))
    }

    // MARK: - 真实迁移

    @Test("V2 落盘的库用生产工厂（V3 schema + 迁移计划）打开：旧结算行与旧观测都在，新列为默认值")
    func v2StoreMigratesToV3() throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try seedV2Store(at: storeURL)

        let container = try VitalsSchema.container(at: storeURL)
        #expect(container.schema.version == Schema.Version(3, 0, 0))
        let plan = try #require(container.migrationPlan)
        #expect(ObjectIdentifier(plan) == ObjectIdentifier(VitalsSchema.MigrationPlan.self))
        let context = ModelContext(container)

        let settlements = try context.fetch(FetchDescriptor<DailySettlement>())
        #expect(settlements.count == 1)
        let settlement = try #require(settlements.first)
        // 原 15 列原样搬过来。
        #expect(settlement.cycleID == "93845")
        #expect(settlement.sleepID == "s1")
        #expect(settlement.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        #expect(settlement.settledAt == Date(timeIntervalSince1970: 200))
        #expect(settlement.microlives == 1.5)
        #expect(settlement.microlivesLower == 0.5)
        #expect(settlement.microlivesUpper == 2.5)
        #expect(settlement.baselineAgeLower == 35)
        #expect(settlement.baselineAgeUpper == 39)
        #expect(settlement.statusTier == 2)
        #expect(settlement.contextLabels == ["TRAVEL", "WEEKEND"])
        #expect(settlement.headline == "比实际 −3 岁")
        #expect(settlement.advice == "今天走 25 分钟")
        #expect(settlement.dataQuality == DataQuality.partial.rawValue)
        #expect(settlement.isProvisional == true)
        // 新 13 列是模型默认值，不是 nil、不是崩溃。
        #expect(settlement.ageDelta == 0)
        #expect(settlement.ageDisplayDelta == nil)
        #expect(settlement.ageIsCalibrating == true)
        #expect(settlement.ageLine == "校准中")
        #expect(settlement.ageWeekIndex == 0)
        #expect(settlement.statusAdjustmentYears == 0)
        #expect(settlement.microlivesSleepComponent == 0)
        #expect(settlement.microlivesStepsComponent == 0)
        #expect(settlement.microlivesIsEvaluable == true)
        #expect(settlement.ladderPayload == Data())
        #expect(settlement.hasSleepRecord == false)
        #expect(settlement.watchWornYesterday == false)
        #expect(settlement.ageEngineVersion == "")

        let observations = try context.fetch(FetchDescriptor<RawObservation>())
        #expect(observations.count == 1)
        #expect(observations.first?.externalID == "93845")
    }

    @Test("迁移后的库能经 VitalsStore 写入并读回 28 字段结算，不影响迁过来的旧行")
    func migratedStoreAcceptsSettlement() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try seedV2Store(at: storeURL)

        let container = try VitalsSchema.container(at: storeURL)
        let store = VitalsStore(modelContainer: container)
        try await store.upsertSettlement(DailySettlementSnapshot(
            cycleID: "new-cycle", sleepID: "new-sleep",
            sourceUpdatedAt: Date(timeIntervalSince1970: 9_000),
            settledAt: Date(timeIntervalSince1970: 9_100),
            microlives: 2.0, microlivesLower: 1.0, microlivesUpper: 3.0,
            baselineAgeLower: 30, baselineAgeUpper: 34, statusTier: 3,
            contextLabels: [], headline: "h", advice: "a",
            dataQuality: .complete, isProvisional: false,
            ageDelta: -2.4, ageDisplayDelta: -2, ageIsCalibrating: false,
            ageLine: "比实际 −2 岁 (33–37)", ageWeekIndex: 137,
            statusAdjustmentYears: 0.1, microlivesSleepComponent: 0.6,
            microlivesStepsComponent: 1.4, microlivesIsEvaluable: true,
            ladderPayload: Data(#"{"k":1}"#.utf8),
            hasSleepRecord: true, watchWornYesterday: true, ageEngineVersion: "3.0.0"
        ))
        let read = try #require(try await store.settlement(forCycle: CycleID("new-cycle")))
        #expect(read.ageDelta == -2.4)
        #expect(read.ageDisplayDelta == -2)
        #expect(read.ageLine == "比实际 −2 岁 (33–37)")
        #expect(read.ladderPayload == Data(#"{"k":1}"#.utf8))
        #expect(read.ageEngineVersion == "3.0.0")

        // 迁过来的旧行没受影响。
        let migrated = try #require(try await store.settlement(forCycle: CycleID("93845")))
        #expect(migrated.microlives == 1.5)
        #expect(migrated.ageEngineVersion == "")
        #expect(try await store.settlementCount() == 2)
    }

    // MARK: - 结算 28 字段往返

    @Test("结算快照 28 字段（原 15 + 新 13）往返：写入与取回逐字段相等，取值全部取非默认值")
    func settlementRoundTripsAllTwentyEightFields() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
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
}
