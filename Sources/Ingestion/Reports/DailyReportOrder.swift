import Foundation
import Insights
import VitalsCore

/// The order in which a cycle's `dailyReport` events count, and its report-shown mark, as pure functions. `DailyReportLog`
/// reads with them, and the prune of superseded reports decides with them (`SupersededEvents.reportsToRemove`), so the two can
/// never disagree about which report is a cycle's latest or which one was shown (9 November 2026; the comparator and the mark
/// rule moved here unchanged from `DailyReportLog`).
public enum DailyReportOrder {

    /// One decoded report: its position among the events handed in, and when its event was recorded.
    public struct Entry: Sendable, Equatable {
        public let position: Int
        public let recordedAt: Date
        public let report: DailyReport
    }

    /// The reports among `events` (one cycle's, in recording order) that decode, in the order whose last one counts
    /// (`DailyReportLog`'s type doc): by the report's own generation time, within `ReportStickiness.generatedAtTolerance`
    /// counting as the same time; at the same time an enriched report (`versions.action` not empty) after one that is not; then
    /// by recording time; then by position. And the positions that do not decode, each with its error.
    public static func ordered(
        _ events: [(recordedAt: Date, detail: Data)]
    ) -> (entries: [Entry], undecodable: [(position: Int, error: String)]) {
        var entries: [Entry] = []
        var undecodable: [(position: Int, error: String)] = []
        for (position, event) in events.enumerated() {
            do {
                let report = try CanonicalJSON.decode(DailyReport.self, from: event.detail)
                entries.append(Entry(position: position, recordedAt: event.recordedAt, report: report))
            } catch {
                undecodable.append((position: position, error: String(describing: error)))
            }
        }
        return (entries.sorted(by: precedes), undecodable)
    }

    /// Whether `lhs` comes before `rhs` in `ordered`'s order.
    static func precedes(_ lhs: Entry, _ rhs: Entry) -> Bool {
        let generated = lhs.report.generatedAt.timeIntervalSince1970 - rhs.report.generatedAt.timeIntervalSince1970
        if abs(generated) > ReportStickiness.generatedAtTolerance { return generated < 0 }
        let lhsEnriched = isEnriched(lhs.report)
        let rhsEnriched = isEnriched(rhs.report)
        if lhsEnriched != rhsEnriched { return rhsEnriched }
        if lhs.recordedAt != rhs.recordedAt { return lhs.recordedAt < rhs.recordedAt }
        return lhs.position < rhs.position
    }

    /// Whether the order tells `lhs` and `rhs` apart only by their positions. Positions follow the store's order of events
    /// recorded at the same moment, which no query promises, so a reader may meet such a pair either way round.
    public static func tied(_ lhs: Entry, _ rhs: Entry) -> Bool {
        let generated = lhs.report.generatedAt.timeIntervalSince1970 - rhs.report.generatedAt.timeIntervalSince1970
        return abs(generated) <= ReportStickiness.generatedAtTolerance
            && isEnriched(lhs.report) == isEnriched(rhs.report)
            && lhs.recordedAt == rhs.recordedAt
    }

    /// The cycle's report-shown mark: the earliest by recording time that decodes (each cycle should have one); nil when none
    /// does.
    public static func shownMark(_ events: [(recordedAt: Date, detail: Data)]) -> ReportShown? {
        events.sorted { $0.recordedAt < $1.recordedAt }.lazy.compactMap { try? CanonicalJSON.decode(ReportShown.self, from: $0.detail) }.first
    }

    private static func isEnriched(_ report: DailyReport) -> Bool {
        !report.versions.action.isEmpty
    }
}
