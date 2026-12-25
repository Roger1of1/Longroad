import Foundation
import VitalsCore

/// The figure's daily age as the settlement first decided it for a cycle, recorded once so that it never changes after the fact
/// (design note §10; spec §10.2). **Phase 1: shadow only.** Nothing that draws, says or notifies anything reads it
/// (`ShadowIsolationGuardTests`): it is for lr-inspect section 17 and for Roger's real-data check before any UI.
///
/// **When it is recorded.** At the cycle's first settlement whose engine output gives a level (a score or an override), right after
/// the settlement row and the day's report are written (`Ingestion.FigureAgeShadowLog`): "set once each morning" (Roger's answer
/// to the note's question 5). A settlement without a level (no night or sleep reading and no override) records nothing, so a later
/// settlement of the same cycle may still record one. Once recorded it is never rewritten: a correction, late Apple data or an engine
/// upgrade decides nothing new for that cycle, as the shown slope tier is pinned (`ReportStickiness`). The levels a later
/// recomputation would give are what lr-inspect replays.
///
/// **What it holds.** The level and how it was decided (basis, reason, percentile, the history's size), the score and its weighted
/// parts (heart, sleep length, bedtime, steps; the cycle adjustment when one applied), which cycle and day it is, what kind of
/// settlement recorded it and the rule and engine versions. Only z-based parts and ranks: no heart rate, HRV or sleep value.
///
/// **Immutability and encoding:** one append-only `figureAgeShadow` event per cycle; a store holding two for a cycle (a backup
/// merged into a store that had its own) keeps the earliest (`uniqueRecords`). `CanonicalJSON` (sorted keys, seconds since 1970),
/// synthesized `Codable`; nil fields are left out. Fields added later are optional, so older payloads decode; `recordVersion`
/// changes only when the meaning of an existing field changes. It travels in the encrypted backup with the rest of the event log
/// and never in the wellness export.
public struct FigureAgeShadow: Sendable, Equatable, Codable {
    /// Event kind (`EventLogEntry.kind`). The detail is `CanonicalJSON` of this type.
    public static let eventKind = "figureAgeShadow"
    /// The version this build writes.
    public static let currentRecordVersion = 1

    public let recordVersion: Int
    /// `DailyFigureAge.version` of the rule that decided it.
    public let rulesVersion: String
    /// `ModelEngine.version` of the build that recorded it (its outputs are what the rule read).
    public let engineVersion: String
    public let cycleID: CycleID
    /// The night-anchor local day (`DailyReport.day`, `DailyReportBuilder.day(of:)`).
    public let day: LocalDay
    /// The engine's day index of the cycle (`DailyEngineOutput.dayIndex`).
    public let dayIndex: Int
    /// The settlement's time, which is also the event's record time.
    public let recordedAt: Date
    /// The settlement that recorded it.
    public let settlementKind: SettlementKind

    public let level: FigureAgeLevel
    public let basis: DailyFigureAge.Basis
    public let reason: DailyFigureAge.Reason
    /// The score (after the cycle adjustment) and its weighted parts; nil on an override day without a reading.
    public let score: Double?
    public let night: Double?
    public let sleepLength: Double?
    public let bedtime: Double?
    public let movement: Double?
    /// The cycle adjustment added to a LUTEAL night (nil when none applied).
    public let cycleShift: Double?
    /// The percentile among the history (nil for the fixed cut and overrides).
    public let percentile: Double?
    /// The scored days without an override among the previous 56 when the level was decided.
    public let historyDays: Int
    /// true for a record written after the fact for the week strip (phase 2, 11 November 2026; `FigureAgeShadowLog.backfill`): a
    /// settled cycle of the last seven that had none, because it settled before the build recorded levels or before its morning had
    /// a level. Such a day was never shown, so recording it then makes it sticky from that moment; its level comes from the stored
    /// outputs at that moment rather than at the cycle's own settlement, so lr-inspect leaves it out of its comparison of the
    /// phone's records with the replay (section 17). nil (not encoded) for a record written at the settlement, so older records and
    /// every morning's record encode as before.
    public let backfilled: Bool?

    public init(
        recordVersion: Int = FigureAgeShadow.currentRecordVersion, rulesVersion: String = DailyFigureAge.version, engineVersion: String,
        cycleID: CycleID, day: LocalDay, dayIndex: Int, recordedAt: Date, settlementKind: SettlementKind, level: FigureAgeLevel,
        basis: DailyFigureAge.Basis, reason: DailyFigureAge.Reason, score: Double?, night: Double?, sleepLength: Double?,
        bedtime: Double?, movement: Double?, cycleShift: Double?, percentile: Double?, historyDays: Int, backfilled: Bool? = nil
    ) {
        self.recordVersion = recordVersion
        self.rulesVersion = rulesVersion
        self.engineVersion = engineVersion
        self.cycleID = cycleID
        self.day = day
        self.dayIndex = dayIndex
        self.recordedAt = recordedAt
        self.settlementKind = settlementKind
        self.level = level
        self.basis = basis
        self.reason = reason
        self.score = score
        self.night = night
        self.sleepLength = sleepLength
        self.bedtime = bedtime
        self.movement = movement
        self.cycleShift = cycleShift
        self.percentile = percentile
        self.historyDays = historyDays
        self.backfilled = backfilled == true ? true : nil
    }

    /// Whether the week strip's backfill wrote it (`backfilled`).
    public var isBackfilled: Bool { backfilled == true }

    /// Whether the figure had this day's age on the morning before too, for the same reason (25 December 2026, D-UI-25,
    /// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (a)): the Home Screen widget makes a joke of such an age ("so you look
    /// old") on its first morning only.
    ///
    /// `records`: the records of the days before, in any order (this one may be among them). The morning before is the latest earlier
    /// one, at most `longestGapDays` days back, so one night without a record between changes nothing. A record written after the fact
    /// was never shown (`isBackfilled`) and does not count. false for a grown-up's day: that is no age to joke about.
    public func repeatsTheMorningBefore(in records: [FigureAgeShadow]) -> Bool {
        guard level != .middle else { return false }
        let earlier: [FigureAgeShadow] = records.filter { !$0.isBackfilled && $0.day < day }
        guard let before = earlier.max(by: { $0.day < $1.day }),
              LocalDay.days(from: before.day, to: day) <= Self.longestGapDays else { return false }
        return before.level == level && before.reason == reason
    }

    /// How many days back the morning before may lie (`repeatsTheMorningBefore`).
    public static let longestGapDays = 2

    /// The record of `outcome` for a cycle. Every number is finite by construction (the rule reads only finite readings).
    public init(
        outcome: DailyFigureAge.Outcome, cycleID: CycleID, day: LocalDay, recordedAt: Date, settlementKind: SettlementKind,
        engineVersion: String, backfilled: Bool = false
    ) {
        self.init(
            engineVersion: engineVersion, cycleID: cycleID, day: day, dayIndex: outcome.day, recordedAt: recordedAt,
            settlementKind: settlementKind, level: outcome.level, basis: outcome.basis, reason: outcome.reason,
            score: outcome.score.value, night: outcome.score.night, sleepLength: outcome.score.sleepLength,
            bedtime: outcome.score.bedtime, movement: outcome.score.movement, cycleShift: outcome.cycleShift,
            percentile: outcome.percentile, historyDays: outcome.historyCount, backfilled: backfilled
        )
    }

    /// One record per cycle, the earliest (by `recordedAt`, then input order), in recording order.
    public static func uniqueRecords(_ records: [FigureAgeShadow]) -> [FigureAgeShadow] {
        var seen: Set<CycleID> = []
        return records.enumerated()
            .sorted { ($0.element.recordedAt, $0.offset) < ($1.element.recordedAt, $1.offset) }
            .map(\.element)
            .filter { seen.insert($0.cycleID).inserted }
    }
}
