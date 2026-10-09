import Foundation

/// 同比（阶段 7 Task 17，计划 T17「同比」）：近 56 天调整后均值 − 去年同期 56 天调整后均值。两段用**同一个**评估日状态调整
///（`AdjustedResidualSeries`，周期项倒转回各自的日子），差的方差 = 两段各自 HAC 均值方差之和：
///
///   Var(r̄) = [Σ e_i² + 2 Σ_{i<j, 1 ≤ d_j − d_i ≤ L} (1 − (d_j − d_i)/(L + 1)) e_i e_j] / n² × n/(n − 1)，e = r − r̄，L 同 `HACSlope`
///
/// 自由度 = n₁ + n₂ − 2。两段各至少 `yearOverYearMinimumPoints` 个点，否则不评估。判定与 8 周变化同一段（`LongTermChangeTest`）。
public enum YearOverYear {

    public struct Estimate: Sendable, Equatable {
        /// 近段均值 − 去年同期均值（该特征的原始单位）。
        public let difference: Double
        public let variance: Double
        public let degreesOfFreedom: Double
        public let recentCount: Int
        public let pastCount: Int
    }

    public static func estimate(
        recent: [AdjustedResidualSeries.Point], past: [AdjustedResidualSeries.Point],
        maximumLag: Int = EngineParameters.LongTermInference.hacMaximumLag
    ) -> Estimate? {
        let minimum = EngineParameters.LongTermInference.yearOverYearMinimumPoints
        guard recent.count >= minimum, past.count >= minimum,
              let recentMean = meanAndVariance(recent, maximumLag: maximumLag),
              let pastMean = meanAndVariance(past, maximumLag: maximumLag) else { return nil }
        let difference = recentMean.mean - pastMean.mean
        let variance = recentMean.variance + pastMean.variance
        guard difference.isFinite, variance.isFinite, variance >= 0 else { return nil }
        return Estimate(
            difference: difference, variance: variance, degreesOfFreedom: Double(recent.count + past.count - 2),
            recentCount: recent.count, pastCount: past.count
        )
    }

    /// 一段的均值与 HAC 均值方差。少于 2 个点 nil。
    static func meanAndVariance(_ points: [AdjustedResidualSeries.Point], maximumLag: Int) -> (mean: Double, variance: Double)? {
        let n = points.count
        guard n >= 2 else { return nil }
        var sum = 0.0
        for point in points { sum += point.value }
        let mean = sum / Double(n)
        let deviations = points.map { $0.value - mean }
        let lag = HACSlope.lag(count: n, maximumLag: maximumLag)
        let omega = HACSlope.bartlettLongRunSum(deviations, days: points.map(\.day), lag: lag)
        let variance = omega / Double(n * n) * Double(n) / Double(n - 1)
        return (mean, variance)
    }
}
