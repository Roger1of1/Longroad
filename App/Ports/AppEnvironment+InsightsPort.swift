import AppCore
import AppPresentation
import Foundation
import Insights
import os
import VitalsCore

/// 数据产品的读口（2026-10-08）：组合根遵守 `InsightsPort`，转给此刻这一代的 `InsightsService`（`insightsSlot`；档案缺失时没有，
/// 各读口为 nil / 空）。详情层的视图随 UI 讨论再做，读口先接上。
extension AppEnvironment: InsightsPort {

    /// 此刻还没有数据产品的服务（档案缺失）。
    struct InsightsUnavailable: Error {}

    func report(for cycleID: CycleID) async -> DailyReport? {
        await insightsSlot.current?.report(for: cycleID)
    }

    func reports(days: ClosedRange<LocalDay>) async -> [DailyReport] {
        await insightsSlot.current?.reports(days: days) ?? []
    }

    func series(_ metric: MetricID, days: ClosedRange<LocalDay>) async -> MetricSeries? {
        await insightsSlot.current?.series(metric, days: days)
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

    func wellnessExport(audience: ExportAudience, days: ClosedRange<LocalDay>) async -> WellnessExport? {
        await insightsSlot.current?.wellnessExport(audience: audience, days: days)
    }

    /// 加密的导出文件写进临时目录（与加密备份同一前后缀：删除全部数据时一并删掉），返回位置交给分享面板。
    func exportWellness(audience: ExportAudience, days: ClosedRange<LocalDay>, passphrase: String) async throws -> URL {
        guard let insights = insightsSlot.current else { throw InsightsUnavailable() }
        let data = try await insights.encryptedExport(audience: audience, days: days, passphrase: passphrase)
        let stamp = now().formatted(.iso8601.year().month().day().dateSeparator(.omitted))
        let name = AppCoreConstants.DataRights.exportFilePrefix + "Wellness-" + audience.rawValue + "-" + stamp + "."
            + AppCoreConstants.DataRights.exportFileExtension
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}
