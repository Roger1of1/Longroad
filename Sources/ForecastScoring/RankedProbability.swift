import Foundation

/// The ranked probability score of ordinal forecasts (Epstein 1969, J. Appl. Meteorol. 8, 985–987,
/// https://doi.org/10.1175/1520-0450(1969)008%3C0985:ASSFPF%3E2.0.CO;2), in the unnormalised form used by Weigel, Liniger &
/// Appenzeller 2007 (below):
///
///     RPS(p, o) = Σ_{k=0}^{K−2} (Fₖ − Oₖ)²,   Fₖ = Σ_{j≤k} pⱼ,   Oₖ = 1{o ≤ k}.
///
/// Some authors divide by K − 1; a skill score is unchanged by that factor. Lower is better, 0 is a perfect forecast (all the
/// probability on the observed category), and the RPS is strictly proper (Gneiting & Raftery 2007, JASA 102, 359–378,
/// https://doi.org/10.1198/016214506000001437). Each term is the Brier score of the binary event "category ≤ k" with forecast
/// probability Fₖ, so the RPS is the sum of K − 1 Brier scores and each cumulative event can get its own CORP reliability diagram
/// and decomposition (`cumulativeReliability`). For a point forecast (`OrdinalForecast.certain`) the RPS is the absolute ordinal
/// error |forecast − observed|, which is LP3's primary metric.
public enum RankedProbability {

    /// RPS(forecast, observed); `observed` must be in 0..<K.
    public static func score(_ forecast: OrdinalForecast, observed: Int) -> Double {
        precondition((0..<forecast.categories).contains(observed), "the observed category is outside the forecast's categories")
        var sum = 0.0
        var cumulative = 0.0
        for k in 0..<(forecast.categories - 1) {
            cumulative += forecast.probabilities[k]
            let difference = cumulative - (observed <= k ? 1 : 0)
            sum += difference * difference
        }
        return sum
    }

    /// The K − 1 Brier scores of the cumulative events "category ≤ k", k = 0..<K − 1. Their sum in this order is `score` bit for bit.
    public static func cumulativeBrierScores(_ forecast: OrdinalForecast, observed: Int) -> [Double] {
        precondition((0..<forecast.categories).contains(observed), "the observed category is outside the forecast's categories")
        return forecast.cumulative.enumerated().map { k, probability in
            BrierScore.score(probability: probability, occurred: observed <= k)
        }
    }

    /// The mean RPS over paired cases, summed in case order; nil without cases. Every forecast must have the same K.
    public static func meanScore(_ forecasts: [OrdinalForecast], observed: [Int]) -> Double? {
        precondition(forecasts.count == observed.count, "forecasts and outcomes must pair up")
        guard !forecasts.isEmpty else { return nil }
        var sum = 0.0
        for (forecast, outcome) in zip(forecasts, observed) {
            sum += score(forecast, observed: outcome)
        }
        return sum / Double(forecasts.count)
    }

    /// The CORP reliability of each cumulative event "category ≤ k", k = 0..<K − 1 (Dimitriadis, Gneiting & Jordan 2021; see
    /// `BinaryReliability`). The mean scores of the K − 1 events add up to the mean RPS (up to rounding: each event's mean is summed
    /// in its own forecast order). Each event is recalibrated on its own, so the K − 1 calibration curves together need not form a
    /// distribution; report them per event. nil without cases. Every forecast must have the same K.
    public static func cumulativeReliability(_ forecasts: [OrdinalForecast], observed: [Int]) -> [BinaryReliability]? {
        precondition(forecasts.count == observed.count, "forecasts and outcomes must pair up")
        guard let categories = forecasts.first?.categories else { return nil }
        precondition(forecasts.allSatisfy { $0.categories == categories }, "every forecast must have the same categories")
        precondition(observed.allSatisfy { (0..<categories).contains($0) }, "an observed category is outside the forecast's categories")
        let cumulative = forecasts.map(\.cumulative)
        return (0..<(categories - 1)).map { k in
            // A partial sum can exceed 1 by at most the accepted sum tolerance (`OrdinalForecast.sumTolerance`); clamp it.
            let probabilities = cumulative.map { min($0[k], 1) }
            let events = observed.map { $0 <= k }
            guard let reliability = BinaryReliability.corp(forecasts: probabilities, outcomes: events) else {
                preconditionFailure("valid cumulative probabilities have a reliability diagram")
            }
            return reliability
        }
    }

    /// The intrinsic unreliability D of an M-member ensemble forecast whose members are drawn at random from the climatology
    /// `climatology` (cumulative probabilities Pₖ), Weigel, Liniger & Appenzeller 2007, "The discrete Brier and ranked probability
    /// skill scores", Mon. Wea. Rev. 135, 118–124, https://doi.org/10.1175/MWR3280.1:
    ///
    ///     D = (1/M) Σ_{k=0}^{K−2} Pₖ (1 − Pₖ)        ((K² − 1) / (6KM) for K equiprobable categories).
    ///
    /// Why: with the observation drawn from the climatology and the member count of "category ≤ k" Binomial(M, Pₖ), the expected
    /// Brier score of that event is Pₖ(1 − Pₖ)(1 + 1/M) for the ensemble's relative frequency and Pₖ(1 − Pₖ) for the climatological
    /// forecast, so a no-skill M-member ensemble scores on average D worse than the climatology it was drawn from. `SkillScore.debiased`
    /// adds D to the climatology's mean score. `members` must be ≥ 1.
    public static func intrinsicUnreliability(climatology: OrdinalForecast, members: Int) -> Double {
        precondition(members >= 1, "an ensemble has at least one member")
        var sum = 0.0
        for probability in climatology.cumulative {
            sum += probability * (1 - probability)
        }
        return sum / Double(members)
    }
}
