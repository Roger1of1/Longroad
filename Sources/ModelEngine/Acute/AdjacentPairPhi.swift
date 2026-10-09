import Foundation

/// 确认层残差 φ 的相邻对估计（阶段 7 Task 10，裁定 R-P7-13；审计第 4 项、缺陷 4）。
///
/// 生产的 `ARCalibrator.estimatePhi` 在剔除 R0 / 外源 / 缺失夜后**拼接**的序列上做 Yule–Walker：隔了几夜的两个值也被当成滞后 1，
/// 回放 AB 表里拼接 φ̂ 的中位比真 φ 低 0.12–0.13（真 0.45，拼接 0.31）。这里只用日历上**相邻**（行下标差 1，行是逐周期连续的，
/// 占位行保证下标 = 日历天）且两夜都在序列里的对：
///
///   r₁ = Σ(a − m)(b − m) / √(Σ(a − m)² · Σ(b − m)²)，m = 全部对两端值的合并均值（与回放实验室 `PhiEstimate.adjacentPairCorrelation` 同式），
///   φ̃ = (n·r₁ + n₀·φ₀) / (n + n₀)，裁到 `bounds`；n < `minimumPairs` 或 r₁ 无定义（方差为 0、含非有限值）时取 φ₀（裁到 `bounds`）。
///
/// 生产值 φ₀ = 0.4（规格 7.1「健康人 0.3–0.6」的中点）、n₀ = 30 对、< 10 对取 φ₀、界 [0, 0.8]（`EngineParameters.AcuteScale`）。
/// 求和按下标顺序依次累加（确定性，不用补偿求和）。
public enum AdjacentPairPhi {

    /// `z` 按 `day` 升序（`EngineRunner` 的校准残差天然如此）；同一天出现两次时后一个不与前一个配对（差为 0，不是相邻）。
    public static func estimate(
        z: [(day: Int, value: Double)], shrinkTarget: Double, priorPairs: Double, minimumPairs: Int, bounds: ClosedRange<Double>
    ) -> Double {
        let pairs = adjacentPairs(z)
        guard pairs.count >= minimumPairs, let r1 = correlation(pairs) else {
            return clamp(shrinkTarget, to: bounds)
        }
        let n = Double(pairs.count)
        return clamp((n * r1 + priorPairs * shrinkTarget) / (n + priorPairs), to: bounds)
    }

    /// 日历上相邻（`day` 恰差 1）的连续两项组成的对，按出现顺序。
    public static func adjacentPairs(_ z: [(day: Int, value: Double)]) -> [(Double, Double)] {
        var pairs: [(Double, Double)] = []
        for index in z.indices.dropFirst() where z[index].day == z[index - 1].day + 1 {
            pairs.append((z[index - 1].value, z[index].value))
        }
        return pairs
    }

    /// 相邻对的 r₁（合并均值）。少于 2 对、含非有限值、或任一端方差为 0 时 nil。
    public static func correlation(_ pairs: [(Double, Double)]) -> Double? {
        guard pairs.count >= 2, pairs.allSatisfy({ $0.0.isFinite && $0.1.isFinite }) else { return nil }
        var total = 0.0
        for (a, b) in pairs {
            total = total + a + b   // 左结合 ((total + a) + b)，与实验室参考版的 reduce 逐位相同
        }
        let mean = total / Double(2 * pairs.count)
        var cross = 0.0
        var first = 0.0
        var second = 0.0
        for (a, b) in pairs {
            cross += (a - mean) * (b - mean)
            first += (a - mean) * (a - mean)
            second += (b - mean) * (b - mean)
        }
        let denominator = (first * second).squareRoot()
        guard denominator > 0 else { return nil }
        let r1 = cross / denominator
        return r1.isFinite ? r1 : nil
    }

    private static func clamp(_ value: Double, to bounds: ClosedRange<Double>) -> Double {
        min(max(value, bounds.lowerBound), bounds.upperBound)
    }
}
