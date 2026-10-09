import Foundation

/// 调整后序列对日下标的 OLS 斜率与 Newey–West 方差（阶段 7 Task 17 C1，计划 T17「规则」）：
///
///   r_i = a + b·d_i，x_i = d_i − d̄，b̂ = Σ x_i r_i / Σ x_i²，e_i = r_i − r̄ − b̂·x_i
///   Ω = Σ_i (x_i e_i)² + 2 Σ_{i<j, 1 ≤ d_j − d_i ≤ L} (1 − (d_j − d_i)/(L + 1))·x_i e_i·x_j e_j
///   Var(b̂) = Ω / (Σ x_i²)² × n/(n − 2)，自由度 n − 2，L = min(7, ⌊n/4⌋)
///
/// 滞后按**日历间隔**算（空日计入间隔，与实验的 `DayClusteredHAC` 同一写法；每天至多一点，不用按日聚合）。中心化的日下标让截距与斜率
/// 正交，斜率那一格的夹心就是 Ω / (Σx²)²。求和按日升序依次累加（确定性）。
public enum HACSlope {

    /// 斜率估计：b̂、Var(b̂)（已乘小样本因子）、自由度、点数。
    public struct Estimate: Sendable, Equatable {
        public let slope: Double
        public let variance: Double
        public let degreesOfFreedom: Double
        public let count: Int
    }

    /// 点按日升序、日互不相同。少于 `minimumPoints` 个点、日全相同或结果非有限时 nil。
    public static func estimate(
        _ points: [AdjustedResidualSeries.Point], maximumLag: Int = EngineParameters.LongTermInference.hacMaximumLag
    ) -> Estimate? {
        let n = points.count
        guard n >= EngineParameters.LongTermInference.minimumPoints else { return nil }
        guard let fit = OLSLine.fit(points) else { return nil }
        let lag = lag(count: n, maximumLag: maximumLag)
        let scores = zip(fit.centeredDays, fit.residuals).map { $0 * $1 }
        let omega = bartlettLongRunSum(scores, days: points.map(\.day), lag: lag)
        let variance = omega / (fit.sxx * fit.sxx) * Double(n) / Double(n - 2)
        guard variance.isFinite, variance >= 0, fit.slope.isFinite else { return nil }
        return Estimate(slope: fit.slope, variance: variance, degreesOfFreedom: Double(n - 2), count: n)
    }

    /// L = min(`maximumLag`, ⌊n / 4⌋)。
    static func lag(count n: Int, maximumLag: Int) -> Int {
        min(maximumLag, n / EngineParameters.LongTermInference.hacLagDivisor)
    }

    /// Σ_i s_i² + 2 Σ_{i<j, 1 ≤ d_j − d_i ≤ L} (1 − (d_j − d_i)/(L + 1))·s_i s_j（`days` 升序）。
    static func bartlettLongRunSum(_ scores: [Double], days: [Int], lag: Int) -> Double {
        var total = 0.0
        for j in scores.indices {
            total += scores[j] * scores[j]
            var i = j - 1
            while i >= 0 {
                let gap = days[j] - days[i]
                if gap > lag { break }
                if gap >= 1 {
                    total += 2 * (1 - Double(gap) / Double(lag + 1)) * scores[i] * scores[j]
                }
                i -= 1
            }
        }
        return total
    }
}

/// 一条直线的 OLS（`HACSlope`、`AR1GLSSlope` 共用）：中心化的日下标、斜率、残差与 Σx²。
struct OLSLine {
    let centeredDays: [Double]
    let residuals: [Double]
    let slope: Double
    let intercept: Double
    let sxx: Double

    static func fit(_ points: [AdjustedResidualSeries.Point]) -> OLSLine? {
        let n = Double(points.count)
        guard points.count >= 2 else { return nil }
        var daySum = 0.0
        var valueSum = 0.0
        for point in points {
            daySum += Double(point.day)
            valueSum += point.value
        }
        let dayMean = daySum / n
        let valueMean = valueSum / n
        let centered = points.map { Double($0.day) - dayMean }
        var sxx = 0.0
        var sxy = 0.0
        for (x, point) in zip(centered, points) {
            sxx += x * x
            sxy += x * point.value
        }
        guard sxx > 0 else { return nil }
        let slope = sxy / sxx
        let residuals = zip(centered, points).map { x, point in point.value - valueMean - slope * x }
        return OLSLine(centeredDays: centered, residuals: residuals, slope: slope, intercept: valueMean, sxx: sxx)
    }
}
