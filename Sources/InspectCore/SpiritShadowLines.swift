import Foundation
import Insights

/// Section 6f: LP4 Step C evidence (31 October 2026): would the spirit Step C draws — an earlier valid energy answer, else the
/// prediction from the body — have matched the energy then answered, and how does the morning-tier spirit the figure actually wore
/// compare on the same answers? `SpiritShadowEvaluation` (Insights) holds the rules, fixed before any stored answer is read; this only
/// formats its report. Descriptive: Roger reads it before Step C.
enum SpiritShadowLines {

    static func lines(_ dataset: InspectDataset) -> [String] {
        lines(SpiritShadowEvaluation.evaluate(dataset.feelCheckIns))
    }

    static func lines(_ report: SpiritShadowEvaluation.Report) -> [String] {
        var lines = ["### 6f. Spirit: would the body-predicted spirit have been right? (LP4 Step C evidence)", ""]
        lines.append(
            "Rules \(report.version), fixed before any answer was read: each energy answer against the spirit its check-in's opening "
                + "would have shown under the current-energy policy (the shadow: an earlier answer still valid, else the body's "
                + "prediction; unknown draws Steady), and against the morning-tier spirit the figure wore then (the comparator), on the "
                + "same answers. The last row scores the body's prediction alone, whatever the source. Bands 1 drained, 2 low, 3 steady, "
                + "4–5 high; error in band steps; bias + = the picture showed less energy than answered."
        )
        lines.append("")
        guard report.answers + report.notCovered > 0 else {
            lines.append("No explicit energy answers in the store yet.")
            return lines
        }
        lines.append(
            "Energy answers: \(report.answers) (\(report.notCovered) more to another question, not read); paired \(report.pairs). "
                + "Not paired: not recorded \(report.notRecorded) (stored before the shadow record, line-art or locked picture, or a "
                + "snapshot without the inputs), corrections \(report.corrections), look-ahead guard \(report.lookAhead) (0 expected), "
                + "other rules version \(report.otherRules), no worn vector \(report.noComparator)."
                + (report.rulesVersion.map { " Policy rules version \($0)." } ?? "")
        )
        guard report.pairs > 0 else { return lines }
        lines.append("")
        var table = MarkdownTable([
            "Spirit shown at the opening", "Pairs", "Shadow: exact", "Mean error", "Bias", "Morning tier: exact", "Mean error", "Bias",
        ])
        for result in report.groups {
            table.append([label(result.group), String(result.pairs)] + cells(result.shadow) + cells(result.comparator))
        }
        lines.append(table.render())
        lines.append("")
        let unreadable = report.groups.filter { $0.pairs > 0 && !$0.isReadable }.map { label($0.group) }
        lines.append(
            unreadable.isEmpty
                ? "Every group with pairs is readable (at least \(SpiritShadowEvaluation.readableMinimumPairs) pairs)."
                : "Too few to read (fewer than \(SpiritShadowEvaluation.readableMinimumPairs) pairs): " + unreadable.joined(separator: "; ")
                    + ". Their counts are the record."
        )
        for result in report.groups where result.pairs > 0 {
            lines.append("")
            lines.append("#### \(label(result.group)): band shown (rows) by band answered (columns)")
            lines.append("")
            lines.append(confusion(result).render())
        }
        return lines
    }

    static func cells(_ score: SpiritShadowEvaluation.Score) -> [String] {
        [
            score.exactMatchRate.map { "\(score.exactMatches) (\(InspectFormat.percent($0)))" } ?? "—",
            InspectFormat.optional(score.meanAbsoluteError, 2),
            score.meanSignedError.map { InspectFormat.signed($0, 2) } ?? "—",
        ]
    }

    /// The shadow's and the comparator's 4 × 4 tables, one above the other. The shadow is what Step C would draw, or the body's
    /// prediction alone for the `bodyPrediction` group.
    static func confusion(_ result: SpiritShadowEvaluation.GroupResult) -> MarkdownTable {
        let bands = SpiritShadowEvaluation.Band.allCases
        var table = MarkdownTable(["Shown \\ answered"] + bands.map(\.rawValue))
        let shadow = result.group == .bodyPrediction ? "Body prediction" : "Step C"
        for (name, score) in [(shadow, result.shadow), ("Morning tier", result.comparator)] {
            for shown in bands {
                table.append(["\(name): \(shown.rawValue)"] + bands.map { String(score.count(shown: shown, answered: $0)) })
            }
        }
        return table
    }

    static func label(_ group: SpiritShadowEvaluation.Group) -> String {
        switch group {
        case .reported: "Reported (an earlier answer still valid)"
        case .predicted: "Predicted from the body (no valid answer)"
        case .unknown: "Unknown (no answer, no prediction: draws Steady)"
        case .stepC: "Step C picture, every pair"
        case .bodyPrediction: "Body prediction, whatever the source"
        }
    }
}
