import Foundation

/// 中心化回归 Y = g'α + (A − p)'β + ε 的拟合（规格 9.3「点估计」「方差」；阶段 4 计划 Task 9「估计」）。
///
/// 步骤（全部按固定顺序，逐位可重放）：
/// 1. 按 `columns` 的顺序取列值建 X（n × p，行序即传入顺序）。
/// 2. 截距之外的零方差列（全部行逐位相等）丢弃；余下的列按顺序做逐列加入的 Cholesky，与前列线性相关的也丢弃。
///    两类都记入 `dropped`（按列序）。处理列紧跟截距，所以与协变量共线时丢的是协变量。
/// 3. n ≤ q（保留列数）→ `insufficientData`，不出任何系数（小样本校正 n/(n−q) 无定义）。
/// 4. β̂ = (X'X)⁻¹X'y（Cholesky 解）；e = y − Xβ̂；V = n/(n − q) · (X'X)⁻¹ Ω (X'X)⁻¹（`DayClusteredHAC`，滞后 `lag` 天）。
/// 5. 任何系数或协方差非有限 → `singular`，不出系数。
///
/// 为什么中心化：处理列 A − p 在给定历史下均值为 0（p 固定、不看状态），所以 β̂ 对 g 的任意取法都一致（g 只影响精度）；
/// 这也是坡度档、标签进 g 不会、也不需要「控制混淆」的原因（阶段 4 计划 Task 9 裁定）。
enum CenteredRegression {

    struct Coefficient: Sendable, Equatable {
        let estimate: Double
        /// 小样本校正后的 V_jj。
        let variance: Double
        /// 该列非 0 的行数。
        let nonzero: Int
    }

    struct Fit: Sendable, Equatable {
        /// 行数。
        let n: Int
        /// 行里不同日序号的个数（日聚合 HAC 的簇数；下结论的第二道门槛，`ExperimentConstants.Analysis.minimumClaimDays`）。
        let dayCount: Int
        let status: FitStatus
        /// 保留的列（按请求顺序）。
        let retained: [DesignColumn]
        /// 丢弃的列（零方差或共线；按请求顺序）。
        let dropped: [DesignColumn]
        /// 与 `retained` 对齐的 β̂；非 `fitted` 时为空。
        let coefficients: [Double]
        /// 小样本校正后的协方差（`retained.count`² 行主序）；非 `fitted` 时为空。
        let covariance: [Double]
        /// 每个请求列非 0 的行数（不论是否保留）。
        let nonzeroCounts: [DesignColumn: Int]

        func coefficient(_ column: DesignColumn) -> Coefficient? {
            guard status == .fitted, let j = retained.firstIndex(of: column) else { return nil }
            let q = retained.count
            return Coefficient(estimate: coefficients[j], variance: covariance[j * q + j], nonzero: nonzeroCount(column))
        }

        func nonzeroCount(_ column: DesignColumn) -> Int {
            nonzeroCounts[column] ?? 0
        }
    }

    static func fit(rows: ArraySlice<AnalysisRow>, columns: [DesignColumn], lag: Int) -> Fit {
        let n = rows.count
        let p = columns.count
        precondition(p <= SmallLinearAlgebra.maximumDimension && lag >= 0, "设计列过多或滞后为负")
        var x = [Double](repeating: 0, count: n * p)
        var y = [Double](repeating: 0, count: n)
        var days = [Int](repeating: 0, count: n)
        var nonzero = [Int](repeating: 0, count: p)
        var varies = [Bool](repeating: false, count: p)
        for (r, row) in rows.enumerated() {
            y[r] = row.outcome
            days[r] = row.dayIndex
            for (j, column) in columns.enumerated() {
                let value = row.value(column)
                x[r * p + j] = value
                if value != 0 { nonzero[j] += 1 }
                if r > 0 && value != x[j] { varies[j] = true }
            }
        }
        var nonzeroCounts: [DesignColumn: Int] = [:]
        for (j, column) in columns.enumerated() {
            nonzeroCounts[column] = nonzero[j]
        }
        let dayCount = Set(days).count
        guard n > 0 else {
            return Fit(n: 0, dayCount: 0, status: .insufficientData, retained: [], dropped: [], coefficients: [], covariance: [], nonzeroCounts: nonzeroCounts)
        }

        // 2a. 零方差列（截距除外）：全部行与第一行逐位相等。
        let candidates = (0..<p).filter { columns[$0] == .intercept || varies[$0] }
        // 2b. 逐列加入的 Cholesky 判共线。
        let candidateDesign = submatrix(x, rows: n, columns: p, keeping: candidates)
        let gram = SmallLinearAlgebra.gram(candidateDesign, rows: n, columns: candidates.count)
        let (kept, factor) = SmallLinearAlgebra.incrementalCholesky(
            gram, dimension: candidates.count, tolerance: ExperimentConstants.Analysis.collinearityTolerance
        )
        let retainedIndices = kept.map { candidates[$0] }
        let retained = retainedIndices.map { columns[$0] }
        let dropped = (0..<p).filter { !retainedIndices.contains($0) }.map { columns[$0] }
        let q = retained.count

        // 3. 残差自由度。
        guard n > q else {
            return Fit(n: n, dayCount: dayCount, status: .insufficientData, retained: retained, dropped: dropped, coefficients: [], covariance: [], nonzeroCounts: nonzeroCounts)
        }

        // 4. β̂、残差、夹心与小样本校正。保留列的 Gram 与 Cholesky 因子直接取逐列加入时的结果（同一组列、同一顺序）。
        let design = submatrix(x, rows: n, columns: p, keeping: retainedIndices)
        let beta = SmallLinearAlgebra.solve(cholesky: factor, dimension: q, rhs: SmallLinearAlgebra.crossProduct(design, rows: n, columns: q, response: y))
        var residuals = [Double](repeating: 0, count: n)
        for r in 0..<n {
            var fitted: Double = 0
            for j in 0..<q {
                fitted += design[r * q + j] * beta[j]
            }
            residuals[r] = y[r] - fitted
        }
        let bread = SmallLinearAlgebra.inverse(cholesky: factor, dimension: q)
        let correction = Double(n) / Double(n - q)
        let covariance = DayClusteredHAC.sandwich(design: design, rows: n, columns: q, residuals: residuals, dayIndex: days, lag: lag, bread: bread)
            .map { $0 * correction }

        // 5. 非有限防线。
        guard beta.allSatisfy(\.isFinite), covariance.allSatisfy(\.isFinite) else {
            return Fit(n: n, dayCount: dayCount, status: .singular, retained: retained, dropped: dropped, coefficients: [], covariance: [], nonzeroCounts: nonzeroCounts)
        }
        return Fit(n: n, dayCount: dayCount, status: .fitted, retained: retained, dropped: dropped, coefficients: beta, covariance: covariance, nonzeroCounts: nonzeroCounts)
    }

    /// 从 n × p 的 X 按列下标（升序）抽子矩阵，行主序。
    private static func submatrix(_ x: [Double], rows n: Int, columns p: Int, keeping indices: [Int]) -> [Double] {
        var result: [Double] = []
        result.reserveCapacity(n * indices.count)
        for r in 0..<n {
            for j in indices {
                result.append(x[r * p + j])
            }
        }
        return result
    }
}
