import Foundation
import ModelEngine

/// 按用户整群的自助法区间（报告用；阶段 7 Task 1 起）：同一用户的各周相关，按用户重抽比按周重抽诚实。
/// 统计量是比值估计 Σ和 / Σ数（每个群给 (和, 数)）；区间取重抽分布的 2.5% 与 97.5% 分位（百分位法，Efron & Tibshirani 1993）。
/// 确定性：固定种子的 `SeededGenerator`，同一输入逐位同一区间。
public enum ClusterBootstrap {

    public static let replicates = 1_000
    /// 固定种子（报告逐字节可重现）。
    static let seed: UInt64 = 20_260_925

    /// 群的 (和, 数)；数为 0 的群照样参与重抽（它们让分母变小）。总数为 0 时 nil。
    public static func ratioInterval(_ clusters: [(sum: Double, count: Int)], replicates: Int = replicates) -> ClosedRange<Double>? {
        guard !clusters.isEmpty, clusters.reduce(0, { $0 + $1.count }) > 0 else { return nil }
        var g = SeededGenerator(seed: seed)
        var estimates: [Double] = []
        estimates.reserveCapacity(replicates)
        let n = clusters.count
        for _ in 0..<replicates {
            var sum = 0.0
            var count = 0
            for _ in 0..<n {
                let index = min(Int((g.nextUnitOpen() * Double(n)).rounded(.down)), n - 1)
                sum += clusters[index].sum
                count += clusters[index].count
            }
            if count > 0 { estimates.append(sum / Double(count)) }
        }
        estimates.sort()
        guard let low = ReplayReport.quantile(estimates, 0.025), let high = ReplayReport.quantile(estimates, 0.975) else { return nil }
        return low...high
    }
}
