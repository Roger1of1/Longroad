import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 审查第三步 S1 第 4 条：「需要重新授权」标志行（`EngineStateRecord.whoopReauthFeatureKey`）——O(1) 读、旧库自愈、
/// 事件写入让它失效、`updatedAt = .distantPast`（不是周期状态）。串行执行（SwiftData 容器）。
@Suite("重新授权标志行", .serialized)
struct ReauthorizationFlagTests {

    private func reauthEvent(_ reason: String, at seconds: TimeInterval) -> (cycleID: String, kind: String, detail: Data, at: Date) {
        let detail = (try? JSONEncoder().encode(DegradationDetail(key: EventLogEntry.whoopReauthKey, reason: reason))) ?? Data()
        return (cycleID: "", kind: EventLogEntry.degradedKind, detail: detail, at: Date(timeIntervalSince1970: seconds))
    }

    private func flagRows(in container: ModelContainer) throws -> [EngineStateRecord] {
        let key = EngineStateRecord.whoopReauthFeatureKey
        return try ModelContext(container).fetch(FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey == key }))
    }

    @Test("旧库（没有标志行）：回退扫描一次得到结果并写成标志行；之后读的是标志行，不再看事件表")
    func missingRowHealsFromEventScan() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        // 模拟审查第三步之前的库：事件表里「需要」是最近一条，没有标志行。
        try await store.appendEvents([reauthEvent("令牌失效", at: 100)])
        #expect(try flagRows(in: container).isEmpty)

        #expect(try await store.whoopReauthorizationNeeded() == true)
        let rows = try flagRows(in: container)
        #expect(rows.count == 1)
        #expect(rows.first.map { try? JSONDecoder().decode(Bool.self, from: $0.payload) } == true)
        #expect(rows.first?.updatedAt == .distantPast)

        // 标志行在就只读它：直接把它改成 false（事件表不动），读到的是 false——证明读路径不再扫描事件。
        try await store.setWhoopReauthorizationNeeded(false)
        #expect(try await store.whoopReauthorizationNeeded() == false)
    }

    @Test("从没有过这个 key 的库：自愈写 false；重复读不新增行")
    func missingRowWithoutEventsHealsToFalse() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try flagRows(in: container).count == 1)
    }

    @Test("任何路径追加这个 key 的 degraded 事件都让标志行失效（同一次 save），下次读回退扫描、重新写回；别的事件不碰它")
    func appendingReauthEventInvalidatesRow() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.whoopReauthorizationNeeded() == false)

        // 别的 degraded 事件与别的 kind：标志行不动。
        try await store.recordDegradation(cycleID: CycleID("c1"), key: "night.unscored", reason: "x", at: Date(timeIntervalSince1970: 50))
        try await store.appendEvent(cycleID: "c1", kind: "engineRun", detail: Data("{}".utf8), at: Date(timeIntervalSince1970: 60))
        #expect(try flagRows(in: container).count == 1)

        // 绕过编排器直接写「需要」：标志行删掉，读到的是事件表里的新状态。
        try await store.recordDegradation(
            cycleID: CycleID(""), key: EventLogEntry.whoopReauthKey, reason: "令牌失效", at: Date(timeIntervalSince1970: 100)
        )
        #expect(try flagRows(in: container).isEmpty)
        #expect(try await store.whoopReauthorizationNeeded() == true)
        #expect(try flagRows(in: container).count == 1)

        try await store.appendEvents([reauthEvent(EventLogEntry.whoopReauthResolvedReason, at: 200)])
        #expect(try await store.whoopReauthorizationNeeded() == false)
    }

    @Test("Importing an event with this key invalidates the flag row too; the row is stamped Date.distantPast (not cycle state)")
    func importInvalidatesAndRowIsNotCycleState() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try flagRows(in: container).count == 1)
        let rows = try await store.loadStates(featureKeyPrefix: EngineStateRecord.whoopReauthFeatureKey)
        #expect(rows.map { $0.updatedAt } == [Date.distantPast])

        let event = reauthEvent("令牌失效", at: 300)
        _ = try await store.importEnvelope(ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Date(timeIntervalSince1970: 400),
            observations: [], settlements: [],
            events: [ExportEnvelope.Event(recordedAt: event.at, cycleID: event.cycleID, kind: event.kind, detail: event.detail)],
            journalTags: []
        ))
        #expect(try flagRows(in: container).isEmpty)
        #expect(try await store.whoopReauthorizationNeeded() == true)
    }
}
