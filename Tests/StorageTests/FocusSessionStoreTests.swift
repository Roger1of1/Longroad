import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行：建 `ModelContainer` 的 suite 都要 `.serialized`（原因见 `SchemaTests` 顶部）。
@Suite("专注会话存取", .serialized)
struct FocusSessionStoreTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func session(
        id: String, start: TimeInterval, end: TimeInterval? = nil,
        selfRating: Int? = nil
    ) -> FocusSessionSnapshot {
        FocusSessionSnapshot(
            sessionID: id, kind: "reading", start: Date(timeIntervalSince1970: start),
            end: end.map { Date(timeIntervalSince1970: $0) },
            endReason: end == nil ? nil : "user",
            statusTier: 2,
            readingMinutes: 25, walkingMinutes: 5,
            segmentsPayload: Data("segments-\(id)".utf8),
            costPayload: end == nil ? nil : Data("cost-\(id)".utf8),
            selfRating: selfRating, experimentArm: nil, hrCoverage: 0.8
        )
    }

    @Test("写入一场会话，逐字段读回相等")
    func upsertAndReadBack() async throws {
        let store = try makeStore()
        let written = session(id: "s1", start: 1_000)
        try await store.upsertFocusSession(written)
        let active = try #require(try await store.activeFocusSession())
        #expect(active == written)
    }

    @Test("同一 sessionID 再次写入是更新而不是新增一行")
    func upsertBySessionIDReplacesRow() async throws {
        let store = try makeStore()
        try await store.upsertFocusSession(session(id: "s1", start: 1_000))
        // 收尾：同一 sessionID，end/endReason/cost/selfRating 都填上。
        try await store.upsertFocusSession(
            session(id: "s1", start: 1_000, end: 2_500, selfRating: 4)
        )
        let range = try await store.focusSessions(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 10_000)
        )
        #expect(range.count == 1)
        #expect(range.first?.end == Date(timeIntervalSince1970: 2_500))
        #expect(range.first?.selfRating == 4)
        #expect(try await store.activeFocusSession() == nil)
    }

    @Test("活跃会话取 end 为 nil 且 start 最新的那一行")
    func activeSessionIsLatestUnended() async throws {
        let store = try makeStore()
        // 一场已结束的旧会话 + 一场进行中的新会话。
        try await store.upsertFocusSession(session(id: "old", start: 1_000, end: 1_500))
        try await store.upsertFocusSession(session(id: "new", start: 2_000))
        let active = try #require(try await store.activeFocusSession())
        #expect(active.sessionID == "new")
    }

    @Test("没有任何会话，或全部已结束时，活跃会话为 nil")
    func noActiveSessionIsNil() async throws {
        let store = try makeStore()
        #expect(try await store.activeFocusSession() == nil)
        try await store.upsertFocusSession(session(id: "done", start: 1_000, end: 1_500))
        #expect(try await store.activeFocusSession() == nil)
    }

    @Test("focusSessions(from:to:) 按 start 落在区间内取，升序排列")
    func focusSessionsRangeQueryIsAscending() async throws {
        let store = try makeStore()
        try await store.upsertFocusSession(session(id: "late", start: 3_000, end: 3_500))
        try await store.upsertFocusSession(session(id: "early", start: 1_000, end: 1_500))
        try await store.upsertFocusSession(session(id: "outside", start: 9_000, end: 9_500))

        let range = try await store.focusSessions(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 5_000)
        )
        #expect(range.map(\.sessionID) == ["early", "late"])
    }
}
