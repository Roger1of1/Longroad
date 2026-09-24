import Foundation

/// 按日聚合的 Newey–West 协方差（规格 9.3「Newey-West（滞后 7）」；阶段 4 计划 Task 9「方差」）。
///
///     S_d = Σ_{k ∈ 日 d} x_k e_k
///     Ω   = Σ_d S_d S_d' + Σ_{l=1}^{L} (1 − l/(L+1)) Σ_d (S_d S_{d−l}' + S_{d−l} S_d')
///     V₀  = (X'X)⁻¹ Ω (X'X)⁻¹                       （本函数的返回值：小样本校正**之前**）
///
/// d 是日历日序号：空日计入间隔（等价于在补零的完整日序列上做 Bartlett 核）。同日单元先求和再进核，所以同日的相关
/// 不虚增有效样本（同日复制一行 SE 不变），跨日相关截到 L 天。Bartlett 权重在补零的日序列上保证 Ω 半正定。
/// 分析里再乘 n / (n − q)（`CenteredRegression`）。不用 GEE sandwich（规格原文：它是对个体数的渐近）；
/// 不用 moving-block bootstrap（确定性、省算）。
///
/// 求和顺序固定：S_d 按行序累加；Ω 按日升序，每日先加自身项、再由近到远加回看项；逐位可重放。
public enum DayClusteredHAC {

    /// 小样本校正前的夹心 V₀（q × q，逐位对称）。输入不一致（行数、列数、日序号个数不符，空设计，滞后 < 0，非有限值）或
    /// X'X 奇异（有列与前列线性相关）时返回 nil——不出 NaN。
    public static func covariance(design: [[Double]], residuals: [Double], dayIndex: [Int], lag: Int) -> [[Double]]? {
        let n = design.count
        guard n > 0, lag >= 0, residuals.count == n, dayIndex.count == n, let q = design.first?.count, q > 0,
              q <= SmallLinearAlgebra.maximumDimension, design.allSatisfy({ $0.count == q }) else { return nil }
        let x = design.flatMap { $0 }
        guard x.allSatisfy(\.isFinite), residuals.allSatisfy(\.isFinite) else { return nil }
        let gram = SmallLinearAlgebra.gram(x, rows: n, columns: q)
        guard let factor = SmallLinearAlgebra.cholesky(gram, dimension: q, tolerance: ExperimentConstants.Analysis.collinearityTolerance) else {
            return nil
        }
        let bread = SmallLinearAlgebra.inverse(cholesky: factor, dimension: q)
        let v = sandwich(design: x, rows: n, columns: q, residuals: residuals, dayIndex: dayIndex, lag: lag, bread: bread)
        guard v.allSatisfy(\.isFinite) else { return nil }
        return (0..<q).map { i in Array(v[(i * q)..<((i + 1) * q)]) }
    }

    /// V₀ = B Ω B（扁平 q × q）。`design` 为 n × q 行主序，`bread` = (X'X)⁻¹。
    static func sandwich(design x: [Double], rows n: Int, columns q: Int, residuals e: [Double], dayIndex: [Int], lag: Int, bread: [Double]) -> [Double] {
        SmallLinearAlgebra.sandwich(bread: bread, meat: meat(design: x, rows: n, columns: q, residuals: e, dayIndex: dayIndex, lag: lag), dimension: q)
    }

    /// Ω（扁平 q × q，逐位对称）。
    static func meat(design x: [Double], rows n: Int, columns q: Int, residuals e: [Double], dayIndex: [Int], lag: Int) -> [Double] {
        precondition(x.count == n * q && e.count == n && dayIndex.count == n && lag >= 0, "HAC 输入尺寸不符")
        // 日和 S_d：按行序累加进各日的槽。
        var slotOfDay: [Int: Int] = [:]
        var days: [Int] = []
        var sums: [Double] = []
        for r in 0..<n {
            let day = dayIndex[r]
            let slot: Int
            if let existing = slotOfDay[day] {
                slot = existing
            } else {
                slot = days.count
                slotOfDay[day] = slot
                days.append(day)
                sums.append(contentsOf: repeatElement(0, count: q))
            }
            for j in 0..<q {
                sums[slot * q + j] += x[r * q + j] * e[r]
            }
        }
        let order = days.indices.sorted { days[$0] < days[$1] }

        var omega = [Double](repeating: 0, count: q * q)
        for (position, slot) in order.enumerated() {
            let s = slot * q
            for i in 0..<q {
                for j in i..<q {
                    omega[i * q + j] += sums[s + i] * sums[s + j]
                }
            }
            // 由近到远回看 1…L 天内有单元的日；更早的日间隔 > L，权重为 0。
            var back = position - 1
            while back >= 0 {
                let earlier = order[back]
                let gap = days[slot] - days[earlier]
                if gap > lag { break }
                let weight = 1 - Double(gap) / Double(lag + 1)
                let t = earlier * q
                for i in 0..<q {
                    for j in i..<q {
                        omega[i * q + j] += weight * (sums[s + i] * sums[t + j] + sums[t + i] * sums[s + j])
                    }
                }
                back -= 1
            }
        }
        for i in 0..<q {
            for j in 0..<i {
                omega[i * q + j] = omega[j * q + i]
            }
        }
        return omega
    }
}
