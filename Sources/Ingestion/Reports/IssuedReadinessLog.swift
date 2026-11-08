import Foundation
import Insights
import ModelEngine
import os
import Storage
import VitalsCore

/// Writes and reads issued-readiness records (EV-1; `Insights.IssuedReadiness`, which says when a tier counts as issued and why).
///
/// **Write** (`markShown`, called by `SceneService` after each scene snapshot that draws the report's tier): the cycle's
/// `ReportShown` mark and its `issuedReadiness` record go into the store in one call (`VitalsStore.appendEvents(cycleID:reading:
/// at:decide:)`, one transaction), and only when the cycle has no mark yet. So the record is written exactly when the mark is, from
/// the same report, at the same time, and at most once per cycle: concurrent refreshes cannot both write, and later refreshes of a
/// shown cycle add nothing. The mark itself is written as `DailyReportLog.markShown` always wrote it (same condition, detail and
/// time). Both need the erasure write fence to admit the refresh's ticket, asked inside the same store call, so a pass that read
/// the store before a deletion began leaves neither behind it (the mark since D12, 8 November 2026: the scene's focus-session
/// writes are not gated, so a deletion could purge between the snapshot and the mark). A refused call writes nothing, and the
/// next admitted refresh writes both. A cycle whose record could not be encoded keeps its mark without a record and is never
/// given one later: a missing record means "not issued under EV-1", never a reconstruction.
///
/// Cost: a refresh of a cycle already shown (almost every refresh) makes one indexed read of the cycle's marks, as before. Only
/// the first drawing of a cycle reads the facts beyond the report (the cycle's `engineRun` and `bandUncertainty` events and its
/// recovery) and then the cycle's events in the atomic call. A failed read of those facts leaves them out of the record (`engine`
/// / `nightHRV` / `tierProbabilities` nil); it never stops the mark.
///
/// RD-1 (2 November 2026, shadow only): the record's `tierProbabilities` come from the `bandUncertainty` event that the engine run
/// behind the record's engine facts wrote (`EngineService`: the same run writes both, with one `recordedAt`), so the vector was
/// computed from what the engine knew when it decided the tier shown, never later.
public enum IssuedReadinessLog {

    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    /// The two kinds the write reads in its store call.
    static let kinds = [ReportShown.eventKind, IssuedReadiness.eventKind]

    /// What one `markShown` call wrote.
    public struct Outcome: Sendable, Equatable {
        public let markWritten: Bool
        public let recordWritten: Bool

        public init(markWritten: Bool, recordWritten: Bool) {
            self.markWritten = markWritten
            self.recordWritten = recordWritten
        }

        public static let none = Outcome(markWritten: false, recordWritten: false)
    }

    // MARK: - Write

    /// Records that `report`'s tier was first drawn at `at` (the snapshot's `generatedAt`): the `ReportShown` mark and, when `admit()`
    /// lets it, the issued-readiness record (type doc). `trigger` = the snapshot row's `reason`. Nothing is written for a report
    /// without a tier or a cycle that already has its mark. Throws only what the mark's own write throws.
    @discardableResult
    public static func markShown(
        _ report: DailyReport, at: Date, trigger: String?, store: VitalsStore, admit: @escaping @Sendable () -> Bool
    ) async throws -> Outcome {
        guard let tier = report.displayTier else { return .none }
        let cycleID = report.cycleID.rawValue
        // The cheap look: a shown cycle (almost every refresh) stops here. The atomic call below decides either way.
        guard try await store.events(kind: ReportShown.eventKind, cycleIDs: [cycleID]).isEmpty else { return .none }
        let mark = try CanonicalJSON.encode(ReportShown(reportGeneratedAt: report.generatedAt, displayTier: tier))
        let record: Data? = await encodedRecord(report, at: at, trigger: trigger, store: store)
        let written = try await store.appendEvents(cycleID: cycleID, reading: kinds, at: at) { existing in
            guard (existing[ReportShown.eventKind] ?? []).isEmpty else { return [] }
            // D12 (8 November 2026): the mark is behind the fence too. A deletion that purged after this refresh's snapshot was
            // admitted would otherwise be followed by a mark that survives Delete All Data.
            guard admit() else { return [] }
            var pending: [VitalsStore.PendingEvent] = [(ReportShown.eventKind, mark)]
            if let record, (existing[IssuedReadiness.eventKind] ?? []).isEmpty {
                pending.append((IssuedReadiness.eventKind, record))
            }
            return pending
        }
        return Outcome(
            markWritten: written.contains { $0.kind == ReportShown.eventKind },
            recordWritten: written.contains { $0.kind == IssuedReadiness.eventKind }
        )
    }

    /// The record's bytes for `report` drawn at `at`, with the facts the store holds by then; nil when it cannot be built or encoded
    /// (logged: the mark is written without it).
    static func encodedRecord(_ report: DailyReport, at: Date, trigger: String?, store: VitalsStore) async -> Data? {
        let facts = await issueFacts(cycleID: report.cycleID, at: at, store: store)
        guard let issued = IssuedReadiness.issue(
            report: report, issuedAt: at, trigger: trigger, engine: facts.engine, nightHRV: facts.nightHRV, band: facts.band
        ) else { return nil }
        do {
            return try CanonicalJSON.encode(issued)
        } catch {
            logger.error("Issued readiness could not be encoded, the mark goes alone: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// The facts beyond the report known at `at`: the cycle's latest decodable `engineRun` recorded by then (and its record time),
    /// the band shadow that the same engine run recorded (RD-1; none when that run wrote none), and which HRV the cycle's recovery
    /// holds. A failed read leaves that fact out (logged).
    static func issueFacts(
        cycleID: CycleID, at: Date, store: VitalsStore
    ) async -> (
        engine: (output: DailyEngineOutput, recordedAt: Date)?, nightHRV: IssuedReadiness.NightHRV?,
        band: SWCBandUncertainty.Shadow?
    ) {
        var engine: (output: DailyEngineOutput, recordedAt: Date)?
        do {
            let events = try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: [cycleID.rawValue])
            engine = latestOutput(in: events, cycleID: cycleID, by: at)
        } catch {
            logger.error("Engine output for issued readiness not readable: \(String(describing: error), privacy: .public)")
        }
        var band: SWCBandUncertainty.Shadow?
        if let engine {
            do {
                let events = try await store.events(kind: EngineService.bandUncertaintyEventKind, cycleIDs: [cycleID.rawValue])
                band = bandShadow(in: events, cycleID: cycleID, recordedAt: engine.recordedAt)
            } catch {
                logger.error("Band shadow for issued readiness not readable: \(String(describing: error), privacy: .public)")
            }
        }
        var nightHRV: IssuedReadiness.NightHRV?
        do {
            nightHRV = IssuedReadiness.NightHRV.of(try await store.recovery(forCycle: cycleID))
        } catch {
            logger.error("Recovery for issued readiness not readable: \(String(describing: error), privacy: .public)")
        }
        return (engine, nightHRV, band)
    }

    /// The last decodable band shadow of `cycleID` among `events` (record order) that was recorded at `recordedAt` exactly: the
    /// engine run of the record's engine facts. nil when that run recorded none.
    static func bandShadow(in events: [EventLogSnapshot], cycleID: CycleID, recordedAt: Date) -> SWCBandUncertainty.Shadow? {
        let decoder = JSONDecoder()
        for event in events.reversed() where event.recordedAt == recordedAt {
            if let shadow = try? decoder.decode(SWCBandUncertainty.Shadow.self, from: event.detail), shadow.cycleID == cycleID {
                return shadow
            }
        }
        return nil
    }

    /// The last decodable output of `cycleID` among `events` (record order) recorded no later than `at`.
    static func latestOutput(
        in events: [EventLogSnapshot], cycleID: CycleID, by at: Date
    ) -> (output: DailyEngineOutput, recordedAt: Date)? {
        let decoder = JSONDecoder()
        for event in events.reversed() where event.recordedAt <= at {
            if let output = try? decoder.decode(DailyEngineOutput.self, from: event.detail), output.cycleID == cycleID {
                return (output, event.recordedAt)
            }
        }
        return nil
    }

    // MARK: - Read

    /// The decodable records among `events`, one per cycle (the earliest, `IssuedReadiness.uniqueIssues`), in issue order.
    /// Undecodable ones are skipped and logged.
    public static func records(in events: [EventLogSnapshot]) -> [IssuedReadiness] {
        let decoded = events.compactMap { event -> IssuedReadiness? in
            do {
                return try CanonicalJSON.decode(IssuedReadiness.self, from: event.detail)
            } catch {
                logger.error("issuedReadiness event not decodable, skipped: \(String(describing: error), privacy: .public)")
                return nil
            }
        }
        return IssuedReadiness.uniqueIssues(decoded)
    }

    /// Every stored record, one per cycle, in issue order.
    public static func records(store: VitalsStore) async throws -> [IssuedReadiness] {
        records(in: try await store.events(kind: IssuedReadiness.eventKind))
    }

    /// The cycle's record; nil when it has none.
    public static func record(store: VitalsStore, cycleID: CycleID) async throws -> IssuedReadiness? {
        records(in: try await store.events(kind: IssuedReadiness.eventKind, cycleIDs: [cycleID.rawValue])).first
    }
}
