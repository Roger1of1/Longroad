import Foundation

/// 任意时刻有效的置信序列乘数（规格 9.3「anytime-valid 置信序列，α = 0.05，任意时刻可看、可停」；阶段 4 计划 Task 9）。
///
/// Robbins 正态混合边界的渐近形式（Waudby-Smith, Arbour, Sinha, Kennedy & Ramdas,「Time-uniform central limit theory and
/// asymptotic confidence sequences」, 第 2 节）：均值的半宽 σ̂·√[2(nρ²+1)/(n²ρ²) · ln(√(nρ²+1)/α)]。
/// 换成「标准误 σ̂/√n 的倍数」即
///
///     m(n) = √[(1 + 1/(nρ²)) · (2 ln(1/α) + ln(1 + nρ²))]，
///     ρ² = [2 ln(1/α) + ln(2 ln(1/α) + 1)] / n*
///
/// ρ 按 Howard 等（2021）把边界调到 n* 附近最紧；n* = 60（显示门槛）。回归里的用法：系数 j 的半宽 = √V_jj · m(n_j)，
/// n_j = 该处理列非 0 的行数。黄金值 m(60) = 3.035、m(150) = 3.080、m(365) = 3.177（固定 n 为 1.96）；
/// 与 Python 按原式的独立实现相对 1e-12 对拍（`tools/experiment_analysis_reference.py`）。
///
/// 代价（写进方法页，Task 10）：80% 功效可检出 (m(n) + 0.84)·2σ/√n——n = 60 约 1.0 SD、150 约 0.64 SD、365 约 0.42 SD，
/// 约为规格 9.3 固定样本量数字（0.7 / 0.5 / 0.3 SD）的 1.5 倍。
public enum ConfidenceSequence {
    /// 乘数 m(n)。`n ≥ 1`、`targetN ≥ 1`、`0 < alpha < 1`（违反是调用方编程错误）；结果恒有限且 > √(2 ln(1/α))。
    public static func multiplier(
        n: Int,
        alpha: Double = ExperimentConstants.Analysis.alpha,
        targetN: Int = ExperimentConstants.Analysis.confidenceSequenceTargetN
    ) -> Double {
        precondition(n >= 1 && targetN >= 1, "置信序列的 n 与 n* 必须 ≥ 1")
        precondition(alpha > 0 && alpha < 1, "α 必须在 (0, 1)")
        let twoLogInverseAlpha = 2 * log(1 / alpha)
        let rhoSquared = (twoLogInverseAlpha + log(twoLogInverseAlpha + 1)) / Double(targetN)
        let x = Double(n) * rhoSquared
        return ((1 + 1 / x) * (twoLogInverseAlpha + log1p(x))).squareRoot()
    }
}
