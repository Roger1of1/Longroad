import Foundation
import Insights
import SceneEngine
import VitalsCore

/// Section 6e: LP4 Step B's freshness check of explicit energy answers (`CurrentEnergyFreshness`, rules fixed in SceneEngine before
/// any stored answer is read; design `docs/plans/2026-10-22-lp4-scene-axes-design.md` §4.3). Descriptive only: Roger revisits LP4-D2
/// (validity, 3 h) and LP4-D3 (no fade) with it before Step C. Below 20 tabled pairs the defaults stand and only the counts are read.
enum SpiritFreshnessLines {

    /// The stored explicit energy answers as the scene reads them (`SceneInputsBuilder.currentEnergyReports` in AppCore, which
    /// InspectCore does not depend on): available when observed, the check-in id as record id. The loader keeps neither the check-in's
    /// entry nor its question here, so `surface` is empty and the version the first (the check uses no surface, and every version covered
    /// has the same mapping).
    static func reports(_ responses: [EnergyResponse]) -> [CurrentEnergyReport] {
        responses.map { response in
            CurrentEnergyReport(
                value: response.energy, observedAt: response.recordedAt, availableAt: response.recordedAt, surface: "",
                questionVersion: SceneConstants.Scene.CurrentEnergy.questionVersions.lowerBound, recordID: response.id
            )
        }
    }

    /// Scene days use the fixed offset `offset` (the latest cycle's, as section 6d does).
    static func lines(_ dataset: InspectDataset, offset: TimeInterval) -> [String] {
        var lines = ["### 6e. Spirit: how long an energy answer stays true (LP4 Step B)", ""]
        let sleeps = dataset.sleeps.map { SleepEpisode(start: $0.start, end: $0.end) }
        let report = CurrentEnergyFreshness.report(
            answers: reports(dataset.energyResponses), sleeps: sleeps, calendar: Calendar.deterministic(offset: offset)
        )
        guard report.answers > 0 else {
            lines.append("No explicit energy answers in the store yet: LP4-D2 (3 h) and LP4-D3 (no fade) stand.")
            return lines
        }
        lines.append(
            "\(report.answers) answers (\(report.corrections) dropped as corrections) on \(report.daysWithAnswers) of \(report.sceneDays) "
                + "scene days (04:00 to 04:00, offset \(InspectFormat.offsetLabel(offset))); \(report.pairs) same-day pairs without sleep "
                + "between them, \(report.pairsBeyond6Hours) of them over 6 h (not tabled)."
        )
        lines.append(
            report.isReadable
                ? "Readable (at least \(CurrentEnergyFreshness.readableMinimumPairs) tabled pairs)."
                : "Too few pairs to read (fewer than \(CurrentEnergyFreshness.readableMinimumPairs) tabled): LP4-D2 and LP4-D3 stand; the counts are the record."
        )
        lines.append("")
        var table = MarkdownTable([
            "Age of the earlier answer", "Pairs", "Hold: exact", "Hold: mean error", "Fade after 90 min: exact", "Fade: mean error",
        ])
        for row in report.rows {
            table.append([
                label(row.bucket), String(row.hold.pairs),
                row.hold.exactMatchRate.map(InspectFormat.percent) ?? "—", InspectFormat.optional(row.hold.meanAbsoluteError, 2),
                row.fade.exactMatchRate.map(InspectFormat.percent) ?? "—", InspectFormat.optional(row.fade.meanAbsoluteError, 2),
            ])
        }
        lines.append(table.render())
        lines.append("")
        lines.append("Bands 1–2 / 3 / 4–5; error in band steps. Share of waking time spirit would show a reported band:")
        lines.append("")
        var coverage = MarkdownTable(["Validity", "Shown (h)", "Waking (h)", "Share"])
        for row in report.coverage {
            coverage.append([
                label(row.window), InspectFormat.hours(row.shownSeconds), InspectFormat.hours(row.wakingSeconds),
                row.share.map(InspectFormat.percent) ?? "—",
            ])
        }
        lines.append(coverage.render())
        return lines
    }

    static func label(_ bucket: CurrentEnergyFreshness.AgeBucket) -> String {
        switch bucket {
        case .upTo90Minutes: "≤ 90 min"
        case .upTo3Hours: "90 min – 3 h"
        case .upTo6Hours: "3 – 6 h"
        }
    }

    static func label(_ window: CurrentEnergyFreshness.CoverageWindow) -> String {
        switch window {
        case .ninetyMinutes: "90 min"
        case .threeHours: "3 h (LP4-D2 default)"
        case .untilNextSleep: "until the next sleep"
        }
    }
}
