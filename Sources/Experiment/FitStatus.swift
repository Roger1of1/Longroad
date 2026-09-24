import Foundation

/// 一次回归拟合的显式状态（阶段 4 计划 Task 9「奇异 / 样本不足时返回显式状态，不许 NaN 外泄」）。
///
/// 线性相关的列（含零方差列）按固定列序丢弃并记入 `OutcomeAnalysis.droppedColumns`，不算奇异；
/// 丢弃之后仍出问题的才落到下面两种非 `fitted` 状态，此时不出任何估计。
public enum FitStatus: String, Sendable, Codable {
    /// 拟合成功，保留列的系数与协方差都有限。
    case fitted
    /// 行数 ≤ 保留列数：没有残差自由度，小样本校正 n / (n − q) 无定义。
    case insufficientData
    /// 数值失败：系数或夹心出现非有限值（丢弃相关列后本不该发生，留作防线）。
    case singular
}
