# 阶段 2：模型与检测 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 建一个纯值语义、确定性、可从原始观测重放到任意日期的 `ModelEngine` 包，实现规格第 5 节的个体化状态模型与第 7 节的三层变化检测，并把它接进阶段 1 的结算编排器。

**Architecture:** `ModelEngine` 只依赖 `VitalsCore`，不 import SwiftData 与 HealthKit。输入是按周期排列的 `[FeatureRow]`（每日特征行），输出是每日 `DailyEngineOutput` 与可序列化的 `EngineSnapshot`。同一序列两次重放得到逐位相同的结果。`Ingestion` 层负责从存储的原始观测构建特征行、驱动引擎、把快照与发现落库。

**Tech Stack:** Swift 6.2 严格并发，Swift Testing，纯 Swift 矩阵运算（状态维 ≤ 9，不引入 Accelerate），自带可播种 PRNG（xoshiro256**）。

## Global Constraints

以下约束对每个任务都成立，不在单个任务里重复。阶段 1 的全局约束继续有效（见 `docs/superpowers/plans/2026-09-12-phase1-data-foundation.md` 的 Global Constraints），这里只列新增与加强的。

- **`ModelEngine` 不得 import SwiftData、HealthKit、os（日志由调用方做）。** 只依赖 `Foundation` 与 `VitalsCore`。
- **确定性是硬约束。** 引擎内禁止 `Date()`、`Date.now`、`SystemRandomNumberGenerator`、`Task` 并发、`Dictionary` 无序遍历影响结果的写法（遍历前必须按键排序）。所有随机性走 `SeededGenerator`（xoshiro256**），种子由调用方传入。
- **日历确定性。** 引擎内所有日历运算用 `Calendar.deterministic(offset:)`（gregorian、`Locale(identifier: "en_US_POSIX")`、时区取 `FeatureRow.timezoneOffset`），不用 `Calendar.current`。
- **时间用周期序号，不用日历日。** 引擎内"第 t 天"是 `FeatureRow` 数组下标；跨天窗口（如 t−21..t−7）按下标取，缺失周期由调用方在构建行时用 `FeatureRow.missing(cycleID:date:)` 占位，保证下标连续。
- **公开类型全部 `Sendable` + `Equatable`；需要持久化的加 `Codable`。** 引擎状态类型（`*State`、`EngineSnapshot`）必须 `Codable`，且编解码往返后 `==` 成立。
- **常量集中在 `EngineParameters`**，每个常量带规格章节号、来源与日期注释。任务里不得散落魔法数字。
- **数值稳定性。** 状态维度 ≤ 9。协方差更新用 Joseph 形式；矩阵求逆只对 1×1 标量（观测是一维的，`Q` 是标量）；协方差对称化 `C = (C + Cᵀ)/2` 在每次更新后做。
- **浮点断言用 `isApproximatelyEqual`**（`abs(a-b) <= tol`），容差在测试里显式写出并说明理由。
- **测试命令仍是 `swift test --no-parallel`**。`ModelEngine` 的测试不建 `ModelContainer`，不需要 `.serialized`。
- **回放确定性测试是每个状态类型的必做项**：同一输入序列跑两次，状态 `==`，且 `Codable` 往返 `==`。
- 阶段 1 的 `docs/phase2-carryover.md` 是本计划的输入之一。其中第一节三条与第五节（导入器）由本计划的 Task 15–18 认领；第二节结构性隐患 1（降级事件）由 Task 16 认领；隐患 2（重放通道）由 Task 14/16 认领；隐患 3（周期对齐单一事实来源）由 Task 1 认领。

### 命名与版本

| 项 | 值 |
|---|---|
| 引擎版本 | `ModelEngine.version = "2.0.0"`（语义化；任何改变状态布局或数值结果的改动都升 minor） |
| Storage schema | `VitalsSchema.V2`（`EngineStateRecord` 加 `payload: Data`） |
| 快照行 | `EngineStateRecord.featureKey == "_snapshot"`，`payload` = `EngineSnapshot` 的 JSON |
| 事件种类新增 | `"finding"`（检测器发现）、`"degraded"`（静默降级）、`"engineRun"`（每次引擎运行摘要） |

### 每日流水线顺序（Task 14 实现，其它任务各管一段）

对第 t 行，严格按此顺序，因为后面的阶段消费前面的输出：

```
1. 冷启动门控        ColdStartGate.activeLayers(dayIndex:)              → 决定哪些层跑
2. 协变量            CovariateBuilder.regressors(rows, t)               → z(strain_{t-1}), z(TST_t), bedtimeShift_t, 工作日, 相位
3. 滞后稳健基线      RobustBaseline.assess(rows, t)                     → 四通道 z 值、典型范围
4. 急性规则          AcuteRuleEngine.step(state, zs, row, labels)       → R1/R2/R4 判定、追加标签（EXOGENOUS/TRANSIENT_IMMUNE）、阈值倍数
5. 确认层 CUSUM      UnivariateCUSUM.step(state, rhrResidual, ...)      → 统计量、是否越阈、冻结信号
6. 各特征 DLM        FeatureFilter.step(state, row, regressors, mask)   → level/区间、e_t、d_t、预测对数似然
7. SWC 带            SWCBand.step(state, lnRMSSD, labels)               → 带状态、日级触发
8. 长期层（每 28 天） LongTermChangeTest.evaluate(trendState, ...)       → LongTermFinding?
9. 行为层（每周）     BehaviorTrendTest.evaluate(weeklyMeans, ...)       → BehaviorFinding?
10. 汇总             DailyEngineOutput + 更新 EngineSnapshot
```

急性层的标签（第 4 步）必须先于 DLM（第 6 步）产生，因为 EXOGENOUS 让 HRV/RHR 观测视为缺失。CUSUM（第 5 步）的冻结信号先于 DLM 生效。

---

## 接口契约

本节是所有任务的共同真相。任务里出现的类型名、方法签名、参数名必须与这里逐字一致；任务实现时若发现契约不可行，改契约并同步改所有引用它的任务，不许单方面偏离。

### 输入

```swift
/// 一个周期的全部特征。全部可选，缺失即 nil，绝不插值（规格 4.4）。
/// 行的顺序 = 周期时间顺序 = 引擎的"第 t 天"。缺失周期用 `missing(cycleID:date:)` 占位。
public struct FeatureRow: Sendable, Equatable, Codable {
    public let cycleID: CycleID
    /// 周期开始时刻（= 起床时刻）。只用于日历特征（星期、月份），不做算术。
    public let cycleStart: Date
    public let timezoneOffset: TimeInterval
    /// 由 Ingestion 层的 ContextLabeler 打的标签；急性层会在运行时追加 EXOGENOUS / TRANSIENT_IMMUNE。
    public let labels: Set<ContextLabel>

    // recovery（清晨）
    public let lnRMSSD: Double?            // ln(ms)
    public let sleepRHR: Double?           // bpm
    public let spo2: Double?               // 百分比
    public let skinTemp: Double?           // °C
    public let isCalibrating: Bool         // user_calibrating
    public let isScored: Bool              // recovery.score_state == SCORED

    // 主睡眠
    public let totalSleepTime: TimeInterval?
    public let remTime: TimeInterval?
    public let slowWaveTime: TimeInterval?
    public let respiratoryRate: Double?    // rpm
    public let sleepOnset: Date?           // 主睡眠 start
    public let sleepEnd: Date?             // 主睡眠 end

    // 周期
    public let strain: Double?             // 该周期（= 前一日白天）的 strain。注意：作为协变量时用的是 row[t-1].strain

    // Apple 日聚合（行为窗口内）
    public let steps: Double?
    public let walkingSpeed: Double?       // m/s，当日均值
    public let vo2Max: Double?             // 仅当日有新估计时非 nil
    public let standHours: Double?

    public static func missing(cycleID: CycleID, cycleStart: Date, timezoneOffset: TimeInterval) -> FeatureRow

    /// 规格 5.6：慢波睡眠 <30 分钟或 user_calibrating 时 HRV 观测噪声 ×4（可叠加为 ×16）。
    public var hrvNoiseMultiplier: Double
    /// user_calibrating 时 RHR 观测噪声 ×4。
    public var rhrNoiseMultiplier: Double
}

public enum FeatureKey: String, Sendable, Codable, CaseIterable {
    case lnRMSSD, sleepRHR, respiratoryRate, skinTemp, spo2, vo2Max, walkingSpeed
    case steps, standHours, sleepOnsetShift, totalSleepTime
}
```

### 参数与工具

```swift
public enum EngineParameters { /* 全部常量，见 Task 1 */ }

public struct SeededGenerator: RandomNumberGenerator, Sendable, Equatable, Codable {
    public init(seed: UInt64)
    public mutating func next() -> UInt64
    /// 标准正态，Box-Muller，确定性。
    public mutating func nextGaussian() -> Double
}

extension Calendar {
    public static func deterministic(offset: TimeInterval) -> Calendar
}

public enum DeterministicStats {
    public static func median(_ xs: [Double]) -> Double?          // 空数组返回 nil
    public static func mad(_ xs: [Double], center: Double) -> Double?
    public static func mean(_ xs: [Double]) -> Double?
    public static func sampleSD(_ xs: [Double]) -> Double?         // n<2 返回 nil
    public static func percentile(_ xs: [Double], _ p: Double) -> Double?  // 线性插值
    public static func studentTCDF(_ x: Double, df: Double) -> Double
    public static func normalCDF(_ x: Double) -> Double
}
```

### 折扣 DLM

```swift
public enum StateBlock: Sendable, Equatable, Codable {
    case level(discount: Double)
    case trend(discount: Double)                 // 2 维：level + slope，G = [[1,1],[0,1]]
    case regression(count: Int, discount: Double)
    case indicator(discount: Double)             // 工作日/非工作日二值项
    case fourier(harmonics: Int, period: Double, discount: Double)
}

public struct DLMSpec: Sendable, Equatable, Codable {
    public let blocks: [StateBlock]
    public let varianceDiscount: Double          // 0.98
    public let robustDF: Double                  // ν = 4
    public let residualClip: Double              // 3
    public var stateDimension: Int
}

/// 单个 DLM 的全部状态。(m, C, n, S) 对应规格 11.1 的存储布局。
public struct DLMState: Sendable, Equatable, Codable {
    public var mean: [Double]
    public var covariance: [Double]              // 行优先扁平，dim×dim
    public var degreesOfFreedom: Double
    public var scale: Double
    public init(prior mean: [Double], covariance: [Double], degreesOfFreedom: Double, scale: Double)
}

public enum UpdateMask: Sendable, Equatable, Codable {
    case all
    case regressionOnly      // TRAINING 与 CUSUM 冻结：水平固定在先验均值，只更新 β
    case none                // TRAVEL：跳过，后验 = 折扣后的先验
}

public struct DLMObservation: Sendable, Equatable {
    public let value: Double?                    // nil = 缺失
    public let regressors: [Double]              // 长度 = regression block 的 count
    public let indicator: Double                 // 0/1
    public let phase: Double?                    // 弧度，仅 fourier block 用
    public let noiseMultiplier: Double           // 观测噪声方差倍数，默认 1
}

public struct DLMStep: Sendable, Equatable {
    public let forecastMean: Double
    public let forecastScale: Double             // Q
    public let forecastDF: Double
    public let innovation: Double?               // e_t，缺失时 nil
    public let standardizedInnovation: Double?   // e_t / sqrt(Q)，已裁剪 ±3
    public let robustWeight: Double              // w，缺失时 1
    public let logPredictiveDensity: Double?     // 一步预测对数似然（Student-t），缺失时 nil
    public let level: Double                     // 更新后的水平（第一个 block 的第一个分量）
    public let levelVariance: Double
    public let deviationFromLevel: Double?       // d_t = y − level（用更新前的先验水平 a），缺失 nil
}

public enum DiscountDLM {
    public static func step(_ state: inout DLMState, spec: DLMSpec, observation: DLMObservation, mask: UpdateMask, processNoiseMultiplier: Double) -> DLMStep
    /// 一步预测，不改状态。
    public static func forecast(_ state: DLMState, spec: DLMSpec, observation: DLMObservation) -> (mean: Double, scale: Double, df: Double)
}
```

### 特征模型与协变量

```swift
public struct UserProfile: Sendable, Equatable, Codable {
    public let sex: Sex                          // .female / .male
    public let ageYears: Double
    public let isRegularlyTrained: Bool          // 规格 5.6 可选 +0.25 ln
    public let menstrualCycleLengthDays: Double? // 有月经记录时非 nil，默认 28
}

public enum FeatureModelSpecs {
    public static func spec(for key: FeatureKey, profile: UserProfile) -> DLMSpec
    /// 规格 5.6 先验表 + 观测噪声初值。
    public static func prior(for key: FeatureKey, profile: UserProfile, warmup: [Double]) -> DLMState
    public static func lnRMSSDPriorMean(sex: Sex, age: Double) -> Double
}

public struct Regressors: Sendable, Equatable {
    public let values: [Double]                  // [z(strain_{t-1}), z(TST_t), bedtimeShift_t]，任一缺失则整体 nil 由调用方处理
    public let indicator: Double                 // 工作日 1 / 非工作日 0
    public let phase: Double?                    // 月经周期相位（弧度）
}

public enum CovariateBuilder {
    public static func regressors(rows: [FeatureRow], at t: Int, profile: UserProfile) -> Regressors?
    public static func zScore(_ x: Double, history: ArraySlice<Double>, minCount: Int) -> Double?
    public static func bedtimeShiftHours(rows: [FeatureRow], at t: Int) -> Double?   // 相对 28 日中位入睡时刻
    public static func medianSleepOnsetSecondsOfDay(rows: ArraySlice<FeatureRow>) -> TimeInterval?
}
```

### 特征滤波器（把 DLM 包成"一个特征一天一步"）

```swift
public struct FeatureFilterState: Sendable, Equatable, Codable {
    public var dlm: DLMState
    public var scoredNightCount: Int
    public var hardwareChangeDaysRemaining: Int  // 规格 5.7 过程噪声 ×10 持续 14 天
    public var consecutiveMissing: Int
}

public enum FeatureFilter {
    public static func step(_ state: inout FeatureFilterState, key: FeatureKey, spec: DLMSpec, row: FeatureRow, regressors: Regressors?, cusumFrozen: Bool) -> DLMStep?
    /// 从 FeatureRow 取该特征的观测值。EXOGENOUS 标签下 lnRMSSD / sleepRHR 返回 nil（视为缺失）。
    public static func observationValue(key: FeatureKey, row: FeatureRow) -> Double?
    public static func mask(labels: Set<ContextLabel>, cusumFrozen: Bool) -> UpdateMask
}
```

### 滞后稳健基线与急性层

```swift
public enum AcuteChannel: String, Sendable, Codable, CaseIterable {
    case sleepRHR, respiratoryRate, skinTemp, lnRMSSD
}

public struct BaselineAssessment: Sendable, Equatable {
    public let z: [AcuteChannel: Double]         // 缺基线或缺观测的通道不在字典里
    public let median: [AcuteChannel: Double]
    public let mad: [AcuteChannel: Double]
    public let validNights: Int
}

public enum RobustBaseline {
    /// 第 t−21 至 t−7 夜。皮温先做 60 日去趋势（减去 60 日滚动中位数）。有效夜 <14 返回 nil。
    public static func assess(rows: [FeatureRow], at t: Int) -> BaselineAssessment?
}

public enum AcuteVerdict: String, Sendable, Codable {
    case none, exogenousSingleNight, illnessCandidate, hotNight
}

public struct AcuteRuleState: Sendable, Equatable, Codable {
    public var pendingExogenous: Int?            // R1 待次夜确认的 dayIndex
    public var candidateStreak: Int              // R2 连续夜数
    public var clusterStartDay: Int?             // R2 触发的簇起点，供 R3
    public var lastRedDay: Int?                  // 推送过红色的日期，供 7 天限流与行为层屏蔽
}

public struct AcuteStepOutput: Sendable, Equatable {
    public let verdict: AcuteVerdict
    public let addedLabels: Set<ContextLabel>    // EXOGENOUS / TRANSIENT_IMMUNE（后者可能改写过去几天）
    public let relabelDays: [Int: ContextLabel]  // R3 事后改标
    public let thresholdMultiplier: Double       // R0：1.0 或 1.5
    public let allowsStandaloneTrigger: Bool     // R0：当夜带标签时 false
    public let isYellow: Bool                    // R2 候选
}

public enum AcuteRuleEngine {
    public static func step(_ state: inout AcuteRuleState, dayIndex: Int, baseline: BaselineAssessment?, row: FeatureRow, previousRow: FeatureRow?) -> AcuteStepOutput
}

public struct CUSUMState: Sendable, Equatable, Codable {
    public var statistic: Double
    public var threshold: Double                 // h，由校准给出
    public var consecutiveMissing: Int
    public var alarmDay: Int?
}

public struct CUSUMStep: Sendable, Equatable {
    public let statistic: Double
    public let isOverThreshold: Bool
    public let isConfirmedRed: Bool              // 越阈且次夜仍越阈
    public let freezesLevel: Bool                // statistic > 0
}

public enum UnivariateCUSUM {
    /// k = 0.5。residual 为 RHR 的基线 z 值；nil = 缺失。缺失 >14 天重置。thresholdMultiplier 来自 R0。
    public static func step(_ state: inout CUSUMState, residual: Double?, thresholdMultiplier: Double, dayIndex: Int) -> CUSUMStep
}

public struct ARCalibrationResult: Sendable, Equatable, Codable {
    public let phi: Double
    public let threshold: Double
    public let achievedARL0: Double
    public let simulations: Int
}

public enum ARCalibrator {
    public static func estimatePhi(residuals: [Double]) -> Double?           // Yule-Walker 一阶，n<30 返回 nil
    /// 10⁴ 条 AR(1) 序列，二分找使 ARL0 ≈ target 的 h。确定性（种子）。
    public static func calibrate(phi: Double, targetARL0: Double, k: Double, simulations: Int, maxLength: Int, seed: UInt64) -> ARCalibrationResult
}
```

### SWC 带、长期层、行为层、冷启动

```swift
public struct SWCState: Sendable, Equatable, Codable {
    public var bandHalfWidth: Double?            // SWC，nil = 未建立
    public var baselineMean: Double?
    public var lastRecomputeDay: Int?
}

public enum BandPosition: String, Sendable, Codable { case above, within, below, unavailable }

public struct SWCStep: Sendable, Equatable {
    public let position: BandPosition
    public let rolling7Mean: Double?
    public let kiviniemiDailyTrigger: Bool       // 单夜 < 10 日均值 − 1 SD，或连续 2 天下降
}

public enum SWCBand {
    public static func step(_ state: inout SWCState, rows: [FeatureRow], at t: Int) -> SWCStep
}

public struct LongTermFinding: Sendable, Equatable, Codable {
    public let key: FeatureKey
    public let cumulativeChange: Double
    public let credibleInterval: ClosedRange<Double>   // 90%
    public let isImprovement: Bool
    public let exceedsMDC: Bool
    public let exceedsMCID: Bool
    public let evaluatedAtDay: Int
}

public enum LongTermChangeTest {
    /// 每 28 天调用一次。用 trend block 的 slope 后验估计 56 天累计变化：Δ̂ = 56·β̂，Var = 56²·Var(β̂)。
    public static func evaluate(key: FeatureKey, state: DLMState, spec: DLMSpec, weeklySampleCount: Int, dayIndex: Int) -> LongTermFinding?
}

public struct WeeklyMean: Sendable, Equatable, Codable {
    public let weekIndex: Int                    // 非重叠日历周序号
    public let value: Double
    public let sampleCount: Int
    public let month: Int
}

public struct BehaviorFinding: Sendable, Equatable, Codable {
    public let key: FeatureKey
    public let slopePerWeek: Double
    public let probabilityDeclining: Double
    public let cumulativeChange: Double
    public let weeks: Int
}

public enum BehaviorTrendTest {
    public static func weeklyMeans(rows: [FeatureRow], key: FeatureKey, calendar: Calendar) -> [WeeklyMean]
    public static func sleepMidpointSDByWeek(rows: [FeatureRow], calendar: Calendar) -> [WeeklyMean]
    /// ≥4 周，贝叶斯线性回归（含星期效应已在周均值里消掉；月份效应作为哑变量），P(slope<0)>0.95 且累计 > max(MDC, 实际阈值)。
    public static func evaluate(key: FeatureKey, weekly: [WeeklyMean], practicalThreshold: Double) -> BehaviorFinding?
}

public struct ActiveLayers: Sendable, Equatable {
    public let acuteRules: Bool                  // 第 5 周起（≥28 夜）
    public let acuteCUSUM: Bool                  // 第 9 周起（≥56 夜）
    public let longTerm: Bool                    // 第 27 周起
    public let behavior: Bool                    // 第 9 周起
    public let swcBand: Bool                     // 第 4 周起
}

public enum ColdStartGate {
    public static func activeLayers(scoredNights: Int, daysSinceFirstScored: Int) -> ActiveLayers
    /// 规格 5.7：连续缺失 >14 天重置检测器；>60 天重新冷启动。
    public static func resetKind(consecutiveMissingDays: Int) -> ResetKind
}

public enum ResetKind: String, Sendable, Codable { case none, detectors, coldStart }
```

### 引擎快照与每日输出

```swift
public struct FeatureDailyOutput: Sendable, Equatable, Codable {
    public let level: Double
    public let levelInterval: ClosedRange<Double>      // 90% 可信区间
    public let deviationFromLevel: Double?             // d_t
    public let standardizedInnovation: Double?         // e_t
    public let logPredictiveDensity: Double?
}

public struct DailyEngineOutput: Sendable, Equatable, Codable {
    public let cycleID: CycleID
    public let dayIndex: Int
    public let activeLayers: ActiveLayers
    public let labels: Set<ContextLabel>               // 含急性层追加的
    public let features: [FeatureKey: FeatureDailyOutput]
    public let baselineZ: [AcuteChannel: Double]
    public let acute: AcuteVerdict
    public let acuteIsYellow: Bool
    public let cusumStatistic: Double
    public let cusumIsRed: Bool
    public let band: BandPosition
    public let longTermFindings: [LongTermFinding]     // 通常为空，每 28 天可能非空
    public let behaviorFindings: [BehaviorFinding]     // 每周可能非空
    public let degradations: [Degradation]
}

public struct Degradation: Sendable, Equatable, Codable {
    public let key: String                             // 如 "lnRMSSD.missing" / "baseline.insufficient"
    public let reason: String
}

public struct EngineSnapshot: Sendable, Equatable, Codable {
    public let engineVersion: String
    public var lastDayIndex: Int
    public var lastCycleID: CycleID?
    public var firstScoredDay: Int?
    public var filters: [FeatureKey: FeatureFilterState]
    public var acute: AcuteRuleState
    public var cusum: CUSUMState
    public var swc: SWCState
    public var calibration: ARCalibrationResult?
    public var relabels: [Int: ContextLabel]           // R3 事后改标的累积记录
    public var lastLongTermEvalDay: Int?
    public var lastBehaviorEvalWeek: Int?
    public static func initial(profile: UserProfile) -> EngineSnapshot
}

public enum EngineRunner {
    /// 从头重放。rows 必须下标连续（缺失周期已占位）。
    public static func replay(rows: [FeatureRow], profile: UserProfile, seed: UInt64) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])
    /// 增量：在快照上推进一天。与 replay 的对应天逐位相同。
    public static func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, profile: UserProfile) -> DailyEngineOutput
}

public enum ModelEngine { public static let version = "2.0.0" }
```

### Storage 与 Ingestion 侧（消费方）

```swift
// Storage
public enum VitalsSchema { public enum V2: VersionedSchema { /* EngineStateRecord.payload: Data */ } }
extension VitalsStore {
    public func settlement(forCycle cycleID: CycleID) throws -> DailySettlementSnapshot?
    public func saveEngineSnapshot(_ data: Data, engineVersion: String, at: Date) throws
    public func loadEngineSnapshot() throws -> (data: Data, engineVersion: String)?
    public func ingest(appleDaily: AppleDailyRecord, fetchedAt: Date) throws -> IngestOutcome
    public func appleDailies(from: Date, to: Date) throws -> [AppleDailyRecord]
    public func importEnvelope(_ envelope: ExportEnvelope) throws -> ImportSummary
}

// VitalsCore（新增）
public struct AppleDailyRecord: Sendable, Equatable, Codable {
    public let cycleID: CycleID
    public let windowStart: Date; public let windowEnd: Date
    public let steps: Double?; public let walkingSpeed: Double?; public let vo2Max: Double?; public let standHours: Double?
    public let heartSampleCount: Int?
    public let fetchedAt: Date
}

// Ingestion
public enum FeatureRowBuilder {
    public static func rows(cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord], appleDailies: [CycleID: AppleDailyRecord], labels: [CycleID: Set<ContextLabel>]) -> [FeatureRow]
}
public actor EngineService {
    public init(store: VitalsStore, profile: UserProfile, seed: UInt64)
    /// 增量或全量：engineVersion 变化或 forceReplay 时全量重放，否则从快照推进到最新周期。
    public func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput?
}
```

---

## 起草期裁定（对起草者提出的待定问题的最终裁决）

本节是接口契约的**修订与补充**，与契约同等效力。起草者在「契约修订」里提出、并在这里被采纳的签名，以这里为准；被否决的，草稿必须改回。编号 R-任务号-序号。

### 周期模型（最重要，影响 Task 0/1/5/13/17 与阶段 1）

**R-1-1 采纳 WHOOP 官方模型，纠正规格 4.3 与阶段 1 的三处代码。** 2026-09-17 控制者独立核对 developer.whoop.com 三处原文：Sleep 文档 "the sleep activity that **starts** a Cycle"；Recovery 文档 "The Recovery represents how recovered the user is **for** this physiological cycle"；Sleep 文档 "Naps reduce the amount of sleep needed by a member for the **next** Cycle"。三处一致：

```
WHOOP 周期 N = [主睡眠 N 入睡 ─────────────────────────── 主睡眠 N+1 入睡)
                ├── 主睡眠 N ──┤├──── 白天 N（strain_N、steps_N 累积）────┤
                recovery_N 由主睡眠 N 算出，起床后 SCORED
```

- 清晨 08:00 的「进行中周期」就是今天这个周期：它的 recovery 是今早这份，它的主睡眠是昨夜那觉，它的 strain 今天才开始累积。**结算的对象是进行中周期**，不是刚闭合的周期。阶段 1 最终审查的「C1 修复」（取刚闭合周期）方向反了，会结算前天的 recovery。
- 「昨天的行为」= 上一个周期（N−1）的白天。协变量 z(strain_{t−1}) 用 `rows[t−1].strain`——契约不变。
- `FeatureRow` 的语义按 Task 1 草稿：`cycleStart` = 主睡眠入睡时刻；`strain`/`steps`/`walkingSpeed`/`standHours` 是本周期自己那个白天的（在本行 recovery **之后**）；`sleepOnset`/`sleepEnd` 是起始那觉；Apple 白天窗 = [sleepEnd, cycle.end)。日历锚点：夜间特征用 `cycleStart`，白天特征用 `sleepEnd`。
- **Task 0**（新增，见下）承接阶段 1 的纠正：`CycleSelection.latest(in:)`（按 start 取最新，不看开闭）、`DayBoundary.daytimeWindow(for:mainSleep:)` = [mainSleep.end, cycle.end ?? now)、`DayBoundary.mainSleep(for:recovery:in:)`（优先 `recovery.sleepID` 配对，否则取 |sleep.start − cycle.start| ≤ 30 分钟的非小睡）、编排器改用两者、规格 4.3 改写、`docs/field-validation.md` 第 0 项改写成「核实 WHOOP 模型」。
- 若实机第 0 项结果与文档相反（极不可能），只改三处：`FeatureRow` 注释与图、`precedingDaytimeStrain` 的偏移、Task 0 的三个函数。

**R-1-2** 规格没给数值的常量由**消费任务**在 `extension EngineParameters.X { }` 里裁定，每条带 `// 裁定值，规格未给：<理由>` 注释。规格给了数值的只在 Task 1 出现。Task 1 草稿已按此对齐命名空间，其余草稿删除重复声明。

**R-1-3 急性基线窗**：`rows[t−21...t−7]`（闭区间，15 个下标），**最少有效夜改为 10**（`EngineParameters.Baseline.minimumValidNights = 10`）。规格原文「最少有效夜 14」在 15 个下标里要求 ≥14 有效，按可穿戴常见的 10% 缺失率，基线约 45% 的日子不可用，属规格设计缺陷。规格 7.1 同步改。

**R-1-4** SWC 带：每 28 天用最近 60 日窗重算（Task 11 的读法）。带初版在下标 ≥ 28 可用。

**R-1-5** `Set<ContextLabel>` 的 JSON 字节序不要求稳定，只要求往返 `==`。

**R-1-6** `docs/field-validation.md` 由 Task 0 修改，Task 1 不碰。

**R-1-7** Task 1 补 `FeatureRow.adding(labels: Set<ContextLabel>) -> FeatureRow`（Task 14 用于并入急性层追加的标签）。

### 数值工具（Task 2）

**R-2-1** `Calendar.deterministic` 钉 ISO 8601 周（周一起，`firstWeekday = 2`，`minimumDaysInFirstWeek = 4`）。周报固定周日晚正好收整一周。
**R-2-2** 分布函数对非法参数返回 NaN 不崩溃。**Task 14 认领 NaN 检测**：任一 `DLMStep`/`FeatureDailyOutput` 出现非有限值时，该特征当日按缺失处理（状态回退到步前）、记 `Degradation("<key>.nonFinite")`，绝不传播。
**R-2-3** `studentTQuantile(_:df:)` 归 Task 2 定义，Task 12/14 消费。`SeededGenerator.nextUnitOpen()` 公开。
**R-2-4** ARCalibrator 预算：生产 `simulations = 10_000`、`maxLength = 480`、二分 20 轮；测试用 2_000 条。

### 折扣 DLM（Task 3）——六条契约修订全部采纳

**R-3-1** `processNoiseMultiplier` 放大的是过程噪声 W 而非整个 R，且只作用于第一块；实现为等效折扣 δ′ = δ/(δ + k(1−δ))。
**R-3-2** 方差更新用裁剪后的 z²。
**R-3-3** `regressionOnly` 下 n、S 不变。
**R-3-4** `regressionOnly` 的 y′ = y − Σ_{非回归块} F_bᵀa_b。
**R-3-5** 补公开初始化器 `DLMSpec.init(blocks:varianceDiscount:robustDF:residualClip:)`、`DLMObservation.init(value:regressors:indicator:phase:noiseMultiplier:)`（后四个有默认值）、`DLMStep` memberwise。`stateDimension` 为计算属性。
**R-3-6** 预测量与掩码无关；`.none` 与缺失同形（TRAVEL 日 `innovation`/`deviationFromLevel` 为 nil）。
**R-3-7** 维度不匹配一律 `precondition`（编程错误）。
**R-3-8** `DLMState.covariance` 是**观测尺度**的 C（已乘 S），Task 12/14 直接用 `covariance[i·dim+i]` 作方差。

### 特征模型（Task 4）

**R-4-1** 状态维度上限改为 **≤ 9**（sleepRHR + trend + regression(3) + fourier(2) = 9）。全局约束同步改。
**R-4-2** 常量去重：Task 1 的顶层与 `FeatureModel` 命名空间为准；Task 4 只在 `extension EngineParameters.FeatureModel` 补 `trendDiscount = 0.97`、`fourierDiscount = 0.99`、`initialDegreesOfFreedom = 1`、β 的 SD 补值、四个补的观测噪声（spo2 1.0 点、steps 2500 步、standHours 2.0 小时、sleepOnsetShift 1.0 小时）。
**R-4-3** RHR 的 β1′ N(0, 1.0²)、β2′ N(0, 1.0²) bpm/z，β3′ N(+0.55, 0.55²)；lnRMSSD 的 β3 N(0, 0.05²)。
**R-4-4** 趋势斜率先验 N(0, (水平 SD/56)²)；Fourier 系数先验中心 0、SD lnRMSSD 0.10、sleepRHR 2.0。
**R-4-5** warmup 为空时的宽先验按 Task 4 草稿的表；warmup 统计类特征先验 SD 下限 = 观测噪声 SD。
**R-4-6** lnRMSSD 第 15 个 SCORED 夜用前 14 夜均值替换先验均值：**Task 14 认领**——在第 15 个 SCORED 夜调用 `prior(for: .lnRMSSD, profile:, warmup: 前14夜)` 取新均值，只替换 `dlm.mean[0]`，协方差与 n、S 保留。
**R-4-7** 单位：`totalSleepTime` 特征以**分钟**为观测值（Task 6 的 `observationValue` 返回分钟，Task 4 的先验与噪声按分钟）；`sleepOnsetShift` 以**小时**为单位、**正午为零点**（23:00 → 11.0，00:30 → 12.5，Task 6 裁定），先验与噪声按小时。

### 协变量与滤波器（Task 5、6）

**R-5-1 契约修订**：`Regressors` 改为
```swift
public struct Regressors: Sendable, Equatable {
    public let values: [Double]?        // [z(strain_{t−1}), z(TST_t), bedtimeShift_t]；任一缺失则 nil
    public let indicator: Double        // 总能算出
    public let phase: Double?           // 有月经周期长度且 sex == .female 时非 nil
    public init(values: [Double]?, indicator: Double, phase: Double?)
}
public static func regressors(rows: [FeatureRow], at t: Int, profile: UserProfile) -> Regressors   // 不再返回 Optional
```
**R-5-2** 28 日中位入睡最少 14 夜；z 化最少 14 个值；历史窗不剔标签夜。
**R-5-3** 月经相位加 `profile.sex == .female` 守卫。
**R-6-1 契约修订**：`FeatureFilter.mask(key: FeatureKey, labels: Set<ContextLabel>, cusumFrozen: Bool) -> UpdateMask`，按键区分：
- TRAVEL → 所有特征 `.none`。
- TRAINING → 只有 `lnRMSSD`、`sleepRHR` 为 `.regressionOnly`，其余 `.all`。
- `cusumFrozen` → 生理特征（`lnRMSSD`、`sleepRHR`、`respiratoryRate`、`skinTemp`、`spo2`）`.regressionOnly`（无回归块的退化为不更新），行为特征与 `vo2Max`/`walkingSpeed` 不受影响。
- `regressors.values == nil` 且特征有回归块（`lnRMSSD`、`sleepRHR`）→ `.none`；其它特征照常用 `indicator`/`phase`。
**R-6-2** 硬件更换的**触发方**推迟到阶段 3（需要 WHOOP `/v2/user/measurement/body` 端点）；阶段 2 只实现状态与递减，`EngineRunner` 永不置位。记入计划末尾「推迟项」。

### 基线与急性层（Task 7、8、9、10）

**R-7-1** 基线窗剔除 EXOGENOUS、TRANSIENT_IMMUNE、**以及 TRAVEL**（旅行后偏离可持续 4–12 天，进窗会抬高基线）。
**R-7-2** 测试用递增序列而非常数序列；`validNights` 行级；t−21 < 0 返回 nil；皮温趋势各需 ≥14 个有效值。
**R-8-1** R3「回到带内」用 `inBandZ = 2.0 / 1.4826 ≈ 1.349`（与规格「典型范围 = 中位数 ± 2 MAD」一致），Task 1 常量改为此值。
**R-8-2** R3 改标范围 `clusterStartDay..<dayIndex`（半开：回带的那夜不标）。
**R-8-3** R1 的 REM 下降 ≥ 15 分钟、TST 缩短 ≥ 30 分钟才算（`remReductionMinimum = 900`、`tstReductionMinimum = 1800` 秒）。
**R-8-4 标签迟到的处理（Task 14 认领）**：当夜 verdict 为 `.exogenousSingleNight` 时，第 6 步 FeatureFilter 把该夜按**临时 EXOGENOUS** 掩码处理（HRV/RHR 视为缺失）；次夜 R1 确认后 `relabelDays[t−1]` 只影响后续的基线/SWC 窗口，不回溯重跑 DLM。R3 的回溯改标同理只进 `snapshot.relabels`，不撤销已做的 DLM 更新。这是确定性的、有文档的取舍。
**R-8-5** 热夜清零 `candidateStreak`；缺观测通道视为条件不成立；R3 要四通道齐全。
**R-9-1** 缺失夜不判越阈、不确认红、`alarmDay` 不动。EXOGENOUS 夜 Task 14 传 `residual: nil`。
**R-9-2** 校准前的起始阈值改为 **3.0**（Siegmund 近似下 k=0.5、ARL0=120 对应 h≈3.0；原 3.4 对应 180 天旧目标）。规格 7.1 同步改。
**R-9-3** 补 `CUSUMState.resetDetector()`；R3 撤销簇时 Task 14 调用它。
**R-9-4** 弱断言测试改为 5 个种子各 1000 夜、断言总越阈次数 ∈ [15, 60]。
**R-9-5** 未激活期不调用 `step`。
**R-10-1** 校准测试区间 [2.7, 3.5] 且 |ARL0 − 120| ≤ 2。
**R-10-2** 重校准节奏：首次 ≥56 夜时做一次；此后与长期层同节拍每 28 天做一次，且仅当新增 ≥30 个有效残差；残差跨缺失夜与剔除夜直接拼接；`.detectors` 重置保留校准，`.coldStart` 丢弃；种子固定用 replay 的 seed。
**R-10-3** `estimatePhi` 为 nil 时用 φ = 0 照常校准。两处 CUSUM 递推保持各自实现。

### SWC、长期层、行为层（Task 11、12、13）

**R-11-1** Task 11 的七条裁定全部采纳（最少 14 夜；建立窗滚动 `rows[t−28..<t]`；Kiviniemi 10 日窗最少 5 夜、连续下降按下标严格；重算失败保留旧带次日重试；重算当天用新带；`rolling7Mean` 带未建立时也给）。
**R-12-1 契约修订**：`LongTermChangeTest.evaluate(key: FeatureKey, state: DLMState, spec: DLMSpec, sampleCount56Days: Int, dayIndex: Int) -> LongTermFinding?`。函数内按特征定门槛：`vo2Max` 用总样本 n_total ≥ 4、MDC95_week = 2.77·SEM/√max(1, n_total/8)；`walkingSpeed`、`sleepRHR` 要求 n_total/8 ≥ 4。Task 14 传 56 天窗内该特征有效观测数。
**R-12-2** SRI 与 SBP 的 MCID 记为第二版，本阶段不做。
**R-13-1** 行为层只用最近 8 周；月份哑变量按「残差自由度 ≥ 2」加；参考先验（β 平坦、σ² Jeffreys）；睡眠中点 SD 用 `.sleepOnsetShift` 作 key 并加文档注释；中点按行自身时区算。夜班用户的 15:00 不连续点记入方法页（阶段 3）。`coldStart` 重置时 `scoredNights` 与 `daysSinceFirstScored` 都归零。

### 存储与接线（Task 15、16、17、18）

**R-15-1 迁移方案（控制者 2026-09-14 实测）**：同一个 `@Model` 类在 V1 与 V2 都列会抛 `NSInvalidArgumentException: Duplicate version checksums detected`（未捕获，app 启动即崩）。正确做法：`VitalsSchema.V1` 与 `V2` 各自**嵌套**一个 `@Model public final class EngineStateRecord`（实体名相同，V2 多 `payload: Data = Data()`），顶层 `public typealias EngineStateRecord = VitalsSchema.V2.EngineStateRecord`，其余四个模型两版共用同一个类。`MigrationPlan.stages = [.lightweight(fromVersion: V1.self, toVersion: V2.self)]`。真实迁移测试：V1 落盘 → V2 打开 → 记录在且 `payload == Data()`。
**R-15-2** 快照只写 `_snapshot` 一行；V1 的 mean/covariance/degreesOfFreedom/scale 四列成为遗留列，文档注释写明。
**R-15-3** `exportEnvelope()` 的 `schemaVersion` 跟随 VersionedSchema 的 major（V2 → 2），Task 15 把 ExportTests 的字面断言改为 2；导入器拒绝 schemaVersion > 当前 major。
**R-15-4** Task 15 补 `VitalsStore.appendEvents(_ entries: [(cycleID: String, kind: String, detail: Data, at: Date)]) throws`（单次 save）。
**R-15-5** 「widget 只读、不迁移」路径推迟到阶段 3（app/widget target 建立时）。记入推迟项。
**R-16-1 心率佩戴度量改为桶计数**：规格 4.4 的「<600 条 ≈ <10 小时」与 4.5 的「每 5 秒一条」矛盾。改为 `HKStatisticsCollectionQuery`（5 分钟桶，`.count`），`heartSampleCount` 语义改为**有心率样本的 5 分钟桶数**，佩戴充分阈值 **≥ 120 桶**（= 10 小时）。`DataQualityAssessor.minimumHeartSamples` 改名 `minimumHeartBuckets = 120`。规格 4.4 同步改。
**R-16-2** `standHours` 用 `appleStandTime` 分钟 ÷ 60 的连续值。
**R-16-3** `VitalsStore` 读取方法里 `compactMap { try? decode }` 改为解码失败时 `logger.error` 并跳过（不落 degraded 事件，不抛）。
**R-16-4** `HealthSummarising` 删除 `appleHeartSampleCount(on:)` 与 `steps(in:)`，改为 `appleDaily(for: CycleID, window: Range<Date>) async throws -> AppleDailyRecord`；数据质量用 `AppleDailyRecord.heartSampleCount`（桶数）判。Task 16 改协议与适配器，Task 17 改编排器消费。
**R-17-1** 引擎在 `writeSettlement` **之前**运行；`DailySettlement.contextLabels` 写 `output.labels`；引擎失败时仍写结算（labels 空）并落 degraded 事件。
**R-17-2** 重放时事件只为 `dayIndex > 上次 lastDayIndex` 的天写 `engineRun`/`finding`，另写一条 `engineReplay` 摘要（rows、from、to、reason）；用 `appendEvents` 批量。
**R-17-3** TRAINING 两夜：Task 17 的标签序列器对 row t 打 TRAINING 当 `strain[t−1] ≥ P90` **或** `strain[t−2] ≥ P90`（WHOOP 模型下分别是当夜与次夜）。P90 用 60 个周期、最少 14 个样本。
**R-17-4** `recovery.sleepID ≠ mainSleep.sleepID` 的 degraded 事件只对新处理的行记，由 `EngineService` 记。
**R-17-5** Task 17 使用 Task 15 的 `settlement(forCycle:)` 替换编排器里的 `latestSettlement()`（承接 I2）。
**R-18-1** Task 18 的五条裁定采纳（未知 kind 原样往返；结算以备份为准；不追加 import 事件；`feat(storage)`；条数随 Task 15）。`exportEnvelope()` 的 `engineVersion` 改为从 `_snapshot` 行读，无快照为空串；废弃 `VitalsSchema.engineVersion`。

### 推迟到阶段 3 的项（本阶段不做，必须在阶段 3 计划里认领）

- 硬件更换的触发（WHOOP body measurement 端点）。
- widget 只读、不迁移的容器打开路径。
- 月经周期相位的真实锚点（HealthKit menstrualFlow）；阶段 2 用 dayIndex 相位占位。
- 夜班用户的睡眠中点折返点、方法页文案。
- SRI 与 SBP 的长期层通道。

---

## 任务索引

每个任务的完整 TDD 步骤（失败测试 → 跑 → 实现 → 跑 → 提交）在下文各自章节。任务之间的依赖是线性的，按序号执行。

| # | 任务 | 包 | 规格 | 承接 |
|---|---|---|---|---|
| 0 | **周期模型纠正**：`CycleSelection.latest`、`DayBoundary.daytimeWindow`/`mainSleep`、编排器改用、规格 4.3 与实机清单第 0 项改写 | VitalsCore, WhoopClient, Ingestion, docs | 4.3 | R-1-1，隐患 3 |
| 1 | `ModelEngine` target、`FeatureRow`、`FeatureKey`、`EngineParameters`、周期对齐文档 | ModelEngine | 4.3, 5.2, 15 | 隐患 3 |
| 2 | `SeededGenerator`、`Calendar.deterministic`、`DeterministicStats` | ModelEngine | 11.1, 13 | — |
| 3 | `DiscountDLM`：块折扣、逆伽马方差、Student-t 稳健更新、缺失、部分更新 | ModelEngine | 5.1 | — |
| 4 | `FeatureModelSpecs`：状态布局、先验表、观测噪声初值 | ModelEngine | 5.1, 5.6 | — |
| 5 | `CovariateBuilder`：60 日 z 化、bedtimeShift、工作日、月经相位 | ModelEngine | 5.3 | — |
| 6 | `FeatureFilter`：标签掩码、噪声倍数、硬件更换、连续缺失 | ModelEngine | 5.2, 5.7 | — |
| 7 | `RobustBaseline`：t−21..t−7 median/MAD、皮温去趋势、典型范围 | ModelEngine | 7.1 | — |
| 8 | `AcuteRuleEngine`：R0–R4 状态机与事后改标 | ModelEngine | 7.1 | — |
| 9 | `UnivariateCUSUM`：k=0.5 单边、重置、冻结信号、红色确认 | ModelEngine | 7.1 | — |
| 10 | `ARCalibrator`：Yule-Walker φ、10⁴ 条模拟二分 h | ModelEngine | 7.1, 13 | — |
| 11 | `SWCBand`：0.5×SD、下限 0.06、7 日均值、Kiviniemi | ModelEngine | 5.5 | — |
| 12 | `LongTermChangeTest`：趋势块、8 周累计、MDC95/MCID | ModelEngine | 7.2 | — |
| 13 | `BehaviorTrendTest` + `ColdStartGate` | ModelEngine | 7.3, 7.5, 14 | — |
| 14 | `EngineRunner`：流水线、`EngineSnapshot`、重放确定性、增量 = 全量 | ModelEngine | 11.1, 13 | 隐患 2 |
| 15 | Storage V2：`payload`、迁移测试、`settlement(forCycle:)`、快照读写 | Storage | 11.1 | I2, 遗留 14 |
| 16 | `AppleDailyRecord` 持久化 + 心率样本数查询 + 降级事件 | VitalsCore, HealthKitSource, Storage | 4.4, 12 | I3, 隐患 1 |
| 17 | `FeatureRowBuilder` + `EngineService` + 接进 `SettlementCoordinator`（消费 `requiresReplay`） | Ingestion | 11.2, 11.4 | I1 |
| 18 | `importEnvelope`：导入器 + 黄金向量往返 | Storage | 11.1 | 第五节 |

