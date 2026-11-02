import Foundation
import Ingestion
import Insights
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// Section 12, EV-1: lr-inspect reads the issued-readiness records from the store (one per cycle) and lists them by category.
@Suite("Inspect report section 12: issued readiness (EV-1)", .serialized)
struct IssuedReadinessLinesTests {

    private static func report(cycle: String, day: Int, display: StatusTier, adjustment: DisplayAdjustment? = nil) -> DailyReport {
        DailyReport(
            cycleID: CycleID(cycle), day: LocalDay(year: 2026, month: 10, day: day),
            generatedAt: Date(timeIntervalSince1970: 1_790_000_000 + Double(day) * 86_400),
            versions: EngineVersions(model: "m", age: "a", scene: "s", action: "", insights: Insights.version), settlementKind: .final,
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: 8, asleepHours: 7, hrvQuality: .good, channelsPresent: [.hrv],
                watchWearHours: nil, watchWearAdequate: false
            ),
            baseline: BaselineDepth(validHRVNights: 40, bandEstablished: true), confidence: adjustment == nil ? .high : .low,
            haze: .clear,
            readiness: ReadinessSummary(
                displayTier: display, sustainedTier: adjustment == nil ? display : .go, rawTier: display, displayAdjustment: adjustment,
                bandPosition: nil, rolling7LnRMSSD: nil, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
            ),
            offSignal: .none, bodyAge: nil, action: nil, feel: nil, dataNotes: [], revision: nil
        )
    }

    @Test("Records one per cycle, shown cycles without one, the pinning check, the tier table and the latest records")
    func listsRecords() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let go = Self.report(cycle: "a", day: 1, display: .go)
        let steady = Self.report(cycle: "aw-2026-10-02", day: 2, display: .steady, adjustment: .lowConfidence)
        let premark = Self.report(cycle: "c", day: 3, display: .care)
        for report in [go, steady, premark] {
            try await DailyReportLog.append(report, at: report.generatedAt, store: store)
        }
        try await IssuedReadinessLog.markShown(
            go, at: go.generatedAt.addingTimeInterval(60), trigger: "settlement", store: store, admit: { true }
        )
        try await IssuedReadinessLog.markShown(
            steady, at: steady.generatedAt.addingTimeInterval(60), trigger: "session", store: store, admit: { true }
        )
        // Marked the way it was before EV-1: a shown cycle without a record.
        try await DailyReportLog.markShown(premark, at: premark.generatedAt.addingTimeInterval(60), store: store)
        // A second record for cycle "a" (a merged backup) and an undecodable one: ignored.
        let duplicate = try #require(IssuedReadiness.issue(
            report: go, issuedAt: go.generatedAt.addingTimeInterval(7_200), trigger: "backup", engine: nil, nightHRV: nil
        ))
        try await store.appendEvent(
            cycleID: "a", kind: IssuedReadiness.eventKind, detail: try CanonicalJSON.encode(duplicate), at: duplicate.issuedAt
        )
        try await store.appendEvent(cycleID: "x", kind: IssuedReadiness.eventKind, detail: Data("{".utf8), at: go.generatedAt)

        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.issuedReadiness.map(\.cycleID.rawValue) == ["a", "aw-2026-10-02"])
        #expect(dataset.issuedReadiness.first?.issueTrigger == "settlement", "the earliest per cycle")
        #expect(dataset.issuedReadinessEventCount == 4 && dataset.shownCyclesWithoutIssuedReadiness == 1)

        let lines = IssuedReadinessLines.lines(dataset, offset: 0).joined(separator: "\n")
        #expect(lines.contains(
            "Records 2 (`issuedReadiness` events 4; 2 duplicates or undecodable ignored); shown cycles without a record 1"
        ))
        #expect(lines.contains("Shown tier ≠ the cycle's current display tier: 0"))
        #expect(lines.contains("Apple Watch nights 1; SDNN nights 0; issued at a settlement's drawing 1."))
        #expect(lines.contains("| go | 1 | 0 | 0 | 0 |"))
        #expect(lines.contains("| steady | 1 | 1 | 0 | 1 |"))
        #expect(lines.contains("| 2026-10-02 | "), "the latest records by day")
        #expect(lines.contains("| steady | go | lowConfidence | low | appleWatch | — | session |"))

        let section = DataProductSection.render(InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false)))
        #expect(section.contains("### Issued readiness (EV-1: the tier as first shown, one record per cycle)"))
    }

    @Test("An empty store: no records, one line")
    func empty() {
        let dataset = InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory
        )
        let lines = IssuedReadinessLines.lines(dataset, offset: 0)
        #expect(lines.count == 3 && lines.last?.hasPrefix("Records 0 ") == true)
    }
}
