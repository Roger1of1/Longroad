import Foundation
import Insights
import VitalsCore

/// Section 12, EV-1: the issued-readiness records (the tier as first shown, one record per cycle; `Insights.IssuedReadiness`).
/// Counts, a check that each shown tier is still the cycle's display tier (it is pinned, R-P7-3), and the latest records by
/// category only: no health values, as in the rest of section 12.
enum IssuedReadinessLines {

    /// How many of the latest records the listing shows.
    static let listed = 14

    /// `offset`: the zone the issue times are shown in (the latest row's).
    static func lines(_ dataset: InspectDataset, offset: TimeInterval) -> [String] {
        var lines = ["### Issued readiness (EV-1: the tier as first shown, one record per cycle)", ""]
        let records = dataset.issuedReadiness
        lines.append(
            "Records \(records.count) (`issuedReadiness` events \(dataset.issuedReadinessEventCount); "
                + "\(dataset.issuedReadinessEventCount - records.count) duplicates or undecodable ignored); shown cycles without a record "
                + "\(dataset.shownCyclesWithoutIssuedReadiness) (marked before EV-1, or refused by the erasure fence)."
        )
        guard !records.isEmpty else { return lines }
        let current = Dictionary(dataset.dailyReports.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        let differing = records.filter { record in current[record.cycleID].map { $0.displayTier != record.displayTier } ?? false }
        let revised = records.filter { record in current[record.cycleID]?.revision.map { $0.at > record.issuedAt } ?? false }
        lines.append(
            "Shown tier ≠ the cycle's current display tier: \(differing.count) (0 expected: a shown tier stays); "
                + "cycles whose current report carries a later revision: \(revised.count)."
        )
        let withEngine = records.filter { $0.engine != nil }.count
        let apple = records.filter { $0.nightSource == .appleWatch }.count
        let sdnn = records.filter { $0.nightHRV == .sdnn }.count
        let atSettlement = records.filter { $0.issueTrigger == "settlement" }.count
        lines.append(
            "With engine facts \(withEngine); Apple Watch nights \(apple); SDNN nights \(sdnn); "
                + "issued at a settlement's drawing \(atSettlement)."
        )
        lines.append("")
        var tiers = MarkdownTable(["Tier shown", "Records", "Moved by a display rule", "Shown without a band", "Confidence low"])
        for tier in StatusTier.allCases.reversed() {
            let shown = records.filter { $0.displayTier == tier }
            tiers.append([
                "\(tier)", "\(shown.count)", "\(shown.filter { $0.displayAdjustment != nil }.count)",
                "\(shown.filter { $0.bandUnavailable != nil }.count)", "\(shown.filter { $0.confidence == .low }.count)",
            ])
        }
        lines.append(tiers.render())
        lines.append("")
        lines.append("Latest \(min(Self.listed, records.count)), oldest first:")
        lines.append("")
        var latest = MarkdownTable(["Day", "Issued", "Shown", "Sustained", "Display rule", "Confidence", "Source", "HRV", "Trigger"])
        for record in records.suffix(Self.listed) {
            let rule: String = record.displayAdjustment?.rawValue ?? record.bandUnavailable.map { "no band (\($0.rawValue))" } ?? "—"
            latest.append([
                day(record.day), InspectFormat.timestamp(record.issuedAt, offset: offset), "\(record.displayTier)",
                "\(record.sustainedTier)", rule,
                record.confidence.map { "\($0)" } ?? "—", record.nightSource.rawValue, record.nightHRV?.rawValue ?? "—",
                record.issueTrigger ?? "—",
            ])
        }
        lines.append(latest.render())
        return lines
    }

    static func day(_ day: LocalDay) -> String {
        "\(day.year)-\(InspectFormat.padded(day.month, 2))-\(InspectFormat.padded(day.day, 2))"
    }
}
