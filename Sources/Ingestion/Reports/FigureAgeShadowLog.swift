import Foundation
import Insights
import ModelEngine
import os
import Storage
import VitalsCore

/// Writes and reads the figure's daily-age shadow records (`Insights.FigureAgeShadow`, one per cycle; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §10). **Phase 1: shadow only**: the settlement writes them, lr-inspect reads
/// them, nothing that draws, says or notifies anything does (`ShadowIsolationGuardTests`).
///
/// **Write** (`record`, called by `SettlementCoordinator.writeSettlement` after the settlement row and the day's report are
/// written, on every settlement with an engine output): when the cycle has no record yet, the stored outputs of the cycles that
/// start in the look-back (`FigureAgeShadowAssembler.cycleLookback`; each cycle's last `engineRun`) and the settlement's fresh
/// output give today's outcome (`FigureAgeShadowAssembler.shadow`), and the record is appended in one store call that checks again
/// that the cycle has none (`VitalsStore.appendEvents(cycleID:reading:at:decide:)`, one transaction). So a cycle gets at most one
/// record, from its first settlement that has a level, and later settlements of it (a correction, a rebuild after the backfill,
/// late Apple data) add nothing: the level never changes after the fact. A morning without a level writes nothing.
///
/// **Never in the way.** A shadow cannot stop a settlement: every failure (a read, an encoding, the write) is logged and dropped,
/// and the next settlement of the cycle tries again. Cost: one indexed read of the cycle's records on every settlement; only the
/// first settlement of a cycle with a level reads the look-back's cycles and their outputs (about 120 decoded outputs).
public enum FigureAgeShadowLog {

    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    // MARK: - Write

    /// Records the cycle's figure age from `output` (the settlement's engine output for `cycle`) unless the cycle has a record.
    /// `row` dates it (`DailyReportBuilder.day(of:)`); `kind` and `at` are the settlement's. Returns the record written, if any.
    @discardableResult
    public static func record(
        cycle: CycleRecord, row: FeatureRow, output: DailyEngineOutput, kind: SettlementKind, at: Date, store: VitalsStore
    ) async -> FigureAgeShadow? {
        let cycleID = cycle.cycleID.rawValue
        do {
            // The cheap look: a cycle that has its record (every settlement after the first) stops here.
            guard try await store.events(kind: FigureAgeShadow.eventKind, cycleIDs: [cycleID]).isEmpty else { return nil }
            let cycles = try await store.cycles(from: cycle.start.addingTimeInterval(-FigureAgeShadowAssembler.cycleLookback), to: cycle.start)
            let ids = Set(cycles.map(\.cycleID.rawValue))
            let earlier = ids.isEmpty
                ? [:] : DailyReportAssembler.latestOutputs(in: try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: ids))
            guard let shadow = FigureAgeShadowAssembler.shadow(
                output: output, earlier: Array(earlier.values), day: DailyReportBuilder.day(of: row), recordedAt: at,
                settlementKind: kind
            ) else { return nil }
            let detail = try CanonicalJSON.encode(shadow)
            let written = try await store.appendEvents(cycleID: cycleID, reading: [FigureAgeShadow.eventKind], at: at) { existing in
                (existing[FigureAgeShadow.eventKind] ?? []).isEmpty ? [(FigureAgeShadow.eventKind, detail)] : []
            }
            return written.isEmpty ? nil : shadow
        } catch {
            logger.error("Figure age shadow not recorded, the next settlement retries: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    // MARK: - Read

    /// The decodable records among `events`, one per cycle (the earliest, `FigureAgeShadow.uniqueRecords`), in recording order.
    /// Undecodable ones are skipped and logged.
    public static func records(in events: [EventLogSnapshot]) -> [FigureAgeShadow] {
        let decoded = events.compactMap { event -> FigureAgeShadow? in
            do {
                return try CanonicalJSON.decode(FigureAgeShadow.self, from: event.detail)
            } catch {
                logger.error("figureAgeShadow event not decodable, skipped: \(String(describing: error), privacy: .public)")
                return nil
            }
        }
        return FigureAgeShadow.uniqueRecords(decoded)
    }

    /// Every stored record, one per cycle, in recording order.
    public static func records(store: VitalsStore) async throws -> [FigureAgeShadow] {
        records(in: try await store.events(kind: FigureAgeShadow.eventKind))
    }
}
