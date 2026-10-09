import Foundation

/// 引擎在一夜从周期模型读到的全部东西（阶段 7 Task 12，裁定 R-P7-21）：相位（决定 LUTEAL 标签与偏移扣不扣）与回归 Fourier 的角度。
/// 两个 `CycleModel` 在某一夜的 `nightState` 相等，引擎在这一夜的周期输入就相等；`EngineService` 找最早受影响夜时逐夜比它。
public struct CycleNightState: Sendable, Hashable {
    public let phase: MenstrualPhase
    /// nil = 该夜 Fourier 块不贡献（未知与门控）。
    public let angle: Double?

    public init(phase: MenstrualPhase, angle: Double?) {
        self.phase = phase
        self.angle = angle
    }
}
