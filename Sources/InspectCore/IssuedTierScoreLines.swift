import ForecastScoring
import Foundation
import Insights
import VitalsCore

/// Section 12, RD-1 (shadow only): the tier probabilities the issued-readiness records carry (`IssuedReadiness.tierProbabilities`),
/// scored with EV-3's harness against EV-4's target T1, tomorrow's issued tier (`ForecastScoring.IssuedTierEvaluation`, the
/// declared settings `slopeTier`; the draft targets in docs/plans/2026-11-02-rd1-slope-tier-validation-targets.md). Counts first,
/// then, once enough cases are scored, the mean RPS of the vector, of "same as yesterday" and of the personal climatology, the skill
/// scores and the CORP reliability of the cumulative events; otherwise "not enough data yet". An operations view of the records:
/// it is not the preregistered evaluation, which needs Roger's approval of the targets and the participants' exports. Scores and
/// counts only, no health values, as in the rest of section 12.
enum IssuedTierScoreLines {

    static func lines(_ dataset: InspectDataset) -> [String] {
        var lines = ["### RD-1 tier probabilities (shadow, never shown), scored against tomorrow's issued tier (EV-4 T1)", ""]
        let records = dataset.issuedReadiness
        let carrying = records.compactMap { record in record.tierProbabilities.map { (record, $0) } }
        let vectors = carrying.compactMap { pair in pair.1.tiers.map { (pair.0, $0) } }
        let withheld = carrying.compactMap { $0.1.withheld }
        let withoutShadow = records.filter { $0.tierProbabilities == nil }
        let noBand = withoutShadow.filter { $0.bandPosition == nil }.count
        let reasons = TierProbabilities.Withheld.allCases.map { reason in "\(reason.rawValue) \(withheld.filter { $0 == reason }.count)" }
        lines.append(
            "Records \(records.count): with a tier vector \(vectors.count); withheld \(withheld.count) ("
                + reasons.joined(separator: ", ") + "); without a band shadow \(withoutShadow.count) "
                + "(no band position that day \(noBand), otherwise \(withoutShadow.count - noBand): before RD-1, or no engine facts)."
        )
        guard !vectors.isEmpty else { return lines }
        var onShown = 0.0
        var mostProbable = 0
        for (record, vector) in vectors {
            let shown = vector.probability(of: record.displayTier)
            onShown += shown
            if StatusTier.allCases.allSatisfy({ vector.probability(of: $0) <= shown }) { mostProbable += 1 }
        }
        lines.append(
            "Mean probability on the tier shown \(InspectFormat.number(onShown / Double(vectors.count), 3)); the tier shown is the most "
                + "probable in \(mostProbable) of \(vectors.count)."
        )

        let issues = records.map { record in
            IssuedTierEvaluation.Issue(
                day: record.day.dayNumber, issuedAt: record.issuedAt, tier: record.displayTier.rawValue,
                probabilities: record.tierProbabilities?.tiers?.ordered
            )
        }
        let result = IssuedTierEvaluation.evaluate(issues, settings: .slopeTier)
        let settings = result.settings
        lines.append(
            "Cases (\(ForecastScoring.version)): forecasts \(result.withForecast); without a next-day record \(result.withoutNextDay); "
                + "fewer than \(settings.minimumClimatologyIssues) issues in the \(settings.climatologyDays) days before "
                + "\(result.withoutClimatology); scored \(result.scored). References read only earlier issues: \"same as yesterday\" "
                + "(the day's own tier) and the tiers issued on the \(settings.climatologyDays) days before."
        )
        guard let scores = result.scores else {
            lines.append("Not enough data yet: \(result.scored) scored cases, \(settings.minimumPairs) needed before any score.")
            return lines
        }
        lines.append("")
        var means = MarkdownTable(["Forecast of tomorrow's tier", "Mean RPS"])
        means.append(["RD-1 vector", InspectFormat.number(scores.meanScore, 4)])
        means.append(["Same as yesterday", InspectFormat.number(scores.persistenceMeanScore, 4)])
        means.append(["Personal climatology", InspectFormat.number(scores.climatologyMeanScore, 4)])
        lines.append(means.render())
        lines.append("")
        var skills = MarkdownTable(["Skill score", "Value", "Note"])
        skills.append([
            "RD-1 against personal climatology (RPSS)", InspectFormat.optional(scores.skillAgainstClimatology.value, 3),
            "optimistic: the climatology is estimated from at most \(settings.climatologyDays) days, not corrected",
        ])
        skills.append(["RD-1 against same as yesterday (RPSS)", InspectFormat.optional(scores.skillAgainstPersistence.value, 3), ""])
        skills.append([
            "Same as yesterday against climatology (RPSS_D, Weigel et al. 2007, M = 1)",
            InspectFormat.optional(scores.persistenceDebiasedSkill.value, 3),
            "D = \(InspectFormat.number(scores.persistenceDebiasedSkill.correction, 4)): 0 means no skill",
        ])
        lines.append(skills.render())
        lines.append("")
        var reliability = MarkdownTable(["Event (RD-1 vector)", "Mean Brier", "MCB", "DSC", "UNC", "Bins"])
        for (k, event) in scores.reliability.enumerated() {
            let tier = StatusTier.allCases[k]
            reliability.append([
                "tier ≤ \(tier)", InspectFormat.number(event.meanScore, 4), InspectFormat.number(event.miscalibration, 4),
                InspectFormat.number(event.discrimination, 4), InspectFormat.number(event.uncertainty, 4), "\(event.bins.count)",
            ])
        }
        lines.append(reliability.render())
        return lines
    }
}
