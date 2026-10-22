import Foundation

/// One method's ordinal score on the matched forecasts (LP3 preregistration section 6). Integer sums, so the record is exact.
public struct OrdinalScore: Sendable, Equatable, Codable {
    public let count: Int
    /// Σ |predicted − observed| over three bands.
    public let totalAbsoluteError: Int
    /// Predictions in the observed band.
    public let exactAgreements: Int

    public init(count: Int, totalAbsoluteError: Int, exactAgreements: Int) {
        self.count = count
        self.totalAbsoluteError = totalAbsoluteError
        self.exactAgreements = exactAgreements
    }

    /// Primary metric: mean absolute ordinal error; nil without matches.
    public var meanAbsoluteError: Double? {
        count > 0 ? Double(totalAbsoluteError) / Double(count) : nil
    }

    /// Exact-agreement rate; nil without matches.
    public var agreementRate: Double? {
        count > 0 ? Double(exactAgreements) / Double(count) : nil
    }

    /// Scores `predictions` against `observed` (same length, same order).
    public static func score(predictions: [EnergyBand], observed: [EnergyBand]) -> OrdinalScore {
        precondition(predictions.count == observed.count, "predictions and outcomes must pair up")
        var total = 0
        var exact = 0
        for (prediction, outcome) in zip(predictions, observed) {
            let error = prediction.absoluteError(to: outcome)
            total += error
            if error == 0 { exact += 1 }
        }
        return OrdinalScore(count: observed.count, totalAbsoluteError: total, exactAgreements: exact)
    }
}
