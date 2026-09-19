import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
///
/// R-15-4：重放一次可能要写几十条 `engineRun` / `finding` 事件，`appendEvents` 让
/// Task 17 一次 save 落库。「单次 save」从 actor 外部观测不到，这里只能守住
/// 「每条都落盘、字段逐一对应、空数组不抛」——这是已知的覆盖空白。
@Suite("事件日志批量追加", .serialized)
struct EventLogTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    @Test("批量追加的每一条都落盘，四个字段逐一对应，按 recordedAt 能排回时间序")
    func appendEventsWritesEveryEntryWithFieldsIntact() async throws {
        let store = try makeStore()
        // 写入顺序故意不是时间序（alpha 最晚、zulu 最早、mike 居中）：
        // `at` 没写进 `recordedAt` 的话，导出的顺序就对不上；`detail` 与 `cycleID`
        // 串位的话，逐字段断言对不上。
        try await store.appendEvents([
            (cycleID: "c-alpha", kind: "engineRun", detail: Data("d-alpha".utf8),
             at: Date(timeIntervalSince1970: 900)),
            (cycleID: "c-zulu", kind: "finding", detail: Data("d-zulu".utf8),
             at: Date(timeIntervalSince1970: 700)),
            (cycleID: "c-mike", kind: "engineReplay", detail: Data("d-mike".utf8),
             at: Date(timeIntervalSince1970: 800)),
        ])

        #expect(try await store.eventCount() == 3)

        // exportEnvelope() 按 recordedAt 升序取事件（ExportTests 已守住这一点）。
        let events = try await store.exportEnvelope().events
        #expect(events.map(\.cycleID) == ["c-zulu", "c-mike", "c-alpha"])
        #expect(events.map(\.kind) == ["finding", "engineReplay", "engineRun"])
        #expect(events.map(\.detail) == [Data("d-zulu".utf8), Data("d-mike".utf8), Data("d-alpha".utf8)])
        #expect(events.map(\.recordedAt) == [
            Date(timeIntervalSince1970: 700),
            Date(timeIntervalSince1970: 800),
            Date(timeIntervalSince1970: 900),
        ])
    }

    @Test("空数组不抛错、不写任何行——重放时没有新的一天也要能安全调用")
    func appendEventsWithEmptyInputWritesNothing() async throws {
        let store = try makeStore()
        try await store.appendEvents([])
        #expect(try await store.eventCount() == 0)
    }

    @Test("cycleIDs(withEventKind:) 去重：同一周期多条同 kind 事件只算一个，不同 kind 不计入")
    func cycleIDsWithEventKindDeduplicates() async throws {
        let store = try makeStore()
        try await store.appendEvents([
            (cycleID: "c1", kind: "engineRun", detail: Data(), at: Date(timeIntervalSince1970: 100)),
            // 同一周期同 kind 再来一条：去重集合里只算一次。
            (cycleID: "c1", kind: "engineRun", detail: Data(), at: Date(timeIntervalSince1970: 200)),
            (cycleID: "c2", kind: "engineRun", detail: Data(), at: Date(timeIntervalSince1970: 300)),
            // 不同 kind：不该被计入 "engineRun" 的集合。
            (cycleID: "c3", kind: "finding", detail: Data(), at: Date(timeIntervalSince1970: 400)),
        ])
        #expect(try await store.cycleIDs(withEventKind: "engineRun") == ["c1", "c2"])
        #expect(try await store.cycleIDs(withEventKind: "finding") == ["c3"])
        #expect(try await store.cycleIDs(withEventKind: "degraded").isEmpty)
    }
}
