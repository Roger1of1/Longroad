import Foundation

/// 一天送进 DLM 的观测。
public struct DLMObservation: Sendable, Equatable {
    /// 观测值；nil = 缺失（规格 4.4 不插值）。
    public let value: Double?
    /// 回归量，长度必须等于回归块的 count；没有回归块时传空数组。
    public let regressors: [Double]
    /// 工作日 1 / 非工作日 0；没有指示块时无效。
    public let indicator: Double
    /// 月经周期相位（弧度）。阶段 2 只透传不使用：Fourier 块的相位由 G 的旋转承担（等价于 dayIndex 相位占位），
    /// 调用方传 nil 即可。阶段 3 接真实锚点时改为回归形式的 F（见 `StateBlock.fourier` 注释与 Task 3 报告）。
    public let phase: Double?
    /// 观测噪声方差倍数（规格 5.6/5.7：慢波不足 ×4、校准中 ×4，可叠加为 ×16），默认 1。
    public let noiseMultiplier: Double

    /// R-3-5 采纳的公开初始化器，后四个参数有默认值。
    public init(value: Double?,
                regressors: [Double] = [],
                indicator: Double = 0,
                phase: Double? = nil,
                noiseMultiplier: Double = 1) {
        self.value = value
        self.regressors = regressors
        self.indicator = indicator
        self.phase = phase
        self.noiseMultiplier = noiseMultiplier
    }
}
