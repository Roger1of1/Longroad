import Foundation
import Insights
import ModelEngine
import VitalsCore

/// Which stored `engineRun` and `dailyReport` rows a newer row of the same cycle has superseded, so they can be removed (the data
/// review's D3; Roger, 9 November 2026: "清理旧记录加索引"). Pure; `SupersededEventPruner` applies it to the store.
///
/// Why rows pile up: every semantic full replay (an engine, profile, seed, hardware-change or holiday-table change) records every
/// day's `engineRun` again (about 10 KB each), and every engine, Age or Insights upgrade appends a revised `dailyReport` for every
/// cycle; check-ins, enrichments and the next morning's re-run add more. Nothing removed the older copies, so a three-year store
/// could hold 40–60k rows. The rule below keeps exactly what the readers read, traced reader by reader (docs/progress.md, "The
/// storage lane"):
///
/// - **`engineRun`.** Every reader takes, per cycle, the last output that decodes in recording order: the report history and
///   assembler (`DailyReportAssembler.latestOutputs`, `ReportHistory.latestOutputs`), the series and associations, the age inputs,
///   the actions and the acute notifications (`EngineRunWindow`, which reads by recording time and keeps each cycle's latest), the
///   experiment unit and the weekly analysis, the issued-readiness record (the latest recorded by the drawing). The engine's own
///   import dedup asks only whether a cycle has one (`cycleIDs(withEventKind:)`), and nothing reads an older copy (lr-inspect,
///   the replay lab and the trial readers read other kinds). So a cycle keeps its newest row that decodes as its own output, and
///   every row recorded at that moment or later; the rows recorded before it go. A cycle none of whose rows decodes keeps them all.
///   The first, as-issued copy of a day goes too: what was shown is kept by the issued-readiness record (EV-1), not by `engineRun`.
/// - **`dailyReport`.** Readers take the last report in `DailyReportOrder` (`DailyReportLog.latest`, `current`, `latestReports`,
///   the rebuild after an upgrade, the check-in's update, lr-inspect), and the stickiness rule also reads the report the cycle's
///   shown mark points at (`ReportStickiness.anchor`: the shown tier, its display adjustment and the versions an upgrade is judged
///   against). So a cycle keeps its latest report, that anchor, every report the order cannot tell apart from either (`tied`) and
///   every row that does not decode; the other reports go. Their `revision` already carries what was shown.
/// - **Both.** Nothing recorded in the last `keepRecent` goes: the readers that look back by recording time (the check-in's three
///   days of reports; the issued-readiness record, which takes the latest `engineRun` recorded by its drawing) see what they saw.
///   Other kinds are never removed.
///
/// So after a prune every reader returns what it returned before, and a second prune removes nothing.
public enum SupersededEvents {

    /// Rows recorded this recently are never removed: a week, more than the longest look-back by recording time (the check-in's
    /// three days of reports) and the weekly job's own cadence.
    public static let keepRecent: TimeInterval = 7 * 86_400

    /// The rows of one cycle's `engineRun` events to remove, by position. `recordedAt`: the rows' recording times in recording
    /// order; `detail`: a row's detail, read only for rows the decision needs (newest first, until one decodes as `cycleID`'s
    /// output); `cutoff`: rows recorded at or after it stay (now less `keepRecent`). No decoding when nothing could go.
    public static func engineRunsToRemove(cycleID: String, recordedAt: [Date], cutoff: Date, detail: (Int) -> Data) -> [Int] {
        guard recordedAt.count > 1, let newest = recordedAt.last,
              recordedAt.contains(where: { $0 < cutoff && $0 < newest }) else { return [] }
        let decoder = JSONDecoder()
        for position in recordedAt.indices.reversed() {
            guard (try? decoder.decode(DailyEngineOutput.self, from: detail(position)))?.cycleID.rawValue == cycleID else { continue }
            let kept = recordedAt[position]
            return recordedAt.indices.filter { recordedAt[$0] < kept && recordedAt[$0] < cutoff }
        }
        return []
    }

    /// The rows of one cycle's `dailyReport` events to remove, by position. `recordedAt` and `detail` as above (every row's
    /// detail is read once anything could go); `shownMarks`: the cycle's `dailyReportShown` events.
    public static func reportsToRemove(
        recordedAt: [Date], detail: (Int) -> Data, shownMarks: [(recordedAt: Date, detail: Data)], cutoff: Date
    ) -> [Int] {
        guard recordedAt.count > 1, recordedAt.contains(where: { $0 < cutoff }) else { return [] }
        let entries = DailyReportOrder.ordered(recordedAt.indices.map { (recordedAt: recordedAt[$0], detail: detail($0)) }).entries
        guard let latest = entries.last else { return [] }
        var kept: [DailyReportOrder.Entry] = [latest]
        if let shown = DailyReportOrder.shownMark(shownMarks),
           let anchor = ReportStickiness.anchor(for: shown, in: entries.map(\.report)),
           let entry = entries.last(where: { $0.report == anchor }) {
            kept.append(entry)
        }
        let keep = Set(entries.filter { entry in kept.contains { DailyReportOrder.tied($0, entry) } }.map(\.position))
        return entries.filter { !keep.contains($0.position) && $0.recordedAt < cutoff }.map(\.position).sorted()
    }

    /// `cycleIDs` sorted and cut into batches of at most `size` (at least 1), one store call each.
    public static func batches(_ cycleIDs: Set<String>, size: Int) -> [[String]] {
        let sorted = cycleIDs.sorted()
        let step = max(1, size)
        return stride(from: 0, to: sorted.count, by: step).map { Array(sorted[$0..<min($0 + step, sorted.count)]) }
    }
}
