import Foundation

/// Issued forecasts scored against later explicit energy responses at a cutoff (LP3 preregistration
/// docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md, sections 3–6). Built by `IssuedForecastEvaluator.evaluate`.
///
/// Every method is scored on exactly the same matched forecasts. Matched forecasts on the same day are not independent, so
/// `matchedDays` is reported next to `matched`. Descriptive only: no p-values, no winner.
public struct IssuedForecastEvaluation: Sendable, Equatable, Codable {
    /// Only forecasts issued and responses recorded before this instant are considered.
    public let evaluatedAt: Date

    // MARK: Forecasts

    /// Distinct issue slots issued before the cutoff (one prediction per slot).
    public let issued: Int
    /// Extra predictions in an already-issued slot, dropped (the earliest issued in a slot is kept).
    public let duplicateIssues: Int
    /// Window closed with an accepted response.
    public let matched: Int
    /// Window closed (target + window < cutoff) without an accepted response: a missing outcome.
    public let missing: Int
    /// Window still open at the cutoff; takes no part in matching.
    public let pending: Int

    // MARK: Responses

    /// Explicit energy responses (1…5) recorded before the cutoff, after cleaning.
    public let responses: Int
    /// Extra copies of an already-seen check-in id, dropped.
    public let duplicateResponses: Int
    /// Responses followed by another within the correction gap, dropped as corrected.
    public let correctedResponses: Int
    /// Unmatched: no closed forecast window covered it, and no pending one either.
    public let unmatchedUncovered: Int
    /// Unmatched: a closed forecast window covered it, but every such forecast took a closer response.
    public let unmatchedDisplaced: Int
    /// Unmatched: covered only by windows still open at the cutoff.
    public let unmatchedAwaiting: Int
    /// Distinct local days (each response's own offset) among matched responses.
    public let matchedDays: Int

    // MARK: Baseline fallbacks (no usable history before issue → mid)

    public let persistenceFallbacks: Int
    public let personalFrequencyFallbacks: Int
    public let clockTimeFallbacks: Int

    // MARK: Scores

    public let forecast: OrdinalScore
    public let persistence: OrdinalScore
    public let personalFrequency: OrdinalScore
    public let clockTime: OrdinalScore
    public let alwaysMid: OrdinalScore
    public let versusPersistence: PairedOrdinalComparison
    public let versusPersonalFrequency: PairedOrdinalComparison
    public let versusClockTime: PairedOrdinalComparison
    public let versusAlwaysMid: PairedOrdinalComparison

    /// The matched forecasts, ascending by target time.
    public let matches: [IssuedForecastMatch]

    public init(
        evaluatedAt: Date, issued: Int, duplicateIssues: Int, matched: Int, missing: Int, pending: Int,
        responses: Int, duplicateResponses: Int, correctedResponses: Int,
        unmatchedUncovered: Int, unmatchedDisplaced: Int, unmatchedAwaiting: Int, matchedDays: Int,
        persistenceFallbacks: Int, personalFrequencyFallbacks: Int, clockTimeFallbacks: Int,
        forecast: OrdinalScore, persistence: OrdinalScore, personalFrequency: OrdinalScore, clockTime: OrdinalScore, alwaysMid: OrdinalScore,
        versusPersistence: PairedOrdinalComparison, versusPersonalFrequency: PairedOrdinalComparison,
        versusClockTime: PairedOrdinalComparison, versusAlwaysMid: PairedOrdinalComparison,
        matches: [IssuedForecastMatch]
    ) {
        self.evaluatedAt = evaluatedAt
        self.issued = issued
        self.duplicateIssues = duplicateIssues
        self.matched = matched
        self.missing = missing
        self.pending = pending
        self.responses = responses
        self.duplicateResponses = duplicateResponses
        self.correctedResponses = correctedResponses
        self.unmatchedUncovered = unmatchedUncovered
        self.unmatchedDisplaced = unmatchedDisplaced
        self.unmatchedAwaiting = unmatchedAwaiting
        self.matchedDays = matchedDays
        self.persistenceFallbacks = persistenceFallbacks
        self.personalFrequencyFallbacks = personalFrequencyFallbacks
        self.clockTimeFallbacks = clockTimeFallbacks
        self.forecast = forecast
        self.persistence = persistence
        self.personalFrequency = personalFrequency
        self.clockTime = clockTime
        self.alwaysMid = alwaysMid
        self.versusPersistence = versusPersistence
        self.versusPersonalFrequency = versusPersonalFrequency
        self.versusClockTime = versusClockTime
        self.versusAlwaysMid = versusAlwaysMid
        self.matches = matches
    }
}
