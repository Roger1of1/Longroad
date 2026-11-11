import AppCore
import AppPresentation
import Foundation
import Ingestion
import Insights
import os
import VitalsCore

/// 数据产品的读口（2026-10-08）：组合根遵守 `InsightsPort`，转给此刻这一代的 `InsightsService`（`insightsSlot`；档案缺失时没有，
/// 各读口为 nil / 空）。详情层的视图随 UI 讨论再做，读口先接上。
/// DEBUG 的 UI 测试首页场景装了样例来源（`uiTestReadouts`，D-UI-10 第 22 条）时，报告、序列与身体年龄周更由它答（Release 里没有这一支）。
extension AppEnvironment: InsightsPort {

    /// 此刻还没有数据产品的服务（档案缺失）。
    struct InsightsUnavailable: Error {}

    func report(for cycleID: CycleID) async -> DailyReport? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.report(for: cycleID, bodyAgeOptOut: preferences.bodyAgeOptOut)
        }
        #endif
        return await insightsSlot.current?.report(for: cycleID)
    }

    func reports(days: ClosedRange<LocalDay>) async -> [DailyReport] {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.reports(days: days, bodyAgeOptOut: preferences.bodyAgeOptOut)
        }
        #endif
        return await insightsSlot.current?.reports(days: days) ?? []
    }

    func series(_ metric: MetricID, days: ClosedRange<LocalDay>) async -> MetricSeries? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.series(metric, days: days)
        }
        #endif
        return await insightsSlot.current?.series(metric, days: days)
    }

    func weeklyDigest(weekIndex: Int) async -> WeeklyDigest? {
        await insightsSlot.current?.weeklyDigest(weekIndex: weekIndex)
    }

    func behaviorAssociations(weekIndex: Int) async -> BehaviorAssociationRun? {
        await insightsSlot.current?.behaviorAssociations(weekIndex: weekIndex)
    }

    func feelAgreement() async -> FeelAgreementReport? {
        do {
            return try await FeelAgreementJob.latest(store: store)
        } catch {
            logger.error("读一致率报告失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 最新一次身体年龄周更（例外 E4）：读 `ageWeekly` 事件（`AgeService.persistWeekly` 用标准 `JSONEncoder` 写），取周序号最大的、
    /// 同周取最后记下的；解不开的一行跳过。关闭身体年龄时不读（与报告的 `presented` 同一偏好，读组合根此刻的偏好）。
    func latestAgeWeekly() async -> AgeWeeklyEvent? {
        guard !preferences.bodyAgeOptOut else { return nil }
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.ageWeekly
        }
        #endif
        do {
            let decoder = JSONDecoder()
            var latest: (event: AgeWeeklyEvent, recordedAt: Date)?
            for entry in try await store.events(kind: AgeService.weeklyEventKind) {
                guard let event = try? decoder.decode(AgeWeeklyEvent.self, from: entry.detail) else { continue }
                if let current = latest, (current.event.weekIndex, current.recordedAt) > (event.weekIndex, entry.recordedAt) { continue }
                latest = (event, entry.recordedAt)
            }
            return latest?.event
        } catch {
            logger.error("读身体年龄周更失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// The figure's daily-age records (phase 2): the store's `figureAgeShadow` events, one per cycle (`FigureAgeShadowLog.records`).
    /// `backfilling` (the "Today's age" page): first the last seven settled cycles that have none get one, once
    /// (`FigureAgeShadowLog.backfill`). Body age off: none (the port's own guard, as for the weekly age). A failed read: none.
    func figureAgeRecords(backfilling: Bool) async -> [FigureAgeShadow] {
        guard !preferences.bodyAgeOptOut else { return [] }
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.figureAgeRecords
        }
        #endif
        if backfilling {
            await FigureAgeShadowLog.backfill(before: AppClock.now(), store: store)
        }
        do {
            return try await FigureAgeShadowLog.records(store: store)
        } catch {
            logger.error("Reading the figure's age records failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func wellnessExport(audience: ExportAudience, days: ClosedRange<LocalDay>) async -> WellnessExport? {
        await insightsSlot.current?.wellnessExport(audience: audience, days: days)
    }

    /// 加密的导出文件写进 `exportDirectory`（与加密备份同一前后缀：删除全部数据时一并删掉），返回位置交给分享面板。
    func exportWellness(audience: ExportAudience, days: ClosedRange<LocalDay>, passphrase: String) async throws -> URL {
        guard let insights = insightsSlot.current else { throw InsightsUnavailable() }
        let data = try await insights.encryptedExport(audience: audience, days: days, passphrase: passphrase)
        return try writeExportFile(data, nameInfix: "Wellness-" + audience.rawValue + "-")
    }
}
