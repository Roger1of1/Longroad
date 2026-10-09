import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import VitalsCore

extension InsightsService {

    // MARK: - 给医生 / 教练 / 自己的导出（阶段 7 Task 24）
    //
    // **只在用户主动导出时调用**（隐私政策承诺：没有任何自动导出——没有周任务、后台或结算路径调它们）；写出去的只有加密的文件
    //（`encryptedExport`，与加密备份同一个 `VitalsExport.encrypt`），明文的导出结构只在内存里交给调用方（详情页预览）。

    /// 导出结构（内存里，不落盘）；`days` 超过 400 天截到终点往前 400 天。读库失败为 nil。
    public func wellnessExport(audience: ExportAudience, days: ClosedRange<LocalDay>) async -> WellnessExport? {
        do {
            return WellnessExportBuilder.build(try await exportInputs(audience: audience, days: days))
        } catch {
            logger.error("导出读库失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 加密的导出文件（导出结构 + CSV，`WellnessExportFile`）：AES-GCM + PBKDF2，与加密备份同一个函数、同一种格式。`iterations` 只给测试
    /// 调小（生产用缺省的 60 万次）。空口令、读库失败照抛。
    public func encryptedExport(
        audience: ExportAudience, days: ClosedRange<LocalDay>, passphrase: String,
        iterations: UInt32 = VitalsExport.defaultIterations
    ) async throws -> Data {
        let inputs = try await exportInputs(audience: audience, days: days)
        let rows = WellnessExportBuilder.csvRows(inputs)
        let file = WellnessExportFile(
            export: WellnessExportBuilder.build(inputs),
            csv: ExportCSV.text(rows: rows, metrics: WellnessExportBuilder.csvMetrics(inputs))
        )
        return try await Self.seal(try file.envelope(), passphrase: passphrase, iterations: iterations)
    }

    /// PBKDF2 要几百毫秒，放到 actor 之外。
    @concurrent
    static func seal(_ envelope: ExportEnvelope, passphrase: String, iterations: UInt32) async throws -> Data {
        try VitalsExport.encrypt(envelope, passphrase: passphrase, iterations: iterations)
    }

    /// 导出的输入（读库）：序列（与 12 个月图同一口径）、长期层发现（每个指标在窗里最新的一条）、负荷信号提醒、「关闭身体年龄」。
    func exportInputs(audience: ExportAudience, days: ClosedRange<LocalDay>) async throws -> WellnessExportInputs {
        let span = LocalDay.days(from: days.lowerBound, to: days.upperBound) + 1
        let window = span > Self.maximumSeriesDays ? days.upperBound.adding(days: -(Self.maximumSeriesDays - 1))...days.upperBound : days
        let series = try await seriesInputs(days: window)
        let offset = latestOffset(series)
        let calendar = Calendar.deterministic(offset: offset)
        let findings = LatestFindings.reduce(
            try await store.events(kind: EngineService.findingEventKind), decoder: JSONDecoder()
        )
        var latestTrend: [MetricID: TrendStatement] = [:]
        for entry in findings {
            guard let finding = entry.event.longTerm, let start = entry.event.cycleStart,
                  window.contains(LocalDay(date: start.addingTimeInterval(-12 * 3_600), calendar: calendar)),
                  let trend = TrendStatement.longTerm(finding) else { continue }
            latestTrend[trend.metric] = trend
        }
        let alerts = try await NotificationCoordinator.sentRecords(store: store)
            .filter { $0.kind == .acuteInitial || $0.kind == .acuteEscalation }
            .map { LocalDay(date: $0.deliverAt, calendar: calendar) }
        return WellnessExportInputs(
            generatedAt: now(), days: window, audience: audience, series: series,
            trends: MetricID.allCases.compactMap { latestTrend[$0] }, loadAlertDays: alerts,
            bodyAgeOptedOut: AppPreferences.load(from: preferences).bodyAgeOptOut
        )
    }

    /// 当地日的时区偏移：序列里最近一夜的周期偏移（没有为 0；只影响发现与提醒落在哪一天）。
    private func latestOffset(_ series: SeriesInputs) -> TimeInterval {
        series.nights.last?.row.timezoneOffset ?? 0
    }
}
