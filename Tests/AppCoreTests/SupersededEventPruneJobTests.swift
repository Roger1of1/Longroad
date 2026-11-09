import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// The weekly prune of superseded event rows (`SupersededEventPruneJob`; the data review's D3, Roger, 9 November 2026). The rule is
/// `SupersededEventsTests` (Linux) and its store glue `SupersededEventPrunerTests`; here: the job's id and cadence, that a run
/// prunes and remembers how far it examined, that the next run examines only the cycles with a row since, and that a backup import
/// makes the next run examine every cycle. **Mac only** (AppCore, SwiftData).
@Suite("SupersededEventPruneJob: weekly, remembers how far it got, forgotten by a backup import", .serialized)
struct SupersededEventPruneJobTests {

    static let now = Date(timeIntervalSince1970: 1_794_000_000)

    static func daysAgo(_ days: Double) -> Date {
        now.addingTimeInterval(-days * 86_400)
    }

    /// An `engineRun` row of `cycle` recorded at `at`, holding that cycle's output (as `EngineService` writes it).
    static func engineRun(_ cycle: String, at: Date) throws -> ExportEnvelope.Event {
        let output = DailyEngineOutput(
            cycleID: CycleID(cycle), dayIndex: 60,
            activeLayers: ActiveLayers(acuteRules: false, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: false),
            labels: [], features: [:], baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: .unavailable, longTermFindings: [], behaviorFindings: [], degradations: []
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return ExportEnvelope.Event(
            recordedAt: at, cycleID: cycle, kind: EngineService.engineRunEventKind, detail: try encoder.encode(output)
        )
    }

    static func backup(_ events: [ExportEnvelope.Event]) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: now,
            observations: [], settlements: [], events: events, journalTags: []
        )
    }

    static func runs(_ cycle: String, _ store: VitalsStore) async throws -> Int {
        try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: [cycle]).count
    }

    @Test("Weekly, a stable id; a run prunes, stores how far it examined; the next run leaves a cycle with no row since alone; without the mark every cycle is examined")
    func prunesAndRemembers() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        let key = AppCoreConstants.WeeklyJobs.eventPruneExaminedBeforeKey
        _ = try await store.importEnvelope(Self.backup([
            try Self.engineRun("c1", at: Self.daysAgo(40)), try Self.engineRun("c1", at: Self.daysAgo(20)),
        ]))
        let job = SupersededEventPruneJob(store: store, defaults: defaults, now: TestClock(Self.now).closure)
        #expect(job.id == "supersededEventPrune" && job.everyWeeks == 1)

        try await job.run(weekIndex: 1)
        #expect(try await Self.runs("c1", store) == 1)
        let examined = Self.now.addingTimeInterval(-SupersededEvents.keepRecent).timeIntervalSince1970
        #expect(defaults.defaults.object(forKey: key) as? Double == examined)

        // Older rows of a cycle with none since the mark (as an older backup brings them) are not examined by the next run.
        _ = try await store.importEnvelope(Self.backup([
            try Self.engineRun("c2", at: Self.daysAgo(40)), try Self.engineRun("c2", at: Self.daysAgo(30)),
        ]))
        try await job.run(weekIndex: 2)
        #expect(try await Self.runs("c2", store) == 2)

        defaults.defaults.removeObject(forKey: key)
        try await job.run(weekIndex: 3)
        #expect(try await Self.runs("c2", store) == 1)
        #expect(try await Self.runs("c1", store) == 1)
    }

    @Test("A backup import removes the prune's mark and its week, so the next settlement's weekly jobs prune every cycle the backup touched")
    func importForgetsThePrune() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        let key = AppCoreConstants.WeeklyJobs.eventPruneExaminedBeforeKey
        defaults.defaults.set(Self.now.timeIntervalSince1970, forKey: key)
        defaults.defaults.set(7, forKey: WeeklyJobRunner.key(SupersededEventPruneJob.jobID))
        defaults.defaults.set(7, forKey: WeeklyJobRunner.key(StoreHistoryPruneJob.jobID))
        _ = try await BackupImport.run(
            Self.backup([try Self.engineRun("c1", at: Self.daysAgo(40)), try Self.engineRun("c1", at: Self.daysAgo(30))]),
            store: store, defaults: defaults, gate: PipelineGate(), adoptRestoredState: { _ in }, engine: { nil }
        )
        #expect(defaults.defaults.object(forKey: key) == nil)
        #expect(defaults.defaults.object(forKey: WeeklyJobRunner.key(SupersededEventPruneJob.jobID)) == nil)
        #expect(defaults.defaults.object(forKey: WeeklyJobRunner.key(StoreHistoryPruneJob.jobID)) as? Int == 7, "other jobs keep their week")
        #expect(try await Self.runs("c1", store) == 2, "the import itself removes nothing")

        try await SupersededEventPruneJob(store: store, defaults: defaults, now: TestClock(Self.now).closure).run(weekIndex: 8)
        #expect(try await Self.runs("c1", store) == 1)
    }
}
