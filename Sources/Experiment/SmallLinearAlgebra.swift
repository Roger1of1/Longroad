import Foundation

/// ≤ 16 维的对称正定线性代数（阶段 4 计划 Task 9）：Gram 矩阵、逐列加入的 Cholesky、解方程、求逆、夹心乘积。
///
/// 矩阵一律按行主序存在扁平的 `[Double]` 里（`a[i * dimension + j]`）。**求和顺序固定**：每个内积都按下标升序从 0 累加，
/// 同一输入逐位同一输出；对称结果只算上三角再镜像，保证逐位对称。不做任何并行或 SIMD 重排。
enum SmallLinearAlgebra {
    /// 维数上限（本包最大的设计是单元模型 10 列 + 调节 3 列）。
    static let maximumDimension = 16

    /// Gram 矩阵 X'X（p × p）。`x` 是 n × p 行主序；元素 (i, j) = Σ_r x_ri x_rj，r 升序累加；只算 i ≤ j 再镜像。
    static func gram(_ x: [Double], rows n: Int, columns p: Int) -> [Double] {
        precondition(x.count == n * p, "设计矩阵尺寸不符")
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

    /// X'y（长度 p），r 升序累加。
    static func crossProduct(_ x: [Double], rows n: Int, columns p: Int, response y: [Double]) -> [Double] {
        precondition(x.count == n * p && y.count == n, "设计矩阵与响应尺寸不符")
        var b = [Double](repeating: 0, count: p)
        for r in 0..<n {
            let base = r * p
            for j in 0..<p {
                b[j] += x[base + j] * y[r]
            }
        }
        return b
    }

    /// 逐列加入的 Cholesky（左视、按列序）：第 j 列相对已保留列的残差平方 d = A_jj − Σ l_k² 满足
    /// d ≤ `tolerance` · A_jj（或非有限、A_jj ≤ 0）时判为与前列线性相关、丢弃；否则保留并把 √d 放上对角。
    /// 返回保留列（原下标，升序）与它们的下三角因子 L（q × q 行主序，A_retained = L L'）。
    /// 零方差列不在这里判（调用方先按精确相等丢弃，才能给出「零方差」与「共线」一致的列序）。
    static func incrementalCholesky(_ a: [Double], dimension p: Int, tolerance: Double) -> (retained: [Int], factor: [Double]) {
        precondition(a.count == p * p && p <= maximumDimension, "Gram 矩阵尺寸不符或超过维数上限")
        var retained: [Int] = []
        var rows: [[Double]] = []          // L 的各行（第 i 行长 i + 1）
        for j in 0..<p {
            let diagonal = a[j * p + j]
            guard diagonal > 0, diagonal.isFinite else { continue }
            var l = [Double](repeating: 0, count: retained.count)
            for (i, column) in retained.enumerated() {
                var s = a[j * p + column]
                for k in 0..<i {
                    s -= rows[i][k] * l[k]
                }
                l[i] = s / rows[i][i]
            }
            var d = diagonal
            for k in 0..<l.count {
                d -= l[k] * l[k]
            }
            guard d.isFinite, d > tolerance * diagonal else { continue }
            retained.append(j)
            rows.append(l + [d.squareRoot()])
        }
        let q = retained.count
        var factor = [Double](repeating: 0, count: q * q)
        for i in 0..<q {
            for k in 0...i {
                factor[i * q + k] = rows[i][k]
            }
        }
        return (retained, factor)
    }

    /// 严格 Cholesky：任何一列被判线性相关即 nil（公开 API `DayClusteredHAC.covariance` 用；分析内部用逐列加入的版本）。
    static func cholesky(_ a: [Double], dimension p: Int, tolerance: Double) -> [Double]? {
        let result = incrementalCholesky(a, dimension: p, tolerance: tolerance)
        return result.retained.count == p ? result.factor : nil
    }

    /// 解 L L' x = b：先前代 L z = b，再回代 L' x = z。
    static func solve(cholesky l: [Double], dimension q: Int, rhs b: [Double]) -> [Double] {
        precondition(l.count == q * q && b.count == q, "Cholesky 因子与右端尺寸不符")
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

    /// (L L')⁻¹ = L⁻ᵀ L⁻¹：先前代求下三角 L⁻¹，再 (A⁻¹)_ij = Σ_{k ≥ max(i, j)} (L⁻¹)_ki (L⁻¹)_kj，k 升序；只算 i ≤ j 再镜像。
    static func inverse(cholesky l: [Double], dimension q: Int) -> [Double] {
        precondition(l.count == q * q, "Cholesky 因子尺寸不符")
        var lInverse = [Double](repeating: 0, count: q * q)
        for column in 0..<q {
            // 解 L y = e_column；y 的前 column 个分量为 0。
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

    /// 夹心 B Ω B（B、Ω 对称，q × q）：T = Ω B，(BΩB)_ij = Σ_c B_ic T_cj，c 升序；只算 i ≤ j 再镜像（逐位对称）。
    static func sandwich(bread b: [Double], meat omega: [Double], dimension q: Int) -> [Double] {
        precondition(b.count == q * q && omega.count == q * q, "夹心尺寸不符")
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

    /// 把上三角抄到下三角。
    private static func mirrorUpper(_ a: inout [Double], dimension p: Int) {
        for i in 0..<p {
            for j in 0..<i {
                a[i * p + j] = a[j * p + i]
            }
        }
    }
}
