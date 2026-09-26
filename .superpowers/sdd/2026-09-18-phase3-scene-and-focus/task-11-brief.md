## Task 11：Ingestion——年龄与微生命接进结算、追赶补拉、并发合并、导入去重、观察者过滤

**目标**：结算写出完整的 `DailySettlement`（日微生命、周更年龄、状态项、阶梯、事实位），并认领承接清单第 1、2、6、7 条。

**Files**
- `Sources/Ingestion/AgeSettling.swift`（协议）、`AgeService.swift`、`AgeInputsBuilder.swift`、`WeekIndex.swift`、`CatchUpPlanner.swift`、`SettlementCoordinator.swift`（扩）、`EngineService.swift`（去重）、`EngineRunning.swift`（返回整份输出）、`SettlementDegradation.swift`（missing 收窄）
- `Sources/HealthKitSource/HealthKitSource.swift`（`hasRecentWhoopSleepWrite`、`vo2MaxSamples`、`workoutsEndedAfter`）、`HealthQuerying.swift`（`latestSampleEnd`）
- `Sources/WhoopClient/WhoopAPI.swift`（无新端点；`cycles(start:end:)` 已有）

**Interfaces**

Consumes：Task 3 `AgeInputs`、`MetricObservation`、`BaselineAgeCalculator`；Task 4 `WeeklyAgeUpdater`、`DisplayLagState`、`CalibrationGate`、`StatusItem`、`StatusAdjustment`、`AgeLineFormatter`、`BaselineAgeEstimate`；Task 5 `LifeTable`、`DailyMicrolifeSettler`、`DailyMicrolives`、`MicrolifeLadderBuilder`、`SleepRegularityIndex`；Task 8 `BodyShapeState`、`BodyShapeSmoother`；Task 10 `DailySettlementSnapshot`、`VitalsStore.settlements(from:to:)`、`cycleIDs(withEventKind:)`；Task 1 `ProfileSettings`；Task 2 `MenstrualAnchor`、`ContextLabelSequencer.labels(rows:at:anchor:calendar:)`；阶段 2 `EngineService`、`SettlementCoordinator`、`DailyEngineOutput`、`FeatureRow`。

Produces：
```swift
public protocol EngineRunning: Sendable { func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? }   // 签名不变；编排器改为消费整份输出而不只 labels
public struct AgeSettlement: Sendable, Equatable {
    public let daily: DailyMicrolives; public let ladder: MicrolifeLadder
    public let weekly: BaselineAgeEstimate; public let status: StatusAdjustment
    public let ageLine: String
}
public protocol AgeSettling: Sendable {
    func settle(cycle: CycleRecord, mainSleep: SleepRecord, output: DailyEngineOutput?, row: FeatureRow?, previousDaytime: AppleDailyRecord?, at: Date) async throws -> AgeSettlement
}
public actor AgeService: AgeSettling {
    public init(store: VitalsStore, profile: UserProfile, settings: ProfileSettings, lifeTable: LifeTable, health: any HealthSummarising, calendar: Calendar)
}
public enum WeekIndex { public static func index(of date: Date, calendar: Calendar) -> Int }   // ISO 周序号（自 2020-01-06 周一起计），R-2-1 日历
public enum AgeInputsBuilder {
    public static func inputs(profile: UserProfile, settings: ProfileSettings, outputs: [DailyEngineOutput], rows: [FeatureRow], appleDailies: [AppleDailyRecord], sleeps: [SleepRecord], now: Date, calendar: Calendar) -> (inputs: AgeInputs, gate: CalibrationGateInputs)
}
public struct CalibrationGateInputs: Sendable, Equatable { vo2MaxSamples, scoredNights, sriValidWeeks, walkingSpeedWeeks, daysSinceFirstScored: Int }
public struct CatchUpPlan: Sendable, Equatable {
    public let cycleFetchStart: Date?               // nil = 不需要分页追赶
    public let recoveryCycleIDs: [CycleID]          // 需要补拉 recovery 的周期，按 start 升序
}
public enum CatchUpPlanner {
    public static let maxRecoveryRefetchesPerDay = 6   // 裁定值，规格未给：日预算 ≤12 里留给追赶的份额
    public static let unscoredLookbackDays = 14
    public static func plan(storedCycles: [CycleRecord], storedRecoveries: [CycleID: RecoveryRecord], settlements: [DailySettlementSnapshot], page: [CycleRecord], now: Date, refetchesUsedToday: Int) -> CatchUpPlan
}
extension SettlementCoordinator {
    public init(whoop:, store:, health:, engine:, age: any AgeSettling, now:, calendar:)   // 阶段 2 init 保留为 age = nil 的便捷版本
    public func settle(trigger: SettlementTrigger) async -> SettlementResult      // 并发合并：在飞任务存在时等待它并返回同一结果
}
extension HealthKitSource {
    public func hasRecentWhoopSleepWrite(within: TimeInterval, now: Date) async throws -> Bool
    public func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]
}
```

**核心规则**
- **结算写入**：`writeSettlement` 调 `age.settle(...)`（引擎失败或 row 缺失时 `output`/`row` 为 nil → 状态项 unavailable、周更沿用上次），把 `AgeSettlement` 展开进 28 个字段；`hasSleepRecord = mainSleep 已配对`，`watchWornYesterday = heartBuckets ≥ 120`；`statusTier = status.tier?.rawValue ?? 上次结算值`（缺档时列保持，事实位 `isScored=false` 让 Scene 取 Steady）。
- **周更节拍**：`WeekIndex.index(now)` 大于 `_ageLag` 快照里的 `weekIndex` 时做一次周更（`WeeklyAgeUpdater` + `BodyShapeSmoother`），结果与两份状态存 `_ageLag`/`_bodyShape`，事件 `ageWeekly`；同周再结算复用上次估计。
- **AgeInputs 构造**：sleepRHR、walkingSpeed 取最新 `DailyEngineOutput.features[key].level`，posteriorSD = 区间半宽/1.645；vo2Max 取 60 日合格样本均值，posteriorSD = 1.2/√n，`isStale` = 28 日无样本；SRI 由 `SleepRegularityIndex` 从 35 日睡眠算；SBP 阶段 3 不接（nil）。RHR 参照用 `settings.sleepRHRReferenceOverride`；VO2 校准偏置 = settings.vo2MaxCalibration − 同期 60 日均值（一次算好存 settings，不每周重算）。
- **状态项**：`StatusItem.evaluate(output:row:intraCorrelation:)`，ρ 由 `intraIndividualCorrelation(最近 90 天 outputs)` 在 ≥42 天后替换 0.5。
- **追赶（第 1 条）**：每次 `performSettlement` 落完 `limit=2` 页后：库里最后一个已闭合周期与页里上一周期之间若相差 > 36 h → `cycleFetchStart = lastClosed.start`，用 `whoop.cycles(start:end:)`（已有）分页拉齐并 ingest（含它们的睡眠：`sleeps(start: cycleFetchStart)`）；最近 14 天里 recovery 缺失或 `!hasScore` 且结算 `isProvisional` 的周期 → 逐个 `recovery(forCycle:)`，每日 ≤6 次（计数存 App Group defaults，按当地日重置）。任何 `.replaced`/`.inserted` 进 `historyChanged`。事件 `catchUp` 记摘要。
- **并发合并（第 6 条）**：actor 内 `inFlight: Task<SettlementResult, Never>?`；有在飞则 `await inFlight.value`；完成后清空。触发源记录为首个触发。
- **导入去重（第 2 条）**：`EngineService.run` 在 reason == `.noSnapshot` 时先取 `store.cycleIDs(withEventKind: "engineRun")`，这些周期的 `engineRun`/`finding`/`degraded` 不再写；`engineReplay` 摘要照写并带 `skippedEventCycles` 计数。
- **观察者过滤（第 7 条）**：`hasRecentWhoopSleepWrite(within: 12 h)` = 存在来源 `com.whoop.iphone` 的 sleepAnalysis 样本且 `endDate ≥ now − 12 h`；Task 12 的 `TriggerHub` 在 `sleepAnalysis` 观察者回调里先问它，false 则不结算（只 `completionHandler`）。
- `Degradation.missing` 只对 lnRMSSD/sleepRHR/respiratoryRate/skinTemp/spo2 落事件；`engine.failed` 时质量上限 `.partial`。

**测试清单**
- `结算写出 28 字段且阶梯 payload 可解码` —。
- `同一周第二次结算复用周更估计、跨周触发新周更并写 ageWeekly 事件` —。
- `引擎失败时状态项 unavailable、质量不高于 partial` —。
- `hasSleepRecord 与 watchWornYesterday 事实位` — 119 vs 120 桶。
- `AgeInputs：RHR 与步速来自 DLM 水平、VO2 max 来自 60 日均值、28 日无样本 stale` —。
- `SRI 从 35 日睡眠算出并进 inputs` —。
- `ρ 在 ≥42 天后替换 0.5` —。
- `追赶：库与页之间缺 3 个周期时从最后闭合周期分页拉齐` — 假 WhoopReading 记录调用。
- `追赶：临时结算过的周期次日补拉 recovery` —。
- `追赶：每日补拉 ≤6 次` —。
- `追赶结果进 historyChanged 触发重放` —。
- `并发两次 settle 只执行一次拉取且两个调用得到同一结果` —。
- `在飞完成后再次 settle 正常执行` —。
- `导入后无快照重放不重写已有 engineRun 的周期事件` — 事件计数。
- `hasRecentWhoopSleepWrite 对 Apple Watch 来源与 13 小时前的样本为 false` —。
- `missing 降级只对夜间五键` —。
- `WeekIndex 以周一为界且跨年连续` —。

**变异验证**
1. 去掉在飞任务判断 → 并发测试红（拉取调用两次）。
2. 把导入去重的集合改成空 → 事件计数测试红。

**提交信息**：`feat(ingestion): 年龄与微生命接进结算（日更 + 周更）、追赶补拉、并发 settle 合并、导入后事件去重、睡眠观察者过滤`

---

