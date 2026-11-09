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

    @Test("events(kind:cycleIDs:) 只取这些周期的同 kind 事件，按记录时刻升序；空集合为空；周期数超过查询上限时整种读出再筛，结果相同")
    func eventsForCyclesFiltersByKindAndCycle() async throws {
        let store = try makeStore()
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = [
            (cycleID: "c2", kind: "degraded", detail: Data("b".utf8), at: Date(timeIntervalSince1970: 300)),
            (cycleID: "c1", kind: "degraded", detail: Data("a".utf8), at: Date(timeIntervalSince1970: 200)),
            (cycleID: "c1", kind: "engineRun", detail: Data("x".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c3", kind: "degraded", detail: Data("c".utf8), at: Date(timeIntervalSince1970: 100)),
        ]
        // 查询上限之外的周期：让「很多周期」那条路径真的走到。
        for index in 0..<VitalsStore.eventCycleFilterLimit {
            entries.append((cycleID: "bulk\(index)", kind: "degraded", detail: Data(), at: Date(timeIntervalSince1970: 1_000)))
        }
        try await store.appendEvents(entries)

        let few = try await store.events(kind: "degraded", cycleIDs: ["c1", "c2", "missing"])
        #expect(few.map(\.cycleID) == ["c1", "c2"])
        #expect(few.map(\.detail) == [Data("a".utf8), Data("b".utf8)])
        #expect(try await store.events(kind: "degraded", cycleIDs: []).isEmpty)

        let many = Set((0..<VitalsStore.eventCycleFilterLimit).map { "bulk\($0)" }).union(["c1", "c2"])
        #expect(many.count > VitalsStore.eventCycleFilterLimit)
        let all = try await store.events(kind: "degraded", cycleIDs: many)
        #expect(all.count == VitalsStore.eventCycleFilterLimit + 2)
        #expect(Array(all.prefix(2)).map(\.cycleID) == ["c1", "c2"])
        #expect(!all.contains { $0.cycleID == "c3" })
    }

    @Test("events(kind:cycleIDs:recordedSince:): these cycles' events of the kind recorded at or after the instant, in recording order; beyond the query limit the same result (29 October 2026)")
    func eventsForCyclesRecordedSince() async throws {
        let store = try makeStore()
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = [
            (cycleID: "c1", kind: "engineRun", detail: Data("old".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c1", kind: "engineRun", detail: Data("new".utf8), at: Date(timeIntervalSince1970: 500)),
            (cycleID: "c2", kind: "engineRun", detail: Data("b".utf8), at: Date(timeIntervalSince1970: 300)),
            (cycleID: "c2", kind: "finding", detail: Data("f".utf8), at: Date(timeIntervalSince1970: 400)),
            (cycleID: "c3", kind: "engineRun", detail: Data("c".utf8), at: Date(timeIntervalSince1970: 400)),
        ]
        for index in 0..<VitalsStore.eventCycleFilterLimit {
            entries.append((cycleID: "bulk\(index)", kind: "engineRun", detail: Data(), at: Date(timeIntervalSince1970: index.isMultiple(of: 2) ? 50 : 1_000)))
        }
        try await store.appendEvents(entries)
        let since = Date(timeIntervalSince1970: 200)

        let few = try await store.events(kind: "engineRun", cycleIDs: ["c1", "c2", "missing"], recordedSince: since)
        #expect(few.map(\.detail) == [Data("b".utf8), Data("new".utf8)])
        #expect(try await store.events(kind: "engineRun", cycleIDs: [], recordedSince: since).isEmpty)
        #expect(try await store.events(kind: "engineRun", cycleIDs: ["c1"], recordedSince: .distantPast).count == 2)

        let many = Set((0..<VitalsStore.eventCycleFilterLimit).map { "bulk\($0)" }).union(["c1", "c2"])
        let all = try await store.events(kind: "engineRun", cycleIDs: many, recordedSince: since)
        #expect(all.count == VitalsStore.eventCycleFilterLimit / 2 + 2)
        #expect(Array(all.prefix(2)).map(\.detail) == [Data("b".utf8), Data("new".utf8)])
        #expect(!all.contains { $0.cycleID == "c3" || $0.recordedAt < since })
    }

    @Test("D6: more cycles than one query takes are read in batches, with the same events as the whole kind filtered, in recording order and each cycle's in its own order")
    func batchedCycleQueriesMatchTheWholeKind() async throws {
        let store = try makeStore()
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        // 450 cycles (three batches), two copies each: a full replay's shared time, then a later run; every 7th cycle a third
        // copy at the shared time again (a tie within the cycle). Another kind and an unasked cycle stay out.
        for index in 0..<450 {
            let cycle = String(format: "c%03d", index)
            entries.append((cycleID: cycle, kind: "engineRun", detail: Data("\(cycle)-a".utf8), at: Date(timeIntervalSince1970: 1_000)))
            if index.isMultiple(of: 7) {
                entries.append((cycleID: cycle, kind: "engineRun", detail: Data("\(cycle)-b".utf8), at: Date(timeIntervalSince1970: 1_000)))
            }
            entries.append((cycleID: cycle, kind: "engineRun", detail: Data("\(cycle)-c".utf8), at: Date(timeIntervalSince1970: TimeInterval(2_000 + index))))
            entries.append((cycleID: cycle, kind: "finding", detail: Data(), at: Date(timeIntervalSince1970: 1_500)))
        }
        entries.append((cycleID: "other", kind: "engineRun", detail: Data(), at: Date(timeIntervalSince1970: 1_000)))
        try await store.appendEvents(entries)

        let asked = Set((0..<450).map { String(format: "c%03d", $0) })
        #expect(VitalsStore.cycleBatches(asked).map(\.count) == [200, 200, 50])
        let wholeKind = try await store.events(kind: "engineRun").filter { asked.contains($0.cycleID) }
        let batched = try await store.events(kind: "engineRun", cycleIDs: asked)
        #expect(batched.count == wholeKind.count)
        #expect(Set(batched.map(\.detail)) == Set(wholeKind.map(\.detail)))
        #expect(batched.map(\.recordedAt) == batched.map(\.recordedAt).sorted(), "recording order")
        for cycle in asked {
            #expect(batched.filter { $0.cycleID == cycle } == wholeKind.filter { $0.cycleID == cycle }, "each cycle in its own order")
        }

        let since = Date(timeIntervalSince1970: 1_500)
        let wholeSince = try await store.events(kind: "engineRun", from: since, to: .distantFuture).filter { asked.contains($0.cycleID) }
        let batchedSince = try await store.events(kind: "engineRun", cycleIDs: asked, recordedSince: since)
        #expect(batchedSince == wholeSince, "distinct times: the very same list")
        #expect(batchedSince.count == 450)
    }

    @Test("D7: latestEventPerCycle gives each cycle's last event of the kind as the full read orders them, with its detail, in recording order")
    func latestEventPerCycleMatchesTheFullRead() async throws {
        let store = try makeStore()
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        for run in 0..<3 {
            for cycle in ["a", "b", "c"] {
                entries.append((cycleID: cycle, kind: "engineRun", detail: Data("\(cycle)\(run)".utf8), at: Date(timeIntervalSince1970: TimeInterval(100 * run))))
            }
        }
        entries.append((cycleID: "b", kind: "engineRun", detail: Data("b-late".utf8), at: Date(timeIntervalSince1970: 900)))
        entries.append((cycleID: "d", kind: "finding", detail: Data("other kind".utf8), at: Date(timeIntervalSince1970: 950)))
        try await store.appendEvents(entries)

        let full = try await store.events(kind: "engineRun")
        var expected: [String: EventLogSnapshot] = [:]
        for event in full { expected[event.cycleID] = event }
        let latest = try await store.latestEventPerCycle(kind: "engineRun")
        #expect(latest.count == 3)
        #expect(Dictionary(uniqueKeysWithValues: latest.map { ($0.cycleID, $0) }) == expected)
        #expect(latest.map(\.detail).last == Data("b-late".utf8), "recording order: b's newest is the latest of all")
        #expect(try await store.latestEventPerCycle(kind: "missing").isEmpty)
    }

    @Test("D7: appendEvents(cycleIDs:reading:at:decide:) hands every cycle's kinds to decide and writes what it returns in one step")
    func multiCycleAppend() async throws {
        let store = try makeStore()
        try await store.appendEvents([
            (cycleID: "a", kind: "dailyReport", detail: Data("a1".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "a", kind: "dailyReportShown", detail: Data("as".utf8), at: Date(timeIntervalSince1970: 110)),
            (cycleID: "b", kind: "dailyReport", detail: Data("b1".utf8), at: Date(timeIntervalSince1970: 120)),
            (cycleID: "z", kind: "dailyReport", detail: Data("z1".utf8), at: Date(timeIntervalSince1970: 130)),
        ])
        let at = Date(timeIntervalSince1970: 500)
        let written = try await store.appendEvents(cycleIDs: ["a", "b", "c"], reading: ["dailyReport", "dailyReportShown"], at: at) { existing in
            #expect(existing["a"]?["dailyReport"]?.map(\.detail) == [Data("a1".utf8)])
            #expect(existing["a"]?["dailyReportShown"]?.count == 1)
            #expect(existing["b"]?["dailyReportShown"] == nil && existing["c"] == nil && existing["z"] == nil)
            return [("a", [("dailyReport", Data("a2".utf8))]), ("b", []), ("c", [("dailyReport", Data("c1".utf8))])]
        }
        #expect(written.map(\.cycleID) == ["a", "c"], "a cycle with nothing to write is left out")
        let reports = try await store.events(kind: "dailyReport", from: at, to: .distantFuture)
        #expect(Set(reports.map(\.cycleID)) == ["a", "c"] && reports.allSatisfy { $0.recordedAt == at })

        let none = try await store.appendEvents(cycleIDs: ["a"], reading: ["dailyReport"], at: at) { _ in [] }
        #expect(none.isEmpty)
        #expect(try await store.events(kind: "dailyReport").count == 5)
    }

    @Test("events(kind:from:to:) 只取 recordedAt 落在 [from, to) 的同 kind 事件，按记录时刻升序（阶段 3 Task 11）")
    func eventsInRangeFiltersByKindAndRecordedAt() async throws {
        let store = try makeStore()
        try await store.appendEvents([
            (cycleID: "c1", kind: "engineRun", detail: Data("a".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c2", kind: "engineRun", detail: Data("b".utf8), at: Date(timeIntervalSince1970: 300)),
            (cycleID: "c3", kind: "engineRun", detail: Data("c".utf8), at: Date(timeIntervalSince1970: 200)),
            (cycleID: "c4", kind: "engineRun", detail: Data("d".utf8), at: Date(timeIntervalSince1970: 400)),
            (cycleID: "c5", kind: "finding", detail: Data("e".utf8), at: Date(timeIntervalSince1970: 250)),
        ])
        let events = try await store.events(
            kind: "engineRun", from: Date(timeIntervalSince1970: 200), to: Date(timeIntervalSince1970: 400)
        )
        #expect(events.map(\.cycleID) == ["c3", "c2"])
        #expect(try await store.events(kind: "engineRun", from: .distantPast, to: .distantFuture).count == 4)
    }

    @Test("latestDegradationReason(key:) 取最近一条同 key 的 degraded 事件的 reason；没有为 nil（阶段 3 Task 11 的重新授权标志）")
    func latestDegradationReasonByKey() async throws {
        let store = try makeStore()
        #expect(try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == nil)
        try await store.recordDegradation(cycleID: CycleID("c1"), key: EventLogEntry.whoopReauthKey, reason: "需要", at: Date(timeIntervalSince1970: 100))
        try await store.recordDegradation(cycleID: CycleID("c1"), key: "other.key", reason: "别的", at: Date(timeIntervalSince1970: 300))
        #expect(try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == "需要")
        try await store.recordDegradation(
            cycleID: CycleID("c2"), key: EventLogEntry.whoopReauthKey,
            reason: EventLogEntry.whoopReauthResolvedReason, at: Date(timeIntervalSince1970: 200)
        )
        #expect(try await store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == EventLogEntry.whoopReauthResolvedReason)
        #expect(try await store.latestDegradationReason(key: "other.key") == "别的")
    }

    @Test("recentEvents(limit:) 不分种类取最近 N 条、最新在前；limit ≤ 0 为空（阶段 3 Task 15 调试页）")
    func recentEventsAcrossKinds() async throws {
        let store = try makeStore()
        try await store.appendEvents([
            (cycleID: "c1", kind: "engineRun", detail: Data("a".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c2", kind: "degraded", detail: Data("b".utf8), at: Date(timeIntervalSince1970: 400)),
            (cycleID: "c3", kind: "settlement", detail: Data("c".utf8), at: Date(timeIntervalSince1970: 300)),
            (cycleID: "c4", kind: "sceneReload", detail: Data("d".utf8), at: Date(timeIntervalSince1970: 200)),
        ])
        #expect(try await store.recentEvents(limit: 3).map(\.cycleID) == ["c2", "c3", "c4"])
        #expect(try await store.recentEvents(limit: 20).map(\.kind) == ["degraded", "settlement", "sceneReload", "engineRun"])
        #expect(try await store.recentEvents(limit: 0).isEmpty)
    }

    @Test("原子追加：decide 只看到本周期（sameCycleOnly）或本种类的已有事件，返回 nil 不写；20 个并发调用「没有才写」恰好落一条")
    func conditionalAppendIsAtomic() async throws {
        let store = try makeStore()
        try await store.appendEvents([
            (cycleID: "c1", kind: "actionDecision", detail: Data("first".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c2", kind: "actionDecision", detail: Data("other".utf8), at: Date(timeIntervalSince1970: 50)),
            (cycleID: "c1", kind: "engineRun", detail: Data("run".utf8), at: Date(timeIntervalSince1970: 60)),
        ])
        let seen = try await store.appendEvent(
            cycleID: "c1", kind: "actionDecision", at: Date(timeIntervalSince1970: 200), sameCycleOnly: true
        ) { existing in
            existing.map(\.detail) == [Data("first".utf8)] ? Data("second".utf8) : nil
        }
        #expect(seen == Data("second".utf8), "只看到 c1 的 actionDecision：别的周期、别的种类都不在")
        let refused = try await store.appendEvent(
            cycleID: "c3", kind: "actionDecision", at: Date(timeIntervalSince1970: 300), sameCycleOnly: false
        ) { existing in
            existing.map(\.detail) == [Data("other".utf8), Data("first".utf8), Data("second".utf8)] ? nil : Data("wrong".utf8)
        }
        #expect(refused == nil, "整种类按记录时刻升序；返回 nil 不写")
        #expect(try await store.events(kind: "actionDecision").count == 3)

        await withTaskGroup(of: Void.self) { group in
            for index in 0..<20 {
                group.addTask {
                    _ = try? await store.appendEvent(
                        cycleID: "c9", kind: "actionAdoption", at: Date(timeIntervalSince1970: Double(1_000 + index)), sameCycleOnly: true
                    ) { existing in
                        existing.isEmpty ? Data("\(index)".utf8) : nil
                    }
                }
            }
        }
        #expect(try await store.events(kind: "actionAdoption").count == 1, "查重与追加之间插不进别人的写")
    }

    /// What `removeEvents`' `decide` was handed for one cycle.
    private final class Handed: @unchecked Sendable {
        var cycles: [String] = []
        var times: [String: [Date]] = [:]
        var details: [String: [Int: Data]] = [:]
        var context: [String: [String: [Data]]] = [:]
    }

    @Test("D3: removeEvents hands decide each cycle of the batch with more than one row of the kind (times in recording order, details on request, the context kinds), removes exactly the positions it names, and nothing else")
    func removeEventsRemovesWhatDecideNames() async throws {
        // c1's three rows, their positions in recording order: 0 = c1-b (100), 1 = c1-c (200), 2 = c1-a (300).
        let store = try makeStore()
        func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: seconds) }
        try await store.appendEvents([
            (cycleID: "c1", kind: "engineRun", detail: Data("c1-a".utf8), at: at(300)),
            (cycleID: "c1", kind: "engineRun", detail: Data("c1-b".utf8), at: at(100)),
            (cycleID: "c1", kind: "engineRun", detail: Data("c1-c".utf8), at: at(200)),
            (cycleID: "c1", kind: "dailyReportShown", detail: Data("mark".utf8), at: at(150)),
            (cycleID: "c1", kind: "finding", detail: Data("c1-finding".utf8), at: at(50)),
            (cycleID: "c2", kind: "engineRun", detail: Data("c2-only".utf8), at: at(100)),
            (cycleID: "c3", kind: "engineRun", detail: Data("c3-a".utf8), at: at(100)),
            (cycleID: "c3", kind: "engineRun", detail: Data("c3-b".utf8), at: at(110)),
            (cycleID: "c4", kind: "engineRun", detail: Data("c4-a".utf8), at: at(100)),
            (cycleID: "c4", kind: "engineRun", detail: Data("c4-b".utf8), at: at(120)),
        ])
        let handed = Handed()
        let removed = try await store.removeEvents(kind: "engineRun", cycleIDs: ["c1", "c2", "c3"], reading: ["dailyReportShown"]) {
            cycleID, recordedAt, detail, context in
            handed.cycles.append(cycleID)
            handed.times[cycleID] = recordedAt
            handed.details[cycleID] = [recordedAt.count - 1: detail(recordedAt.count - 1)]
            handed.context[cycleID] = context.mapValues { $0.map(\.detail) }
            return cycleID == "c1" ? [0, 1, 1, 7] : []
        }
        #expect(removed == 2, "positions 0 and 1 of c1; a repeated or out-of-range position is ignored")
        #expect(handed.cycles == ["c1", "c3"], "a cycle with one row (c2) is not offered; c4 is not in the batch")
        #expect(handed.times["c1"] == [at(100), at(200), at(300)])
        #expect(handed.details["c1"] == [2: Data("c1-a".utf8)])
        #expect(handed.context["c1"] == ["dailyReportShown": [Data("mark".utf8)]])
        #expect(handed.context["c3"] == [:])
        #expect(try await store.events(kind: "engineRun", cycleIDs: ["c1"]).map(\.detail) == [Data("c1-a".utf8)])
        #expect(try await store.eventCountsByKind() == ["engineRun": 6, "dailyReportShown": 1, "finding": 1])

        let none = try await store.removeEvents(kind: "engineRun", cycleIDs: ["c1", "c2", "c3", "c4"]) { _, _, _, _ in [] }
        #expect(none == 0)
        let empty = try await store.removeEvents(kind: "engineRun", cycleIDs: []) { _, _, _, _ in [0] }
        #expect(empty == 0)
        #expect(try await store.eventCount() == 8)
    }
}
