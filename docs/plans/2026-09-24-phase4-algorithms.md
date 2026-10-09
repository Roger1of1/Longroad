# 阶段 4（算法部分）：节奏实验、δ 重选、起步先验、跨源一致性、公共假日、通知决策 实现计划（精简简报格式）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. 本计划只给签名、规则与测试名，**不给代码**；实现者自己写。每个任务先写测试再写实现（红 → 绿），完成后跑本任务的变异验证再提交。

**Goal:** 把规格第 9 节（个人随机化实验）做成一个纯值语义的 `Experiment` 包加非 UI 接线；补齐规格 5.1 / 5.6 / 5.7 / 4.4 / 5.2 / 7.4 里阶段 2、3 留下的算法缺口：δ_level 第 12 周重选、warmup 先验裁定、硬件更换触发、跨源静息心率一致性、公共假日、通知的决策逻辑；并认领阶段 3 承接清单里属于算法、尚未落地的各项。

**Architecture:** 新包 `Experiment` → {Foundation, VitalsCore, FocusSession}，不 import SwiftData / HealthKit / os；随机化用计数器式确定性伪随机，分析是单元表的纯函数。`ModelEngine` 三次小版本（2.4.0 假日 → 2.5.0 硬件更换 → 2.6.0 δ 重选；2.2.0 已被 2026-09-24 采纳的回放推荐组合占用——确认层次要通道门、行为层去月份项，见 `docs/replay-results.md` 第 9 节；2.3.0 已被同日采纳的「R4 热夜的皮温不计入门」占用，见同文第 10 节；本计划的版本号因此两次各顺延一位），每次都保证「增量 = 全量」与检查点续跑逐位相同。通知决策是 `AppCore` 里的纯函数加一个协调器 actor，调度仍经现有 `NotificationScheduling`。**不写任何视图**；需要 UI 的地方只留数据入口（例如 `segmentRated`）。

**Tech Stack:** Swift 6.2 严格并发，Swift Testing（含 `Attachment` 记录回放报告），SwiftData V4（加一张表），xcodegen。

**范围（2026-09-24，Roger：「完全毛坯房，你把背后算法搞好我们再搞 UI 设计」）：** 只做算法与非 UI 接线；不做 UI、不做手表端、不做运动专注的手表收尾。

| 委托项 | 落点 |
|---|---|
| 1 个人随机化实验（臂、随机化、结局、分析、结论、回写） | Task 7–10 |
| 2 第 12 周 δ_level 重选（含快照布局与版本） | Task 5 |
| 3 其余四个特征的 warmup 先验中心 | Task 2（裁定：接受宽先验，用测试钉住理由） |
| 4 每周跨源静息心率一致性 → 抑制 RHR 通知 | Task 6（检查）、Task 12（抑制） |
| 5 公共假日 | Task 3 |
| 6 承接清单里属于算法、尚未认领的其它项 | Task 1、4、11 + 下文「承接清单逐条判断」 |
| 7 通知调度的算法部分 | Task 12 |

**范围外但属于规格第 17 节阶段 4 的算法：ActionEngine（规格第 8 节：触发、动作库、选择、反习惯化、措辞轮换）。** 本计划的委托没有列它。它是字幕行与周通知「一件事」的来源；Task 12 只给它留 `WeeklyActionCandidate?` 输入口（缺省 nil）。建议单独成计划，或按工作流缓存规则**追加**为 Task 13 起的任务（只能追加、不能插入）。

---

## Global Constraints

阶段 1–3 的全局约束继续有效（三份计划的 Global Constraints）。本阶段新增与加强：

- **依赖边界**：`Experiment` → {Foundation, VitalsCore, FocusSession}。`AppCore` 新增依赖 `Experiment`。`Storage` 仍只依赖 VitalsCore（实验单元以不透明 JSON 存，Storage 不 import Experiment）。widget target 不链接 `Experiment`。
- **确定性**：`Experiment` 包内禁止 `Date()`、`Calendar.current`、`TimeZone.current`、系统随机数、`Hasher`（进程间种子不同）、`Task`。随机化只经 `ArmRandomizer`（SplitMix64 计数器式）。字典遍历前按键排序；单元按 `(plannedStart, sessionID, readingIndex)` 排序后再分析。
- **引擎版本纪律**：每个改 ModelEngine 数值或快照布局的任务各升一次 minor，并写一条「新版本在旧输入上与旧版本逐位相同」的测试（只对改动触及不到的输入成立的那部分）。`FeatureRow` 加字段必须同步 `FeatureRowDigest`（`Mirror` 覆盖测试会先红）并换摘要域前缀。
- **快照与输出的布局变更**：新字段一律可选或带 `decodeIfPresent` 缺省；旧 JSON 必须能解。版本号变化已让 `EngineService` 全量重放一次，缺省值只为「解得开」。
- **常量集中**：`EngineParameters`（引擎）、`ExperimentConstants`（实验）、`AppCoreConstants.Notification` / `.Weekly`（通知）、`SceneConstants.Forecast.Calibration`（已存在）、`CrossSourceRHRCheck`（静态常量）。每条带规格章节号、来源与日期；规格没给数值的加 `// 裁定值，规格未给：<理由>`，并进文末「需要真实数据校准的参数清单」。
- **公开类型** `Sendable` + `Equatable`；持久化与进事件日志的加 `Codable`，往返后 `==`。事件 `detail` 一律 `.sortedKeys` + 日期 `.secondsSince1970`。
- **禁用 API**（沿用）：`try!`、强制解包、`print()`、`DispatchQueue`、`@Published`/`@StateObject`/`@ObservedObject`/`@EnvironmentObject`、手改 `.pbxproj`、`@Attribute(.unique)`。
- **测试命令**：包 `swift test --no-parallel`；app target 只有 Task 12 的通知类别注册，`xcodebuild build` 零 warning 即可。慢测试（回放、零假设模拟）打 `.tags(.slow)`，但仍在默认测试集里跑。
- **浮点断言** `isApproximatelyEqual`，容差显式写出；蒙特卡洛断言写明样本量与 3 倍标准误的来由。
- **审查节奏**：地基闸（Task 5 后）+ 风险名单（Task 5、8、9、12）+ 收口闸（Task 12 后），见文末。实现者每个任务自测 + 变异验证。

### 命名与版本

| 项 | 值 |
|---|---|
| `ModelEngine.version` | 起点 `"2.3.0"`（2026-09-24 回放推荐组合 2.2.0 与「R4 热夜的皮温不计入门」2.3.0，均已合入）→ `"2.4.0"`（Task 3）→ `"2.5.0"`（Task 4）→ `"2.6.0"`（Task 5） |
| `FeatureRowDigest.domain` | `…v2`（Task 3，`isWorkday`）→ `…v3`（Task 4，`hardwareChanged`） |
| `Experiment.version` / 协议标签 | `"1.0.0"` / `"rhythm-2x2-v1"`（写进 `FocusSessionState.experimentArm`） |
| `FocusSession.version` | `"3.2.0"`（Task 8：每对节奏） |
| `SceneEngine.version` | `"3.2.0"`（Task 11：校准参数注入） |
| Storage schema | `VitalsSchema.V4`（加 `ExperimentUnitRecord`；V3 → V4 轻量迁移；schema 标记 4.0.0） |
| 新事件种类 | `"discountReselection"`、`"crossSourceRHR"`、`"experimentAnalysis"`、`"experimentLifecycle"`、`"forecastLabel"`、`"forecastCalibration"`、`"notificationSent"`、`"notificationScheduled"`、`"notificationRevised"`、`"notificationFeedback"` |
| 新 degraded key | `holiday.yearNotCovered`（reason `"<区域>:<年>"`）、`engine.hardwareChange` |
| SharedDefaults 新键 | `"experiment.lifecycle"`、`"forecast.calibration"`、`"weeklyJobs.lastWeek.<jobID>"`、`"notification.readiness"` |

### 承接清单逐条判断（`docs/history/phase3-carryover.md` 与阶段 3 计划的推迟项）

| 条目 | 判断 |
|---|---|
| 一、1–8、10 | 阶段 3 已落地（Task 1、2、10、11、12），不再提 |
| 一、9 长期层与行为层误报率回放 | **Task 1**（合成零假设）；真实数据回放由 Mac 分析工具那一路用 Task 1 的 `FindingRateReport` 出报告 |
| 二、δ_level 第 12 周重选 | **Task 5** |
| 二、warmup 先验中心 | **Task 2**：裁定接受宽先验（定量理由 + 测试钉住） |
| 二、`Degradation.missing` 淹没 | 已落地（`Degradation` 注释：只对打分夜的夜间五键发，占位/未打分夜一条 `night.unscored`） |
| 二、引擎失败时质量上限 `partial` | 已落地（`SettlementCoordinator` R-17-1） |
| 二、开放周期 `updated_at` 是否随 strain 变 | 不是算法：归实机第 0 项；Mac 工具从 `RawObservation` 历史核对（校准清单第 14 条） |
| 二、观测噪声独立重估 | 阶段 3 裁定不做，维持；Mac 工具核对（清单第 15 条） |
| 二、`RobustBaseline` 只算 RHR 的入口 | 已落地（`BaselineOptions.channels`） |
| 二、7 天升级限流归推送层 | **Task 12** |
| 三、`menstrualCycleLengthDays` ∞ / ≤ 0 | 已由 `UserProfileBuilder`（20–45 天之外归 nil）挡住；`UserProfile.init` 只在测试里直接构造，不再改 |
| 三、TRAINING 当夜 strain 取法不一致 | 不做：结算 t 时 `rows[t−1]` 已闭合，`previousCycle` 与 `rows[t−1]` 读同一条周期记录，缺周期时两边同为 nil，没有可复现的数值差异。Mac 工具核对（清单第 16 条），出现差异再开 |
| 三、公共假日 | **Task 3** |
| 三、`ingest(recovery:)` 观测时刻语义 | 推迟：数据层命名问题，不影响任何数值（阶段 2 已用 `recoveries(forCycles:)` 绕开） |
| 三、跨源 RHR 一致性 | **Task 6** |
| 三、`importEnvelope` rollback 分支无测试 | Task 8 动导出信封时顺手补一条 |
| 三、硬件更换触发 | **Task 4**（手动日期触发；自动检测不做，理由见任务） |
| 三、夜班折返文案；SRI / SBP 长期通道 | 阶段 3 已裁定（方法页 / 第二版），维持 |
| 阶段 3 附录 A：精神预报自评校准「例程阶段 4」 | **Task 11** |
| 规格 4.2「Apple 日间 RHR 只确认不触发的急性旁证」 | 不做：规格 7.1 的规则集没有给它任何规则，加一条会改变急性判定与已校准的误报率。Task 6 把日间 RHR 落进 `AppleDailyRecord`，数据在，规则等 7.4 的 PPV 数据再裁 |
| `StateBlock.fourier` 旋转形式 vs 回归形式（阶段 3 Task 2 疑虑项） | 不做：会改变所有女性序列的数值，目前没有数据判断哪种更好 |

---

## 接口契约总览

各任务 Produces 的签名是唯一真相；后续任务的 Consumes 逐字引用。

| 类型 | 定义于 | 消费于 |
|---|---|---|
| `FindingRates`、`FindingRateReport`、`EngineParameters.Reporting` | Task 1 | Task 12、Mac 工具 |
| `HolidayCalendar`、`DayKind`、`HolidaySource`、`HolidayRegion`、`LabelInputs.nextDayIsRestDay`、`FeatureRow.isWorkday` | Task 3 | Task 7、9 |
| `FeatureRow.hardwareChanged`、`ProfileSettings.whoopHardwareChanges`、`EngineParameters.hardwareChangeFeatureKeys` | Task 4 | Task 5 |
| `DiscountSelectionState`、`ShadowFilter`、`DiscountReselector`、`DiscountChoice`、`DiscountReselection`、`FeatureModelSpecs.spec(for:profile:levelDiscount:)` | Task 5 | Mac 工具 |
| `AppleDailyRecord.restingHeartRate`、`CrossSourceRHRDay`、`CrossSourceRHRStatus`、`CrossSourceRHRCheck` | Task 6 | Task 12 |
| `ExperimentFactor`、`RhythmArm`、`ArmRandomizer`、`ExperimentContext`、`FactorMode`、`SkipReason`、`ExperimentUnit`、`SessionPlan`、`ExperimentPlanner`、`SegmentHeartRate`、`RatingAttribution`、`UnitEligibility` | Task 7 | Task 8–10 |
| `ExperimentUnitRecord`、`ExperimentUnitSnapshot`、`VitalsSchema.V4`、`FocusEvent.start(…rhythms:…experimentTag:)`、`FocusSessionState.pairRhythms`、`ExperimentPlanning`、`ExperimentUnitService` | Task 8 | Task 9–12 |
| `ExperimentAnalyzer`、`ExperimentAnalysis`、`OutcomeAnalysis`、`FactorEstimate`、`FactorState`、`ConfidenceSequence`、`DayClusteredHAC` | Task 9 | Task 10 |
| `ExperimentLifecycleState`、`ExperimentLifecycle`、`PersonalRhythm`、`WeeklyJob`、`WeeklyJobRunner` | Task 10 | Task 11、12 |
| `ForecastLabel`、`ForecastCalibrationState`、`ForecastCalibrator` | Task 11 | — |
| `AcutePushPolicy`、`WeeklyDigestPolicy`、`DetectorTightening`、`NotificationRecord`、`NotificationFacts`、`NotificationCoordinator`、`DailyEngineOutput.cusumThreshold` | Task 12 | — |

## 任务索引

| # | 任务 | 包 / target | 规格 | 预计测试 |
|---|---|---|---|---|
| 1 | 误报率回放：合成零假设序列上三层的年发生率（推送前置） | ModelEngine | 7.4, 13 | 8 |
| 2 | warmup 先验：裁定接受宽先验，测试钉住理由 | ModelEngine, AgeEngine（测试） | 5.6 | 6 |
| 3 | 公共假日：静态表、休息日、WEEKEND 与工作日二值项（2.4.0） | VitalsCore, ModelEngine, Ingestion | 5.1, 5.2 | 16 |
| 4 | 硬件更换触发（2.5.0） | ModelEngine, Ingestion | 5.7 | 8 |
| 5 | δ_level 第 12 周重选（2.6.0） | ModelEngine, Ingestion | 5.1, 14 | 15 |
| 6 | 跨源静息心率一致性与「设备不一致」 | VitalsCore, HealthKitSource, Ingestion | 4.2, 4.4, 12 | 13 |
| 7 | Experiment 包：臂、随机化、会话计划、段级结局、合格判定 | Experiment | 9.2 | 16 |
| 8 | 实验数据通路：Storage V4、每对节奏、单元入库、自评归属、迟到补填 | Storage, FocusSession, AppCore | 9.2, 10.5 | 19 |
| 9 | 实验分析：中心化回归、按日 Newey–West、置信序列、三态、非平稳、次要结局 | Experiment | 9.3, 13 | 23 |
| 10 | 实验生命周期与回写个人节奏默认值；周任务运行器 | Experiment, AppCore | 9.2–9.4 | 12 |
| 11 | 精神预报自评校准 | SceneEngine, AppCore | 10.3 | 12 |
| 12 | 通知决策：急性事件与升级限流、周报选题、抑制、PPV 收紧 | AppCore, ModelEngine, App/ | 7.1, 7.4, 4.4, 12 | 28 |
| | **合计** | | | **176** |

依赖：1、2 独立；3 → 4 → 5（同一条引擎版本线，按序）；6 独立（Task 12 用）；7 → 8 → 9 → 10；11 依赖 10 的周任务运行器与 8 的自评入口；12 依赖 1、6、10。建议执行顺序即序号。

与并行的「90 天回填 + Mac 分析工具」那一路可能在 `HealthKitSource.appleDaily`、`SettlementCoordinator`、`EngineService.init` 上冲突：本计划在这三处只加字段、加可选参数（带缺省），冲突按字段合并。

---

## Task 1：误报率回放——长期层、行为层与急性红色在合成零假设序列上的年发生率

> **已完成：见 EngineReplayLab 与 docs/replay-results.md。**（2026-09-23 / 24）回放实验室（`Sources/EngineReplayLab`、
> `Sources/EngineReplayCLI`、`Tests/EngineReplayLabTests`）在约 300 人年的合成人群上量了三层的年发生率、感染 / 疫苗 / 慢变化的检出与
> 反事实，比本任务设想的 AR(1) 零假设序列更全（含饮酒、训练、出行、月经、季节、缺失与 WHOOP 周期延长）；推荐组合经控制者裁定已进
> ModelEngine 2.2.0，并用生产引擎重跑复核（报告第 9 节）；同日「R4 热夜的皮温不计入门」进 2.3.0（报告第 10 节）。下文的原设计保留作记录，**不再执行**。Task 12 引用的两样东西随 Task 12 落地：
> `EngineParameters.Reporting.findingDedupDays`（56 天，值与理由照下文）；「用户自身 8 周回放」的报告由 `dv-inspect`（第 3 节引擎全量重放
> 已给出红色事件年化与门挡下的夜）承担，不另写 `FindingRateReport`。

**目标**：规格 13「回放测试」与 7.4 误报预算的落点（承接 #9，阶段 3 计划指定为阶段 4 第一个任务）。在没有任何真实变化的合成序列上跑完整引擎，数三层的年发生率并钉住预算；同一计数口径公开给 Mac 分析工具在 Roger 的真实数据上用。

**Files**
- `Sources/ModelEngine/FindingRateReport.swift`（新）、`Sources/ModelEngine/EngineParameters+Reporting.swift`（新）
- `Tests/ModelEngineTests/Support/NullSeriesGenerator.swift`（新，测试支撑）、`Tests/ModelEngineTests/FindingRateReplayTests.swift`（新）
- `docs/field-validation.md`（加一项：真实数据回放报告，Mac 工具出）

**Interfaces**

Consumes：`EngineRunner.replay(rows:profile:seed:calibrationSimulations:anchor:)`、`DailyEngineOutput.{dayIndex, activeLayers, longTermFindings, behaviorFindings, cusumIsRed}`、`LongTermFinding.{key, isImprovement}`、`BehaviorFinding.key`、`FeatureRow.init(...)`。

Produces：
```swift
extension EngineParameters {
    public enum Reporting {
        /// 同层同键同方向在这么多天内的重复发现算一条（与 Task 12 周报去重同一常量）。裁定值，规格未给：两个长期层评估窗（4 周）的跨度。
        public static let findingDedupDays: Int = 56
        public static let daysPerYear: Double = 365.25
    }
}
public struct FindingRates: Sendable, Equatable, Codable {
    public let longTermEvaluatedDays: Int      // activeLayers.longTerm 为真的天数
    public let behaviorEvaluatedDays: Int
    public let acuteEvaluatedDays: Int         // activeLayers.acuteCUSUM
    public let longTermEvents: Int             // 去重后
    public let behaviorEvents: Int
    public let acuteReds: Int                  // cusumIsRed 的夜数（不去重：推送层的事件分段在 Task 12）
    public let longTermByKey: [FeatureKey: Int]
    public let behaviorByKey: [FeatureKey: Int]
    public var longTermPerYear: Double? { get }    // 评估天数 0 → nil
    public var behaviorPerYear: Double? { get }
    public var acuteRedsPerYear: Double? { get }
}
public enum FindingRateReport {
    public static func rates(outputs: [DailyEngineOutput], dedupDays: Int = EngineParameters.Reporting.findingDedupDays) -> FindingRates
}
// 测试支撑（不进产品模块）
enum NullSeriesGenerator {
    static func rows(days: Int, phi: Double, missingRate: Double, seed: UInt64, start: Date) -> [FeatureRow]
}
```

**规则**
- 去重：按 `dayIndex` 升序扫描；同一 `(层, 键, 方向)` 与上一条被计入的发现相差 ≤ `dedupDays` 天不再计。行为层方向恒为「下降」。
- 零假设序列：五个夜间通道 = 常数水平 + AR(1) 残差（边际 SD 取规格 5.6 观测噪声初值：ln rMSSD 0.15、RHR 2.0、RR 1.0、皮温 0.3，SpO2 取 0.5），φ 同一值；VO2 max 每 7 天一条、SD 1.2；步速每日、SD 0.08；步数 8,000 + 工作日 +800、SD 2,500 独立；TST 420 分钟、SD 33、同 φ；入睡 23:00 ± 30 分钟；strain 独立。缺失按 `missingRate` 完全随机（夜间四字段置未打分、Apple 字段置 nil）。标签全空（不给 R0 上调阈值 = 对误报保守的一侧）。
- 预算（规格 7.4）：长期 ≤ 2/年、行为 ≤ 4/年、急性确认红 ≤ 3/年（ARL0 120 天 ≈ 3.04/年）。
- 模拟规模：3 年（1,096 天）× 8 个种子 × φ ∈ {0, 0.3, 0.6}；`calibrationSimulations: 2_000`（10⁴ 让套件多跑约半分钟；h 的模拟误差由急性断言 ≤ 3.5/年吸收）。
- **预算不达标的处理**：本任务不调任何检测器阈值。φ ∈ {0, 0.3} 任一层超预算即停在地基闸裁定；Task 12 的该层 `readiness` 默认关。

**测试清单**
- `rates 按 activeLayers 数评估天数` — 手工构造输出。
- `长期层同键同方向 56 天内只算一条` — 且反方向另算。
- `零假设 φ = 0：8 种子均值长期 ≤ 2、行为 ≤ 4、急性红 ≤ 3.5（每年）`
- `零假设 φ = 0.3：同上`
- `零假设 φ = 0.6：急性红 ≤ 3.5；长期与行为只记录`（用 `Attachment` 把三层年率写进测试报告，同时写进 `docs/field-validation.md` 的记录格）
- `10% 完全随机缺失不改变 φ = 0.3 的结论`
- `注入式阶跃：睡眠 RHR +4 bpm 持续 10 夜，在阶跃后 7 夜内出确认红`（规格 13 检出延迟）
- `注入式缓降：VO2 max 8 周线性 −3，在第一个可评估的 4 周节拍被长期层记为恶化`

**变异验证**
1. `dedupDays` 传 0 → 去重测试红。
2. 临时把 `LongTermChangeTest` 的 MCID 门去掉 → φ = 0 预算测试红（证明测试有牙齿；验证后恢复）。

**提交信息**：`test(engine): 零假设回放——合成 AR(1) 序列上长期层、行为层、急性红的年发生率钉住误报预算；FindingRateReport 供真实数据回放`

---

## Task 2：warmup 先验——裁定「接受宽先验」，用测试钉住理由

**目标**：规格 5.6 的四个起步先验中心（RHR 前 7 夜中位数、VO2 max 前 3 次均值、步速前 4 周均值、呼吸率前 14 夜中位数）在滤波器里是**冗余**的，明文裁定不实现，并把理由变成会红的测试，而不是一句注释。

**裁定与定量理由**
- 局部水平、δ ≈ 1 时，N 个观测后先验中心在后验均值里的权重 w_N = (σ²/s₀²) / (N + σ²/s₀²)；δ < 1 只会让它衰减得更快。宽先验 s₀ 与观测噪声 σ 取现值（`fallbackPrior`、观测噪声初值）：
  | 特征 | s₀ / σ | 规格窗口 N | w_N |
  |---|---|---|---|
  | 睡眠 RHR | 15 / 2.0 bpm | 7 夜 | 0.25% |
  | 呼吸率 | 3 / 1.0 rpm | 14 夜 | 0.79% |
  | VO2 max | 12 / 1.2 | 3 次 | 0.33% |
  | 步速 | 0.5 / 0.08 m/s | 28 天 | 0.09% |
- 所以到规格窗口结束时，宽先验下的后验水平已经等于「窗口内观测的稳健平均」，也就是规格想要的中心；此时再用窗口统计量替换中心等于把同一批数据用两次。
- 规格的窗口真正保护的是「窗口内别用这个水平」。这件事已由各消费方的门控做到：年龄引擎校准门 RHR ≥ 21 夜（≥ 7）、VO2 max ≥ 3 次、步速 ≥ 4 周；急性层用滞后稳健基线不读 DLM；DLM 呼吸率水平没有下游消费方。
- 唯一的残余差别是趋势块的斜率先验 SD（= 水平 SD / 56，宽先验下大 3 倍）。长期层第 27 周才启用，那时斜率后验早被数据主导（测试钉住）。
- lnRMSSD 第 15 夜替换保留（已实现、无害），不再推广到其它特征。

**Files**
- `Tests/ModelEngineTests/WarmupPriorRulingTests.swift`（新）、`Tests/AgeEngineTests/CalibrationGateCoversWarmupTests.swift`（新）
- `Sources/ModelEngine/FeatureModelSpecs.swift`、`EngineSnapshot.swift`（只改注释：写明裁定与本任务测试名）
- 规格 5.6「其他特征」表加一列「实现」：宽先验 + 门控等价（指向本任务）；`docs/history/phase3-carryover.md` 该条标「阶段 4 Task 2 裁定」

**Interfaces**

Consumes：`FeatureModelSpecs.prior(for:profile:warmup:)`、`FeatureFilter.step(_:key:spec:row:regressors:cusumFrozen:)`、`DLMState.init(prior:covariance:degreesOfFreedom:scale:)`、`EngineParameters.FeatureModel.{sleepRHRWarmupNights, vo2MaxWarmupCount, walkingSpeedWarmupDays, respiratoryRateWarmupNights, fallbackPrior(for:)}`、`AgeParameters` 的校准门计数。Produces：无（只加测试与注释）。

**测试清单**（「平移」= 用同协方差、中心平移的 `DLMState` 起跑，同一观测序列）
- `睡眠 RHR：先验中心平移 10 bpm，第 7 夜水平差 < 0.3 bpm`（即 w < 3%）
- `呼吸率：先验中心平移 3 rpm，第 14 夜水平差 < 0.09 rpm`
- `VO2 max：先验中心平移 10，第 3 次估计后水平差 < 0.3`
- `步速：先验中心平移 0.3 m/s，第 28 天水平差 < 0.009 m/s`
- `趋势斜率先验 SD 宽 3 倍，第 182 天后验斜率相对差 < 1%`
- `年龄引擎校准门计数不小于对应 warmup 窗口`（常量交叉核对，AgeEngineTests）

**变异验证**：把 `fallbackPrior(.sleepRHR).sd` 临时改成 1 → 第一条红。

**提交信息**：`test(engine): warmup 先验裁定为接受宽先验——规格窗口结束时先验中心权重 <1%，消费方门控覆盖窗口`

---

## Task 3：公共假日——静态表、休息日判定、WEEKEND 与工作日二值项（ModelEngine 2.4.0）

**目标**：规格 5.2「WEEKEND = 周五、周六夜及公共假日」与 5.1「工作日 / 非工作日二值项」同源于一张按地区的静态休息日表（不联网）；`ContextLabel.weekend` 注释声称的公共假日从此成真。

**Files**
- `Sources/VitalsCore/HolidayCalendar.swift`（新）、`Sources/VitalsCore/Resources/Holidays.json`（新）、`Package.swift`（VitalsCore 加 `resources: [.process("Resources")]`）
- `Sources/VitalsCore/ContextLabeler.swift`（`LabelInputs.nextDayIsRestDay`；`isWeekend` 改判）、`ContextLabel.swift`（注释）
- `Sources/ModelEngine/FeatureRow.swift`（`isWorkday`）、`CovariateBuilder.swift`（`workdayIndicator` 读它）、`ModelEngine.swift`（2.4.0）
- `Sources/Ingestion/HolidayRegion.swift`（新）、`FeatureRowBuilder.swift`、`ContextLabelSequencer.swift`、`FeatureRowDigest.swift`（域 v2）、`EngineService.swift`（取日历、落 degraded）

**Interfaces**

Consumes：`FeatureRow.nightAnchorDate(calendar:)`、`Calendar.deterministic(offset:)`、`LifeTableRegion.resolve(settings:locale:available:)`、`ProfileSettings.lifeTableRegion`、`VitalsStore.latestDegradationReason(key:)`。

Produces：
```swift
// VitalsCore
public enum DayKind: String, Sendable, Codable { case workday, restDay }
public struct HolidaySource: Sendable, Equatable, Codable {
    public let title: String        // 如「国务院办公厅关于 2026 年部分节假日安排的通知」
    public let url: String
    public let retrievedOn: String  // "yyyy-MM-dd"
}
public struct HolidayCalendar: Sendable, Equatable, Codable {
    public let region: String
    public let coveredYears: [Int]                 // 升序；表只对这些年份负责
    public let restDays: Set<String>              // "yyyy-MM-dd"，当地日历日（法定假日，含落在工作日的补休）
    public let makeUpWorkdays: Set<String>        // 调休上班的周末日
    public let sources: [HolidaySource]
    public init(region: String, coveredYears: [Int], restDays: Set<String>, makeUpWorkdays: Set<String>, sources: [HolidaySource])
    /// weekday：Gregorian，1 = 周日 … 7 = 周六。
    public func dayKind(year: Int, month: Int, day: Int, weekday: Int) -> (kind: DayKind, covered: Bool)
    public func dayKind(of date: Date, calendar: Calendar) -> (kind: DayKind, covered: Bool)
    public static let weekdayOnly: HolidayCalendar       // region "WORLD"，空表：周六日休息
    public static let bundledRegions: [String]            // ["CN", "GB", "JP", "US"]
    public static func bundled(region: String) throws -> HolidayCalendar   // Bundle.module 的 Holidays.json
}
extension LabelInputs { public let nextDayIsRestDay: Bool? }   // init 末尾参数，缺省 nil = 旧规则

// ModelEngine
extension FeatureRow { public let isWorkday: Bool? }   // memberwise init 末尾参数缺省 nil = 旧规则（夜锚点日为周一至周五）

// Ingestion
public enum HolidayRegion {
    /// 与 LifeTableRegion 同一解析链（设置页 > Locale.region > WORLD），可用集合 = HolidayCalendar.bundledRegions。
    public static func resolve(settings: ProfileSettings, locale: Locale) -> String
    public static func calendar(settings: ProfileSettings, locale: Locale) -> HolidayCalendar   // 解不出或资源坏 → .weekdayOnly
}
extension FeatureRowBuilder { /* rows(...) 两个重载末尾加 */ holidays: HolidayCalendar = .weekdayOnly }
extension ContextLabelSequencer { /* labels(...) 两个重载末尾加 */ holidays: HolidayCalendar = .weekdayOnly }
extension EngineService { /* init 末尾加 */ holidays: @escaping @Sendable () -> HolidayCalendar = { .weekdayOnly } }
```

**规则**
- 夜锚点日 D = `nightAnchorDate`（`cycleStart − 12 h` 的当地日，周期自己的偏移）。
- `dayKind` 优先级：`makeUpWorkdays` → 工作日；`restDays` → 休息日；周六日 → 休息日；否则工作日。年份不在 `coveredYears` → 只判星期，`covered == false`。
- **WEEKEND(夜 D) ⇔ D + 1 是休息日**；**工作日二值项(行 t) = D 是工作日 ? 1 : 0**。在 `.weekdayOnly` 下：D + 1 ∈ {六, 日} ⇔ D ∈ {五, 六}，D 为工作日 ⇔ 周一至周五——与 2.3.0 逐日相同（测试钉住）。
- 这条规则的推论（写进 `ContextLabel.weekend` 注释）：假期前夜打标签；假期最后一夜（次日上班）不打，与周日夜一致；调休上班的周六之前的周五夜不打。
- 区域是**居住地**：旅行不换表（旅行已有 TRAVEL）。
- 表内容：实现者**逐条抄录官方原文，不凭记忆**，每个区域每年一条 `HolidaySource`：CN 国务院办公厅年度节假日安排通知（假期日 + 调休上班日）；JP 内閣府「国民の祝日」（含振替休日、国民の休日）；GB gov.uk bank holidays（England and Wales）；US OPM federal holidays（按 observed 日）。覆盖 2024–2026；2027 年的已发布则一并收。表更新是发布任务：当年 12 月 1 日后仍不覆盖次年即落 degraded。
- degraded：某行的 D 年份不在表内且区域 ≠ WORLD → `holiday.yearNotCovered`，reason `"CN:2027"`，每个 (区域, 年) 一条（先查 `latestDegradationReason`）。
- 2.4.0；摘要域 v2（`isWorkday` 入摘要）。

**测试清单**（判定逻辑用手工构造的 `HolidayCalendar` 夹具，不依赖真实日期；只有最后两条读内置表）
- `调休上班的周六是工作日`
- `落在周三的法定假日是休息日`
- `表外年份退回只判星期且 covered == false`
- `weekdayOnly 与旧规则逐日一致`（连续两年的每一天：WEEKEND 与二值项）
- `假期前夜打 WEEKEND`
- `假期最后一夜不打 WEEKEND`
- `调休上班日前夜不打 WEEKEND`
- `凌晨 00:30 入睡归前一夜判定`
- `工作日二值项：假日为 0、调休周六为 1`
- `FeatureRow.isWorkday == nil 时二值项与 2.3.0 相同`
- `区域解析与 LifeTableRegion 同链；不在表内的区域回退 weekdayOnly`
- `表外年份每个 (区域, 年) 只落一条 degraded`
- `引擎 2.4.0 在 weekdayOnly 行上与 isWorkday == nil 行逐位相同`（整段 replay 对拍）
- `摘要覆盖 isWorkday`（`Mirror` 覆盖测试随字段更新；域前缀为 v2）
- `内置表：四个区域都有来源与覆盖年份，可解码`
- `内置表自洽：同一日期不同时在两个集合；日期都在覆盖年份内；CN 每年休息日（含周末）落在 [110, 125]`

**变异验证**
1. `isWeekend` 判 D 而不是 D + 1 → 「假期前夜」「最后一夜」红。
2. 忽略 `makeUpWorkdays` → 两条调休测试红。

**提交信息**：`feat(calendar): 公共假日静态表——按地区的休息日与调休，WEEKEND 改为「次日休息」、工作日二值项同源（ModelEngine 2.4.0）`

---

## Task 4：硬件更换触发（ModelEngine 2.5.0）

**目标**：规格 5.7「检测到 WHOOP 硬件更换：水平项过程噪声临时 ×10 持续 14 天」的状态机早在（`FeatureFilterState.hardwareChangeDaysRemaining`），缺的是触发。

**裁定**
- 触发 = 用户在设置里登记的更换日期（UI 以后做，本任务只消费 `ProfileSettings` 字段）。**自动检测不做**：WHOOP v2 `/v2/user/measurement/body` 只有身高、体重、最大心率，没有设备型号；「HRV 水平突变」与真实生理变化不可区分，做成检测器就要有自己的误报预算。
- 除规格的 ×10 之外，**同日重置急性检测器、SWC 带，急性基线只取更换日之后的夜**。理由：设备间的系统偏差是一个阶跃，滞后 21…7 夜的稳健基线会把它读成连续多夜的 z 偏移，R2 与 CUSUM 会连报约 3 周。代价：更换后约 17 夜（10 个合格夜 + 7 夜滞后）急性层静默，与冷启动同理。

**Files**
- `Sources/Ingestion/ProfileSettings.swift`（`whoopHardwareChanges`）、`FeatureRowBuilder.swift`、`EngineService.swift`（init 读设置）、`FeatureRowDigest.swift`（域 v3）
- `Sources/ModelEngine/FeatureRow.swift`（`hardwareChanged`）、`EngineRunner.swift`（第 0 步）、`RobustBaseline.swift`（窗口下界）、`Degradation.swift`、`EngineParameters.swift`、`ModelEngine.swift`（2.5.0）

**Interfaces**

Consumes：`EngineSnapshot.resetDetectors()`、`SWCState()`、`EngineParameters.{hardwareChangeProcessNoiseMultiplier, hardwareChangeDurationDays}`、`RobustBaseline.assess(rows:at:labelOverrides:options:)`。

Produces：
```swift
// Ingestion
extension ProfileSettings { public var whoopHardwareChanges: [Date] }   // decodeIfPresent → []
extension FeatureRowBuilder { /* rows(...) 末尾加 */ hardwareChanges: [Date] = [] }   // 每个日期标记 cycleStart ≥ 该日期的第一行
extension EngineService { /* init 末尾加 */ hardwareChanges: @escaping @Sendable () -> [Date] = { [] } }
// ModelEngine
extension FeatureRow { public let hardwareChanged: Bool }   // init 末尾缺省 false
extension EngineParameters {
    /// 规格 5.7：WHOOP 来源的生理特征。行为特征与 Apple 特征不受设备更换影响。
    public static let hardwareChangeFeatureKeys: [FeatureKey] = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]
}
extension Degradation { static let hardwareChange: Degradation }   // key "engine.hardwareChange"
```

**规则**
- `EngineRunner` 第 0 步：`rows[t].hardwareChanged` → 对 `hardwareChangeFeatureKeys` 的滤波器置 `hardwareChangeDaysRemaining = 14`；`snapshot.resetDetectors()`；`snapshot.swc = SWCState()`；输出带 `.hardwareChange`。
- `RobustBaseline.assess`：窗口 `[t−49, t−7]` 内若有 `hardwareChanged` 的行 c（取最晚者），只保留下标 ≥ c 的夜。下界由 `rows[0...t]` 算出，不进快照（保持「增量 = 全量」）；`EngineRunContext` 的校准 z 缓存键不变（下界只影响 s ≥ c 的评估，而它们都发生在 c 那天之后）。
- 空列表时 2.5.0 与 2.4.0 逐位相同。

**测试清单**
- `更换后 14 天水平过程噪声 ×10，第 15 天回到 ×1`
- `只作用于五个 WHOOP 生理键，行为键与 Apple 键不变`
- `更换日重置检测器：CUSUM 统计量归零、急性状态机回初值、lastRedDay 保留、SWC 回初值`
- `急性基线不含更换前的夜：更换后第 9 个合格夜 assess 为 nil、第 10 个非 nil`
- `合成 +8 bpm 设备偏移：有标记时 21 天内无确认红，无标记时出红`
- `同一日期在全量重放与逐日推进里标在同一行`
- `hardwareChanges 为空时 2.5.0 与 2.4.0 逐位相同`
- `ProfileSettings 旧 JSON 无该键解出空列表`

**变异验证**
1. `assess` 忽略下界 → 「急性基线不含更换前的夜」「+8 bpm」红。
2. 键列表加上 `.steps` → 「只作用于五个键」红。

**提交信息**：`feat(engine): WHOOP 硬件更换——设置里的更换日期标记行，水平过程噪声 ×10 持续 14 天、检测器与 SWC 重置、急性基线从更换日起算（ModelEngine 2.5.0）`

---

## Task 5：δ_level 第 12 周重选（ModelEngine 2.6.0）

**目标**：规格 5.1 / 14「12 周后在 0.95–0.98 网格按一步预测对数似然重选 δ_level」。`EngineParameters.FeatureModel.levelDiscountGrid` 与 `ColdStart.discountReselectionWeek` 已在，`DLMStep.logPredictiveDensity` 无消费方。

**裁定**
- 网格 G = {0.95, 0.96, 0.97, 0.98}（规格只给区间，步长 0.01）。
- 只重选 `.level` 块：lnRMSSD、respiratoryRate、skinTemp、spo2、steps、standHours、sleepOnsetShift、totalSleepTime。**趋势块（sleepRHR、vo2Max、walkingSpeed）不重选**：它们的折扣是阶段 2 裁定的 `trendDiscount`，不是规格的 δ_level；长期层 8 周检验的误报率（Task 1）是在固定 0.97 下校的，按人改趋势折扣会让那次回放失效。Mac 工具在真实数据上算趋势特征的 ℓ(δ) 曲线供以后裁定（校准清单第 3 条）。
- **影子滤波器而不是事后回放**：从第 0 天起，每个重选键对 G∖{0.97} 各跑一个影子 `FeatureFilterState`，喂与主滤波器完全相同的输入（改标后的行、协变量、`cusumFrozen`、lnRMSSD 第 15 夜替换、硬件更换计数）。选定当天把选中的影子状态整体换入 → 该键的状态与「从第 0 天起就用选定 δ」逐位相同；不需要保存历史的冻结信号（DLM 水平冻结依赖当天的 CUSUM，事后回放拿不到）。
- 选择判据：ℓ_k(g) = 燃烧期后贡献步的 Σ logPredictiveDensity（Student-t 一步预测密度，用原始残差）。燃烧期 = 前 14 个贡献步（先验主导，δ 之间的差异来自先验而非动态）。贡献步 < 42 → 保持 0.97。否则 g* = argmax ℓ；只有 ℓ(g*) − ℓ(0.97) ≥ 1.0 nat（对数贝叶斯因子；Kass & Raftery 1995「positive」下界 2 ln BF = 2）才换，否则保持 0.97。argmax 并列取最接近 0.97、再取较大者。
- 一次性：选定后丢弃影子。冷启动重置（>60 天缺失）→ 选择状态回初值、已选 δ 清空，12 周后重选。
- 成本：选定前每天多 24 个小滤波器步（8 键 × 3），快照多 24 份 `FeatureFilterState`；选定后归零。

**Files**
- `Sources/ModelEngine/DiscountSelection.swift`（新：`DiscountSelectionState`、`ShadowFilter`、`DiscountReselector`、`DiscountChoice`、`DiscountReselection`）
- `FeatureModelSpecs.swift`（`spec(for:profile:levelDiscount:)`）、`EngineRunContext.swift`（按快照的 δ 建模型、选定时重建）、`EngineRunner.swift`（第 6 步影子与选定）、`EngineSnapshot.swift`（字段、`resetColdStart`）、`DailyEngineOutput.swift`（字段）、`EngineParameters+FeatureModel.swift`、`ModelEngine.swift`（2.6.0）
- `Sources/Ingestion/EngineService.swift`（选定日落 `discountReselection` 事件）

**Interfaces**

Consumes：`FeatureFilter.step`（含内部 `DLMModel` 重载）、`DLMStep.logPredictiveDensity`、`FeatureFilterState`、`EngineRunContext`、`EngineParameters.ColdStart.discountReselectionWeek`、`snapshot.firstScoredDay`、`EngineCheckpoint`。

Produces：
```swift
public struct ShadowFilter: Sendable, Equatable, Codable {
    public let levelDiscount: Double
    public var state: FeatureFilterState
    public var logLikelihood: Double
    public var contributingSteps: Int        // logPredictiveDensity != nil 的步数（含燃烧期）
}
public struct DiscountSelectionState: Sendable, Equatable, Codable {
    public enum Phase: String, Sendable, Codable { case collecting, selected }
    public var phase: Phase
    public var shadows: [FeatureKey: [ShadowFilter]]      // 按 levelDiscount 升序；selected 后为空
    public var mainLogLikelihood: [FeatureKey: Double]    // 0.97 主滤波器的同口径累计
    public var mainContributingSteps: [FeatureKey: Int]
    public var chosen: [FeatureKey: Double]               // 缺键 = 0.97
    public var selectedAtDay: Int?
    public static func initial(filters: [FeatureKey: FeatureFilterState]) -> DiscountSelectionState
    public func levelDiscount(for key: FeatureKey) -> Double
}
public enum DiscountChoiceReason: String, Sendable, Codable { case selected, notDecisive, insufficient }
public struct DiscountChoice: Sendable, Equatable, Codable {
    public let grid: [Double]
    public let logLikelihoods: [Double]      // 燃烧期后
    public let observations: Int             // 燃烧期后贡献步
    public let chosen: Double
    public let reason: DiscountChoiceReason
}
public struct DiscountReselection: Sendable, Equatable, Codable {
    public let dayIndex: Int
    public let choices: [FeatureKey: DiscountChoice]
}
public enum DiscountReselector {
    public static func choose(grid: [Double], logLikelihoods: [Double], observations: Int) -> DiscountChoice
}
extension FeatureModelSpecs {
    /// 只替换 `.level` 块的折扣；其余块不变。原 `spec(for:profile:)` = levelDiscount 0.97。
    public static func spec(for key: FeatureKey, profile: UserProfile, levelDiscount: Double) -> DLMSpec
}
extension EngineParameters.FeatureModel {
    public static let levelDiscountGridValues: [Double] = [0.95, 0.96, 0.97, 0.98]
    public static let reselectedFeatureKeys: [FeatureKey] = [.lnRMSSD, .respiratoryRate, .skinTemp, .spo2, .steps, .standHours, .sleepOnsetShift, .totalSleepTime]
    public static let reselectionBurnInSteps: Int = 14
    public static let reselectionMinimumSteps: Int = 42
    public static let reselectionLogBayesFactorThreshold: Double = 1.0
}
extension EngineSnapshot { public var discountSelection: DiscountSelectionState }       // decodeIfPresent → .initial(filters:)
extension DailyEngineOutput { public let discountReselection: DiscountReselection? }   // 只在选定日非 nil；缺键 nil；init 末尾缺省 nil
```

**规则**
- 选定日 t* = 第一个满足 `t − firstScoredDay ≥ 12 × 7` 的 t，在第 6 步（当天各特征更新）之后判定。
- 影子与主滤波器同一天、同一顺序步进；lnRMSSD 第 15 夜替换对影子各自执行（它们的 `scoredNightCount` 与主滤波器相同）；硬件更换（Task 4）同时置影子的计数。
- 选定后 `EngineRunContext` 用 `discountSelection.levelDiscount(for:)` 重建 11 个 `DLMModel`（replay 循环里就地重建一次）。
- `EngineService` 在选定日另落一条 `discountReselection` 事件（detail = `DiscountReselection`），调试页可见。
- 检查点：选择状态在快照里，续跑天然正确；域不变。

**测试清单**
- `choose：领先 0.97 不足 1.0 nat 保持 0.97（notDecisive）`
- `choose：燃烧期后不足 42 步保持 0.97（insufficient）`
- `choose：并列取最接近 0.97、再取较大者`
- `spec(levelDiscount:) 只改 level 块，trend / regression / indicator / fourier 不变`
- `δ = 0.97 的影子与主滤波器逐位相同`（测试里临时建一个 0.97 影子）
- `选定后该键状态与「从头以选定 δ 全量跑」逐位相同`（核心性质）
- `水平随机游走方差大的合成序列选 0.95`
- `水平静止的合成序列 ℓ(0.98) > ℓ(0.95)，选定 ∈ {0.97, 0.98}`
- `趋势特征不建影子、δ 不变`
- `选定日之前的逐日输出与 2.5.0 逐位相同`（用截断到 t* 之前的行对拍）
- `增量 = 全量：跨选定日逐日 advance 与 replay 逐位相同`
- `检查点续跑跨选定日与全量逐位相同`（IngestionTests，经 `EngineService`）
- `冷启动重置清空已选 δ 并重新收集`
- `旧快照 JSON 无 discountSelection 可解码为初值；旧输出 JSON 无 discountReselection 可解码`
- `只在选定日带 discountReselection；EngineService 落一条 discountReselection 事件`

**变异验证**
1. 选定时不换入影子状态（只改之后的 δ）→ 「与从头以选定 δ 全量跑逐位相同」红。
2. 门槛 1.0 改 0 → 「领先不足 1.0 nat」红。

**提交信息**：`feat(engine): δ_level 第 12 周重选——影子滤波器累计一步预测对数似然，对数贝叶斯因子 ≥ 1 才换，选定即换入影子状态（ModelEngine 2.6.0）`

---

## Task 6：跨源静息心率一致性与「设备不一致」

**目标**：规格 4.4「每周跨源一致性检查：28 日窗内 Apple 日间 RHR 均值减 WHOOP 睡眠 RHR 均值应落在 [0, +10] bpm；连续 14 天越界则标记设备不一致，抑制 RHR 相关通知」、规格 12「跨源不一致 → 抑制 RHR 相关通知」。

**裁定**
- **日间 RHR 取法**：`AppleDailyRecord` 所属白天窗起点（主睡眠 `end`）所在当地日 D 的 Apple Watch 来源 `restingHeartRate` 终值，走现有 `RestingHeartRateReader.finalValue`（次日 04:00 前 nil）。**不用锚定查询**：规格 4.2 要 `HKAnchoredObjectQuery` 是为增量同步处理删除；这里是定稿后的一次性样本查询，HealthKit 已把被替换的估计删掉，`deleted` 传空集即可。
- **无状态判定**：取最近 14 个日历日，全部有 D_d 且全部越出 [0, 10] → 不一致；否则一致。任一天 D_d 缺失即打断（对「抑制通知」保守）；回到带内一天即解除（28 日均值平滑，抖动有限）。
- **频率**：每次引擎运行都算（41 天数据，微秒级），比规格的「每周」更勤，判定不变；事件只在状态翻转或每个 ISO 周第一次运行时落（规格要的每周审计痕迹）。
- 日间 RHR **不进 `FeatureRow`、不进引擎**；「只确认不触发」的急性旁证不做（见承接判断表）。
- 设置页提示属 UI，不做；状态通过事件与 `EngineService.latestCrossSourceStatus()` 可读。

**Files**
- `Sources/VitalsCore/AppleDailyRecord.swift`（字段）
- `Sources/HealthKitSource/HealthKitSource.swift`（`appleDaily` 多取一项；私有 `finalRestingHeartRate(on:now:)`）
- `Sources/Ingestion/CrossSourceRHRCheck.swift`（新）、`EngineService.swift`（运行后算状态、落事件）

**Interfaces**

Consumes：`RestingHeartRateReader.finalValue(for:samples:deleted:now:calendar:)`、`HealthQuerying.samples(quantity:from:to:allowedSources:)`、`HealthQuantity.restingHeartRate`、`FeatureRow.{sleepRHR, isDetectorEligible, nightAnchorDate(calendar:)}`、`WeekIndex.index(of:calendar:)`。

Produces：
```swift
// VitalsCore
extension AppleDailyRecord { public let restingHeartRate: Double? }   // init 末尾缺省 nil；合成 Codable 缺键 nil；hasSameMeasurements 纳入
// Ingestion
public struct CrossSourceRHRDay: Sendable, Equatable, Codable {
    public let date: String          // "yyyy-MM-dd"，夜锚点日
    public let apple: Double?        // 该日白天的 Apple 日间 RHR 终值
    public let whoop: Double?        // 该夜睡眠 RHR，仅 isDetectorEligible
}
public struct CrossSourceRHRStatus: Sendable, Equatable, Codable {
    public let latestDate: String?
    public let recentDifferences: [Double?]   // 最近 14 个日历日的 D_d，时间顺序
    public let isInconsistent: Bool
}
public enum CrossSourceRHRCheck {
    public static let windowDays = 28
    public static let minimumPerSource = 14
    public static let runDays = 14
    public static let expectedDifference: ClosedRange<Double> = 0...10   // 规格 4.4；Fenland 坐位 − 睡眠 ≈ +10.7，区间是人群猜测，进校准清单
    public static let eventKind = "crossSourceRHR"
    /// 按日历日连续展开（没有行的日两边都 nil；占位行两边都 nil）。
    public static func days(rows: [FeatureRow], appleDailies: [CycleID: AppleDailyRecord]) -> [CrossSourceRHRDay]
    public static func evaluate(days: [CrossSourceRHRDay]) -> CrossSourceRHRStatus
}
extension EngineService { public func latestCrossSourceStatus() async -> CrossSourceRHRStatus? }   // 本实例未运行时回退到库里最近一条 crossSourceRHR 事件（核验修订 2026-09-24：进程重启后周报重算不丢抑制）
```

**公式**：D_d = mean{apple over [d−27, d]} − mean{whoop over [d−27, d]}，两源各需 ≥ 14 个值，否则 nil。

**测试清单**
- `终值：次日 04:00 前为 nil，之后取当日最晚样本`
- `只取 Apple Watch 来源，com.whoop.iphone 写入的 RHR 被排除`
- `appleDaily 带上 restingHeartRate；旧 JSON 解码为 nil`
- `hasSameMeasurements 把 RHR 变化算作变化`
- `days：校准夜与未打分夜的 WHOOP 值为 nil；占位行两边 nil；日历日连续`
- `D_d 需要两源各 ≥ 14 个值`
- `14 天全部越界 → 不一致`
- `13 天越界 + 1 天带内 → 一致`
- `中间一天 D 缺失打断连续 → 一致`
- `回到带内一天立即解除`
- `0 与 10 本身算带内`
- `EngineService：每次运行给状态；只在翻转与每周第一次落事件`
- `跨时区周期按夜锚点日落位`

**变异验证**：1. 每源最少 14 改 13 → 「需要各 ≥ 14」红。2. 缺失不打断 → 「中间一天缺失」红。

**提交信息**：`feat(ingestion): 跨源静息心率一致性——28 日窗 Apple 日间减 WHOOP 睡眠均值连续 14 天越出 [0, 10] 判设备不一致`

---

## Task 7：Experiment 包——臂、确定性随机化、会话计划、段级结局、合格判定

**目标**：规格 9.2 的设计落成纯函数：2 × 2 因子、按读段独立随机化、p = 0.5 固定、确定性可重放。

**设计裁定（规格 9.2 的具体化）**
- **单元 = 读段 k**（规格「合格单位：读书专注里的一个读段」）。单元 k 的两个处理：**W_k = 紧挨在它前面的走动段是否 10 分钟**（k ≥ 1；k = 0 无），**I_k = 它自己是否 25 分钟**（「间隔即读段长度」）。结局取在读段 k 的末尾（自评）与读段 k 之内（心率）。这正是规格「走动段 → 下一读段结束时的自评」；间隔因子的结局就是这段读完时的状态。
- **编码**：高水平 = 「多动」——走动 10 分钟、读段 25 分钟。三态里的「看起来有帮助」因此读作「多动有帮助」。
- **随机化时机**：规格「每个读段开始时随机化」与「会话开始时一次抽完」等价（各段独立、p 固定、不看结局）——`FocusSessionMachine.plannedSegments(kind:start:rhythms:)` 的注释早已写明这个注入点。一次抽 6 对（⌈180 / (25 + 5)⌉），段表用得上几对算几对。
- **carryover**：A_{k−1} = 上一单元的处理 (W_{k−1}, I_{k−1})，作协变量（规格原文）。
- **不随机化的情形**（本场用表节奏或用户覆盖，单元仍落库、带 `skipReason`）：实验关闭、运动会话、今晨急性候选（R2 黄）激活、用户在设置里覆盖了该档节奏、显式传入节奏的开始（快捷指令）。已结论的因子固定为赢家（p = 1 或 0），另一因子照常随机。
- **合格判定在分析时做**（规格要的 I_k），因为 EXOGENOUS 要到次夜才改标：会话未被 3 小时兜底截断、读段有效 ≥ 10 分钟、当日不带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE、当日急性候选未激活。单元里另存开始时的标签与判定，供审计。

**Files**
- `Package.swift`（`Experiment` 与 `ExperimentTests` target）
- `Sources/Experiment/`：`Experiment.swift`、`ExperimentConstants.swift`、`ExperimentFactor.swift`、`RhythmArm.swift`、`ArmRandomizer.swift`、`ExperimentContext.swift`、`ExperimentUnit.swift`、`SessionPlan.swift`、`ExperimentPlanner.swift`、`SegmentHeartRate.swift`、`RatingAttribution.swift`、`UnitEligibility.swift`、`ExperimentCodec.swift`

**Interfaces**

Consumes：`FocusSessionMachine.plannedSegments(kind:start:rhythms:)`、`FocusSessionMachine.isEligibleReadingSegment(_:session:)`、`Rhythm`、`Segment`、`FocusKind`、`FocusSessionState`、`SelfRating`、`FocusConstants.{minimumEligibleReadingMinutes, walkAdoptionStepsPerMinute}`、`FocusConstants.Cost.minimumHRCoverage`、`HeartRateBucket`、`StatusTier`、`ContextLabel`。

Produces：
```swift
public enum Experiment { public static let version = "1.0.0"; public static let protocolTag = "rhythm-2x2-v1" }
public enum ExperimentFactor: String, Sendable, Codable, CaseIterable { case walkLength, readingInterval }
public struct RhythmArm: Sendable, Equatable, Codable, Hashable {
    public let longWalk: Bool          // true = 走动 10 分钟
    public let shortInterval: Bool     // true = 读段 25 分钟
    public init(longWalk: Bool, shortInterval: Bool)
    public var rhythm: Rhythm { get }
}
public enum ExperimentConstants {
    public static let probability: Double = 0.5                    // 规格 9.2，前 12 个月固定
    public static let walkMinutes: (low: Int, high: Int) = (5, 10)
    public static let readingMinutes: (low: Int, high: Int) = (50, 25)
    public static let pairsPerSession: Int = 6
    public static let minimumEligibleReadingMinutes: Int = FocusConstants.minimumEligibleReadingMinutes
    public static let excludedLabels: Set<ContextLabel> = [.exogenous, .travel, .transientImmune]
}
public enum ArmRandomizer {
    /// 计数器式 SplitMix64：x = seed ⊕ fnv1a64(sessionID 的 16 字节) ⊕ ((pairIndex · 2 + factorIndex + 1) · 0x9E3779B97F4A7C15)；
    /// u = (splitmix64(x) >> 11) · 2⁻⁵³；high ⇔ u < p。跨进程、跨版本稳定。factorIndex：walkLength 0，readingInterval 1。
    public static func isHigh(seed: UInt64, sessionID: UUID, pairIndex: Int, factor: ExperimentFactor, p: Double) -> Bool
}
public enum FactorMode: String, Sendable, Codable { case randomized, fixedHigh, fixedLow, tableDefault }
public enum SkipReason: String, Sendable, Codable { case disabled, exerciseSession, acuteCandidate, userOverride, explicitRhythm }
public struct ExperimentContext: Sendable, Equatable {
    public let enabled: Bool
    public let seed: UInt64
    public let kind: FocusKind
    public let statusTier: StatusTier?
    public let acuteCandidateActive: Bool          // 今晨 DailyEngineOutput.acuteIsYellow
    public let userOverride: Rhythm?               // RhythmOverrides[tier]
    public let explicitRhythm: Rhythm?             // start(kind:rhythm:) 显式传入
    public let tableRhythm: Rhythm                 // Rhythm.standard(for: tier)
    public let factorModes: [ExperimentFactor: FactorMode]   // Task 10 生命周期给；缺省两者 randomized
    public let cycleID: String
    public let dayLabels: Set<ContextLabel>
    public let isRestDay: Bool?                    // Task 3 日历判定的会话当地日
    public init(...)
}
public struct ExperimentUnit: Sendable, Equatable, Codable {
    // 计划时写
    public let sessionID: UUID
    public let readingIndex: Int
    public let plannedStart: Date
    public let plannedEnd: Date
    public let assignedReadingMinutes: Int
    public let walkBeforeMinutes: Int?            // k = 0 为 nil
    public let pWalk: Double?                     // W_k 的 P(high)：0.5 随机、1/0 固定、nil 不在实验里（含 k = 0）
    public let pInterval: Double?
    public let walkBeforeHigh: Bool?
    public let intervalHigh: Bool?
    public let carryWalkHigh: Bool?               // W_{k−1}
    public let carryIntervalHigh: Bool?           // I_{k−1}
    public let skipReason: SkipReason?
    public let statusTier: StatusTier?
    public let cycleID: String
    public let labelsAtStart: [String]            // 排序后的 rawValue
    public let isRestDay: Bool?
    // 结束 / 自评 / 补填时写
    public var effectiveMinutes: Double?
    public var truncatedByTimeout: Bool?
    public var rating: Int?
    public var ratingAt: Date?
    public var ratingDelayMinutes: Double?
    public var ratingSource: RatingSource?
    public var hrElevationBPM: Double?
    public var hrCoverage: Double?
    public var hrFinalizedAt: Date?
    public var walkBeforeSteps: Double?
    public var walkAdopted: Bool?
    public var unitID: String { get }              // "<sessionID>#<readingIndex>"
}
public enum RatingSource: String, Sendable, Codable { case sessionEnd, segmentPrompt }
public struct SessionPlan: Sendable, Equatable {
    public let rhythms: [Rhythm]                   // 每对一个，恒为 pairsPerSession 个
    public let units: [ExperimentUnit]             // 每个预排读段一个；运动会话为空
    public let experimentTag: String?              // 有任一因子随机化时 = protocolTag
}
public enum ExperimentPlanner {
    public static func plan(sessionID: UUID, start: Date, context: ExperimentContext) -> SessionPlan
}
public enum SegmentHeartRate {
    /// [segment.start, min(segment.end, sessionEnd)) 内的 5 分钟桶：elevation = 有心率桶的均值 − baseline；coverage = 有心率桶 / 全部桶。
    public static func outcome(segment: Segment, sessionEnd: Date, buckets: [HeartRateBucket], baseline: Double) -> (elevationBPM: Double?, coverage: Double)
}
public enum RatingAttribution {
    /// 会话结束自评归哪个读段：结束落在读段 k 内且 k 的有效长度 ≥ 10 分钟 → (k, 0)；落在走动段 j 内 → (j 前的读段, 走动已过分钟)；其余 nil。
    public static func readingIndex(session: FocusSessionState) -> (index: Int, delayMinutes: Double)?
}
public struct EligibilityVerdict: Sendable, Equatable, Codable { public let eligible: Bool; public let reasons: [String] }
public enum UnitEligibility {
    public static func evaluate(unit: ExperimentUnit, dayLabels: Set<ContextLabel>, acuteCandidateActive: Bool) -> EligibilityVerdict
}
public enum ExperimentCodec { /* encode / decode ExperimentUnit、ExperimentAnalysis 等：.sortedKeys + .secondsSince1970 */ }
```

**规则**
- 节奏：第 i 对 = (读段：interval 因子的值或表值, 走动：walk 因子的值或表值)；跳过时整对用 `explicitRhythm ?? userOverride ?? tableRhythm`。
- p 的记法：随机 → 0.5；固定赢家 → 1.0 / 0.0；`tableDefault` 或跳过 → nil。k = 0 的 `pWalk` 恒 nil。
- 单元的 `plannedStart/End` 取 `plannedSegments(kind:start:rhythms:)` 的读段；兜底截断的读段也出单元（`isEligibleReadingSegment` 在分析时判）。

**测试清单**
- `RhythmArm 四臂的节奏`
- `随机化：同一 (seed, 会话, 对, 因子) 恒同一结果`
- `随机化：10⁵ 次抽样高水平比例 ∈ 0.5 ± 0.005（3 倍标准误 0.0047），两因子相关 |r| < 0.01`
- `SplitMix64 黄金值`（三组输入的 64 位输出，钉住算法跨版本不变）
- `计划：读书会话按每对节奏预排，段表与 plannedSegments(rhythms:) 一致`
- `计划：运动会话无单元、无标签`
- `计划：急性候选日不随机化、用表节奏、单元带 skipReason`
- `计划：用户覆盖该档时用覆盖节奏、不随机化`
- `计划：一个因子已固定、另一个仍随机（p 分别为 1 与 0.5）`
- `计划：W_k 取第 k−1 对的走动，carry 取上一单元的处理`
- `计划：兜底截断的读段仍出单元`
- `段心率：覆盖率与抬升；会话提前结束按实际截断`
- `自评归属：结束在读段内 ≥ 10 分钟 → 该段；在走动段 → 前一读段带延迟；读段 < 10 分钟 → nil`
- `合格：EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 日、急性候选日、兜底截断、< 10 分钟都不合格`
- `合格判定用分析时的最新标签（次日改标 EXOGENOUS 后变不合格）`
- `ExperimentUnit Codable 往返 ==`

**变异验证**
1. 计数器去掉 factorIndex（两因子同一位）→ 「两因子相关」红。
2. W_k 取第 k 对的走动 → 「W_k 取第 k−1 对」红。

**提交信息**：`feat(experiment): 节奏实验包——2×2 臂、计数器式确定性随机化、会话计划、段级心率结局、自评归属与合格判定`

---

## Task 8：实验数据通路——Storage V4、每对节奏的会话、单元入库、自评归属、迟到心率补填

**目标**：规格 9.2「逐段入库」与 13「随机化日志：每个单位恰好一条」。会话开始时把计划的单元写库；结束填有效时长、段心率、走动步数；自评按归属写进单元；手表心率迟到（规格 18 实测项）时 48 小时内补填。

**Files**
- Storage：`ExperimentUnitRecord.swift`（新）、`ExperimentUnitSnapshot.swift`（新）、`VitalsSchema.swift`（V4 + `.lightweight(V3 → V4)`）、`VitalsStore.swift`、`VitalsStoreLocation.swift`（标记 4.0.0）、`ReadOnlyVitalsStore.swift`（认 V4）、`VitalsExport.swift` / `VitalsImport.swift` / `ExportEnvelope.swift`（`experimentUnits`，decodeIfPresent）
- FocusSession：`FocusEvent.swift`、`FocusSessionMachine.swift`、`FocusSessionState.swift`、`FocusSession.swift`（3.2.0）
- AppCore：`ExperimentUnitService.swift`（新）、`ExperimentContextBuilder.swift`（新）、`FocusSessionService.swift`、`NotificationPlan.swift`、`FocusSessionRecordMapper.swift`、`TriggerHub.swift`（结算后调补填）、`AppPreferences.swift`（`experimentEnabled`）
- `Package.swift`（AppCore 依赖 Experiment）

**Interfaces**

Consumes：Task 7 全部；`VitalsStore.{upsertFocusSession, activeFocusSession, focusSessions(from:to:), events(kind:from:to:)}`、`HealthKitSource.{heartRateBuckets(...), intradayBuckets(...)}`、`HeartRateBaselineResolver.resolve(...)`、`EngineSeed`、`AppPreferences.{rhythmOverrides, selfRatingEnabled}`、`EngineService` 的 `engineRun` 事件（`DailyEngineOutput.{acuteIsYellow, labels}`）、Task 3 `HolidayCalendar`。

Produces：
```swift
// Storage（不 import Experiment：payload 是不透明 JSON）
@Model public final class ExperimentUnitRecord {
    public var unitID: String = ""
    public var sessionID: String = ""
    public var readingIndex: Int = 0
    public var cycleID: String = ""
    public var plannedStart: Date = Date(timeIntervalSince1970: 0)
    public var payload: Data = Data()             // ExperimentUnit 的 JSON，只经 ExperimentCodec
    public var updatedAt: Date = Date(timeIntervalSince1970: 0)
}
public struct ExperimentUnitSnapshot: Sendable, Equatable, Codable { unitID, sessionID, readingIndex, cycleID, plannedStart, payload, updatedAt }
extension VitalsStore {
    public func upsertExperimentUnits(_ units: [ExperimentUnitSnapshot]) throws        // 按 unitID 先查后写，一次 save
    public func experimentUnits(from: Date, to: Date) throws -> [ExperimentUnitSnapshot]   // plannedStart 升序
    public func experimentUnits(sessionID: String) throws -> [ExperimentUnitSnapshot]
}
extension VitalsSchema { public enum V4: VersionedSchema }   // V3 全部 + ExperimentUnitRecord；schema 指向 V4

// FocusSession
FocusEvent.start(kind: FocusKind, at: Date, statusTier: StatusTier?, rhythms: [Rhythm], id: UUID, experimentTag: String?)   // 替换单一 rhythm；FocusEvent 不落库
FocusSessionMachine.start(kind:at:statusTier:rhythms:id:experimentTag:) -> FocusSessionState
extension FocusSessionState {
    /// 由 plannedSegments 反推的每对节奏（截断段按预排值）；`rhythm` 保留 = pairRhythms[0]；`experimentArm` = experimentTag。
    public var pairRhythms: [Rhythm] { get }
}

// AppCore
public protocol ExperimentPlanning: Sendable {
    func plan(sessionID: UUID, start: Date, kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?) async -> SessionPlan
    func sessionEnded(_ state: FocusSessionState) async
    func sessionRated(_ state: FocusSessionState, rating: SelfRating, at: Date) async
}
public actor ExperimentUnitService: ExperimentPlanning {
    public init(store: VitalsStore, health: HealthKitSource, seed: UInt64, defaults: SharedDefaults,
                lifecycle: @escaping @Sendable () -> [ExperimentFactor: FactorMode],
                holidays: @escaping @Sendable () -> HolidayCalendar, now: @escaping @Sendable () -> Date)
    /// 给以后「起身时一键自评」的 UI：写读段 k 的自评（首击为准，不覆盖已有自评）。
    public func segmentRated(sessionID: UUID, readingIndex: Int, rating: SelfRating, at: Date) async
    /// 结束 ≤ 48 h 且心率覆盖 < 60% 的单元重拉心率桶；覆盖升到 ≥ 60% 即写入并定稿；超过 48 h 以当时值定稿。
    public func fillLateOutcomes() async
}
public enum ExperimentContextBuilder {
    public static func context(kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?, preferences: AppPreferences,
                               latestOutput: DailyEngineOutput?, cycleID: String, seed: UInt64,
                               factorModes: [ExperimentFactor: FactorMode], isRestDay: Bool?) -> ExperimentContext
}
extension AppPreferences { public var experimentEnabled: Bool }   // decodeIfPresent → true
extension FocusSessionService { /* init 末尾加 */ planner: (any ExperimentPlanning)? = nil }
```

**规则**
- `FocusSessionService.performStart`：`planner` 非 nil → `plan(...)` 得到 `rhythms` 与 `experimentTag`，写单元后再归约 `.start`；nil → `[rhythm ?? rhythmForTier(tier)]`，与 3.1.0 逐位相同。
- 结束（`end` 与超时 / 运动收尾各路径）→ `sessionEnded`：每个单元的 `effectiveMinutes`、`truncatedByTimeout`、`SegmentHeartRate.outcome`（HR_base 用 `HeartRateBaselineResolver`，不可得则心率结局留空）、前一走动段的步数与采纳（步数 ≥ 80 × 分钟）。
- 自评（`rate`）→ `sessionRated`：`RatingAttribution` 归属，写 `rating / ratingAt / ratingDelayMinutes / ratingSource = .sessionEnd`。`selfRatingEnabled == false` 时没有自评，实验只剩心率与远端结局（方法页写明）。
- `NotificationPlan` 的走动通知正文改用**该走动段自己的分钟数**。
- 迟到补填由 `TriggerHub` 在每次结算成功后调用。
- 导出 / 导入带上单元表；顺手补 `importEnvelope` 的 rollback 分支测试（承接清单第三节）。

**测试清单**
- `V3 → V4 轻量迁移保留全部旧行并新增空表`
- `upsert 按 unitID 幂等`
- `按 plannedStart 区间查询升序`
- `导出导入往返含 experimentUnits；旧导出无该键解出空表`
- `importEnvelope 中途失败回滚，库不变`
- `schema 标记 4.0.0；只读容器认 V4`
- `start 收每对节奏，段表逐对不同`
- `pairRhythms 从段表反推；重启恢复后不变`
- `只给一个节奏时 3.2.0 与 3.1.0 逐位相同`
- `走动通知正文用该段自己的分钟数`
- `开始读书会话按计划写单元：单元数 = 预排读段数，每个读段恰好一条`（规格 13）
- `显式节奏开始：不随机化、单元 skipReason = explicitRhythm`
- `急性候选日：单元 skipReason = acuteCandidate、节奏为表值`
- `结束填有效时长与段心率；覆盖不足留待补填`
- `会话自评归属到结束所在读段`
- `分段自评写对应单元且不覆盖已有自评`
- `迟到补填：48 h 内覆盖升到 ≥ 60% 写入；超过 48 h 定稿不再动`
- `走动段步数与采纳标志`
- `planner 为 nil 时会话行为与 3.1.0 相同`（AppCore 回归）

**变异验证**
1. upsert 按 sessionID 查 → 「按 unitID 幂等」红。
2. 归属在走动段结束时不退回前一读段 → 「会话自评归属」红。

**提交信息**：`feat(experiment): 实验数据通路——Storage V4 单元表、会话按每对节奏预排、开始写单元、结束填段结局、自评归属与 48 小时心率补填`

---

## Task 9：实验分析——中心化回归、按日聚合的 Newey–West、渐近置信序列、三态、非平稳、次要结局

**目标**：规格 9.3 的推断落成纯函数。输入是单元表与引擎输出，输出是一份可落库、可重放的 `ExperimentAnalysis`。

**模型**（主结局 = 自评；次要 = 段心率抬升、远端当夜 d）
- 行 k（合格且有该结局的单元）：
  - 处理列 t_k = [(W_k − p_w), (I_k − p_i), (W_k − p_w)(I_k − p_i)]。W、I 取 0/1；p 取单元自己的记录；p 为 nil、0 或 1（不在实验里或已固定）时该列取 0。交互列只在两个因子都随机时非 0。
  - 协变量 g_k = [1, isFirst_k, c^w_k, c^i_k, ȳprev_k, tier_k, rest_k]：
    - isFirst = (k == 0)（此时走动项为 0，W 的系数只由 k ≥ 1 识别；缺失指示法对随机化处理无偏）；
    - c^w、c^i = carry 的中心化值（无则 0）；
    - ȳprev = 前一个有结局的日历日的结局均值 − 此前全部结局的均值（规格「前一日同一近端结局」；只用严格更早的日，保证是处理前变量；没有则 0）；
    - tier = Go 0 / Steady 1 / Care 2 / Recover 3，nil 取 1；
    - rest = 会话当地日是否休息日（Task 3），替代规格的「星期几」6 个哑变量——n = 60 时 6 列吃掉 10% 自由度，随机化下星期只影响精度不影响无偏。「曝光代理」不需要（曝光恒为 1）。
- **裁定（纠正规格 9.2 的一句推理）**：坡度档与上下文标签**不会**混淆主效应——臂的分配与它们独立（p 固定、不看任何状态）。它们进 g 是为了精度；「调节变量」是异质性问题，放次要分析、n ≥ 150 才出、永不驱动回写。
- 估计：OLS β̂ = (X'X)⁻¹X'y。零方差列（截距除外）按固定列序确定性丢弃并记入 `droppedColumns`；处理列零方差 → 该因子本次不出估计。
- **方差**：按日聚合的 Newey–West（规格「Newey-West，滞后 7」）。S_d = Σ_{k ∈ 日 d} x_k e_k；Ω = Σ_d S_d S_d' + Σ_{l=1}^{7} (1 − l/8) Σ_d (S_d S_{d−l}' + S_{d−l} S_d')，d 为日历日序号（空日计入间隔）；V = n/(n − q) · (X'X)⁻¹ Ω (X'X)⁻¹。同日单元的相关因此不虚增有效样本，跨日相关截到 7 天。不用 GEE sandwich（规格原文）；不用 moving-block bootstrap（确定性、省算）。
- **置信序列**（anytime-valid，规格「任意时刻可看、可停」）：Robbins 正态混合边界的渐近形式（Waudby-Smith 等「Time-uniform central limit theory and asymptotic confidence sequences」）。系数 j 的半宽 = √V_jj · m(n)，
  m(n) = √[(1 + 1/(nρ²)) · (2 ln(1/α) + ln(1 + nρ²))]，ρ² = [2 ln(1/α) + ln(2 ln(1/α) + 1)] / n*，α = 0.05，n* = 60（规格的显示门槛，边界在此处最紧）。n = 该因子处理列非 0 的单元数。黄金值：m(60) = 3.035、m(150) = 3.080、m(365) = 3.177（固定 n 为 1.96）。
- **功效的诚实说法**（写进方法页，Task 10）：主效应 SE = 2σ/√n；80% 功效可检出 (m(n) + 0.84) · 2σ/√n：n = 60 约 1.0 SD、150 约 0.64 SD、365 约 0.42 SD。规格 9.3 的 0.7 / 0.5 / 0.3 SD 是固定样本量的数，任意时刻可停的代价是约 1.5 倍。
- **三态**（主结局，每个因子）：n < 60 → 还在观察 (n/60)；CS 下界 > 0 → 看起来有帮助（多动更好）；CS 上界 < 0 → 看不出差别或可能反效果；否则还在观察。交互只报告，不出态。
- **非平稳**（规格「每 28 天分窗检验」）：首末单元跨度 ≥ 56 天且近 28 天有 ≥ 15 个单元时，在近 28 天上重拟同一模型得 β_r；decaying ⇔ sign(β_r) ≠ sign(β̂) 或 |β_r| < 0.5 |β̂|。报告「近 4 周」估计。
- **心率次要结局**：同一模型，只收覆盖 ≥ 60% 的单元；只报方向（CS 定号：higher / lower / unclear），不作判断。
- **远端次要结局**（规格「当夜 d_t」）：日级。暴露_w(d) = 当日单元 (W − p_w) 的均值、暴露_i(d) 同理；结局 = 会话所在周期之后那个周期的 lnRMSSD `deviationFromLevel`；g = [1, 当晨 d, tier, rest]；同一 HAC（滞后 7 天）与 CS（n* = 60 天）。只报告，不驱动回写。
- **调节**（n ≥ 150）：每次加一个调节变量 m ∈ {WEEKEND, TRAINING, LATE, lowTier = Care/Recover, alcohol（有 WHOOP journal 导入时，规格 9.2）}，加列 t_j × m；固定 n 的 95% 区间，标「探索」。

**Files**
- `Sources/Experiment/ExperimentAnalyzer.swift`、`ExperimentAnalysis.swift`、`ConfidenceSequence.swift`、`DayClusteredHAC.swift`、`SmallLinearAlgebra.swift`（≤ 16 维的 Cholesky 与求逆，internal）
- `Tests/ExperimentTests/Support/ExperimentSimulator.swift`（测试支撑：按给定效应与日内相关生成单元）

**Interfaces**

Consumes：Task 7 `ExperimentUnit`、`UnitEligibility`、`ExperimentFactor`；引擎输出（调用方传入的映射，Experiment 不 import ModelEngine）。

Produces：
```swift
public enum OutcomeKind: String, Sendable, Codable { case rating, heartRate, distalHRV }
public struct FactorEstimate: Sendable, Equatable, Codable {
    public let factor: ExperimentFactor?          // nil = 交互
    public let n: Int
    public let estimate: Double
    public let standardError: Double
    public let csLower: Double, csUpper: Double
    public let fixedNLower: Double, fixedNUpper: Double   // 仅供方法页对照
}
public enum FactorState: Sendable, Equatable, Codable { case observing(n: Int, needed: Int), helps, noDifferenceOrHarm }
public enum EffectDirection: String, Sendable, Codable { case higher, lower, unclear }
public struct OutcomeAnalysis: Sendable, Equatable, Codable {
    public let outcome: OutcomeKind
    public let n: Int
    public let main: [ExperimentFactor: FactorEstimate]
    public let interaction: FactorEstimate?
    public let states: [ExperimentFactor: FactorState]          // 只对 rating
    public let directions: [ExperimentFactor: EffectDirection]  // 只对 heartRate / distalHRV
    public let recent: [ExperimentFactor: FactorEstimate]
    public let decaying: [ExperimentFactor: Bool]
    public let droppedColumns: [String]
}
public struct ModeratorEstimate: Sendable, Equatable, Codable { public let moderator: String; public let factor: ExperimentFactor; public let estimate: Double; public let lower: Double; public let upper: Double; public let n: Int }
public struct ExperimentAnalysis: Sendable, Equatable, Codable {
    public let asOf: Date
    public let totalUnits: Int
    public let eligibleUnits: Int
    public let rating: OutcomeAnalysis?
    public let heartRate: OutcomeAnalysis?
    public let distal: OutcomeAnalysis?
    public let moderators: [ModeratorEstimate]
}
public struct AnalysisInputs: Sendable, Equatable {
    public let units: [ExperimentUnit]
    public let dayLabels: [String: Set<ContextLabel>]     // cycleID → 最新有效标签（含改标）
    public let acuteCandidateCycles: Set<String>
    public let nextCycleDeviation: [String: Double]       // cycleID → 其后一个周期的 lnRMSSD deviationFromLevel
    public let morningDeviation: [String: Double]         // cycleID → 该周期当晨的 deviationFromLevel
    public let alcoholCycles: Set<String>?                // journal 导入过才非 nil
    public let unitDayIndex: [String: Int]                // unitID → 会话当地日历日序号（调用方用确定性日历算好）
}
public enum ExperimentAnalyzer {
    public static let displayThreshold = 60
    public static let moderatorThreshold = 150
    public static let hacLagDays = 7
    public static let recentWindowDays = 28
    public static let recentMinimumUnits = 15
    public static func analyze(_ inputs: AnalysisInputs, asOf: Date) -> ExperimentAnalysis
}
public enum ConfidenceSequence {
    public static func multiplier(n: Int, alpha: Double = 0.05, targetN: Int = 60) -> Double
}
public enum DayClusteredHAC {
    public static func covariance(design: [[Double]], residuals: [Double], dayIndex: [Int], lag: Int) -> [[Double]]?
}
```

**测试清单**
- `CS 乘数黄金值：60 → 3.035、150 → 3.080、365 → 3.177（容差 1e-3）`
- `CS 乘数恒大于 1.96`
- `OLS 在无噪声合成数据上恢复已知系数`
- `HAC：每日一个单元且滞后 0 时退化为 HC0 夹心`
- `HAC：把每个单元复制成同日两条，SE 不变（小样本校正前）`——按日聚合的性质
- `HAC：日级 AR(1) 结局上滞后 7 的 SE 大于滞后 0`
- `Bartlett 权重按日历日，空日计入间隔`
- `零效应：1,000 条序列、60–600 单元每 20 个看一次，任一时刻 CS 排除 0 的比例 ≤ 0.071`（α 0.05 + 3 倍 MC 标准误 0.0069；规格 13「α 控制」）
- `0.5 SD 效应：n = 365 时下界 > 0 的比例 ≥ 0.6`（功效健全性）
- `三态：n < 60 恒为 observing`
- `三态：下界 > 0 → helps；上界 < 0 → noDifferenceOrHarm`
- `固定因子（p = 1）的单元对该因子系数无贡献`
- `第一读段：isFirst = 1 且走动列为 0；W 系数只由 k ≥ 1 识别`
- `ȳprev 只用严格更早的日`
- `不合格单元（EXOGENOUS 日、急性候选日、兜底截断）不进分析`
- `零方差协变量列被确定性丢弃并记录`
- `非平稳：近 28 天反号 → decaying；近 28 天单元 < 15 不判`
- `心率：覆盖 < 60% 的单元不进心率分析；方向按 CS 定号`
- `远端：按日聚合暴露，以次个周期的 d 为结局`
- `调节：n < 150 不出；journal 未导入时无 alcohol`
- `坡度档与臂独立的合成数据：g 含不含 tier 的主效应估计之差 < 1 个 SE`（随机化下无混淆的数值见证）
- `单元顺序打乱，分析结果逐位相同`
- `ExperimentAnalysis Codable 往返 ==`

**变异验证**
1. HAC 不按日聚合（逐单元）→ 「复制成同日两条 SE 不变」红。
2. m(n) 换成 1.96 → 零效应 α 测试红（重复看会膨胀到 0.2 以上）。

**提交信息**：`feat(experiment): 实验分析——中心化回归、按日聚合 Newey–West（滞后 7 天）、渐近置信序列（n* = 60）、三态、近 4 周非平稳、心率与远端次要结局`

---

## Task 10：实验生命周期与回写个人节奏默认值；周任务运行器

**目标**：规格 9.2–9.4 的「何时下结论」与「结论回写成个人节奏默认值」。前 12 个月 p 固定（不做结局自适应）；结论只用来**停止随机化并固定赢家**，这在任意时刻有效的置信序列下是允许的可选停止。

**规则**
- 周任务：每个 ISO 周（`WeekIndex`，周一起）第一次结算成功后跑一次；读全部单元 → `ExperimentAnalyzer.analyze` → 落 `experimentAnalysis` 事件 → `ExperimentLifecycle.advance` → 状态存 SharedDefaults `"experiment.lifecycle"`，并落 `experimentLifecycle` 事件（只在模式变化时）。
- **下结论**（每个因子，只看主结局）：状态为 helps 或 noDifferenceOrHarm、n ≥ 60、未 decaying，**连续两次有新合格单元的周分析同号**（抗单周抖动）→ 结论：helps → `fixedHigh`，noDifferenceOrHarm → `fixedLow`。中间任一（有新合格单元的）周不满足即清零计数。
- **没有新合格单元的那一周不投票**（裁定 R4-10-1，2026-09-24 线末核验落地）：该因子在自评回归里处理列非 0 的行中最晚的单元起点（`OutcomeAnalysis.latestUnitStart`）不晚于上次计票时记下的截止（`ExperimentLifecycleState.votedThrough`）——一周没读书，那周的分析只是把同一批数据再看一遍，算作第二票等于同一份证据看两遍就定案。这一周连号计数原样保留（不加、不清零），一年期限照常按时间走。按单元起点（绝对时刻）比，不按日序号；最后一天的单元被次夜改标剔除、截止往回退时同样不算新数据。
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
    public var votedThrough: [ExperimentFactor: Date]          // 上次计票时的数据截止（R4-10-1）；缺键 = 没计过票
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
- `没有新合格单元的那一周不投票，连号计数不变（裁定 R4-10-1）`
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

## Task 11：精神预报自评校准（规格 10.3；阶段 3 附录 A「例程阶段 4」）

**目标**：规格 10.3「≥ 40 条自评后，在 θ ∈ [0.25, 0.45]、A₁₂ ∈ [0.04, 0.16]、E₀ ∈ [0, 0.4] 的网格上取与自评 Spearman 相关最高的组合，每 4 周重跑一次，参数每次最多移动网格一步」。网格与节拍常量已在 `SceneConstants.Forecast.Calibration`，例程没做，`SceneService` 三处写死 `.initial`。

**裁定**
- **相关的对象是天气档，不是连续的 R**：R 与 θ 无关，拿 R 算 Spearman 时 θ 不可识别；天气档（晴 0 / 多云 1 / 雨 2）同时依赖 θ、A₁₂、E₀。目标 = ρ(自评, −天气档)，即雨越多自评越低时最大。并列用中位秩（Pearson on mid-ranks）。
- 天气档按参考时刻取：从起床用候选参数跑 `WeatherForecaster.timeline`，取参考时刻生效的那一档（滞回由此正确体现）。
- 标签：会话结束自评时落 `forecastLabel` 事件 {参考时刻 = 会话结束, 自评, 当时场景用的 `ForecastInputs`}。没有预报输入（无主睡眠且无心率）不落。以后的分段自评（Task 8 `segmentRated`）同样落，参考时刻 = 该读段结束。
- 一步 = 每个参数 ∈ {当前 − 步, 当前, 当前 + 步} ∩ 网格，≤ 27 个候选；取 ρ 最大者，严格更大才移动，并列保持当前（再取移动总步数少者、再按 (θ, A₁₂, E₀) 字典序）。
- 用最近 26 周的标签（≥ 40 条才跑）；每 4 周跑一次（`WeeklyJob.everyWeeks = 4`）。τ、φ₂₄、W 不参与（规格）。
- 校准结果存 SharedDefaults `"forecast.calibration"`，每次运行落 `forecastCalibration` 事件；widget 不受影响（天气时间线由 app 预算进快照）。

**Files**
- `Sources/SceneEngine/ForecastCalibration.swift`（新）、`SceneEngine.swift`（3.2.0）
- `Sources/AppCore/SceneService.swift`（`forecastParameters` 注入、`currentForecastInputs()`）、`FocusSessionService.swift`（自评时落标签）、`ForecastCalibrationJob.swift`（新）

**Interfaces**

Consumes：`WeatherForecaster.timeline(from:until:step:inputs:parameters:)`、`Weather`、`ForecastInputs`、`ForecastParameters`、`SceneConstants.Forecast.{timelineStep, Calibration}`、Task 10 `WeeklyJob`。

Produces：
```swift
// SceneEngine
public struct ForecastLabel: Sendable, Equatable, Codable {
    public let referenceTime: Date
    public let rating: Int
    public let inputs: ForecastInputs
}
public struct ForecastCalibrationRun: Sendable, Equatable, Codable {
    public let ranAt: Date
    public let labels: Int
    public let from: ForecastParameters
    public let to: ForecastParameters
    public let rhoFrom: Double?
    public let rhoTo: Double?
}
public struct ForecastCalibrationState: Sendable, Equatable, Codable {
    public var parameters: ForecastParameters
    public var lastRunAt: Date?
    public static let initial: ForecastCalibrationState   // parameters = .initial
}
public enum ForecastCalibrator {
    public static let labelWindowWeeks = 26
    public static func weatherOrdinal(label: ForecastLabel, parameters: ForecastParameters) -> Int?
    public static func spearman(_ x: [Double], _ y: [Double]) -> Double?     // 任一侧零方差 → nil
    public static func objective(labels: [ForecastLabel], parameters: ForecastParameters) -> Double?
    public static func step(state: ForecastCalibrationState, labels: [ForecastLabel], now: Date) -> (state: ForecastCalibrationState, run: ForecastCalibrationRun?)
}
// AppCore
extension SceneService {
    /* init 末尾加 */ forecastParameters: @escaping @Sendable () -> ForecastParameters = { .initial }
    public func currentForecastInputs() async -> ForecastInputs?
}
public struct ForecastCalibrationJob: WeeklyJob { /* id "forecastCalibration"，everyWeeks 4 */ }
```

**测试清单**
- `Spearman：无并列时等于秩相关黄金值；并列用中位秩`
- `Spearman：一侧零方差返回 nil`
- `天气档：同一输入 θ 降低时雨不减少（单调）`
- `天气档：从起床跑时间线取参考时刻那一档（滞回生效）`
- `少于 40 条不跑`
- `距上次不足 28 天不跑`
- `每个参数最多移动一步且不出网格`
- `并列保持当前参数`
- `按已知 θ*、A₁₂* 生成的合成标签：多轮后落到真值的邻格内`
- `τ、φ₂₄、W 前后不变`
- `自评时落 forecastLabel；没有预报输入时不落`
- `SceneService 用校准后的参数出天气时间线`

**变异验证**：1. 允许一次两步 → 「最多一步」红。2. 目标改用连续 R → 合成收敛测试在 θ 上红。

**提交信息**：`feat(scene): 精神预报自评校准——四周一次、≥ 40 条、θ / A₁₂ / E₀ 邻格搜索取与自评 Spearman 最高者，每次最多一步`

---

## Task 12：通知决策——急性红色事件与升级限流、周报选题、抑制、PPV 收紧

**目标**：规格 7.4 / 7.1 的推送决策，只做逻辑与调度接线，不做文案定稿与界面：急性红色 ≤ 1 条/日且豁免周预算；「红色后同一事件 7 天内最多再报 1 次升级」归推送层（承接清单第二节，引擎只输出 `cusumIsRed` 与 `lastRedDay`）；周报每周日晚一条、正文就是一条发现；「有用 / 无关」反馈滚动估 PPV，PPV < 50% 的检测器收紧；设备不一致（Task 6）与「急性交给 WHOOP」抑制。

**规则 A：急性**
- 输入：每个结算周期的 `engineRun`（`DailyEngineOutput`）。红夜 = `cusumIsRed`。
- **事件分段**：红夜 t 与上一个红夜相隔 > 7 天 → 新事件，否则同一事件。
- **推送**：事件里第一个**实际送出**的红夜 → `acuteInitial`。之后以首推日 p0 为锚，窗口 W_j = (p0 + 7(j−1), p0 + 7j]，每个窗口至多一条 `acuteEscalation`（窗口内第一个红夜）。清零后持续病程约每 3–4 天再红一次，因此实际是每周至多一条跟进。
- **幂等**：id = `"acute.<cycleID>"`；同一周期（临时 → 正式、修正）永不重推。
- **日上限**：最后一道经现有 `AcuteNotificationGate`（≤ 1 条/当地日）。
- **抑制**（被抑制的红夜不推，但仍算进事件；解除后同一事件的下一个红夜按首推发）：`CrossSourceRHRStatus.isInconsistent`；`AppPreferences.defersAcuteAlertsToWhoop`；`readiness` 不含 acute；收紧级 L_a > 0 且 `cusumStatistic < (1 + 0.25 L_a) × cusumThreshold`（阈值缺失且 L_a > 0 → 不推）。
- **时刻**：07:00–22:00 内立即，否则顺延到下一个 07:00（裁定值，规格未给）。app 在前台 → 横幅通道（呈现属 UI，这里只给通道）。
- **R3 撤销**：已推送的夜后来被改标 TRANSIENT_IMMUNE（`EngineService` 暴露当前 `relabels`）→ 追加 `notificationRevised`，不推送（规格「通知历史改写为短暂扰动，已恢复」）。

**规则 B：周报**
- 送达时刻：下一个周日 20:00 当地（裁定值，规格只说「星期日晚」）；id = `"weekly.<WeekIndex>"`。每次结算与 app 进前台都重算并覆盖同一 id；无候选则取消。
- 候选 = 上次周报送达之后的 `finding` 事件：长期层（`exceedsMDC && exceedsMCID`）与行为层；超过 4 周仍未送出的作废。
- 过滤：设备不一致 → 丢 sleepRHR 长期发现；同 (层, 键, 方向) 56 天内送过 → 丢（`EngineParameters.Reporting.findingDedupDays`，与 Task 1 同口径）；收紧：长期 L_l → |Δ| ≥ (1 + 0.5 L_l) × MCID，行为 L_b → P(下降) ≥ [0.95, 0.975, 0.99][L_b]；`readiness`。
- 优先级：长期恶化 > 长期好转 > 行为下降 > 周动作（`WeeklyActionCandidate`，ActionEngine 以后给，现在恒 nil）。同类按幅度比（|Δ|/MCID；行为 |累计变化|/实际意义阈）降序，并列按 `FeatureKey.allCases` 顺序。只选一条。
- 送达确认：app 下次运行发现 `now ≥` 某条已预约周报的送达时刻 → 追加 `notificationSent`（去重与 PPV 的依据）。

**规则 C：四要素**（规格 7.4）以结构化 `NotificationFacts` 给出：变了什么（层、键、方向）；有多确定（连续 N 晚 / 8 周累计）；最可能的原因——急性按当夜标签 TRAINING > LATE > WEEKEND，否则「常见外因」；长期 / 行为若同窗有 TST 或步数的行为发现且方向相符则指名，否则空；一件事（周动作，暂空）。`NotificationCopy.render` 是占位文案，只保证不出现禁用词，定稿在 UI 阶段。

**规则 D：PPV 收紧**
- `notificationFeedback` 事件 {id, 层, useful}。每层按时间折叠：窗口 = 上次收紧之后最近 10 条；≥ 6 条且有用率 < 0.5 → 收紧一级（最多 2 级）并清窗；两次收紧至少隔 56 天。只收紧不自动放宽（放宽要人裁）。
- 默认 readiness 三层全开：急性确认层的 h 本就是在用户自己的残差上按 ARL0 120 校的（规格 7.1），规格 13 要的「用户自身 8 周回放」由 Mac 工具出报告（`dv-inspect` 第 3 节；Task 1 已由回放实验室完成，`FindingRateReport` 不再单独实现）；报告不达标由 Roger 在调试页关掉该层（`"notification.readiness"`）。

**Files**
- `Sources/ModelEngine/DailyEngineOutput.swift`、`EngineRunner.swift`（`cusumThreshold`：当夜生效阈值 h × 倍数；只加输出字段、不改任何数值，不升版本）
- `Sources/Ingestion/EngineService.swift`（`currentRelabels()`）
- `Sources/AppCore/NotificationDecisions.swift`（新：`AcutePushPolicy`、`WeeklyDigestPolicy`、`DetectorTightening`）、`NotificationRecord.swift`（新）、`NotificationCopy.swift`（新）、`NotificationCoordinator.swift`（新）、`AppCoreConstants.swift`（`Notification.*`、`Weekly.*`）、`TriggerHub.swift`（结算后、进前台时调协调器）
- App target：`UNNotificationCategory`（「有用 / 无关」两个动作）注册与回调转发到 `NotificationCoordinator.recordFeedback`（薄适配器，不是界面）

**Interfaces**

Consumes：`DailyEngineOutput.{cusumIsRed, cusumStatistic, labels, activeLayers, dayIndex}`、`EngineFindingEvent`、`LongTermFinding.{key, cumulativeChange, isImprovement, exceedsMDC, exceedsMCID}`、`BehaviorFinding.{key, probabilityDeclining, cumulativeChange}`、`EngineParameters.LongTerm` 的 MCID、`EngineParameters.Behavior` 的实际意义阈、`EngineParameters.Reporting.findingDedupDays`、`AcuteNotificationGate.permitAcuteRed()`、`NotificationScheduling`、`NotificationRequestSpec`、`AppPreferences.defersAcuteAlertsToWhoop`、Task 6 `EngineService.latestCrossSourceStatus()`、`WeekIndex`、`VitalsStore.{events(kind:from:to:), appendEvent}`。

Produces：
```swift
// ModelEngine
extension DailyEngineOutput { public let cusumThreshold: Double? }   // 缺键 nil；未激活 CUSUM 的夜 nil
// Ingestion
extension EngineService { public func currentRelabels() -> [Int: ContextLabel] }
// AppCore
public enum NotificationLayer: String, Sendable, Codable, CaseIterable { case acute, longTerm, behavior }
public enum NotificationKind: String, Sendable, Codable { case acuteInitial, acuteEscalation, weekly }
public enum DeliveryChannel: String, Sendable, Codable { case push, banner }
public enum CauseHint: Sendable, Equatable, Codable { case label(String), covariate(String), commonExternal }
public struct NotificationFacts: Sendable, Equatable, Codable {
    public let layer: NotificationLayer
    public let featureKey: String?
    public let worsening: Bool?
    public let consecutiveNights: Int?
    public let windowWeeks: Int?
    public let cause: CauseHint?
    public let action: String?
}
public struct NotificationRecord: Sendable, Equatable, Codable {
    public let id: String
    public let kind: NotificationKind
    public let cycleID: String?
    public let dayIndex: Int?
    public let deliverAt: Date
    public let channel: DeliveryChannel
    public let facts: NotificationFacts
}
public struct AcuteNight: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int
    public let isRed: Bool
    public let statistic: Double
    public let threshold: Double?
    public let labels: [String]
}
public struct NotificationGuards: Sendable, Equatable {
    public let deviceInconsistent: Bool
    public let acuteDeferredToWhoop: Bool
    public let readiness: Set<NotificationLayer>
    public let tightening: [NotificationLayer: Int]
    public let appInForeground: Bool
}
public enum AcutePushDecision: Sendable, Equatable { case none(reason: String), deliver(NotificationRecord) }
public enum AcutePushPolicy {
    public static func decide(tonight: AcuteNight, history: [AcuteNight], delivered: [NotificationRecord],
                              guards: NotificationGuards, now: Date, calendar: Calendar) -> AcutePushDecision
}
public struct WeeklyActionCandidate: Sendable, Equatable, Codable { public let actionID: String; public let text: String }
public struct DigestCandidate: Sendable, Equatable, Codable {
    public let layer: NotificationLayer
    public let featureKey: String
    public let worsening: Bool
    public let magnitudeRatio: Double
    public let probability: Double?          // 行为层 P(下降)
    public let recordedAt: Date
}
public enum WeeklyDigestPolicy {
    public static func nextDelivery(after: Date, calendar: Calendar) -> Date
    public static func candidates(findings: [(event: EngineFindingEvent, recordedAt: Date)]) -> [DigestCandidate]
    public static func select(candidates: [DigestCandidate], delivered: [NotificationRecord], guards: NotificationGuards,
                              since: Date, weeklyAction: WeeklyActionCandidate?, deliverAt: Date, weekIndex: Int) -> NotificationRecord?
}
public struct NotificationFeedback: Sendable, Equatable, Codable { public let notificationID: String; public let layer: NotificationLayer; public let useful: Bool; public let at: Date }
public enum DetectorTightening {
    public static func levels(feedback: [NotificationFeedback]) -> [NotificationLayer: Int]
}
public enum NotificationCopy { public static func render(_ facts: NotificationFacts) -> (title: String, body: String) }
public actor NotificationCoordinator {
    public init(store: VitalsStore, engine: EngineService, scheduler: any NotificationScheduling, gate: AcuteNotificationGate,
                defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar,
                isForeground: @escaping @Sendable () -> Bool)
    public func afterSettlement() async      // 急性决定 + 周报重算
    public func appBecameActive() async      // 周报送达确认 + 重算
    public func recordFeedback(notificationID: String, useful: Bool) async
}
```

**测试清单**

急性
- `事件首个红夜推 acuteInitial`
- `7 天内第二个红夜推一次升级，第三个不推`
- `第 8–14 天窗口再允许一次升级`
- `相隔 > 7 天无红 → 新事件`
- `同一周期重结算不重推`
- `当日已推一条 → 第二条被日闸拒绝`
- `设备不一致期间的红夜不推；解除后同一事件的下一个红夜按首推发`
- `急性交给 WHOOP 时不推`
- `收紧一级：统计量 < 1.25 h 不推；阈值缺失且收紧 > 0 不推`
- `22:00 后的决定顺延到次日 07:00`
- `前台走横幅通道`
- `已推的夜改标 TRANSIENT_IMMUNE → 追加 notificationRevised、不推`

周报
- `下一个周日 20:00（跨夏令时按当地钟点）`
- `优先级：长期恶化 > 长期好转 > 行为下降 > 周动作`
- `同类按幅度比降序，并列按 FeatureKey 顺序`
- `56 天内同层同键同方向不重复`
- `设备不一致时丢 sleepRHR 长期发现`
- `没有候选时取消本周 id`
- `每次重算覆盖同一 id`
- `超过 4 周未送出的候选作废`
- `收紧一级：长期层要求 |Δ| ≥ 1.5 × MCID；行为层要求 P ≥ 0.975`

PPV
- `≥ 6 条且有用率 < 0.5 → 升一级并清窗`
- `两次收紧至少隔 56 天`
- `最多两级`

文案与接线
- `占位文案不含禁用词（疾病、风险、死亡、ARL、后验、应该、必须）`
- `协调器：结算后急性决定落 notificationSent 并调度；周报落 notificationScheduled`
- `送达确认：过了送达时刻的周报在下次运行落 notificationSent`
- `反馈事件落库并进入收紧计算`

**变异验证**
1. 升级窗口改成以「上一个红夜」为锚（滑动）→ 「第 8–14 天窗口」「第三个不推」至少一条红。
2. 去重窗口 56 → 0 → 「56 天内不重复」红。

**提交信息**：`feat(notify): 通知决策——急性红色按事件分窗限流升级、设备不一致与交给 WHOOP 抑制、周报单条选题与去重、有用 / 无关反馈收紧阈值`

---

## 闸口

**地基闸（Task 5 之后，一次）**：只问方向与结构。
1. Task 1 的零假设年率：三层是否在预算内；不在预算内的层怎么裁（本计划不调阈值）。
2. 2.4.0 → 2.6.0 三次升版：「新版本在旧输入上逐位相同」的测试是否真的覆盖了未触及的路径；检查点续跑跨版本是否只全量一次。
3. 影子滤波器的输入是否与主滤波器逐项相同（改标、协变量、冻结、第 15 夜替换、硬件更换）。

**风险名单**（只有这四个任务在各自完成后审一次；名单外实现者自测 + 控制者看一眼 diff）
- Task 5：动快照布局与重放 / 检查点路径，失败是静默的（换错状态不会崩）。
- Task 8：Schema 迁移 + 会话开始路径，单元没写进去不会有任何报错。
- Task 9：统计量错了照样出数（方差、自由度、日聚合），只有模拟测试能看见。
- Task 12：抑制与限流的错误表现为「该推的没推」，最难被发现。

**收口闸（Task 12 之后，唯一一次跨任务审查）**：只看接缝，findings 一轮修完。
1. 数据链：`plan` → 单元入库 → 结束 / 自评 / 补填 → 分析 → 生命周期 → `PersonalRhythm.resolve` → 下一场会话的 `rhythms`，一条合成的「十周」端到端测试在 AppCore 里走通。
2. 确定性：同一库两次跑周任务，`experimentAnalysis` 与生命周期状态逐位相同。
3. 版本：真机库从 2.3.0 升到 2.6.0 只全量重放一次；V3 → V4 迁移在带阶段 3 数据的库上。
4. 通知抑制链：Task 6 的状态、`defersAcuteAlertsToWhoop`、readiness、收紧四者在 `NotificationGuards` 里一一接上。
5. 本计划「承接清单逐条判断」表逐条勾；规格同步改动（附录 A）逐条勾。

---

## 需要真实数据校准的参数清单（与 Mac 分析工具对接）

Mac 工具（`dv-inspect`，devicectl 从 App Group 容器拷库）能读到的：`RawObservation`、事件日志（`engineRun`、`finding`、`degraded`、`crossSourceRHR`、`discountReselection`、`experimentAnalysis`、`forecastLabel`、`notification*`）、`ExperimentUnitRecord`、`FocusSessionRecord`；并可链接 Swift 包直接调用 `EngineRunner`、`FeatureModelSpecs.spec(for:profile:levelDiscount:)`、`FindingRateReport`、`ExperimentAnalyzer`、`ForecastCalibrator`。

| # | 参数（现值） | 所在 | Mac 工具要算的量 | 改值规则 |
|---|---|---|---|---|
| 1 | 跨源 RHR 期望差 [0, +10] bpm | `CrossSourceRHRCheck.expectedDifference` | Roger 全部日子的 D_d 分布（中位数、5–95%）；前 8 周稳定期的中位数 | 稳定期中位数落在区间外 → 区间改为「稳定期中位数 ± 5 bpm」；规格 4.4 同步 |
| 2 | 连续越界 14 天、窗 28 天、每源 ≥ 14 值 | 同上 | 两源的日缺失率；D_d 的日间抖动 | 缺失率 > 30% 时每源最少值降到 10 |
| 3 | δ 网格 {0.95…0.98}、燃烧期 14、最少 42、门槛 1.0 nat；趋势块不重选 | `EngineParameters.FeatureModel` | 各键 ℓ(δ) 曲线（含三个趋势特征的 ℓ(δ_trend)）；门槛处的 BF 分布 | 某趋势特征在 0.95 或 0.98 上 ln BF > 3 → 再议是否纳入重选（需先重跑 Task 1 回放） |
| 4 | CUSUM AR(1) φ（实机清单第 5 项） | 引擎快照 `calibration` | Roger 夜间 RHR 残差的 φ̂ 与 95% 区间 | φ̂ 超出模拟网格 → 扩网格 |
| 5 | 三层年发生率预算：长期 ≤ 2、行为 ≤ 4、急性红 ≤ 3 | 规格 7.4；Task 1 | 真实数据全量回放的 `FindingRates`；逐条人工标注有无意义 | 某层超预算或人工判定无意义率 > 50% → 该层 readiness 关，交收口后裁定阈值 |
| 6 | 观测噪声初值（RHR 2.0、ln rMSSD 0.15、RR 1.0 …） | 规格 5.6 | 一阶差分方差的一半（规格 5.6 的重估口径）与 DLM 在线 S 的比值 | 比值偏离 > 2 倍 → 改初值（冷启动期才有影响） |
| 7 | 实验：n* = 60（CS 最紧处） | `ConfidenceSequence` | 每周合格单元数、有自评的比例 | 预计 6 个月单元数远离 60 → n* 改为「6 个月预计单元数」（改前跑零假设测试） |
| 8 | 实验：自评 SD 与日内相关 | Task 9 | 自评的残差 SD、同日单元残差相关、日间自相关到滞后 7 | 日间自相关在滞后 7 仍 > 0.2 → HAC 滞后改 14 |
| 9 | 迟到补填窗 48 h、覆盖门 60% | `ExperimentUnitService` | 会话结束时与 +2 h / +24 h / +48 h 的心率覆盖分布 | 48 h 时覆盖仍 < 60% 的比例 > 20% → 延长到 72 h |
| 10 | 自评归属：走动段内结束归前一读段 | `RatingAttribution` | `ratingDelayMinutes` 分布 | 中位延迟 > 5 分钟 → 改为只收读段内结束的自评 |
| 11 | 走动采纳 80 步/分 | `FocusConstants.walkAdoptionStepsPerMinute` | 走动段步频分布（按臂分） | 10 分钟臂中位步频 < 60 → 采纳门改 60 |
| 12 | 精神预报校准：≥ 40 条、26 周窗、每 4 周、一步；标签只收本人结束的读书会话（运动会话、兜底收尾不收；Task 11 裁定） | `SceneConstants.Forecast.Calibration`、`ForecastCalibrator`、`ForecastLabelRecorder` | 在 Roger 标签上的 ρ 曲面（27 邻格与全网格）；`forecastCalibration` 事件的参数轨迹；运动会话自评与天气档的秩相关（另算，不进校准） | 曲面在 ±0.05 内平坦 → 冻结校准（不再移动）；运动会话自评与天气档同向且 ρ 与读书会话相当 → 再议纳入 |
| 13 | 通知时刻：周日 20:00；急性 07:00–22:00 | `AppCoreConstants.Weekly` / `.Notification` | 主睡眠 end 的 28 日中位数、入睡中位数 | 按 Roger 作息改；属于偏好，也可给设置项 |
| 14 | 开放周期 `updated_at` 是否随 strain 变（实机第 0 项） | Ingestion 编排器 | 同一开放周期 `RawObservation` 的 `updated_at` 变化序列 | 会变 → 开放周期只看 `timezoneOffset`（承接第二节） |
| 15 | 急性基线最少有效夜 10 | `EngineParameters.Baseline` | 夜缺失率与 15 夜窗内有效夜分布 | 不可用率 > 5% → 降到 9 并重跑 Task 1 |
| 16 | TRAINING 当夜 strain 两种取法 | `ContextLabelSequencer` | 逐夜比较 `previousCycle.strain` 与 `rows[t−1].strain` | 出现差异 → 开任务统一为 `rows[t−1]` |
| 17 | PPV 收紧：窗口 10、最少 6、间隔 56 天、两级 | `DetectorTightening` | 上线后反馈条数 / 月 | 每月反馈 < 2 条 → 最少条数降到 4 |
| 18 | 实验：`minimumClaimDays = 56`（回归里有单元的日历日 ≥ 56 才出结论态与次要结局方向；裁定 R4-9-1） | `ExperimentConstants.Analysis` | 自评残差的日内相关（同日单元）与方差、每周有单元的日数；在真实单元上重放每周分析，看 56 天之前 CS 越界的次数 | 依据：零效应模拟（每日约 3 个单元）只用 n ≥ 60 一道门时误报间隔 11.1% / 走动 7.5%，加 56 天门后 3.3% / 4.3%。真实数据的日内相关明显低于模拟（< 0.1）→ 可降到 42 天（先重跑零假设测试确认 ≤ 5%）；明显更高（> 0.4）或每周有单元的日数 < 4 → 维持或升到 84 天 |
| 19 | 实验：定案要连续两次有新合格单元的周分析同号（`requiredStreak = 2`；没有新单元的周不投票，R4-10-1） | `ExperimentConstants.Lifecycle` | 在真实单元上逐周重放分析：结论态相邻两周翻转（有帮助 ↔ 还在观察）的次数 | 翻转一年 > 2 次 → 升到 3；从不翻转 → 维持（置信序列本身已任意时刻有效，这一条只是抗抖动，不降到 1） |

---

## 附录 A：规格同步改动（随任务提交）

| 任务 | 规格位置 | 改动 |
|---|---|---|
| 2 | 5.6「其他特征」表 | 加「实现」列：宽先验 + 消费方门控（理由见阶段 4 Task 2） |
| 3 | 5.2 WEEKEND 行 | 判定写成「次日为休息日（周末或公共假日，按居住地静态表，含调休）」 |
| 5 | 5.1 折扣因子段 | 写明网格 {0.95, 0.96, 0.97, 0.98}、只对局部水平块、对数贝叶斯因子 ≥ 1 |
| 5 | 5.7 硬件更换 | 控制者裁定 R4-4-1：×10 只作用于水平分量（修订阶段 2 R-3-1），撤掉 Task 4 的 70 天长期层静默期 |
| 裁定 R4-5-1 | 7.1 确认层、13、15 参数表 | 「统计量 > 0 冻结 DLM 水平」设上限 28 天（第 29 天起恢复更新，统计量与报红不变）；依据 `docs/replay-results.md` 第 11 节回放（ModelEngine 2.7.0） |
| 裁定 R4-5-2 | 5.2 标签表后、13 | TRAINING 夜与确认层冻结期的部分更新改为限制增益的全矩阵 Joseph 形式（修订阶段 2 R-3-4，协方差保持正定）；依据 `docs/replay-results.md` 第 11.3、12 节回放（ModelEngine 2.8.0） |
| 6 | 4.4 一致性检查 | 写明日间 RHR 取法、D_d 公式、「最近 14 天全部越界」的无状态判定 |
| 9 | 9.2「调节变量」句、9.3 功效段 | 调节变量改为「随机化下不混淆，调节是次要分析」；功效按置信序列重写（1.0 / 0.64 / 0.42 SD） |
| 9 | 9.3「g 含星期几」 | 改为休息日指示 |
| 11 | 10.3 校准段 | 写明相关对象是天气档 |
| 12 | 7.4 推送规则 | 写明事件分段、按首推日分窗的升级、周报优先级与 56 天去重、PPV 收紧规则 |

## 附录 B：自审记录（起草后）

1. **签名引用核对**：各任务 Consumes 的现有签名逐个对照了 `Sources/`：`FocusSessionMachine.plannedSegments(kind:start:rhythms:)` 已有每对节奏的注入点；`FocusEvent` 只在内存归约（grep 核对），改关联值不涉及持久化；`FeatureModelSpecs.spec` 只有 `EngineRunContext` 两处调用；`FeatureRowDigest` 有 `Mirror` 覆盖测试，加字段必先红；`AppleDailyRecord` 合成 Codable 对可选字段缺键解出 nil。
2. **规格 9.2 与 10.5 的自评矛盾**：9.2 说「下一读段结束时的自评、同日可得多次」，10.5 只有会话结束时一次自评。本计划不改 UI：会话结束自评按 `RatingAttribution` 归到一个读段；`segmentRated` 为以后「起身时一键自评」留好入口。在那之前主结局每场至多一条，心率次要结局每个读段都有。已写进 Task 8 与方法页。
3. **随机化时机等价性**：一次抽完 6 对与逐段抽是同一分布（独立、p 固定、不看结局）；唯一的差别是用户可能在 Live Activity 里看到后面几段的长度（预期效应）。ȳprev 只用严格更早的日，不受它影响；本段自评是否受「知道下一段多长」影响无法排除，写进方法页的局限。
4. **置信序列的代价**：固定 n 的功效数（规格 9.3）在任意时刻可停时要乘约 1.5；已在 Task 9 写明并进方法页。没有改成固定 n 检验——规格明确要可随时看。
5. **δ 重选为何不事后回放**：DLM 水平冻结依赖当天 CUSUM 状态，历史上不存；影子滤波器是唯一能做到「换入即等于从头跑」的办法，代价只在前 12 周。
6. **趋势块不重选**：规格 5.1 只说 δ_level；趋势折扣是阶段 2 的裁定值，且 Task 1 的长期层误报率是在它固定时测的。列入校准清单第 3 条。
7. **硬件更换的额外动作**（检测器与 SWC 重置、基线下界）超出规格 5.7 原文，理由是阶跃偏移会让滞后基线连报约 3 周；代价写明（约 17 夜急性静默）。
8. **跨源检查每次都算**而不是每周：判定不变、成本可忽略；事件仍按周留痕。
9. **公共假日的数据来源**：只允许从官方原文抄录，计划里不写任何具体日期，避免凭记忆出错。
10. **通知默认全开**的理由写在 Task 12 规则 D；Mac 工具的真实数据回放是人工闸，不是代码闸。
11. **ActionEngine 不在委托范围**：Task 12 的 `WeeklyActionCandidate` 与周报优先级已给它留位；建议作为追加任务或独立计划。
12. **测试数**：8 + 6 + 16 + 8 + 15 + 13 + 16 + 19 + 23 + 12 + 12 + 28 = 176（新增；现有约 1,556 条不计）。
