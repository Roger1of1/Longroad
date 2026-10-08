import Foundation
import Ingestion

/// `TriggerHub` 看到的结算入口：生产是 `SettlementCoordinator`（Task 11，并发合并后的 `settle`），测试注入慢 / 假编排器
///（简报「BG 任务超时 20 秒返回 false — 慢假编排器」）。
public protocol SettlementPerforming: Sendable {
    func settle(trigger: SettlementTrigger) async -> SettlementResult
    /// 不结算，只让引擎推进到最新一行结算的周期（用户改了「身体不适」标签之后，`TriggerHub.userStateTagsChanged()`）。
    func rerunEngineForLatestSettlement() async
}

/// 只实现 `settle` 的替身：不跑引擎。
public extension SettlementPerforming {
    func rerunEngineForLatestSettlement() async {}
}

extension SettlementCoordinator: SettlementPerforming {}
