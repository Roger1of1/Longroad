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

    /// 自动 memberwise init 是 internal 的；`Ingestion` 包的测试（Task 17）要跨包构造替身快照，所以公开。
    public init(phi: Double, threshold: Double, achievedARL0: Double, simulations: Int) {
        self.phi = phi
        self.threshold = threshold
        self.achievedARL0 = achievedARL0
        self.simulations = simulations
    }
}
