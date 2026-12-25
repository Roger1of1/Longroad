import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// `InsightsService` 在库之外要读的量（阶段 7 Task 19、23）：引擎快照的事后改标、跨源一致性、设置里登记的 WHOOP 更换时刻、
/// 档案的基线选项（女性皮温刻度下限）与居住地假日表（图表的标注）。生产由 `live(engine:preferences:baselineOptions:holidays:)` 装配，
/// 测试注入假的（`EngineService` 是具体 actor）。
public struct InsightsSources: Sendable {
    /// `EngineService.currentRelabels()`（键为绝对行下标）：按库重算历史报告时并进 7 日窗的有效夜。
    public let relabels: @Sendable () async -> [Int: ContextLabel]
    /// `EngineService.latestCrossSourceStatus()`：数据说明「跨源静息心率偏了」。
    public let crossSource: @Sendable () async -> CrossSourceRHRStatus?
    /// 设置里登记的 WHOOP 更换时刻（`ProfileSettings.whoopHardwareChanges`）：数据说明「换了设备」、图表的设备代次。
    public let hardwareChanges: @Sendable () -> [Date]
    /// 档案的滞后基线选项（`BaselineOptions.forProfile`，图表的滞后典型范围与引擎同一口径）。
    public let baselineOptions: BaselineOptions
    /// 居住地假日表（`HolidayRegion.calendar`，图表的公共假日标注）。
    public let holidays: HolidayCalendar
    /// The person's age in whole years (`UserProfile.ageYears`, what the action engine gives a walk its goal by): for the usual day
    /// (`InsightsService.usualDay(today:)`). nil: not known.
    public let ageYears: Double?

    public init(
        relabels: @escaping @Sendable () async -> [Int: ContextLabel],
        crossSource: @escaping @Sendable () async -> CrossSourceRHRStatus?,
        hardwareChanges: @escaping @Sendable () -> [Date],
        baselineOptions: BaselineOptions = .standard,
        holidays: HolidayCalendar = .weekdayOnly,
        ageYears: Double? = nil
    ) {
        self.relabels = relabels
        self.crossSource = crossSource
        self.hardwareChanges = hardwareChanges
        self.baselineOptions = baselineOptions
        self.holidays = holidays
        self.ageYears = ageYears
    }

    /// 生产装配：更换时刻每次读 App Group 里的设置（改了下一次报告就用上）；档案与假日表由组合根按当前档案给（档案一变整代重建）。
    public static func live(
        engine: EngineService, preferences: SharedDefaults, baselineOptions: BaselineOptions = .standard,
        holidays: HolidayCalendar = .weekdayOnly, ageYears: Double? = nil
    ) -> InsightsSources {
        InsightsSources(
            relabels: { await engine.currentRelabels() },
            crossSource: { await engine.latestCrossSourceStatus() },
            hardwareChanges: { ProfileSettings.load(from: preferences.defaults).whoopHardwareChanges },
            baselineOptions: baselineOptions,
            holidays: holidays,
            ageYears: ageYears
        )
    }
}
