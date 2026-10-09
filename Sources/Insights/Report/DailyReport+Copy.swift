import Foundation
import VitalsCore

extension DailyReport {
    /// 报告的事件种类（计划「命名与版本」的新事件种类；detail = `CanonicalJSON` 编码的 `DailyReport`）。同一周期可有多条（临时结算、
    /// 正式结算、补齐动作与数据说明、修正、升版重算），**最后一条为准**。
    public static let eventKind = "dailyReport"

    /// 画面用的档（haze 全时 nil）。
    public var displayTier: StatusTier? { readiness?.displayTier }

    /// 同一份报告，换掉决定画面的三样与修订（`ReportStickiness` 用）。
    public func revised(
        readiness: ReadinessSummary?, haze: Haze, confidence: ConfidenceLevel?, revision: ReportRevision?
    ) -> DailyReport {
        DailyReport(
            schemaVersion: schemaVersion, cycleID: cycleID, day: day, generatedAt: generatedAt, versions: versions,
            settlementKind: settlementKind, coverage: coverage, baseline: baseline, confidence: confidence, haze: haze,
            readiness: readiness, offSignal: offSignal, bodyAge: bodyAge, action: action, feel: feel, dataNotes: dataNotes,
            revision: revision, wakeDay: wakeDay
        )
    }

    /// 醒来的当地日：`wakeDay`，没有时退回夜锚点日 + 1（Task 22 的打卡按它挂）。
    public var effectiveWakeDay: LocalDay { wakeDay ?? day.adding(days: 1) }

    /// 同一份报告补上结算之后才有的几样（`InsightsService`：身体年龄、今天的动作行、打卡、数据说明，以及动作引擎的版本）。
    /// 决定画面的字段（haze、置信、准备度、修订）与生成时刻原样保留——结算写下的显示档不会被补齐这一步改掉。
    public func enriched(
        bodyAge: BodyAgeSummary?, action: ActionLineFact?, feel: FeelSummary?, dataNotes: [DataNote], actionVersion: String
    ) -> DailyReport {
        DailyReport(
            schemaVersion: schemaVersion, cycleID: cycleID, day: day, generatedAt: generatedAt,
            versions: EngineVersions(
                model: versions.model, age: versions.age, scene: versions.scene, action: actionVersion, insights: versions.insights
            ),
            settlementKind: settlementKind, coverage: coverage, baseline: baseline, confidence: confidence, haze: haze,
            readiness: readiness, offSignal: offSignal, bodyAge: bodyAge, action: action, feel: feel, dataNotes: dataNotes,
            revision: revision, wakeDay: wakeDay
        )
    }
}
