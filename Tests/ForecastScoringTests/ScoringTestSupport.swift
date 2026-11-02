import Foundation
@testable import ForecastScoring

/// SplitMix64 (https://prng.di.unimi.it/splitmix64.c): a fixed stream for the property tests, the same on every platform.
struct ScoringRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<bound (modulo; the slight bias does not matter for test data).
    mutating func below(_ bound: Int) -> Int {
        Int(next() % UInt64(bound))
    }

    /// A forecast over `categories` categories from integer weights 0…9 (at least one positive): pₖ = wₖ / Σw.
    mutating func forecast(categories: Int) -> OrdinalForecast {
        var weights = (0..<categories).map { _ in below(10) }
        if weights.allSatisfy({ $0 == 0 }) { weights[below(categories)] = 1 }
        let total = Double(weights.reduce(0, +))
        guard let forecast = OrdinalForecast(probabilities: weights.map { Double($0) / total }) else {
            preconditionFailure("weights / total sum to 1 within rounding")
        }
        return forecast
    }
}
