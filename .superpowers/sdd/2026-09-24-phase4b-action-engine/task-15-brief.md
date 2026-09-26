## Task 15：采纳判定与派生触发的健康期校准

**目标**：规格 8.2 的「采纳信号（被动）」与 8.1 的「派生触发的健康期触发率目标 ≤ 1 次 / 30 天，用用户自身前 60 天数据回放校准」，都是对历史的事后判定，纯函数。

**Files**
- `Sources/ActionEngine/`：`ActionConstants+Adoption.swift`、`ActionConstants+Calibration.swift`、`ActionAdoption.swift`、`AdoptionWindow.swift`、`AdoptionJudge.swift`、`CalibrationOutcome.swift`、`GridPoint.swift`、`TriggerCalibrationRun.swift`、`TriggerCalibrationState.swift`、`TriggerCalibrator.swift`
- `Tests/ActionEngineTests/`

**Interfaces**

Consumes：Task 13 的 `ActionDay`、`TriggerEvaluator.{isCountedDay, behaviorAgeActive, microlifeDipActive, isAcuteActive}`、`SleepNight`、`AdoptionOutcome`；Task 14 的 `DailyActionDecision`；`WorkoutRecord.{sport, duration, zoneDurations, lowIntensityFraction, highIntensitySeconds}`。

Produces：
```swift
public struct ActionAdoption: Sendable, Equatable, Codable {
    public let cycleID: String?                    // 日动作
    public let weekIndex: Int?                     // W
    public let action: ActionID
    public let outcome: AdoptionOutcome
    public let evidence: [String: Double]          // 判据用到的量（键排序后编码）
    public let evaluatedAt: Date
}
public enum AdoptionWindow: Sendable, Equatable { case closesAt(Date), nextMainSleep }
public enum AdoptionJudge {
    public static func window(for decision: DailyActionDecision, calendar: Calendar) -> AdoptionWindow?   // E 为 nil
    public static func walk(minutes n: Int, adoptedWalkMinutes: Double, stepsWindowToday: Double?, stepsWindowYesterday: Double?) -> AdoptionOutcome
    public static func bedtime(targetMinuteOfDay x: Int, nextNight: SleepNight?) -> AdoptionOutcome
    public static func extraSleep(minutes m: Int, lastNight: SleepNight, nextNight: SleepNight?) -> AdoptionOutcome
    public static func easyDay(workouts: [WorkoutRecord]) -> AdoptionOutcome
    public static func weeklyAerobic(workouts: [WorkoutRecord], vo2SampleDates: [Date], window: DateInterval) -> AdoptionOutcome
}
public enum CalibrationOutcome: String, Sendable, Codable { case calibrated, cappedAtStrictest, insufficientData }
public struct GridPoint: Sendable, Equatable, Codable { public let source: TriggerSource; public let value: Double; public let episodes: Int; public let countedDays: Int }
public struct TriggerCalibrationRun: Sendable, Equatable, Codable {
    public let firstScoredDayIndex: Int
    public let window: ClosedRange<Int>            // [first, first + 59]
    public let grid: [GridPoint]
    public let chosen: TriggerThresholds
    public let outcomes: [TriggerSource: CalibrationOutcome]   // behaviorAge、microlifeDip
}
public struct TriggerCalibrationState: Sendable, Equatable, Codable {
    public var firstScoredDayIndex: Int?           // 校准所依据的首个打分日；nil = 未校准
    public var thresholds: TriggerThresholds
    public var outcomes: [TriggerSource: CalibrationOutcome]
    public static let initial: TriggerCalibrationState        // thresholds = .spec
}
public enum TriggerCalibrator {
    public static func isDue(state: TriggerCalibrationState, firstScoredDayIndex: Int?, todayDayIndex: Int) -> Bool
    public static func calibrate(days: [ActionDay], firstScoredDayIndex: Int, ageYears: Double, revised: Set<Int>) -> (state: TriggerCalibrationState, run: TriggerCalibrationRun)
    /// 计数日上的上升沿数：非计数日与急性激活日跳过（不断开一段）。
    public static func episodes(_ activeOnCountedDays: [Bool]) -> Int
}
```

**规则 A：采纳判据**（规格 8.2「采纳信号」列与载体表）

| 动作 | 窗口关闭 | 采纳 | 不可判 |
|---|---|---|---|
| A | 决定当地日 20:00 + 2 h | 会话日：该日读书会话里 `walkAdopted` 的走动段分钟 ≥ N；否则（或会话不够）：该日 12:00–20:00 步数 ≥ 前一日同时段 + 100 N（两条任一成立即采纳） | 无会话且任一时段步数缺 |
| B | 次一个主睡眠出现 | 次夜入睡（当地钟点）早于 X + 15 分钟（环形差 < 15） | 次夜无主睡眠 |
| C | 次一个主睡眠出现 | 次夜 TST ≥ 昨夜 TST + 0.6 M | 任一 TST 缺 |
| D | 决定当地日 24:00 + 2 h | 当日无锻炼 → 采纳（规格原文）；有锻炼且全部带区间：合计 zone 1–2 占比 ≥ 0.7 且 zone 4–5 < 300 s | 有锻炼但缺区间（见附录 B 第 3 条：Apple 区间在 Xcode 27 前为空、WHOOP 锻炼未入库） |
| W | 送达 + 7 天 | 窗内 ≥ 1 次户外走 / 跑 / 徒步 ≥ 20 分钟，且窗内 ≥ 1 个合格 VO2 max 样本（规格「同时产生 VO2 max 观测」）；区间在时再查「≥ 15 分钟 zone 4 以上」 | HealthKit 读不到 |

**规则 B：校准**（R-A13）
- 时机：`isDue` ⇔ 首个打分日已知 ∧ today ≥ first + 60 ∧ `state.firstScoredDayIndex != first`（没校准过，或重新冷启动后首个打分日变了）。
- 窗口：dayIndex ∈ [first, first + 59]，只用这 60 天（之后的数据不影响结果）；阈值用于判断「成立」，冷启动的第 42 天门**不**用于校准（要的是这 60 天里触发会有多频繁）。
- 计数日：`isCountedDay` ∧ 非急性激活。率 = 上升沿 × 30 / 计数日数（按该触发可评估的计数日）。
- 网格：θ₂ ∈ {1.5, 2.0, 2.5, 3.0, 3.5}（3.5 = 短睡 + ≤ 4,000 步，表口径的最大值）；m₃ ∈ {1.0, 1.25, 1.5, 2.0}。各触发独立取满足率 ≤ 1 的**最小**值（最灵敏）；全超 → 取最严值、`cappedAtStrictest`；可评估计数日 < 30 → 保持规格值、`insufficientData`。
- 结果：`TriggerCalibrationState` 存 App Group，`TriggerCalibrationRun` 落事件（Task 16）。

**测试清单**
- `A：会话日已采纳走动分钟 ≥ N → adopted；不足但 12:00–20:00 步数达标 → adopted`
- `A：无会话且步数缺 → unassessable`
- `B：次夜入睡早于 X + 15 分钟（X = 00:00 时 23:50 算早、00:20 算晚）`
- `C：次夜 TST ≥ 昨夜 + 0.6 M；次夜无记录时窗口未关`
- `D：无锻炼 → adopted；占比 0.75 且 zone 4–5 200 s → adopted；有锻炼缺区间 → unassessable`
- `W：窗内户外走 25 分钟且有合格样本 → adopted；只有锻炼没有样本 → notAdopted`
- `窗口关闭时刻：A 20:00 + 2 h、D 24:00 + 2 h、B/C 下一个主睡眠、W 送达 + 7 天、E 无窗口`
- `校准：率 = 上升沿 × 30 / 计数日；暂停日与急性激活日不进分母、不断开一段`
- `校准：取满足 ≤ 1 / 30 的最小网格值`
- `校准：全网格都超 → 最严值 + cappedAtStrictest`
- `校准：可评估计数日 < 30 → 规格值 + insufficientData（触发 3 前 28 天不可评估是常态）`
- `校准时机：第 59 天不跑、第 60 天跑、同一首个打分日不重跑、首个打分日变了重跑`
- `校准只看首 60 天：第 61 天以后的数据改了结果不变`
- `ActionAdoption / TriggerCalibrationState / TriggerCalibrationRun Codable 往返；State 缺键解出 initial`

**变异验证**
1. 取满足目标的**最大**网格值 → 「取满足 ≤ 1 / 30 的最小网格值」红。
2. 急性激活日进分母 → 「暂停日与急性激活日不进分母」红。

**提交信息**：`feat(action): 采纳判据（A 会话 / 步数、B 入睡、C 睡长、D 强度、W 户外有氧）与派生触发的前 60 天一次性校准`

---

