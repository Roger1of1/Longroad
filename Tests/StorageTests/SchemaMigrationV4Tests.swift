import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
///
/// 阶段 4 Task 8：V4 = V3 全部 7 个模型原样共用 + 新表 `ExperimentUnitRecord`。这组测试是「加 V4 时必须同时加
/// 真实迁移测试」的落点，做法与 `SchemaMigrationV3Tests` 同款：用 V3 的 Schema（不带 V4、不带迁移计划）落盘一个
/// 7 张表都有数据的库、关掉，再用生产工厂（V4 + 迁移计划）打开。
@Suite("Schema V3 → V4 迁移与实验单元表", .serialized)
struct SchemaMigrationV4Tests {

    // MARK: - 夹具

    private func makeStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchemaMigrationV4Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
    }

    private func removeStore(at storeURL: URL) {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    /// 用 V3 的 Schema 在 `storeURL` 建库，7 张表各写一行（字段取非默认值），容器在函数返回时释放（等于「关闭」）。
    private func seedV3Store(at storeURL: URL) throws {
        let schema = Schema(versionedSchema: VitalsSchema.V3.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(RawObservation(
            kind: ObservationKind.recovery.rawValue, externalID: "93845",
            payload: Data(#"{"a":1}"#.utf8),
            observedAt: Date(timeIntervalSince1970: 1_000),
            fetchedAt: Date(timeIntervalSince1970: 2_000),
            sourceUpdatedAt: Date(timeIntervalSince1970: 1_500)
        ))
        context.insert(EngineStateRecord(
            featureKey: "_snapshot", engineVersion: "2.3.0", updatedAt: Date(timeIntervalSince1970: 3_000),
            payload: Data([0x01, 0x02])
        ))
        context.insert(EventLogEntry(
            recordedAt: Date(timeIntervalSince1970: 4_000), cycleID: "93845", kind: "engineRun", detail: Data("{}".utf8)
        ))
        context.insert(DailySettlement(
            cycleID: "93845", sleepID: "s1", settledAt: Date(timeIntervalSince1970: 5_000),
            microlives: 1.5, statusTier: 2, contextLabels: ["WEEKEND"], ageLine: "比实际 −3 岁 (35–39)", ageEngineVersion: "3.0.0"
        ))
        context.insert(JournalTag(
            cycleStart: Date(timeIntervalSince1970: 6_000), cycleEnd: Date(timeIntervalSince1970: 92_400),
            question: "Alcohol?", answeredYes: true, notes: "n"
        ))
        context.insert(SceneSnapshotRecord(
            cycleID: "93845", generatedAt: Date(timeIntervalSince1970: 7_000), reason: "settlement", payload: Data("scene".utf8)
        ))
        context.insert(FocusSessionRecord(
            sessionID: "session-1", kind: "reading", start: Date(timeIntervalSince1970: 8_000),
            end: Date(timeIntervalSince1970: 9_000), endReason: "user", statusTier: 2,
            readingMinutes: 40, walkingMinutes: 5, segmentsPayload: Data("segments".utf8),
            costPayload: Data("cost".utf8), selfRating: 4, experimentArm: nil, hrCoverage: 0.75
        ))
        try context.save()
    }

    // MARK: - 版本与计划

    @Test("当前 schema 是 V4（4.0.0），迁移计划最后一段是 V3→V4 轻量迁移")
    func planDeclaresV3ToV4() throws {
        #expect(VitalsSchema.V4.versionIdentifier == Schema.Version(4, 0, 0))
        #expect(VitalsSchema.schema.version == Schema.Version(4, 0, 0))
        #expect(VitalsSchema.MigrationPlan.schemas.last.map { ObjectIdentifier($0) } == ObjectIdentifier(VitalsSchema.V4.self))
        #expect(VitalsSchema.MigrationPlan.stages.count == 3)
        let stage = try #require(VitalsSchema.MigrationPlan.stages.last)
        guard case .lightweight(let fromVersion, let toVersion) = stage else {
            Issue.record("V3 → V4 应当是轻量迁移，实际是 \(stage)")
            return
        }
        #expect(fromVersion.versionIdentifier == Schema.Version(3, 0, 0))
        #expect(toVersion.versionIdentifier == Schema.Version(4, 0, 0))
    }

    @Test("V3 与 V4 的实体集合只差一张新表 ExperimentUnitRecord，旧表列一列不变；新表 7 列")
    func v4AddsExperimentUnitTable() throws {
        let v3 = Schema(versionedSchema: VitalsSchema.V3.self)
        let v4 = Schema(versionedSchema: VitalsSchema.V4.self)
        #expect(v3.entities.count == 7)
        #expect(v4.entities.count == 8)
        let v3Names = Set(v3.entities.map(\.name))
        let v4Names = Set(v4.entities.map(\.name))
        #expect(v4Names.subtracting(v3Names) == ["ExperimentUnitRecord"])
        for name in v3Names {
            let before = try #require(v3.entitiesByName[name])
            let after = try #require(v4.entitiesByName[name])
            #expect(Set(before.attributesByName.keys) == Set(after.attributesByName.keys), "\(name) 的列在 V4 不该变")
        }
        let units = try #require(v4.entitiesByName["ExperimentUnitRecord"])
        #expect(Set(units.attributesByName.keys) == [
            "unitID", "sessionID", "readingIndex", "cycleID", "plannedStart", "payload", "updatedAt",
        ])
    }

    // MARK: - 真实迁移

    @Test("V3 → V4 轻量迁移保留全部旧行并新增空表")
    func v3StoreMigratesToV4() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try seedV3Store(at: storeURL)

        let container = try VitalsSchema.container(at: storeURL)
        #expect(container.schema.version == Schema.Version(4, 0, 0))
        let plan = try #require(container.migrationPlan)
        #expect(ObjectIdentifier(plan) == ObjectIdentifier(VitalsSchema.MigrationPlan.self))
        // 迁移完成后标记写成 4.0.0（widget 只读路径据此放行）。
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: storeURL.deletingLastPathComponent()) == Schema.Version(4, 0, 0))
        let context = ModelContext(container)

        let observation = try #require(try context.fetch(FetchDescriptor<RawObservation>()).first)
        #expect(observation.externalID == "93845" && observation.payload == Data(#"{"a":1}"#.utf8))
        let engine = try #require(try context.fetch(FetchDescriptor<EngineStateRecord>()).first)
        #expect(engine.featureKey == "_snapshot" && engine.engineVersion == "2.3.0" && engine.payload == Data([0x01, 0x02]))
        let event = try #require(try context.fetch(FetchDescriptor<EventLogEntry>()).first)
        #expect(event.kind == "engineRun" && event.recordedAt == Date(timeIntervalSince1970: 4_000))
        let settlement = try #require(try context.fetch(FetchDescriptor<DailySettlement>()).first)
        #expect(settlement.cycleID == "93845" && settlement.microlives == 1.5 && settlement.ageLine == "比实际 −3 岁 (35–39)")
        #expect(settlement.contextLabels == ["WEEKEND"] && settlement.ageEngineVersion == "3.0.0")
        let tag = try #require(try context.fetch(FetchDescriptor<JournalTag>()).first)
        #expect(tag.question == "Alcohol?" && tag.answeredYes && tag.notes == "n")
        let scene = try #require(try context.fetch(FetchDescriptor<SceneSnapshotRecord>()).first)
        #expect(scene.reason == "settlement" && scene.payload == Data("scene".utf8))
        let session = try #require(try context.fetch(FetchDescriptor<FocusSessionRecord>()).first)
        #expect(session.sessionID == "session-1" && session.selfRating == 4 && session.hrCoverage == 0.75)
        #expect(session.segmentsPayload == Data("segments".utf8) && session.costPayload == Data("cost".utf8))
        // 每张旧表恰好一行（没被复制），新表存在且为空。
        #expect(try context.fetchCount(FetchDescriptor<RawObservation>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<EngineStateRecord>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<EventLogEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<DailySettlement>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<JournalTag>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SceneSnapshotRecord>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<FocusSessionRecord>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ExperimentUnitRecord>()) == 0)

        // 迁移后的库经 VitalsStore 写得进单元，旧的会话行不受影响。
        let store = VitalsStore(modelContainer: container)
        let unit = ExperimentUnitSnapshot(
            unitID: "session-1#0", sessionID: "session-1", readingIndex: 0, cycleID: "93845",
            plannedStart: Date(timeIntervalSince1970: 8_000), payload: Data("{}".utf8), updatedAt: Date(timeIntervalSince1970: 8_000)
        )
        try await store.upsertExperimentUnits([unit])
        #expect(try await store.experimentUnits(sessionID: "session-1") == [unit])
        #expect(try await store.focusSessions(from: .distantPast, to: .distantFuture).map(\.sessionID) == ["session-1"])
    }
}
