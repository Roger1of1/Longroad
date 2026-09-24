import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
/// 这里还多一层：落盘的库放在临时目录，同一进程里并行开关 SQLite 文件更容易撞上
/// SwiftData 的段错误。
///
/// 这组测试是承接清单第四节最后一行「加 V2 时必须同时加真实迁移测试」的落点。
/// 「真实」的前提是 V1 的 `EngineStateRecord` 是冻结的 7 列嵌套类
/// （`VitalsSchema.V1.EngineStateRecord`），V2 的是 8 列嵌套类
/// （`VitalsSchema.V2.EngineStateRecord`，顶层 `EngineStateRecord` 是它的别名）——
/// 同一个类在两版都列会抛 `Duplicate version checksums detected`（R-15-1 实测）。
/// `onlyEngineStateGainsPayload` 与 `nestedClassesShareEntityName` 守的就是这两点。
@Suite("Schema V1 → V2 迁移", .serialized)
struct SchemaMigrationTests {

    // MARK: - 夹具

    /// 每条测试一个独立的临时目录，用完即删。文件名与生产一致（`default.store`）。
    private func makeStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchemaMigrationTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
    }

    private func removeStore(at storeURL: URL) {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    /// 用 V1 的 Schema（不带迁移计划、不带 V2）在 `storeURL` 建库，写一条引擎状态与
    /// 一条原始观测。SwiftData 没有显式 close：容器与上下文随函数返回被释放，
    /// 就是关库；下一次打开就是一次真正的「旧库被新版本 app 打开」。
    private func seedV1Store(at storeURL: URL) throws {
        let schema = Schema(versionedSchema: VitalsSchema.V1.self)
        let configuration = ModelConfiguration(
            schema: schema, url: storeURL, cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(VitalsSchema.V1.EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25],
            degreesOfFreedom: 12, scale: 0.0225,
            updatedAt: Date(timeIntervalSince1970: 900)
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

    @Test("迁移计划按序含 V1、V2、V3、V4，V1→V2 那一段是轻量迁移（当前生产 schema 是 V4，见 SchemaMigrationV4Tests）")
    func planDeclaresV1ToV2() throws {
        #expect(VitalsSchema.V2.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(
            VitalsSchema.MigrationPlan.schemas.map { $0.versionIdentifier }
                == [Schema.Version(1, 0, 0), Schema.Version(2, 0, 0), Schema.Version(3, 0, 0), Schema.Version(4, 0, 0)]
        )
        #expect(VitalsSchema.MigrationPlan.stages.count == 3)
        let stage = try #require(VitalsSchema.MigrationPlan.stages.first)
        guard case .lightweight(let fromVersion, let toVersion) = stage else {
            Issue.record("V1 → V2 应当是轻量迁移，实际是 \(stage)")
            return
        }
        #expect(fromVersion.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(toVersion.versionIdentifier == Schema.Version(2, 0, 0))
        // 已知的覆盖空白：实测 `stages` 为空时 SwiftData 也会靠 Core Data 自动推断完成
        // 加列，所以这条只能证明阶段被**声明**了，证明不了它在起作用。真正的牙齿在
        // `onlyEngineStateGainsPayload` 与 `v1StoreMigratesToV2`（旧行数据）、
        // 以及 `v1StoreMigratesToV2` 里对 `container.migrationPlan` 的断言（接线本身）。
        // V2 → V3 那一段的同款断言在 `SchemaMigrationV3Tests.planDeclaresV2ToV3`。
    }

    @Test("V1 与 V2 的嵌套类实体名都是 EngineStateRecord——改名成 EngineStateRecordV1 会让旧行全丢")
    func nestedClassesShareEntityName() {
        // SwiftData 的实体名 = 类的简单名。磁盘上 V1 库的实体叫 "EngineStateRecord"，
        // V1 的快照类若叫别的名字，迁移会被当成「删一个实体、加一个实体」（R-15-1）。
        #expect(Schema.entityName(for: VitalsSchema.V1.EngineStateRecord.self) == "EngineStateRecord")
        #expect(Schema.entityName(for: VitalsSchema.V2.EngineStateRecord.self) == "EngineStateRecord")
        #expect(Schema.entityName(for: EngineStateRecord.self) == "EngineStateRecord")
    }

    @Test("V1 与 V2 的实体集合相同（5 个），只有 EngineStateRecord 的列不同：V1 是阶段 1 的 7 列，V2 多一列 payload")
    func onlyEngineStateGainsPayload() throws {
        let v1 = Schema(versionedSchema: VitalsSchema.V1.self)
        let v2 = Schema(versionedSchema: VitalsSchema.V2.self)
        #expect(v1.entities.map(\.name).sorted() == v2.entities.map(\.name).sorted())
        #expect(v2.entities.count == 5)

        let v1Engine = try #require(v1.entitiesByName["EngineStateRecord"])
        let v2Engine = try #require(v2.entitiesByName["EngineStateRecord"])
        let v1Columns = Set(v1Engine.attributesByName.keys)
        let v2Columns = Set(v2Engine.attributesByName.keys)
        // 逐字写死阶段 1 的 7 列：V1 是冻结布局，任何人往里加列都要在这里红一次。
        #expect(v1Columns == [
            "featureKey", "engineVersion", "mean", "covariance",
            "degreesOfFreedom", "scale", "updatedAt",
        ])
        #expect(v2Columns == v1Columns.union(["payload"]))
    }

    // MARK: - 真实迁移

    @Test("V1 落盘的库用生产工厂（当前 schema + 迁移计划）打开：两条记录都在，旧行的 payload 是空 Data")
    func v1StoreMigratesToV2() throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try seedV1Store(at: storeURL)

        let container = try VitalsSchema.container(at: storeURL)
        // 生产工厂永远迁到**当前**schema，不是定死的 V2——V3 落地后这里变成 3.0.0，
        // 但 V1 → V2 那一段（EngineStateRecord 补 payload）仍然要经过，接下来的断言不变。
        #expect(container.schema.version == VitalsSchema.schema.version)
        // 容器确实挂着生产的迁移计划：删掉 container(configuration:) 里的 migrationPlan 这里先红。
        // （旧行数据与 payload 默认值那几句抓不住这个变异——实测 SwiftData 就算不传
        // migrationPlan 也会靠 Core Data 自动推断补上这一列，见 VitalsSchema 的注释。）
        let plan = try #require(container.migrationPlan)
        #expect(ObjectIdentifier(plan) == ObjectIdentifier(VitalsSchema.MigrationPlan.self))
        let context = ModelContext(container)

        let states = try context.fetch(FetchDescriptor<EngineStateRecord>())
        #expect(states.count == 1)
        let state = try #require(states.first)
        #expect(state.featureKey == "lnRMSSD")
        #expect(state.engineVersion == "1.0.0")
        #expect(state.mean == [3.9])
        #expect(state.covariance == [0.25])
        #expect(state.degreesOfFreedom == 12)
        #expect(state.scale == 0.0225)
        #expect(state.updatedAt == Date(timeIntervalSince1970: 900))
        // 旧行没有这一列，轻量迁移用模型默认值补上：空 Data，不是 nil、不是崩溃。
        #expect(state.payload == Data())

        let observations = try context.fetch(FetchDescriptor<RawObservation>())
        #expect(observations.count == 1)
        let observation = try #require(observations.first)
        #expect(observation.kind == ObservationKind.recovery.rawValue)
        #expect(observation.externalID == "93845")
        #expect(observation.payload == Data(#"{"a":1}"#.utf8))
        #expect(observation.observedAt == Date(timeIntervalSince1970: 1_000))
        #expect(observation.fetchedAt == Date(timeIntervalSince1970: 2_000))
        #expect(observation.sourceUpdatedAt == Date(timeIntervalSince1970: 1_500))
    }

    @Test("迁移后的库能经 VitalsStore 写入并读回引擎快照，且不影响迁过来的旧行")
    func migratedStoreAcceptsSnapshot() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try seedV1Store(at: storeURL)

        let container = try VitalsSchema.container(at: storeURL)
        let store = VitalsStore(modelContainer: container)
        let snapshotJSON = Data(#"{"lastDayIndex":3}"#.utf8)
        try await store.saveEngineSnapshot(
            snapshotJSON, engineVersion: "2.0.0",
            at: Date(timeIntervalSince1970: 3 * 86_400)
        )
        let loaded = try #require(try await store.loadEngineSnapshot())
        #expect(loaded.data == snapshotJSON)
        #expect(loaded.engineVersion == "2.0.0")

        let rows = try ModelContext(container).fetch(FetchDescriptor<EngineStateRecord>())
        #expect(rows.count == 2)
        #expect(Set(rows.map(\.featureKey)) == ["_snapshot", "lnRMSSD"])
        let migrated = try #require(rows.first { $0.featureKey == "lnRMSSD" })
        #expect(migrated.payload == Data())
        #expect(migrated.mean == [3.9])
    }

    @Test("V2 的 EngineStateRecord 能把 payload 写入并读回")
    func payloadRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: EngineStateRecord.snapshotFeatureKey, engineVersion: "2.0.0",
            updatedAt: Date(timeIntervalSince1970: 0), payload: Data([0x7B, 0x7D])
        ))
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<EngineStateRecord>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.payload == Data([0x7B, 0x7D]))
        #expect(fetched.first?.featureKey == "_snapshot")
    }
}
