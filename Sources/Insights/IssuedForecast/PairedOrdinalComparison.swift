import Foundation

/// The forecast against one baseline on the same matched forecasts (LP3 preregistration section 6): per pair, which absolute ordinal
/// error is smaller. Descriptive only: the pilot computes no p-value and selects no winner.
public struct PairedOrdinalComparison: Sendable, Equatable, Codable {
    public let forecastBetter: Int
    public let baselineBetter: Int
    public let ties: Int
    /// Σ (forecast error − baseline error); negative = the forecast erred less in total.
    public let errorDifferenceSum: Int

    public init(forecastBetter: Int, baselineBetter: Int, ties: Int, errorDifferenceSum: Int) {
        self.forecastBetter = forecastBetter
        self.baselineBetter = baselineBetter
        self.ties = ties
        self.errorDifferenceSum = errorDifferenceSum
    }

    public var count: Int { forecastBetter + baselineBetter + ties }

    /// Mean paired error difference (forecast − baseline); nil without matches.
    public var meanErrorDifference: Double? {
        count > 0 ? Double(errorDifferenceSum) / Double(count) : nil
    }

    /// Compares `forecast` with `baseline` against `observed` (same length, same order).
    public static func compare(forecast: [EnergyBand], baseline: [EnergyBand], observed: [EnergyBand]) -> PairedOrdinalComparison {
        precondition(forecast.count == observed.count && baseline.count == observed.count, "predictions and outcomes must pair up")
        var better = 0
        var worse = 0
        var tied = 0
        var difference = 0
        for index in observed.indices {
            let forecastError = forecast[index].absoluteError(to: observed[index])
            let baselineError = baseline[index].absoluteError(to: observed[index])
            difference += forecastError - baselineError
            if forecastError < baselineError {
                better += 1
            } else if forecastError > baselineError {
                worse += 1
            } else {
                tied += 1
            }
        }
        return PairedOrdinalComparison(forecastBetter: better, baselineBetter: worse, ties: tied, errorDifferenceSum: difference)
    }
}
