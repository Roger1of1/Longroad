import Foundation
import Testing
@testable import Storage

/// 数据权利的两种删除（阶段 5 B 线，裁定 R-P5-B10、B11）。
@Suite("存储：WHOOP 数据清除与全部删除")
struct VitalsStorePurgeTests {

    private static let at = Date(timeIntervalSince1970: 1_790_000_000)

    /// 8 张表各有行：六种原始观测、结算、四种事件、journal、场景快照、专注会话、实验单元，外加引擎状态行与重授权标志。
    private func populatedStore() async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let kinds: [ObservationKind] = [.cycle, .sleep, .recovery, .workout, .whoopWorkout, .appleDaily]
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Self.at,
            observations: kinds.enumerated().map { index, kind in
                ExportEnvelope.Observation(
                    kind: kind.rawValue, externalID: "\(kind.rawValue)-1", payload: Data([UInt8(index)]),
                    observedAt: Self.at, fetchedAt: Self.at, sourceUpdatedAt: Self.at
                )
            },
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "c1", sleepID: "s1", sourceUpdatedAt: Self.at, settledAt: Self.at,
                    microlives: 1, microlivesLower: 0, microlivesUpper: 2, baselineAgeLower: 30, baselineAgeUpper: 32,
                    statusTier: 1, contextLabels: [], headline: "h", advice: "a", dataQuality: "complete", isProvisional: false
                ),
            ],
            events: ["engineRun", "finding", "settlement", "experimentLifecycle", "degraded"].map { kind in
                ExportEnvelope.Event(recordedAt: Self.at, cycleID: "c1", kind: kind, detail: Data([1]))
            },
            journalTags: [
                ExportEnvelope.JournalTag(
                    cycleStart: Self.at, cycleEnd: Self.at.addingTimeInterval(86_400), question: "Have any alcoholic drinks?",
                    answeredYes: true, notes: ""
                ),
            ],
            sceneSnapshots: [ExportEnvelope.SceneSnapshot(cycleID: "c1", generatedAt: Self.at, reason: "settlement", payload: Data([2]))],
            focusSessions: [
                ExportEnvelope.FocusSession(
                    sessionID: "f1", kind: "reading", start: Self.at, end: Self.at.addingTimeInterval(1_800), endReason: "user",
                    statusTier: 1, readingMinutes: 25, walkingMinutes: 5, segmentsPayload: Data(), costPayload: nil,
                    selfRating: 4, experimentArm: nil, hrCoverage: 0.9
                ),
            ],
            experimentUnits: [
                ExportEnvelope.ExperimentUnit(
                    unitID: "f1#0", sessionID: "f1", readingIndex: 0, cycleID: "c1", plannedStart: Self.at, payload: Data([3]),
                    updatedAt: Self.at
                ),
            ]
        )
        _ = try await store.importEnvelope(envelope)
        try await store.saveEngineSnapshot(Data([4]), engineVersion: "2.5.0", at: Self.at)
        try await store.saveState(featureKey: "_backfill", payload: Data([5]), engineVersion: "backfill-1", at: .distantPast)
        try await store.setWhoopReauthorizationNeeded(true)
        return store
    }

    @Test("WHOOP 清除：删 WHOOP 与日聚合的观测、全部引擎状态、结算、场景快照、journal、除实验生命周期外的事件；留会话与单元")
    func whoopPurgeScope() async throws {
        let store = try await populatedStore()
        #expect(try await store.whoopReauthorizationNeeded())

        try await store.purgeWhoopData(retainingEventKinds: ["experimentLifecycle"])

        let counts = try await store.rowCounts()
        #expect(counts["RawObservation"] == 0)
        #expect(counts["EngineStateRecord"] == 0)
        #expect(counts["DailySettlement"] == 0)
        #expect(counts["SceneSnapshotRecord"] == 0)
        #expect(counts["JournalTag"] == 0)
        #expect(counts["EventLogEntry"] == 1)
        #expect(try await store.events(kind: "experimentLifecycle").count == 1)
        #expect(counts["FocusSessionRecord"] == 1)
        #expect(counts["ExperimentUnitRecord"] == 1)
        #expect(try await store.loadEngineSnapshot() == nil)
        #expect(try await store.whoopReauthorizationNeeded() == false, "标志行与事件都删了，记忆也失效")
    }

    @Test("WHOOP 清除幂等：再清一次删 0 行、结果不变")
    func whoopPurgeIsIdempotent() async throws {
        let store = try await populatedStore()
        let first = try await store.purgeWhoopData(retainingEventKinds: ["experimentLifecycle"])
        let after = try await store.rowCounts()
        #expect(first > 0)
        #expect(try await store.purgeWhoopData(retainingEventKinds: ["experimentLifecycle"]) == 0)
        #expect(try await store.rowCounts() == after)
    }

    @Test("D8: the batch deletes count exactly the rows they remove, and rows the store's context has read do not come back")
    func batchDeletesCountAndForget() async throws {
        let store = try await populatedStore()
        // Read rows through the store's own context first (the import wrote them through another): they are registered in it.
        #expect(try await store.events(kind: "engineRun").count == 1)
        #expect(try await store.latestSceneSnapshot() != nil)
        #expect(try await store.whoopReauthorizationNeeded())

        let before = try await store.rowCounts()
        let purged = try await store.purgeWhoopData(retainingEventKinds: ["experimentLifecycle"])
        let after = try await store.rowCounts()
        // Typed steps: the compiler was slow on the reduce inside the macro (the type-check guard).
        var removed: Int = 0
        for key in before.keys {
            let was: Int = before[key] ?? 0
            let left: Int = after[key] ?? 0
            removed += was - left
        }
        #expect(purged == removed)
        #expect(try await store.events(kind: "engineRun").isEmpty)
        #expect(try await store.latestSceneSnapshot() == nil)

        let remaining = after.values.reduce(0, +)
        #expect(remaining == 3, "the lifecycle event, the session and the unit")
        #expect(try await store.deleteAllRows() == remaining)
        #expect(try await store.events(kind: "experimentLifecycle").isEmpty)
        #expect(try await store.activeFocusSession() == nil)
        #expect(try await store.rowCounts().values.allSatisfy { $0 == 0 })
    }

    @Test("全部删除：8 张表都空；幂等")
    func deleteAll() async throws {
        let store = try await populatedStore()
        #expect(try await store.deleteAllRows() > 0)
        #expect(try await store.rowCounts().values.allSatisfy { $0 == 0 })
        #expect(try await store.deleteAllRows() == 0)
        #expect(try await store.latestSceneSnapshot() == nil)
        #expect(try await store.activeFocusSession() == nil)
    }
}
