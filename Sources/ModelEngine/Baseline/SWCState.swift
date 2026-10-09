import Foundation

/// HRV 决策带的持久状态(规格 5.5)。存进 `EngineSnapshot.swc`。
///
/// 带的三个字段要么全 nil(未建立),要么全非 nil(已建立)。`SWCBand.step` 只在建立或重算成功时整体写入,
/// 失败时一个都不动,所以不会出现半建立的状态。冷启动重置(`ResetKind.coldStart`)与硬件更换由 `EngineSnapshot` 用
/// `SWCState()` 覆盖——持续带位置随之回到初值(带内、没有候选)。
///
/// 持续带位置(阶段 7 Task 16,ModelEngine 2.13.0,裁定 R-P7-26):坡度档滞回的记忆(`SustainedBandState`),只在可评估日推进。
/// 2.12.0 的 JSON 没有 `sustained` 键,解出初值(引擎版本一变 `EngineService` 即全量重放,缺省值只为「解得开」)。
public struct SWCState: Sendable, Equatable, Codable {
    /// SWC 半宽 = max(0.5 × SD, 0.06),ln 尺度。nil = 未建立。
    public var bandHalfWidth: Double?
    /// 带中心 = 基线窗有效 ln rMSSD 的均值。
    public var baselineMean: Double?
    /// 上次建立或重算成功的周期下标。R-F1 起建立之后每天都重算,它就是最近一个重算成功(窗内合格夜 ≥ 14)的日子;只作诊断,不再决定何时重算。
    public var lastRecomputeDay: Int?
    /// 持续带位置(坡度档滞回,阶段 7 Task 16)。
    public var sustained: SustainedBandState

    public init(
        bandHalfWidth: Double? = nil, baselineMean: Double? = nil, lastRecomputeDay: Int? = nil,
        sustained: SustainedBandState = .initial
    ) {
        self.bandHalfWidth = bandHalfWidth
        self.baselineMean = baselineMean
        self.lastRecomputeDay = lastRecomputeDay
        self.sustained = sustained
    }
}

// MARK: - Codable

/// 编码走合成实现;解码手写,只为 2.13.0 新增的 `sustained` 用 `decodeIfPresent`(缺键 → 初值)。
extension SWCState {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bandHalfWidth = try container.decodeIfPresent(Double.self, forKey: .bandHalfWidth)
        baselineMean = try container.decodeIfPresent(Double.self, forKey: .baselineMean)
        lastRecomputeDay = try container.decodeIfPresent(Int.self, forKey: .lastRecomputeDay)
        sustained = try container.decodeIfPresent(SustainedBandState.self, forKey: .sustained) ?? .initial
    }
}
