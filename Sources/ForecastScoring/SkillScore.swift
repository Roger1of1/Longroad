import Foundation

/// A skill score on paired cases for a negatively oriented score (RPS, Brier, CRPS, log score…):
///
///     skill = 1 − S̄ / (S̄_ref + D)
///
/// S̄ is the forecast's mean score, S̄_ref the reference forecast's mean score on the same cases, and D a correction that is 0 for the
/// classical skill score. 1 is a perfect forecast, 0 no better than the reference, negative worse. Means are summed in case order.
public struct SkillScore: Sendable, Equatable, Codable {

    public let count: Int
    /// S̄.
    public let meanScore: Double
    /// S̄_ref.
    public let referenceMeanScore: Double
    /// D: 0 for `classical`; Weigel's intrinsic unreliability for `debiased`.
    public let correction: Double

    public init(count: Int, meanScore: Double, referenceMeanScore: Double, correction: Double) {
        self.count = count
        self.meanScore = meanScore
        self.referenceMeanScore = referenceMeanScore
        self.correction = correction
    }

    /// The skill score; nil when S̄_ref + D is not positive (a reference that was never wrong leaves no room for skill).
    public var value: Double? {
        let denominator = referenceMeanScore + correction
        return denominator > 0 ? 1 - meanScore / denominator : nil
    }

    /// The classical skill score of `scores` against `referenceScores` (same length, same order): the RPSS against a personal
    /// climatology or against persistence when both are RPS values. nil without cases.
    public static func classical(scores: [Double], referenceScores: [Double]) -> SkillScore? {
        precondition(scores.count == referenceScores.count, "forecast and reference scores must pair up")
        guard let forecastMean = mean(scores), let reference = mean(referenceScores) else { return nil }
        return SkillScore(count: scores.count, meanScore: forecastMean, referenceMeanScore: reference, correction: 0)
    }

    /// The debiased ranked probability skill score of Weigel, Liniger & Appenzeller 2007 (Mon. Wea. Rev. 135, 118–124,
    /// https://doi.org/10.1175/MWR3280.1), for an M-member ensemble forecast against the climatological forecast:
    ///
    ///     RPSS_D = 1 − ⟨RPS⟩ / (⟨RPS_Cl⟩ + D),   D = `RankedProbability.intrinsicUnreliability(climatology:members:)`.
    ///
    /// `scores` are the forecast's RPS values, `observed` the outcomes of the same cases, and `climatology` the climatological
    /// forecast, scored here on every case (⟨RPS_Cl⟩). With two categories (the event as category 0) the RPS is the Brier score and
    /// this is their BSS_D.
    ///
    /// What it corrects: the classical RPSS of an ensemble whose probabilities are the relative frequencies of M members is negatively
    /// biased for small M, because sampling M members adds noise that the climatological reference does not have. A no-skill ensemble
    /// drawn from the climatology has an expected classical RPSS of −1/M and an expected RPSS_D of 0. Use `members` = M for a
    /// forecast built as the frequencies of M exchangeable members (simulated, or M earlier outcomes used as a forecast), and
    /// `members` = 1 for a point forecast, including persistence ("same as yesterday"), which is a one-member ensemble. An analytic
    /// distribution, such as RD-1's tier probabilities, has no finite ensemble (D = 0): use `classical`.
    ///
    /// What it assumes and what it does not do: `climatology` is one fixed climatology used as the reference for every case. The paper
    /// derives and tests the correction for a finite forecast ensemble only, so nothing here corrects a reference climatology that is
    /// itself estimated from a few days (a personal climatology over the trailing 28 days, re-estimated for each case). The same
    /// binomial argument suggests that such an M-day climatology scores on average about D worse than the climatology it estimates,
    /// which makes a classical skill score against it optimistic; a preregistration (EV-4) that wants a correction for that must
    /// declare it. nil without cases; `members` must be ≥ 1.
    public static func debiased(scores: [Double], observed: [Int], climatology: OrdinalForecast, members: Int) -> SkillScore? {
        precondition(scores.count == observed.count, "forecast scores and outcomes must pair up")
        let climatologyScores = observed.map { RankedProbability.score(climatology, observed: $0) }
        guard let forecastMean = mean(scores), let reference = mean(climatologyScores) else { return nil }
        let unreliability = RankedProbability.intrinsicUnreliability(climatology: climatology, members: members)
        return SkillScore(count: scores.count, meanScore: forecastMean, referenceMeanScore: reference, correction: unreliability)
    }

    /// The mean in index order; nil when empty.
    static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        var sum = 0.0
        for value in values { sum += value }
        return sum / Double(values.count)
    }
}
