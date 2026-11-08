import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// EV-1 through a real store (`IssuedReadinessLog`): the cycle's first drawing writes its `ReportShown` mark and its issued-readiness
/// record in one call, from the same report at the same time, and later drawings add nothing (at most one record per cycle, also
/// under concurrent refreshes); the erasure fence refuses the record but not the mark (the mark is written as before); the record
/// carries the facts the store held at issue time; reading keeps the earliest per cycle; the encrypted backup carries the records.
/// Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("Issued readiness log (EV-1): one record per cycle with its mark, behind the fence, facts at issue time, in backups", .serialized)
struct IssuedReadinessLogTests {

    static let start = Date(timeIntervalSince1970: 1_793_400_000)
    static let settledAt = start.addingTimeInterval(8.5 * 3_600)
    /// The first drawing: a minute and a half after the settlement.
    static let drawnAt = settledAt.addingTimeInterval(90)

    static func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// A report for `cycle` that shows `tier` (built directly: a band, its position, a data note), or none (a full haze).
    static func report(cycle: String = "c1", tier: StatusTier? = .go, generatedAt: Date = settledAt) -> DailyReport {
        let readiness = tier.map { tier in
            ReadinessSummary(
                displayTier: tier, sustainedTier: tier, rawTier: tier, displayAdjustment: nil, bandPosition: 0.4,
                rolling7LnRMSSD: 4.1, band: 3.75...4.25, contributors: [], driver: .noClearDriver, tierChange: nil
            )
        }
        return DailyReport(
            cycleID: CycleID(cycle), day: LocalDay(year: 2026, month: 10, day: 31), generatedAt: generatedAt,
            versions: EngineVersions(model: ModelEngine.version, age: "3.6.0", scene: "3.9.0", action: "1.2.0", insights: Insights.version),
            settlementKind: .final,
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: tier != nil, inBedHours: 8, asleepHours: 7.25, hrvQuality: .good,
                channelsPresent: [.restingHeartRate, .hrv], watchWearHours: 12, watchWearAdequate: true
            ),
            baseline: BaselineDepth(validHRVNights: 40, bandEstablished: true), confidence: tier == nil ? nil : .high,
            haze: tier == nil ? .full([.unscorable]) : .clear, readiness: readiness, offSignal: .none, bodyAge: nil, action: nil,
            feel: nil, dataNotes: [DataNote(kind: .deviceChanged)], revision: nil, wakeDay: LocalDay(year: 2026, month: 11, day: 1)
        )
    }

    /// An engine output for `cycle` with the band at `band` (sustained the same), yellow when asked.
    static func output(cycle: String = "c1", band: BandPosition, yellow: Bool = false) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID(cycle), dayIndex: 60,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: true, swcBand: true),
            labels: yellow ? [.feelingUnwell] : [], features: [:], baselineZ: [:], acute: yellow ? .illnessCandidate : .none,
            acuteIsYellow: yellow, cusumStatistic: 0, cusumIsRed: false, band: band, sustainedBand: band, swcRolling7Mean: 4.1,
            longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    /// Appends `output` as an `engineRun` event recorded at `at` (encoded as `EngineService` encodes it).
    static func appendEngineRun(_ output: DailyEngineOutput, at: Date, store: VitalsStore) async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.appendEvent(
            cycleID: output.cycleID.rawValue, kind: EngineService.engineRunEventKind, detail: try encoder.encode(output), at: at
        )
    }

    static func events(_ kind: String, _ store: VitalsStore) async throws -> [EventLogSnapshot] {
        try await store.events(kind: kind)
    }

    @Test("The first drawing writes the mark and the record together, from the same report at the same time; later drawings add nothing")
    func firstDrawingWritesBoth() async throws {
        let store = try Self.makeStore()
        let shown = Self.report()
        try await Self.appendEngineRun(Self.output(band: .above), at: Self.settledAt, store: store)
        let outcome = try await IssuedReadinessLog.markShown(
            shown, at: Self.drawnAt, trigger: "settlement", store: store, admit: { true }
        )
        #expect(outcome == IssuedReadinessLog.Outcome(markWritten: true, recordWritten: true))

        let marks = try await Self.events(ReportShown.eventKind, store)
        let records = try await Self.events(IssuedReadiness.eventKind, store)
        #expect(marks.count == 1 && records.count == 1)
        #expect(marks.first?.recordedAt == Self.drawnAt && records.first?.recordedAt == Self.drawnAt, "issued at the mark's time")
        #expect(records.first?.cycleID == "c1")
        let mark = try #require(try await DailyReportLog.shownMark(store: store, cycleID: CycleID("c1")))
        #expect(mark == ReportShown(reportGeneratedAt: shown.generatedAt, displayTier: .go), "the mark as before EV-1")
        let record = try #require(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c1")))
        // What the report showed, and the mark agrees.
        #expect(record == IssuedReadiness.issue(
            report: shown, issuedAt: Self.drawnAt, trigger: "settlement", engine: (Self.output(band: .above), Self.settledAt),
            nightHRV: nil
        ))
        #expect(record.displayTier == mark.displayTier && record.reportGeneratedAt == mark.reportGeneratedAt)
        #expect(record.band == shown.readiness?.band && record.rolling7Mean == 4.1 && record.issueTrigger == "settlement")

        // Later drawings of the cycle (a later report with another tier, another trigger) add nothing and change nothing.
        let later = Self.report(tier: .care, generatedAt: Self.settledAt.addingTimeInterval(3_600))
        let again = try await IssuedReadinessLog.markShown(
            later, at: Self.drawnAt.addingTimeInterval(4_000), trigger: "postureOrPosition", store: store, admit: { true }
        )
        #expect(again == .none)
        #expect(try await Self.events(ReportShown.eventKind, store).count == 1)
        #expect(try await Self.events(IssuedReadiness.eventKind, store).map(\.detail) == records.map(\.detail))
        #expect(try await IssuedReadinessLog.records(store: store) == [record])
    }

    @Test("At most one record per cycle: concurrent first drawings write one mark and one record, which agree")
    func concurrentDrawings() async throws {
        let store = try Self.makeStore()
        let shown = Self.report()
        let outcomes = await withTaskGroup(of: IssuedReadinessLog.Outcome.self) { group in
            for index in 0..<8 {
                group.addTask {
                    (try? await IssuedReadinessLog.markShown(
                        shown, at: Self.drawnAt.addingTimeInterval(Double(index)), trigger: "refresh-\(index)", store: store,
                        admit: { true }
                    )) ?? IssuedReadinessLog.Outcome.none
                }
            }
            var all: [IssuedReadinessLog.Outcome] = []
            for await outcome in group { all.append(outcome) }
            return all
        }
        #expect(outcomes.filter(\.markWritten).count == 1 && outcomes.filter(\.recordWritten).count == 1)
        let marks = try await Self.events(ReportShown.eventKind, store)
        let records = try await Self.events(IssuedReadiness.eventKind, store)
        #expect(marks.count == 1 && records.count == 1)
        let record = try #require(try await IssuedReadinessLog.records(store: store).first)
        #expect(marks.first?.recordedAt == records.first?.recordedAt && record.issuedAt == records.first?.recordedAt)
        #expect(record.issueTrigger == "refresh-\(Int(record.issuedAt.timeIntervalSince(Self.drawnAt)))", "one call wrote both")
    }

    @Test("The fence's refusal writes nothing, the mark included (D12); the next admitted refresh writes both; no tier writes nothing")
    func fenceAndNoTier() async throws {
        let store = try Self.makeStore()
        let refused = try await IssuedReadinessLog.markShown(
            Self.report(), at: Self.drawnAt, trigger: "session", store: store, admit: { false }
        )
        #expect(refused == .none, "no mark can outlive the deletion that the fence saw")
        #expect(try await Self.events(ReportShown.eventKind, store).isEmpty)
        let admitted = try await IssuedReadinessLog.markShown(
            Self.report(), at: Self.drawnAt.addingTimeInterval(60), trigger: "settlement", store: store, admit: { true }
        )
        #expect(admitted == IssuedReadinessLog.Outcome(markWritten: true, recordWritten: true))
        #expect(try await Self.events(ReportShown.eventKind, store).map(\.recordedAt) == [Self.drawnAt.addingTimeInterval(60)])
        #expect(try await Self.events(IssuedReadiness.eventKind, store).count == 1)

        let dashed = Self.report(cycle: "c2", tier: nil)
        #expect(dashed.displayTier == nil)
        #expect(try await IssuedReadinessLog.markShown(dashed, at: Self.drawnAt, trigger: nil, store: store, admit: { true }) == .none)
        #expect(try await store.events(kind: ReportShown.eventKind, cycleIDs: ["c2"]).isEmpty)
        #expect(try await store.events(kind: IssuedReadiness.eventKind, cycleIDs: ["c2"]).isEmpty)
    }

    @Test("Facts at issue time: the cycle's latest engine output recorded by then (not later, not another cycle's), the night's HRV")
    func factsAtIssueTime() async throws {
        let store = try Self.makeStore()
        try await Self.appendEngineRun(Self.output(band: .within), at: Self.settledAt.addingTimeInterval(-86_400), store: store)
        try await Self.appendEngineRun(Self.output(band: .above, yellow: true), at: Self.settledAt, store: store)
        try await store.appendEvent(
            cycleID: "c1", kind: EngineService.engineRunEventKind, detail: Data("{".utf8), at: Self.settledAt.addingTimeInterval(10)
        )
        try await Self.appendEngineRun(Self.output(cycle: "c2", band: .below), at: Self.settledAt.addingTimeInterval(20), store: store)
        try await Self.appendEngineRun(Self.output(band: .below), at: Self.drawnAt.addingTimeInterval(1), store: store)
        _ = try await store.ingest(
            recovery: RecoveryRecord(
                cycleID: CycleID("c1"), sleepID: SleepID("s1"), scoreState: .scored, userCalibrating: false, restingHeartRate: 51,
                hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: Self.settledAt, hrvSDNN: 44
            ),
            fetchedAt: Self.settledAt
        )
        let facts = await IssuedReadinessLog.issueFacts(cycleID: CycleID("c1"), at: Self.drawnAt, store: store)
        #expect(facts.engine?.recordedAt == Self.settledAt && facts.engine?.output.band == .above)
        #expect(facts.nightHRV == .sdnn)

        try await IssuedReadinessLog.markShown(Self.report(), at: Self.drawnAt, trigger: "settlement", store: store, admit: { true })
        let record = try #require(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c1")))
        let engine = try #require(record.engine)
        #expect(engine.recordedAt == Self.settledAt && engine.band == .above && engine.sustainedBand == .above)
        #expect(engine.acuteIsYellow && engine.acute == .illnessCandidate && engine.labels == [.feelingUnwell])
        #expect(record.nightHRV == .sdnn)

        // A cycle with no engine output and no recovery: the record says so (nil), it is still written.
        try await IssuedReadinessLog.markShown(
            Self.report(cycle: "c3"), at: Self.drawnAt, trigger: "settlement", store: store, admit: { true }
        )
        let bare = try #require(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c3")))
        #expect(bare.engine == nil && bare.nightHRV == nil && bare.displayTier == .go)
    }

    @Test("Reading keeps the earliest record per cycle in issue order and skips undecodable ones")
    func readingKeepsEarliest() async throws {
        let store = try Self.makeStore()
        func detail(cycle: String, at: Date, trigger: String) throws -> Data {
            let issued = try #require(IssuedReadiness.issue(
                report: Self.report(cycle: cycle), issuedAt: at, trigger: trigger, engine: nil, nightHRV: nil
            ))
            return try CanonicalJSON.encode(issued)
        }
        let early = Self.drawnAt
        let late = Self.drawnAt.addingTimeInterval(600)
        let kind = IssuedReadiness.eventKind
        try await store.appendEvent(cycleID: "c1", kind: kind, detail: try detail(cycle: "c1", at: late, trigger: "merged"), at: late)
        try await store.appendEvent(cycleID: "c1", kind: kind, detail: try detail(cycle: "c1", at: early, trigger: "first"), at: early)
        let c2 = try detail(cycle: "c2", at: early.addingTimeInterval(5), trigger: "c2")
        try await store.appendEvent(cycleID: "c2", kind: kind, detail: c2, at: early)
        try await store.appendEvent(cycleID: "c3", kind: kind, detail: Data("{\"recordVersion\":1}".utf8), at: early)
        let records = try await IssuedReadinessLog.records(store: store)
        #expect(records.map(\.issueTrigger) == ["first", "c2"])
        #expect(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c1"))?.issueTrigger == "first")
        #expect(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c3")) == nil)
    }

    @Test("The encrypted backup carries the records byte for byte; the restored store reads the same; a second import adds nothing")
    func backupRoundTrip() async throws {
        let store = try Self.makeStore()
        try await Self.appendEngineRun(Self.output(band: .above), at: Self.settledAt, store: store)
        for (index, cycle) in ["c1", "c2", "c3"].enumerated() {
            try await IssuedReadinessLog.markShown(
                Self.report(cycle: cycle, tier: [.go, .care, .recover][index]),
                at: Self.drawnAt.addingTimeInterval(Double(index) * 86_400), trigger: "settlement", store: store, admit: { true }
            )
        }
        let original = try await Self.events(IssuedReadiness.eventKind, store)
        let originalRecords = try await IssuedReadinessLog.records(store: store)
        #expect(original.count == 3 && originalRecords.map(\.displayTier) == [.go, .care, .recover])

        let sealed = try VitalsExport.encrypt(try await store.exportEnvelope(), passphrase: "ev1", iterations: 1_000)
        let restored = try Self.makeStore()
        _ = try await restored.importEnvelope(try VitalsExport.decrypt(sealed, passphrase: "ev1"))
        let restoredEvents = try await Self.events(IssuedReadiness.eventKind, restored)
        #expect(restoredEvents.map(\.detail) == original.map(\.detail))
        #expect(restoredEvents.map(\.recordedAt) == original.map(\.recordedAt) && restoredEvents.map(\.cycleID) == original.map(\.cycleID))
        #expect(try await IssuedReadinessLog.records(store: restored) == originalRecords)
        #expect(try await Self.events(ReportShown.eventKind, restored).count == 3, "the marks travel with them")

        // Importing the same backup again merges by content: nothing is added.
        _ = try await restored.importEnvelope(try VitalsExport.decrypt(sealed, passphrase: "ev1"))
        #expect(try await Self.events(IssuedReadiness.eventKind, restored).count == 3)
        // A restored cycle is shown: a drawing after the restore adds nothing.
        #expect(try await IssuedReadinessLog.markShown(
            Self.report(cycle: "c1"), at: Self.drawnAt.addingTimeInterval(9 * 86_400), trigger: "settlement", store: restored,
            admit: { true }
        ) == .none)
    }
}
