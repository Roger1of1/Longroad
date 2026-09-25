import Foundation
import VitalsCore

/// 每天一份的报告（B1；T3 定义，T19–T22 填充）：画面与详情的**唯一来源**（R-P7-3）——`DailySettlement.statusTier` 写报告的显示档，
/// 场景的线稿态由报告的 haze 映射。落事件 `dailyReport`（同周期最后一条为准）；同一周期正式结算后首次显示的档位粘住，之后的修正与
/// 引擎升版只追加 `revision`。
public struct DailyReport: Sendable, Equatable, Codable {
    /// 报告结构的版本（计划「命名与版本」）。
    public static let schema = 1

    public let schemaVersion: Int
    public let cycleID: CycleID
    public let day: LocalDay
    public let generatedAt: Date
    public let versions: EngineVersions
    public let settlementKind: SettlementKind
    public let coverage: NightCoverage
    public let baseline: BaselineDepth
    /// haze 全时 nil。
    public let confidence: ConfidenceLevel?
    public let haze: Haze
    /// haze 全时 nil。
    public let readiness: ReadinessSummary?
    public let offSignal: OffSignalSummary
    /// 关闭或校准中 nil。
    public let bodyAge: BodyAgeSummary?
    /// 今天的一行（语言中立，AppCore 映射自 ActionEngine）。
    public let action: ActionLineFact?
    /// 当天最近一次打卡与一致性。
    public let feel: FeelSummary?
    /// 跨源偏移、周期门控、VO2 剔除、设备更换……（只陈述，不判断）。
    public let dataNotes: [DataNote]
    /// 修正或引擎升版后的重算：原显示档、新档、原因。
    public let revision: ReportRevision?
    /// 醒来的当地日（主睡眠结束时刻、睡眠自己的时区；风险名单审查第 8 条，Task 22 的打卡按它挂到报告上）。夜锚点日（`day`）+ 1 对
    /// 正午之后才睡的人（夜班）不对。没有主睡眠、或这个字段加进来之前落的报告为 nil（读的一方退回 `day` + 1）。后加字段：nil 不编码，
    /// 旧事件解出 nil。
    public let wakeDay: LocalDay?

    public init(
        schemaVersion: Int = DailyReport.schema, cycleID: CycleID, day: LocalDay, generatedAt: Date, versions: EngineVersions,
        settlementKind: SettlementKind, coverage: NightCoverage, baseline: BaselineDepth, confidence: ConfidenceLevel?, haze: Haze,
        readiness: ReadinessSummary?, offSignal: OffSignalSummary, bodyAge: BodyAgeSummary?, action: ActionLineFact?,
        feel: FeelSummary?, dataNotes: [DataNote], revision: ReportRevision?, wakeDay: LocalDay? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.cycleID = cycleID
        self.day = day
        self.generatedAt = generatedAt
        self.versions = versions
        self.settlementKind = settlementKind
        self.coverage = coverage
        self.baseline = baseline
        self.confidence = confidence
        self.haze = haze
        self.readiness = readiness
        self.offSignal = offSignal
        self.bodyAge = bodyAge
        self.action = action
        self.feel = feel
        self.dataNotes = dataNotes
        self.revision = revision
        self.wakeDay = wakeDay
    }
}
