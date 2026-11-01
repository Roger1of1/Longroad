import Foundation

/// Number formatting for the reports: integer arithmetic after one rounding, ASCII digits, no locale, so the same report has the same
/// bytes everywhere.
enum TrialText {

    /// `value` with `digits` decimals ("0.125", "-0.040").
    static func fixed(_ value: Double, _ digits: Int = 3) -> String {
        guard value.isFinite else { return "—" }
        var scale = 1
        for _ in 0..<digits { scale *= 10 }
        let scaled = (value * Double(scale)).rounded()
        let magnitude = Int(abs(scaled))
        let whole = magnitude / scale
        let fraction = String(magnitude % scale)
        let padded = String(repeating: "0", count: max(0, digits - fraction.count)) + fraction
        let sign = scaled < 0 ? "-" : ""
        return digits > 0 ? "\(sign)\(whole).\(padded)" : "\(sign)\(whole)"
    }

    /// With an explicit sign ("+0.012", "-0.034", "0.000").
    static func signed(_ value: Double, _ digits: Int = 3) -> String {
        let text = fixed(value, digits)
        return value > 0 && text.contains(where: { $0 != "0" && $0 != "." }) ? "+" + text : text
    }

    static func optional(_ value: Double?, _ digits: Int = 3) -> String {
        value.map { fixed($0, digits) } ?? "—"
    }

    static func interval(_ interval: TrialStatistics.Interval?) -> String {
        guard let interval else { return "—" }
        return "[\(signed(interval.lower)), \(signed(interval.upper))]"
    }

    static func percent(_ share: Double) -> String { fixed(share * 100, 1) + " %" }

    /// "0.25", "0.5", "1", "4".
    static func lambda(_ value: Double) -> String {
        var text = fixed(value, 2)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    static func table(_ header: [String], _ rows: [[String]]) -> [String] {
        func line(_ cells: [String]) -> String { "| " + cells.map { $0.replacingOccurrences(of: "|", with: "/") }.joined(separator: " | ") + " |" }
        return [line(header), "|" + header.map { _ in "---" }.joined(separator: "|") + "|"] + rows.map(line)
    }

    static func counts(_ counts: [String: Int]) -> String {
        counts.isEmpty ? "none" : counts.keys.sorted().map { "\($0) \(counts[$0, default: 0])" }.joined(separator: ", ")
    }
}

/// Markdown for the two reports. Pure: the same report gives the same text.
public enum TrialReportText {

    public static func markdown(_ report: TrialDevelopmentReport) -> String {
        var lines = ["# LP6 development analysis (protocol section 9, step 1)", ""]
        lines.append(
            "Analysis `\(report.version)`, block `\(report.blockID)`, as of \(TrialCalendar.timestamp(report.asOf)), "
                + "D_dev \(TrialCalendar.timestamp(report.developmentCutoff))."
        )
        let due = report.awaitingFirstResponse > 0
            ? "not before \(TrialCalendar.timestamp(report.dueAt)): a cohort participant without a matched response by D_dev + 28 days leaves the cohort then"
            : TrialCalendar.timestamp(report.dueAt)
        var open: [String] = []
        if report.openPeriods > 0 {
            open.append(
                "\(report.openPeriods) cohort development period(s) still open"
                    + (report.awaitingFirstResponse > 0 ? " (\(report.awaitingFirstResponse) not begun: no matched response yet)" : "")
            )
        }
        if report.asOf < report.developmentCutoff { open.append("the cohort enrols until D_dev") }
        if open.isEmpty { open.append("the registered date has not come") }
        lines.append(
            "Registered run: the first day after every cohort participant's development period has ended (\(due)), no later than "
                + "\(TrialCalendar.timestamp(report.latestAt)). "
                + (report.isDue ? "This run is due." : "**Provisional:** \(open.joined(separator: "; ")); this is not the registered run.")
        )
        lines.append("")
        lines.append("## Participants")
        lines.append("")
        lines += TrialText.table(
            ["Role", "Participants"], PreparedParticipant.Role.allCases.map { [$0.rawValue, "\(report.roles[$0.rawValue, default: 0])"] }
        )
        if !report.duplicateStudyIDs.isEmpty {
            lines.append("")
            lines.append("Study ids given more than once (only the first copy is read): \(report.duplicateStudyIDs.joined(separator: ", ")).")
        }
        lines.append("")
        lines.append("## λ selection (section 6)")
        lines.append("")
        lines.append(
            "Participant-weighted prequential ordinal error of the stored development-period C1 entries: \(report.selectionParticipants) "
                + "cohort participants, \(report.selectionPairs) scored pairs. Lowest wins; ties go to the larger λ."
        )
        lines.append("")
        lines += TrialText.table(
            ["Candidate", "λ", "Error"],
            report.lambdaErrors.map { [$0.candidateID, TrialText.lambda($0.lambda), TrialText.optional($0.error)] }
        )
        lines.append("")
        if let selected = report.selected {
            lines.append("**Selected: \(selected.candidateID) (λ = \(TrialText.lambda(selected.lambda))).**"
                + (report.tied.isEmpty ? "" : " Tied: \(report.tied.joined(separator: ", ")); the larger λ was taken."))
        } else {
            lines.append("No λ selected: the development cohort has no scored development-period pair.")
        }
        lines.append("")
        lines.append("## Paired-difference SD at the selected λ (section 9 step 1, for section 12)")
        lines.append("")
        lines.append(
            "Participant-level SD of mean |C1 − y| − mean |F0-display − y|: "
                + (report.differenceSD.map { TrialText.fixed($0) } ?? "— (needs two participants)")
                + " over \(report.differenceSDParticipants) participant(s). The mean of this difference is a contrast and is not shown."
        )
        lines.append("")
        lines.append("## Missingness (development cohort, development period)")
        lines.append("")
        let missing = report.missingness
        lines += TrialText.table(["Item", "Count"], [
            ["Eligible energy answers (cleaned)", "\(missing.eligibleResponses)"],
            ["Matched", "\(missing.matchedResponses)"],
            ["Unmatched: no record in the 45–75 min window", "\(missing.uncoveredResponses)"],
            ["Unmatched: every record in the window taken by an earlier answer", "\(missing.displacedResponses)"],
            ["Matched to a record outside the block", "\(missing.matchedOutsideBlock)"],
            ["Matched but not scorable (\(TrialText.counts(missing.incomplete)))", "\(missing.incomplete.values.reduce(0, +))"],
            ["Scored pairs", "\(missing.scoredPairs)"],
            ["Records issued (in block)", "\(missing.records)"],
            ["Records matched / missing an outcome / window still open", "\(missing.recordsMatched) / \(missing.recordsMissing) / \(missing.recordsPending)"],
            ["Records without a shadow block", "\(missing.recordsWithoutShadowBlock)"],
            ["Fallback C1 entries (\(TrialText.counts(missing.fallbackEntries)))", "\(missing.fallbackEntries.values.reduce(0, +))"],
            ["Answers dropped: energy outside 1–5 / duplicate id / corrected", "\(missing.invalidAnswers) / \(missing.duplicateAnswers) / \(missing.correctedAnswers)"],
            ["Stored events that could not be decoded (recorded in the period)", "\(missing.decodingFailures)"],
        ])
        lines += notes(report.notes)
        lines.append("")
        lines.append(
            "This report holds no contrast means and no promotion statistics (section 9 step 1). Next: the interim amendment (section 9 "
                + "step 2) commits the selected λ, the analysis code hash, Δ* and the confirmation size before any final-evaluation data are read."
        )
        return lines.joined(separator: "\n") + "\n"
    }

    public static func markdown(_ report: TrialFinalReport) -> String {
        var lines = ["# LP6 final analysis (protocol section 9, step 3)", ""]
        let lock = report.lock
        lines.append(
            "Analysis `\(report.version)`, block `\(report.blockID)`, as of \(TrialCalendar.timestamp(report.asOf)), "
                + "D_dev \(TrialCalendar.timestamp(report.developmentCutoff))."
        )
        lines.append(
            "Interim amendment: lock commit `\(lock.commit)`, λ = \(TrialText.lambda(lock.lambda)) (\(lock.candidateID ?? "?")), "
                + "divergent-share level \(TrialText.percent(lock.divergentShareLevel)), Δ* "
                + (lock.declaredEffect.map { TrialText.signed($0) } ?? "not given") + ", confirmation size \(lock.targetParticipants) participants"
                + (lock.targetHeldOut.map { " (\($0) held out)" } ?? "") + "."
        )
        lines.append(
            "Participants contributing final-evaluation data: \(report.contributing) (held out \(report.contributingHeldOut)). "
                + PreparedParticipant.Role.allCases.map { "\($0.rawValue) \(report.roles[$0.rawValue, default: 0])" }.joined(separator: ", ") + "."
        )
        if !report.duplicateStudyIDs.isEmpty {
            lines.append("Study ids given more than once (only the first copy is read): \(report.duplicateStudyIDs.joined(separator: ", ")).")
        }
        lines.append("")
        guard report.isDue else {
            lines.append(
                "**Not due:** the registered final analysis runs once, when the confirmation size is reached (section 9 step 3). "
                    + "No outcome statistic is computed; only counts follow."
            )
            lines.append("")
            lines += participantCounts(report)
            lines += notes(report.notes)
            return lines.joined(separator: "\n") + "\n"
        }

        lines.append("## Decision (section 13)")
        lines.append("")
        lines.append("**\(report.decision?.rawValue ?? "—")**")
        lines.append("")
        lines += TrialText.table(["#", "Condition", "Met", "Values"], report.conditions.map { condition in
            ["\(condition.number)", condition.title, condition.met.map { $0 ? "yes" : "no" } ?? "not evaluable (not met)", condition.detail]
        })
        lines.append("")
        lines.append(
            "Divergent share of matched final-evaluation forecasts (F0-display ≠ F0-fixed): "
                + (report.divergence.matchedShare.map { TrialText.percent($0) } ?? "—")
                + " against the registered level \(TrialText.percent(lock.divergentShareLevel))."
        )
        if report.gridMayHurt {
            lines.append(
                "F0-fixed beats F0-display (95 % CI upper bound < 0) on a sufficiently divergent sample: evidence that the current "
                    + "four-parameter grid may hurt. Report to Roger; no automatic change (LP6-Q11)."
            )
        }
        lines.append("Promotion changes engine output and follows the versioning, fingerprint and Mac-validation rules.")
        lines.append("")
        lines.append("## Ordinal error and contrasts (section 7)")
        lines.append("")
        lines.append(
            "Per participant the mean |predicted − observed| over three bands, then the equal-weight mean across participants. "
                + "95 % intervals: paired participant bootstrap, \(TrialConstants.resamples) resamples, seed 0x4C5036, percentile."
        )
        for group in report.groups + [report.divergentSubset].compactMap({ $0 }) {
            lines.append("")
            lines.append("### \(group.name): \(group.participants) participants, \(group.pairs) pairs")
            lines.append("")
            lines += TrialText.table(["Method", "Error", "Exact band"], group.scores.map { score in
                [score.method, TrialText.optional(score.error), score.agreement.map { TrialText.percent($0) } ?? "—"]
            })
            lines.append("")
            lines += TrialText.table(["Contrast", "Estimate", "95 % CI"], group.contrasts.map { contrast in
                [contrast.name, contrast.estimate.map { TrialText.signed($0) } ?? "—", TrialText.interval(contrast.interval)]
            })
        }
        lines.append("")
        lines.append("## Comparator divergence (section 7)")
        lines.append("")
        let divergence = report.divergence
        lines.append(
            "F0-display ≠ F0-fixed in \(divergence.issuedDivergent) of \(divergence.issued) issued final-evaluation forecasts"
                + (divergence.issuedShare.map { " (\(TrialText.percent($0)))" } ?? "") + " and in \(divergence.matchedDivergent) of "
                + "\(divergence.matched) matched ones" + (divergence.matchedShare.map { " (\(TrialText.percent($0)))" } ?? "")
                + ". The subset is fixed at issue time, independently of the outcome."
        )
        let runs = report.participants.map(\.calibratorRuns).reduce(0, +)
        let moves = report.participants.map(\.calibratorMoves).reduce(0, +)
        let firstMove = report.participants.compactMap(\.firstMove).min()
        lines.append(
            "Production calibrator during follow-up: \(runs) runs, \(moves) with a parameter move, first move "
                + (firstMove.map { TrialCalendar.timestamp($0) } ?? "—") + "; per participant in the table below."
        )
        lines.append("")
        lines.append("## Strata (point estimates, participant-weighted; descriptive)")
        lines.append("")
        lines.append(
            "Exposure strata use only what was on screen when the answer was given; the exposure analysis cannot by itself satisfy or "
                + "block promotion. Δ₁ in stratum (c) is the one to read beside the primary."
        )
        lines.append("")
        // Scores are in group order: F0-display, F0-fixed, C1, B-mid, B-freq, B-clock, B-persist.
        func error(_ stratum: TrialFinalReport.Stratum, _ index: Int) -> String {
            index < stratum.scores.count ? TrialText.optional(stratum.scores[index].error) : "—"
        }
        let age = "B-persist answer age"
        lines += TrialText.table(
            ["Dimension", "Value", "Participants", "Pairs", "C1", "F0-display", "F0-fixed", "Δ₁", "C1 − F0-fixed", "F0-fixed − F0-display"],
            report.strata.filter { $0.dimension != age }.map { stratum in
                [stratum.dimension, stratum.value, "\(stratum.participants)", "\(stratum.pairs)", error(stratum, 2), error(stratum, 0), error(stratum, 1)]
                    + stratum.contrasts.map { $0.estimate.map { TrialText.signed($0) } ?? "—" }
            }
        )
        lines.append("")
        lines.append("B-persist error by the age of the answer it repeats (for comparison with LP4-D2's 3 h validity):")
        lines.append("")
        lines += TrialText.table(
            ["Answer age at issue", "Participants", "Pairs", "B-persist", "C1", "F0-display"],
            report.strata.filter { $0.dimension == age }.map { stratum in
                [stratum.value, "\(stratum.participants)", "\(stratum.pairs)", error(stratum, 6), error(stratum, 2), error(stratum, 0)]
            }
        )
        lines.append("")
        lines.append("## Low band (pooled pairs; rule \"predicted low\")")
        lines.append("")
        lines += TrialText.table(["Method", "Predicted low", "Precision", "Recall"], report.lowBand.map { row in
            [
                row.method, "\(row.predictedLow)",
                row.predictedLow > 0 ? TrialText.percent(Double(row.truePositives) / Double(row.predictedLow)) : "—",
                row.observedLow > 0 ? TrialText.percent(Double(row.truePositives) / Double(row.observedLow)) : "—",
            ]
        })
        lines.append("")
        lines += participantCounts(report)
        lines += notes(report.notes)
        return lines.joined(separator: "\n") + "\n"
    }

    /// Coverage, per-participant scores (N-of-1, operations and stability only) and the stability report of section 14.
    private static func participantCounts(_ report: TrialFinalReport) -> [String] {
        var lines = ["## Participants: coverage and N-of-1 scores (operations and stability only; cannot promote)", ""]
        let eligible = report.participants.map(\.eligible).reduce(0, +)
        let matched = report.participants.map(\.matched).reduce(0, +)
        lines.append(
            "Coverage of the final-evaluation period: \(matched) of \(eligible) eligible energy answers matched"
                + (eligible > 0 ? " (\(TrialText.percent(Double(matched) / Double(eligible))))" : "") + "."
        )
        lines.append("")
        lines += TrialText.table(
            [
                "Study", "Role", "Eligible", "Matched", "Scored", "C1", "F0-display", "Δ₁ [7-day block CI]", "Divergent issued / matched",
                "Calibrator runs / moves / first move",
            ],
            report.participants.map { row in
                [
                    row.studyID, row.role, "\(row.eligible)", "\(row.matched)", "\(row.pairs)", TrialText.optional(row.errorC1),
                    TrialText.optional(row.errorDisplay),
                    row.delta.map { TrialText.signed($0) + " " + TrialText.interval(row.deltaInterval) } ?? "—",
                    "\(row.divergence.issuedDivergent)/\(row.divergence.issued) / \(row.divergence.matchedDivergent)/\(row.divergence.matched)",
                    "\(row.calibratorRuns) / \(row.calibratorMoves) / " + (row.firstMove.map { TrialCalendar.timestamp($0) } ?? "—"),
                ]
            }
        )
        lines.append("")
        lines.append("## Stability and fallbacks (section 14, locked λ)")
        lines.append("")
        lines += TrialText.table(
            [
                "Study", "Weekly k (training pairs); δ = k · 0.02", "Changes", "Weeks at a grid edge", "Fallbacks",
                "Records: no outcome / window open", "Answers: uncovered / displaced", "Decoding failures (final evaluation)",
            ],
            report.participants.map { row in
                [
                    row.studyID, row.weeks.isEmpty ? "—" : row.weeks.map { "\($0.steps) (\($0.trainingCount))" }.joined(separator: ", "),
                    "\(row.deltaChanges)", "\(row.weeksAtEdge)", TrialText.counts(row.fallbacks),
                    "\(row.unmatchedRecords) / \(row.pendingRecords)", "\(row.uncovered) / \(row.displaced)", "\(row.decodingFailures)",
                ]
            }
        )
        if report.isDue {
            lines.append("")
            lines.append(
                "Locked-λ fallbacks over all final-evaluation records: \(report.fallbackRecords) of \(report.finalRecords) "
                    + "(\(TrialText.counts(report.fallbacksByReason))). On-device estimation time is not recorded in the records."
            )
        }
        lines.append("")
        return lines
    }

    private static func notes(_ notes: [String]) -> [String] {
        notes.isEmpty ? [] : [""] + notes.map { "- ⚠ " + $0 }
    }
}
