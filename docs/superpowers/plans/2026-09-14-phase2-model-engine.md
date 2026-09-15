# 阶段 2：模型与检测 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 建一个纯值语义、确定性、可从原始观测重放到任意日期的 `ModelEngine` 包，实现规格第 5 节的个体化状态模型与第 7 节的三层变化检测，并把它接进阶段 1 的结算编排器。

**Architecture:** `ModelEngine` 只依赖 `VitalsCore`，不 import SwiftData 与 HealthKit。输入是按周期排列的 `[FeatureRow]`（每日特征行），输出是每日 `DailyEngineOutput` 与可序列化的 `EngineSnapshot`。同一序列两次重放得到逐位相同的结果。`Ingestion` 层负责从存储的原始观测构建特征行、驱动引擎、把快照与发现落库。

**Tech Stack:** Swift 6.2 严格并发，Swift Testing，纯 Swift 矩阵运算（状态维 ≤ 8，不引入 Accelerate），自带可播种 PRNG（xoshiro256**）。

## Global Constraints

以下约束对每个任务都成立，不在单个任务里重复。阶段 1 的全局约束继续有效（见 `docs/superpowers/plans/2026-09-12-phase1-data-foundation.md` 的 Global Constraints），这里只列新增与加强的。

- **`ModelEngine` 不得 import SwiftData、HealthKit、os（日志由调用方做）。** 只依赖 `Foundation` 与 `VitalsCore`。
- **确定性是硬约束。** 引擎内禁止 `Date()`、`Date.now`、`SystemRandomNumberGenerator`、`Task` 并发、`Dictionary` 无序遍历影响结果的写法（遍历前必须按键排序）。所有随机性走 `SeededGenerator`（xoshiro256**），种子由调用方传入。
- **日历确定性。** 引擎内所有日历运算用 `Calendar.deterministic(offset:)`（gregorian、`Locale(identifier: "en_US_POSIX")`、时区取 `FeatureRow.timezoneOffset`），不用 `Calendar.current`。
- **时间用周期序号，不用日历日。** 引擎内"第 t 天"是 `FeatureRow` 数组下标；跨天窗口（如 t−21..t−7）按下标取，缺失周期由调用方在构建行时用 `FeatureRow.missing(cycleID:date:)` 占位，保证下标连续。
- **公开类型全部 `Sendable` + `Equatable`；需要持久化的加 `Codable`。** 引擎状态类型（`*State`、`EngineSnapshot`）必须 `Codable`，且编解码往返后 `==` 成立。
- **常量集中在 `EngineParameters`**，每个常量带规格章节号、来源与日期注释。任务里不得散落魔法数字。
- **数值稳定性。** 协方差更新用 Joseph 形式；矩阵求逆只对 1×1 标量（观测是一维的，`Q` 是标量）；协方差对称化 `C = (C + Cᵀ)/2` 在每次更新后做。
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

## 任务索引

每个任务的完整 TDD 步骤（失败测试 → 跑 → 实现 → 跑 → 提交）在下文各自章节。任务之间的依赖是线性的，按序号执行。

| # | 任务 | 包 | 规格 | 承接 |
|---|---|---|---|---|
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

