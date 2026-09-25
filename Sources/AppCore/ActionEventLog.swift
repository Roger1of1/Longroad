import ActionEngine
import Foundation
import os
import Storage
import VitalsCore

/// 动作事件的读法（阶段 4b Task 16 规则 A），`ActionService` 与 `ActionLineReader` 共用：事件只追加，同一周期多条决定时**最后一条为准**
///（安全降级、替代上不了屏的决定时追加的替代决定）；采纳按周期号（日动作）或周序号（W）认，每条决定至多一条；校准按首个打分日认。
/// detail 一律 `CanonicalJSON`，解不开的跳过并记日志。
///
/// 带 `in:` 的几个是纯函数，给 `VitalsStore.appendEvent(…decide:)` 在库的 actor 里查重用（收口闸：跨实例原子追加）。
enum ActionEventLog {

    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "action")

    /// 记录时刻在 `[from, ∞)` 的决定，按周期号取最后一条（事件按记录时刻升序，后到的覆盖先到的）。
    static func effectiveDecisions(store: VitalsStore, since from: Date) async throws -> [String: DailyActionDecision] {
        var decisions: [String: DailyActionDecision] = [:]
        for event in try await store.events(kind: AppCoreConstants.Action.decisionEventKind, from: from, to: .distantFuture) {
            if let decision = decodeDecision(event) {
                decisions[decision.cycleID] = decision
            }
        }
        return decisions
    }

    /// 同一周期的决定事件（按记录时刻升序）里最后一条解得开的，即该周期此刻的有效决定；没有为 nil。与 `effectiveDecisions` 同一口径。
    static func lastDecision(in events: [EventLogSnapshot]) -> DailyActionDecision? {
        for event in events.reversed() {
            if let decision = decodeDecision(event) { return decision }
        }
        return nil
    }

    /// 全部采纳事件（一年至多几百条、每条几百字节，整表读）。按记录时刻升序。
    static func adoptions(store: VitalsStore) async throws -> [ActionAdoption] {
        try await store.events(kind: AppCoreConstants.Action.adoptionEventKind).compactMap(decodeAdoption)
    }

    /// `adoption` 所判的那条决定已有采纳：日动作按周期号、W 按周序号（每条决定至多一条）。
    static func alreadyJudged(_ adoption: ActionAdoption, in events: [EventLogSnapshot]) -> Bool {
        let judged = events.compactMap(decodeAdoption)
        if let cycleID = adoption.cycleID { return judged.contains { $0.cycleID == cycleID } }
        if let week = adoption.weekIndex { return judged.contains { $0.weekIndex == week } }
        return false
    }

    /// 校准事件里依据首个打分日 `first`、且作数（`TriggerCalibrationRun.isBinding`）的那一条（最早落的；同一首个打分日只校准一次）；
    /// 没有为 nil。R-A25 之前的口径在回填窗上空跑出的那条（两个触发都 `insufficientData`）不作数：不照它恢复，按新口径再落一条。
    static func calibrationRun(firstScoredDayIndex first: Int, in events: [EventLogSnapshot]) -> TriggerCalibrationRun? {
        for event in events {
            do {
                let run = try CanonicalJSON.decode(TriggerCalibrationRun.self, from: event.detail)
                if run.firstScoredDayIndex == first, run.isBinding { return run }
            } catch {
                logger.error("actionTriggerCalibration 事件解不开，跳过（周期 \(event.cycleID, privacy: .private(mask: .hash))）：\(String(describing: error), privacy: .public)")
            }
        }
        return nil
    }

    // MARK: - 私有

    private static func decodeDecision(_ event: EventLogSnapshot) -> DailyActionDecision? {
        do {
            return try CanonicalJSON.decode(DailyActionDecision.self, from: event.detail)
        } catch {
            logger.error("actionDecision 事件解不开，跳过（周期 \(event.cycleID, privacy: .private(mask: .hash))）：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private static func decodeAdoption(_ event: EventLogSnapshot) -> ActionAdoption? {
        do {
            return try CanonicalJSON.decode(ActionAdoption.self, from: event.detail)
        } catch {
            logger.error("actionAdoption 事件解不开，跳过（周期 \(event.cycleID, privacy: .private(mask: .hash))）：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
