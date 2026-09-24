import ActionEngine
import Foundation
import os
import Storage
import VitalsCore

/// 动作事件的读法（阶段 4b Task 16 规则 A），`ActionService` 与 `ActionLineReader` 共用：事件只追加，同一周期多条决定时**最后一条为准**
///（安全降级追加的替代决定）；采纳按周期号（日动作）或周序号（W）认，每条决定至多一条。detail 一律 `CanonicalJSON`，解不开的跳过并记日志。
enum ActionEventLog {

    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "action")

    /// 记录时刻在 `[from, ∞)` 的决定，按周期号取最后一条（事件按记录时刻升序，后到的覆盖先到的）。
    static func effectiveDecisions(store: VitalsStore, since from: Date) async throws -> [String: DailyActionDecision] {
        var decisions: [String: DailyActionDecision] = [:]
        for event in try await store.events(kind: AppCoreConstants.Action.decisionEventKind, from: from, to: .distantFuture) {
            do {
                let decision = try CanonicalJSON.decode(DailyActionDecision.self, from: event.detail)
                decisions[decision.cycleID] = decision
            } catch {
                logger.error("actionDecision 事件解不开，跳过（周期 \(event.cycleID, privacy: .public)）：\(String(describing: error), privacy: .public)")
            }
        }
        return decisions
    }

    /// 全部采纳事件（一年至多几百条、每条几百字节，整表读）。按记录时刻升序。
    static func adoptions(store: VitalsStore) async throws -> [ActionAdoption] {
        try await store.events(kind: AppCoreConstants.Action.adoptionEventKind).compactMap { event in
            do {
                return try CanonicalJSON.decode(ActionAdoption.self, from: event.detail)
            } catch {
                logger.error("actionAdoption 事件解不开，跳过（周期 \(event.cycleID, privacy: .public)）：\(String(describing: error), privacy: .public)")
                return nil
            }
        }
    }
}
