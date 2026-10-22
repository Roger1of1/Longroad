import Foundation

/// Three ordered energy levels used to score issued forecasts (LP3): the explicit 1–5 energy answer banded 1–2 low, 3 mid, 4–5 high,
/// and the forecast's sky banded rain = low, cloudy = mid, clear = high (R-P7-32; that mapping is done where the forecast is issued).
public enum EnergyBand: Int, Sendable, Codable, CaseIterable, Comparable {
    case low = 0
    case mid = 1
    case high = 2

    /// The band of an explicit energy answer; outside 1…5 → nil.
    public init?(energy: Int) {
        typealias Bands = InsightsConstants.ForecastEvaluation
        if Bands.lowEnergy.contains(energy) {
            self = .low
        } else if energy == Bands.midEnergy {
            self = .mid
        } else if Bands.highEnergy.contains(energy) {
            self = .high
        } else {
            return nil
        }
    }

    /// Absolute ordinal error |self − other| in {0, 1, 2}.
    public func absoluteError(to other: EnergyBand) -> Int {
        abs(rawValue - other.rawValue)
    }

    public static func < (lhs: EnergyBand, rhs: EnergyBand) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
