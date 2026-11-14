import Foundation
import Insights
import ModelEngine
import os
import Storage
import VitalsCore

/// Writes and reads the figure's daily-age shadow records (`Insights.FigureAgeShadow`, one per cycle; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §10). The settlement writes them and lr-inspect reads them; since phase 2
/// (11 November 2026) the scene draws the current cycle's level (AppCore's `SceneService`, which never recomputes it), Home's
/// Notes say it, and the week strip reads the last seven, recording once the ones it lacks (`backfill(before:store:)`).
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

    // MARK: - The week strip's backfill (phase 2)

    /// Records the figure's age of the last `FigureAgeShadowAssembler.backfillCycles` settled cycles (settled before `now`) that
    /// have none: the week strip's "on first need" (phase 2, 11 November 2026). Those mornings were never shown (they settled before
    /// a build recorded levels, or before their morning had a level), so recording them now makes them sticky from this moment:
    /// each is marked `backfilled` and dated `now`. Each cycle's level comes from its own last `engineRun` and the stored outputs
    /// of the days before it, as the settlement's record does (`FigureAgeShadowAssembler.shadow`), and its day and settlement kind
    /// from its latest report (a cycle without a report, an output or a level is left out). The write checks again, in one store
    /// call, that none of the cycles has a record (`appendEvents(cycleIDs:reading:at:decide:)`), so a record is never overwritten
    /// and a cycle never gets two. Afterwards the strip reads records only. Failures are logged; the records written are returned
    /// (empty when nothing was missing, the cheap path once the strip has been shown).
    @discardableResult
    public static func backfill(before now: Date, store: VitalsStore) async -> [FigureAgeShadow] {
        let limit = FigureAgeShadowAssembler.backfillCycles
        let since = now.addingTimeInterval(-Double(limit * 4) * 86_400)
        do {
            // The last settled cycles: four weeks of settlements are plenty for seven of them, gaps included.
            let settled = try await store.settlements(from: since, to: now).map { CycleID($0.cycleID) }
            let window = Set(settled.suffix(limit * 2).map(\.rawValue))
            let recordedEvents = try await store.events(kind: FigureAgeShadow.eventKind, cycleIDs: window)
            let recorded = Set(records(in: recordedEvents).map(\.cycleID))
            let missing = FigureAgeShadowAssembler.cyclesToBackfill(settled: settled, recorded: recorded, limit: limit)
            guard !missing.isEmpty else { return [] }
            let missingIDs = Set(missing.map(\.rawValue))
            let starts = try await store.cycles(from: since, to: now).filter { missingIDs.contains($0.cycleID.rawValue) }.map(\.start)
            guard let earliest = starts.min() else { return [] }
            let lookback = try await store.cycles(from: earliest.addingTimeInterval(-FigureAgeShadowAssembler.cycleLookback), to: now)
            let runs = try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: Set(lookback.map(\.cycleID.rawValue)))
            let outputs = DailyReportAssembler.latestOutputs(in: runs)
            var made: [FigureAgeShadow] = []
            for cycleID in missing {
                guard let output = outputs[cycleID], let report = try await DailyReportLog.latest(store: store, cycleID: cycleID) else {
                    continue
                }
                let shadow = FigureAgeShadowAssembler.shadow(
                    output: output, earlier: Array(outputs.values), day: report.day, recordedAt: now,
                    settlementKind: report.settlementKind, backfilled: true
                )
                if let shadow { made.append(shadow) }
            }
            guard !made.isEmpty else { return [] }
            var details: [String: Data] = [:]
            for shadow in made {
                details[shadow.cycleID.rawValue] = try CanonicalJSON.encode(shadow)
            }
            let pending: [String: Data] = details
            let written = try await store.appendEvents(cycleIDs: Set(pending.keys), reading: [FigureAgeShadow.eventKind], at: now) {
                existing in
                pending.keys.sorted().compactMap { cycle -> (cycleID: String, events: [VitalsStore.PendingEvent])? in
                    guard (existing[cycle]?[FigureAgeShadow.eventKind] ?? []).isEmpty, let detail = pending[cycle] else { return nil }
                    return (cycleID: cycle, events: [(FigureAgeShadow.eventKind, detail)])
                }
            }
            let writtenIDs = Set(written.map(\.cycleID))
            return made.filter { writtenIDs.contains($0.cycleID.rawValue) }
        } catch {
            logger.error("Figure age backfill not written, the strip shows what is recorded: \(String(describing: error), privacy: .public)")
            return []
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
