import Foundation

/// 数据产品包（阶段 7 Task 3，裁定 R-P7-2）：纯值、确定性、可编码的数据产品——每天一份 `DailyReport`（画面与详情的唯一来源，R-P7-3）、
/// 准备度解释、「有点不对劲」三级、感觉打卡、周报 v2 与导出、行为关联、统一样式契约的图表序列。
///
/// 约束（计划 Global Constraints）：依赖只有 {Foundation, VitalsCore, ModelEngine, AgeEngine}；不 import SwiftData / HealthKit / os / SwiftUI；
/// 不读时钟、不用 `Calendar.current` / `TimeZone.current`、不用系统随机源与 `Hasher`、不开 `Task`（`InsightsSourceGuardTests` 扫源码钉住）。
/// 类型里只放枚举、数与键，**不存文字**：句子由 `ReportRenderer` 按 `CopyLanguage` 从 `LocalizedCopy` 目录渲染。
/// 数字只在详情层（这里的类型）；场景快照与组件只取其中的类别字段（显示档、haze、身体年龄的呈现类别）。
public enum Insights {
    /// 包版本（`EngineVersions.insights`）。改任何数据产品的数值或判定升 minor。
    /// 1.1.0（2026-09-26，阶段 7 Task 21 第二次口径，裁定 R-P7-E46）：「有点不对劲」的 possible 进生产（`OffSignalSettings.production`：
    /// θ 2.75 · 任意通道 · 门不算），显示档在 possible 的日子由 Go 收成 Steady；同一版的 T38 第二部分让只有 SDNN 的表的 HRV 标 `.sdnn`。
    /// 1.2.0（2026-10-02，车道 I T35，裁定 R-P7-I25）：只戴 Apple Watch 的夜 RMSSD 样本 < 3 时 HRV 质量记 reduced（置信随之降一档）；WHOOP 不变。
    /// 1.3.0 (2026-10-29, Roger's decision following the readiness audit): on a scored, non-TRAVEL night whose band position alone
    /// is unavailable, the acute layer's yellow or confirmed red, or a likely "something's off", shows Recover instead of no
    /// tier (dashed Steady): the haze gives up the band reason, `ReadinessSummary.bandUnavailable` keeps it, confidence low
    /// (`DailyReportBuilder.bandUnavailableTier`; display only, `StatusItem` and the engines unchanged). Same bump: clock-minute
    /// wrapping returns 0, not 1440, for a tiny negative remainder (`BandCalculator.wrap`: the bedtime 7-night line, series
    /// means and the export median).
    /// The figure's daily age (`DailyFigureAge`, 10 November 2026) carries its own rules version (`DailyFigureAge.version`),
    /// recorded in each `FigureAgeShadow`: while no `DailyReport` or other data product reads it, a change to it bumps that version
    /// only, so no stored report is rebuilt for it.
    /// Exception (2026-10-23, LP5 audit G7): values computed on read for the charts only, and never stored, exported or part of
    /// `DailyReport` (`SeriesPoint.rolling7`), do not bump the version; a bump would rebuild every stored report with an
    /// `engineUpgraded` revision (`ReportStickiness.versionsDiffer`). Under this exception G7 stopped the 7-night line at the
    /// latest hardware change and kept one HRV measure (`MetricSeriesBuilder.rollingValue`) without a bump. The lanes integration
    /// (23 October 2026) checked that only the charts read `rolling7` (the wellness export and the weekly digest read point
    /// values) and kept the exception. If Roger rejects it, name G7 in a version entry: in 1.3.0 while that is not yet in
    /// `main` (its one-time `engineUpgraded` revisions then cover G7 too), otherwise in the next bump.
    /// 1.4.0 (2026-11-09, engines review E1, approved by Roger on 9 November 2026): the rows Insights rebuilds the engine's windows
    /// from carry each night's labels as the engine's later days read them (`DailyEngineOutput.persistentLabels(relabel:)`,
    /// `Ingestion.InsightsNightRows`), no longer the outputs' own-day labels. An R1 night (a one-night outside factor such as
    /// alcohol) that the next night does not confirm, because that night had no data or its RHR was still high, is back in the
    /// windows from the next day on, as in the engine: the SWC band (the explanation's 7-night HRV range and the HRV chart's band)
    /// for the 28 nights after it, the respiratory-rate, sleeping-RHR and skin-temperature typical ranges for nights 7–21 after it,
    /// the 60-night skin trend, the week's valid-night count (confidence) for the 6 nights after it, the charts' marks and the
    /// series summaries. Its provisional label still counts where the engine counts it on its own day: that day's band step,
    /// week count and 7-night line. A confirmed R1 night and every other night are unchanged.
    public static let version = "1.4.0"
}
