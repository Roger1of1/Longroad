import Foundation

/// AR(1) 模拟校准的结果（规格 7.1 确认层，Task 10）。
/// 进 `EngineSnapshot.calibration` 持久化，因此 Codable；编解码往返后 `==` 成立。
public struct ARCalibrationResult: Sendable, Equatable, Codable {
    /// 校准实际使用的 AR(1) 系数，已裁到 ±`EngineParameters.Calibration.phiBound`；非有限输入按 0（iid）处理。
    public let phi: Double
    /// 校准得到的单边 CUSUM 决策阈 h（未乘 R0 倍数）。Task 14 写进 `CUSUMState.threshold`。
    public let threshold: Double
    /// 在 `threshold` 下、同一批模拟路径上得到的平均运行长度（天）。与目标的差只剩阶梯量化。
    public let achievedARL0: Double
    /// 实际模拟的路径条数（调用方传 0 或负数时为 1）。
    public let simulations: Int
    /// 模拟用的边际 SD（阶段 7 Task 10，`AcuteTuning.Calibration.empiricalVarianceAR1`）；nil = 1（单位方差，2.11.0 的口径）。
    /// 可选字段：nil 时合成编码不写键，单位方差的结果与改动前的 JSON 同形。
    public let marginalSD: Double?
    /// 块自助法校准时重采的残差个数（阶段 7 Task 10，`AcuteTuning.Calibration.blockBootstrap`）；nil = AR(1) 模拟。
    /// 此时 `phi` 只作记录（该次校准的 φ 估计），不进模拟。可选字段，同上。
    public let bootstrapResidualCount: Int?

    /// 自动 memberwise init 是 internal 的；`Ingestion` 包的测试（Task 17）要跨包构造替身快照，所以公开。
    public init(
        phi: Double, threshold: Double, achievedARL0: Double, simulations: Int, marginalSD: Double? = nil,
        bootstrapResidualCount: Int? = nil
    ) {
        self.phi = phi
        self.threshold = threshold
        self.achievedARL0 = achievedARL0
        self.simulations = simulations
        self.marginalSD = marginalSD
        self.bootstrapResidualCount = bootstrapResidualCount
    }
}
