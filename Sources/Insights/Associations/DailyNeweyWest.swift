import Foundation

/// 行为关联的回归（计划 Task 25，裁定 R-P7-31）：普通最小二乘 + 按日历日的 Newey–West 标准误（Bartlett 核，滞后 L）。纯函数、确定性。
///
///     S_d = Σ_{行 ∈ 日 d} x e
///     Ω   = Σ_d S_d S_d' + Σ_{l=1}^{L} (1 − l/(L+1)) Σ_d (S_d S_{d−l}' + S_{d−l} S_d')
///     V₀  = (X'X)⁻¹ Ω (X'X)⁻¹
///
/// d 是日历日序号：空日计入间隔（等价于在补零的完整日序列上做 Bartlett 核，Ω 半正定）。`covariance` 返回小样本校正**之前**的 V₀，与
/// `Experiment.DayClusteredHAC.covariance` 同一个式子、同一种求和顺序（每个内积按下标升序、对称结果只算上三角再镜像；Ω 按日升序、每日
/// 先加自身、再由近到远加回看项），「每日一个单元」时两者逐位相同（`Insights` 不依赖 Experiment，AppCore 的测试对拍）。
/// `fit` 再乘 n / (n − q)（与实验分析同一个校正），自由度 n − q。
public enum DailyNeweyWest {

    /// 一次拟合。
    public struct Fit: Sendable, Equatable {
        public let coefficients: [Double]
        /// 校正后的协方差（q × q）。
        public let covariance: [[Double]]
        public let residuals: [Double]
        public let degreesOfFreedom: Int
        /// 残差 SD：√(Σe² / (n − q))。
        public let residualSD: Double
    }

    /// 列数上限（与实验分析的线性代数同一个）。
    static let maximumDimension = 16
    /// 逐列 Cholesky 判共线的相对容差（与实验分析同一个数，`ExperimentConstants.Analysis.collinearityTolerance`）。
    static let collinearityTolerance = 1e-10

    /// OLS + 校正后的 HAC 协方差；输入不一致、非有限、列共线或 n ≤ q 时 nil。
    public static func fit(design: [[Double]], response: [Double], dayIndex: [Int], lag: Int) -> Fit? {
        let n = design.count
        guard n > 0, response.count == n, response.allSatisfy(\.isFinite), let q = design.first?.count, n > q else { return nil }
        let x = design.flatMap { $0 }
        guard design.allSatisfy({ $0.count == q }), x.allSatisfy(\.isFinite), q <= maximumDimension,
              let factor = cholesky(gram(x, rows: n, columns: q), dimension: q) else { return nil }
        let beta = solve(cholesky: factor, dimension: q, rhs: crossProduct(x, rows: n, columns: q, response: response))
        let residuals = (0..<n).map { r in
            var fitted = 0.0
            for j in 0..<q { fitted += x[r * q + j] * beta[j] }
            return response[r] - fitted
        }
        guard let raw = covariance(design: design, residuals: residuals, dayIndex: dayIndex, lag: lag) else { return nil }
        let correction = Double(n) / Double(n - q)
        var sumOfSquares = 0.0
        for e in residuals { sumOfSquares += e * e }
        let covariance = raw.map { row in row.map { $0 * correction } }
        let sd = (sumOfSquares / Double(n - q)).squareRoot()
        guard beta.allSatisfy(\.isFinite), sd.isFinite else { return nil }
        return Fit(coefficients: beta, covariance: covariance, residuals: residuals, degreesOfFreedom: n - q, residualSD: sd)
    }

    /// 小样本校正前的 V₀（q × q，逐位对称）；输入不一致、非有限或 X'X 奇异时 nil。
    public static func covariance(design: [[Double]], residuals: [Double], dayIndex: [Int], lag: Int) -> [[Double]]? {
        let n = design.count
        guard n > 0, lag >= 0, residuals.count == n, dayIndex.count == n, let q = design.first?.count, q > 0,
              q <= maximumDimension, design.allSatisfy({ $0.count == q }) else { return nil }
        let x = design.flatMap { $0 }
        guard x.allSatisfy(\.isFinite), residuals.allSatisfy(\.isFinite),
              let factor = cholesky(gram(x, rows: n, columns: q), dimension: q) else { return nil }
        let bread = inverse(cholesky: factor, dimension: q)
        let v = sandwich(bread: bread, meat: meat(design: x, rows: n, columns: q, residuals: residuals, dayIndex: dayIndex, lag: lag), dimension: q)
        guard v.allSatisfy(\.isFinite) else { return nil }
        return (0..<q).map { i in Array(v[(i * q)..<((i + 1) * q)]) }
    }

    // MARK: - 小维对称正定线性代数（行主序扁平数组；每个内积按下标升序；对称结果只算上三角再镜像）

    static func gram(_ x: [Double], rows n: Int, columns p: Int) -> [Double] {
        var a = [Double](repeating: 0, count: p * p)
        for r in 0..<n {
            let base = r * p
            for i in 0..<p {
                let xi = x[base + i]
                for j in i..<p {
                    a[i * p + j] += xi * x[base + j]
                }
            }
        }
        mirrorUpper(&a, dimension: p)
        return a
    }

    static func crossProduct(_ x: [Double], rows n: Int, columns p: Int, response y: [Double]) -> [Double] {
        var b = [Double](repeating: 0, count: p)
        for r in 0..<n {
            let base = r * p
            for j in 0..<p {
                b[j] += x[base + j] * y[r]
            }
        }
        return b
    }

    /// 严格 Cholesky（左视、按列序）：任何一列相对前列的残差平方 ≤ 容差 × 对角（或非有限、对角 ≤ 0）即 nil。
    static func cholesky(_ a: [Double], dimension p: Int) -> [Double]? {
        var rows: [[Double]] = []
        for j in 0..<p {
            let diagonal = a[j * p + j]
            guard diagonal > 0, diagonal.isFinite else { return nil }
            var l = [Double](repeating: 0, count: rows.count)
            for i in 0..<rows.count {
                var s = a[j * p + i]
                for k in 0..<i {
                    s -= rows[i][k] * l[k]
                }
                l[i] = s / rows[i][i]
            }
            var d = diagonal
            for k in 0..<l.count {
                d -= l[k] * l[k]
            }
            guard d.isFinite, d > collinearityTolerance * diagonal else { return nil }
            rows.append(l + [d.squareRoot()])
        }
        var factor = [Double](repeating: 0, count: p * p)
        for i in 0..<p {
            for k in 0...i {
                factor[i * p + k] = rows[i][k]
            }
        }
        return factor
    }

    /// 解 L L' x = b。
    static func solve(cholesky l: [Double], dimension q: Int, rhs b: [Double]) -> [Double] {
        var z = [Double](repeating: 0, count: q)
        for i in 0..<q {
            var s = b[i]
            for k in 0..<i {
                s -= l[i * q + k] * z[k]
            }
            z[i] = s / l[i * q + i]
        }
        var x = [Double](repeating: 0, count: q)
        for i in stride(from: q - 1, through: 0, by: -1) {
            var s = z[i]
            for k in (i + 1)..<q {
                s -= l[k * q + i] * x[k]
            }
            x[i] = s / l[i * q + i]
        }
        return x
    }

    /// (L L')⁻¹ = L⁻ᵀ L⁻¹。
    static func inverse(cholesky l: [Double], dimension q: Int) -> [Double] {
        var lInverse = [Double](repeating: 0, count: q * q)
        for column in 0..<q {
            for i in column..<q {
                var s: Double = i == column ? 1 : 0
                for k in column..<i {
                    s -= l[i * q + k] * lInverse[k * q + column]
                }
                lInverse[i * q + column] = s / l[i * q + i]
            }
        }
        var result = [Double](repeating: 0, count: q * q)
        for i in 0..<q {
            for j in i..<q {
                var s: Double = 0
                for k in j..<q {
                    s += lInverse[k * q + i] * lInverse[k * q + j]
                }
                result[i * q + j] = s
            }
        }
        mirrorUpper(&result, dimension: q)
        return result
    }

    /// 夹心 B Ω B：T = Ω B，(BΩB)_ij = Σ_c B_ic T_cj。
    static func sandwich(bread b: [Double], meat omega: [Double], dimension q: Int) -> [Double] {
        var t = [Double](repeating: 0, count: q * q)
        for c in 0..<q {
            for j in 0..<q {
                var s: Double = 0
                for d in 0..<q {
                    s += omega[c * q + d] * b[d * q + j]
                }
                t[c * q + j] = s
            }
        }
        var result = [Double](repeating: 0, count: q * q)
        for i in 0..<q {
            for j in i..<q {
                var s: Double = 0
                for c in 0..<q {
                    s += b[i * q + c] * t[c * q + j]
                }
                result[i * q + j] = s
            }
        }
        mirrorUpper(&result, dimension: q)
        return result
    }

    /// Ω（见类型注释）。日和 S_d 按行序累加；Ω 按日升序，每日先加自身项、再由近到远加回看项（间隔 > L 停）。
    static func meat(design x: [Double], rows n: Int, columns q: Int, residuals e: [Double], dayIndex: [Int], lag: Int) -> [Double] {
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
        mirrorUpper(&omega, dimension: q)
        return omega
    }

    static func mirrorUpper(_ a: inout [Double], dimension p: Int) {
        for i in 0..<p {
            for j in 0..<i {
                a[i * p + j] = a[j * p + i]
            }
        }
    }
}
