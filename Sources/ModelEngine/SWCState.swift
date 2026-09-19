import Foundation

/// HRV 决策带的持久状态(规格 5.5)。存进 `EngineSnapshot.swc`。
///
/// 三个字段要么全 nil(未建立),要么全非 nil(已建立)。`SWCBand.step` 只在建立或重算成功时整体写入,
/// 失败时一个都不动,所以不会出现半建立的状态。冷启动重置(`ResetKind.coldStart`)由 `EngineRunner` 用
/// `SWCState()` 覆盖。
public struct SWCState: Sendable, Equatable, Codable {
    /// SWC 半宽 = max(0.5 × SD, 0.06),ln 尺度。nil = 未建立。
    public var bandHalfWidth: Double?
    /// 带中心 = 基线窗有效 ln rMSSD 的均值。
    public var baselineMean: Double?
    /// 上次建立或重算的周期下标;下一次重算在 `t − lastRecomputeDay ≥ 28` 时。
    public var lastRecomputeDay: Int?

    public init(bandHalfWidth: Double? = nil, baselineMean: Double? = nil, lastRecomputeDay: Int? = nil) {
        self.bandHalfWidth = bandHalfWidth
        self.baselineMean = baselineMean
        self.lastRecomputeDay = lastRecomputeDay
    }
}
