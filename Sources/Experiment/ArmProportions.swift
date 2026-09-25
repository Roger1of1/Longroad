import Foundation

/// 一个因子按臂的比例（阶段 7 Task 8）：高水平（「多动」：走动 10 分钟 / 读段 25 分钟）与低水平各一个。
public struct ArmProportions: Sendable, Equatable, Codable {
    public let high: Proportion
    public let low: Proportion

    public init(high: Proportion, low: Proportion) {
        self.high = high
        self.low = low
    }

    /// 点估计之差 高 − 低；任一臂没有试次为 nil。
    public var difference: Double? {
        guard let high = high.rate, let low = low.rate else { return nil }
        return high - low
    }

    /// 差的任意时刻有效置信序列（与主效应同一个乘数 `ConfidenceSequence.multiplier`，n = 两臂试次之和），Bernoulli 方差按
    /// Agresti–Caffo 调整（每臂加 1 个成功、1 个失败：p̃ = (x + 1)/(n + 2)，SE = √[p̃ₕ(1 − p̃ₕ)/(nₕ + 2) + p̃ₗ(1 − p̃ₗ)/(nₗ + 2)]，
    /// 中心 p̃ₕ − p̃ₗ）——原始 Wald 在 p̂ = 0 或 1 时方差为 0，小样本会「确定地」挡住结论（裁定 R-P7-B4；Agresti & Caffo 2000）。
    /// 裁到 [−1, 1]；任一臂没有试次时整段 [−1, 1]（无信息，不挡）。
    public var differenceConfidenceSequence: ClosedRange<Double> {
        guard high.trials > 0, low.trials > 0 else { return -1...1 }
        let adjustedHigh = Double(high.successes + 1) / Double(high.trials + 2)
        let adjustedLow = Double(low.successes + 1) / Double(low.trials + 2)
        let variance = adjustedHigh * (1 - adjustedHigh) / Double(high.trials + 2)
            + adjustedLow * (1 - adjustedLow) / Double(low.trials + 2)
        let halfWidth = ConfidenceSequence.multiplier(n: high.trials + low.trials) * variance.squareRoot()
        let center = adjustedHigh - adjustedLow
        return max(-1, center - halfWidth)...min(1, center + halfWidth)
    }

    /// 有效性门的一半（裁定 R-P7-10）：置信序列不含 0 且点估计之差的绝对值超过容差 `ExperimentConstants.Prompt.attritionTolerance`。
    public var differs: Bool {
        guard let difference else { return false }
        return !differenceConfidenceSequence.contains(0) && abs(difference) > ExperimentConstants.Prompt.attritionTolerance
    }
}
