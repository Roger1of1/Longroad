import Foundation

/// `WellnessExportBuilder` 的中立输入（阶段 7 Task 24）：AppCore 在用户**主动**导出时读库给齐（没有任何自动导出，隐私政策承诺）。
///
/// - `series`：图表序列的输入，覆盖 `days`（与 12 个月图同一口径：月度汇总、覆盖率与 CSV 都从这里来，不另测、不填补）。
/// - `trends`：长期层（与满 52 周后的同比，T17）的发现，每个指标最新的一条（`TrendStatement.longTerm`）。
/// - `loadAlertDays`：窗内送出的负荷信号提醒（急性推送）各一个日。
/// - `bodyAgeOptedOut`：`AppPreferences.bodyAgeOptOut`（R-P7-A11）。
public struct WellnessExportInputs: Sendable, Equatable {
    public let generatedAt: Date
    public let days: ClosedRange<LocalDay>
    public let audience: ExportAudience
    public let series: SeriesInputs
    public let trends: [TrendStatement]
    public let loadAlertDays: [LocalDay]
    public let bodyAgeOptedOut: Bool

    public init(
        generatedAt: Date, days: ClosedRange<LocalDay>, audience: ExportAudience, series: SeriesInputs, trends: [TrendStatement] = [],
        loadAlertDays: [LocalDay] = [], bodyAgeOptedOut: Bool = false
    ) {
        self.generatedAt = generatedAt
        self.days = days
        self.audience = audience
        self.series = series
        self.trends = trends
        self.loadAlertDays = loadAlertDays
        self.bodyAgeOptedOut = bodyAgeOptedOut
    }
}
