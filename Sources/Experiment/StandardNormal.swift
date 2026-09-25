import Foundation

/// 标准正态分布的分布函数与分位数（阶段 7 Task 9 的所需单元估算用）。纯函数、确定性。
enum StandardNormal {
    /// Φ(x) = erfc(−x/√2) / 2（libm 的 erfc，双精度全程有效）。
    static func cdf(_ x: Double) -> Double {
        0.5 * erfc(-x / 2.0.squareRoot())
    }

    /// Φ⁻¹(p)，p ∈ (0, 1)（违反是调用方编程错误）。在 [−40, 40] 上对单调的 Φ 二分到区间不再缩小（至多 2,100 步，实际约 60 步收敛到
    /// 相邻双精度数），不用有理逼近的系数表——所需单元的搜索只调几次，精度与可审计性比速度重要。黄金值见 `ExperimentForecastTests`。
    static func quantile(_ p: Double) -> Double {
        precondition(p > 0 && p < 1, "分位数的概率必须在 (0, 1)")
        var low = -40.0
        var high = 40.0
        for _ in 0..<2_100 {
            let middle = 0.5 * (low + high)
            guard middle > low && middle < high else { break }
            if cdf(middle) < p {
                low = middle
            } else {
                high = middle
            }
        }
        return 0.5 * (low + high)
    }
}
