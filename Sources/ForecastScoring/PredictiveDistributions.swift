import Foundation
import ModelEngine
import VitalsCore

/// A location-scale Student-t predictive distribution, Y = μ + σT with T ~ t_ν. The DLM's one-step predictive is one: μ =
/// `DLMStep.forecastMean`, σ = √`DLMStep.forecastScale` (Q is a squared scale) and ν = `DLMStep.forecastDF`.
///
/// Scores are negatively oriented (lower is better) and strictly proper (Gneiting & Raftery 2007, JASA 102, 359–378,
/// https://doi.org/10.1198/016214506000001437). The CDF and quantile are the engine's own (`DeterministicStats.studentTCDF` and
/// `studentTQuantile`), so a PIT value or an interval here is the one the engine would compute.
public struct StudentTPredictive: Sendable, Equatable, Codable {

    public let location: Double
    public let scale: Double
    public let degreesOfFreedom: Double

    /// nil unless the location is finite and the scale and degrees of freedom are finite and positive.
    public init?(location: Double, scale: Double, degreesOfFreedom: Double) {
        guard location.isFinite, scale.isFinite, scale > 0, degreesOfFreedom.isFinite, degreesOfFreedom > 0 else { return nil }
        self.location = location
        self.scale = scale
        self.degreesOfFreedom = degreesOfFreedom
    }

    /// The continuous ranked probability score, CRPS(F, y) = ∫ (F(x) − 1{x ≥ y})² dx, in closed form (Jordan, Krüger & Lerch 2019,
    /// "Evaluating probabilistic forecasts with scoringRules", J. Stat. Softw. 90(12), arXiv 1709.04743, the t family):
    ///
    ///     CRPS(F, y) = σ · c_ν(z),   z = (y − μ)/σ,
    ///     c_ν(z) = z(2F_ν(z) − 1) + 2f_ν(z)(ν + z²)/(ν − 1) − 2√ν B(½, ν − ½) / ((ν − 1) B(½, ν/2)²),   ν > 1,
    ///
    /// with F_ν and f_ν the standard t CDF and density and B the beta function. The last term is ½E|T − T′|, so the formula is the
    /// kernel form CRPS = E|Y − y| − ½E|Y − Y′| (Gneiting & Raftery 2007). As ν → ∞ it tends to the normal CRPS. For ν ≤ 1 the t has
    /// no finite mean and the CRPS is +∞. The beta functions are evaluated through `lgamma`, whose differences lose relative accuracy of
    /// the order of 10⁻⁹ by ν = 10⁶; the DLM's ν stays below 1/(1 − δ_v) = 50.
    public func crps(_ outcome: Double) -> Double {
        guard outcome.isFinite else { return outcome.isNaN ? .nan : .infinity }
        let nu = degreesOfFreedom
        guard nu > 1 else { return .infinity }
        let z = (outcome - location) / scale
        let cdf = DeterministicStats.studentTCDF(z, df: nu)
        let density = exp(Self.logDensity(z, df: nu))
        let logBetaHalfShifted = Self.logHalf + lgamma(nu - 0.5) - lgamma(nu)
        let logBetaHalfHalf = Self.logHalf + lgamma(nu / 2) - lgamma((nu + 1) / 2)
        let spread = 2 * nu.squareRoot() / (nu - 1) * exp(logBetaHalfShifted - 2 * logBetaHalfHalf)
        let standard = z * (2 * cdf - 1) + 2 * density * (nu + z * z) / (nu - 1) - spread
        return scale * standard
    }

    /// The log score −ln p(y) = ln σ − ln f_ν(z), with ln f_ν(z) = lnΓ((ν+1)/2) − lnΓ(ν/2) − ½ln(νπ) − ((ν+1)/2)·ln(1 + z²/ν).
    /// It is the negative of the engine's one-step log predictive density (`DLMStep.logPredictiveDensity`) up to rounding.
    public func logScore(_ outcome: Double) -> Double {
        guard outcome.isFinite else { return outcome.isNaN ? .nan : .infinity }
        let z = (outcome - location) / scale
        return log(scale) - Self.logDensity(z, df: degreesOfFreedom)
    }

    /// The probability integral transform F(y) (Dawid 1984, JRSS A 147, 278–292; Gneiting, Balabdaoui & Raftery 2007, JRSS B 69,
    /// 243–268): uniform on [0, 1] when the forecasts are calibrated.
    public func pit(_ outcome: Double) -> Double {
        DeterministicStats.studentTCDF((outcome - location) / scale, df: degreesOfFreedom)
    }

    /// The central interval with probability `probability`, μ ± σ·t_{(1+p)/2, ν}; nil unless 0 < p < 1. An outcome lies inside it
    /// exactly when its PIT lies in [(1 − p)/2, (1 + p)/2], up to the quantile's bisection tolerance (`IntervalCoverage.record(pit:)`
    /// counts it that way without a quantile).
    public func centralInterval(probability: Double) -> ClosedRange<Double>? {
        guard probability > 0, probability < 1 else { return nil }
        let quantile = DeterministicStats.studentTQuantile((1 + probability) / 2, df: degreesOfFreedom)
        guard quantile.isFinite else { return nil }
        return (location - scale * quantile)...(location + scale * quantile)
    }

    /// ln Γ(½) = ½ ln π.
    static let logHalf = 0.5 * log(Double.pi)

    /// ln f_ν(z) of the standard t.
    static func logDensity(_ z: Double, df nu: Double) -> Double {
        lgamma((nu + 1) / 2) - lgamma(nu / 2) - 0.5 * log(nu * Double.pi) - (nu + 1) / 2 * log1p(z * z / nu)
    }
}

/// A normal predictive distribution N(μ, σ²): the Student-t's limit as ν → ∞, and the plain conjugate filter's predictive when the
/// observation variance is known.
public struct NormalPredictive: Sendable, Equatable, Codable {

    public let mean: Double
    public let standardDeviation: Double

    /// nil unless the mean is finite and the standard deviation finite and positive.
    public init?(mean: Double, standardDeviation: Double) {
        guard mean.isFinite, standardDeviation.isFinite, standardDeviation > 0 else { return nil }
        self.mean = mean
        self.standardDeviation = standardDeviation
    }

    /// CRPS(N(μ, σ²), y) = σ[z(2Φ(z) − 1) + 2φ(z) − 1/√π], z = (y − μ)/σ (Gneiting, Raftery, Westveld & Goldman 2005, Mon. Wea.
    /// Rev. 133, 1098–1118; Gneiting & Raftery 2007).
    public func crps(_ outcome: Double) -> Double {
        guard outcome.isFinite else { return outcome.isNaN ? .nan : .infinity }
        let z = (outcome - mean) / standardDeviation
        let density = exp(-z * z / 2) / Self.rootTwoPi
        let standard = z * (2 * DeterministicStats.normalCDF(z) - 1) + 2 * density - 1 / Double.pi.squareRoot()
        return standardDeviation * standard
    }

    /// The log score −ln p(y) = ln σ + ½ln(2π) + z²/2.
    public func logScore(_ outcome: Double) -> Double {
        guard outcome.isFinite else { return outcome.isNaN ? .nan : .infinity }
        let z = (outcome - mean) / standardDeviation
        return log(standardDeviation) + 0.5 * log(2 * Double.pi) + z * z / 2
    }

    /// The probability integral transform Φ(z).
    public func pit(_ outcome: Double) -> Double {
        DeterministicStats.normalCDF((outcome - mean) / standardDeviation)
    }

    /// √(2π).
    static let rootTwoPi = (2 * Double.pi).squareRoot()
}
