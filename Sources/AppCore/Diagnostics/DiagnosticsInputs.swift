import Foundation
import HealthKitSource
import Ingestion

/// 脱敏诊断报告的全部输入（`DiagnosticsCollector` 从库与 App Group 取来，`DiagnosticsReportBuilder` 只从这里取白名单字段）。
///
/// 这里的每一项都已经是「计数、版本、枚举原始值、当地日」这一层的东西：库里的事件只留 kind 的计数、降级只留 key 的计数、结算事件只留
///（触发, 结果）的计数；WHOOP 的闸状态、回填进度整份带进来，由报告按白名单取（不取闸的时刻、游标、问题详情、周期号）。
public struct DiagnosticsInputs: Sendable, Equatable {
    public var environment: DiagnosticsEnvironment
    /// 生成报告的当地日（`yyyy-MM-dd`）。
    public var generatedOn: String
    /// 各包的版本号（包名 → 版本），报告按包名排序。
    public var versions: [String: String]
    /// SwiftData 的 schema 版本（如 `4.0.0`）。
    public var schemaVersion: String
    /// 事件表按 kind 的条数。
    public var eventCounts: [String: Int] = [:]
    /// `degraded` 事件按 key 的条数（解不开的记在「undecodable」）。
    public var degradationKeys: [String: Int] = [:]
    /// `settlement` 事件按（触发, 结果）的条数。
    public var settlementOutcomes: [SettlementOutcomeKey: Int] = [:]
    /// Failed settlements (D10, 8 November 2026): the `settlement.failed` degradations by the error's type name, each counting a
    /// local day on which a settlement failed with it.
    public var settlementFailures: [String: Int] = [:]
    /// The build has WHOOP (public release scope): false in the public build, whose report has no "WHOOP requests" section.
    public var includesWhoop = true
    /// 当地日的 WHOOP 请求计数。
    public var requestBudget: WhoopRequestBudget?
    /// WHOOP 退避闸与计数（没接 governor 为 nil）。
    public var traffic: WhoopTrafficState?
    /// 此刻闸是否关着（从 `traffic` 与生成时刻算好，报告不出现闸的时刻）。
    public var gateClosed = false
    /// 首次回填进度。
    public var backfill: BackfillProgress?
    /// Background refresh counts and the latest runs (research BG-1: start, delay after the request, time used, expiration,
    /// ending, steps that lacked time); the report shows the start only as its local day.
    public var backgroundRefresh = BackgroundRefreshStats()
    /// HealthKit observer deliveries per type and local day (research BG-1).
    public var observerDeliveries = ObserverDeliveryCounts()
    /// Notifications sent per local month and kind (research PR-3); nil = the events could not be read.
    public var notificationMonths: NotificationMonthCounts? = NotificationMonthCounts()
    /// 代际闸（进程内，没接为 nil）。
    public var pipeline: PipelineGateStatistics?
    /// 最近的 MetricKit 载荷摘要（最新在前）与存着的总数。
    public var metricKit: [MetricKitPayloadSummary] = []
    public var metricKitStored = 0
    /// HealthKit 来源的分类与近 7 天有样本的天数（实地核对 1，`HealthKitSource.sourceReport`）；nil = 没取到（来源缓存没刷上、锁屏）。
    /// 行里只有量名、脱敏后的来源写法、分类、型号标识与计数。
    public var healthSources: [HealthSourceReportRow]?

    public init(environment: DiagnosticsEnvironment, generatedOn: String, versions: [String: String], schemaVersion: String) {
        self.environment = environment
        self.generatedOn = generatedOn
        self.versions = versions
        self.schemaVersion = schemaVersion
    }
}
