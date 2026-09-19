import Foundation
import ModelEngine

/// 编排层落 `degraded` 事件（`EventLogEntry.degradedKind`）时用的 `DegradationDetail.key`。
///
/// 承接清单第二节隐患 1：每一处「读不到 / 解不开 / 对不上」而系统仍继续往下走的地方
/// 都落一条事件，key 让复盘时能按成因分组。前三个 key 对应「昨天的白天」拿不到心率桶数的
/// 三种成因，数据质量都判 `partial`；**佩戴不足**（桶数 < 120）是数据，不落事件。
/// 后两个是 Task 17 的引擎接缝：`engine.failed`（R-17-1）与 `recovery.sleepMismatch`（R-17-4）。
/// Task 14 引擎内部的 `Degradation.key`（`"<featureKey>.missing"`、`"baseline.insufficient"` 等）
/// 由 `EngineService` 原样转发，不在这里重复。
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

    /// 引擎的 `<featureKey>.missing` 降级只对这五个夜间键落事件（阶段 3 计划对承接清单第二节的裁定）：
    /// 白天字段（steps / standHours / walkingSpeed）与 vo2Max 的缺失是数据不落事件——vo2Max 几乎天天缺、白天字段在
    /// 进行中周期上天天缺，逐条落事件会淹没 degraded 表；sleepOnsetShift / totalSleepTime 缺失与主睡眠缺失同源，
    /// 由 `hasSleepRecord` 事实位表达。过滤只针对**特征键**的 `.missing`；`regressors.missing`（R-6-1：协变量缺失、
    /// HRV/RHR 当夜不入滤波）不是特征键，是真正的信号，照记。
    public static let missingEventFeatureKeys: Set<String> = ["lnRMSSD", "sleepRHR", "respiratoryRate", "skinTemp", "spo2"]

    /// `EngineService` 写 `degraded` 事件前的过滤：不是特征键的 `.missing` 一律记；特征键的 `.missing` 只记夜间五键。
    public static func shouldRecord(degradationKey key: String) -> Bool {
        let suffix = ".missing"
        guard key.hasSuffix(suffix) else { return true }
        let prefix = String(key.dropLast(suffix.count))
        guard FeatureKey(rawValue: prefix) != nil else { return true }
        return missingEventFeatureKeys.contains(prefix)
    }
}
