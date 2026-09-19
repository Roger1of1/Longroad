import Foundation
import Ingestion

/// `TriggerHub` 看到的结算入口：生产是 `SettlementCoordinator`（Task 11，并发合并后的 `settle`），测试注入慢 / 假编排器
///（简报「BG 任务超时 20 秒返回 false — 慢假编排器」）。
public protocol SettlementPerforming: Sendable {
    func settle(trigger: SettlementTrigger) async -> SettlementResult
}

extension SettlementCoordinator: SettlementPerforming {}
