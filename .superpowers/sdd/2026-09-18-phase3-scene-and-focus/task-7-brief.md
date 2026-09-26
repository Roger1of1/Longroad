## Task 7：SceneEngine——活动识别与姿态映射

**目标**：规格 10.4 的三态识别（静坐 / 走路 / 运动 + 未知）、HR_base、运动结束判定、识别状态 → 五种姿态。

**Files**
- `Sources/SceneEngine/ActivityBucket.swift`、`ActivityState.swift`、`ActivityRecognizerState.swift`、`ActivityRecognizer.swift`、`Posture.swift`、`SessionOverride.swift`、`PostureMapper.swift`、`SceneConstants+Activity.swift`
- `Tests/SceneEngineTests/ActivityTests.swift`

**Interfaces**

Consumes：`StatusTier`（VitalsCore）。

Produces：
```swift
public struct ActivityBucket: Sendable, Equatable, Codable {
    public let start: Date                    // 5 分钟桶起点
    public let steps: Double?                 // 桶内步数和；nil = 无步数样本
    public let heartRate: Double?             // 桶内心率均值；nil = 无心率样本
    public init(start: Date, steps: Double?, heartRate: Double?)
}
public enum ActivityState: String, Sendable, Codable, CaseIterable { case unknown, sedentary, walking, exercising }
public struct ActivityRecognizerState: Sendable, Equatable, Codable {
    public var current: ActivityState
    public var candidate: ActivityState?; public var candidateBuckets: Int
    public var exitGraceRemaining: Int        // 桶数
    public var stateSince: Date?
    public var lastExerciseEnd: Date?
    public var lastHeartRateAt: Date?
    public static let initial: ActivityRecognizerState
}
public enum ActivityRecognizer {
    /// 白天基线：窗内 steps == 0 且有心率的桶的心率中位数；桶数 <windowMinimumBuckets 返回 nil（调用方逐级回退 14 → 7 天 → RHR+8）。
    public static func baseline(buckets: [ActivityBucket]) -> Double?
    public static func step(_ state: inout ActivityRecognizerState, bucket: ActivityBucket, baseline: Double, isIntermittentWorkout: Bool) -> ActivityState
    public static func hasExerciseEnded(_ state: ActivityRecognizerState, bucket: ActivityBucket, baseline: Double) -> Bool
}
public enum Posture: String, Sendable, Codable, CaseIterable { case standing, walking, reading, running, resting }
public enum SessionOverride: String, Sendable, Codable { case reading, walking, exercising }
public enum PostureMapper {
    public static func posture(activity: ActivityState, stateDuration: TimeInterval, exerciseRecovery e: Double, statusTier: StatusTier?, now: Date, habitualBedtime: Date?, session: SessionOverride?) -> Posture
}
```

**常量表（`SceneConstants.Activity`，规格 10.4、15）**

| 常量 | 值 |
|---|---|
| `bucketLength` | 5 min |
| `sedentary.maxSteps` / `.maxHRAboveBase` / `.enterBuckets` | 20 / +10 / 2 |
| `walking.minSteps` / `.maxHRAboveBase` / `.enterBuckets` / `.exitGraceBuckets` | 100 / +25 / 1 / 1 |
| `exercise.minSteps` / `.minHRAboveBase` / `.enterBuckets` / `.exitGraceBuckets` / `.intermittentExitGraceBuckets` | 650 / +30 / 2 / 1（5 min）/ 4（20 min） |
| `exercise.endHRAboveBase` / `.endMaxSteps` | +15 / 100 |
| `intermittentSports` | {golf, tennis, ballSports…按 HKWorkoutActivityType 名} |
| `intermittentStopMinimum` / `intermittentStopsRequired` / `intermittentWindow` | 3 min / 2 / 20 min（由调用方从锻炼记录判定，传 `isIntermittentWorkout`） |
| `unknownAfterNoHR` | 15 min（3 桶） |
| `baseline.windowDays` / `.fallbackWindowDays` / `.windowMinimumBuckets` / `.rhrFallbackOffset` | 14 / 7 / **裁定** 24（≥2 小时静止桶）/ +8 bpm |
| `posture.standingBelowSedentary` | 10 min |
| `posture.restingRecoveryThreshold` / `.restingBeforeBedtime` | E > 0.1 / 30 min |
| `validation.exerciseRecall` / `.falsePerDay` | ≥0.90 / ≤1（实机核对目标，不是代码常量） |

**核心规则**
- 每桶：若最近 15 分钟无心率 → unknown（不改 candidate）。否则按优先级 运动 > 走路 > 静坐 评估"满足条件的最高态"；与 `candidate` 相同则计数 +1，达到 enterBuckets 进入；不同则重置 candidate。当前态条件不满足且没有更高态 → 消耗 exitGrace，用尽后回到上一层（运动 → 走路若走路条件成立，否则静坐若成立，否则保持）。慢走 20–100 步/5 min 保持上一态。
- 运动的心率条件"≥ base+30 持续 ≥2 桶"用 candidate 计数天然满足。
- `hasExerciseEnded`：current == .exercising 且桶 HR < base+15 且 steps < 100，且已满宽限。
- 姿态表：session 覆盖优先（reading → reading，walking → walking，exercising → running）；unknown 或静坐 <10 min → standing；sedentary → reading，除非 e > 0.1 或 tier == .recover 或 now ≥ bedtime − 30 min → resting；walking → walking；exercising → running。

**测试清单**（每条断言状态序列与转换时刻）
- `读书 60 分钟：0 步、HR_base±5 → 第 2 桶进入静坐` —。
- `走路：110 步/分、+15 bpm → 第 1 桶进入走路` —。
- `跑步：170 步/分、+50 bpm，结束后回落 → 运动，5 分钟宽限收尾` — `hasExerciseEnded` 时刻。
- `骑车：0 步、+35 bpm 持续 2 桶 → 运动` — 无步数路径。
- `高尔夫：3 分走 / 2 分停交替 2 小时、+15 bpm → 全程走路不抖动` — 桶级平均 ≥100 步。
- `高尔夫标记为断续时收尾宽限 20 分钟` —。
- `慢走 20–100 步/5 min 保持上一态` —。
- `15 分钟无心率 → 未知，恢复后需重新进入` —。
- `HR_base 取静止桶中位数、桶不足回 nil` —。
- `姿态表全 10 行` — 参数化。
- `会话覆盖优先于识别` —。
- `识别状态 Codable 往返与两次运行逐位相同` —。

**变异验证**
1. 把静坐 enterBuckets 改为 1 → "第 2 桶进入静坐"红。
2. 把优先级改为 走路 > 运动 → "跑步"序列红。

**提交信息**：`feat(scene): 手机端活动识别（三态 + 未知、白天基线、运动收尾）与姿态映射`

---

