import Foundation

/// 预报与一个简单基线的配对比较（阶段 7 Task 26，裁定 R-P7-F6）：同一批标签上逐条对比谁命中。
///
/// - `notBetter`：预报的命中数不多于基线（校准清单第 73 条「命中率不高于照抄昨天」的判据，按点估计）。
/// - `better`：多于基线，且精确 McNemar 检验（只看两者一中一不中的标签，二项分布 p = ½，双侧）p < 0.05。
/// - `indistinguishable`：多于基线，但差别还在噪声里（p ≥ 0.05）。
public enum ForecastBaselineComparison: String, Sendable, Codable, CaseIterable {
    case better
    case indistinguishable
    case notBetter

    /// `forecastOnly` = 预报中、基线不中的条数；`baselineOnly` = 基线中、预报不中的条数（两者之差 = 命中数之差）。
    public static func compare(forecastOnly: Int, baselineOnly: Int) -> ForecastBaselineComparison {
        guard forecastOnly > baselineOnly else { return .notBetter }
        let p = exactMcNemarPValue(forecastOnly: forecastOnly, baselineOnly: baselineOnly)
        return p < SceneConstants.Forecast.Scorecard.comparisonAlpha ? .better : .indistinguishable
    }

    /// 精确 McNemar（符号检验）的双侧 p：n = b + c 条不一致的标签里，少的一方 ≤ min(b, c) 的二项概率 × 2，截到 1。n = 0 → 1。
    /// 在对数域逐项累加（n 上千时 2⁻ⁿ 会下溢）：ln C(n, i) = ln C(n, i − 1) + ln(n − i + 1) − ln i，各项相对最大项取指数再求和。
    public static func exactMcNemarPValue(forecastOnly b: Int, baselineOnly c: Int) -> Double {
        let n = b + c
        guard n > 0 else { return 1 }
        let k = min(b, c)
        let logHalfPower = -Double(n) * log(2.0)
        var logTerms: [Double] = []
        logTerms.reserveCapacity(k + 1)
        var logChoose = 0.0
        for i in 0...k {
            if i > 0 {
                logChoose += log(Double(n - i + 1)) - log(Double(i))
            }
            logTerms.append(logChoose + logHalfPower)
        }
        // k ≤ n/2：C(n, i) 在 i ≤ k 上单调不减，最大项是最后一项。
        let largest = logTerms[k]
        let scaledSum = logTerms.reduce(0.0) { $0 + exp($1 - largest) }
        return min(1, 2 * exp(largest) * scaledSum)
    }
}
