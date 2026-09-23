import Foundation

/// 行优先稠密矩阵，仅供引擎内部使用（不公开）。
///
/// 状态维 ≤ 9（R-4-1：sleepRHR 的 trend + regression(3) + fourier(2) = 9），
/// 直接三重循环，不引入 Accelerate（规格 11.1）。所有操作返回新值，不共享存储。
struct Matrix: Sendable, Equatable {
    let rows: Int
    let cols: Int
    /// 行优先：元素 (i, j) 在 storage[i * cols + j]。
    private(set) var storage: [Double]

    init(rows: Int, cols: Int, repeating value: Double = 0) {
        precondition(rows >= 0 && cols >= 0, "矩阵维度不能为负")
        self.rows = rows
        self.cols = cols
        self.storage = Array(repeating: value, count: rows * cols)
    }

    init(rows: Int, cols: Int, storage: [Double]) {
        precondition(storage.count == rows * cols, "storage 长度 \(storage.count) 与 \(rows)×\(cols) 不符")
        self.rows = rows
        self.cols = cols
        self.storage = storage
    }

    static func identity(_ n: Int) -> Matrix {
        var m = Matrix(rows: n, cols: n)
        for i in 0..<n { m[i, i] = 1 }
        return m
    }

    /// 把若干方阵沿对角线拼成一个大方阵，块外为 0。
    static func blockDiagonal(_ blocks: [Matrix]) -> Matrix {
        precondition(blocks.allSatisfy { $0.rows == $0.cols }, "块对角只接受方阵")
        let n = blocks.reduce(0) { $0 + $1.rows }
        var m = Matrix(rows: n, cols: n)
        var offset = 0
        for block in blocks {
            for i in 0..<block.rows {
                for j in 0..<block.cols {
                    m[offset + i, offset + j] = block[i, j]
                }
            }
            offset += block.rows
        }
        return m
    }

    /// 外积 u vᵀ。
    static func outer(_ u: [Double], _ v: [Double]) -> Matrix {
        var m = Matrix(rows: u.count, cols: v.count)
        for i in 0..<u.count {
            for j in 0..<v.count {
                m[i, j] = u[i] * v[j]
            }
        }
        return m
    }

    /// 内积 uᵀv。
    static func dot(_ u: [Double], _ v: [Double]) -> Double {
        precondition(u.count == v.count, "内积向量长度不一致")
        var sum = 0.0
        for i in 0..<u.count { sum += u[i] * v[i] }
        return sum
    }

    subscript(row: Int, col: Int) -> Double {
        get { storage[row * cols + col] }
        set { storage[row * cols + col] = newValue }
    }

    func transposed() -> Matrix {
        var m = Matrix(rows: cols, cols: rows)
        for i in 0..<rows {
            for j in 0..<cols {
                m[j, i] = self[i, j]
            }
        }
        return m
    }

    static func * (lhs: Matrix, rhs: Matrix) -> Matrix {
        precondition(lhs.cols == rhs.rows, "矩阵乘法维度不匹配")
        var m = Matrix(rows: lhs.rows, cols: rhs.cols)
        for i in 0..<lhs.rows {
            for j in 0..<rhs.cols {
                var sum = 0.0
                for k in 0..<lhs.cols { sum += lhs[i, k] * rhs[k, j] }
                m[i, j] = sum
            }
        }
        return m
    }

    static func + (lhs: Matrix, rhs: Matrix) -> Matrix {
        precondition(lhs.rows == rhs.rows && lhs.cols == rhs.cols, "矩阵加法维度不匹配")
        return Matrix(rows: lhs.rows, cols: lhs.cols, storage: zip(lhs.storage, rhs.storage).map { $0 + $1 })
    }

    static func - (lhs: Matrix, rhs: Matrix) -> Matrix {
        precondition(lhs.rows == rhs.rows && lhs.cols == rhs.cols, "矩阵减法维度不匹配")
        return Matrix(rows: lhs.rows, cols: lhs.cols, storage: zip(lhs.storage, rhs.storage).map { $0 - $1 })
    }

    /// 矩阵乘列向量 M v。
    func multiplied(by v: [Double]) -> [Double] {
        precondition(v.count == cols, "矩阵乘向量维度不匹配")
        var result = [Double](repeating: 0, count: rows)
        for i in 0..<rows {
            var sum = 0.0
            for j in 0..<cols { sum += self[i, j] * v[j] }
            result[i] = sum
        }
        return result
    }

    func scaled(by factor: Double) -> Matrix {
        Matrix(rows: rows, cols: cols, storage: storage.map { $0 * factor })
    }

    /// (M + Mᵀ)/2（全局约束：每次更新后对称化）。对已逐位对称的矩阵是恒等：(x + x)/2 == x 在 IEEE 754 下精确成立。
    func symmetrized() -> Matrix {
        precondition(rows == cols, "只有方阵能对称化")
        var m = self
        for i in 0..<rows {
            for j in 0..<cols {
                m[i, j] = (self[i, j] + self[j, i]) / 2
            }
        }
        return m
    }

    // MARK: - 少分配的组合运算（DiscountDLM 每步用；与上面的逐个算子逐位相同）

    /// M R Mᵀ：先算 T = M·R，再算 T·Mᵀ（读 M[j, k]，不建转置）。两处内积都从 0.0 起按 k 升序累加，
    /// 与 `m * r * m.transposed()` 的每个内积同一求和顺序，逐位相同；少分配一个转置。
    static func sandwich(_ m: Matrix, _ r: Matrix) -> Matrix {
        precondition(r.rows == r.cols && m.cols == r.rows, "夹心乘维度不匹配")
        let t = m * r
        var result = Matrix(rows: m.rows, cols: m.rows)
        for i in 0..<m.rows {
            for j in 0..<m.rows {
                var sum = 0.0
                for k in 0..<t.cols { sum += t[i, k] * m[j, k] }
                result[i, j] = sum
            }
        }
        return result
    }

    /// I − u vᵀ，一次建成：(i == j ? 1 : 0) − u[i]·v[j]，与 `identity(n) - outer(u, v)` 逐位相同（减法照做，不改写成取负）。
    static func identityMinusOuter(_ u: [Double], _ v: [Double]) -> Matrix {
        precondition(u.count == v.count, "I − u vᵀ 要求方阵")
        var m = Matrix(rows: u.count, cols: v.count)
        for i in 0..<u.count {
            for j in 0..<v.count {
                m[i, j] = (i == j ? 1 : 0) - u[i] * v[j]
            }
        }
        return m
    }

    /// 原地 `self + outer(u, u).scaled(by: factor)`：每格 x + (u[i]·u[j])·factor，与先建外积、缩放再相加逐位相同。
    mutating func addScaledOuter(_ u: [Double], by factor: Double) {
        precondition(rows == u.count && cols == u.count, "外积维度不匹配")
        for i in 0..<rows {
            for j in 0..<cols {
                self[i, j] = self[i, j] + u[i] * u[j] * factor
            }
        }
    }

    /// 原地 `scaled(by:)`。
    mutating func scale(by factor: Double) {
        for index in storage.indices {
            storage[index] = storage[index] * factor
        }
    }

    /// 原地第 i 行乘 factors[i]、第 j 列乘 factors[j]：每格 (x·factors[i])·factors[j]（从左到右，与 `x * fi * fj` 同式）。
    mutating func scaleRowsAndColumns(by factors: [Double]) {
        precondition(rows == cols && factors.count == rows, "行列缩放维度不匹配")
        for i in 0..<rows {
            for j in 0..<cols {
                self[i, j] = self[i, j] * factors[i] * factors[j]
            }
        }
    }

    /// 原地 `symmetrized()`：i < j 的一对格子取 (a + b)/2 写回两处（加法可交换，与两格各算一次逐位相同）；
    /// 对角照样算 (x + x)/2（有限值上是恒等，溢出时与原式一样变 ∞）。
    mutating func symmetrize() {
        precondition(rows == cols, "只有方阵能对称化")
        for i in 0..<rows {
            self[i, i] = (self[i, i] + self[i, i]) / 2
            for j in (i + 1)..<cols {
                let average = (self[i, j] + self[j, i]) / 2
                self[i, j] = average
                self[j, i] = average
            }
        }
    }

    /// 取行下标 rowIndices × 列下标 colIndices 的子矩阵。
    func submatrix(rows rowIndices: [Int], cols colIndices: [Int]) -> Matrix {
        var m = Matrix(rows: rowIndices.count, cols: colIndices.count)
        for (i, r) in rowIndices.enumerated() {
            for (j, c) in colIndices.enumerated() {
                m[i, j] = self[r, c]
            }
        }
        return m
    }

    /// 把 sub 写回 rowIndices × colIndices 的位置。
    mutating func setSubmatrix(_ sub: Matrix, rows rowIndices: [Int], cols colIndices: [Int]) {
        precondition(sub.rows == rowIndices.count && sub.cols == colIndices.count, "子矩阵维度与下标数不符")
        for (i, r) in rowIndices.enumerated() {
            for (j, c) in colIndices.enumerated() {
                self[r, c] = sub[i, j]
            }
        }
    }
}
