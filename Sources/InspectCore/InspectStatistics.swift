import Foundation
import VitalsCore

/// 报告用的描述统计。全部复用 `DeterministicStats`（与引擎同一份均值、SD、分位数），只补 Spearman 秩相关。
enum InspectStatistics {

    /// Spearman 相关至少要这么多对才算。裁定值：14 对（两周），再少秩相关的抽样误差大到没有意义。
    static let minimumCorrelationPairs = 14

    /// 一列数的摘要：条数、均值、样本 SD、P5 / P25 / P50 / P75 / P95、最小、最大。空列 nil。
    struct Summary: Sendable, Equatable {
        let count: Int
        let mean: Double
        let sd: Double?
        let p5: Double
        let p25: Double
        let median: Double
        let p75: Double
        let p95: Double
        let minimum: Double
        let maximum: Double
    }

    static func summary(_ values: [Double]) -> Summary? {
        let finite = values.filter(\.isFinite)
        guard let mean = DeterministicStats.mean(finite),
              let p5 = DeterministicStats.percentile(finite, 0.05),
              let p25 = DeterministicStats.percentile(finite, 0.25),
              let median = DeterministicStats.percentile(finite, 0.5),
              let p75 = DeterministicStats.percentile(finite, 0.75),
              let p95 = DeterministicStats.percentile(finite, 0.95),
              let minimum = finite.min(), let maximum = finite.max() else { return nil }
        return Summary(
            count: finite.count, mean: mean, sd: DeterministicStats.sampleSD(finite),
            p5: p5, p25: p25, median: median, p75: p75, p95: p95, minimum: minimum, maximum: maximum
        )
    }

    /// 一阶差分法的观测噪声估计 √(Var(Δx) / 2)——引擎 ≥ 30 夜后在线重估观测噪声用的同一式（规格 5.6「一阶差分方差的一半」）。
    /// 只取相邻两个都非 nil 的配对；少于 2 个差分时 nil。
    static func differenceNoiseSD(_ series: [Double?]) -> Double? {
        var differences: [Double] = []
        for index in series.indices.dropFirst() {
            guard let current = series[index], let previous = series[index - 1] else { continue }
            differences.append(current - previous)
        }
        guard let sd = DeterministicStats.sampleSD(differences) else { return nil }
        return sd / 2.0.squareRoot()
    }

    /// Spearman 秩相关（并列取平均秩，再对秩做 Pearson）。配对少于 `minimumCorrelationPairs` 或任一方秩方差为 0 时 nil。
    static func spearman(_ pairs: [(Double, Double)]) -> Double? {
        guard pairs.count >= minimumCorrelationPairs else { return nil }
        let xRanks = ranks(pairs.map(\.0))
        let yRanks = ranks(pairs.map(\.1))
        guard let meanX = DeterministicStats.mean(xRanks), let meanY = DeterministicStats.mean(yRanks) else { return nil }
        var covariance = 0.0
        var varianceX = 0.0
        var varianceY = 0.0
        for index in xRanks.indices {
            let dx = xRanks[index] - meanX
            let dy = yRanks[index] - meanY
            covariance += dx * dy
            varianceX += dx * dx
            varianceY += dy * dy
        }
        let r = covariance / (varianceX * varianceY).squareRoot()
        return r.isFinite ? r : nil
    }

    /// 平均秩（1 起）：并列的一组取它们秩的平均。
    static func ranks(_ values: [Double]) -> [Double] {
        let order = values.indices.sorted { (values[$0], $0) < (values[$1], $1) }
        var result = [Double](repeating: 0, count: values.count)
        var start = 0
        while start < order.count {
            var end = start
            while end + 1 < order.count, values[order[end + 1]] == values[order[start]] {
                end += 1
            }
            let averageRank = Double(start + end) / 2 + 1
            for position in start...end {
                result[order[position]] = averageRank
            }
            start = end + 1
        }
        return result
    }
}
