import Foundation
import Insights
import SceneEngine

/// Section 6d: issued forecasts scored against later explicit energy responses (LP3 pilot, preregistered in
/// docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md). Reports the locked metrics only; no p-values, no winner. The LP6 part
/// (issue-time inputs, F0-fixed and the C1 shadow block, operations only) follows (`ShadowForecastLines`), then how the records
/// are stored (`IssuedForecastStorageLines`); `ForecastSection` adds LP2's typed energy record (`EnergyRecordLines`).
enum IssuedForecastLines {

    /// The scored part of a stored record. The band was saved at issue time (R-P7-32 mapping); nothing is recomputed.
    static func prediction(_ forecast: IssuedForecast) -> IssuedPrediction {
        IssuedPrediction(
            issueSlot: forecast.issueSlot, issuedAt: forecast.issuedAt, targetTime: forecast.targetTime,
            responseWindow: forecast.responseWindow, predicted: band(forecast.predictedBand),
            timezoneOffset: forecast.inputs.timezoneOffset
        )
    }

    static func band(_ band: ForecastRatingBand) -> EnergyBand {
        switch band {
        case .low: .low
        case .mid: .mid
        case .high: .high
        }
    }

    /// The cutoff is one second after the latest stored record or response, so the report depends only on the store.
    static func lines(_ dataset: InspectDataset, offset: TimeInterval) -> [String] {
        var lines = ["### 6d. Issued forecasts (LP3 pilot: +60 min, ±15 min window)", ""]
        let latest = (dataset.issuedForecasts.map(\.issuedAt) + dataset.energyResponses.map(\.recordedAt)).max()
        guard let latest, !dataset.issuedForecasts.isEmpty else {
            lines.append("No issued forecasts recorded yet (\(dataset.energyResponses.count) explicit energy responses in the store).")
            return lines
        }
        let cutoff = latest.addingTimeInterval(1)
        let evaluation = IssuedForecastEvaluator.evaluate(
            predictions: dataset.issuedForecasts.map { prediction($0) }, responses: dataset.energyResponses, at: cutoff
        )
        lines.append(
            "Cutoff \(InspectFormat.timestamp(cutoff, offset: offset)): issued \(evaluation.issued) (duplicate slots \(evaluation.duplicateIssues)), "
                + "matched \(evaluation.matched) on \(evaluation.matchedDays) days, missing \(evaluation.missing), pending \(evaluation.pending)."
        )
        lines.append(
            "Responses \(evaluation.responses) (duplicates \(evaluation.duplicateResponses), corrections \(evaluation.correctedResponses)); "
                + "unmatched: uncovered \(evaluation.unmatchedUncovered), displaced \(evaluation.unmatchedDisplaced), "
                + "awaiting \(evaluation.unmatchedAwaiting)."
        )
        lines.append("")
        var table = MarkdownTable([
            "Method", "Mean abs. error", "Exact", "Forecast better / worse / tied", "Mean paired diff. (forecast − baseline)", "Fallbacks to mid"
        ])
        table.append(row("Forecast (as issued)", evaluation.forecast, comparison: nil, fallbacks: "—"))
        table.append(row("Persistence", evaluation.persistence, comparison: evaluation.versusPersistence, fallbacks: "\(evaluation.persistenceFallbacks)"))
        table.append(row(
            "Personal frequency", evaluation.personalFrequency, comparison: evaluation.versusPersonalFrequency,
            fallbacks: "\(evaluation.personalFrequencyFallbacks)"
        ))
        table.append(row("Clock time", evaluation.clockTime, comparison: evaluation.versusClockTime, fallbacks: "\(evaluation.clockTimeFallbacks)"))
        table.append(row("Always mid", evaluation.alwaysMid, comparison: evaluation.versusAlwaysMid, fallbacks: "—"))
        lines.append(table.render())
        lines.append("")
        lines.append("Matched forecasts on the same day are not independent. Descriptive pilot numbers only.")
        lines.append("")
        lines.append(contentsOf: ShadowForecastLines.lines(
            records: dataset.issuedForecasts, responses: dataset.energyResponses, offset: offset
        ))
        lines.append("")
        lines.append(contentsOf: IssuedForecastStorageLines.lines(dataset.issuedForecastStorage))
        return lines
    }

    private static func row(_ name: String, _ score: OrdinalScore, comparison: PairedOrdinalComparison?, fallbacks: String) -> [String] {
        let mean: String = InspectFormat.optional(score.meanAbsoluteError, 2)
        let exact: String = score.agreementRate.map { InspectFormat.percent($0) } ?? "—"
        let paired: String = comparison.map { "\($0.forecastBetter) / \($0.baselineBetter) / \($0.ties)" } ?? "—"
        // Negative = the forecast erred less on average than the baseline on the same matched forecasts.
        let difference: String = comparison?.meanErrorDifference.map { InspectFormat.signed($0, 2) } ?? "—"
        return [name, mean, exact, paired, difference, fallbacks]
    }
}
