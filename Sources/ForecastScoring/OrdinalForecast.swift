import Foundation

/// A probability forecast over K ≥ 2 ordered categories, indexed 0..<K from the lowest. Longroad's three energy bands are 0 = low,
/// 1 = mid, 2 = high (`Insights.EnergyBand.rawValue`); a five-point energy answer e is category e − 1; a slope tier would be its rank.
///
/// The two references the research report names are built here: a personal climatology (`frequencies(of:categories:)`, the
/// empirical frequencies of earlier outcomes) and persistence (`certain(_:categories:)`, yesterday's category with probability 1).
/// An issued point forecast, such as LP3's band, is `certain` too; its RPS is then its absolute ordinal error (see
/// `RankedProbability`), so no distribution is made up for it.
public struct OrdinalForecast: Sendable, Equatable, Codable {

    /// P(category = k) for k = 0..<K.
    public let probabilities: [Double]

    /// The largest accepted |Σ pₖ − 1|: room for rounding in the caller's arithmetic. The probabilities are kept as given, not
    /// renormalised.
    public static let sumTolerance = 1e-9

    /// nil unless there are at least two categories, every probability is finite and in [0, 1], and they sum to 1 within
    /// `sumTolerance` (summed in category order).
    public init?(probabilities: [Double]) {
        guard probabilities.count >= 2 else { return nil }
        var sum = 0.0
        for probability in probabilities {
            guard probability.isFinite, probability >= 0, probability <= 1 else { return nil }
            sum += probability
        }
        guard abs(sum - 1) <= Self.sumTolerance else { return nil }
        self.probabilities = probabilities
    }

    /// All the probability on `category`: a point forecast, or persistence ("same as yesterday"). nil when `categories` < 2 or
    /// `category` is outside 0..<categories.
    public static func certain(_ category: Int, categories: Int) -> OrdinalForecast? {
        guard categories >= 2, (0..<categories).contains(category) else { return nil }
        var probabilities = [Double](repeating: 0, count: categories)
        probabilities[category] = 1
        return OrdinalForecast(probabilities: probabilities)
    }

    /// The empirical frequencies of `outcomes`, each in 0..<categories: a climatology estimated from those outcomes (for a personal
    /// climatology, only outcomes recorded strictly before the forecast's issue time). Each probability is count / n, so the result
    /// does not depend on the order of `outcomes`. nil when `outcomes` is empty, `categories` < 2 or an outcome is out of range.
    public static func frequencies(of outcomes: [Int], categories: Int) -> OrdinalForecast? {
        guard categories >= 2, !outcomes.isEmpty else { return nil }
        var counts = [Int](repeating: 0, count: categories)
        for outcome in outcomes {
            guard (0..<categories).contains(outcome) else { return nil }
            counts[outcome] += 1
        }
        let total = Double(outcomes.count)
        return OrdinalForecast(probabilities: counts.map { Double($0) / total })
    }

    /// K.
    public var categories: Int { probabilities.count }

    /// The cumulative probabilities Fₖ = P(category ≤ k) for k = 0..<K − 1 (K − 1 values; F of the top category is 1 and scores
    /// nothing), summed in category order.
    public var cumulative: [Double] {
        var values: [Double] = []
        values.reserveCapacity(categories - 1)
        var sum = 0.0
        for probability in probabilities.dropLast() {
            sum += probability
            values.append(sum)
        }
        return values
    }
}
