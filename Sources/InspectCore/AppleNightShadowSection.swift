import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// Section 14, "Apple night quality in shadow (DQ-1)" (research report of 1 November 2026, DQ-1, lane b; the rules are
/// `AppleNightQualityShadow`, the design note `docs/plans/2026-11-02-dq1-apple-night-quality-shadow.md`). Over the stored Apple
/// nights: how many nights each of the three quality rules would change, how (dropped, replaced, variance raised) and by how much
/// (median and range of the feature difference), and how many days' tiers would differ in a second full replay with the rules'
/// values. Shadow only: nothing here reaches the app. Like section 13 it counts all stored Apple nights, and it prints no
/// physiological value, only counts, differences and multipliers.
enum AppleNightShadowSection {

    static let title = "## 14. Apple night quality in shadow (DQ-1)"

    typealias Shadow = AppleNightQualityShadow
    typealias Rule = AppleNightQualityShadow.Rule

    /// The rule sets replayed, in report order: each rule alone, then all three.
    static let replayedRules: [Set<Rule>] = Rule.allCases.map { Set([$0]) } + [Set(Rule.allCases)]

    static func render(_ analysis: InspectAnalysis) -> String {
        let nights = Shadow.evaluate(analysis.dataset.appleNights)
        guard !nights.isEmpty else { return render(nights: nights) }
        var text = render(nights: nights)
        let switches = analysis.dataset.nightSourceTimeline.switches.count
        if switches > 0 {
            text += "\n- The night source changed \(switches) times: the counts above cover every stored Apple night, those of a "
                + "WHOOP segment too; the replay below changes only the rows the engine reads."
        }
        return text + "\n\n" + tierLines(tiers(analysis, nights: nights))
    }

    /// The counterfactual tiers for each of `replayedRules`; nil without section 3's replay (no profile or no rows). The replays
    /// share one calibration memo, started from section 3's, which changes no result.
    static func tiers(
        _ analysis: InspectAnalysis, nights: [Shadow.Night]
    ) -> [(rules: Set<Rule>, comparison: Shadow.TierComparison)]? {
        guard let outputs = analysis.outputs else { return nil }
        var memo = analysis.calibrationMemo
        return replayedRules.map { rules in
            let comparison = Shadow.tierComparison(rows: analysis.rows, production: outputs, nights: nights, rules: rules) { rows in
                analysis.replay(rows, memo: &memo) ?? []
            }
            return (rules, comparison)
        }
    }

    // MARK: - Rendering

    static func render(nights: [Shadow.Night]) -> String {
        var lines = [title, ""]
        lines.append(
            "Shadow only (`\(Shadow.version)`; research DQ-1, design note `docs/plans/2026-11-02-dq1-apple-night-quality-shadow.md`): "
                + "what the stored Apple nights would feed the engine under three quality rules, beside what they feed now. Nothing "
                + "here reaches the app; the thresholds are judgments for a preregistered replay and Roger's decision (DQ-2)."
        )
        lines.append("")
        guard !nights.isEmpty else {
            lines.append("No Apple nights in the store (a WHOOP profile, or Apple Watch only and not settled yet).")
            return lines.joined(separator: "\n")
        }
        lines.append("Apple nights \(nights.count). The rules:")
        lines.append(contentsOf: ruleLines)
        lines.append("")
        let summaries = Rule.allCases.map { Shadow.RuleSummary(rule: $0, nights: nights) }
        var table = MarkdownTable(["Rule", "Nights with a value", "Judged", "Dropped", "Value replaced", "Variance raised", "Changed"])
        for summary in summaries {
            table.append([
                ruleName(summary.rule), String(summary.withValue), String(summary.judged), String(summary.dropped),
                summary.rule == .asleepRMSSD ? String(summary.replaced) : "—", String(summary.weighted),
                summary.withValue > 0
                    ? "\(summary.changed) (\(InspectFormat.percent(Double(summary.changed) / Double(summary.withValue))))" : "0",
            ])
        }
        lines.append(table.render())
        lines.append("")
        lines.append(contentsOf: summaries.map(differenceLine))
        lines.append(notJudgedLine(summaries))
        return lines.joined(separator: "\n")
    }

    /// The rules with their thresholds, from the constants.
    static var ruleLines: [String] {
        let c = InspectFormat.number(Shadow.sampleCountVarianceConstant, 0)
        let weighting = "variance ×(1 + \(c)/n) under \(Shadow.wellSampledNight) samples"
        return [
            "- Rule 1, heart-rate coverage gate: Watch heart rate over less than \(InspectFormat.percent(Shadow.minimumCoverage)) of "
                + "the main sleep, or none in one half → no sleeping RHR; under \(InspectFormat.percent(Shadow.fullCoverage)) → "
                + "variance ×\(InspectFormat.number(Shadow.partialCoverageVarianceMultiplier, 0)).",
            "- Rule 2, SDNN sample count: under \(Shadow.minimumSDNNSamples) samples → no SDNN; otherwise \(weighting).",
            "- Rule 3, RMSSD over asleep stages: the median of the samples whose midpoints lie in asleep stages; none → no RMSSD; "
                + "\(weighting).",
        ]
    }

    static func ruleName(_ rule: Rule) -> String {
        switch rule {
        case .heartRateCoverage: "1. Coverage gate (sleeping RHR)"
        case .sdnnSampleCount: "2. SDNN sample count (ln SDNN)"
        case .asleepRMSSD: "3. RMSSD over asleep stages (ln RMSSD)"
        }
    }

    /// How much the rule changes the nights it changes: differences in feature units (bpm for the sleeping RHR, ln ms for HRV),
    /// multipliers as they are.
    static func differenceLine(_ summary: Shadow.RuleSummary) -> String {
        let feature: String
        let unit: String
        let digits: Int
        switch summary.rule {
        case .heartRateCoverage: (feature, unit, digits) = ("sleeping RHR", " bpm", 1)
        case .sdnnSampleCount: (feature, unit, digits) = ("ln SDNN", "", 3)
        case .asleepRMSSD: (feature, unit, digits) = ("ln RMSSD", "", 3)
        }
        func difference(_ spread: Shadow.Spread) -> String {
            "median \(InspectFormat.signed(spread.median, digits))\(unit), range \(InspectFormat.signed(spread.minimum, digits)) … "
                + "\(InspectFormat.signed(spread.maximum, digits))\(unit) (\(nights(spread.count)))"
        }
        func multiplier(_ spread: Shadow.Spread) -> String {
            "median ×\(InspectFormat.number(spread.median, 2)), range ×\(InspectFormat.number(spread.minimum, 2)) … "
                + "×\(InspectFormat.number(spread.maximum, 2)) (\(nights(spread.count)))"
        }
        var parts: [String] = []
        if let offset = summary.droppedOffset {
            parts.append("dropped nights' \(feature) minus the kept nights' median: " + difference(offset))
        } else if summary.dropped > 0 {
            parts.append("\(summary.dropped) dropped, no kept night to compare with")
        }
        if let replacement = summary.replacement {
            parts.append("replaced nights' \(feature), shadow minus production: " + difference(replacement))
        }
        if let raised = summary.multiplier {
            parts.append("variance multiplier " + multiplier(raised))
        }
        let label = "- Rule \(ruleNumber(summary.rule))"
        return parts.isEmpty ? "\(label): no night changed." : "\(label): " + parts.joined(separator: "; ") + "."
    }

    /// "1 night", "2 nights".
    static func nights(_ count: Int) -> String {
        count == 1 ? "1 night" : "\(count) nights"
    }

    /// 1, 2 or 3, as in the type comment of `AppleNightQualityShadow`.
    static func ruleNumber(_ rule: Rule) -> Int {
        (Rule.allCases.firstIndex(of: rule) ?? 0) + 1
    }

    /// The nights a rule could not judge because they were stored before its input (rule 2's input every night has).
    static func notJudgedLine(_ summaries: [Shadow.RuleSummary]) -> String {
        func missing(_ rule: Rule) -> Int {
            summaries.first { $0.rule == rule }.map { $0.withValue - $0.judged } ?? 0
        }
        return "- Not judged, so production's value is kept: nights with a sleeping RHR but no heart-rate coverage (stored before "
            + "HK-4, 1 November 2026) \(missing(.heartRateCoverage)); nights with an RMSSD but no asleep-stage RMSSD (read before "
            + "DQ-1, 2 November 2026) \(missing(.asleepRMSSD)). The 72-hour re-read and a backfill fill them in."
    }

    static func tierLines(_ tiers: [(rules: Set<Rule>, comparison: Shadow.TierComparison)]?) -> String {
        guard let tiers else {
            return "- Counterfactual tier: skipped (no profile or no rows, as in section 3)."
        }
        var lines = [
            "Counterfactual tier: the sustained tier of section 3's replay against a second full replay with the rules' values (the "
                + "same profile, seed and calibration budget). The variance multipliers are not in it, because the engine has no "
                + "per-night noise input: it shows what the dropped and replaced values alone would do.",
        ]
        for (rules, comparison) in tiers {
            let name = rules.count == Rule.allCases.count
                ? "All three"
                : "Rule " + rules.map(ruleNumber).sorted().map(String.init).joined(separator: " and ") + (rules.count == 1 ? " alone" : "")
            guard comparison.changedRows > 0 else {
                lines.append("- \(name): no row changed, no replay.")
                continue
            }
            let changes = comparison.changes.keys.sorted().map { change in
                "\(tierName(change.production)) → \(tierName(change.shadow)) \(comparison.changes[change] ?? 0)"
            }
            let detail = changes.isEmpty ? "" : " (" + changes.joined(separator: ", ") + ")"
            lines.append(
                "- \(name): \(comparison.changedRows) rows changed; \(comparison.changedDays) of \(comparison.days) days change tier\(detail)."
            )
        }
        return lines.joined(separator: "\n")
    }

    static func tierName(_ tier: StatusTier?) -> String {
        tier.map { EngineReplaySection.tierName($0) } ?? "no tier"
    }
}
