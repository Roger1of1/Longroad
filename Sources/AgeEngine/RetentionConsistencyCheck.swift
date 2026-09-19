import Foundation

/// 规格 6.2 的一致性检查：β_joint = R⁻¹ β_marg，r_joint = β_joint / β_marg，钳制 [0.3, 1.0]。
///
/// **只供引擎测试**（规格 6.2「一致性检查（引擎测试，不是运行时路径）」）；运行时用经验保留比 `AgeParameters.Metric.*.retention`。
/// 与经验 r_i 偏差 > `AgeParameters.Correlation.tolerance` 的轴以经验值为准并在测试夹具里记录。
/// 纯 Swift 高斯消元（部分主元），不引入 Accelerate。
public enum RetentionConsistencyCheck {

    /// 顺序同 `AgeParameters.Correlation.Axis`（vo2Max、sleepRHR、steps、walkingSpeed、sleepRegularity）。
    /// `correlation` 必须是 n×n，`marginalLnHRPerSD` 长度 n 且每项非零（否则比值无定义）。
    public static func jointRetention(correlation: [[Double]], marginalLnHRPerSD: [Double]) -> [Double] {
        let n = marginalLnHRPerSD.count
        precondition(n > 0, "至少一个轴")
        precondition(correlation.count == n && correlation.allSatisfy { $0.count == n }, "相关矩阵必须是 \(n)×\(n)")
        precondition(marginalLnHRPerSD.allSatisfy { $0 != 0 && $0.isFinite }, "边际 ln HR 必须是非零有限数")
        let joint = solve(correlation, marginalLnHRPerSD)
        let clamp = AgeParameters.Correlation.jointRetentionClamp
        return (0..<n).map { index in
            let ratio = joint[index] / marginalLnHRPerSD[index]
            return min(max(ratio, clamp.lowerBound), clamp.upperBound)
        }
    }

    /// |r_joint − r_empirical| > tolerance 的轴下标（升序）。规格 6.2：这些轴以经验 r 为准并记录。
    public static func flaggedAxes(joint: [Double], empirical: [Double], tolerance: Double = AgeParameters.Correlation.tolerance) -> [Int] {
        precondition(joint.count == empirical.count, "两组保留比长度必须一致")
        return joint.indices.filter { abs(joint[$0] - empirical[$0]) > tolerance }
    }

    /// 解 A x = y（部分主元高斯消元）。A 奇异是编程错误（相关矩阵必须正定）。
    static func solve(_ a: [[Double]], _ y: [Double]) -> [Double] {
        let n = y.count
        var m = a
        var rhs = y
        for column in 0..<n {
            var pivot = column
            for row in (column + 1)..<n where abs(m[row][column]) > abs(m[pivot][column]) {
                pivot = row
            }
            precondition(abs(m[pivot][column]) > 1e-12, "矩阵奇异，无法求逆")
            if pivot != column {
                m.swapAt(pivot, column)
                rhs.swapAt(pivot, column)
            }
            for row in (column + 1)..<n {
                let factor = m[row][column] / m[column][column]
                if factor == 0 { continue }
                for k in column..<n {
                    m[row][k] -= factor * m[column][k]
                }
                rhs[row] -= factor * rhs[column]
            }
        }
        var x = Array(repeating: 0.0, count: n)
        for row in stride(from: n - 1, through: 0, by: -1) {
            var sum = rhs[row]
            for k in (row + 1)..<n {
                sum -= m[row][k] * x[k]
            }
            x[row] = sum / m[row][row]
        }
        return x
    }
}
