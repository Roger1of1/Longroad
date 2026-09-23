import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 审查第三步 S1 第 4 条：「需要重新授权」标志行（`EngineStateRecord.whoopReauthFeatureKey`）——O(1) 读、旧库自愈、
/// 事件写入让它失效、`invalidateDerivedState` 删不到。串行执行（SwiftData 容器）。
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

    @Test("导入带进这个 key 的事件也让标志行失效；invalidateDerivedState 按周期作废时删不到标志行（updatedAt = distantPast）")
    func importInvalidatesAndCycleInvalidationDoesNot() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.whoopReauthorizationNeeded() == false)
        #expect(try await store.invalidateDerivedState(fromCycleStart: Date(timeIntervalSince1970: 0)) == 0)
        #expect(try flagRows(in: container).count == 1)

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

    @Test("只读存储：标志行在就读它（O(1)），没有时回退扫描、不写回")
    func readOnlyStoreReadsRowOrScans() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let writer = VitalsStore(modelContainer: container)
        let reader = ReadOnlyVitalsStore(container: container)

        #expect(try await reader.whoopReauthorizationNeeded() == false)
        try await writer.appendEvents([reauthEvent("令牌失效", at: 100)])
        #expect(try await reader.whoopReauthorizationNeeded() == true)
        #expect(try flagRows(in: container).isEmpty, "只读进程不写回")

        // 写入方翻转成 false（只写标志行、不追加事件）：只读方读到的是标志行，不是事件表。
        try await writer.setWhoopReauthorizationNeeded(false)
        #expect(try await reader.whoopReauthorizationNeeded() == false)
    }
}
