import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// The prune of superseded `engineRun` and `dailyReport` rows through a real store (`SupersededEventPruner`; the data review's
/// D3, Roger, 9 November 2026). The rule itself, with its property tests, is `SupersededEventsTests` (Linux). Here: what the
/// readers read is the same after a prune, a second prune removes nothing, recent rows and unexamined cycles stay, a cancelled
/// prune changes nothing, and a pruned store's backup round-trips byte for byte (the backup rule, docs/architecture.md section 5).
/// Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("Superseded event prune through a store (D3): readers unchanged, idempotent, backups round-trip", .serialized)
struct SupersededEventPrunerTests {

    static let now = SupersededEventsTests.now

    static func daysAgo(_ days: Double) -> Date {
        SupersededEventsTests.daysAgo(days)
    }

    static func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    static func engineRun(_ cycle: String, day: Int = 60, at: Date, store: VitalsStore) async throws {
        try await store.appendEvent(
            cycleID: cycle, kind: EngineService.engineRunEventKind, detail: SupersededEventsTests.run(cycle, day: day), at: at
        )
    }

    static func report(_ report: DailyReport, at: Date, store: VitalsStore) async throws {
        try await DailyReportLog.append(report, at: at, store: store)
    }

    static func mark(_ cycle: String, generatedAt: Date, at: Date, store: VitalsStore) async throws {
        let detail = try CanonicalJSON.encode(ReportShown(reportGeneratedAt: generatedAt, displayTier: .steady))
        try await store.appendEvent(cycleID: cycle, kind: ReportShown.eventKind, detail: detail, at: at)
    }

    /// Three cycles as a store has them after replays, an upgrade's rebuild and a check-in: c1 three engine runs, a core, its
    /// enrichment, a check-in revision and a rebuilt report, shown on its first generation; c2 one engine run and an unshown
    /// core with its enrichment; c3 two engine runs, the newer recorded two days ago.
    static func seed(_ store: VitalsStore) async throws {
        try await engineRun("c1", day: 1, at: daysAgo(40), store: store)
        try await engineRun("c1", day: 1, at: daysAgo(20), store: store)
        try await engineRun("c1", day: 2, at: daysAgo(10), store: store)
        try await engineRun("c2", at: daysAgo(30), store: store)
        try await engineRun("c3", day: 3, at: daysAgo(30), store: store)
        try await engineRun("c3", day: 4, at: daysAgo(2), store: store)

        let shown = SupersededEventsTests.generation
        try await report(SupersededEventsTests.report(enriched: false), at: daysAgo(30), store: store)
        try await report(SupersededEventsTests.report(enriched: true), at: daysAgo(29.9), store: store)
        try await mark("c1", generatedAt: shown, at: daysAgo(29.8), store: store)
        try await report(SupersededEventsTests.report(enriched: true, notes: 1), at: daysAgo(29), store: store)
        try await report(
            SupersededEventsTests.report(generatedAt: daysAgo(12), enriched: true, model: "9.9.9"), at: daysAgo(12), store: store
        )
        try await report(SupersededEventsTests.report(cycle: "c2", generatedAt: daysAgo(20), enriched: false), at: daysAgo(20), store: store)
        try await report(SupersededEventsTests.report(cycle: "c2", generatedAt: daysAgo(20), enriched: true), at: daysAgo(19.9), store: store)
    }

    /// What the readers read: each cycle's latest output (the report history's read and the window's, decoded as their callers
    /// decode them), the latest reports, each cycle's report, shown mark and the stickiness rule's answer for a new report, and
    /// the issued-readiness record's engine facts at `now`.
    struct Readings: Equatable {
        var history: [CycleID: DailyEngineOutput] = [:]
        var window: [CycleID: DailyEngineOutput] = [:]
        var latestReports: [DailyReport] = []
        var latest: [String: DailyReport] = [:]
        var marks: [String: ReportShown] = [:]
        var resolved: [String: DailyReport] = [:]
        var issueFacts: [String: Date] = [:]
    }

    static func readings(_ store: VitalsStore) async throws -> Readings {
        var readings = Readings()
        readings.history = try await ReportHistory.latestOutputs(store: store)
        readings.window = DailyReportAssembler.latestOutputs(in: try await EngineRunWindow.events(in: store, since: daysAgo(120)))
        readings.latestReports = try await DailyReportLog.latestReports(store: store)
        for cycle in ["c1", "c2", "c3"] {
            readings.latest[cycle] = try await DailyReportLog.latest(store: store, cycleID: CycleID(cycle))
            readings.marks[cycle] = try await DailyReportLog.shownMark(store: store, cycleID: CycleID(cycle))
            var existing: [String: [EventLogSnapshot]] = [:]
            for kind in DailyReportLog.kinds {
                existing[kind] = try await store.events(kind: kind, cycleIDs: [cycle])
            }
            let new = SupersededEventsTests.report(cycle: cycle, generatedAt: daysAgo(0.1), enriched: false, tier: .recover, model: "9.9.10")
            readings.resolved[cycle] = DailyReportLog.resolved(new, existing: existing)
            let facts = await IssuedReadinessLog.issueFacts(cycleID: CycleID(cycle), at: now, store: store)
            readings.issueFacts[cycle] = facts.engine?.recordedAt
        }
        return readings
    }

    @Test("A prune removes c1's two older engine runs and c3's older one, c1's core and first enrichment and c2's core; every reader reads the same before and after; a second prune removes nothing")
    func readersReadTheSame() async throws {
        let store = try Self.makeStore()
        try await Self.seed(store)
        let before = try await Self.readings(store)
        #expect(before.history.count == 3 && before.latest.count == 2 && before.marks.count == 1)

        let outcome = try await SupersededEventPruner.prune(store: store, now: Self.now)
        #expect(outcome == SupersededEventPruner.Outcome(
            engineRunsRemoved: 3, reportsRemoved: 3, examinedBefore: Self.now.addingTimeInterval(-SupersededEvents.keepRecent)
        ))
        #expect(try await store.events(kind: EngineService.engineRunEventKind).map(\.recordedAt) == [Self.daysAgo(30), Self.daysAgo(10), Self.daysAgo(2)])
        #expect(try await store.events(kind: DailyReport.eventKind).map(\.recordedAt) == [Self.daysAgo(29), Self.daysAgo(19.9), Self.daysAgo(12)])
        #expect(try await store.events(kind: ReportShown.eventKind).count == 1, "other kinds are never removed")
        #expect(try await Self.readings(store) == before)

        let again = try await SupersededEventPruner.prune(store: store, now: Self.now)
        #expect(again.engineRunsRemoved == 0 && again.reportsRemoved == 0)
    }

    @Test("Rows recorded within keepRecent stay; with `since`, a cycle with no row recorded since is not examined")
    func recentRowsAndSince() async throws {
        let store = try Self.makeStore()
        try await Self.seed(store)
        // A prune at 25 days ago keeps every row recorded after 32 days ago: of everything superseded, only c1's run of 40 days ago
        // was older than that.
        let early = try await SupersededEventPruner.prune(store: store, now: Self.daysAgo(25))
        #expect(early.engineRunsRemoved == 1, "c1's run of 40 days ago")
        #expect(early.reportsRemoved == 0, "every report was recorded after the cutoff of that moment")

        let since = try await SupersededEventPruner.prune(store: store, now: Self.now, since: Self.daysAgo(5))
        #expect(since.engineRunsRemoved == 1, "only c3 has a row since: its older run goes")
        #expect(since.reportsRemoved == 0, "no report recorded since: no cycle examined")
        let all = try await SupersededEventPruner.prune(store: store, now: Self.now)
        #expect(all.engineRunsRemoved == 1 && all.reportsRemoved == 3, "c1's second run and the three reports, left by the runs before")
    }

    @Test("A cancelled prune throws before its first batch and changes nothing")
    func cancelledPruneChangesNothing() async throws {
        let store = try Self.makeStore()
        try await Self.seed(store)
        let count = try await store.eventCount()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await SupersededEventPruner.prune(store: store, now: Self.now)
        }
        await #expect(throws: CancellationError.self) {
            _ = try await task.value
        }
        #expect(try await store.eventCount() == count)
    }

    /// The envelope without its export time, which every export sets anew.
    static func comparable(_ envelope: ExportEnvelope) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: envelope.schemaVersion, engineVersion: envelope.engineVersion, exportedAt: Date(timeIntervalSince1970: 0),
            observations: envelope.observations, settlements: envelope.settlements, events: envelope.events,
            journalTags: envelope.journalTags, sceneSnapshots: envelope.sceneSnapshots, focusSessions: envelope.focusSessions,
            experimentUnits: envelope.experimentUnits, appState: envelope.appState
        )
    }

    @Test("Backups carry the store as it is: a pruned store's export imports into a new store and exports again identically, and a prune there removes nothing; an older, unpruned backup imported into the pruned store brings its superseded rows back, and the next prune leaves exactly the pruned store")
    func prunedStoreRoundTrips() async throws {
        let store = try Self.makeStore()
        try await Self.seed(store)
        let unpruned = try await store.exportEnvelope()
        _ = try await SupersededEventPruner.prune(store: store, now: Self.now)
        let pruned = try await store.exportEnvelope()
        #expect(pruned.events.count == unpruned.events.count - 6)

        let restored = try Self.makeStore()
        _ = try await restored.importEnvelope(pruned)
        #expect(Self.comparable(try await restored.exportEnvelope()) == Self.comparable(pruned))
        let nothing = try await SupersededEventPruner.prune(store: restored, now: Self.now)
        #expect(nothing.engineRunsRemoved == 0 && nothing.reportsRemoved == 0)
        #expect(Self.comparable(try await restored.exportEnvelope()) == Self.comparable(pruned))

        let summary = try await store.importEnvelope(unpruned)
        #expect(summary.inserted == 6, "the six superseded rows come back with the older backup")
        let again = try await SupersededEventPruner.prune(store: store, now: Self.now)
        #expect(again.engineRunsRemoved == 3 && again.reportsRemoved == 3)
        #expect(Self.comparable(try await store.exportEnvelope()) == Self.comparable(pruned))
    }
}
