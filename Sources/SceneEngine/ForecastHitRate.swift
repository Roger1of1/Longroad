import Foundation

/// 一种预报规则在记分卡上的命中（阶段 7 Task 26）：命中数、评分的标签数、命中率与 Wilson 95% 区间。
public struct ForecastHitRate: Sendable, Equatable, Codable {
    public let hits: Int
    public let total: Int
    /// hits / total。
    public let rate: Double
    /// Wilson 95% 区间（Agresti & Coull 1998：p 靠近 0、1 或 n 小时比 Wald 可靠）。
    public let interval95: ClosedRange<Double>

    public init(hits: Int, total: Int, rate: Double, interval95: ClosedRange<Double>) {
        self.hits = hits
        self.total = total
        self.rate = rate
        self.interval95 = interval95
    }

    /// 由命中数与总数算出率与区间。`total` > 0（记分卡只在 ≥ 20 条时建）。
    public init(hits: Int, total: Int) {
        self.init(
            hits: hits, total: total, rate: Double(hits) / Double(total),
            interval95: Self.wilson(successes: hits, trials: total, z: SceneConstants.Forecast.Scorecard.wilsonZ95)
        )
    }

    /// Wilson 区间：(p̂ + z²/2n ± z·√(p̂(1−p̂)/n + z²/4n²)) / (1 + z²/n)。0 次成功的下界取 0、全成功的上界取 1（解析值，免得浮点差一点）；
    /// `trials` = 0 → [0, 1]。与 `Insights.FeelAgreementStats.wilson` 同一算式（本包不依赖 Insights）。
    public static func wilson(successes: Int, trials: Int, z: Double) -> ClosedRange<Double> {
        guard trials > 0 else { return 0...1 }
        let n = Double(trials)
        let p = Double(successes) / n
        let z2 = z * z
        let denominator = 1 + z2 / n
        let center = (p + z2 / (2 * n)) / denominator
        let half = z * (p * (1 - p) / n + z2 / (4 * n * n)).squareRoot() / denominator
        let lower = successes == 0 ? 0 : max(0, center - half)
        let upper = successes == trials ? 1 : min(1, center + half)
        return lower...upper
    }
}
