import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
///
/// 承接清单第 10 条：widget 打开存储文件前必须先比对 schema 标记，标记不一致就不能打开——
/// 实测（阶段 3 Task 1）SwiftData 不传 `migrationPlan` 并不能阻止自动迁移，标记比对是
/// 唯一可靠的前置检查；`ModelConfiguration(allowsSave: false)` 是第二道防线。
@Suite("只读路径：schema 标记与只读容器", .serialized)
struct ReadOnlyStoreTests {

    private func makeStoreDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReadOnlyStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func removeDirectory(_ directory: URL) {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - schema 标记文件本身

    @Test("标记写入后能原样读回；从未写过时为 nil")
    func markerRoundTripsAndMissingIsNil() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }

        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == nil)

        try VitalsStoreLocation.writeSchemaMarker(
            inStoreDirectory: directory, version: Schema.Version(2, 1, 3)
        )
        #expect(
            try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory)
                == Schema.Version(2, 1, 3)
        )
    }

    @Test("标记文件内容解不出三段版本号时抛 corruptedSchemaMarker，不是当成缺失")
    func corruptedMarkerThrows() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }
        let url = directory.appendingPathComponent(VitalsStoreLocation.schemaMarkerFileName)
        try Data("not-a-version".utf8).write(to: url)

        #expect(throws: VitalsStoreLocationError.corruptedSchemaMarker) {
            try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory)
        }
    }

    // MARK: - canOpen：标记比对本身

    @Test("标记与当前 schema 版本一致时 canOpen 为 true")
    func canOpenTrueWhenMarkerMatchesCurrentSchema() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }
        try VitalsStoreLocation.writeSchemaMarker(
            inStoreDirectory: directory, version: VitalsSchema.schema.version
        )
        #expect(ReadOnlyVitalsStore.canOpen(storeDirectory: directory))
    }

    @Test("标记是旧版本（3.0.0、2.0.0）、当前 schema 是新版本（4.0.0）时 canOpen 为 false——变异验证：把 == 改成 >= 会让这里错判为 true")
    func canOpenFalseWhenMarkerIsOlderThanCurrentSchema() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }
        #expect(VitalsSchema.schema.version == Schema.Version(4, 0, 0))
        for old in [Schema.Version(3, 0, 0), Schema.Version(2, 0, 0)] {
            try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: old)
            #expect(!ReadOnlyVitalsStore.canOpen(storeDirectory: directory))
        }
    }

    @Test("标记缺失时 canOpen 为 false")
    func canOpenFalseWhenMarkerMissing() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }
        #expect(!ReadOnlyVitalsStore.canOpen(storeDirectory: directory))
    }

    // MARK: - readOnlyContainer：完整路径

    @Test("schema 标记 4.0.0；只读容器认 V4：主 app 工厂建的 V4 文件打开成功、实验单元表可读，且写入被拒")
    func readOnlyContainerOpensV4StoreAndRejectsWrites() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }
        let storeURL = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)

        // 主 app 工厂建一次容器——这一步会自动写 schema 标记（VitalsSchema 的私有
        // container(configuration:) 里做的事）。
        let writer = try VitalsSchema.container(at: storeURL)
        let writerContext = ModelContext(writer)
        writerContext.insert(ExperimentUnitRecord(unitID: "s#0", sessionID: "s", plannedStart: Date(timeIntervalSince1970: 60)))
        try writerContext.save()
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Schema.Version(4, 0, 0))
        let markerText = try String(
            contentsOf: directory.appendingPathComponent(VitalsStoreLocation.schemaMarkerFileName), encoding: .utf8
        )
        #expect(markerText == "4.0.0")

        let readOnly = try VitalsSchema.readOnlyContainer(at: storeURL)
        #expect(readOnly.schema.version == Schema.Version(4, 0, 0))
        #expect(readOnly.schema.entitiesByName["ExperimentUnitRecord"] != nil)
        #expect(try ModelContext(readOnly).fetch(FetchDescriptor<ExperimentUnitRecord>()).map(\.unitID) == ["s#0"])

        // 只有 V3 标记的库（上一版 app 写的、还没被新版 app 打开迁移）：只读路径拒绝，等主 app 迁移。
        try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: Schema.Version(3, 0, 0))
        #expect(throws: VitalsSchemaError.needsMigrationByApp) {
            try VitalsSchema.readOnlyContainer(at: storeURL)
        }
        try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: VitalsSchema.schema.version)

        let context = ModelContext(readOnly)
        context.insert(JournalTag(cycleStart: Date(timeIntervalSince1970: 0)))
        #expect(throws: (any Error).self) {
            try context.save()
        }
    }

    @Test("V2 文件（旧版本 app 建的、没有标记）：只读容器拒绝打开，抛 needsMigrationByApp")
    func readOnlyContainerRejectsUnmarkedV2Store() throws {
        let directory = try makeStoreDirectory()
        defer { removeDirectory(directory) }
        let storeURL = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)

        // 直接用 V2 的 schema 建库，不经过 VitalsSchema.container——不会写 schema 标记，
        // 模拟"旧版本 app（还不知道 V3、也不知道要写标记）留下的存储文件"。
        let v2Schema = Schema(versionedSchema: VitalsSchema.V2.self)
        let v2Configuration = ModelConfiguration(schema: v2Schema, url: storeURL, cloudKitDatabase: .none)
        _ = try ModelContainer(for: v2Schema, configurations: [v2Configuration])

        #expect(throws: VitalsSchemaError.needsMigrationByApp) {
            try VitalsSchema.readOnlyContainer(at: storeURL)
        }
    }

    // MARK: - ReadOnlyVitalsStore 的读方法

    @Test("ReadOnlyVitalsStore 能读到 VitalsStore 写入的最新场景快照与活跃会话")
    func readOnlyStoreReadsWhatWriterWrote() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let writer = VitalsStore(modelContainer: container)
        try await writer.saveSceneSnapshot(SceneSnapshotSnapshot(
            cycleID: "93845", generatedAt: Date(timeIntervalSince1970: 1_000),
            reason: "settlement", payload: Data("scene".utf8)
        ))
        try await writer.upsertFocusSession(FocusSessionSnapshot(
            sessionID: "s1", kind: "reading", start: Date(timeIntervalSince1970: 500),
            end: nil, endReason: nil, statusTier: 2,
            readingMinutes: 25, walkingMinutes: 5,
            segmentsPayload: Data(), costPayload: nil,
            selfRating: nil, experimentArm: nil, hrCoverage: 0
        ))

        let reader = ReadOnlyVitalsStore(container: container)
        let scene = try #require(try await reader.latestSceneSnapshot())
        #expect(scene.cycleID == "93845")
        let session = try #require(try await reader.activeFocusSession())
        #expect(session.sessionID == "s1")
    }

    @Test("latestSettlementFacts：没有结算行时为 nil；有结算行时按 isProvisional 与最近一条 whoopReauthKey 事件给 needsReauth")
    func latestSettlementFactsCombinesSettlementAndReauthEvent() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let writer = VitalsStore(modelContainer: container)
        let reader = ReadOnlyVitalsStore(container: container)

        #expect(try await reader.latestSettlementFacts() == nil)

        try await writer.upsertSettlement(DailySettlementSnapshot(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100), settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1, microlivesLower: 0, microlivesUpper: 2,
            baselineAgeLower: 30, baselineAgeUpper: 34, statusTier: 2,
            contextLabels: [], headline: "h", advice: "a",
            dataQuality: .complete, isProvisional: true
        ))
        // 还没有任何 whoopReauthKey 事件：needsReauth 为 false（从未失败过）。
        var facts = try #require(try await reader.latestSettlementFacts())
        #expect(facts.isProvisional == true)
        #expect(facts.needsReauth == false)

        // 令牌刷新失败，落一条 degraded 事件。
        try await writer.recordDegradation(
            cycleID: CycleID("93845"), key: EventLogEntry.whoopReauthKey,
            reason: "WHOOP 拒绝了令牌刷新", at: Date(timeIntervalSince1970: 300)
        )
        facts = try #require(try await reader.latestSettlementFacts())
        #expect(facts.needsReauth == true)

        // 重新授权成功后再落一条同 key、reason 为"已清空"的事件。
        try await writer.recordDegradation(
            cycleID: CycleID("93845"), key: EventLogEntry.whoopReauthKey,
            reason: EventLogEntry.whoopReauthResolvedReason, at: Date(timeIntervalSince1970: 400)
        )
        facts = try #require(try await reader.latestSettlementFacts())
        #expect(facts.needsReauth == false)
    }
}
