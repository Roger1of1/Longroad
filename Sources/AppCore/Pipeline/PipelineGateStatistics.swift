import Foundation

/// 代际闸（`PipelineGate`）的交接计数（阶段 5 C 线，诊断包）。进程内、自启动起算：档案一变就换一代，交接只在那一刻发生。
public struct PipelineGateStatistics: Sendable, Equatable {
    /// 签发过的代数（每重建一次触发中枢一代）。
    public var generationsIssued: UInt64 = 0
    /// 新一代进入时要等旧一代交还的次数。
    public var handoverWaits = 0
    /// 等到 `handoverTimeout` 仍没交还、不再等的次数。
    public var handoverTimeouts = 0
    /// 已被新一代取代、入口不跑的次数。
    public var supersededEntries = 0

    public init() {}
}
