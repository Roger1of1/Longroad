import Foundation
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// EV-1 through the real settlement coordinator and the real scene service (`ReportSettlementHarness`): the first scene snapshot
/// that draws a cycle's tier issues its record, which is the tier drawn (the report's display tier and the mark's); later
/// refreshes and a WHOOP correction that pins the tier add nothing; a dashed slope issues nothing. The store side (the fence,
/// concurrency, the backup) is in IngestionTests (`IssuedReadinessLogTests`).
@Suite("Issued readiness through the scene (EV-1): the first drawing issues the tier it draws, once", .serialized)
struct IssuedReadinessSceneTests {

    static func morning(day: Int) -> Date { Fixture.at(day: day, hour: 7.5) }

    @Test("Settle, then draw: one record, the tier drawn (= the report's = the mark's); refreshes and a pinned correction add nothing")
    func firstDrawingIssuesOnce() async throws {
        let harness = try await ReportSettlementHarness(now: Self.morning(day: 0))
        #expect(await harness.settle(day: 0, band: .above, at: Self.morning(day: 0)) == .settled(CycleID("cycle-0")))
        let settlement = try #require(try await harness.store.settlement(forCycle: CycleID("cycle-0")))
        let drawnReport = try #require(try await DailyReportLog.current(store: harness.store, settlement: settlement))
        #expect(try await IssuedReadinessLog.records(store: harness.store).isEmpty, "settling alone issues nothing")

        let drawnAt = Self.morning(day: 0).addingTimeInterval(30)
        harness.scene.clock.set(drawnAt)
        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat, "Go drawn")
        let mark = try #require(try await DailyReportLog.shownMark(store: harness.store, cycleID: CycleID("cycle-0")))
        let records = try await IssuedReadinessLog.records(store: harness.store)
        #expect(records.count == 1)
        let record = try #require(records.first)
        #expect(record == IssuedReadiness.issue(
            report: drawnReport, issuedAt: drawnAt, trigger: ReloadBudget.Reason.settlement.rawValue, engine: nil, nightHRV: .rmssd
        ), "the record says what the drawn report showed, issued at the drawing")
        #expect(record.displayTier == .go && record.displayTier == mark.displayTier && record.displayTier == drawnReport.displayTier)
        #expect(record.reportGeneratedAt == mark.reportGeneratedAt && record.nightSource == .whoop)
        let stored = try await harness.store.events(kind: IssuedReadiness.eventKind)
        #expect(stored.map(\.recordedAt) == [drawnAt] && stored.map(\.cycleID) == ["cycle-0"])

        // Later refreshes of the same cycle add nothing.
        harness.scene.clock.set(drawnAt.addingTimeInterval(600))
        try await harness.scene.service.refreshPosition(reason: .postureOrPosition)
        #expect(try await harness.store.events(kind: IssuedReadiness.eventKind).map(\.detail) == stored.map(\.detail))

        // WHOOP rescoring turns the recomputed tier to Care; the picture stays on the Go shown (R-P7-3), so the record stays too.
        let corrected = await harness.settle(
            day: 0, band: .below, hrv: 40, recoveryUpdatedAt: Fixture.at(day: 0, hour: 8.4),
            at: Self.morning(day: 0).addingTimeInterval(3_600)
        )
        #expect(corrected == .corrected(CycleID("cycle-0")))
        let pinned = try #require(try await DailyReportLog.latest(store: harness.store, cycleID: CycleID("cycle-0")))
        #expect(pinned.displayTier == .go && pinned.revision?.recomputedTier == .care, "the revision lives in the report log")
        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat)
        #expect(try await harness.store.events(kind: IssuedReadiness.eventKind).map(\.detail) == stored.map(\.detail))
        #expect(try await IssuedReadinessLog.records(store: harness.store) == [record])
    }

    @Test("A dashed slope (no tier: the band layer not active) issues nothing; the next cycle's first drawing issues its own record")
    func dashedSlopeIssuesNothing() async throws {
        let harness = try await ReportSettlementHarness(now: Self.morning(day: 0))
        #expect(await harness.settle(day: 0, band: .unavailable, swcBand: false, at: Self.morning(day: 0)) == .settled(CycleID("cycle-0")))
        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.sketch.contains(.dashedGround))
        #expect(try await harness.store.events(kind: IssuedReadiness.eventKind).isEmpty)
        #expect(try await DailyReportLog.shownMark(store: harness.store, cycleID: CycleID("cycle-0")) == nil)

        #expect(await harness.settle(day: 1, band: .within, at: Self.morning(day: 1)) == .settled(CycleID("cycle-1")))
        try await harness.scene.service.refreshAfterSettlement()
        let records = try await IssuedReadinessLog.records(store: harness.store)
        #expect(records.map(\.cycleID) == [CycleID("cycle-1")] && records.map(\.displayTier) == [.steady])
    }
}
