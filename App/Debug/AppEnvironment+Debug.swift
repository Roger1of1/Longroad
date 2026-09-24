#if DEBUG
import AppCore
import Foundation
import Ingestion
import SceneEngine
import Storage
import VitalsCore

/// 调试页的读与手动触发（仅 DEBUG 构建）。只读库与服务的公开入口，不改任何状态——手动触发走与前台触发 2 同一个结算入口。
extension AppEnvironment {

    /// 周期模型核对取最近几天的 cycle / sleep（`limit=2` 那一页加上回看窗足够覆盖）。
    private static let debugLookback: TimeInterval = 4 * 86_400

    func debugReport() async -> DebugReport {
        let at = now()
        let zone = calendar.timeZone
        await refreshWhoopState()
        var failure: String?
        var settlementRows: [DebugRow] = []
        var sceneRows: [DebugRow] = []
        var cycleRows: [DebugRow] = []
        var eventRows: [DebugEventRow] = []
        do {
            if let settlement = try await store.latestSettlement() {
                settlementRows = DebugDigest.settlementRows(settlement, timeZone: zone)
            }
            if let row = try await store.latestSceneSnapshot() {
                sceneRows = DebugDigest.sceneRows(try SceneSnapshotCodec.decode(row.payload), timeZone: zone)
            }
            let cycles = try await store.cycles(from: at.addingTimeInterval(-Self.debugLookback), to: at.addingTimeInterval(86_400))
            let sleeps = try await store.sleeps(from: at.addingTimeInterval(-Self.debugLookback), to: at.addingTimeInterval(86_400))
            let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
            cycleRows = CycleModelCheck.rows(cycles: cycles, sleeps: sleeps, recoveries: recoveries, timeZone: zone)
            eventRows = DebugDigest.eventRows(try await store.recentEvents(limit: AppCoreConstants.Debug.recentEventCount))
        } catch {
            failure = String(describing: error)
        }
        let backfillRow = DebugDigest.backfillRow(await backfill.progress(), timeZone: zone)
        let counts = await reloadBudget.countsToday()
        let reloadRows = ReloadBudget.Reason.allCases.map { reason in
            DebugRow(label: reason.rawValue, value: String(counts[reason] ?? 0))
        } + [DebugRow(label: "合计", value: String(counts.values.reduce(0, +)))]
        return DebugReport(
            generatedAt: at, whoopState: whoopState, backfill: backfillRow, settlement: settlementRows, scene: sceneRows,
            cycleModel: cycleRows, reloads: reloadRows, events: eventRows, failure: failure
        )
    }

    /// 手动接着回填一次（与触发 2 之后的那一次同一路径：完成且历史变了就按 `.backfill` 重结算并刷新场景）；返回一句结果。
    func runManualBackfill() async -> String {
        await continueBackfill()
        return "回填：" + DebugDigest.backfillRow(await backfill.progress(), timeZone: calendar.timeZone).value
    }

    /// 手动结算一次（触发源记 `foreground`，与打开 app 同一路径）并刷新场景；返回一句结果。
    /// 编排器的并发合并照常生效：此刻若已有结算在飞，这次等它的结果。
    func runManualSettlement() async -> String {
        guard let coordinator else {
            return "引擎未就绪（档案缺失或 HealthKit 未就绪），没有结算"
        }
        let result = await coordinator.settle(trigger: .foreground)
        do {
            switch result {
            case .settled, .provisional, .corrected, .needsReauthorization:
                try await scene.refreshAfterSettlement()
            case .alreadySettled, .pending, .noData, .rateLimited:
                try await scene.refreshPosition(reason: .postureOrPosition)
            }
            return "结算：\(String(describing: result))；场景已刷新"
        } catch {
            return "结算：\(String(describing: result))；场景刷新失败：\(String(describing: error))"
        }
    }
}
#endif
