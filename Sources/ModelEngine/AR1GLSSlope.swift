import Foundation

/// 调整后序列对日下标的 AR(1) GLS 斜率（阶段 7 Task 17 C2，计划 T17「规则」：Prais–Winsten，φ 用相邻对估计、不收缩，迭代一次）：
///
/// 1. OLS 残差 e_i（`OLSLine`）；φ̂ = 日历相邻（日差 1）的残差对的相关系数（`AdjacentPairPhi.correlation`，合并均值），
///    少于 2 对或无定义取 0，裁到 ±0.99（只为数值稳定）。
/// 2. 按日历间隔变换（间隔 g 的 AR(1)：u_i − φ^g u_{i−1} 的方差是一步新息方差的 (1 − φ^{2g})/(1 − φ²) 倍）：
///    首点乘 √(1 − φ²)；其后 ρ = φ^g，乘 √((1 − φ²)/(1 − ρ²))：y* = c·(r_i − ρ r_{i−1})，X* = c·[1 − ρ, x_i − ρ x_{i−1}]（x 为中心化日下标）。
///    g = 1 时就是标准的 Prais–Winsten；φ = 0 时退化为 OLS。
/// 3. 变换后的 OLS（两列、不另加截距）：b̂ = [(X*′X*)⁻¹X*′y*]₂，σ̂² = SSR/(n − 2)，Var(b̂) = σ̂²·[(X*′X*)⁻¹]₂₂，自由度 n − 2。
public enum AR1GLSSlope {

    public struct Estimate: Sendable, Equatable {
        public let slope: Double
        public let variance: Double
        public let degreesOfFreedom: Double
        public let count: Int
        /// 用到的 φ̂（裁后）。
        public let phi: Double
    }

    /// 点按日升序、日互不相同。少于 `minimumPoints` 个点、设计奇异或结果非有限时 nil。
    public static func estimate(_ points: [AdjustedResidualSeries.Point]) -> Estimate? {
        let n = points.count
        guard n >= EngineParameters.LongTermInference.minimumPoints, let ols = OLSLine.fit(points) else { return nil }
        let bound = EngineParameters.LongTermInference.ar1PhiBound
        let residualSeries = zip(points, ols.residuals).map { (day: $0.day, value: $1) }
        let raw = AdjacentPairPhi.correlation(AdjacentPairPhi.adjacentPairs(residualSeries)) ?? 0
        let phi = min(max(raw, -bound), bound)

        // 变换后的设计与响应，同时累加 X*′X* 与 X*′y*。
        var a11 = 0.0, a12 = 0.0, a22 = 0.0, c1 = 0.0, c2 = 0.0
        var rows: [(x1: Double, x2: Double, y: Double)] = []
        rows.reserveCapacity(n)
        let base = 1 - phi * phi
        for i in 0..<n {
            let x = ols.centeredDays[i]
            let y = points[i].value
            let transformed: (x1: Double, x2: Double, y: Double)
            if i == 0 {
                let c = base.squareRoot()
                transformed = (c, c * x, c * y)
            } else {
                let gap = points[i].day - points[i - 1].day
                let rho = pow(phi, Double(gap))
                let denominator = 1 - rho * rho
                guard denominator > 0 else { return nil }
                let c = (base / denominator).squareRoot()
                transformed = (c * (1 - rho), c * (x - rho * ols.centeredDays[i - 1]), c * (y - rho * points[i - 1].value))
            }
            rows.append(transformed)
            a11 += transformed.x1 * transformed.x1
            a12 += transformed.x1 * transformed.x2
            a22 += transformed.x2 * transformed.x2
            c1 += transformed.x1 * transformed.y
            c2 += transformed.x2 * transformed.y
        }
        let determinant = a11 * a22 - a12 * a12
        guard determinant > 0, determinant.isFinite else { return nil }
        let intercept = (a22 * c1 - a12 * c2) / determinant
        let slope = (a11 * c2 - a12 * c1) / determinant
        var ssr = 0.0
        for row in rows {
            let e = row.y - intercept * row.x1 - slope * row.x2
            ssr += e * e
        }
        let sigma2 = ssr / Double(n - 2)
        let variance = sigma2 * a11 / determinant
        guard slope.isFinite, variance.isFinite, variance >= 0 else { return nil }
        return Estimate(slope: slope, variance: variance, degreesOfFreedom: Double(n - 2), count: n, phi: phi)
    }
}
