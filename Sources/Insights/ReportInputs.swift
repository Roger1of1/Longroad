import Foundation
import ModelEngine
import VitalsCore

/// `DailyReportBuilder.build` 的中立输入（计划 Task 19）：一次结算（或按库重建的一次结算）给报告的全部事实。都是已有的记录与引擎输出，
/// 不另测；`Insights` 不读库、不读时钟——结算编排器（Ingestion）与 `InsightsService`（AppCore）把它们从手里的值或库里取齐再交进来。
///
/// 持续档不从外面给：报告自己用 `AgeEngine.StatusItem` 从 `output` 与 `row` 算（与 `AgeService` 的状态项同一个函数），于是
///「显示档为 nil ⇔ haze 为全」按构造成立（`DailyReportBuilder` 的类型注释）。
public struct ReportInputs: Sendable, Equatable {
    public let settlementKind: SettlementKind
    /// 生成时刻（结算时刻；按库重建时是重建时刻）。
    public let generatedAt: Date
    public let versions: EngineVersions
    /// 目标周期的行（`FeatureRow(cycle:mainSleep:recovery:labels:)`，标签 = 引擎当夜的有效标签）。
    public let row: FeatureRow
    /// 引擎当夜输出。
    public let output: DailyEngineOutput
    /// 配到的主睡眠；nil = 睡眠记录缺失。
    public let mainSleep: SleepRecord?
    /// 「昨天的白天」（上一周期白天窗）的 Apple 日聚合；nil = HealthKit 读不到、没有上一周期或算不出白天窗（haze `appleDataUnavailable`）。
    public let apple: AppleDailyRecord?
    /// 基准年龄校准中（结算的 `ageIsCalibrating`）。
    public let isAgeCalibrating: Bool
    /// 累计有效 HRV 夜（`ReportNightCounter.validHRVNights`）。
    public let validHRVNights: Int
    /// 7 日窗（`rows[t−6...t]`）里带的有效夜（`ReportNightCounter.validNightsInWeek`）。
    public let validNightsInWeek: Int
    /// 「有点不对劲」（结算时由 `OffSignalAssembler` 给；缺省 `.none`）。
    public let offSignal: OffSignalSummary
    /// 身体年龄（结算时不给，`InsightsService` 结算后经 `DailyReport.enriched` 补，裁定 R-P7-E5）。
    public let bodyAge: BodyAgeSummary?
    /// 今天的一行动作（AppCore 映射自 ActionEngine 的决定）。
    public let action: ActionLineFact?
    /// 当天最近一次打卡与一致性（T22）。
    public let feel: FeelSummary?
    /// 数据说明（只陈述，不判断）。
    public let dataNotes: [DataNote]
    /// 准备度解释的输入（T20）；nil = T19 的行为（带位置、带、贡献因素、档位变化都不给，`driver` 为 `.noClearDriver`）。
    public let readiness: ReadinessInputs?
    /// 只戴 Apple Watch 的夜：当夜 RMSSD 的样本数（车道 I T35，`NightCoverageAssessor`）；WHOOP 的夜与读不到时 nil。
    public let hrvSampleCount: Int?

    public init(
        settlementKind: SettlementKind, generatedAt: Date, versions: EngineVersions, row: FeatureRow, output: DailyEngineOutput,
        mainSleep: SleepRecord?, apple: AppleDailyRecord?, isAgeCalibrating: Bool, validHRVNights: Int, validNightsInWeek: Int,
        offSignal: OffSignalSummary = .none, bodyAge: BodyAgeSummary? = nil, action: ActionLineFact? = nil, feel: FeelSummary? = nil,
        dataNotes: [DataNote] = [], readiness: ReadinessInputs? = nil, hrvSampleCount: Int? = nil
    ) {
        self.settlementKind = settlementKind
        self.generatedAt = generatedAt
        self.versions = versions
        self.row = row
        self.output = output
        self.mainSleep = mainSleep
        self.apple = apple
        self.isAgeCalibrating = isAgeCalibrating
        self.validHRVNights = validHRVNights
        self.validNightsInWeek = validNightsInWeek
        self.offSignal = offSignal
        self.bodyAge = bodyAge
        self.action = action
        self.feel = feel
        self.dataNotes = dataNotes
        self.readiness = readiness
        self.hrvSampleCount = hrvSampleCount
    }
}
