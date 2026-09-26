## Task 10：实验生命周期与回写个人节奏默认值；周任务运行器

**目标**：规格 9.2–9.4 的「何时下结论」与「结论回写成个人节奏默认值」。前 12 个月 p 固定（不做结局自适应）；结论只用来**停止随机化并固定赢家**，这在任意时刻有效的置信序列下是允许的可选停止。

**规则**
- 周任务：每个 ISO 周（`WeekIndex`，周一起）第一次结算成功后跑一次；读全部单元 → `ExperimentAnalyzer.analyze` → 落 `experimentAnalysis` 事件 → `ExperimentLifecycle.advance` → 状态存 SharedDefaults `"experiment.lifecycle"`，并落 `experimentLifecycle` 事件（只在模式变化时）。
- **下结论**（每个因子，只看主结局）：状态为 helps 或 noDifferenceOrHarm、n ≥ 60、未 decaying，**连续两次周分析同号**（抗单周抖动）→ 结论：helps → `fixedHigh`，noDifferenceOrHarm → `fixedLow`。中间任一周不满足即清零计数。
- **一年期限**：首个随机化单元起满 365 天仍未结论的因子 → `tableDefault`（看不出差别，回到表），不再随机。
- **每档节奏的解析**（开始会话与没有实验时都走它）：用户覆盖（设置页 `RhythmOverrides[tier]`）优先；否则从表节奏出发，走动因子已结论则走动分钟替换为赢家，间隔因子已结论则读段分钟替换为赢家。回写**不写进**用户的 `RhythmOverrides`，保持「用户亲手改的」与「实验得出的」可区分。
- 已结论的因子不再复评（没有新随机化数据）；第二版的自适应（规格 9.4）不在本计划。
- 实验关闭（`experimentEnabled == false`）：计划全跳过，生命周期冻结（不推进、不回写）。
- 方法页正文（`MethodsContent` 的实验段）按 Task 9 的功效表更新；三态只在方法页（规格 9.3），不进画面。

**Files**
- `Sources/Experiment/ExperimentLifecycle.swift`、`PersonalRhythm.swift`
- `Sources/AppCore/WeeklyJobRunner.swift`（新）、`ExperimentAnalysisJob.swift`（新）、`TriggerHub.swift`（结算后 `runDue()`）、`MethodsContent.swift`、组合根（`rhythmForTier` 改走 `PersonalRhythm.resolve`；`ExperimentUnitService.lifecycle` 读状态）

**Interfaces**

Consumes：Task 9 `ExperimentAnalysis`、`FactorState`；Task 8 `ExperimentUnitService`、`VitalsStore.experimentUnits(from:to:)`；`WeekIndex`、`SharedDefaults`、`RhythmOverrides`、`Rhythm.standard(for:)`。

Produces：
```swift
public struct ExperimentLifecycleState: Sendable, Equatable, Codable {
    public var startedAt: Date?                                // 首个随机化单元的 plannedStart
    public var modes: [ExperimentFactor: FactorMode]          // 缺键 = randomized
    public var streak: [ExperimentFactor: Int]                 // 带号：+n 连续 helps，−n 连续 noDifferenceOrHarm
    public var concludedAt: [ExperimentFactor: Date]
    public var lastAnalyzedWeek: Int?
    public static let initial: ExperimentLifecycleState
}
public enum ExperimentLifecycle {
    public static let requiredStreak = 2
    public static let horizonDays = 365
    public static func advance(_ state: ExperimentLifecycleState, analysis: ExperimentAnalysis, weekIndex: Int, now: Date) -> ExperimentLifecycleState
}
public enum PersonalRhythm {
    public static func resolve(tier: StatusTier?, userOverrides: RhythmOverrides, modes: [ExperimentFactor: FactorMode]) -> Rhythm
}
// AppCore
public protocol WeeklyJob: Sendable {
    var id: String { get }
    var everyWeeks: Int { get }           // 1 = 每周；4 = 每四周
    func run(weekIndex: Int) async throws
}
public actor WeeklyJobRunner {
    public init(defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar)
    public func register(_ job: any WeeklyJob)
    /// 每个作业：本周序号 − 上次成功序号 ≥ everyWeeks 才跑；成功才记（失败下次结算补跑）；锁屏静默退出沿用 TriggerHub 的判定。
    public func runDue() async
}
public struct ExperimentAnalysisJob: WeeklyJob { /* id "experimentAnalysis"，everyWeeks 1 */ }
```

**测试清单**
- `连续两周同号才结论；中间一周 observing 计数清零`
- `n < 60 的结论态不计入`
- `decaying 的因子不结论`
- `结论后该因子固定、另一因子继续随机`
- `走动因子赢 10：四档走动都为 10，读段保留表值`
- `用户覆盖优先于实验结论`
- `满 365 天未结论 → tableDefault，不再随机`
- `实验关闭：计划跳过、状态冻结`
- `周任务每周只跑一次（同周多次结算幂等）`
- `周任务失败或锁屏时，下次结算补跑`
- `experimentAnalysis 事件可解码为 ExperimentAnalysis`
- `生命周期状态 Codable 往返；缺键解出初值`

**变异验证**：1. `requiredStreak` 改 1 → 第一条红。2. 解析顺序把结论放在用户覆盖之前 → 「用户覆盖优先」红。

**提交信息**：`feat(experiment): 实验生命周期——连续两周同号且不衰减才结论，赢家回写为个人节奏默认值，一年未结论回表；周任务运行器`

---

