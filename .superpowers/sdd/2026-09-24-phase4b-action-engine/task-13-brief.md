## Task 13：ActionEngine 包——动作库、触发源判定、偏离量、参数、冷启动开放

**目标**：规格 8.1、8.2（候选条件与参数列）、8.4 落成纯函数：给定截至今天的逐日输入，确定性地给出今天成立的触发源、每个源的偏离量（审计用）、不可评估的源、急性是否激活、动作参数、冷启动是否开放。本任务不做选择。

**Files**
- `Package.swift`（`ActionEngine` product 与 target，依赖 VitalsCore、ModelEngine、AgeEngine、FocusSession；`ActionEngineTests` 依赖 ActionEngine、ModelEngine、AgeEngine、FocusSession、VitalsCore、TestSupport）
- `project.yml`（app 的 products 加 `ActionEngine`；`DualVitalsKit-Package` scheme 测试列表加 `ActionEngineTests`，注释里的「15 个 testTarget」改 16；跑 xcodegen）
- `Sources/ActionEngine/`：`ActionEngine.swift`、`ActionConstants.swift`、`ActionConstants+Triggers.swift`、`ActionConstants+Parameters.swift`、`ActionConstants+ColdStart.swift`、`ActionID.swift`、`ActionCadence.swift`、`ActionCarrier.swift`、`ActionEntry.swift`、`ActionLibrary.swift`、`TriggerSource.swift`、`ActionParameters.swift`、`SleepNight.swift`、`EngineSlice.swift`、`ActionDay.swift`、`TriggerThresholds.swift`、`TriggerContext.swift`、`TriggerQuantities.swift`、`TriggerEvaluation.swift`、`TriggerEvaluator.swift`、`TriggerEvaluator+Derived.swift`、`ActionParameterCalculator.swift`、`ActionColdStart.swift`、`CircularMinutes.swift`、`AdoptionOutcome.swift`
- `Tests/ActionEngineTests/`（夹具：`ActionDayFixtures.swift` 造连续 dayIndex 的序列）

**Interfaces**

Consumes：`DailyEngineOutput.{activeLayers, labels, acuteIsYellow, cusumIsRed, band, kiviniemiTrigger, features, behaviorFindings, longTermFindings}`、`BandPosition`、`FeatureKey`、`ActiveLayers`、`ContextLabel.pausesActionTriggerCounting`、`MicrolifeConverter.{stepsYears(steps:ageYears:), sleepYears(totalSleepTime:), stepsTermYears, sleepTermYears}`（后两个只在 R-A1 的钉住测试里用）、`AgeParameters.Microlife.{Steps, Sleep}`、`AgeParameters.Metric.VO2Max.staleAfterDays`、`DeterministicStats.{percentile, median}`。P90 的分位 0.9 在 `ActionConstants.Triggers` 里另写一份（`ActionEngine` 不依赖 Ingestion），与 `ContextLabelSequencer.strainPercentile` 的相等由 Task 16 的常量相等测试钉住。

Produces：
```swift
public enum ActionEngine { public static let version = "1.0.0"; public static let libraryTag = "actions-v1" }
public enum ActionID: String, Sendable, Codable, CaseIterable, Hashable {
    case walk = "A", bedtime = "B", extraSleep = "C", easyDay = "D", hold = "E", weeklyAerobic = "W"
}
public enum ActionCadence: String, Sendable, Codable { case daily, weekly }
public enum ActionCarrier: String, Sendable, Codable { case sessionWalks, slopeAndRhythm, morningLine, eveningLine, weeklyDigest }
public struct ActionEntry: Sendable, Equatable {
    public let id: ActionID
    public let cadence: ActionCadence
    public let carriers: [ActionCarrier]          // 规格 8.2 载体表
    public let templates: [String]                // ≥ 2；占位符 {N} {X} {M}；E 的模板是空串（空行）
}
public enum ActionLibrary {
    public static let v1: [ActionEntry]           // 按 ActionID.allCases
    public static func entry(_ id: ActionID) -> ActionEntry
    /// E 巩固句：按昨日被采纳的动作选句（R-A17），每个 ≥ 2 句。
    public static let consolidation: [ActionID: [String]]
}
public enum TriggerSource: String, Sendable, Codable, CaseIterable, Hashable {
    case acute                                     // 只做限制，不映射动作
    case stepsDrift, behaviorAge, microlifeDip     // → A
    case lateOnset                                 // → B
    case sleepDebt                                 // → C
    case hrvBelowBand, hrvDailyDrop, consecutiveHardDays   // → D
    case aerobicDecline, vo2Stale                  // → W（只在周选择里评估）
    public var action: ActionID? { get }
}
public struct ActionParameters: Sendable, Equatable, Codable {
    public let walkMinutes: Int?                   // A：N
    public let bedtimeMinuteOfDay: Int?            // B：X，当地钟点分钟，30 的倍数，[0, 1440)
    public let extraSleepMinutes: Int?             // C：M，10 的倍数
    public static let none: ActionParameters
}
public struct SleepNight: Sendable, Equatable, Codable {
    public let onset: Date
    public let end: Date
    public let timezoneOffset: TimeInterval
    public let totalSleepTime: TimeInterval?
    public let sleepNeeded: TimeInterval?
    public var localOnsetMinute: Int { get }       // 按本记录自己的偏移（TRAVEL 时即目的地钟点）
    public var localMidpointMinute: Int { get }
}
public struct EngineSlice: Sendable, Equatable, Codable {
    public let activeLayers: ActiveLayers
    public let acuteIsYellow: Bool
    public let cusumIsRed: Bool
    public let band: BandPosition
    public let kiviniemiTrigger: Bool
    public let lnRMSSDDeviation: Double?
    public let hasLnRMSSDObservation: Bool         // D 的冷启动门数它
    public let stepsDecline: Bool                  // behaviorFindings 含 .steps
    public let aerobicDeclines: [FeatureKey]       // longTermFindings 中 vo2Max / walkingSpeed 且未好转，按 FeatureKey.allCases 序
    public init(output: DailyEngineOutput)
}
public struct ActionDay: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int                       // 引擎行下标（DailyEngineOutput.dayIndex），连续
    public let labels: Set<ContextLabel>           // 有效标签，已并入事后改标
    public let isProvisional: Bool
    public let engine: EngineSlice?
    public let yesterdaySteps: Double?             // 周期 N−1 的 Apple 白天
    public let lastNight: SleepNight?              // 周期 N 的主睡眠
    public let precedingDayStrain: Double?         // 周期 N−1 自己白天的 strain
    public let microlives: Double?
    public let microlivesEvaluable: Bool
}
public struct TriggerThresholds: Sendable, Equatable, Codable {
    public var behaviorAgeYears: Double            // θ₂，规格 1.5（表口径，R-A1）
    public var microlifeMargin: Double             // m₃，规格 1.0 微生命
    public static let spec: TriggerThresholds
}
public struct TriggerContext: Sendable, Equatable {
    public let ageYears: Double
    public let daysSinceFirstScored: Int           // 与 ActiveLayers 同一钟（EngineService.firstScoredDayIndex）
    public let scoredNights: Int
    public let hrvNights: Int                      // 有 ln rMSSD 观测的夜
    public let thresholds: TriggerThresholds
    public let revisedTransientDays: Set<Int>      // 被 R3 改标 TRANSIENT_IMMUNE 的 dayIndex
    public init(...)
}
public struct TriggerQuantities: Sendable, Equatable, Codable {
    public var behaviorTableYears: Double?
    public var microlifeMean7: Double?
    public var microlifeMedian60: Double?
    public var onsetDeviationMinutes: Double?
    public var sleepDebtMinutes: Double?
    public var lnRMSSDDeviation: Double?
    public var strainP90: Double?
    public var typicalSteps: Double?
}
public struct TriggerEvaluation: Sendable, Equatable, Codable {
    public let sources: [TriggerSource]            // 成立的，按 allCases 序；不含 aerobicDecline / vo2Stale
    public let notEvaluable: [TriggerSource]
    public let acuteActive: Bool
    public let countedDay: Bool                    // 今天是否派生触发的计数日
    public let quantities: TriggerQuantities
}
public enum TriggerEvaluator {
    /// history：严格早于 today 的日子（任意顺序，函数内按 dayIndex 排序）。
    public static func evaluate(today: ActionDay, history: [ActionDay], context: TriggerContext) -> TriggerEvaluation
    public static func behaviorTableYears(steps: Double?, totalSleepTime: TimeInterval?, ageYears: Double) -> Double?
    public static func isCountedDay(_ day: ActionDay) -> Bool
    public static func behaviorAgeActive(today: ActionDay, history: [ActionDay], threshold: Double, ageYears: Double) -> Bool?
    public static func microlifeDipActive(today: ActionDay, history: [ActionDay], margin: Double) -> Bool?
    public static func isAcuteActive(today: ActionDay, history: [ActionDay], revised: Set<Int>) -> Bool
}
public enum ActionParameterCalculator {
    public static func walkMinutes(today: ActionDay, history: [ActionDay], ageYears: Double, scoredNights: Int) -> Int
    public static func bedtime(today: ActionDay, history: [ActionDay]) -> Int?
    public static func extraSleep(lastNight: SleepNight) -> Int?
}
public enum ActionColdStart {
    public static func isOpen(_ action: ActionID, daysSinceFirstScored: Int, hrvNights: Int, longTermActive: Bool, source: TriggerSource?) -> Bool
}
public enum CircularMinutes {
    public static func median(_ minutes: [Int]) -> Int?                 // 环形中位，与 CovariateBuilder 同算法
    public static func signedDifference(_ a: Int, from b: Int) -> Int   // (−720, 720]
}
public enum AdoptionOutcome: String, Sendable, Codable { case adopted, notAdopted, unassessable }
```

**规则 A：触发源判定表**（t = 今天的 dayIndex；「窗」一律按 dayIndex）

| 源 | 成立 | 不可评估 |
|---|---|---|
| acute（限制） | `engine.acuteIsYellow`，或 ∃ s ∈ [t−6, t]：`cusumIsRed(s)` ∧ s ∉ `revisedTransientDays`（R-A16） | 今天无 `engine` → 按不激活，`notEvaluable` 记 `.acute` |
| stepsDrift | ∃ s ∈ [t−6, t]：`engine(s).stepsDecline`（R-A14） | — |
| behaviorAge（触发 2） | 今天是计数日 ∧ Y_t ≥ θ₂ ∧ 上一个计数日的 Y ≥ θ₂ | 今天 Y 缺 |
| microlifeDip（触发 3） | 今天是计数日 ∧ mean7 < median60 − m₃ | mean7 的样本 < 5 或 median60 的样本 < 28 |
| lateOnset | `CircularMinutes.signedDifference(onset_t, from: 环形中位(onset, [t−60, t−1]))` > 60（R-A8） | 窗内有入睡的夜 < 14，或今晚主睡眠缺 |
| sleepDebt | `sleepNeeded − TST ≥ 30 min` ∧ TRAVEL ∉ labels（规格 8.1 禁忌） | 任一缺 |
| hrvBelowBand | `band == .below` | `band == .unavailable` |
| hrvDailyDrop | `kiviniemiTrigger` ∧ `lnRMSSDDeviation ≤ −0.23`（R-A5） | deviation 缺 |
| consecutiveHardDays | `precedingDayStrain(t) ≥ P90` ∧ `precedingDayStrain(t−1) ≥ P90`（R-A6） | P90 样本 < 14，或 t−1 不在历史里，或任一 strain 缺 |

- **计数日**（规格 8.1 禁忌「计数器暂停而非清零」）：有 `ActionDay`、`labels ∩ {TRAVEL, TRAINING, EXOGENOUS, TRANSIENT_IMMUNE}` 为空（即 `ContextLabel.pausesActionTriggerCounting`）、且该触发要的输入齐（触发 2：Y；触发 3：`microlives` 且 `microlivesEvaluable`）。非计数日既不推进也不清零：触发 2 的「上一个计数日」跨过它往前找；触发 3 的 7 日窗跳过它往前补。往前找的上限：触发 2 的上一个计数日距今 ≤ 14 天（与规格 12「连续缺失 > 14 天重置检测器」同尺度，超出视为断链）；触发 3 的 mean7 取 [t−13, t] 里最近 7 个计数日（≥ 5 个）；median60 取 [t−59, t] 里的全部计数日（≥ 28 个）。暂停日当天两个派生触发都不成立。
- Y_t = `stepsYears(yesterdaySteps, age)` + `sleepYears(lastNight.totalSleepTime)`，任一缺为 nil。≥ 60 岁的步数节点平移沿用 AgeEngine（`over60Shift`），不另写。
- P90 = `DeterministicStats.percentile` 于 {`precedingDayStrain(s)` : s ∈ [t−59, t]}（= 周期 t−60…t−1 的 strain，恰是 `ContextLabelSequencer.strainPercentile90(rows:at:t)` 的窗），分位 0.9。

**规则 B：参数**

| 参数 | 公式 | 取不到时 |
|---|---|---|
| N（A） | `scoredNights < 90` → 25；否则 gap = target − median(`yesterdaySteps`，[t−27, t] 非 TRAVEL，≥ 14 个)，target = age < 60 ? 8,000 : 6,000；N = clamp(⌈gap / 100 / 5⌉ × 5, 15, 45)，gap ≤ 0 → 15（R-A7） | 样本不足 → 25 |
| X（B） | mid = 环形中位(`localMidpointMinute`，[t−59, t] 的主睡眠)；T = 中位 TST（同窗，有 TST 的夜）；X = 最近 30 分钟格(mid − T/2 + 30)，并列取早，mod 1440（R-A10） | 窗内 < 14 夜 → nil（B 不可出） |
| M（C） | raw = (sleepNeeded − TST) / 60；M = clamp(四舍五入到 10(raw), 30, 90) | 任一缺 → nil |

TRAVEL：X 的中位数按每夜自己的当地钟点算、X 按当地钟点给，因此跨时区后 X 自然落在目的地钟点（规格 8.1「按目的地时区的个人中位入睡时刻计算」）；不给 C（源已排除）。

**规则 C：冷启动开放**（规格 8.4、14；`daysSinceFirstScored` 与 `ActiveLayers` 同一钟）

| 动作 | 开放 |
|---|---|
| E | 恒开 |
| A、B、C | `daysSinceFirstScored ≥ 42`（第 6 周；派生触发同日起用） |
| D | `hrvNights ≥ 19`（「HRV 基线 ≥ 3 周，约 19 有效夜」；实际还要 SWC 带或急性层有输出） |
| W（vo2Stale） | `daysSinceFirstScored ≥ 84`（第 12 周） |
| W（aerobicDecline） | `activeLayers.longTerm`（第 27 周） |

**测试清单**
- `动作库：六条齐、原始值为规格字母、每条 ≥ 2 措辞、节奏与载体与规格 8.2 载体表一致`
- `源 → 动作映射与规格 8.3 第一层一致（acute 不映射）`
- `acute：当夜黄、7 天内红算激活；第 8 天不算；红夜被 R3 改标后不算`
- `stepsDrift：步数行为发现当天起 7 天有效，第 8 天失效`
- `behaviorAge 表口径黄金值：4,000 步 + 睡 7 h = 2.2；5,000 步 + 睡 5 h = 2.4；65 岁 3,000 步 + 睡 7 h = 1.1（节点平移 −2,000）`
- `R-A1 钉住：r·w 加权口径中心集合上界 0.99、最宽角 1.17，都 < 1.5`
- `behaviorAge：连续两个计数日 ≥ θ 成立；中间夹 TRAINING / TRAVEL / EXOGENOUS / TRANSIENT_IMMUNE 日暂停不清零；夹一个 < θ 的计数日清零；上一个计数日远于 14 天断链`
- `派生触发：暂停日当天不成立（LATE、WEEKEND、LUTEAL 不暂停）`
- `microlifeDip：7 个计数可评估日均值 < 60 日中位 − 1.0 成立；TRAVEL 日不入窗；样本不足不可评估`
- `窗口按 dayIndex 取：缺结算的日子不让 60 日窗跨出 60 天`
- `lateOnset：晚 70 分钟成立；早 90 分钟不成立；跨午夜（中位 23:40、昨夜 00:50）按环形差 70 分钟`
- `环形中位与 CovariateBuilder.medianSleepOnsetSecondsOfDay 在同一组夜上同一数`
- `sleepDebt：差 30 分钟成立、29 不成立；TRAVEL 夜不成立；sleepNeeded 缺不可评估`
- `hrvBelowBand / hrvDailyDrop：带下成立；Kiviniemi 且 d = −0.25 成立；Kiviniemi 但 d = −0.20 不成立（规格 6.5）`
- `consecutiveHardDays：前两个白天都 ≥ P90 成立、只一个不成立；P90 样本 < 14 不可评估`
- `N 黄金值：打分夜 89 → 25；中位 5,200 → 30；8,500 → 15；2,000 → 45；≥ 60 岁目标 6,000`
- `X 黄金值：中点中位 03:15、TST 中位 7 h 20 min → 00:05 → 00:00（并列取早的格另测 23:45 → 23:30）；TRAVEL 夜按各自当地钟点`
- `M 黄金值：44 → 40；45 → 50；130 → 90；30 → 30`
- `冷启动开放：第 41 天 A/B/C 关、第 42 天开；D 看 HRV 夜 18 / 19；W 两个开放点`
- `偏离量随判定一并给出；不可评估的源进 notEvaluable、不进 sources`
- `ActionDay / TriggerEvaluation Codable 往返 ==`

**变异验证**
1. Y 改用 r·w 加权（`stepsTermYears + sleepTermYears`）→ 「behaviorAge 表口径黄金值」红。
2. 暂停日清零计数（而非跳过）→ 「中间夹 TRAINING … 暂停不清零」红。
3. 去掉 hrvDailyDrop 的 d ≤ −0.23 条件 → 「Kiviniemi 但 d = −0.20 不成立」红。

**提交信息**：`feat(action): 动作引擎包——动作库 v1、触发源判定与偏离量、N / X / M 参数、冷启动开放（触发 2 用表岁当量）`

---

