# 阶段 3：年龄引擎、场景引擎、组件与读书专注 实现计划（精简简报格式）

> **2026-09-25 注（阶段 6 计划裁定 R-P6-33，产品改名 Longroad）**：本计划里的反向域名标识符已直接替换为改名后的值（`com.thinkspace.dualvitals…` → `com.longroad.app…`，App Group `group.com.longroad.app`）；其余文字是历史记录，原样保留。

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. 本计划只给签名、规则与测试名，**不给代码**；实现者自己写。每个任务先写测试再写实现（红 → 绿），完成后跑本任务的变异验证再提交。

**Goal:** 把规格第 6 节（基准年龄与微生命）、第 10 节（山坡小人）、第 10.5 节（读书专注）落成三个纯值语义的包（`AgeEngine`、`SceneEngine`、`FocusSession`）、一个 Xcode 工程（app + widget）、Storage V3，以及规格 11.2 数据流里 Settlement → SceneEngine → WidgetKit / app 屏 / Live Activity 那一段；同时认领 `docs/history/phase3-carryover.md` 第一节十条。

**Architecture:** 引擎包不 import SwiftData / HealthKit / os / ActivityKit / WidgetKit；输入输出都是 `Sendable` 值类型；同一输入逐位相同的输出。`AgeEngine` 依赖 `VitalsCore` + `ModelEngine`；`SceneEngine` 只依赖 `VitalsCore`（在允许集合 {VitalsCore, ModelEngine} 之内，不需要 ModelEngine，widget 进程因此更轻）；`FocusSession` 只依赖 `VitalsCore`。两个跨包共享的值类型（`StatusTier`、`MicrolifeLadder`）放 `VitalsCore`。SwiftUI 视图只读 `SceneParameters` 画图，不做任何语义计算。

**Tech Stack:** Swift 6.2 严格并发，Swift Testing，xcodegen 生成工程，SwiftUI `Canvas`/`Path`，WidgetKit + AppIntents + ActivityKit，SwiftData V3。

---

## Global Constraints

阶段 1、2 的全局约束继续有效（`2026-09-12-phase1-data-foundation.md`、`2026-09-14-phase2-model-engine.md` 的 Global Constraints）。本阶段新增与加强：

- **依赖边界**：`AgeEngine` → {Foundation, VitalsCore, ModelEngine}；`SceneEngine` → {Foundation, VitalsCore}；`FocusSession` → {Foundation, VitalsCore}；`SceneRendering` → {SwiftUI, SceneEngine, VitalsCore}；`AppCore` → 全部包但**不** import ActivityKit / WidgetKit / BackgroundTasks / UserNotifications（这些只在 app target 的薄适配器里）。widget target 链接 Storage、SceneEngine、FocusSession、SceneRendering、VitalsCore，**不**链接 Ingestion、WhoopClient、ModelEngine、AgeEngine。
- **确定性**：三个引擎包内禁止 `Date()`、`Date.now`、`Calendar.current`、`TimeZone.current`、系统随机数、`Task`；时刻由调用方传入，日历用 `Calendar.deterministic(offset:)` 的同款（`SceneEngine` 自带一份同定义的 `Calendar.sceneCalendar(offset:)`，不为此依赖 ModelEngine）。`[K: V]` 遍历前按键排序。
- **UI 只读**：`SceneRendering`、widget、app 屏只消费 `SceneParameters` / `SceneTimelineEntry` / `LiveActivityContent`。允许的"计算"仅限几何插值（关键帧相位 → 关节坐标）；坡度、位置、档位、天气、线稿态一律来自参数。
- **常量集中**：`AgeParameters`、`SceneConstants`、`FocusConstants`、`SceneTheme`、`AppCoreConstants` 五处；每条带规格章节号、来源与日期；规格没给数值的加 `// 裁定值，规格未给：<理由>`。任务正文里的表就是常量表的内容，实现者逐条搬。
- **公开类型** `Sendable` + `Equatable`；持久化与跨进程的加 `Codable`；ActivityKit 内容状态加 `Hashable`。`Codable` 往返后 `==`。
- **禁用 API**（沿用）：`try!`、强制解包、`print()`、`DispatchQueue`、`@Published`/`@StateObject`/`@ObservedObject`/`@EnvironmentObject`、手改 `.pbxproj`、`@Attribute(.unique)`。
- **测试命令**：包 `swift test --no-parallel`；app/widget target `xcodebuild test -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`。快照测试在 `swift test`（macOS `ImageRenderer`）里跑，黄金图入库。
- **浮点断言** `isApproximatelyEqual`，容差显式写出。
- **审查节奏：只有一次收口闸**（Task 15 之后，见文末）。不做地基闸、不做逐任务审查。实现者每个任务自测 + 变异验证；控制者只看 diff 一眼。

### 命名与版本

| 项 | 值 |
|---|---|
| `AgeEngine.version` | `"3.0.0"` |
| `SceneEngine.version` | `"3.0.0"` |
| `ModelEngine.version` | `"2.1.0"`（Task 2 改变数值结果：校准夜剔除、黄体期分层） |
| Storage schema | `VitalsSchema.V3` |
| Bundle id | `com.longroad.app` / widget `com.longroad.app.widget` |
| App Group | `group.com.longroad.app`（不变） |
| BGTask id | `com.longroad.app.refresh` |
| 事件种类新增 | `"ageWeekly"`、`"selfRating"`、`"focusSession"`、`"sceneReload"`、`"catchUp"` |
| 快照行新增 | `EngineStateRecord.featureKey == "_ageLag"`（`DisplayLagState` JSON）、`"_bodyShape"`（`BodyShapeState` JSON） |

### 开工前置与实机验证（归 Task 1）

- **开工前置**：`docs/field-validation.md` 第 0 项（WHOOP 周期模型）必须先做完并填结果。结论与 R-1-1 相反时按 R-1-1 末段只改三处，本计划不变。
- Task 1 建完工程后**第一周**做规格 18 节新加的四项（写进 `docs/field-validation.md` 第 12–15 项）：手表心率/步数到手机的延迟分布；`reloadTimelines` 到重绘的延迟与一天 30 次是否限流；自定义样式 `ProgressView(timerInterval:)` 在 systemSmall / accessoryRectangular / StandBy 是否连续动；Live Activity 的更新预算、`staleDate` 时延、收尾保留 15 分钟、`LiveActivityIntent` 能否从组件按钮启动。另把承接清单第二节"开放周期的 `updated_at` 是否随 strain 累积变化"并进第 0 项。
- 实测结果只改常量（`AppCoreConstants.Reload`、`FocusConstants`）与退回路径（第 10.5 节"不动则退回系统样式"），不改任务结构。

### 承接清单落点（`docs/history/phase3-carryover.md` 第一节十条）

| # | 条目 | 落点 |
|---|---|---|
| 1 | 追赶与补拉路径 | Task 11 `CatchUpPlanner` |
| 2 | 导入后事件重复 | Task 11 `EngineService` noSnapshot 去重 |
| 3 | 校准夜不进检测器 | Task 2 `FeatureRow.isDetectorEligible` |
| 4 | 女性用户急性层 + 月经相位真实锚点 | Task 2 `LUTEAL` 标签、分层基线、皮温下限、`MenstrualAnchor` |
| 5 | 组合根构造 `UserProfile`、`ageYears` 整年、seed 持久化 | Task 1 `UserProfileBuilder`、`EngineSeed` |
| 6 | 并发 `settle` 合并 | Task 11 `SettlementCoordinator` 在飞任务 |
| 7 | 观察者两道过滤 | Task 11 `HealthKitSource.hasRecentWhoopSleepWrite` + Task 12 `TriggerHub` |
| 8 | 触发 3/4 注册与三个常量 | Task 12 `BackgroundRefreshPolicy`、`TriggerHub` |
| 9 | 长期层与行为层误报率回放 | **阶段 4 开推送前**（不在本计划；写进阶段 4 计划的第一个任务） |
| 10 | 只读容器路径 | Task 10 `VitalsSchema.readOnlyContainer` + schema 标记文件 |

阶段 2 计划"推迟到阶段 3 的项"的裁定：硬件更换触发（需 `/v2/user/measurement/body` 端点与 fixture）→ **阶段 4**，理由是更换罕见且 ×10 过程噪声的状态机已在；观测噪声独立重估 → **不做**，DLM 共轭在线估计已覆盖，两个常量保留为文档常量；widget 只读路径 → Task 10；月经相位锚点 → Task 2；夜班用户折返点文案 → Task 15 方法页；SRI 与 SBP 长期层通道 → 第二版（R-12-2）。

承接清单第二节的裁定：δ_level 第 12 周重选 → 阶段 4 再评；warmup 先验中心 → **明文接受宽先验**；`Degradation.missing` 淹没 → Task 11 只对夜间五键落 `missing` 事件，白天字段与 vo2Max 缺失是数据不落事件；引擎失败时质量上限 `partial` → Task 11；`RobustBaseline.assess` 只算 RHR 的入口 → Task 2 顺手加 `channels:` 参数。第三节小项本阶段不做，第四节不再提。

---

## 接口契约总览

各任务 Produces 的签名是唯一真相；后续任务的 Consumes 逐字引用。契约不可行时改契约并同步改所有引用它的任务。本节只列跨任务的类型名索引，签名在各任务里。

| 类型 | 定义于 | 消费于 |
|---|---|---|
| `UserProfileBuilder`、`EngineSeed`、`ProfileSettings` | Task 1 | Task 11、12、15 |
| `FeatureRow.isDetectorEligible`、`BaselineOptions`、`MenstrualAnchor`、`ContextLabel.luteal` | Task 2 | Task 4（状态项）、Task 11 |
| `AgeParameters`、`AgeMetric`、`MetricObservation`、`AgeInputs`、`BaselineAgeCalculator`、`RetentionSet` | Task 3 | Task 4、5、11 |
| `AgeInterval`、`DisplayLagState`、`IntegerLag`、`CalibrationGate`、`StatusItem`、`StatusAdjustment`、`WeeklyAgeUpdater`、`BaselineAgeEstimate`、`AgeLineFormatter` | Task 4 | Task 11 |
| `StatusTier`、`MicrolifeLadder`（VitalsCore）；`LifeTable`、`MicrolifeConverter`、`DailyMicrolives`、`DailyMicrolifeSettler`、`MicrolifeLadderBuilder`、`SleepRegularityIndex` | Task 5 | Task 8、9、11 |
| `SleepEpisode`、`ForecastInputs`、`ForecastParameters`、`Weather`、`WeatherTransition`、`TwoProcessModel`、`WeatherForecaster` | Task 6 | Task 8、12 |
| `ActivityBucket`、`ActivityState`、`ActivityRecognizerState`、`ActivityRecognizer`、`Posture`、`PostureMapper`、`SessionOverride` | Task 7 | Task 8、9、12 |
| `SceneParameters`、`SceneInputs`、`SettlementFacts`、`SlopeTier`、`BodyShape`、`BodyShapeState`、`BodyShapeSmoother`、`Spirit`、`SketchFlags`、`SceneComposer`、`PositionMapper`、`SceneSnapshot`、`SceneTimelineEntry`、`SceneTimelineBuilder`、`PostureInterval` | Task 8 | Task 10、12、13、14、15 |
| `FocusKind`、`Segment`、`Rhythm`、`FocusSessionState`、`FocusPhase`、`FocusSessionMachine`、`FocusCost`、`FocusCostCalculator`、`SelfRating`、`LiveActivityContent`、`LiveActivityContentBuilder`、`HeartRateBucket` | Task 9 | Task 10、12、14、15 |
| `VitalsSchema.V3`、`DailySettlementSnapshot`（扩）、`SceneSnapshotRecord`、`FocusSessionSnapshot`、`ReadOnlyVitalsStore`、`VitalsStoreLocation.schemaMarker*` | Task 10 | Task 11、12、14 |
| `AgeService`、`AgeSettling`、`CatchUpPlanner`、`SettlementCoordinator`（扩） | Task 11 | Task 12 |
| `SceneService`、`ReloadBudget`、`BackgroundRefreshPolicy`、`TriggerHub`、`FocusSessionService`、`NotificationPlan`、`HealthKitSource.intradayBuckets` | Task 12 | Task 14、15 |
| `SceneTheme`、`FigureSkeleton`、`FigureRenderer`、`SceneView` | Task 13 | Task 14、15 |

---

## 任务索引

| # | 任务 | 包 / target | 规格 | 承接 |
|---|---|---|---|---|
| 1 | Xcode 工程（xcodegen）、app + widget target、组合根、档案量化与 seed、实机清单 | project.yml, App/, Widget/, Ingestion, HealthKitSource | 11.1, 18 | 第 5 条；实机 0 与 12–15 |
| 2 | ModelEngine 补丁：校准夜不进检测器；女性急性层（LUTEAL、分层基线、皮温下限、月经锚点） | ModelEngine, VitalsCore, Ingestion, HealthKitSource | 5.1, 5.7, 7.1 | 第 3、4 条 |
| 3 | AgeEngine 核：常量表、HR 表 → 年数、收缩、保留比、截断、R⁻¹ 一致性 | AgeEngine | 6.2, 6.3, 13, 15 | — |
| 4 | AgeEngine：区间传播、整数滞后、校准中、状态项与四档、周更器、年龄行 | AgeEngine | 6.4, 6.5 | — |
| 5 | 微生命：寿命表、k、行为当量、截断与粒度、28 天均值、位置阶梯、SRI | AgeEngine, VitalsCore | 6.6, 10.1 | — |
| 6 | SceneEngine：两过程精神预报与天气时刻表 | SceneEngine | 10.3, 13 | — |
| 7 | SceneEngine：活动识别与姿态映射 | SceneEngine | 10.4, 13 | — |
| 8 | SceneEngine：坡度、位置、体型平滑、精神头、线稿态 → `SceneParameters`；时间线展开 | SceneEngine | 10.1, 10.2, 10.6, 13 | — |
| 9 | FocusSession：状态机、节奏表、成本四量、自评、Live Activity 内容模型 | FocusSession | 10.5, 8.2 | — |
| 10 | Storage V3：结算扩列、SceneSnapshot、FocusSession 表、迁移、只读容器 | Storage | 11.1, 11.6 | 第 10 条 |
| 11 | Ingestion：年龄与微生命接进结算、追赶补拉、并发合并、导入去重、观察者过滤 | Ingestion, HealthKitSource | 6.6, 11.4 | 第 1、2、6、7 条 |
| 12 | AppCore：场景服务与 reload 预算、触发中枢与后台任务、专注会话服务与通知 | AppCore, HealthKitSource, App/ | 10.6, 11.4, 11.5 | 第 7、8 条 |
| 13 | SceneRendering：主题令牌、五套骨架与关键帧、Canvas 渲染、快照测试 | SceneRendering | 10.2, 10.6, 13 | — |
| 14 | Widget：timeline provider、五家族 + StandBy、AppIntent 按钮、年龄行、Live Activity 视图 | Widget/ | 10.6, 11.6 | — |
| 15 | App 屏：满屏场景与肢体动画、手势、会话 UI 与自评、设置页、方法页、App Shortcuts | App/ | 10.5, 10.6 | — |

依赖是线性的，按序号执行。Task 2 与 Task 3–9 之间没有代码依赖，但 Task 4 的状态项读 Task 2 的 `isDetectorEligible` 语义，故排在前面。

---

## Task 1：Xcode 工程、app 与 widget target、组合根、档案与 seed、实机清单

**目标**：用 xcodegen 生成含 app 与 widget extension 的工程，接上 `EngineService` 的组合根（`UserProfile` 从 HealthKit 读并量化到整年、seed 持久化一次），把实机验证新项写进清单。

**选型与理由**：**xcodegen（`project.yml`）**，不用 SPM 可执行 target。SPM 可执行 target 产不出 iOS app bundle，更装不下 widget extension、Live Activity、App Intents 的 extension point、HealthKit / App Group / Background Modes 的 entitlements 与 `NSSupportsLiveActivities` 等 Info.plist 键。xcodegen 把这些全部声明在 `project.yml` 里，`.xcodeproj` 是生成物（进 `.gitignore`），`pbxproj` 永远不手改。生成命令写进 `tools/generate-project.sh`。

**Files**
- `project.yml`、`tools/generate-project.sh`、`.gitignore`（加 `DualVitals.xcodeproj/`）
- `App/DualVitalsApp.swift`、`App/AppEnvironment.swift`、`App/Info.plist`、`App/DualVitals.entitlements`
- `Widget/DualVitalsWidgetBundle.swift`（占位 widget，Task 14 填）、`Widget/Info.plist`、`Widget/DualVitalsWidget.entitlements`
- `Package.swift`：新增 target `AgeEngine`（deps VitalsCore, ModelEngine）、`SceneEngine`（VitalsCore）、`FocusSession`（VitalsCore）、`SceneRendering`（SceneEngine, VitalsCore）、`AppCore`（Ingestion, AgeEngine, SceneEngine, FocusSession, Storage, HealthKitSource）及各自测试 target；`platforms` 若 `xcodebuild -version` ≥ 27 则改回 `.iOS(.v27)` 并去掉阶段 1 Task 11 的 `#available` 门控，否则保留并在 `project.yml` 用相同值（2026-10-08 起作废：owner 裁定最低系统留 iOS 26，门控保留）
- `Sources/Ingestion/UserProfileBuilder.swift`、`Sources/Ingestion/ProfileSettings.swift`、`Sources/Ingestion/EngineSeed.swift`
- `Sources/HealthKitSource/HealthProfileReading.swift`、`Sources/HealthKitSource/HealthKitProfileReader.swift`
- `docs/field-validation.md`（第 0 项补"开放周期 updated_at"，新增第 12–15 项）

**Interfaces**

Consumes：`UserProfile.init(sex:ageYears:isRegularlyTrained:menstrualCycleLengthDays:)`、`Sex`（ModelEngine）；`EngineService.init(store:profile:seed:now:engine:)`；`SettlementCoordinator.init(whoop:store:health:engine:now:calendar:)`；`VitalsSchema.container(at:)`、`VitalsStoreLocation.appGroupContainerURL(identifier:)`、`prepareStoreDirectory(inContainer:)`、`excludeFromBackup(at:)`（Storage）。

Produces：
```swift
// HealthKitSource
public protocol HealthProfileReading: Sendable {
    func biologicalSex() throws -> Sex?                 // ModelEngine.Sex；HealthKit .notSet / .other → nil
    func dateOfBirthComponents() throws -> DateComponents?
    func menstrualCycleLengthDays(lookbackDays: Int) async throws -> Double?   // 最近 lookbackDays 内 ≥2 次经期起点的中位间隔；不足 nil
}
public struct HealthKitProfileReader: HealthProfileReading { public init(store: HKHealthStore) }

// Ingestion
public struct ProfileSettings: Sendable, Equatable, Codable {
    public var isRegularlyTrained: Bool
    public var lifeTableRegion: String                  // ISO 3166-1 alpha-2，默认 "CN"
    public var vo2MaxCalibration: Double?               // 实验室/跑步测试值（mL/kg/min），nil = 未校准
    public var sleepRHRReferenceOverride: Double?       // 规格 16 第 4 条：可调参照点
    public init(isRegularlyTrained: Bool = false, lifeTableRegion: String = "CN", vo2MaxCalibration: Double? = nil, sleepRHRReferenceOverride: Double? = nil)
    public static func load(from defaults: UserDefaults) -> ProfileSettings
    public func save(to defaults: UserDefaults)
}
public enum UserProfileBuilder {
    /// 完整岁数（floor），生日当天翻新；`date` 按 `calendar` 的时区取当地日。dob 缺年份 → nil。
    public static func ageYears(dateOfBirth: DateComponents, on date: Date, calendar: Calendar) -> Int?
    /// sex 或 dob 缺失 → nil（组合根显示"请在健康 app 设置生日与性别"）。ageYears 传 Double(整年)。
    public static func profile(sex: Sex?, dateOfBirth: DateComponents?, settings: ProfileSettings, menstrualCycleLengthDays: Double?, on date: Date, calendar: Calendar) -> UserProfile?
}
public enum EngineSeed {
    public static let defaultsKey = "engine.seed"       // 存十进制字符串，UInt64 全域
    /// 已有则原样返回；没有则用 `generator()` 生成一次并写入。
    public static func loadOrCreate(defaults: UserDefaults, generator: () -> UInt64) -> UInt64
}

// App target
@Observable @MainActor final class AppEnvironment {
    let store: VitalsStore; let health: HealthKitSource
    private(set) var profile: UserProfile?
    private(set) var engine: EngineService?             // profile 变化时重建（EngineService.profile 是 let）
    private(set) var coordinator: SettlementCoordinator?
    func bootstrap() async                              // 读档案 → 建引擎与编排器；档案缺失时保持 nil 并置 needsProfile
    var needsProfile: Bool
}
```

**核心规则**
- `ageYears` 量化到整年：`floor`，只在生日当天变化；一年最多触发一次 `snapshot.profile != profile` 的全量重放（可接受，注释写明）。
- `project.yml`：两个 target；app 的 capabilities：HealthKit（含 background delivery entitlement）、App Groups、Background Modes（fetch, processing）、`NSSupportsLiveActivities = YES`、`NSHealthShareUsageDescription`、`BGTaskSchedulerPermittedIdentifiers = [com.longroad.app.refresh]`；widget：App Groups、`NSExtensionPointIdentifier = com.apple.widgetkit-extension`。两 target 的 `MARKETING_VERSION` 与包版本同步由脚本注入。
- `AppEnvironment.bootstrap()`：`VitalsStoreLocation` 三步（容器 URL → 目录 → 排除备份）→ `VitalsSchema.container(at:)` → 写 schema 标记（Task 10 的 `writeSchemaMarker`，本任务先留 TODO 占位调用点）→ 读档案 → 建 `EngineService` / `SettlementCoordinator`。
- `menstrualCycleLengthDays`：≥2 次经期起点、中位间隔在 [20, 45] 天之外归 nil（承接清单第三节第 1 条一并处理）。
- 本任务 app 屏只有一个占位 `Text`；widget 只有占位视图。目的是能装机、能跑实机清单。

**测试清单**（Ingestion / HealthKitSource 测试 target；app target 本任务无测试）
- `整年量化在生日前一天与当天分别得到 N−1 与 N` — 钉 floor 与翻新日。
- `整年量化按日历时区取当地日` — UTC 与 +8 在生日前后跨日时结果不同。
- `缺年份的生日返回 nil` — dob 只有月日时不猜。
- `档案缺性别或生日时返回 nil` — 组合根不用默认值冒充。
- `档案的 ageYears 是整数值` — `ageYears == ageYears.rounded(.down)`。
- `周期长度越界归 nil` — 15 天与 60 天都归 nil，28 保留。
- `seed 首次生成后再次读取原样返回` — generator 只被调用一次。
- `seed 以十进制字符串存储且 UInt64.max 往返无损` — Int64 溢出陷阱。
- `ProfileSettings 默认值与往返` — Codable 往返 `==`。
- `HealthProfileReader 把 notSet 性别映射为 nil` — 在 HealthKit 可用平台上编译门控内测。

**变异验证**
1. 把 `ageYears` 的 `floor` 改成四舍五入 → "生日前一天"测试必须红。
2. 让 `loadOrCreate` 每次都调用 `generator()` → "只调用一次"测试必须红。

**提交信息**：`build: xcodegen 工程、app 与 widget target、组合根（档案整年量化、seed 持久化）、实机清单新增四项`

---

## Task 2：ModelEngine 补丁——校准夜不进检测器；女性用户急性层与月经锚点

**目标**：`user_calibrating` 的夜只入滤波不进任何检测器（承接第 3 条）；女性用户黄体期不再让 CUSUM 每月红一次（承接第 4 条），月经相位改用 HealthKit 真实锚点。

**Files**
- `Sources/VitalsCore/ContextLabel.swift`（加 `.luteal = "LUTEAL"`）
- `Sources/ModelEngine/FeatureRow.swift`（加 `isDetectorEligible`）、`RobustBaseline.swift`、`BaselineOptions.swift`（新）、`AcuteRuleEngine.swift`、`SWCBand.swift`、`EngineRunner.swift`、`CovariateBuilder.swift`、`MenstrualAnchor.swift`（新）、`EngineParameters+Baseline.swift`、`EngineParameters+AcuteRules.swift`、`ModelEngine.swift`（版本 2.1.0）
- `Sources/Ingestion/ContextLabelSequencer.swift`、`Sources/Ingestion/FeatureRowBuilder.swift`
- `Sources/HealthKitSource/HealthKitSource.swift`（`menstrualPeriodStarts`）、`HealthQuerying.swift`

**Interfaces**

Consumes：`FeatureRow`、`RobustBaseline.assess(rows:at:labelOverrides:)`、`AcuteRuleEngine.step(_:dayIndex:baseline:row:previousRow:)`、`SWCBand.step(_:rows:at:labelOverrides:)`、`UnivariateCUSUM.step(_:residual:thresholdMultiplier:dayIndex:)`、`EngineRunner.advance(_:rows:at:)`、`CovariateBuilder.regressors(rows:at:profile:)`、`ContextLabelSequencer.labels(...)`、`UserProfile`。

Produces：
```swift
// VitalsCore
extension ContextLabel { case luteal = "LUTEAL" }   // suppressesLevelUpdate false；pausesActionTriggerCounting false

// ModelEngine
extension FeatureRow {
    /// isScored && !isCalibrating。基线窗成员、CUSUM 喂入、R1–R4 当夜观测、SWC 窗、校准残差都只看它；DLM 仍照常入滤波（×4 噪声）。
    public var isDetectorEligible: Bool { get }
}
public struct BaselineOptions: Sendable, Equatable {
    public let skinTempScaleFloor: Double          // 女性 0.3 °C，否则 0
    public let stratifyByLuteal: Bool
    public let channels: Set<AcuteChannel>         // 只算这些通道（校准重算传 [.sleepRHR]）
    public init(skinTempScaleFloor: Double = 0, stratifyByLuteal: Bool = false, channels: Set<AcuteChannel> = Set(AcuteChannel.allCases))
    public static let standard: BaselineOptions
    public static func forProfile(_ profile: UserProfile) -> BaselineOptions
}
extension RobustBaseline {
    public static func assess(rows: [FeatureRow], at t: Int, labelOverrides: [Int: ContextLabel] = [:], options: BaselineOptions) -> BaselineAssessment?
}
public struct MenstrualAnchor: Sendable, Equatable, Codable {
    public let periodStarts: [Date]                // 升序
    public let cycleLengthDays: Double
    public init(periodStarts: [Date], cycleLengthDays: Double)
    /// 最近一次不晚于 `date` 的经期起点算起的相位 [0, 2π)；无锚点 nil。
    public func phase(at date: Date) -> Double?
    public func isLuteal(at date: Date) -> Bool     // 相位 ∈ [π, 2π)
}
extension CovariateBuilder {
    public static func regressors(rows: [FeatureRow], at t: Int, profile: UserProfile, anchor: MenstrualAnchor?) -> Regressors   // anchor 非 nil 时相位来自锚点；否则沿用 dayIndex 占位
}
extension EngineParameters.Baseline {
    public static let femaleSkinTempScaleFloor: Double = 0.3          // 规格 7.1；仅 sex == .female
    public static let lutealWindowStartDays: Int = 49                  // 裁定值，规格未给：约 1.75 个周期，凑够 ≥10 个同相位夜
    public static let lutealMinimumValidNights: Int = 10               // 同 R-1-3
}
extension EngineParameters.AcuteRules { public static let contextLabels: Set<ContextLabel> /* 加 .luteal */ }
extension EngineSnapshot { public var anchor: MenstrualAnchor? }        // Codable 布局加一个可选字段；老 JSON 解出 nil

// HealthKitSource
extension HealthKitSource { public func menstrualPeriodStarts(from: Date, to: Date) async throws -> [Date] }   // menstrualFlow 非 none 的日，连续日合并为一次经期，取首日

// Ingestion
extension ContextLabelSequencer {
    public static func labels(rows: [FeatureRow], at t: Int, anchor: MenstrualAnchor?, calendar: Calendar) -> Set<ContextLabel>   // 原参数 + anchor；anchor.isLuteal(rows[t].cycleStart) → .luteal
}
```

**核心规则**
- **校准夜**：`RobustBaseline` 窗内只计 `isDetectorEligible` 的夜；`EngineRunner` 对 `!isDetectorEligible` 的行给 CUSUM 传 `residual: nil`、给 `AcuteRuleEngine` 传一份四个清晨字段置 nil 的 row 副本（状态机看到"缺观测"）、SWC 的 7 日均值与建立窗剔除它、校准残差集合剔除它。DLM 路径不变（×4 噪声）。
- **黄体期分层基线**：row t 带 LUTEAL 且 `stratifyByLuteal` → 窗改为 `rows[t−49...t−7]` 里同为 LUTEAL 且合格的夜；≥10 夜用分层窗，否则退回标准窗并由 R0（LUTEAL 已入 `contextLabels`）把确认层阈值 ×1.5。`stratifyByLuteal = profile.sex == .female && profile.menstrualCycleLengthDays != nil`。
- **皮温下限**：女性用户 z 的分母 `max(1.4826 × MAD, 0.3)`。
- **锚点**：`EngineService` 在建行前查 HealthKit 最近 180 天经期起点，构造 `MenstrualAnchor`；`cycleLengthDays` 取 `profile.menstrualCycleLengthDays`。锚点存进快照；锚点变化不触发重放（相位项 β 会自然吸收）。
- 版本升 2.1.0，全量重放一次。

**测试清单**
- `校准夜不进基线窗的有效夜计数` — 15 夜里 6 夜校准 → 有效 9 → nil。
- `校准夜 CUSUM 收到 nil 残差且统计量不变` — 整段校准期统计量恒等。
- `校准夜 R2 连续夜计数不累积` — 两夜高 RHR 中夹一校准夜不构成 ≥2 夜。
- `校准夜不进 SWC 的 7 日均值` — 有效夜数少一。
- `校准夜仍照常更新 DLM` — 水平变化非零且噪声 ×4。
- `LUTEAL 夜用同相位窗且 ≥10 夜时不触发 R2` — 合成黄体期 +3 bpm 序列全程 verdict none。
- `同相位夜不足 10 时退回标准窗并 ×1.5 阈值` — thresholdMultiplier == 1.5。
- `女性皮温 z 分母不低于 0.3` — MAD 极小的合成序列。
- `男性档案 options 不分层不设下限` — `forProfile` 对男性等于 standard。
- `锚点相位在经期起点为 0、半周期为 π` — 以及跨两次经期取最近的一次。
- `锚点存在时协变量相位来自锚点` — 与 dayIndex 占位的结果不同。
- `channels 只含 sleepRHR 时不算皮温去趋势` — 用计时或调用计数替身证明省算。
- `快照 JSON 无 anchor 字段仍可解码` — 向后兼容。
- `2.1.0 与 2.0.0 在无校准夜无女性序列上逐位相同` — 补丁不改无关路径。
- `重放确定性（含 LUTEAL 与校准夜）` — 两次重放状态 `==`，Codable 往返 `==`。

**变异验证**
1. 把 `isDetectorEligible` 改成 `isScored` → 前四条测试至少三条红。
2. 把分层窗起点 49 改成 21 → "≥10 夜时不触发 R2"红（同相位夜不足退回标准窗，合成序列触发）。

**提交信息**：`fix(engine): 校准夜不进检测器；女性用户黄体期分层基线、皮温下限与 HealthKit 月经锚点（ModelEngine 2.1.0）`

---

## Task 3：AgeEngine 核——常量表、HR 表换算、收缩、保留比、截断、一致性检查

**目标**：建 `AgeEngine` 包，把规格 6.2–6.3 的换算做成纯函数，金标准值对拍。

**Files**
- `Sources/AgeEngine/AgeEngine.swift`、`AgeParameters.swift`、`AgeParameters+Metrics.swift`、`AgeParameters+Norms.swift`、`AgeMetric.swift`、`MetricObservation.swift`、`AgeInputs.swift`、`MetricContribution.swift`、`RetentionSet.swift`、`BaselineAgeCalculator.swift`、`RetentionConsistencyCheck.swift`
- `Tests/AgeEngineTests/`

**Interfaces**

Consumes：`UserProfile`、`Sex`（ModelEngine）。

Produces：
```swift
public enum AgeEngine { public static let version = "3.0.0" }
public enum AgeMetric: String, Sendable, Codable, CaseIterable { case vo2Max, sleepRHR, sleepRegularity, walkingSpeed, systolicBP }
public enum RetentionSet: String, Sendable, Codable, CaseIterable { case low, mid, high }
public struct MetricObservation: Sendable, Equatable, Codable {
    public let value: Double          // 指标单位：mL/kg/min、bpm、SRI 分、m/s、mmHg
    public let posteriorSD: Double    // 同单位；SRI 传周间样本 SD/√n，SBP 传 30 日样本 SD/√n
    public let sampleCount: Int
    public let isStale: Bool          // VO2 max ≥4 周无合格样本
    public init(value: Double, posteriorSD: Double, sampleCount: Int, isStale: Bool = false)
}
public struct AgeInputs: Sendable, Equatable, Codable {
    public let profile: UserProfile
    public let metrics: [AgeMetric: MetricObservation]
    public let vo2MaxCalibrationOffset: Double?      // 实验室值 − 同期 Apple 60 日均值；nil → 偏置区间
    public let sleepRHRReferenceOverride: Double?
    public let hasRecentHypertensionEvent: Bool      // 90 日内
    public init(profile: UserProfile, metrics: [AgeMetric: MetricObservation], vo2MaxCalibrationOffset: Double? = nil, sleepRHRReferenceOverride: Double? = nil, hasRecentHypertensionEvent: Bool = false)
}
public struct MetricContribution: Sendable, Equatable, Codable {
    public let metric: AgeMetric
    public let deviation: Double      // value（含校准偏置）− 参照，指标单位，已截断到允许区间
    public let years: Double          // r·w·yearsPerUnit·deviation（未收缩、未截断）
    public let weight: Double; public let retention: Double
    public let isGreyed: Bool         // stale 或缺失 → years = 0
}
public enum BaselineAgeCalculator {
    public static func yearsPerUnit(for metric: AgeMetric, b: Double) -> Double            // ln(HR_unit)/b/unitSize
    public static func reference(for metric: AgeMetric, profile: UserProfile) -> Double
    public static func weight(for metric: AgeMetric, profile: UserProfile) -> Double
    public static func retention(for metric: AgeMetric, set: RetentionSet) -> Double
    public static func shrinkage(ageYears: Double) -> Double
    public static func clampedValue(for metric: AgeMetric, _ value: Double) -> Double
    public static func contributions(_ inputs: AgeInputs, b: Double, retention: RetentionSet) -> [MetricContribution]   // 按 allCases 顺序
    /// s(age) × Σ years，再截断 ±10。
    public static func center(_ inputs: AgeInputs, b: Double = AgeParameters.Gompertz.b, retention: RetentionSet = .mid) -> Double
}
public enum RetentionConsistencyCheck {
    public static func jointRetention(correlation: [[Double]], marginalLnHRPerSD: [Double]) -> [Double]   // R⁻¹β / β，钳制 [0.3, 1.0]；顺序同 AgeMetric.allCases 前四项 + 步数
}
```

**常量表（`AgeParameters`，规格 6.2、6.3、15；核对日期 2026-09-18）**

| 命名空间 | 常量 | 值 |
|---|---|---|
| `Gompertz` | `b` / `bRange` | 0.09 / 0.085...0.10 |
| `Shrinkage` | `byAge` | <45: 1.0；45–54: 0.9；55–64: 0.8；≥65: 0.7 |
| `Clamp` | `totalDeltaYears` | ±10 |
| `Metric.vo2Max` | HR 0.87 / MET（CI 0.84–0.90）；`metPerMLKgMin = 1/3.5`；w 0.6；r mid 0.90（low 0.85, high 1.0）；参照 HUNT 常模（Norms）；截断 [15, 80] mL/kg/min（裁定）；`uncalibratedBiasYears = 2.6`；`staleAfterDays = 28` | |
| `Metric.sleepRHR` | HR 1.12 / +10 bpm（CI **裁定** 1.09–1.17 = Zhang 与 Johansen 两端）；w 0.6；r 0.75（0.65–1.0）；参照 60 男 / 64 女；截断 [40, 90] | |
| `Metric.sleepRegularity` | HR 0.87 / +10 分（CI **裁定** 0.83–0.91）；w 0.5；r 0.85（0.80–0.90）；参照 80；截断 [60, 95] | |
| `Metric.walkingSpeed` | HR 0.88 / +0.1 m/s（CI 0.87–0.90，Studenski 汇总）；w <50 岁 0、50–64 0.3、≥65 0.5；r 0.55（0.50–0.70）；参照 1.3；截断 [0.8, 1.6] | |
| `Metric.systolicBP` | HR 1.4 / +20 mmHg（CI **裁定** 1.2–1.6）；w 0.5；r 1.0（1.0–1.0）；参照 120；≥60 岁再 ×0.75；截断 [90, 200] | |
| `Hypertension` | `upperExtensionYears = 2` | |
| `Correlation.matrix` | 5×5，顺序 vo2Max, sleepRHR, steps, walkingSpeed, sleepRegularity：VO2–RHR 0.30、VO2–步数 0.35、VO2–步速 0.50、VO2–SRI 0.10、RHR–步数 0.20、RHR–步速 0.15、RHR–SRI 0.10、步数–步速 0.30、步数–SRI 0.15、步速–SRI 0.05；对角 1 | |
| `Correlation.marginalLnHRPerSD` | **裁定** SD：VO2 7.0 mL/kg/min（2 MET）、RHR 8 bpm、步数 3,500/日、步速 0.2 m/s、SRI 12 分 → β = ln(HR_unit) × SD/unit | |
| `Correlation.empiricalRetention` | [0.90, 0.75, 0.50, 0.55, 0.85] | |
| `Correlation.tolerance` | 0.2 | |
| `Norms.hunt` | Loe 2013 表 2 按性别 × 十年龄段的 VO2peak 均值；**计划给的是回忆值，实现前对照原文核对**：男 20s 54.4、30s 49.3、40s 46.5、50s 42.4、60s 37.4、70+ 32.7；女 43.0、40.0、37.8、34.0、30.6、27.4；段内按年龄线性插值 | |

换算列黄金值（b = 0.09）：VO2 −1.5474 岁/MET；RHR +0.12592 岁/bpm（+1.26/10 bpm）；SRI −0.15474 岁/分；步速 −14.204 岁/(m/s)；SBP +0.18693 岁/mmHg。

**核心规则**
- `deviation` = clampedValue(value + 校准偏置) − reference；`years` = r × w × yearsPerUnit × deviation；VO2 max 的 deviation 先换成 MET。缺失或 stale 的指标 `years = 0`、`isGreyed = true`。
- `reference(sleepRHR)` 用 `sleepRHRReferenceOverride ?? 按性别默认`。
- `center` = clamp(s(age) × Σ years, ±10)。
- `jointRetention`：β_joint = R⁻¹β_marg（5×5 高斯消元，纯 Swift），r_joint = β_joint/β_marg 钳制 [0.3, 1.0]。这是**测试用**函数，运行时路径不调用。

**测试清单**
- `换算列黄金值对拍` — 五个 yearsPerUnit 与上表容差 1e-3。
- `Spiegelhalter 金标准 HR 1.3 在 b 0.10 下为 2.62 岁` — 容差 0.005。
- `收缩系数四段与边界` — 44.99 → 1.0、45 → 0.9、64.99 → 0.8、65 → 0.7。
- `Pang & Hanley 上界性质：同一 HR 在 70 岁的年数是 40 岁的 0.7 倍` — 收缩作用在总和上。
- `保留比三集合逐值回归` — 五指标 × 三集合 15 个数。
- `HR 表每一个数值的回归` — HR、CI、w、参照、截断逐条钉死（避免阶段 2 审查发现的"只钉三行"）。
- `HUNT 常模男高于女且随年龄单调下降` — 结构性质；数值以核对后的表为准。
- `步速权重按年龄三段` — 49/50/64/65。
- `SBP 在 ≥60 岁乘 0.75` — 59 与 60 对比。
- `全部指标处于有利 1 SD 时总偏移落在预先计算的区间` — 规格 13"版本化常量回归"。
- `总偏移截断 ±10` — 极端输入。
- `缺失与 stale 指标贡献为零且标灰` — 只给 RHR 时结果等于 RHR 单项。
- `contributions 顺序固定为 allCases 顺序` — 字典输入乱序不影响。
- `R⁻¹ 一致性检查：除 sleepRHR 外偏差 ≤ 0.2，sleepRHR 符号翻转被钳到 0.3 并记录` — 规格 6.2 明说 RHR 会翻转，测试把已知偏差集合当回归夹具。
- `AgeInputs 与 MetricContribution Codable 往返` —。

**变异验证**
1. 把 `yearsPerUnit` 的 b 写死 0.10 → 黄金值对拍红、Spiegelhalter 测试仍绿（它显式传 0.10），证明两条测试互补。
2. 把收缩作用在单项而非总和 → 截断与"全部有利 1 SD"测试至少一条红（区间预先按总和收缩算）。

**提交信息**：`feat(age): AgeEngine 包——HR 表换算、收缩、保留比、截断与 R⁻¹ 一致性检查，金标准对拍`

---

## Task 4：AgeEngine——区间传播、整数滞后、校准中、状态项与四档、周更器、年龄行

**目标**：给出显示用的 Δ 与区间：区间按规格 6.4 的五个来源联合传播，整数显示带滞后，冷启动显示"校准中"，状态项只调区间并给出四档。

**Files**
- `Sources/AgeEngine/AgeInterval.swift`、`AgeIntervalPropagator.swift`、`DisplayLagState.swift`、`IntegerLag.swift`、`CalibrationGate.swift`、`StatusAdjustment.swift`、`StatusItem.swift`、`BaselineAgeEstimate.swift`、`WeeklyAgeUpdater.swift`、`AgeLineFormatter.swift`、`AgeParameters+Status.swift`、`AgeParameters+Display.swift`

**Interfaces**

Consumes：Task 3 全部；`DailyEngineOutput`、`FeatureDailyOutput`、`BandPosition`、`FeatureRow.isDetectorEligible`、`ContextLabel`（ModelEngine / VitalsCore）；`StatusTier`（Task 5 定义于 VitalsCore——**Task 5 先于本任务落 `StatusTier` 与 `MicrolifeLadder` 两个文件**，实现顺序 3 → 5(仅 VitalsCore 两文件) → 4 → 5 其余；本任务 Files 不含它们）。

Produces：
```swift
public struct AgeInterval: Sendable, Equatable, Codable {
    public let lower: Double; public let upper: Double
    public let systematic: ClosedRange<Double>     // b × r 四角的 [min, max]（含收缩与截断）
    public let statisticalHalfWidth: Double        // √Σ(hwHRCI² + hwPosterior²)
    public let biasHalfWidth: Double               // VO2 max 未校准 2.6，否则 0
    public let hypertensionUpperExtension: Double  // 0 或 2
    public var halfWidth: Double { get }           // (upper − lower)/2
}
public enum AgeIntervalPropagator { public static func interval(_ inputs: AgeInputs) -> AgeInterval }
public struct DisplayLagState: Sendable, Equatable, Codable {
    public var displayedDelta: Int?
    public var lastRounded: Int?                   // 上一次周更的 round(Δ)
    public var levelsAtLastChange: [AgeMetric: Double]
    public var weekIndex: Int?                     // 上次周更的 ISO 周序号
    public init()
}
public enum IntegerLag {
    /// 规则见下。返回本次显示整数（可能不变）。
    public static func update(_ state: inout DisplayLagState, delta: Double, levels: [AgeMetric: Double], weekIndex: Int) -> Int
}
public enum CalibrationGate {
    public static func isCalibrating(vo2MaxSamples: Int, scoredNights: Int, sriValidWeeks: Int, walkingSpeedWeeks: Int, daysSinceFirstScored: Int) -> Bool
}
public struct StatusAdjustment: Sendable, Equatable, Codable {
    public let years: Double                       // 合并、截断 ±1.5、×增益、×0.25 之后；正 = 偏老
    public let tier: StatusTier?                   // nil = 不评估
    public static let unavailable: StatusAdjustment
}
public enum StatusItem {
    public static func tier(band: BandPosition, acuteIsYellow: Bool, cusumIsRed: Bool, labels: Set<ContextLabel>, isScored: Bool) -> StatusTier?
    public static func adjustmentYears(output: DailyEngineOutput, row: FeatureRow, intraCorrelation rho: Double) -> Double
    public static func evaluate(output: DailyEngineOutput, row: FeatureRow, intraCorrelation rho: Double) -> StatusAdjustment
    /// 冷启动 6 周后用自身日级 d_t 估个体内 RHR–HRV 相关；配对 <42 或结果非有限 → nil。钳制 [0, 0.9]。
    public static func intraIndividualCorrelation(outputs: [DailyEngineOutput]) -> Double?
}
public struct BaselineAgeEstimate: Sendable, Equatable, Codable {
    public let delta: Double
    public let interval: AgeInterval
    public let displayedDelta: Int?                // nil = 校准中
    public let isCalibrating: Bool
    public let contributions: [MetricContribution]
    public let weekIndex: Int
}
public enum WeeklyAgeUpdater {
    public static func update(_ lag: inout DisplayLagState, inputs: AgeInputs, isCalibrating: Bool, weekIndex: Int) -> BaselineAgeEstimate
}
public enum AgeLineFormatter {
    /// "比实际 −3 岁 (35–39)"；校准中 → "校准中"。区间端点 = actualAge + 区间 ⊕ 当日状态项（单侧）后取整。
    public static func line(actualAgeYears: Int, estimate: BaselineAgeEstimate, statusAdjustment: Double) -> String
}
```

**常量表（`AgeParameters.Status` / `.Display`，规格 6.4、6.5、15）**

| 常量 | 值 |
|---|---|
| `hrvClipLn` / `hrvYearsPerLn` / `hrvCapYears` | 0.5 / 2.5 / 1.25 |
| `rhrYearsPer5bpm` | 0.55（即 0.11 岁/bpm） |
| `defaultIntraCorrelation` / `intraCorrelationMinimumPairs` / `intraCorrelationClamp` | 0.5 / 42 / 0...0.9 |
| `combinedCapYears` / `weight` | 1.5 / 0.25 |
| `observationNoiseSD`（增益用） | lnRMSSD 0.15、sleepRHR 2.0（= 规格 5.6 初值） |
| `zeroedLabels` | {EXOGENOUS, TRAINING, TRANSIENT_IMMUNE}；TRAVEL → tier nil 且 years 0 |
| `Display.lagConsecutiveWeeks` | 2 |
| `Display.mdc95`（累计变化超过即立即改） | vo2Max 3.3；walkingSpeed 0.22；sleepRHR 4.7；sleepRegularity **裁定** 5（= MCID）；systolicBP **裁定** 5 |
| `Display.calibrationExit` | vo2Max ≥3 次、scoredNights ≥21、SRI ≥4 有效周、步速 ≥4 周；**裁定**：VO2 max 与步速的门只在该指标 8 周内有过 ≥1 个样本时生效（无 iPhone 步态数据的用户否则永远校准中），无样本视为"不可用"并标灰 |
| `Display.hrCIHalfWidthRule` | 每指标取 HR CI 两端贡献与中心差的较大者 |

**核心规则**
- **区间**：center 用 (b=0.09, r=mid)。systematic = 四角 {b ∈ {0.085, 0.10}} × {r ∈ {low, high}} 上 `center` 的 [min, max]；statistical：每指标 hw_HRCI = max(|years(HR_hi) − years(HR_mid)|, |years(HR_lo) − years(HR_mid)|)，hw_post = 1.96 × posteriorSD × |r·w·yearsPerUnit|，statisticalHalfWidth = s(age) × √Σ(hw_HRCI² + hw_post²)；bias = 2.6（VO2 max 存在且未校准）；lower = systematic.lower − stat − bias；upper = systematic.upper + stat + bias + hypertension。方法页三来源 = HR CI（stat 的一部分）、重叠（r 角）、Gompertz（b 角），各自可从 `AgeInterval` 字段分离。
- **整数滞后**：候选 = round(Δ)（half away from zero）。改显示当且仅当：(a) `displayedDelta == nil`；或 (b) 候选 ≠ displayed 且 `lastRounded == 候选`（连续两次周更同侧）；或 (c) 任一指标 |level − levelsAtLastChange| > 该指标 mdc95。改后记 `levelsAtLastChange = levels`。每次调用更新 `lastRounded`。
- **状态项**：HRV 项 = −hrvYearsPerLn × clamp(d_t^{lnRMSSD}, ±0.5)（d 取 `features[.lnRMSSD]?.deviationFromLevel`）；RHR 项 = 0.11 × d_t^{sleepRHR} × √(1−ρ²)；合并 clamp ±1.5；增益 g = P/(P + σ²)，P = (lnRMSSD 的 levelInterval 半宽 / 1.645)²，σ = 0.15；years = 0.25 × g × 合并值。带 zeroedLabels 或 `!row.isDetectorEligible` → 0；TRAVEL 或未打分 → `unavailable`。
- **四档**：TRAVEL 或 `!isScored` 或 band == .unavailable → nil；`acuteIsYellow || cusumIsRed` → recover；band == .below → care；band == .above → go；.within → steady。
- **周更器**：估计 center、interval、`IntegerLag.update`；`isCalibrating` 时 `displayedDelta = nil` 且不推进滞后状态。周更节拍与 ISO 周序号由 Task 11 决定，本包只收 `weekIndex`。

**测试清单**
- `区间四角取 min/max 且中心在其内` — 单指标正负偏离两例。
- `统计半宽按平方和合成并乘收缩` — 两指标各 hw 3、4 → 5 × s。
- `VO2 max 未校准加 2.6 偏置、校准后为 0` —。
- `高血压事件只加上界 2` — lower 不变。
- `典型输入的半宽落在 2–3 岁` — 规格 6.4 的"典型"作为回归夹具。
- `整数滞后：单次越过 x.5 不改显示` —。
- `整数滞后：连续两次同侧改显示` —。
- `整数滞后：某指标累计变化超 MDC95 立即改` —。
- `整数滞后：首次显示不需要等待` —。
- `校准中判定四门与 8 周无样本豁免` — 六种组合。
- `HRV 状态项裁剪 ±0.5 ln 且上限 1.25 岁` —。
- `RHR 项乘 √(1−ρ²)` — ρ 0.5 → 0.866。
- `合并截断 ±1.5 再乘增益与 0.25` — 上限 0.375。
- `噪声大时增益趋零` — levelInterval 极窄 vs 极宽。
- `带标签夜状态项为零、TRAVEL 为 unavailable` —。
- `四档映射全表` — 参数化 12 例。
- `个体内相关需要 ≥42 对且钳制` —。
- `年龄行格式"比实际 −3 岁 (35–39)"与校准中` — 正负零三例、端点取整规则。
- `估计与滞后状态 Codable 往返` —。

**变异验证**
1. 把连续同侧条件改成"一次即改" → 两条滞后测试红。
2. 把增益公式改成常数 1 → "噪声大时增益趋零"红。

**提交信息**：`feat(age): 区间五源传播、整数滞后、校准中门、状态项与四档、周更器、年龄行`

---

## Task 5：微生命——寿命表、k、行为当量、截断与粒度、28 天均值、位置阶梯、SRI

**目标**：规格 6.6 的日更微生命及其不确定性区间，规格 10.1 的位置阶梯（画面版 0–4,000 步线性过渡），SRI 的 7 天窗定义与 4 周平滑。

**Files**
- `Sources/VitalsCore/StatusTier.swift`、`Sources/VitalsCore/MicrolifeLadder.swift`（先于 Task 4 落）
- `Sources/AgeEngine/LifeTable.swift`、`MicrolifeConverter.swift`、`DailyMicrolives.swift`、`DailyMicrolifeSettler.swift`、`MicrolifeLadderBuilder.swift`、`SleepRegularityIndex.swift`、`AgeParameters+Microlife.swift`、`Resources/LifeTables.json`（`Package.swift` 加 `resources: [.process("Resources")]`）

**Interfaces**

Consumes：Task 3 的 `RetentionSet`、`BaselineAgeCalculator.shrinkage(ageYears:)`；`UserProfile`、`Sex`；`SleepRecord`、`ContextLabel`（VitalsCore）。

Produces：
```swift
// VitalsCore
public enum StatusTier: Int, Sendable, Codable, CaseIterable { case recover = 0, care = 1, steady = 2, go = 3 }   // 与 DailySettlement.statusTier 同编码
public struct MicrolifeLadder: Sendable, Equatable, Codable {
    public let sleepMicrolives: Double        // ML_sleep(昨夜)；未知按睡够 = 0
    public let sleepMinimum: Double           // ML_sleep(<6 h)
    public let stepKnots: [Double]            // 升序，画面版：[0, 4000, 6000, 8000, 10000]（≥60 岁整体 −2000 且首点 0）
    public let microliveKnots: [Double]       // 与 stepKnots 等长
    public init(sleepMicrolives: Double, sleepMinimum: Double, stepKnots: [Double], microliveKnots: [Double])
    public func stepMicrolives(atSteps steps: Double) -> Double      // 分段线性，两端封顶
    public var minimum: Double { get }        // sleepMinimum + microliveKnots.first
    public var maximum: Double { get }        // 0 + microliveKnots.last（睡够）
    public var stepCap: Double { get }        // stepKnots.last
}

// AgeEngine
public struct LifeTable: Sendable, Equatable, Codable {
    public let region: String
    public let ages: [Int]                    // 0, 5, …, 100
    public let maleRemaining: [Double]; public let femaleRemaining: [Double]
    public func remainingLifeExpectancy(sex: Sex, ageYears: Double) -> Double   // 线性插值，越界取端值
    public static func bundled(region: String) throws -> LifeTable               // 找不到 region 抛错；调用方回退 "WORLD"
    public static let fallbackRegion = "WORLD"
}
public enum MicrolifeConverter {
    public static func k(ageYears: Double, sex: Sex, lifeTable: LifeTable) -> Double
    public static func stepsYears(steps: Double, ageYears: Double) -> Double       // 表值（未乘 r·w），结算版：≤4000 常数
    public static func sleepYears(totalSleepTime: TimeInterval) -> Double          // <6 h +1.3；其余 0
    public static func behaviorDeltaYears(steps: Double?, totalSleepTime: TimeInterval?, ageYears: Double, retention: RetentionSet) -> Double   // Σ r·w·years，缺失项记 0
    public static func microlives(deltaYears: Double, k: Double) -> Double         // −k × Δ，截断 ±5
    public static func displayGranule(_ microlives: Double) -> Double              // 0.5 粒度，half away from zero
}
public struct DailyMicrolives: Sendable, Equatable, Codable {
    public let value: Double; public let lower: Double; public let upper: Double   // 中心 (r mid, b 0.09)；区间 = r 低/高 × b 两端四角，已 ×(−k) 与截断
    public let sleepComponent: Double; public let stepsComponent: Double            // 未截断，微生命
    public let isEvaluable: Bool     // TRAVEL → false（不计入 28 天）
    public let isPartial: Bool       // 步数或睡眠缺失
}
public enum DailyMicrolifeSettler {
    public static func settle(steps: Double?, totalSleepTime: TimeInterval?, labels: Set<ContextLabel>, profile: UserProfile, lifeTable: LifeTable) -> DailyMicrolives
    public static func rollingMean28(_ days: [DailyMicrolives]) -> Double?         // 输入按日期升序、最多 28 条；可评估 ≥14 条才给
}
public enum MicrolifeLadderBuilder {
    public static func ladder(profile: UserProfile, lifeTable: LifeTable, totalSleepTime: TimeInterval?) -> MicrolifeLadder
}
public enum SleepRegularityIndex {
    /// 8 个连续当地日（7 对）的分钟级同态比例：SRI = 200·p − 100。有效日 = 有非小睡记录；有效日 <5 → nil。
    public static func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double?
    public static func smoothed(weekly: [Double]) -> Double?                        // 最近 4 个非 nil 周均值，<4 → nil；截断 [60, 95]
}
```

**常量表（`AgeParameters.Microlife`，规格 6.6、10.1、15）**

| 常量 | 值 |
|---|---|
| `minutesPerMicrolife` / `microlivesPerYear` | 30 / 17,532 |
| `daysPerYear` | 365.25 |
| `dailyCap` / `displayGranule` | ±5 / 0.5 |
| `steps.knots`（<60 岁，岁当量） | ≤4,000 +2.2；6,000 0；8,000 −1.7；≥10,000 −2.8 |
| `steps.over60Shift` | **裁定** −2,000 步（平台点下移到 6,000–8,000：≤2,000 +2.2；4,000 0；6,000 −1.7；≥8,000 −2.8；与规格 8.2 动作 A ≥60 岁目标 6,000 一致） |
| `steps.over60Age` / `steps.w` / `steps.r` | 60 / 0.5 / 0.50（0.3–0.6） |
| `sleep.shortThreshold` / `sleep.shortYears` / `sleep.w` / `sleep.r` | 6 h / +1.3（已含 0.5 反向因果折扣）/ 0.4 / 0.85（0.85–0.85） |
| `sleep.longThreshold` | 8.5 h（第一版 0，常量保留） |
| `sedentary.w` | 0 |
| `rollingWindowDays` / `rollingMinimumEvaluable` | 28 / **裁定** 14 |
| `Scene.zeroStepYears` | +3.0（画面版 0 步当量，只进阶梯） |
| `SRI.windowDays` / `SRI.minimumValidDays` / `SRI.smoothingWeeks` / `SRI.clamp` | 7 / 5 / 4 / 60...95 |
| `LifeTables.json` | 区域 `CN`、`US`、`JP`、`GB`、`WORLD`；来源 WHO GHE 2021 / 各国统计局最新完整寿命表，URL 与年份写在 JSON 的 `source` 字段；**校验值**：`WORLD`/`CN` 男 35 岁 RLE ≈ 45 年 |

**核心规则**
- `k = 17,532 × s(age) / (RLE × 365.25)`；校验 35 岁男 RLE 45 → 1.0667。
- `DailyMicrolives`：中心 = microlives(Δ(r mid, b 0.09))；四角 (r ∈ {low, high}) × (b ∈ {0.085, 0.10}) 各算一次 × (−k) 后取 [min, max] 再截断 ±5；`sleepComponent`/`stepsComponent` 各自 = −k × r·w·years（未截断）。TRAVEL → `isEvaluable = false` 但数值照算。
- **阶梯**：`microliveKnots[i] = −k × r_steps × w_steps × years_i`，其中 years 序列画面版为 [+3.0, +2.2, 0, −1.7, −2.8]（≥60 岁 knots 平移）；`sleepMicrolives = −k × r_sleep × w_sleep × sleepYears(TST)`（TST nil → 0）；`sleepMinimum` 同式取 <6 h。**数学事实**：u = (ML − min)/(max − min) 里 k 是公因子，u 与年龄性别无关（规格 10.1 写"35 岁男 k ≈ 1.07"只是举例）；阶梯仍带 k，因为 `stepMicrolives` 也被 Task 9 的走动段位移与 Task 11 的结算复用。
- 黄金 u（Task 8 用，这里先在阶梯层钉 ML）：睡够 0 步 → u 0.234；4,000 → 0.339；6,000 → 0.630；8,000 → 0.855；10,000 → 1.0；短睡 0 步 → 0。
- **SRI**：状态 s(d, m) = 落在任一 `SleepRecord`（含小睡）[start, end) 内为 asleep；每对 (d, d+1) 只在两日都有效时计入分母；`weekly` 的日边界按 `calendar`（当地）。注：API 只给整段区间、不给夜内醒段，SRI 会略高估；方法页写明。

**测试清单**
- `k 校验 35 岁男 RLE 45 年 ≈ 1.07` — 容差 0.01。
- `k 在 25 岁与 45 岁落在原文 ±20% 区间` — 用内置表。
- `寿命表插值单调且女性不低于男性` — 每 5 岁点检查。
- `找不到区域抛错` —。
- `步数当量结算版在 0–4000 为常数、≥10000 封顶` —。
- `≥60 岁阶梯整体左移 2000 步` — 6,000 步 = <60 岁的 8,000 步。
- `短睡 +1.3、6–8.5 h 为 0、长睡为 0` —。
- `单日截断 ±5 与 0.5 粒度` — 含负数 half-away。
- `四角区间包含中心且经截断` —。
- `TRAVEL 日不可评估但数值仍算` —。
- `28 天均值只计可评估日且不足 14 天为 nil` —。
- `阶梯黄金 ML 与 u 六点` — 用 (ML − min)/(max − min) 在测试里算 u。
- `阶梯的 u 与年龄性别无关` — 25 岁女与 65 岁男（<60 与 ≥60 段分开比）在同 knots 下 u 相等。
- `TST 缺失时阶梯睡眠项为 0` —。
- `SRI 完全规律为 100、完全随机接近 0` — 合成 8 天。
- `SRI 有效日 <5 为 nil、缺一对只缩分母` —。
- `SRI 4 周平滑与截断 [60, 95]` —。
- `Codable 往返（阶梯、日微生命）` —。

**变异验证**
1. 把阶梯首点 +3.0 改回 +2.2 → 黄金 u 的"睡够 0 步 0.234"红（会变成 0.29）。
2. 把 `rollingMean28` 的可评估过滤去掉 → TRAVEL 测试红。

**提交信息**：`feat(age): 微生命换算——寿命表 k、步数与短睡当量、截断粒度、28 天均值、画面位置阶梯与 SRI`

---

## Task 6：SceneEngine——两过程精神预报与天气时刻表

**目标**：规格 10.3 的 R(t) = S + C + W + E，三档天气带滞回，当日转换时刻一次算出。

**Files**
- `Sources/SceneEngine/SceneEngine.swift`、`Calendar+Scene.swift`、`SceneConstants.swift`、`SceneConstants+Forecast.swift`、`SleepEpisode.swift`、`ForecastInputs.swift`、`ForecastParameters.swift`、`Weather.swift`、`WeatherTransition.swift`、`TwoProcessModel.swift`、`WeatherForecaster.swift`
- `Tests/SceneEngineTests/ForecastTests.swift`

**Interfaces**

Consumes：无（只依赖 Foundation、VitalsCore）。

Produces：
```swift
public enum SceneEngine { public static let version = "3.0.0" }
extension Calendar { public static func sceneCalendar(offset: TimeInterval) -> Calendar }   // 与 ModelEngine 的 deterministic 同定义
public struct SleepEpisode: Sendable, Equatable, Codable { public let start: Date; public let end: Date; public init(start: Date, end: Date) }
public struct ForecastInputs: Sendable, Equatable, Codable {
    public let episodes: [SleepEpisode]              // 最近 7 个周期的睡眠段（含小睡），按 start 升序
    public let wakeTime: Date                        // 今晨起床；来源见 usesSteadyStateStart
    public let habitualWakeSecondsOfDay: TimeInterval  // 28 日中位主睡眠 end 的当地钟点
    public let lastWorkoutEnd: Date?
    public let timezoneOffset: TimeInterval
    public let usesSteadyStateStart: Bool            // wakeTime 来自 Apple 首个心率样本 → S₀ 取稳态
    public init(...)
}
public struct ForecastParameters: Sendable, Equatable, Codable {
    public var tauRiseHours, tauDecayHours, a24, a12, phi12OffsetHours, w0, tauWHours, e0, tauEMinutes, theta, hysteresis: Double
    public var sunnyMinimumWindow: TimeInterval, forecastWindow: TimeInterval
    public static let initial: ForecastParameters
}
public enum Weather: String, Sendable, Codable, CaseIterable { case clear, cloudy, rain }
public struct WeatherTransition: Sendable, Equatable, Codable { public let at: Date; public let weather: Weather }
public enum TwoProcessModel {
    public static func homeostaticAtWake(inputs: ForecastInputs, parameters: ForecastParameters) -> Double     // S₀
    public static func components(at t: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> (s: Double, c: Double, w: Double, e: Double)
    public static func resistance(at t: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> Double
}
public enum WeatherForecaster {
    public static func weather(at now: Date, previous: Weather?, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> Weather
    /// 从 start 到 end 每 step 求值一次，滞回状态沿时间推进，只输出变化点（首点总输出）。
    public static func timeline(from start: Date, until end: Date, step: TimeInterval, inputs: ForecastInputs, parameters: ForecastParameters) -> [WeatherTransition]
}
```

**常量表（`SceneConstants.Forecast`，规格 10.3、15）**

| 常量 | 值 | 状态 |
|---|---|---|
| `tauRiseHours` / `tauDecayHours` | 18.2 / 4.2 | 固定 |
| `steadyStateS0` / `steadyWakeHours` / `steadySleepHours` / `recursionCycles` | 0.09 / 16 / 8 / 7 | 固定 |
| `a24` / `a12` | 0.18 / 0.08 | 待校准（阶段 4） |
| `phi24OffsetHours` / `phi12OffsetHours` | −2 / +9.5 | 固定 / 待校准 |
| `w0` / `tauWHours` | 0.30 / 0.5 | 固定 |
| `e0` / `tauEMinutes` | 0.20 / 60 | 待校准 |
| `theta` / `hysteresis` | 0.33 / 0.02 | 待校准 |
| `sunnyMinimumWindow` / `forecastWindow` | 90 min / 3 h | 固定 |
| `timelineStep` | 5 min（**裁定**：与桶长一致） | |
| `Calibration.minimumRatings` / `thetaGrid` / `a12Grid` / `e0Grid` / `intervalWeeks` / `maxStepsPerRun` | 40 / 0.25…0.45 步 0.02 / 0.04…0.16 步 0.02 / 0…0.4 步 0.05 / 4 / 1（常量在本阶段落地；校准例程阶段 4） | |

**核心规则**
- **S 递推**：起点 = 第一段 episode 之前 7×24 h 处 S = 0.09；把 [起点, wakeTime] 按 episodes 切成醒/睡交替段，醒段 S = 1 − (1 − S_prev)·exp(−Δt/τ_r)，睡段 S = S_prev·exp(−Δt/τ_d)（小睡同睡段）；某周期没有任何记录（>36 h 无 episode）按 16 h 醒 / 8 h 睡补齐。`usesSteadyStateStart` → 直接 S₀ = 0.09。
- **C**：φ₂₄ = 当地当日 `habitualWakeSecondsOfDay` − 2 h；φ₁₂ = φ₂₄ + 9.5 h；C = a24·cos(2π(t − φ₂₄)/24 h) + a12·cos(2π(t − φ₁₂)/12 h)。单日起床早晚不动相位；TRAVEL 相位过渡是阶段 5。
- **W** = w0·exp(−(t − wake)/τ_W)；**E** = e0·exp(−(t − lastWorkoutEnd)/τ_E)，t ≥ 结束时刻，无运动 0。
- **三档**：雨进入 R ≥ θ + h，退出 R < θ − h（状态量 `previous`）；晴 = 非雨且 max_{[now, now+90 min]} R < θ − h（同一 5 分钟栅格求值）；多云 = 其余。规格 10.3 的"预报窗 3 h"在判定表里没有独立作用（"其余"已覆盖）；作为常量保留，供 Task 12 的 Live Activity 内容状态携带未来 3 h 内的转换条目。
- 黄金算例（35 岁、习惯起床 07:00、昨夜 8 h、无运动，两位小数）：10:00 0.22（晴）→ 12:00 0.28（多云）→ 14:30 0.34（雨）→ 16:30 0.32（多云）→ 20:00 0.35（雨）→ 22:00 0.50。昨夜 5 h：14:30 0.40，首次入雨 11:30–12:00。习惯起床 09:00：所有转换时刻 +2 h。

**测试清单**
- `16/8 h 稳态递推收敛到 S₀ 0.09 ±0.005` — 7 周期。
- `S_bed 在稳态为 0.62、5 h 睡后 S₀ 0.19、3 h 后 0.31` — 容差 0.01。
- `缺记录周期按 16/8 补齐后与稳态相同` —。
- `小睡按睡眠段衰减` — 有无小睡 S₀ 不同且方向正确。
- `usesSteadyStateStart 直接取 0.09` —。
- `C 的两个相位由习惯起床时刻决定` — φ₂₄、φ₁₂ 峰值时刻断言。
- `无运动时 E 恒为 0；运动后 60 分钟衰减到 e⁻¹` —。
- `黄金算例六个时刻的 R` — 容差 0.01。
- `黄金算例天气序列 晴→多云→雨→多云→雨` — 转换时刻 ±10 分钟。
- `睡眠越少低谷越早越深` — TST 8 → 5 → 3 首次入雨单调提前、14:30 的 R 单调升高。
- `起床越晚低谷越晚` — 习惯 07:00 → 09:00 全部转换时刻整体 +2 h ±5 分钟。
- `滞回下同一输入不产生 5 分钟内的来回切换` — 在 θ 附近注入 ±0.01 抖动。
- `晴需要未来 90 分钟都低于 θ−h` — 85 分钟后越阈 → 多云。
- `timeline 只输出变化点且首点总输出` —。
- `两次求值逐位相同` — 确定性。
- `ForecastInputs / Parameters Codable 往返` —。

**变异验证**
1. 把小睡当醒段 → "小睡按睡眠段衰减"红。
2. 把晴的窗改成 60 分钟 → "85 分钟后越阈 → 多云"红。

**提交信息**：`feat(scene): 两过程精神预报（S/C/W/E）、三档天气滞回与当日时刻表，算例黄金值`

---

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

## Task 8：SceneEngine——坡度、位置、体型平滑、精神头、线稿态 → `SceneParameters`；时间线展开

**目标**：把结算事实、阶梯、日内步数、识别状态、天气、会话状态与时刻合成一个 `SceneParameters`，并把当日时刻表展开成组件条目。

**Files**
- `Sources/SceneEngine/SlopeTier.swift`、`BodyShape.swift`、`BodyShapeState.swift`、`BodyShapeSmoother.swift`、`Spirit.swift`、`SpiritMapper.swift`、`SketchFlags.swift`、`SettlementFacts.swift`、`SceneInputs.swift`、`SceneParameters.swift`、`PositionMapper.swift`、`SceneComposer.swift`、`PostureInterval.swift`、`SceneSnapshot.swift`、`SceneTimelineEntry.swift`、`SceneTimelineBuilder.swift`、`SceneConstants+Scene.swift`
- `Tests/SceneEngineTests/SceneComposerTests.swift`、`BodyShapeTests.swift`、`TimelineTests.swift`

**Interfaces**

Consumes：`MicrolifeLadder`、`StatusTier`（VitalsCore）；Task 6 `Weather`、`WeatherTransition`；Task 7 `ActivityRecognizerState`、`Posture`、`PostureMapper`、`SessionOverride`。

Produces：
```swift
public enum SlopeTier: String, Sendable, Codable, CaseIterable { case flat, gentle, uphill, steep; public var degrees: Double { get }; public init(tier: StatusTier?) }
public struct BodyShape: Sendable, Equatable, Codable, Hashable {
    public let spineCurvature: Double     // κ ∈ [0, 1]
    public let strideScale: Double        // σ
    public let backpackWeight: Double     // ρ
    public let usesCane: Bool
    public static let level: BodyShape
}
public struct BodyShapeState: Sendable, Equatable, Codable {
    public var smoothedDelta: Double?; public var lastWeekIndex: Int?; public var caneOn: Bool
    public init()
}
public enum BodyShapeSmoother {
    public static func update(_ state: inout BodyShapeState, posteriorDelta: Double, weekIndex: Int)   // 同一 weekIndex 重复调用无副作用
    public static func shape(for state: BodyShapeState, isCalibrating: Bool) -> BodyShape
}
public struct Spirit: Sendable, Equatable, Codable, Hashable { public let eyeBrightness, headPitchDegrees, footLift, cadenceScale: Double }
public enum SpiritMapper { public static func spirit(for tier: StatusTier?) -> Spirit }   // nil → steady
public struct SketchFlags: OptionSet, Sendable, Codable, Hashable {
    public static let dashedGround, emptySky, figureSketch, lockedBody: SketchFlags
}
public struct SettlementFacts: Sendable, Equatable, Codable {
    public let statusTier: StatusTier?; public let isProvisional: Bool; public let isScored: Bool
    public let hasSleepRecord: Bool; public let watchWornYesterday: Bool
    public let isAgeCalibrating: Bool; public let ageDisplayDelta: Int?; public let ageHalfWidth: Double; public let ageLine: String
    public let isTravel: Bool
    public init(...)
}
public struct SceneInputs: Sendable, Equatable, Codable {
    public let facts: SettlementFacts
    public let ladder: MicrolifeLadder
    public let stepsNow: Double?                   // nil = HealthKit 读不到
    public let stepRatePerMinute120: Double?
    public let minutesUntilHabitualBedtime: Double?
    public let activity: ActivityRecognizerState
    public let exerciseRecovery: Double            // E(now)
    public let weather: Weather?                   // nil = 天空空白
    public let body: BodyShapeState
    public let session: SessionOverride?
    public let subtitle: String
    public let now: Date; public let habitualBedtime: Date?
    public init(...)
}
public struct SceneParameters: Sendable, Equatable, Codable, Hashable {
    public let slopeTier: SlopeTier; public let slopeDegrees: Double
    public let position: Double                    // u
    public let projectedPosition: Double?          // û，仅 û − u > 0.05
    public let weather: Weather?
    public let body: BodyShape; public let spirit: Spirit; public let posture: Posture
    public let keyframePhase: Double               // 组件固定 0
    public let sketch: SketchFlags
    public let figureOpacity: Double
    public let subtitle: String
    public let ageLine: String
    public let sceneVersion: String
}
public enum PositionMapper {
    public static func position(ladder: MicrolifeLadder, steps: Double) -> Double
    public static func projection(ladder: MicrolifeLadder, steps: Double, ratePerMinute: Double, minutesRemaining: Double) -> Double
}
public enum SceneComposer { public static func compose(_ inputs: SceneInputs) -> SceneParameters }
public struct PostureInterval: Sendable, Equatable, Codable { public let start: Date; public let end: Date; public let posture: Posture; public let positionDelta: Double }   // 会话走动段的位移 Δu
public struct SceneSnapshot: Sendable, Equatable, Codable {
    public let base: SceneParameters
    public let generatedAt: Date
    public let weatherTimeline: [WeatherTransition]
    public let postureTimeline: [PostureInterval]  // 会话中非空
    public let eveningEntryAt: Date?               // 20:00 晚间动作条目（阶段 3 字幕为空，条目仍放）
    public let ageLineUntil: Date?                 // 年龄行显示到何时（3 秒收回）
}
public struct SceneTimelineEntry: Sendable, Equatable, Codable { public let date: Date; public let parameters: SceneParameters; public let showsAgeLine: Bool }
public enum SceneTimelineBuilder {
    /// 纯值展开：基参数 + 天气时刻表 + 姿态时刻表 + 年龄行收回 → 按时间升序的条目；widget 进程可调用。
    public static func entries(snapshot: SceneSnapshot, from: Date, until: Date) -> [SceneTimelineEntry]
}
```

**常量表（`SceneConstants.Scene`，规格 10.1、10.2、10.6、15）**

| 常量 | 值 |
|---|---|
| `slope.degrees` | flat 0 / gentle 5 / uphill 11 / steep 18；缺档 → gentle + dashedGround |
| `projection.minimumGap` / `.rateWindowMinutes` | 0.05 / 120 |
| `body.tierCenters`（Δ 节点） | −5, −2.5, 0, +2.5, +5 |
| `body.spineCurvature` / `.strideScale` / `.backpackWeight` | [0, 0.05, 0.15, 0.35, 0.50] / [1.15, 1.05, 1.00, 0.85, 0.70] / [0.3, 0.5, 0.7, 0.9, 1.0] |
| `body.caneOnDelta` / `.caneOffDelta` | ≥ +4 / < +3.5（**裁定**滞回，避免闪烁） |
| `body.spineMaxDegrees` | 40（κ 的量纲说明，渲染用） |
| `body.halfLifeWeeks` / `.weeklyAlpha` | 4 / 1 − 2^(−1/4) = 0.15910 |
| `spirit.eyeBrightness` / `.headPitch` / `.footLift` / `.cadence` | go 1.0/+8/1.0/1.10；steady 0.8/+3/0.85/1.00；care 0.6/−3/0.6/0.90；recover 0.4/−8/0.4/0.80 |
| `opacity.fullHalfWidth` / `.minHalfWidth` / `.floor` | 1.5 / 3.0 / 0.7；α = clamp(1 − 0.3 × (hw − 1.5)/1.5, 0.7, 1.0)。**裁定**：规格 10.2 公式的系数 0.2 在 hw = 3 给 0.8，与同段文字"≥3 岁 0.7"矛盾，取文字端点，规格同步改 |
| `ageLineDuration` | 3 s |
| `eveningEntryHour` | 20 |
| `subtitle.maxSmall` / `.maxMedium` | 12 / 20 汉字（渲染截断，参数本身不截） |

**核心规则**
- **坡度**：`SlopeTier(tier:)`；facts.isProvisional / !isScored / isTravel → 坡角取 gentle 且 `dashedGround`。
- **位置**：stepsNow nil → u = 0 且 `figureSketch`；否则 u = (ladder.stepMicrolives(steps) + ladder.sleepMicrolives − ladder.minimum)/(ladder.maximum − ladder.minimum)，钳 [0, 1]。û：steps_proj = min(ladder.stepCap, steps + rate × max(0, minutesRemaining))；rate 或 minutesRemaining nil → û nil；仅 û − u > 0.05 输出。
- **体型**：周更：`smoothedDelta = prev + α(Δ − prev)`，首次 = Δ；节点线性插值取 κ/σ/ρ；拄杖滞回；`isCalibrating` → `BodyShape.level` + `lockedBody`。
- **精神头**：tier nil → steady。
- **线稿态表**（规格 10.6）：PENDING/UNSCORABLE/临时/TRAVEL → dashedGround（天空照常）；!hasSleepRecord → dashedGround + emptySky，u 从 sleepMicrolives = 0 出发；!watchWornYesterday 或 stepsNow nil → figureSketch，u = 0；isAgeCalibrating → figureSketch + lockedBody；weather nil → emptySky。
- **不透明度**：按 ageHalfWidth；线稿态时仍算但渲染忽略。
- **姿态**：`PostureMapper.posture(...)`，stateDuration = now − activity.stateSince。
- **时间线展开**：条目 = {from} ∪ 天气转换 ∪ 姿态区间端点 ∪ eveningEntryAt ∪ ageLineUntil，每个条目的 parameters 由 base 替换 weather / posture / position(+Δu) / ageLine 显示标志得到；`showsAgeLine` 只在 [from, ageLineUntil) 内为真。
- `sceneVersion = SceneEngine.version`。

**测试清单**
- `坡度四档角度与缺档取缓坡加虚线` —。
- `位置公式黄金六点` — 用 Task 5 阶梯：睡够 0/4,000/6,000/8,000/10,000 与短睡 0 步。
- `虚线投影只在 û − u > 0.05 时出现且封顶` —。
- `投影需要速率与剩余分钟，缺一为 nil` —。
- `体型平滑：固定 Δ 序列的黄金值` — 12 周 Δ 从 0 跳到 −4：第 1 周 −0.636、第 4 周 −2.0（半衰期）、第 12 周 −3.5 ±0.02。
- `体型同一周重复更新无副作用` —。
- `体型节点插值与端点钳制` — Δ −7 与 +7。
- `拄杖滞回 4.0 上 / 3.5 下` —。
- `校准中体型锁持平并置 lockedBody` —。
- `精神头四档与 nil` —。
- `线稿态表七行` — 参数化。
- `不透明度端点与线性` — hw 1.5 → 1.0、2.25 → 0.85、3 → 0.7、4 → 0.7。
- `同一 SceneInputs 两次合成逐位相同且 Codable 往返` — 规格 13 确定性测试。
- `时间线展开：天气转换替换 weather、其余字段不变` —。
- `时间线展开：走动段替换姿态并按 Δu 前移，读段恢复` —。
- `时间线展开：年龄行只在 3 秒窗内为真` —。
- `时间线条目按时间升序且去重` —。

**变异验证**
1. 把不透明度系数改回 0.2 → "hw 3 → 0.7"红。
2. 把体型平滑 α 改成 0.5 → 黄金值三点红。

**提交信息**：`feat(scene): 场景合成——坡度、位置与虚线投影、体型半衰期平滑、精神头、线稿态、SceneParameters 与时间线展开`

---

## Task 9：FocusSession——状态机、节奏表、专注成本四量、自评、Live Activity 内容模型

**目标**：读书专注的"岩台加走动"状态机（开始、读、走动、结束、自动兜底）、运动会话的计时壳、成本句、自评与 Live Activity 内容状态；不依赖 ActivityKit。

**Files**
- `Sources/FocusSession/FocusKind.swift`、`SegmentKind.swift`、`Segment.swift`、`Rhythm.swift`、`EndReason.swift`、`FocusSessionState.swift`、`FocusPhase.swift`、`FocusSessionMachine.swift`、`HeartRateBucket.swift`、`FocusCost.swift`、`FocusCostCalculator.swift`、`SelfRating.swift`、`LiveActivityContent.swift`、`LiveActivityContentBuilder.swift`、`FocusConstants.swift`
- `Tests/FocusSessionTests/`

**Interfaces**

Consumes：`StatusTier`、`MicrolifeLadder`（VitalsCore）。

Produces：
```swift
public enum FocusKind: String, Sendable, Codable { case reading, exercise }
public enum SegmentKind: String, Sendable, Codable { case reading, walking, exercising }
public struct Segment: Sendable, Equatable, Codable, Hashable { public let kind: SegmentKind; public let start: Date; public let end: Date }
public struct Rhythm: Sendable, Equatable, Codable, Hashable {
    public let readingMinutes: Int; public let walkingMinutes: Int
    public static func standard(for tier: StatusTier?) -> Rhythm       // nil → steady
    public init(readingMinutes: Int, walkingMinutes: Int)
}
public enum EndReason: String, Sendable, Codable { case user, auto, timeout }
public struct FocusSessionState: Sendable, Equatable, Codable {
    public let id: UUID; public let kind: FocusKind; public let start: Date
    public let rhythm: Rhythm; public let statusTier: StatusTier?
    public let plannedSegments: [Segment]          // 开始时一次算到兜底时刻
    public var end: Date?; public var endReason: EndReason?
    public var selfRating: SelfRating?; public var experimentArm: String?
}
public enum FocusPhase: Sendable, Equatable {
    case reading(segment: Segment, index: Int)
    case walking(segment: Segment, index: Int)
    case exercising(since: Date)
    case ended(reason: EndReason)
}
public enum FocusSessionMachine {
    public static func start(kind: FocusKind, at: Date, statusTier: StatusTier?, rhythm: Rhythm, id: UUID) -> FocusSessionState
    public static func phase(of state: FocusSessionState, at now: Date) -> FocusPhase       // 超过兜底 → .ended(.timeout)
    public static func end(_ state: inout FocusSessionState, at: Date, reason: EndReason)
    public static func transitionTimes(_ state: FocusSessionState) -> [Date]                 // 走动段起点，≤ notificationCap 个
    public static func completedSegments(_ state: FocusSessionState, until: Date) -> [Segment] // 截断到 end/now
    public static func walkPositionDelta(walkingMinutes: Int, ladder: MicrolifeLadder, stepsAtStart: Double) -> Double  // Δu_walk
    public static func isEligibleReadingSegment(_ segment: Segment, session: FocusSessionState) -> Bool   // 规格 9.2：≥10 分钟且未被 timeout 截断
}
public struct HeartRateBucket: Sendable, Equatable, Codable { public let start: Date; public let meanHR: Double?; public init(start: Date, meanHR: Double?) }
public struct FocusCost: Sendable, Equatable, Codable, Hashable {
    public let elevationBPM: Double?; public let slopePer10Min: Double?; public let recoveryMinutes: Double?
    public let seatedMinutes: Int; public let hrCoverage: Double
}
public enum FocusCostCalculator {
    public static func cost(session: FocusSessionState, buckets: [HeartRateBucket], baseline: Double, until: Date) -> FocusCost
    public static func sentence(_ cost: FocusCost) -> String                                    // ≤ 20 字
}
public struct SelfRating: RawRepresentable, Sendable, Equatable, Codable, Hashable { public let rawValue: Int; public init?(rawValue: Int) }   // 1...5
public struct LiveActivityContent: Sendable, Equatable, Codable, Hashable {
    public let current: Segment?; public let next: Segment?
    public let staleDate: Date?                    // = 当前读段结束
    public let posture: String                     // Posture.rawValue（不 import SceneEngine）
    public let isEnded: Bool; public let costSentence: String?; public let awaitingRating: Bool
    public let upcomingWeather: [Date]             // 未来 3 h 转换时刻（由 Task 12 填）
}
public enum LiveActivityContentBuilder { public static func content(for state: FocusSessionState, at now: Date, cost: FocusCost?, upcomingWeather: [Date]) -> LiveActivityContent }
```

**常量表（`FocusConstants`，规格 10.5、8.2、15）**

| 常量 | 值 |
|---|---|
| `rhythm` | go 50/5；steady 40/5；care 30/10；recover 25/10（分钟） |
| `readingTimeout` / `exerciseTimeout` | 3 h / 4 h |
| `notificationCap` | 8 |
| `sitDownCancelWindow` | 1.5 s（app 手势，常量放这里） |
| `walkStepsPerMinute` | 80 |
| `walkAdoptionStepsPerMinute` | 80（会话内采纳信号 ≥ 80 × 段长；阶段 4 消费） |
| `minimumEligibleReadingMinutes` | 10 |
| `cost.elevationTiers` | ≤5 "跟平时一样"；6–15 "略高"；>15 "高不少" |
| `cost.slopeThresholdPer10Min` | +2 bpm |
| `cost.recoveryTiers` | ≤5 "落得快"；6–10 "一般"；>10 "落得慢" |
| `cost.recoveryTargetAboveBase` | +5 bpm |
| `cost.minimumHRCoverage` | 0.60 |
| `endStateRetention` | 15 min |
| `ratingRange` | 1…5 |

**核心规则**
- **预排**：从 start 起 读段 → 走动段 交替，直到累计 ≥ readingTimeout 截断最后一段；运动会话只有一个 `.exercising` 段到 exerciseTimeout。
- **phase**：now < end（或 end nil）→ 落在哪个 planned 段；now ≥ 兜底 → `.ended(.timeout)`（调用方据此落库）。
- **Δu_walk** = ladder.stepMicrolives(steps₀ + 80 × 分钟) − ladder.stepMicrolives(steps₀)，除以 (max − min)。
- **成本四量**：高多少 = 会话内桶均值 − base；一路往上 = 最小二乘斜率 × 10 min（>2 才说）；回落 = 每个走动段结束后首次 HR ≤ base+5 的分钟数，多段取均值；坐了多久 = 读段累计分钟（截断到 until）；hrCoverage = 有 HR 的桶 / 会话桶。coverage < 0.6 → 句子只说"坐了 N 分钟"。
- **句子**：拼接顺序 坐了 N 分钟 → 心率 X → 起身后 Y（无走动段则省）；斜率成立时用"一路往上"替代 X 段；总长 ≤ 20 字，超长按尾段丢弃。
- Live Activity：`staleDate` = 当前读段 end；走动段中 current = 走动段、next = 下一读段；结束后 `isEnded`、`awaitingRating = selfRating == nil`。

**测试清单**
- `节奏表四档` —。
- `预排读走交替直到 3 小时且最后一段截断` — 段数与末端。
- `运动会话 4 小时单段` —。
- `phase 在读段、走动段、结束、超时四态` — 边界时刻取左闭右开。
- `用户结束记录 end 与 reason` — 再 end 无副作用。
- `走动段起点作为通知时刻且 ≤ 8 条` — 平地 3 小时有 3 个走动段；陡坡 5 个。
- `Δu_walk 用 80 步/分与阶梯` — 5 分钟 400 步。
- `合格读段：≥10 分钟且未被超时截断` —。
- `成本：高多少三档边界 5/6/15/16` —。
- `成本：斜率 >2 才说一路往上` — 合成上升 3 bpm/10 min。
- `成本：回落分钟数取首次 ≤ base+5、多段平均` —。
- `成本：覆盖 <60% 只说坐了多久` —。
- `句子示例"坐了 95 分钟，心率略高，起身后落得快"` — 字面。
- `句子 ≤ 20 字` — 最长组合。
- `自评只接受 1…5` —。
- `Live Activity 内容 staleDate 等于读段结束、走动段中切换` —。
- `状态与内容 Codable/Hashable 往返` —。

**变异验证**
1. 把预排改成不截断最后一段 → 3 小时测试红。
2. 把回落目标改成 base+10 → 回落测试红。

**提交信息**：`feat(focus): 读书专注状态机、节奏表、成本四量与句子、自评、Live Activity 内容模型`

---

## Task 10：Storage V3——结算扩列、SceneSnapshot、FocusSession 表、迁移、只读容器

**目标**：`DailySettlement` 增加年龄与微生命列，新增 `SceneSnapshotRecord` 与 `FocusSessionRecord`，V2 → V3 轻量迁移沿用 R-15-1 嵌套版本类，widget 的只读打开路径先比对 schema 版本。

**Files**
- `Sources/Storage/VitalsSchema.swift`（V3、MigrationPlan、`readOnlyContainer`）、`DailySettlementV2.swift`（新：冻结 `V2.DailySettlement`）、`DailySettlement.swift`（改为 `V3.DailySettlement` + 顶层别名）、`SceneSnapshotRecord.swift`、`FocusSessionRecord.swift`、`IngestOutcome.swift`（`DailySettlementSnapshot` 扩）、`SceneSnapshotSnapshot.swift`、`FocusSessionSnapshot.swift`、`VitalsStore.swift`（新方法）、`ReadOnlyVitalsStore.swift`、`VitalsStoreLocation.swift`（schema 标记）、`VitalsExport.swift`/`VitalsImport.swift`（schemaVersion 3、两张新表）
- `Tests/StorageTests/SchemaMigrationV3Tests.swift`、`SceneSnapshotStoreTests.swift`、`FocusSessionStoreTests.swift`、`ReadOnlyStoreTests.swift`

**Interfaces**

Consumes：`VitalsSchema.V2`、`MigrationPlan`、`VitalsStore`、`DailySettlementSnapshot`、`ExportEnvelope`、`importEnvelope`（阶段 2）；`VitalsStoreLocation`。

Produces：
```swift
extension VitalsSchema {
    public enum V3: VersionedSchema { /* RawObservation, V2.EngineStateRecord, EventLogEntry, V3.DailySettlement, JournalTag, SceneSnapshotRecord, FocusSessionRecord */ }
    // MigrationPlan.schemas = [V1, V2, V3]；stages 加 .lightweight(V2 → V3)
    public static func readOnlyContainer(at storeURL: URL) throws -> ModelContainer   // allowsSave false；不传 migrationPlan；调用前必须 schemaMarker 一致
}
public typealias DailySettlement = VitalsSchema.V3.DailySettlement   // 新列（全部有默认值）：
//   ageDelta: Double = 0, ageDisplayDelta: Int? = nil, ageIsCalibrating: Bool = true, ageLine: String = "校准中",
//   ageWeekIndex: Int = 0, statusAdjustmentYears: Double = 0,
//   microlivesSleepComponent: Double = 0, microlivesStepsComponent: Double = 0, microlivesIsEvaluable: Bool = true,
//   ladderPayload: Data = Data(), hasSleepRecord: Bool = false, watchWornYesterday: Bool = false, ageEngineVersion: String = ""
public struct DailySettlementSnapshot { /* 原 15 字段 + 上述 13 个 */ }
@Model public final class SceneSnapshotRecord { cycleID: String = ""; generatedAt: Date; reason: String = ""; payload: Data = Data() }   // payload = SceneSnapshot JSON
@Model public final class FocusSessionRecord { sessionID: String = ""; kind: String = ""; start: Date; end: Date?; endReason: String?; statusTier: Int?; readingMinutes: Int = 0; walkingMinutes: Int = 0; segmentsPayload: Data = Data(); costPayload: Data?; selfRating: Int?; experimentArm: String?; hrCoverage: Double = 0 }
public struct SceneSnapshotSnapshot: Sendable, Equatable { cycleID: String; generatedAt: Date; reason: String; payload: Data }
public struct FocusSessionSnapshot: Sendable, Equatable, Codable { /* 与 FocusSessionRecord 逐字段 */ }
extension VitalsStore {
    public func saveSceneSnapshot(_ snapshot: SceneSnapshotSnapshot) throws            // 追加一行；保留最近 keepSceneSnapshots 行，其余删除
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot?
    public func upsertFocusSession(_ session: FocusSessionSnapshot) throws           // 按 sessionID
    public func activeFocusSession() throws -> FocusSessionSnapshot?                  // end == nil 且 start 最新
    public func focusSessions(from: Date, to: Date) throws -> [FocusSessionSnapshot]
    public func settlements(from: Date, to: Date) throws -> [DailySettlementSnapshot]   // 按 settledAt，供 28 天均值与周更输入
    public func cycleIDs(withEventKind kind: String) throws -> Set<String>           // Task 11 导入去重
    public static let keepSceneSnapshots = 48
}
public actor ReadOnlyVitalsStore {                                                     // widget 用；@ModelActor，只有读
    public init(container: ModelContainer)
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot?
    public func activeFocusSession() throws -> FocusSessionSnapshot?
    public func latestSettlementFacts() throws -> (isProvisional: Bool, needsReauth: Bool)?   // 字幕系统句的两项
}
extension VitalsStoreLocation {
    public static let schemaMarkerFileName = "schema-version"
    public static func writeSchemaMarker(inStoreDirectory: URL, version: Schema.Version) throws
    public static func readSchemaMarker(inStoreDirectory: URL) throws -> Schema.Version?
}
```

**核心规则**
- R-15-1：`DailySettlement` 布局变了 → V1、V2 列冻结的 `V2.DailySettlement`（现有类原样搬进嵌套、不改列），V3 列 `V3.DailySettlement`；其余共用类不动。真实迁移测试：V2 落盘 → V3 打开 → 旧行在且新列为默认值。
- **只读路径（承接第 10 条）**：主 app 每次成功建容器后 `writeSchemaMarker(version: VitalsSchema.schema.version)`；widget 打开前 `readSchemaMarker`，与 `VitalsSchema.schema.version` **不等或缺失 → 不打开容器**，显示"打开 DualVitals 完成更新"占位。原因（实测，承接清单第 10 条）：SwiftData 在不传计划时仍会自动推断轻量迁移，widget 进程一旦打开就会迁移；标记文件是唯一可靠的前置比对。`readOnlyContainer` 的 `ModelConfiguration(allowsSave: false)` 是第二道防线。
- 导出 `schemaVersion = 3`，新增 `sceneSnapshots`（只导最近 48 行）与 `focusSessions`；导入按 sessionID / generatedAt 幂等；导入器拒绝 >3。
- 所有写方法内部 `modelContext.save()`（规格 10.6"写后必 save 再 reload"）。

**测试清单**
- `V2 落盘后以 V3 打开，旧结算行在且新列为默认值` —。
- `MigrationPlan 声明 V2→V3 且容器挂着它` —。
- `结算快照 28 字段往返` —。
- `场景快照追加并只保留 48 行` —。
- `最新场景快照按 generatedAt` —。
- `会话按 sessionID upsert、活跃会话取 end 为 nil 的最新` —。
- `settlements(from:to:) 按 settledAt 升序` —。
- `cycleIDs(withEventKind:) 去重` —。
- `schema 标记写读往返、缺失为 nil` —。
- `标记不一致时 ReadOnly 路径拒绝打开` — 辅助函数 `ReadOnlyVitalsStore.canOpen(storeDirectory:)`。
- `只读容器 allowsSave 为 false 且插入抛错` —。
- `导出含两张新表且 schemaVersion 3；导入幂等；拒绝版本 4` —。
- `导入后 rollback 分支不留半写` — 承接第三节 importEnvelope 顺带补。

**变异验证**
1. 把 `canOpen` 的相等比较改成 `>=` → "标记不一致拒绝"红（用旧标记 2.0.0 与新 schema）。
2. 把 `saveSceneSnapshot` 的裁剪去掉 → "只保留 48 行"红。

**提交信息**：`feat(storage): Storage V3——结算扩年龄与微生命列、SceneSnapshot 与 FocusSession 表、V2→V3 迁移、widget 只读路径与 schema 标记`

---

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

## Task 12：AppCore——场景服务与 reload 预算、触发中枢与后台任务、专注会话服务与通知

**目标**：把 Settlement → SceneEngine → SceneSnapshot → WidgetKit 的编排、四级触发的注册（含承接第 7、8 条）、会话的开始/结束（Live Activity、本地通知、reload）做成可测试的 `AppCore`，app target 只留框架适配器。

**Files**
- `Sources/AppCore/AppCoreConstants.swift`、`SceneService.swift`、`SceneInputsBuilder.swift`、`ReloadBudget.swift`、`WidgetReloading.swift`（协议）、`BackgroundRefreshPolicy.swift`、`TriggerHub.swift`、`FocusSessionService.swift`、`LiveActivityPresenting.swift`（协议）、`NotificationPlan.swift`、`NotificationScheduling.swift`（协议）、`SubtitleComposer.swift`
- `Sources/HealthKitSource/HealthKitSource.swift`（`intradayBuckets`）、`HealthQuerying.swift`（`bucketStatistics`）
- `App/Adapters/WidgetCenterReloader.swift`、`BackgroundTaskAdapter.swift`、`ActivityKitPresenter.swift`、`UserNotificationScheduler.swift`、`HealthObserverAdapter.swift`

**Interfaces**

Consumes：Task 6 `ForecastInputs`、`WeatherForecaster`、`TwoProcessModel`；Task 7 `ActivityBucket`、`ActivityRecognizer`、`ActivityRecognizerState`；Task 8 `SceneInputs`、`SettlementFacts`、`SceneComposer`、`SceneSnapshot`、`BodyShapeState`；Task 9 `FocusSessionMachine`、`FocusSessionState`、`FocusCostCalculator`、`LiveActivityContentBuilder`、`HeartRateBucket`；Task 10 `VitalsStore.saveSceneSnapshot`、`latestSettlement`、`upsertFocusSession`、`activeFocusSession`；Task 11 `SettlementCoordinator.settle(trigger:)`、`HealthKitSource.hasRecentWhoopSleepWrite`；`SettlementTrigger`；`RetrySchedule`。

Produces：
```swift
public enum AppCoreConstants {
    public enum Reload { public static let minimumIntervalForPostureOrPosition: TimeInterval = 600; public static let dailyPostureOrPositionCap = 24; public static let dailyTotalTarget = 30 }
    public enum Background { public static let taskIdentifier = "com.longroad.app.refresh"; public static let earliestBeginLeadTime: TimeInterval = 20 * 60; public static let medianWindowDays = 14; public static let networkTimeout: TimeInterval = 20 }
    public enum Intraday { public static let bucketLength: TimeInterval = 300; public static let recentWindow: TimeInterval = 900; public static let rateWindow: TimeInterval = 7200 }
    public enum Subtitle { public static let awaitingScore = "等待 WHOOP 打分"; public static let needsReauth = "需要重新连接 WHOOP" }
}
public protocol WidgetReloading: Sendable { func reloadAll() async }
public protocol LiveActivityPresenting: Sendable { func start(sessionID: UUID, content: LiveActivityContent) async throws; func update(sessionID: UUID, content: LiveActivityContent) async; func end(sessionID: UUID, content: LiveActivityContent, retention: TimeInterval) async }
public struct NotificationRequestSpec: Sendable, Equatable { public let id: String; public let at: Date; public let title: String; public let body: String; public let isTimeSensitive: Bool }
public protocol NotificationScheduling: Sendable { func schedule(_ specs: [NotificationRequestSpec]) async; func cancel(ids: [String]) async }
public actor ReloadBudget {
    public init(defaults: UserDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar)
    public enum Reason: String, Sendable { case settlement, postureOrPosition, sessionStart, sessionEnd, exerciseEnd, ageLine }
    public func permit(_ reason: Reason) -> Bool                       // postureOrPosition 受 10 分钟与 24 次约束；其余总放行但计数
    public func countsToday() -> [Reason: Int]
}
public enum SceneInputsBuilder {
    public static func facts(settlement: DailySettlementSnapshot, needsReauth: Bool) -> SettlementFacts
    public static func forecastInputs(sleeps: [SleepRecord], mainSleep: SleepRecord?, firstHeartRateAt: Date?, habitualWakeSecondsOfDay: TimeInterval, lastWorkoutEnd: Date?, timezoneOffset: TimeInterval) -> ForecastInputs?
}
public enum SubtitleComposer { public static func subtitle(isProvisional: Bool, needsReauth: Bool) -> String }   // 阶段 3 只有系统句
public actor SceneService {
    public init(store: VitalsStore, health: HealthKitSource, reloader: any WidgetReloading, budget: ReloadBudget, now: @escaping @Sendable () -> Date, calendar: Calendar)
    /// 结算后：算天气时刻表、合成基参数、写 SceneSnapshot（reason "settlement"）、reload。
    public func refreshAfterSettlement() async throws
    /// 位置/姿态刷新：查日内桶（今日、从主睡眠 end 起）、推进识别状态（持久化在 App Group defaults）、合成、写快照、按预算 reload。
    public func refreshPosition(reason: ReloadBudget.Reason) async throws
    public func refreshForSession(_ session: FocusSessionState?) async throws          // 姿态时刻表 + Δu
    public func exerciseEnded(at: Date) async throws                                     // 重算 E、写快照、reload
    public func showAgeLine(until: Date) async throws
}
public enum BackgroundRefreshPolicy {
    public static func earliestBeginDate(mainSleepEnds: [Date], now: Date, calendar: Calendar) -> Date   // 14 天中位起床钟点 + 20 分钟的下一次；无历史 → now + 8 h
}
public actor TriggerHub {
    public init(coordinator: SettlementCoordinator, scene: SceneService, health: HealthKitSource, now: @escaping @Sendable () -> Date)
    public func appBecameActive() async                     // 触发 2 + refreshPosition(.postureOrPosition)
    public func protectedDataAvailable() async              // 触发 3
    public func healthObserverFired(identifier: String) async   // sleepAnalysis → 先 hasRecentWhoopSleepWrite(12 h)；workoutType → exerciseEnded；stepCount/heartRate → refreshPosition
    public func backgroundRefresh() async -> Bool           // 触发 4，网络超时 20 s；返回是否成功；调用方末尾必须重新 submit
}
public actor FocusSessionService {
    public init(store: VitalsStore, scene: SceneService, health: HealthKitSource, activity: any LiveActivityPresenting, notifications: any NotificationScheduling, now: @escaping @Sendable () -> Date, idGenerator: @escaping @Sendable () -> UUID)
    public func start(kind: FocusKind?) async throws -> FocusSessionState               // nil → 按识别/进行中锻炼自动选
    public func end(reason: EndReason) async throws -> (state: FocusSessionState, cost: FocusCost)?
    public func rate(_ rating: SelfRating) async throws                                 // 事件 selfRating + 记录列
    public func checkTimeout() async throws                                             // 3 h / 4 h 兜底与运动收尾判定
}
public enum NotificationPlan { public static func requests(for state: FocusSessionState) -> [NotificationRequestSpec] }   // 走动段起点"起身走走"，≤8，time-sensitive
extension HealthKitSource { public func intradayBuckets(from: Date, to: Date) async throws -> [ActivityBucket] }   // 步数和 + 心率均值，来源谓词
```

**核心规则**
- **reload 预算**：`postureOrPosition` 只在距上次 ≥10 分钟且当日 <24 次时放行；其余原因放行并计数；每日计数按当地日重置；事件 `sceneReload` 记原因。`Button(intent:)` 的 reload 不经预算。
- **场景刷新**：`refreshAfterSettlement` 用最新结算 + 35 日睡眠算 `ForecastInputs`，`WeatherForecaster.timeline` 从起床到 28 日中位入睡；`SceneSnapshot.eveningEntryAt` = 当地 20:00；写快照后 reload(.settlement)。`refreshPosition`：`intradayBuckets(from: 主睡眠 end, to: now)`；stepsNow = Σ 桶步数；rate120 = 最近 120 分钟步数/120；识别状态从 defaults 载入、逐桶推进只处理新桶、存回；HR_base 逐级回退（14 天桶 → 7 天 → 睡眠 RHR + 8）。
- **触发中枢**：观察者回调里每条路径先 `completionHandler`（适配器层保证）；`sleepAnalysis` 过滤失败不结算；`workoutType` → `exerciseEnded`；BG 任务：`withTimeout(20 s)` 包裹 `settle(.backgroundRefresh)`，末尾适配器重新 submit（`defer`）。
- **会话服务**：start：写 `FocusSessionRecord`、`scene.refreshForSession`、`activity.start`、`notifications.schedule(NotificationPlan)`、reload(.sessionStart)；end：成本（`intradayBuckets` → `HeartRateBucket`）、`activity.end(retention: 15 min)`、取消剩余通知、reload(.sessionEnd)、事件 `focusSession`；`checkTimeout` 由前台与 BG 任务调用。运动会话的自动收尾用 `ActivityRecognizer.hasExerciseEnded` 或 `workoutType` 交付。
- 自评：事件是真相（`selfRating`），记录列是副本。

**测试清单**
- `预算：姿态刷新 9 分钟内第二次拒绝、10 分钟放行、第 25 次拒绝` —。
- `预算：结算与会话原因不受限但计数` —。
- `预算：跨当地日计数重置` —。
- `结算后快照含当日天气时刻表与 20:00 条目` — 假 store 记录。
- `位置刷新只推进新桶且识别状态持久化` —。
- `HR_base 三级回退` —。
- `字幕：临时结算 → 等待 WHOOP 打分；需重授权优先` —。
- `触发中枢：sleepAnalysis 无 WHOOP 12 小时内写入时不结算` —。
- `触发中枢：workoutType 交付触发 exerciseEnded` —。
- `BG 最早开始时刻 = 14 天中位起床 + 20 分钟的下一次` — 含无历史回退。
- `BG 任务超时 20 秒返回 false` — 慢假编排器。
- `会话开始：写记录、Live Activity、≤8 条通知、reload` —。
- `会话结束：成本句、15 分钟保留、取消通知、focusSession 事件` —。
- `自评写事件与记录列` —。
- `3 小时兜底 timeout 收尾` —。
- `运动会话由识别收尾判定自动结束` —。
- `intradayBuckets 步数与心率来源过滤` — 假 HealthQuerying。

**变异验证**
1. 把预算的 10 分钟改成 0 → "9 分钟内拒绝"红。
2. 去掉 `hasRecentWhoopSleepWrite` 判断 → 触发中枢测试红。

**提交信息**：`feat(app-core): 场景服务与 reload 预算、四级触发中枢与 BG 任务常量、专注会话服务（Live Activity、通知、自评事件）`

---

## Task 13：SceneRendering——主题令牌、五套骨架与关键帧、Canvas 渲染、快照测试

> **资产形式待定（控制者 2026-09-18 注）。** 规格 10.8 定的美术方向是分层手绘资产，不是矢量骨架；本任务草稿里的"五套骨架与关键帧、Canvas 渲染"是起草时的假设，**实现前必须按 10.8 改写为资产合成器**：按坡度/天气/姿态/体型/神态选层叠加，人物沿路径的位置与相邻体型的交叉淡入由参数控制。资产由画师或图像模型按 10.8 的规格产出，进本任务的 Files。Task 14、15 的渲染调用随之改。在美术方向与人物定稿前，本任务不派发。

**目标**：一套参数化矢量人物：12 关节二维正向运动学、五套骨架各自关键帧、体型/精神头参数作用在关节上；坡、路、天空、虚线、岩台；深浅两套 `SceneTheme`；线稿态；黄金图快照。

**Files**
- `Sources/SceneRendering/SceneTheme.swift`、`Joint.swift`、`Pose.swift`、`FigureSkeleton.swift`、`Keyframes.swift`、`FigureRenderer.swift`、`TerrainRenderer.swift`、`SkyRenderer.swift`、`SceneRenderer.swift`、`SceneView.swift`、`SceneCanvas.swift`（家族画布尺寸）
- `Tests/SceneRenderingTests/SkeletonTests.swift`、`SnapshotTests.swift`、`__Snapshots__/`

**Interfaces**

Consumes：Task 8 `SceneParameters`、`BodyShape`、`Spirit`、`SketchFlags`、`SlopeTier`；Task 7 `Posture`；Task 6 `Weather`。

Produces：
```swift
public struct SceneTheme: Sendable, Equatable {
    public let skyClear, skyCloud, skyRain, groundFill, groundStroke, path, figureAccent, figureSkin, outline: Color
    public static let light: SceneTheme; public static let dark: SceneTheme
    public static let strokeWidth: CGFloat = 2.5; public static let sketchStrokeWidth: CGFloat = 1.5
}
public enum Joint: Int, CaseIterable { case head, neck, spineMid, hip, shoulderL, shoulderR, elbowL, elbowR, kneeL, kneeR, ankleL, ankleR }
public struct Pose: Equatable { public var angles: [Joint: Double]; public var footLiftL: Double; public var footLiftR: Double }
public enum FigureSkeleton {
    public static func keyframes(for posture: Posture) -> [Pose]                    // walking 8、running 6、reading 4、standing 2、resting 2
    public static func pose(posture: Posture, phase: Double, body: BodyShape, spirit: Spirit) -> Pose   // 相位插值 + 体型/精神头作用
    public static func jointPositions(_ pose: Pose, body: BodyShape, scale: CGFloat) -> [Joint: CGPoint]   // 正向运动学
}
public enum SceneCanvas: CaseIterable { case systemSmall, systemMedium, accessoryRectangular, accessoryCircular, appScreen; public var size: CGSize { get } }
public struct SceneRenderer {
    public static func draw(_ parameters: SceneParameters, in context: inout GraphicsContext, size: CGSize, theme: SceneTheme, canvas: SceneCanvas, monochrome: Bool)
}
public struct SceneView: View { public init(parameters: SceneParameters, canvas: SceneCanvas, animatesLimbs: Bool) }   // 主题从 @Environment(\.colorScheme)；Reduce Motion 时 animatesLimbs 强制 false
```

**常量表（`SceneTheme` 与 `FigureSkeleton`，规格 10.2、10.6）**

| 令牌 | 浅色 | 深色 |
|---|---|---|
| sky.clear / sky.cloud / sky.rain | #BFE6FF / #D6DEE6 / #AEB9C6 | #1E3A5F / #2A3441 / #1F2730 |
| ground.fill / ground.stroke | #7CC96B / #4E8F40 | #3E7A3A / #2A5628 |
| path | #F2D9A6 | #8A6F3E |
| figure.accent / figure.skin | #FF6B3D / #FFD9B8 | #FF7A4D / #E8C4A0 |
| outline | #2B2B2B | #F2F2F2 |

| 常量 | 值 |
|---|---|
| 描边 / 线稿描边 / 圆头 | 2.5 pt / 1.5 pt / `.round` |
| 关节 12、关键帧 走 8 / 跑 6 / 翻书 4 / 站 2 / 歇 2 | |
| κ 作用 | 颈、脊柱中点、髋三关节前倾角合计 = κ × 40°，按 0.25/0.5/0.25 分配 |
| σ 作用 | 走/跑关键帧的步长（髋–踝水平距离）× σ |
| ρ 作用 | 背包尺寸 = 基准 × (0.6 + 0.4ρ)，肩带下垂 = 6 pt × ρ |
| 拄杖 | 右手多一条线到地面，仅 old2 |
| ε / 仰角 / 抬脚 | 眼睛高光不透明度；颈关节 + 角；关键帧抬脚高度 × footLift |
| 太阳 | 固定右上角，位置不随时间 |
| 云 | 从右侧进入遮住太阳一半（多云）；雨丝 6 条斜线（雨）+ 坡填色 ×0.9 亮度 |
| 岩台 | systemMedium 与 appScreen 可见，位于 u = 0.55 处（**裁定**） |
| 主色 ≤ 6 | 天空 1 + 坡 2 + 路 1 + 小人 2（描边不计） |
| 对比 | 外套 vs 坡填 ≥ 3:1；描边 vs 相邻填色 ≥ 4.5:1（测试算 WCAG 相对亮度） |
| 单色（锁屏 / accented） | 全部用 outline 单色，天气用形状（太阳圆、云轮廓、雨线）；`monochrome: true` |

**核心规则**
- 渲染是纯函数：`draw` 不读时间、不读环境；相位由参数给。app 屏的 `TimelineView(.animation)` 只改 `keyframePhase` 再调用同一 `draw`。
- 线稿态：`figureSketch` → 只描边、无填色、路径只画前 50%（按路径长度）；`dashedGround` → 坡面轮廓虚线 [6, 4]，无填色；`emptySky` → 不画太阳与云。
- 不透明度作用于整个人物图层。
- 快照：`ImageRenderer(scale: 2)`，PNG 与黄金图逐像素比较，容差：不同像素 ≤ 0.1%。黄金图首轮由实现生成、人工过目后入库（这是设计稿定稿的载体：Roger 看图、改常量、重录）。

**测试清单**
- `五套骨架关键帧数量` — 8/6/4/2/2。
- `相位 0 与 1 的姿态相同（循环闭合）` —。
- `κ 使三关节前倾角合计为 κ×40°` —。
- `σ 缩放步长而不改站姿` —。
- `ε 与仰角进入 Pose` —。
- `正向运动学在 12 关节上的黄金坐标（持平体型、站姿、相位 0）` —。
- `深浅两套对比度满足 3:1 与 4.5:1` — 计算而非快照。
- `主色计数 ≤ 6` —。
- `快照：坡度 4 × 精神头 4 × 天气 3 × 线稿 2（96 张）× 4 画布 × 2 色` — 参数化。
- `快照：体型 5 × 姿态 5（25 张）× 4 画布 × 2 色` —。
- `快照：PENDING、睡眠缺失、佩戴不足、校准中四种线稿态` —。
- `快照：单色模式 accessoryRectangular 与 accessoryCircular` —。
- `同一参数两次渲染字节相同` — 确定性。

**变异验证**
1. 把 κ 的分配改为全给颈关节 → 前倾角合计测试仍过但正向运动学黄金坐标红（证明坐标测试有牙）。
2. 把线稿态路径比例 50% 改 100% → 校准中快照红。

**提交信息**：`feat(rendering): 参数化矢量人物（五套骨架、12 关节、关键帧）、地形与天空、深浅主题与单色、快照黄金图`

---

## Task 14：Widget——timeline provider、五家族 + StandBy、AppIntent 按钮、年龄行、Live Activity 视图

> **实现注（2026-09-23，落地时与下文的差异）。** ① widget 不链接 AppCore，纯逻辑放新包 `WidgetCore`（依赖只在 widget 链接集合内），测试在 `WidgetCoreTests`，按钮决策 `FocusToggle` 在 AppCore。② `ShowAgeLineIntent` 在 widget 进程只写 App Group 标志（规格 10.2 原文），不经 `SceneService.showAgeLine`。③ `ToggleFocusIntent` / `RateFocusIntent` 放 `Shared/Intents/`（两个 target 都编，执行体只在 app：`DUALVITALS_APP`），intent 带按下时按钮上的字；按钮路径的 reload 不计 `ReloadBudget`。④ `StaticConfiguration` + `TimelineProvider`（没有可配置项）。⑤ 有效期 = 生成后第一个 04:00，过期给线稿占位；末条自补 04:00 锚点。⑥ `SceneEntry` 包 `WidgetCore.SceneWidgetEntry`（`focusActive` 代替 `FocusSessionState`）。⑦ 渲染经 `SceneView` 占位渲染器，计时细线是系统线性样式（Task 13 实测）。

**目标**：组件只读最新 `SceneSnapshot` 与进行中的 `FocusSession`，用 `SceneTimelineBuilder` 展开条目；一个按钮（开始/结束专注）、点小人出年龄行、其余区域深链；锁屏三家族与 StandBy；Live Activity 与灵动岛视图。

**Files**
- `Widget/DualVitalsWidgetBundle.swift`、`SceneWidget.swift`、`SceneTimelineProvider.swift`、`SceneEntryView.swift`、`AccessoryViews.swift`、`Intents/ToggleFocusIntent.swift`、`Intents/ShowAgeLineIntent.swift`、`LiveActivity/FocusActivityAttributes.swift`、`LiveActivity/FocusActivityView.swift`、`WidgetStoreAccess.swift`
- `App/Intents/ToggleFocusIntentHandler.swift`（intent 在主 app 进程执行的实现）
- `Tests/WidgetLogicTests/`（放在 `AppCore` 的测试 target 里的纯逻辑部分：条目展开与年龄行标志）

**Interfaces**

Consumes：Task 8 `SceneSnapshot`、`SceneTimelineBuilder.entries(snapshot:from:until:)`、`SceneTimelineEntry`；Task 9 `FocusSessionState`、`LiveActivityContent`；Task 10 `ReadOnlyVitalsStore`、`VitalsStoreLocation.readSchemaMarker`、`VitalsSchema.readOnlyContainer`；Task 12 `FocusSessionService.start/end`、`SceneService.showAgeLine`；Task 13 `SceneView`、`SceneCanvas`。

Produces：
```swift
struct SceneEntry: TimelineEntry { let date: Date; let parameters: SceneParameters; let showsAgeLine: Bool; let session: FocusSessionState?; let placeholderReason: String? }
struct SceneTimelineProvider: AppIntentTimelineProvider { /* getTimeline: 标记比对 → 只读 → entries(until: 次日 04:00) → policy .atEnd */ }
struct ToggleFocusIntent: LiveActivityIntent { static var title; func perform() async throws -> some IntentResult }   // 主 app 进程；start(kind: nil) 或 end(.user)
struct ShowAgeLineIntent: AppIntent { func perform() }                                          // scene.showAgeLine(until: now + 3 s)；reload 不计预算
struct FocusActivityAttributes: ActivityAttributes { typealias ContentState = LiveActivityContent; let sessionID: UUID }
```

**核心规则**
- Provider：`readSchemaMarker != VitalsSchema.schema.version` → 单条占位 entry（"打开 DualVitals 完成更新"），不打开容器；否则 `ReadOnlyVitalsStore.latestSceneSnapshot()` 解码 `SceneSnapshot`，`entries(from: now, until: 次日 04:00)`，会话中加 `session`。内存目标 <15 MB：不缓存图片、不解码历史行。
- 家族：systemSmall = 场景 + 字幕 + 按钮；systemMedium = 横向拉宽（岩台可见、虚线完整）；accessoryRectangular = 坡 + 姿态快照 + 天气符号，单色；accessoryCircular = 头像 + 天气符号；accessoryInline = 天气 SF Symbol + 坡度词；StandBy 沿用 systemSmall，天空画在场景内（`containerBackground(.clear)` 不承载天空）。
- 交互：按钮 `Button(intent: ToggleFocusIntent())`；小人区域 `Button(intent: ShowAgeLineIntent())`；其余 `widgetURL("dualvitals://scene")`。年龄行与字幕行 `.privacySensitive()`；小人 `.widgetAccentable()`。
- 组件不做肢体动画（`animatesLimbs: false`，相位 0）；走动段位移与倒计时用 `ProgressView(timerInterval:countsDown:)` 自定义样式（实机第 14 项不动则退回系统样式，常量 `usesCustomTimerStyle`）。
- Live Activity 视图：锁屏与灵动岛显示同一姿态快照 + 会话进度；`isStale` 时改画走动姿态；收尾状态放成本句 + 五个自评按钮（`RateFocusIntent(rating:)`）。

**测试清单**（纯逻辑放 AppCore 测试；视图靠快照与实机）
- `标记不一致时只产生占位条目且不打开容器` —。
- `条目从 now 到次日 04:00 且末条策略 atEnd` —。
- `会话中条目带 session 且姿态按时刻表切换` —。
- `年龄行条目 3 秒后收回` —。
- `ToggleFocusIntent 在无会话时开始、有会话时结束` — 假 FocusSessionService。
- `intent 触发的 reload 不进预算计数` —。
- `五家族快照各一张（浅深）` — 复用 Task 13 渲染。

**变异验证**
1. 让 provider 在标记不一致时仍打开容器 → 第一条红。
2. 把 `until` 改成 `now + 1 h` → 条目范围测试红。

**提交信息**：`feat(widget): 场景组件五家族与 StandBy、timeline 预排、开始/结束按钮与年龄行 intent、Live Activity 视图`

---

## Task 15：App 屏——满屏场景与肢体动画、手势、会话 UI 与自评、设置页、方法页、App Shortcuts

**目标**：打开 app 只有一屏：同一 `SceneParameters` 满屏、`TimelineView(.animation)` 驱动关键帧相位；四种手势；会话结束的成本句与五个表情自评；设置与方法两个静态页；三条 App Shortcut；深链落点。

**Files**
- `App/Screens/SceneScreen.swift`、`SceneScreenModel.swift`（`@Observable @MainActor`）、`AgeLineOverlay.swift`、`SessionEndSheet.swift`、`RatingFaces.swift`、`SettingsScreen.swift`、`MethodsScreen.swift`、`Methods.md`（方法页正文资源）、`Disclaimer.swift`
- `App/Intents/StartReadingFocusIntent.swift`、`StartExerciseFocusIntent.swift`、`EndFocusIntent.swift`、`RateFocusIntent.swift`、`DualVitalsShortcuts.swift`
- `App/DualVitalsApp.swift`（深链、scenePhase → TriggerHub）
- `Sources/AppCore/GestureArbiter.swift`（纯逻辑：单击/双击/取消窗）

**Interfaces**

Consumes：Task 12 `TriggerHub`、`SceneService`、`FocusSessionService`、`ReloadBudget`；Task 13 `SceneView`；Task 9 `SelfRating`、`FocusCost`；Task 1 `ProfileSettings`、`AppEnvironment`；Task 4 `AgeLineFormatter`（只在方法页解释，不重算）；Storage 导入导出（阶段 2 `exportEnvelope`/`importEnvelope`）、`JournalTag` 导入（规格 11.7，阶段 3 只做入口 + 解析，列头按实机第 7 项）。

Produces：
```swift
public enum GestureArbiter {                                   // AppCore
    public enum Action: Equatable { case none, showAgeLine, startReading, cancelStartReading, startExercise, endSession }
    public static func action(tap: TapKind, onFigure: Bool, sessionActive: Bool, pendingStartAt: Date?, now: Date) -> Action   // TapKind: .single / .double；pendingStart 在 1.5 s 内再单击 → cancel
}
@Observable @MainActor final class SceneScreenModel { var parameters: SceneParameters?; var ageLineVisibleUntil: Date?; var endSheet: (state: FocusSessionState, cost: FocusCost)?; func load() async; func handle(_ action: GestureArbiter.Action) async }
struct DualVitalsShortcuts: AppShortcutsProvider { /* 开始读书专注 / 开始运动专注 / 结束专注 */ }
```

**核心规则**
- 场景：`SceneView(parameters:, canvas: .appScreen, animatesLimbs: !reduceMotion)`；相位 = (时间 × 步频倍率 × 基准频率) mod 1，基准 走 1.0 Hz、跑 1.5 Hz、翻书 0.25 Hz、呼吸 0.2 Hz（**裁定**，只影响 app 屏动画）。
- 手势：单击小人 → 年龄行 3 s（`privacySensitive`，设置里可隐藏）；单击场景 → 1.5 s 后开始读书（其间再单击取消，动画为小人走向岩台）；双击 → 运动会话；会话中单击场景 → 结束 → `SessionEndSheet`（成本句 + 五个表情，一次点击即 `rate`，可在设置关闭自评）。
- 打开即 `TriggerHub.appBecameActive()`（触发 2 + 即时活动识别）。
- 底部两个入口："去 WHOOP 看"（`https://app.whoop.com`）、"去健康看"（`x-apple-health://`）。
- 设置页：隐藏年龄行；急性预警交给 WHOOP（开关只存设置，阶段 5 消费）；自评开关；走动节奏表（覆盖 `Rhythm.standard`）；导入 WHOOP 数据导出（`journal_entries.csv` → `JournalTag`）；加密 JSON 导出 / 导入；WHOOP 凭据粘贴（阶段 1 已有 Keychain API）；寿命表地区；VO2 max 校准值；RHR 参照点；跨源不一致与 WHOOP 步数写入提示（`hasWhoopStepWrites`）。
- 方法页：`Methods.md` 渲染；内容清单按规格 10.6：每个系数的文献与 b、s(age)、r 与重叠说明、参照人群、RLE、Spiegelhalter 六条限制通俗版、急性层良性原因、R3 撤销代价、饮酒未记录、精神预报是人群模型经个人睡眠调制、活动识别延迟、换机需手动导入、实验功效预期与三态、夜班用户折返点说明、SRI 由区间近似略高估；免责一句。首启流程是阶段 5。

**测试清单**（AppCore 测试 + xcodebuild UI 无）
- `手势仲裁：单击小人 → 年龄行` —。
- `手势仲裁：单击场景 1.5 s 内再单击 → 取消，超过 → 开始` —。
- `手势仲裁：双击 → 运动；会话中单击 → 结束` —。
- `相位公式随步频倍率变化且 mod 1` —。
- `设置页节奏表覆盖 Rhythm.standard` — `ProfileSettings`/`FocusSettings` 往返。
- `Methods.md 含规格 10.6 的 15 个主题标题` — 字符串检查。
- `journal_entries.csv 解析映射五个问题` — 按实机第 7 项列头，未核实前用社区列头 fixture 并标注。
- `app 屏在 Reduce Motion 下不动画` — model 层标志。

**变异验证**
1. 把取消窗改成 0.5 s → 手势仲裁测试红。
2. 去掉 `mod 1` → 相位测试红。

**提交信息**：`feat(app): 满屏场景与肢体动画、手势、会话结束成本句与自评、设置页、方法页、App Shortcuts`

---

## 收口闸（唯一一次审查，Task 15 之后）

一次跨任务审查，只看接缝，findings 一轮修完：

1. **数据契约链**：`DailySettlement` 28 字段 → `SceneInputsBuilder.facts` → `SceneParameters` → widget 解码：字段一一对上，阶梯 payload 与 SceneSnapshot payload 的 JSON 在 app 与 widget 两进程解码一致（`sortedKeys`）。
2. **确定性跨进程**：同一 `SceneSnapshot` 在 app 与 widget 展开的条目逐位相同（把 widget 的展开代码路径与 AppCore 测试共用）。
3. **V2 → V3 真实迁移**在带阶段 2 数据的库上；schema 标记在 app 首次启动写入、widget 在此之前只显示占位。
4. **reload 预算**：一天的模拟触发序列（结算 2、姿态 30、会话 2、运动 1）总 reload ≤ 30。
5. **并发合并 + 追赶**：前台 + 观察者 + BG 同时触发只拉一次；追赶不超预算。
6. **规格第 10 节数值归属**（本计划的附录清单逐条勾）。
7. **carryover 十条落点**逐条勾。
8. **依赖边界**：`swift package show-dependencies` 与 `Package.swift` 对照四条边界；widget target 的 link 列表。

---

## 附录 A：规格第 10 节数值 → 常量落点

| 规格值 | 落点 |
|---|---|
| 坡角 0/5/11/18° | Task 8 `Scene.slope.degrees` |
| û − u > 0.05；rate₁₂₀ 120 min；步数 5 分钟桶；投影封顶 10,000（≥60 岁 8,000） | Task 8 `projection.*`；Task 12 `Intraday.bucketLength/rateWindow`；Task 5 阶梯 `stepCap` |
| 0–4,000 步线性、0 步 +3.0 岁当量；起点 u≈0.23、6,000 步 u≈0.63 | Task 5 `Scene.zeroStepYears` 与黄金 u |
| 未 SCORED 睡眠项按 6–8.5 h；28 日中位入睡 | Task 5 阶梯 TST nil → 0；Task 12 `minutesUntilHabitualBedtime` |
| 体型五档 κ/σ/ρ/拄杖；κ 占 40°；半衰期 4 周 | Task 8 `body.*`；Task 13 κ 分配 |
| 精神头 ε/仰角/抬脚/步频 | Task 8 `spirit.*` |
| 12 关节；关键帧 8/6/4/2/2；描边 2.5 / 线稿 1.5 pt | Task 13 |
| 年龄行 3 秒；不透明度 1.0/0.7 端点（系数裁定 0.3） | Task 8 `ageLineDuration`、`opacity.*` |
| τ_r 18.2、τ_d 4.2、S₀ 0.09、7 周期、16/8 补齐 | Task 6 |
| A₂₄ 0.18、A₁₂ 0.08、φ₂₄ −2 h、φ₁₂ +9.5 h | Task 6 |
| W₀ 0.30、τ_W 0.5 h、E₀ 0.20、τ_E 60 min | Task 6 |
| θ 0.33、滞回 0.02、晴 90 min、预报窗 3 h | Task 6 |
| 校准 ≥40 条、三网格、每 4 周、一步 | Task 6 `Calibration.*`（例程阶段 4） |
| 活动识别 20/100/650 步、+10/+25/+30 bpm、2/1/2 桶、宽限 5/20 min、断续 3 min×2/20 min、未知 15 min | Task 7 |
| HR_base 14 → 7 天 → RHR+8 | Task 7 `baseline.*` |
| 姿态：静坐 <10 min 站着；歇着 E>0.1 / Recover / 入睡−30 min | Task 7 `posture.*` |
| 召回 ≥90%、误判 ≤1/日 | Task 7（实机目标） |
| 节奏 50/5、40/5、30/10、25/10；3 h / 4 h 兜底；≤8 通知；1.5 s 取消；80 步/分 | Task 9 |
| 成本 ≤5/6–15/>15、>2 bpm/10 min、≤5/6–10/>10 min、覆盖 60%、≤20 字 | Task 9 |
| 自评 1–5；收尾保留 15 min | Task 9、Task 12 |
| 字幕 ≤12 / ≤20 字 | Task 8 `subtitle.*`（渲染截断） |
| reload：≤30/日、姿态/位置 ≥10 min 且 ≤24、结算 1–3 | Task 12 `Reload.*` |
| 20:00 晚间条目 | Task 8 `eveningEntryHour` |
| 色值九个令牌 × 两套；主色 ≤6；对比 3:1 / 4.5:1 | Task 13 |
| widget 内存 <15 MB | Task 14（实机核对） |
| 首次启动五步 | 阶段 5（不在本计划） |

## 附录 B：自审记录（起草后）

1. **签名引用核对**：每个 Produces 类型名在后续 Consumes 出现处逐字比对；发现 `FocusSession` 原想 import `SceneEngine.Posture`，会把 FocusSession 的依赖扩到 SceneEngine 之外的允许集合——改为 `LiveActivityContent.posture: String`（rawValue），并在总览表标明。
2. **SceneEngine 原计划依赖 ModelEngine 取 `UserProfile`**——实际只需 `StatusTier` 与 `MicrolifeLadder`，两者放 VitalsCore 后 SceneEngine 只依赖 VitalsCore，widget 不必链接 ModelEngine。
3. **u 与 k 无关**（k 是分子分母的公因子）：规格 10.1 的"35 岁男 k ≈ 1.07"只是举例；阶梯仍带 k 因为 Task 9/11 复用 `stepMicrolives`。测试"阶梯的 u 与年龄性别无关"钉住这一事实。
4. **规格 10.2 不透明度公式与文字矛盾**（系数 0.2 在半宽 3 岁给 0.8，文字说 0.7）：取文字端点，系数改 0.3，规格由 Task 8 顺手改一行。
5. **规格 10.3 "预报窗 3 h" 在判定表里无独立作用**（"多云 = 其余"已覆盖）：常量保留，用途改为 Live Activity 内容状态里携带未来 3 h 内的转换条目。
6. **规格 6.4 校准中门会让无 iPhone 步态数据的用户永远校准中**：裁定 VO2 max 与步速的门只在 8 周内有过样本时生效。
7. **carryover 第一节十条**：1、2、6、7 → Task 11；3、4 → Task 2；5 → Task 1；8 → Task 12；10 → Task 10；9 → 阶段 4 开推送前（明写）。逐条有落点。
8. **规格第 10 节数值**：按附录 A 逐条落到常量表；首次启动（10.7）属阶段 5，明写。
9. **HR 表 CI 有四处规格未给**（RHR、SRI、步速的汇总 CI、SBP）：作为裁定值列出并要求实现前对照原文核对；HUNT 常模同样标"回忆值，核对后填"。
10. **Task 4 与 Task 5 的落地顺序**：Task 4 消费 `StatusTier`（VitalsCore），故 Task 5 的两个 VitalsCore 文件先于 Task 4 落；正文已标。
