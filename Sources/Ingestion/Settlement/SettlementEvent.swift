import Foundation

/// `kind == "settlement"` 的 detail：一次结算的触发源与结果（`SettlementCoordinator` 在写结算的路径上各落一条）。
///
/// 编码与编排器其它事件同一约定：共享的 `.sortedKeys` 编码器，同一事件在任何进程里都是同一串字节
/// （导入去重按整行字节比，阶段 2 起这里曾用 `JSONSerialization` 编无序字典，键序随进程的哈希种子变）。
public struct SettlementEvent: Sendable, Equatable, Codable {
    /// `SettlementTrigger.rawValue`。
    public let trigger: String
    /// "settled" / "provisional" / "corrected"；首次启动回填之后的重结算是 "rebuilt"（触发源 "backfill"）；来源事后重算、微生命差
    /// 不到 0.5 的是 "rescored"（规格 6.6，`SettlementCoordinator.correctionOutcome`）。
    public let outcome: String

    public init(trigger: String, outcome: String) {
        self.trigger = trigger
        self.outcome = outcome
    }
}
