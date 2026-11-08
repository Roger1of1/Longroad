import Foundation

/// 编排层落 `degraded` 事件（`EventLogEntry.degradedKind`）时用的 `DegradationDetail.key`。
///
/// 承接清单第二节隐患 1：每一处「读不到 / 解不开 / 对不上」而系统仍继续往下走的地方
/// 都落一条事件，key 让复盘时能按成因分组。前三个 key 对应「昨天的白天」拿不到心率桶数的
/// 三种成因，数据质量都判 `partial`；**佩戴不足**（桶数 < 120）是数据，不落事件。
/// 后两个是 Task 17 的引擎接缝：`engine.failed`（R-17-1）与 `recovery.sleepMismatch`（R-17-4）。
/// Task 14 引擎内部的 `Degradation.key`（`"<featureKey>.missing"`、`"night.unscored"`、`"baseline.insufficient"` 等）
/// 由 `EngineService` 原样逐条转发，不在这里重复、也不过滤：`.missing` 的收窄（只对打分夜的夜间五键发，未打分或占位夜
/// 改发一条 `night.unscored`）在引擎里一处完成（`EngineParameters.Runner`）。
public enum SettlementDegradation {
    /// 上一周期白天窗口的 Apple Watch 心率桶数**读不到**：`HealthSummarising.appleDaily` 抛错
    /// （未授权、来源缓存未就绪、HealthKit 查询失败），或读到了记录但 `heartSampleCount == nil`
    /// （没有 Apple Watch 心率来源）。
    public static let heartSampleCountUnavailable = "heartSampleCount.unavailable"

    /// `/v2/cycle?limit=2` 那一页里没有上一个周期（账号刚建、首次授权），算不出「昨天的白天」。
    public static let previousCycleMissing = "previousCycle.missing"

    /// 上一个周期在，但 48 小时回看窗口里配不到它的主睡眠、或它没有白天窗口
    /// （`DayBoundary.daytimeWindow` 为 nil：周期未闭合或主睡眠结束不早于周期结束）。
    public static let previousDaytimeUnavailable = "previousDaytime.unavailable"

    /// 引擎运行抛错：结算照写、上下文标签为空（R-17-1）。记在被结算的周期名下。
    public static let engineFailed = "engine.failed"

    /// 该周期 recovery 指向的睡眠与配到的主睡眠不是同一条：行里六个睡眠字段按 nil 处理（Task 1 规则 3）。
    /// 由 `EngineService` 只对本次新处理的行记（R-17-4）。
    public static let recoverySleepMismatch = "recovery.sleepMismatch"

    /// 居住地假日表不覆盖某一夜的年份（阶段 4 Task 3）：那几夜的 WEEKEND 与工作日二值项退回只判星期。reason = `"<区域>:<年>"`
    ///（如 `"CN:2027"`），每个 (区域, 年) 一条；夜锚点日到了 12 月 1 日而表仍不覆盖次年时提前落次年那一条（表更新是发布任务，
    /// `HolidayRegion.renewalReminderMonth`）。WORLD 不落。由 `EngineService` 只对本次写了事件的行查（与 R-17-4 同一集合）。
    public static let holidayYearNotCovered = "holiday.yearNotCovered"

    /// 当天的报告核心没建成（阶段 7 Task 19，计划「命名与版本」的新 degraded key）：引擎没有当夜输出、数夜数或读上屏记号的库读失败、
    /// 编码失败。结算照写，`statusTier` 退回持续档（年龄引擎的状态项），不落 `dailyReport`；画面没有这行结算自己的报告，按结算画——
    /// 两边都是持续档（裁定 R-P7-3 的失败隔离）。记在被结算的周期名下。
    public static let reportFailed = "insights.reportFailed"

    /// 有限历史（iOS 27，裁定 R-P7-I17；车道 I 计划「命名与版本」的新 degraded key）：本人只授权了从某一刻起的健康历史，那之前的
    /// 日聚合与 Apple 夜读不到（是「不知道」，不是「没有」）。回填每次查到的界变了就落一条（`BackfillService`）：reason = 界
    ///（ISO 8601，UTC）；放开成完整历史时 reason = `limitedHistoryLiftedReason`。与 WHOOP 重新授权同一约定：最近一条同 key 的事件定当前状态。
    /// 不属于哪个周期，周期号为空串。
    public static let limitedHistory = "apple.limitedHistory"

    /// 见 `limitedHistory`：放开成完整历史。
    public static let limitedHistoryLiftedReason = "full"

    /// A settlement failed with an error other than the expected ones (D10, 8 November 2026: a store save, a decoding regression, a
    /// source cache not ready; not a lock, a WHOOP connection, a rate limit or a fetch that failed): reason = the error's type name
    /// (no values). At most one per reason and local day, on no cycle (`""`). The settlement's result stays `.noData`; the
    /// diagnostics report counts these.
    public static let settlementFailed = "settlement.failed"
}
