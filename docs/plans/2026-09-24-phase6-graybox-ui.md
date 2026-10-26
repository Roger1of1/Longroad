# 阶段 6：灰盒 UI 实现计划（精简简报格式）

> **2026-09-25 改名 Longroad（裁定 R-P6-33）**：下文写到的 `DualVitals*` target / scheme / 工程 / 包名、`dv-inspect` 等按该裁定的对照表读（`Longroad`、`LongroadWidget`、`LongroadUITests`、`Longroad.xcodeproj`、`LongroadKit`、`lr-inspect`）；反向域名已直接替换，「测试命令」一条已改为新名；其余文字是历史记录，原样保留。

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. 本计划只给签名、规则与测试名，**不给代码**；实现者自己写。每个任务先写测试再写实现（红 → 绿），完成后跑本任务的变异验证再提交。

**Goal:** 把后端（阶段 1–5，已全部完成）已经支撑、但界面还没有或只是中文占位壳的全部用户可见面，做成一个**可上架的灰盒 UI**：英文为主、简体中文第二语言，美区 App Store（$8.99 一次性解锁 + $0 的 14 天试用，指南 3.1.1），VoiceOver / 动态字体 / 减弱动态效果完整，关键流程有 XCUITest。画面仍用现有占位渲染器（`Sources/SceneRendering`，`SceneRendererRegistry`）；最终美术（日式插画、手绘、动态、Rive 类骨骼动画，尚未定）以后只改渲染层，**屏幕一行不改**。

**Architecture:** 新包 `AppPresentation`（`@Observable @MainActor` 视图模型 + 纯函数的呈现判定，不 import SwiftUI / UIKit），经一组**端口协议**读写组合根；`AppEnvironment` 在 app target 里遵守这些端口（每个端口一个扩展文件）。app target 只剩视图、适配器、意图与 DEBUG 工装。视图字串走 String Catalog（语义键，`Shared/Localizable.xcstrings`），后端句子仍是 `VitalsCore.LocalizedCopy`（阶段 5 裁定 R-P5-A2 不变）；根视图注入 `\.locale` 让两套字同一种语言。场景的肢体动画时钟下沉到渲染层（美术接缝）。

**Tech Stack:** Swift 6.2 严格并发，SwiftUI（iOS 26 SDK：Liquid Glass 只用系统件与两处浮动控件），Observation，Swift Testing，XCUITest（新 target），xcodegen，String Catalog。

**基线：** main `92accfa`（16 个测试 target、2,440 个测试，`xcodebuild` 零 warning）。本计划在分支 `ui-plan`；实现按车道各开 worktree（`claude -w <车道名>`）。

**编号：** 本阶段任务从 Task 1 起（新工作流）。若用 Workflow 工具执行：续跑前只能**追加**任务、不能插入（缓存按下标）。

**范围：**

| 委托要写清的 | 落点 |
|---|---|
| 现状清单：后端支撑的每个用户可见面、屏幕有没有、缺口 | 第 0 节（两张表） |
| 信息架构与流程 | 第 3 节；Task 4–12 |
| 视图本地化（目录、`AppLanguage` / `LocalizedCopy` 衔接、完整性测试、宽度与动态字体） | 第 4 节；Task 2、13 |
| 无障碍（场景旁白、动态字体、减弱动态效果、对比度、无数字原则与旁白） | 第 5 节；Task 2、13 |
| 架构规则（全局 CLAUDE.md、Liquid Glass 用多少） | 第 1 节；裁定 R-P6-1、R-P6-5 |
| 测试策略（视图模型单测、XCUITest 关键流程、快照取舍、`DebugLaunchScreen` 扩展） | 第 8 节；Task 3 |
| 可并行的车道、测试清单、三道闸 | 第 9–11 节 |
| 待 Roger 定的开放问题（≤ 5，各带推荐缺省） | 第 13 节 |

**不在本阶段：** 最终美术与 Rive 渲染器（只留接缝）；WHOOP 一键登录的实现（PKCE 或登录中继，等 WHOOP 回信；本阶段只把连接步骤做成可替换）；watchOS；App Store Connect 配置与商品截图（owner）；隐私清单 `PrivacyInfo.xcprivacy` 与出口合规（上架准备另起）；控制中心控件；iPad。

---

## 0. 现状清单

### 0.1 后端已支撑的用户可见面 × 界面现状

「后端入口」都是现有签名（`App/AppEnvironment*.swift` 与 AppCore 公开类型）。「现状」：✓ 有且可用、◐ 有壳（中文占位字 / 逻辑在视图里 / 缺状态）、✗ 没有。

| # | 用户可见面 | 后端入口 | 现状 | 缺口 → 落点 |
|---|---|---|---|---|
| 1 | 满屏场景（坡、位置、天气、小人三轴、线稿态） | `store.latestSceneSnapshot()`、`SceneSnapshotCodec`、`SceneScreenFrame`、`SceneView` | ◐ `App/Screens/SceneScreen.swift` | 中文字、锁定态缺、首跑态缺、动画时钟在屏幕里（美术接缝不干净）→ T9 |
| 2 | 手势：点小人年龄行 3 s、单击开读书（1.5 s 取消窗）、双击运动、会话中单击结束 | `GestureArbiter`、`FocusSessionService.start/end` | ✓ 逻辑在 `SceneScreenModel`（app target，无单测） | 模型迁 `AppPresentation` → T9 |
| 3 | 字幕行与系统状态句（等待 WHOOP 打分 / 需要重连） | 快照 `subtitle`（`SubtitleComposer`） | ✓ | 叠层优先级表化 → T9 |
| 4 | 设置入口提示（连接 WHOOP、重新授权、去健康 app 填生日性别） | `whoopState`、`needsProfile` | ◐ 中文 | → T9 |
| 5 | 首跑状态（回填中、还没有第一张画） | `backfill.progress()`（`BackfillProgress.Phase`） | ✗ | → T9（端口 `ScenePort.backfillPhase()`） |
| 6 | 专注面板（段名、计时形状、结束） | `SessionProgress`、`FocusSessionService` | ◐ `SessionPanel` 中文 | → T10 |
| 7 | 结束弹层（成本句 + 五个自评） | `SessionEndSummary`、`RatingPromptMemory`、`focus.rate` | ◐ 中文、自评词写死 | → T10 |
| 8 | 分段自评（起身时一键） | `experiments.segmentRated(sessionID:readingIndex:rating:at:)` | ✗（承接清单第五节） | app 内、走动通知动作、Live Activity 三处 → T10 |
| 9 | Live Activity / 灵动岛（姿态、进度、收尾成本句与自评） | `LiveActivityContent`、`FocusActivityPresentation`、`RateFocusIntent` | ✓ | 走动段加分段自评按钮 → T10 |
| 10 | 主屏组件 small / medium、锁屏 rect / circular / inline、StandBy | `WidgetCore`（`SceneWidgetLoader` 等） | ✓ | 锁定只显示「Open DualVitals」，没有锁定说法 → T11 |
| 11 | App Shortcuts（开始读书 / 运动、结束） | `DualVitalsShortcuts`、`FocusIntentHandler` | ✓ | 瓷砖色、锁定回话核对 → T11 |
| 12 | 首启引导（WHOOP → 健康 → 档案 → 步数写入 → 通知 → 收尾） | `OnboardingFlow`、`completeOnboarding`、授权入口 | ◐ 中文，无价值说明、无试用步 | → T5 |
| 13 | WHOOP 连接（开发者凭据 + OAuth） | `saveWhoopCredentials`、`connectWhoop`、`refreshWhoopState` | ◐ 逻辑与错误映射在视图里 | 连接方式可替换 → T5；设置页 → T6 |
| 14 | 断开 WHOOP（保留历史 / 删除 WHOOP 数据） | `disconnectWhoop(mode:)` | ◐ 两个按钮散在两节 | 合为一处两选项 → T6 |
| 15 | 健康授权与说明、WHOOP 步数写入提示 | `requestHealthAuthorizationOnce`、`healthAuthorizationRequested`、`hasWhoopStepWrites` | ◐ 中文 | → T5（引导）、T6（设置） |
| 16 | 档案：性别 / 生日（只读）、训练者、地区（寿命表 + 假日）、VO2 校准、睡眠 RHR 参照 | `profileSettings`、`updateProfileSettings`、`applyVO2Calibration`、`healthFacts` | ◐ 中文；地区只说「寿命表」 | → T6 |
| 17 | WHOOP 换设备日期 | `ProfileSettings.whoopHardwareChanges` | ✗（承接清单第三 / 五节） | → T6 |
| 18 | 跨源不一致提示 | `EngineService.latestCrossSourceStatus()` | ✗（规格 12「设置页提示」） | 端口 `SettingsPort.crossSourceStatus()` → T6 |
| 19 | 通知权限（引导第五步 / 设置补做） | `requestNotificationAuthorization`、`notificationPermission`、`NotificationConsent` | ◐ 中文 | → T5、T7 |
| 20 | 通知层开关（急性 / 长期 / 行为） | `NotificationReadiness.load/save` | ✗ 连调试页都没有（承接清单第五节） | → T7（裁定 R-P6-10） |
| 21 | 急性预警交给 WHOOP | `AppPreferences.defersAcuteAlertsToWhoop` | ◐ | 改为「负荷提醒」开关 → T7 |
| 22 | 画面与专注：隐藏年龄行、自评开关、节奏表 | `AppPreferences`、`RhythmOverrides` | ◐ 中文 | → T7 |
| 23 | 个人实验开关 | `AppPreferences.experimentEnabled` | ✗ 没有界面 | → T7 |
| 24 | 加密导出 / 导入备份、导入 WHOOP journal | `exportEncryptedBackup`、`importEncryptedBackup`、`importJournal` | ◐ 中文，错误映射在视图里 | → T8 |
| 25 | 删除全部数据 | `deleteAllData()` | ◐ 中文 | → T8 |
| 26 | 分享诊断（脱敏报告） | `diagnosticsReport()` | ✗（阶段 5 C 线留的按钮） | 预览 + 分享面板 → T8 |
| 27 | 付费墙、开始试用、解锁、恢复购买 | `entitlementProducts`、`purchase`、`restorePurchases` | ✗ | → T4 |
| 28 | 锁定呈现（app 屏） | `AppEnvironment.entitlement`（`EntitlementState`） | ✗ app 屏完全不看权益 | → T4（叠层）、T9（接线） |
| 29 | 试用 / 解锁状态（设置） | 同上 | ✗ | → T4 |
| 30 | 方法页与免责 | `MethodsContent`、`MethodsSection` | ◐ 正文双语、页头中文 | → T12 |
| 31 | 实验三态（规格 9.3，只进方法页） | `experimentAnalysis` 事件（`ExperimentAnalysis`）、`ExperimentLifecycleState` | ✗ 没有读取器 | `ExperimentStatusReader` → T12 |
| 32 | 周报 / 急性通知点开的落点 | `notificationSent` 事件（`NotificationRecord`）、`NotificationCopy.render` | ✗ 点开只进 app | 一次性落点卡片 → T9 |
| 33 | 通知「有用 / 无关」 | `recordNotificationFeedback` | ◐ 动作标题写死中文 | → T9 |
| 34 | 语言说明（跟随系统 / 按 app 设语言） | `AppLanguage.current` | ✗ | → T7 |
| 35 | 隐私政策链接 | — | ✗ | → T7 |
| 36 | 只竖屏与全屏声明（真机构建唯一警告） | `App/Info.plist` | ✗（承接清单第五节） | `UISupportedInterfaceOrientations~ipad`（四个方向，R-P6-26）→ T1 |
| 37 | 调试页（DEBUG） | `debugReport`、`runManualSettlement`、`runManualBackfill` | ✓ | 不动（中文允许，裁定 R-P6-2） |

### 0.2 现有 app 代码：保留 / 重建

| 文件 | 处理 | 理由 |
|---|---|---|
| `App/AppEnvironment.swift` 与 `+Data` / `+DataRights` / `+Diagnostics` / `+Entitlement` | **保留**；T1 加端口一致性扩展（新文件），T3 把 5 个具体类型参数换成协议（行为不变） | 组合根是后端的一部分，已被五个阶段的收口闸审过 |
| `App/Adapters/*` | **保留**；T3 加 `WhoopAuthorizing`、`HealthAuthorizing`；T9 / T10 改 `NotificationResponseAdapter` | 薄适配器 |
| `App/Intents/*`、`Shared/Intents/*`、`Shared/FocusActivityAttributes.swift` | **保留**；T10 加 `RateSegmentIntent`，T11 瓷砖色 | 已双语、有测试 |
| `App/Debug/*` | **保留**；T3 扩 `DebugLaunchScreen`、加 `App/Debug/UITest/` | 调试页中文允许 |
| `App/DualVitalsApp.swift` | **瘦身**（T1）：路由移到 `App/Root/AppRootView.swift` | |
| `App/AppLanguage.swift` | **保留**；根视图用 `AppLanguage.current.displayLocale(region:)`（T1 在 VitalsCore 加） | |
| `App/Screens/SceneScreen.swift`、`SceneScreenModel.swift` | **重建**（T9）：模型迁 `AppPresentation`，删 app target 里的同名类型 | 逻辑无单测、中文、缺锁定与首跑态、动画时钟 |
| `App/Screens/AgeLineOverlay.swift`、`FigureHitArea.swift` | **保留结构**，字换键（T9） | 年龄行字来自快照、读法来自 `AgeLineSpeech`；点击区经 `sceneFigureOverlay` 是对的接缝 |
| `App/Screens/BottomLinks.swift` | 字换键（T9） | |
| `App/Screens/SessionPanel.swift`、`SessionEndSheet.swift`、`RatingFaces.swift` | **重建**并迁 `App/Focus/`（T10） | 自评词与符号写死中文，应取 `SceneVocabulary` / `SceneSymbols` |
| `App/Onboarding/*` | **重建**（T5） | 缺价值说明与试用步；中文 |
| `App/Settings/SettingsScreen.swift` | **重建**（T6） | 新的信息架构（第 3.4 节） |
| `App/Settings/WhoopConnectionSection.swift`、`HealthSection.swift`、`ProfileSection.swift` | **重建**（T5 连接视图、T6 设置页）后删除 | 错误映射与校验在视图里 |
| `App/Settings/SceneFocusSection.swift`、`NotificationSection.swift`、`RhythmSettingsScreen.swift` | **重建**（T7） | |
| `App/Settings/DataSection.swift`、`DataRightsSection.swift` | **重建**（T8）后删除 | |
| `App/Settings/PassphraseSheet.swift`、`PassphraseRequest.swift`、`FileImportKind.swift` | **保留逻辑**，字换键（T8） | |
| `App/Settings/MethodsScreen.swift`、`Disclaimer.swift` | 迁 `App/Methods/` 并重建页头（T12） | 正文已双语 |
| `Widget/*` | **保留**；T10 改 Live Activity 两个视图，T11 改锁定与语言环境 | 已双语、有 WidgetCore 测试 |

---

## 1. Global Constraints

阶段 3 计划与阶段 4b 计划的 Global Constraints（依赖边界、确定性、常量集中、公开类型、禁用 API、一个文件一个类型、测试命令、浮点断言）全部沿用。本计划新增与加强：

- **依赖边界**：`AppPresentation` → {Foundation, Observation, AppCore, Ingestion, Storage, SceneEngine, FocusSession, Experiment, VitalsCore}；**不** import SwiftUI、UIKit、HealthKit、StoreKit、ActivityKit、WidgetKit、UserNotifications。widget target **不**链接 `AppPresentation`。`SceneRendering` 依赖不变（SwiftUI、SceneEngine、VitalsCore）。
- **视图只做排版**：app target 里除 `AppEnvironment` 与 `App/Debug/UITest/` 外不再有 `@Observable` 类型；判定（叠层优先级、错误映射、校验、按钮可用性、结果文案的选择）一律在 `AppPresentation`（有单测）或 AppCore（纯函数）。视图不直接调 `AppEnvironment` 的会改状态的方法，都经模型。
- **所有权与传递**（全局 CLAUDE.md）：根视图 `@State` 持有 `AppEnvironment`，`.environment(environment)` 向下传；屏幕以 `@Environment(AppEnvironment.self)` 取端口；每个屏幕的模型由**呈现它的视图**构造、屏幕用 `@State(initialValue:)` 持有。子视图需要改模型时用 `@Bindable`。禁用 `@Published` / `@StateObject` / `@ObservedObject` / `@EnvironmentObject`。
- **SwiftUI 写法**（全局 CLAUDE.md）：数字 `Text(n, format: .number.precision(...))`、日期 `Text(date, format: ...)`，不用 `String(format:)`；`.bold()` 不用 `.fontWeight(.bold)`；`.scrollIndicators(.hidden)`；形状用 `.circle` / `.capsule` / `.rect(cornerRadius:)`；`ForEach(x.enumerated(), id: \.offset)` 不转 `Array`；`Task.sleep(for:)`；`Logger` 不用 `print`；禁 `try!`、强制解包、`DispatchQueue`。
- **iOS 26 SDK**：部署目标 iOS 26.0（`Package.swift` `.iOS(.v26)` 过渡值不变），不写 `#available`。系统件（`NavigationStack` 工具栏、`sheet`、`Form`、`confirmationDialog`）自带 Liquid Glass；自定义玻璃只在两处（裁定 R-P6-5；**作废（D-UI-9，2026-10-09）**，见 R-P6-5）。底部固定操作栏用 `safeAreaBar(edge: .bottom)`（以 Xcode 26.3 SDK 头文件为准，没有则退回 `safeAreaInset` + `.bar` 背景，记进实现注）。
- **无数字原则**（规格 10.6；**修订（D-UI-8，2026-10-09）**：画与组件照旧；app 屏画面之外的读数区与详情页出数字，键前缀 `home.` `detail.`，数字只经占位符）：场景屏、组件、Live Activity 上不出现度量数字；例外只有点小人的年龄行、会话结束的成本句；动作参数（字幕里的「25 min」「11 PM」）与价格不是度量。设置页、付费墙、方法页可以有数字（节奏分钟、价格、试用天数、换设备日期、实验 n/60）。
- **文案标准**：阶段 5 的英文标准（美式、平静、第二人称、无感叹号、无 emoji、FDA 一般健康口径，三张禁用表见规格 8.6）同样约束视图字；大小写按 HIG：标题、按钮、分节头 Title Case，正文、脚注、说明 sentence case（**作废（D-UI-10 第 18 条，2026-10-10）**：英文一律 sentence case，只有句首与专有名词大写，整个目录一次改完；App Intents 的英文句子键与 Siri 短语照旧）。所有视图文案是**灰盒占位**，定稿只改目录里的值（语义键不变，裁定 R-P6-2）。
- **工程**：`.pbxproj` 永不手改；只改 `project.yml` 后跑 `tools/generate-project.sh`。本阶段只有 T1、T3 改 `project.yml` 与 `Package.swift`。
- **测试命令**：包 `swift test --no-parallel`（含新 `AppPresentationTests`）；app 与 widget `xcodebuild build -project Longroad.xcodeproj -scheme Longroad -destination 'generic/platform=iOS Simulator'` 零 `warning:`；UI 测试 `xcodebuild test -project Longroad.xcodeproj -scheme Longroad -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LongroadUITests`（R-P6-33 改名后的名字）。每个任务提交前三者都跑（UI 测试只跑本任务新增的类 + 冒烟）。
- **审查节奏**：地基闸（T3 后）+ 风险名单（T3、T4、T8、T9、T10 各审一次）+ 收口闸（T14 后），见第 11 节。findings 一轮修完。

## 2. 命名与版本

| 项 | 值 |
|---|---|
| 新包 / product | `AppPresentation`（`AppPresentation.version = "1.0.0"`）；测试 target `AppPresentationTests`（第 17 个） |
| 新 Xcode target | `DualVitalsUITests`（`bundle.ui-testing`，bundle id `com.longroad.app.uitests`，源码目录 `UITests/`） |
| `SceneRendering.version` | `"3.0.0"` → `"3.1.0"`（T2 旁白加位置与精神头；T9 动画时钟下沉） |
| `SceneEngine` / `AgeEngine` / `ModelEngine` / `ActionEngine` / `FocusSession` / `Experiment` / Storage schema | **不变**（本阶段不改任何数值与落库形状） |
| 新 App Group 键 / 新事件种类 | **无** |
| 新通知类别 | `notification.walk`（动作 `notification.walk.rate.1` … `.5`）；原 `notification.feedback` 不变 |
| 新 intent | `RateSegmentIntent`（`Shared/Intents/`，`isDiscoverable = false`） |
| 新 Info.plist 键 | `UISupportedInterfaceOrientations~ipad` = 四个方向（app；iPhone 只竖屏已声明；原写 `UIRequiresFullScreen`，iOS 26 SDK 已弃用，R-P6-26） |
| 新启动参数（DEBUG） | `-DVUITest <场景>`、`-DVWhoopConnect oneTap`；`-DVScreen` 增值（见 T3） |
| 视图字串键前缀（按车道分区） | `common.` `root.`（地基）、`onboarding.` `paywall.` `locked.`（A）、`settings.`（B）、`scene.` `focus.` `landing.`（C）、`widget.`（D）、`methods.`（E）；Field Notebook 加读数区与详情页 `home.` `detail.`（D-UI-10 第 18 条） |

---

## 3. 信息架构与流程

### 3.1 根路由

```
启动 ──► launching ──(组合根建好)──► onboardingCompleted ? main : onboarding
              └──(App Group 缺失)──► startupFailed（一句话 + 诊断信息，不崩）
main ──(删除全部数据后 onboardingCompleted = false)──► onboarding（同一进程，R-P5-B11）
```

`RootRoute` 是纯函数（T1）。`DebugLaunchScreen` 直达各屏在 DEBUG 里覆盖它（T3）。

### 3.2 首启引导（T5；裁定 R-P6-20，开放问题 Q1）

| # | 步骤（`OnboardingStep`） | 内容 | 主按钮 / 次按钮 |
|---|---|---|---|
| 1 | `tour`（新） | 三页价值说明，每页一张**示例**场景（`SceneSamples` + `SceneView`，角标「Example」）：坡度 = 今天的阻力；天气 = 接下来 1–3 小时；点一下开始专注、起身走走（**修订（A1、D-UI-10 第 17 条，2026-10-09）**：「Start focus, then take a walk」，按「Start focus」开始，不点画面；天空一页说「next few hours」）。第三页说明「走动段长短会有变化，app 借此学出什么适合你，可在设置关掉」（R-P6-21） | Continue |
| 2 | `whoop` | 连接步骤按 `WhoopConnectMethod` 分两种画法（R-P6-7）：`developerCredentials` = Client ID / Secret 表单 + 回调地址脚注（可复制）+ Connect；`oneTap` = 一个「Sign in with WHOOP」。只有这一步随连接方式变 | Connect / Not Now（已连接则 Continue） |
| 3 | `health` | 读取理由（用平常话列出读取的类型；「数据只在这台 iPhone 上计算」）→ 系统授权页；HealthKit 不告诉读权限是否被拒，只显示「已请求」 | Allow Access / Not Now |
| 4 | `profile` | 性别、出生年份（读自健康 app，只读；没填给「在健康 app 填写」链接）；地区（寿命表 + 公共假日，缺省跟随设备地区并写明解析结果，可改，R-P6-16）；VO2 校准不放引导（放设置） | Continue |
| 5 | `whoopWrites` | 只在检测到 WHOOP 往健康写步数时出现（现有逻辑） | Continue |
| 6 | `notifications` | 三类：负荷提醒（随时、少见）、每周日晚一条小结、专注时的起身提醒（时间敏感） | Allow / Not Now |
| 7 | `trial`（新） | 已放行（试用中 / 已解锁）时跳过；否则是付费墙的引导版：14 天免费、到期停什么、之后一次性 `displayPrice`、不自动扣费；恢复购买 | Start Free Trial（试用用过则 Unlock）/ Not Now |
| 8 | `finale` | 冷启动时间线（定性：「前几周小人是线稿」「约一个月后坡度按你自己的常态画」……）+ 免责 | Get Started |

「Not Now」之后都能在设置里补做；选了 Not Now 试用的人进 main 看到锁定叠层（R-P5-B3：锁定不挡授权与连接）。

### 3.3 主场景屏（T9）与专注（T10）

屏上元素：满屏场景；左上设置按钮（右上是天气的固定位置）；底部一行（叠层行）；会话面板；底部两个入口（Open WHOOP / Open Health）。**叠层行**的优先级（`SceneChrome.resolve`，纯函数，裁定 R-P6-22）：

| 优先级 | 状态 | 屏上 |
|---|---|---|
| 0 | 权益未判定（`entitlement == nil`，本进程 ≤ 5 s） | 按 App Group 的访问缓存预判（`EntitlementAccessCache.load(from:)?.state(at:)`）：缓存说锁定或没有缓存 → 画 `SceneScreenFrame.noData`，否则画最近的快照；**不显示任何提示**，点按不开会话 |
| 1 | 锁定（`trialAvailable` / `trialExpired` / `revoked`） | 场景画 `SceneScreenFrame.noData`（绝不画上次的场景）+ `LockedOverlay`（原因相关标题、主按钮、恢复购买、What's Included、Settings）；**独占**，以下全不显示；单击场景 → 付费墙 |
| 2 | 待开始读书（1.5 s 取消窗） | 「Tap again to cancel」（**作废（D-UI-10 第 2 条）**：按「Start focus」即开始，这一档删了） |
| 3 | 临时提示（3 s；开始 / 结束失败、自评没记上） | 一句 |
| 4 | 需要本人处理：需要重连 WHOOP > 连接 WHOOP > 去健康 app 填生日性别 | 一个胶囊按钮 → 设置对应页 |
| 4½ | 试用最后 24 小时（Q5 推荐缺省 (b)；Q5 取 (a) 时删掉这一档） | 一句「Your free trial ends within a day」，点按开付费墙 |
| 5 | 首跑：回填进行中 → 「Getting your history from WHOOP」；没有快照且回填完成 → 「Your first hillside arrives after tomorrow morning's score」 | 一句（无数字、无进度；**修订（A11）**：回填中另加一条随回填填满的细横线，见 R-P6-24） |
| 6 | 快照字幕行（动作或系统状态句） | 一句（`privacySensitive`） |
| 7 | 空 | — |

另有**落点卡片**（R-P6-12）：点开急性或周报通知进 app 时，场景上浮一张卡：通知的原标题与正文（`NotificationCopy.render` 同一渲染）+ Useful / Not Relevant（记反馈后收起）+ 关闭（不记反馈）。不存、不成列表（规格 7.4「变化收件箱没有界面」）。锁定时不显示。

**会话**：读书 = 单击场景（1.5 s 取消窗）、快捷指令、组件按钮；运动 = 双击、快捷指令、组件按钮（识别为运动时）。读书由本人点「End」或单击场景结束；运动自动收尾（现有 10.4 判定）。面板：段名 + 计时形状（无数字）+ End；**走动段**另显示分段自评条（五个小人，一次点击即收起，R-P6-11）。结束弹层：成本句 + 五个自评小人（设置里关掉自评则只有「OK」）。

### 3.4 设置（T4、T6–T8；从场景左上进入，`NavigationStack` 分页）

```
Settings
├─ DualVitals Unlock（T4）：试用中「Free trial · ends Oct 8」/ 已解锁 / 锁定 → Unlock、Restore Purchases
├─ Connections
│   ├─ [跨源不一致提示]（仅在 isInconsistent 时，R-P6-14）
│   ├─ WHOOP ▸ 状态、重连（内嵌 WhoopConnectView）、Disconnect… → 两个选项：保留历史 / 同时删除 WHOOP 数据
│   └─ Apple Health：请求状态、在健康 app 检查、WHOOP 步数写入提示
├─ You ▸ 性别 / 出生年份（只读）、经期建模说明、规律训练、地区（寿命表与公共假日）、VO2 max 校准、睡眠 RHR 参照点、
│         WHOOP Device Changes ▸ 列表（按日期选，存当地 12:00，可删；脚注写更换后的影响，R-P6-15）
├─ Scene & Focus：隐藏年龄行、专注结束时自评、个人实验（`experimentEnabled`）、走动节奏表 ▸
├─ Notifications：系统权限（请求 / 去系统设置）、Strain Alerts（= !defersAcuteAlertsToWhoop）、Alert Layers (Advanced) ▸ 三层 readiness（R-P6-10）
├─ Data ▸ Export Encrypted Backup、Import Backup、Import WHOOP Journal、Share Diagnostics（先预览再分享）、Delete All Data
└─ About：Methods & Disclaimer ▸、Language（当前语言；「在系统设置里为本 app 改语言」）、Privacy Policy、版本号
```

锁定时整个设置照常可用（数据导出、导入、删除、诊断、方法页；R-P6-9）。

### 3.5 付费墙与锁定（T4；裁定 R-P6-8，指南 3.1.1）

开始试用**之前**必须看得到：试用时长（14 天）、到期后哪些功能停（WHOOP 同步、每日分析、画面与组件更新、提醒、新的专注会话；本机数据保留、可导出可删除）、之后要付的一次性价格（`EntitlementProductInfo.displayPrice`，**拿不到价格就不让买**）、「不需要付款信息、不会自动扣费」。恢复购买在付费墙、锁定叠层、设置三处。不用 StoreKit 的 `ProductView` / `StoreView`（它们绕过 `EntitlementService` 的验证与 `finish` 路径）。

### 3.6 组件、Live Activity、快捷指令（T10、T11）

家族不变（规格 10.6 表）。锁定：线稿 + 「Unlock in DualVitals」（新占位原因 `.locked`），没有专注按钮、不能点小人，点任何地方进 app（落锁定叠层）。Live Activity 走动段加五个分段自评按钮（`RateSegmentIntent`）。快捷指令三条不变，锁定时开始类回话「Open DualVitals to continue」（现有 `FocusIntentError.appUnavailable`）。

---

## 4. 视图本地化

- **两套字，一种语言**：后端句子（动作、通知、会话句、方法页正文、场景词汇、组件句）仍是 `LocalizedCopy`，由服务按 `AppLanguage.current` 渲染（R-P5-A2、A3 不变）；视图自己的字（按钮、标题、说明、提示）走 String Catalog。两者的语言都来自 `Bundle.main.preferredLocalizations`（`AppLanguage` 的定义）。SwiftUI 的 `Text` 按**环境 `\.locale`** 查表，设备首选语言不在 [en, zh-Hans] 里时它可能与 `AppLanguage` 分岔——所以 app 与 widget 的根视图都注入 `.environment(\.locale, AppLanguage.current.displayLocale(region: Locale.current.region))`（widget 用 `WidgetLanguage.current`；语言取 `CopyLanguage`、地区取设备地区，日期与数字格式仍随地区；裁定 R-P6-3）。
- **一张表**：一个 target 只能有一张 `Localizable` 表，而 `Shared/Localizable.xcstrings` 已编进 app 与 widget（App Intents 标题要在两边）；视图字也放它（widget 多带几十 KB 字串，远低于 30 MB 上限）。不另开表名（`Button` / `Toggle` / `Section` 等初始化器不收 `tableName`）。
- **语义键**（裁定 R-P6-2）：视图字一律用语义键（`settings.whoop.disconnect.title`），en 在目录里**显式给值**（不许拿键当英文）。理由：文案是占位、定稿会改英文，键不变中文翻译就不丢；前缀让「哪些字不许带数字」可以按区域检查；命令行构建不会像 IDE 那样自动抽字，语义键加扫描测试比依赖抽取可靠。App Intents 的英文句子键（阶段 5）不动。
- **`AppPresentation` 不出字**：模型只给语义枚举（如 `PaywallFailure.storeUnavailable`），视图 `switch` 成键；后端句子由模型按注入的 `CopyLanguage` 转成字符串（与服务同一做法）。
- **工具**（T2）：`tools/strings.py`（纯 stdlib）子命令 `add`（键、en、zh-Hans、注释，状态直接 translated）、`remove`、`format`（Xcode 的写法：两格缩进、`" : "`、键排序、末尾换行，幂等）、`check`（与测试同规则的快速版）、`merge`（git 合并驱动：两边键取并集，同键不同值以 ours 为准并在 stderr 报出）、`selftest`。`.gitattributes`：`*.xcstrings merge=xcstrings`；README 写一次性配置 `git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"`（worktree 共用仓库配置）。车道只经工具改目录。
- **完整性测试**（扩阶段 5 的 `XcodeCatalogTests`，T2 新增 `UIStringCatalogTests`，都在 `VitalsCoreTests`，按 `#filePath` 读仓库文件）：
  1. 语义键两种语言 translated、非空、en 显式；占位符（`%@`、`%lld`、`%1$@`…）两种语言多重集合相同。
  2. 目录里每个语义键都在 `App/`、`Shared/`、`Widget/`、`Sources/AppPresentation/` 的源码里以字面量出现（没有死键）；`localizableKeysExistInCode` 对含格式说明符的句子键按「`%…` ↔ `\(…)`」匹配。
  3. 扫描源码里本地化初始化器的字面量（`Text("…")`、`Button("…"`、`Label("…"`、`Toggle("…"`、`Section("…"`、`LabeledContent("…"`、`NavigationLink("…"`、`Link("…"`、`TextField("…"`、`SecureField("…"`、`Picker("…"`、`Stepper("…"`、`ShareLink("…"`、`ProgressView("…"`、`.navigationTitle("…")`、`.accessibilityLabel("…")`、`.accessibilityHint("…")`、`.accessibilityAction(named: "…")`、`.confirmationDialog("…"`、`.alert("…"`、`LocalizedStringKey("…")`、`LocalizedStringResource("…")`、`String(localized: "…")`）：必须是语义键且在目录里。`Text(verbatim:)` 与变量不查。已知盲区（动态拼的键）写在测试注释里。
  4. `App/`、`Widget/`、`Sources/AppPresentation/` 的字符串字面量不含中日韩字符（注释、`#Preview` 块、`App/Debug/` 除外）。**棘轮**：尚未重建的旧文件列在 `tools/ui-strings-legacy.txt`（放 tools 而不是测试目录：SwiftPM 对测试目录里未声明的文件报 warning），每个车道重建一个文件就删一行，收口闸要求清单为空。
  5. 视图值过禁用表：wellness 全部；tone、statistics 除 `methods.*` 以外全部（`CopyRules.forbiddenHits`）；全部值无 `!`、无 emoji。
  6. `scene.*`、`focus.*`、`landing.*`、`widget.*`、`onboarding.tour.*` 的值除占位符外无数字（`CopyRules.containsDigitsOutsidePlaceholders` 的格式说明符版）。
- **宽度与动态字体**：不给文字容器定宽定高；按钮 `frame(maxWidth: .infinity)` 且允许两行；场景屏的叠层行与面板上限 `.dynamicTypeSize(...DynamicTypeSize.accessibility2)`（不让字盖掉整幅画），字幕两行、`minimumScaleFactor(0.85)`（**作废（D-UI-10 第 21 条，2026-10-10）**：Field Notebook 的首页把画贴在页首、读数在下面，读数条目与今天一行一律可折行、不封顶、不缩字；`DynamicTypeSourceGuardTests` 的豁免只剩组件与 Live Activity）；表单、引导、付费墙、方法页不设上限（滚动 + 底部操作栏常驻）。英文字幕长度沿用 R-P5-A1（≤ 22 / 36）。截图巡览（T13）跑 en、zh-Hans、双倍长度伪语言（`-NSDoubleLocalizedStrings YES`）× 默认与 AX3 字号。

## 5. 无障碍

- **场景旁白**：`SceneView` 已按 `SceneVocabulary.accessibilityLabel` 读坡度、天气、姿态、投影、线稿态；T2 补**位置三档**（刚出发 / 走到半路 / 快到坡顶）与**精神头四档**词，让读屏用户得到与看图同样的信息（不多不少）。体型不读（它是年龄差的画法，年龄只在「Show Age」动作里给；**修订（D-UI-10 第 4 条）**：年龄只在首页身体年龄条目与详情页里给）。场景是一个读屏元素，动作：Start Reading Focus、Start Exercise Focus、End Focus、Show Age（现有，字换键）。
- **无数字原则与旁白**（裁定 R-P6-4；**修订**见第 6 节 R-P6-4）：旁白与画面同一条规则——不读度量数字；两处例外同画面（Show Age 动作的年龄行公告 `AgeLineSpeech`、结束弹层的成本句）。计时进度的 `accessibilityValue` 改为三档定性词（`ProgressBucket`：刚开始 / 过半 / 快结束），覆盖 `ProgressView(timerInterval:)` 自带的百分比读法。
- **动态字体**：见第 4 节；SF Symbols 随字号缩放；点击区 ≥ 44 pt。
- **减弱动态效果**：`SceneRenderContext.resolved(reduceMotion:)` 已关肢体动画与连续位移；T9 之后由渲染器自己遵守；页面转场与卡片出现用 `.animation(reduceMotion ? nil : …)`。
- **对比度与透明度**：控件强调色 = `SceneTint`（墨线，对纸色 ≥ 4.5:1，已有测试）；玻璃在「降低透明度」下由系统退回不透明；信息不靠颜色（规格 10.6）。（**修订（D-UI-9、D-UI-10 第 20 条，2026-10-10）**：app 的强调色是钢笔蓝 `NotebookColor.pen`，墨与钢笔蓝在浅、深两种纸上 ≥ 4.5:1，「增强对比度」抬最淡的一档墨（`NotebookColorTests`）；`SceneTint` 只留给组件；玻璃一句作废。审计另加深色的首页、坡度详情页、打卡、结束弹层与删除确认。）
- **审计**：T13 的 `XCUIApplication.performAccessibilityAudit()` 覆盖场景屏、引导每一步、付费墙、设置根、方法页；排除项只有场景画布的对比度（美术层，占位图的色值不代表成品），写在测试里。

---

## 6. 设计裁定总表（地基闸请 Roger 过目 R-P6-2、R-P6-10、R-P6-12、R-P6-20、R-P6-21）

| # | 问题 | 裁定 | 理由 / 翻转成本 |
|---|---|---|---|
| R-P6-1 | 视图模型放哪 | 新包 `AppPresentation`（Observation，不 import SwiftUI / UIKit），经端口协议读写组合根；`AppEnvironment` 在 `App/Ports/` 里逐个遵守 | app target 的代码 `swift test` 测不到，现有 `SceneScreenModel` 就没有单测；放进 AppCore 会把服务层与呈现层混在一个 180 个文件的包里。翻转：模型文件整体搬家 |
| R-P6-2 | 视图字串的键 | 语义键 + 显式 en，统一在 `Shared/Localizable.xcstrings`；后端句子不进目录；调试页（`App/Debug/`）中文允许 | 见第 4 节。翻转：`strings.py` 可批量把语义键改回英文句子键 |
| R-P6-3 | 视图字与后端句的语言一致 | 根视图注入 `\.locale = CopyLanguage.displayLocale(region:)`（app 与 widget） | SwiftUI 按环境 locale 查表，`LocalizedCopy` 按 `AppLanguage`；设备首选语言不在支持集合里时两者可能分岔 |
| R-P6-4 | 旁白能不能读数字 | 不能读度量；例外与画面相同；进度读三档定性词 | 读屏用户应得到与看图同样的信息；多给数字就是另一个产品。**修订（D-UI-8、D-UI-10 第 2、4 条，2026-10-09）**：画的旁白仍不读度量数字（`SceneVocabulary` 不变）；读数区与详情页看得见的数照读；首页身体年龄条目遮住时只读「为隐私遮住了」与动作「显示身体年龄」，不读数；「Show Age」动作与 `AgeLineSpeech` 随点小人一起取消（第 6 步删掉）；三档进度词现在也印在屏上 |
| R-P6-5 | Liquid Glass 用多少 | 系统件自带的全收；自定义只两处：场景上的设置按钮与会话面板（`glassEffect`，同一 `GlassEffectContainer`）；主操作按钮 `.buttonStyle(.glassProminent)`、次要 `.glass`；不做着色玻璃、不做形变动画、组件不用 | 灰盒只验证结构；玻璃叠在未定稿的画上，多了会与美术打架。翻转：`App/Chrome/` 一处。**作废（D-UI-9，2026-10-09）**：外框按 Field Notebook，按钮与浮动控件用 `App/Notebook/` 的墨色组件（主按钮实心墨、深色「Start focus」描边）；系统弹层（sheet、confirmationDialog、系统分享）照常带系统材质；`App/Chrome/` 只剩 `AccessibilityID.swift`（第 6 步，2026-10-15） |
| R-P6-6 | 美术接缝 | 肢体动画时钟下沉到渲染层：屏幕只按 `SceneSchedule`（快照的转换时刻 ∪ 每分钟）取语义参数（`keyframePhase` 恒 0），`context.animatesLimbs` 为真时由渲染器自己驱动相位与走动段位移（占位渲染器用 `TimelineView(.animation)` + `LimbClock`）。换渲染器只改 `SceneRendererRegistry` | Rive 类渲染器自带动画时钟与状态机，屏幕每秒 30 帧重算参数会与它冲突；现在屏幕里的 `TimelineView(.animation)` 与 `KeyframeClock` 在美术接入时必改屏幕 |
| R-P6-7 | WHOOP 连接步骤可替换 | `WhoopConnectMethod`（`developerCredentials` / `oneTap`），常量 `AppCoreConstants.Whoop.connectMethod`（现为前者）；`WhoopConnectView` 按它分支，引导与设置都嵌同一个视图；DEBUG `-DVWhoopConnect oneTap` 预览将来的画法 | WHOOP 回信前不知道是 PKCE 还是登录中继，但两者对用户都是「一个按钮」 |
| R-P6-8 | 付费墙合规 | 见 3.5 节；价格只来自 App Store；试用按钮只在 `trialAvailable` 出现；恢复购买三处；自建付费墙不用 StoreKit 视图 | 指南 3.1.1 对 0 元非消耗型试用的三项披露；单一购买路径 |
| R-P6-9 | 锁定时哪些还能用 | 设置全部（含导出、导入、删除、诊断、方法页）照常；新专注会话不能开（场景单击 → 付费墙；组件与快捷指令已由 R-P5-B6 挡）；进行中的会话可结束、自评 | 隐私政策承诺导出与删除只凭本人操作、任何时候可做。**修订（D-UI-10 第 6、11 条，A6）**：锁定时首页没有 Start focus，整幅画与锁定卡上的解锁都先开付费墙；进行中的会话照常显示会话记录与「End focus」；其余不变 |
| R-P6-10 | 通知层开关放哪 | 用户开关「Strain Alerts」= `!defersAcuteAlertsToWhoop`（偏好，删除 WHOOP 数据时保留）；三层 readiness 放「Alert Layers (Advanced)」，**Release 也有**，脚注说明它按 WHOOP 数据校准、删除 WHOOP 数据时复位 | 承接清单说在调试页关，但 TestFlight 是 Release 构建、没有调试页；readiness 在 `whoopDerivedDefaultsKeys` 里（R-P5-B10），作为普通偏好会在断开删除后意外复位，所以不当普通偏好。翻转：把 readiness 移出派生键表并合并两个开关 |
| R-P6-11 | 分段自评入口 | 三处：app 内走动段的自评条、走动提醒通知的五个动作（新类别 `notification.walk`）、Live Activity 走动段的五个按钮（`RateSegmentIntent`）；首击为准（`segmentRated` 已保证）。读段号：通知由 id（`focus.walk.<会话>.<k>`，走动段 k 紧跟读段 k）解析；Live Activity 由（会话号、读段终点）经 `SegmentRatingTarget` 解析——不改 `LiveActivityContent`（它是 ActivityKit 的内容状态） | 承接清单：自评只来自最后一段时有选择偏倚；每段都能评才消除。**修订（A3、D-UI-10 第 16 条）**：app 内是首页会话记录里走动段的五个评分小人，Live Activity 走动段同样是五个评分小人（`RatingFigureStrip`） |
| R-P6-12 | 周报 / 急性通知的落点 | 一次性落点卡片（原文 + 有用 / 无关 + 关闭），不存、不成列表 | 规格 7.4「点开落到 app 屏而不是任何列表」；很多人不长按通知，卡片给 PPV 反馈第二条路 |
| R-P6-13 | 实验三态显示 | 只在方法页（规格 9.3）；显示「还在观察 (n/60)」的 n；不显示数值区间；定案显示赢家与日期；一年回表如实说 | 规格 9.3 |
| R-P6-14 | 跨源不一致 | 只在设置页 Connections 顶部，定性说法（两表的静息心率差离开常态两周、依赖它的提醒暂停、检查佩戴） | 规格 12「设置页提示」；画面不做任何预警（7.4） |
| R-P6-15 | 换设备日期 | 日期选择器（不晚于今天）存当地当天 12:00（`HardwareChangeDay`）；同一当地日不重复；可删；改完 `updateProfileSettings`（重建引擎，下次运行全量重放） | 承接清单第三节的夜锚点约定 |
| R-P6-16 | 地区 | 一个选择器写 `lifeTableRegion`，标注「寿命表与公共假日」；缺省跟随设备地区并显示解析结果 | 两者同一条解析链（`HolidayRegion.resolve` = `LifeTableRegion.resolve`） |
| R-P6-17 | UI 测试的依赖 | DEBUG 专用组合 `AppEnvironment.uiTest(_:)`：临时库目录、易失的 defaults 域、内存凭据、脚本化购买、桩 WHOOP / HealthKit / 通知授权、无 Live Activity 与组件 reload；不碰 App Group 真数据与真钥匙串；Release 编译不进 | 系统授权页与 App Store 确认页在 XCUITest 里不稳定；真流程进实机清单 |
| R-P6-18 | 快照测试 | 不做像素黄金图；XCUITest 截图巡览作闸口人工过目材料 + 无障碍审计；渲染包保留现有逻辑测试 | 美术未定，黄金图只会空转；不引第三方库 |
| R-P6-19 | 目录的并行合并 | `tools/strings.py` + `.gitattributes` 合并驱动；键按车道前缀分区 | 五条车道同时改一个 JSON |
| R-P6-20 | 引导顺序 | 第 3.2 节八步：价值说明在最前，试用在连接之后、收尾之前（Q1） | R-P5-B3 写的是「开始试用放在引导最前面」；这里只改位置不改裁定（`.trialAvailable` 仍锁、试用仍要显式开始）。连不上 WHOOP 的人（沙盒 10 人上限、审批未下）不该先烧掉 14 天 |
| R-P6-21 | 个人实验与指南 5.1.3(iii) | 不按「人类受试者研究」处理：数据不离开手机、开发者收不到任何东西，是本人的 n = 1 自我实验工具。透明度：价值说明第三页一句、方法页一节（已有）、设置里开关 + 脚注。不加知情同意页 | 规格 9.5 要求分发时评估；若审核提出，翻转成本是引导里加一页同意 |
| R-P6-22 | 场景屏叠层 | 第 3.3 节表，纯函数 `SceneChrome.resolve`；锁定独占 | 叠层互相遮挡是静默失败，只有表驱动测试看得见。**修订（D-UI-10 第 1、2、6、11 条，2026-10-09）**：第 1 档锁定画线稿 + 锁定卡（整幅画与卡上的解锁开付费墙，不再是「单击场景」）；第 2 档「待开始读书」随 1.5 秒取消窗删掉；第 5 档回填中加一条随回填进度填满的细横线（不出数字）；这一行就是首页的「今天一行」。纯函数的顺序与测试照旧 |
| R-P6-23 | 权益未判定 | `entitlement == nil`（本进程冷启动 ≤ `firstLoadTimeout` 5 s）时不提示、不开会话；画面按访问缓存预判：缓存锁定或没有缓存 → 线稿，否则最近快照 | 不在判定出来之前闪一下锁定叠层，也不在锁定判定之前放出会话或上次的画（R-P5-B6「绝不显示上次的场景」） |
| R-P6-24 | 首跑状态 | 两句定性（回填中 / 等明早第一张），不给进度与数字 | 无数字原则；回填只要几分钟，没必要进度条。**作废（D-UI-10 第 11 条，A11，2026-10-09）**：两句定性照旧，回填中另加一条随回填进度填满的细横线（与专注计时同形），仍不出数字；进度取 `ScenePort.backfillProgress()`（例外 E3） |
| R-P6-25 | 冻结桩的签名引用了车道才建的类型（实现时补，T1） | 冻结的视图桩签名里出现的类型在 T1 以**最终名字、最终文件位置**先建最小壳：`PaywallEntryPoint`、`LockReason`（`AppPresentation/Paywall/`，完整形状）；`WhoopConnectionModel`、`HealthAccessModel`（`AppPresentation/Connect/`，只有 `init(port:)` 与持有的端口）。车道只在同一文件里补全，不另建、不改 init。`AccessibilityID` 同理在 T1 先放根与桩的标识符，T2 补齐 | 第 7.2 节把这四个类型记在 T4 / T5，但 `PaywallSheet(entryPoint:)`、`LockedOverlay(reason:…)`、`WhoopConnectView(model:)`、`HealthAccessView(model:)` 在 T1 就要编译；与 `NotificationLanding` / `ExperimentDisplay`「先以最小形状占位」同一做法 |
| R-P6-26 | 只竖屏的全屏声明（实现时补，T1） | 不用 `UIRequiresFullScreen`，改为 `UISupportedInterfaceOrientations~ipad` 声明四个方向；iPhone 的 `UISupportedInterfaceOrientations` 仍只有竖屏 | 实测 Xcode 26.3：`UIRequiresFullScreen` 在 iOS 26 SDK 弃用，模拟器与真机构建各报一条弃用警告（将来被忽略），违反零 warning；iPad 键声明四个方向后真机构建原先的「All interface orientations must be supported…」消失，模拟器与真机都零 warning。本 app 只做 iPhone（`TARGETED_DEVICE_FAMILY 1`），iPad 键不改 iPhone 行为；iPad 不在本阶段 |
| R-P6-27 | 带插值的视图字的键（实现时补，T2） | 语义键 = 规则里的前缀与点分段，**可跟若干个「空格 + 格式说明符」**：`Text("paywall.price \(price)")` 的键就是 `paywall.price %@`（SwiftUI 插值生成的形状），值里带同型的说明符（位置形 `%1$@` 允许换序）。键的正则相应放宽；目录测试核对「键的说明符与 en 值同型」「en / zh-Hans 说明符多重集合相同」，死键与源码扫描按「`%…` ↔ `\(…)`」对。`FootnoteText(` 也算本地化初始化器 | Task 2 的键正则不允许空格与 `%`，但 T4 的试用条款要 `%@` 价格占位；不用 `String(format:)`（全局 CLAUDE.md）就只能走 SwiftUI 插值。翻转：改成 `String(localized:defaultValue:)` 手工拼，键保持无空格 |
| R-P6-28 | 「字面量无中日韩字符」对日志的口径（实现时补，T2） | Logger 级别方法（`.trace/.debug/.info/.notice/.warning/.error/.fault/.critical/.log(`）的第一个参数，连同嵌在它插值里的字面量，与注释、`#Preview`、`App/Debug/` 同样豁免 | 日志不是界面字（给开发者看、按 R-P5-B17 分级脱敏），全仓库的日志都是中文；不豁免的话保留不重建的 `AppEnvironment` 等文件永远出不了 legacy 清单，收口闸「清单为空」做不到。只看调用形状、不看变量名：`logger.error("…")` 与跨行的 `Logger(…)\n.notice("…")` 都认 |
| R-P6-29 | 目录合并驱动的删除语义（实现时补，T2） | `strings.py merge` 按键**三方**合并：一边加的收下（两边都加取并集）；只有一边改了值取改的那边；一边删了、另一边没动就删；两边改成不同的值取 ours 并在 stderr 报出；一边删、另一边改则保留改的并报出 | 计划写「两边键取并集，同键不同值以 ours 为准」；纯并集会把车道删掉的键（重建后弃用的旧键）在合并时复活成死键，让目录测试红；只有 theirs 改了值（T13 定稿改英文）时取 ours 会静默丢掉那次修改。冲突仍以 ours 为准（`selftest` 断言，变异 4 红） |
| R-P6-30 | UI 测试组合要多注入的几处（实现时补，T3） | `AppEnvironment.init` 除计划列的六个参数外，另收 `entitlementOverride`（生产传 `DebugEntitlementOverride.current`，UI 测试传 nil 走脚本化购买）、`appGroupSuiteName` / `exportDirectory` / `diagnosticsDirectory`（数据删除服务用）与 `metricKitArchive`（诊断报告读）；`production()` 传的值与改前逐一相同。UI 测试启动时不订阅 MetricKit（`DualVitalsApp.init`），夹具由根视图在第一次画场景前写（`seedUITestFixturesIfNeeded`，`uiTest(_:)` 保持同步）。`WhoopAuthorizing` / `HealthAuthorizing` 的协议与生产实现各一个文件（全局 CLAUDE.md「一个文件一个类型」） | 实测：DEBUG 不带参数时权益覆盖为「已解锁」，UI 测试的锁定与恢复流程测不到；数据删除服务按 suite 名 `removePersistentDomain`、按目录删诊断存档，UI 测试里点「删除全部数据」会清掉 App Group 真数据；`MetricKitAdapter.shared` 一初始化就在 App Group 里建目录。跑完冒烟后模拟器上 App Group 容器的修改时刻不变（核对过） |
| R-P6-31 | 锁定叠层在 T9 之前怎么上屏（实现时补，T3） | 旧的 `SceneScreenContent`（T9 整体替换）加过渡接线：权益锁定时画线稿（不画上次的场景）、叠 `LockedOverlay`、单击场景开 `PaywallSheet(entryPoint: .locked)`、不开会话、字幕行与会话面板不显示、设置按钮照常；「恢复购买」经旧模型转给组合根。原因的映射与 T4 `LockPresentation.reason(for:)` 同一张表，T9 换成它。未判定（nil）按不锁（R-P6-23 的预判归 T9） | 冒烟 `lockedLaunchShowsLockedOverlay` 与 T4 的 `lockedUserRestoresPurchase` 都要在 T9 合并之前看到叠层；`AppRootView` 只管路由，把叠层放进根视图会与 T9 的 `SceneChrome` 重复。此前 app 屏完全不看权益（第 0.1 节第 28 行），锁定时仍画上次的场景 |
| R-P6-32 | 冒烟测试认什么（实现时补，T3） | 三条冒烟只认屏级标识符：`onboarding.screen`（旧引导屏已挂上）、`scene.canvas` 与 `scene.settingsButton`、`locked.overlay`；车道重建这些屏时保留它们。`freshLaunchShowsTour` 在 T5 之前只认引导屏（`OnboardingStep.tour` 在 T5 才有），T5 在自己的 UI 测试里认价值说明页 | 计划的测试名先于 T5 的步骤存在；按文字定位违反第 8 节 |
| R-P6-33 | 产品改名与全部标识符（2026-09-25，Roger 裁定；阶段 6 进行中、上架前） | 产品名 **Longroad**（App Store 名「Longroad: Daily Readiness」；中文界面同样写 Longroad，品牌名不译）。反向域名前缀 `com.thinkspace.dualvitals` → `com.longroad.app`，后缀结构不变：app `com.longroad.app`、widget `com.longroad.app.widget`、UI 测试 `com.longroad.app.uitests`、App Group `group.com.longroad.app`、BGTask `com.longroad.app.refresh`、Keychain service `com.longroad.app.whoop`、Logger subsystem `com.longroad.app`（widget 进程 `com.longroad.app.widget`）、组件 kind `com.longroad.app.widget.scene`、内购 `com.longroad.app.unlock`（$8.99 非消耗型）/ `com.longroad.app.trial14`（$0「14-Day Free Trial」）、UI 测试的易失 defaults 域 `com.longroad.app.uitest.<UUID>`（原 `dv.uitest.<UUID>`）。URL scheme `longroad://`：组件与 Live Activity 深链 `longroad://scene`，WHOOP 回调 `longroad://whoop/callback`（`WhoopSession.redirectURI` / `callbackScheme`，`AppLinkTests` 钉住三处同一个 scheme）。工程与代码名：包 `LongroadKit`（scheme `LongroadKit-Package`）、target `Longroad` / `LongroadWidget` / `LongroadUITests`、工程 `Longroad.xcodeproj`、`App/Longroad.entitlements` / `Widget/LongroadWidget.entitlements` / `App/StoreKit/Longroad.storekit`、`LongroadApp` / `LongroadWidgetBundle` / `LongroadShortcuts`、编译条件 `LONGROAD_APP`、Mac 工具 `lr-inspect`（原 `dv-inspect`，入口类型 `LRInspect`）、加密导出文件 `Longroad-<日期>.lrbackup`、摘要域前缀 `Longroad.FeatureRowDigest.v3` / `Longroad.HolidayTableIdentity.v1`（字节布局与版本号不变）。不改：库名（VitalsCore、AppCore、ModelEngine…）、`EngineReplayCLI`、通知类别 `notification.*`、DEBUG 启动参数 `-DV…` 与环境变量 `DV_SLOW_TESTS` / `DV_EXPERIMENT_MC_FULL`。方法页页头加题记「路漫漫其修远兮，吾将上下而求索」（屈原《离骚》；英文 "The road ahead is long and winding; I will keep searching, high and low."，`MethodsContent.epigraph` / `epigraphSource`，T12 重建方法页时保留）。应用图标同一提交加入：`App/Assets.xcassets/AppIcon.appiconset`（单张 1024×1024、无 alpha，Xcode 14+ 单尺寸形式；山坡上走的小人与一颗心），`ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` 只设在 app target，深色 / 着色变体以后再做 | 离开 ThinkSpace 组织，旧前缀不能再用；新名过了 USPTO 商标与 App Store 重名筛查；「Longroad」取健康是一条长路之意，呼应屈原这一句。上架前改：bundle id 与内购商品号上架后改不了。新 bundle id 是另一个 app：改名前装在手机上的那个的库、App Group、钥匙串都带不过来——要么重新连 WHOOP 回填，要么旧 app 加密导出、新 app 导入（导入不看后缀）；WHOOP 凭据重新粘贴。摘要域前缀随名换：改名前的检查点与假日表身份全部失配、全量重放一次（旧行只可能经导入进来，导入本来就整段重放），钉住的摘要按新前缀用 Python hashlib 重算。DEBUG 开关不改名：外部脚本若还带 `DV_SLOW_TESTS=1`，改名会让慢测试静默不跑。外部待办（owner）：App ID 与 App Group 经 Xcode 自动签名登记、ASC 两件商品按新商品号建、WHOOP Dashboard 登记新回调并改 app 名。翻转：成本全在外部登记，代码侧是机械替换 |

---

## 7. 接口契约总览

各任务 Produces 的签名是唯一真相；后续任务的 Consumes 逐字引用。契约不可行时改契约并同步改所有引用它的任务。

### 7.1 端口（T1 定义；`Sources/AppPresentation/Ports/`，一个协议一个文件）

```swift
@MainActor public protocol EntitlementPort: AnyObject {
    var entitlement: EntitlementState? { get }
    func cachedEntitlement() -> EntitlementState?          // App Group 访问缓存在此刻的判读（未判定时预判用）
    func entitlementProducts() async throws -> [EntitlementProductInfo]
    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome
    func restorePurchases() async throws
}
@MainActor public protocol WhoopConnectionPort: AnyObject {
    var whoopState: WhoopConnectionState { get }
    var whoopConnectMethod: WhoopConnectMethod { get }
    func refreshWhoopState() async
    func saveWhoopCredentials(clientID: String, clientSecret: String) async throws
    func connectWhoop() async throws
    func disconnectWhoop(mode: WhoopDisconnectMode) async throws
}
@MainActor public protocol HealthAccessPort: AnyObject {
    var healthFacts: HealthProfileFacts? { get }          // T1 从 App 迁到 AppCore
    var needsProfile: Bool { get }
    var hasWhoopStepWrites: Bool { get }
    func healthAuthorizationRequested() async -> Bool?
    func requestHealthAccess() async                       // requestHealthAuthorizationOnce + ensureHealthReady
    func reloadHealthFacts() async
}
@MainActor public protocol SettingsPort: AnyObject {
    var preferences: AppPreferences { get }
    var profileSettings: ProfileSettings { get }
    var notificationReadiness: Set<NotificationLayer> { get }
    func updatePreferences(_ change: (inout AppPreferences) -> Void)
    func updateProfileSettings(_ settings: ProfileSettings)
    func updateNotificationReadiness(_ layers: Set<NotificationLayer>)
    func applyVO2Calibration(_ value: Double?) async -> VO2CalibrationOutcome
    func crossSourceStatus() async -> CrossSourceRHRStatus?
}
@MainActor public protocol NotificationPermissionPort: AnyObject {
    func notificationPermission() async -> NotificationPermission
    func requestNotificationAuthorization() async
    func deferNotificationAuthorization()
}
@MainActor public protocol OnboardingPort: AnyObject {
    var onboardingCompleted: Bool { get }
    func completeOnboarding() async
}
@MainActor public protocol DataRightsPort: AnyObject {
    func exportEncryptedBackup(passphrase: String) async throws -> URL
    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> (summary: ImportSummary, appState: AppStateRestore?)
    func importJournal(from url: URL) async throws -> (parse: JournalImportParse, summary: ImportSummary)
    func deleteAllData() async throws
    func diagnosticsReport() async -> String
}
@MainActor public protocol ScenePort: AnyObject {
    var sceneRevision: Int { get }
    var pendingLanding: NotificationLanding? { get }      // T1 恒 nil，T9 实现
    func latestSceneSnapshot() async throws -> SceneSnapshot?
    func backfillPhase() async -> BackfillProgress.Phase?
    func consumeLanding()
    func recordNotificationFeedback(notificationID: String, useful: Bool) async
}
@MainActor public protocol FocusPort: AnyObject {
    func currentSession() async throws -> FocusSessionState?
    func startFocus(_ kind: FocusKind) async throws -> FocusSessionState
    func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)?
    func rateSession(_ rating: SelfRating) async throws
    func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async   // T1 转 experiments.segmentRated
    func allowsNewFocusSessions() async -> Bool
    var ratingMemory: RatingPromptMemory { get }
}
@MainActor public protocol ExperimentStatusPort: AnyObject {
    func experimentStatus() async -> ExperimentDisplay     // T1 恒 .unavailable，T12 实现
}
```

`AppEnvironment` 在 `App/Ports/AppEnvironment+<端口名>.swift` 遵守；T1 补齐缺的方法：`cachedEntitlement()`（`EntitlementAccessCache.load(from: defaults)?.state(at: now())`）、`crossSourceStatus()`（`engine?.latestCrossSourceStatus()`）、`notificationReadiness` / `updateNotificationReadiness`（`NotificationReadiness.load/save`）、`rateSegment`、`backfillPhase()`、`latestSceneSnapshot()`、`requestHealthAccess()`、`whoopConnectMethod`、`onboardingCompleted`。测试一律用 `Tests/AppPresentationTests/Fakes/` 的假端口（`@Observable @MainActor`，记录调用）。

### 7.2 跨任务类型索引

| 类型 | 定义于 | 消费于 |
|---|---|---|
| 10 个端口协议、`RootRoute`、`RootRouteResolver`；AppCore `HealthProfileFacts`（迁入）；VitalsCore `CopyLanguage.displayLocale(region:)`；`WhoopConnectMethod`、`NotificationLanding`、`ExperimentDisplay`（先以最小形状占位，见各任务） | T1 | 全部 |
| 跨车道视图桩（最终签名、空实现）：`PaywallSheet(entryPoint:)`、`LockedOverlay(reason:onUnlock:onRestore:)`、`PurchaseSection()`、`WhoopConnectView(model:)`、`HealthAccessView(model:)`、`RegionPicker(selection:)`、`ProfileFactsView(facts:)`、`NotificationPermissionRow()`、`NotificationLandingCard(landing:onFeedback:onDismiss:)`、`SegmentRatingStrip(onRate:)`、`ExperimentStatusSection(display:)` | T1 | 车道 A–E 各自填实 |
| `tools/strings.py`、`UIStringCatalogTests`、`ProgressBucket`、`App/Chrome/*`（`AccessibilityID`、`FloatingGlassControl`、`FootnoteText`、`ChromeMetrics`）、`SceneVocabulary` 位置 / 精神头词 | T2 | 全部 |
| `WhoopClientCredentialWriting`、`NotificationAuthorizing`、`WhoopAuthorizing`、`HealthAuthorizing`、`UITestScenario`、`AppEnvironment.uiTest(_:)`、`DebugLaunchScreen` 全部新值、`UITests/Support/*` | T3 | T4–T14 |
| `PaywallModel`、`PaywallOffer`、`PaywallFailure`、`LockPresentation`、`LockReason`、`PurchaseStatus` | T4 | T5、T9 |
| `OnboardingStep.tour` / `.trial`、`OnboardingFlow.next(after:hasWhoopStepWrites:showsTrial:)`、`OnboardingModel`、`WhoopConnectionModel`、`WhoopConnectOutcome`、`HealthAccessModel` | T5 | T6 |
| `HardwareChangeDay`、`ProfileSettingsModel`、`HardwareChangeList`、`CrossSourceNotice`、`WhoopDisconnectModel` | T6 | — |
| `NotificationSettingsModel`、`AlertLayerToggles`、`SceneFocusSettingsModel`、`AppCoreConstants.Links.privacyPolicy` | T7 | — |
| `BackupModel`、`BackupFailure`、`ImportReport`、`DiagnosticsModel`、`DeleteAllModel` | T8 | — |
| SceneRendering `LimbClock`、`SceneSchedule`、渲染器自驱动；AppCore `SceneScreenFrame`（去 `animatesLimbs`）、`NotificationLandingResolver`；`SceneScreenModel`、`SceneChrome`、`SceneChromeInputs`、`SceneChromeState`、`SetupPrompt`、`FirstRunStatus`、`SceneNotice` | T9 | T10 |
| `SegmentRatingTarget`、`RateSegmentIntent`、`FocusIntentExecution.rateSegment`、`FocusPanelState`、`SegmentRatingPrompt`、`FocusActivityPresentation.segmentRatingTarget` | T10 | — |
| `SceneWidgetPlaceholder.locked`、`WidgetCopy.locked` | T11 | — |
| `ExperimentDisplay`（完整）、`ExperimentFactorDisplay`、`ExperimentDisplayBuilder`、`ExperimentStatusReader`、`ExperimentCopy`、`MethodsModel` | T12 | — |

---

## 8. 测试策略

| 层 | 放哪 | 怎么测 |
|---|---|---|
| 纯判定（叠层、路由、锁定原因、换设备日、读段号解析、落点解析、实验显示、错误映射） | AppCore / AppPresentation / WidgetCore / SceneRendering | Swift Testing 表驱动，`swift test --no-parallel` |
| 视图模型（`@Observable @MainActor`） | `AppPresentationTests` | 假端口（记录调用、可编排结果）；断言状态迁移与调用次数（「重复点按不重复调用」「确认之前不删除」） |
| 目录与源码守门 | `VitalsCoreTests`（`XcodeCatalogTests` + `UIStringCatalogTests`） | 按 `#filePath` 解析仓库文件（阶段 5 先例） |
| 关键流程 | `DualVitalsUITests`（XCUITest） | `-DVUITest <场景>` 启动；只用 `AccessibilityID` 定位，不按文字（双语都能跑）；四条：引导 → 连接桩 → 试用 → 场景（T5）、锁定 → 付费墙 → 恢复（T4）、删除全部 → 回到引导（T8）、单击开读书 → 结束 → 自评（T10）；冒烟三条（T3） |
| 视觉 | `ScreenshotTourTests`（T13） | 每屏 × en / zh-Hans / 伪语言 × 浅 / 深 × 默认 / AX3，`XCTAttachment(.keepAlways)`；闸口人工过目，不做像素比对（R-P6-18） |
| 无障碍 | `AccessibilityAuditTests`（T13） | `performAccessibilityAudit`，排除项写死 |
| 实机才测得到 | `docs/field-validation.md` 第 19–24 项（第 12 节） | StoreKit 沙盒、系统授权页、Live Activity 按钮、通知动作个数、按 app 设语言、VoiceOver 全程 |

**`DebugLaunchScreen` 扩展**（T3，一次加齐，车道不再改这个文件）：`-DVScreen` 新值 `paywall`、`locked`、`landing`、`segmentRating`、`hardwareChanges`、`alertLayers`、`experiment`、`diagnostics`、`purchase`；`-DVStep` 认 `tour`、`trial`；`-DVUITest` 取 `fresh`、`lockedExpired`、`unlocked`、`unlockedWithHistory`（带一张夹具快照与一条周报 `notificationSent`）；`-DVWhoopConnect oneTap`。Release 全部为 nil。

---

## 9. 任务索引与车道

| # | 任务 | 车道 | 主要落点 | 预计测试 |
|---|---|---|---|---|
| 1 | 地基 A：`AppPresentation` 包与端口、根路由、语言环境、跨车道视图桩、全屏声明 | 地基 | Package.swift、project.yml、AppPresentation、App/Ports、App/Root | 8 |
| 2 | 地基 B：字串目录机制与守门测试、界面基础件、无障碍规则与场景旁白 | 地基 | tools、VitalsCoreTests、App/Chrome、SceneRendering | 14 |
| 3 | 地基 C：UI 测试工装（组合根可注入、DEBUG 组合、桩、`DualVitalsUITests`） | 地基 | AppEnvironment、App/Debug/UITest、UITests、project.yml | 3 UI + 3 |
| **—** | **地基闸** | | | |
| 4 | 付费墙、锁定呈现、购买设置节 | A | AppPresentation/Paywall、App/Paywall | 14 + 3 UI |
| 5 | 引导重建（价值说明、连接方式可替换、健康、档案与地区、通知、试用、收尾） | A | AppCore Onboarding*、AppPresentation/Onboarding·Connect、App/Onboarding | 13 + 1 UI |
| 6 | 设置外壳、连接（WHOOP 断开两种、健康、跨源提示）与档案（换设备日期等） | B | AppCore `HardwareChangeDay`、AppPresentation/Settings、App/Settings | 15 |
| 7 | 通知（负荷提醒、高级层）、画面与专注（实验开关、节奏表）、关于 | B | AppPresentation/Settings、App/Settings | 9 |
| 8 | 数据与删除（导出、导入、journal、诊断、删除全部） | B | AppPresentation/Data、App/Settings | 13 + 2 UI |
| 9 | 场景屏重建（美术接缝、叠层、首跑、锁定接线、手势、通知落点） | C | SceneRendering、AppCore、AppPresentation/Scene、App/Screens、NotificationResponseAdapter | 18 |
| 10 | 专注会话 UI 与分段自评（面板、走动段自评、结束弹层、通知动作、Live Activity） | C | AppCore、Shared/Intents、App/Focus、Widget/LiveActivity、WidgetCore | 15 + 1 UI |
| 11 | 组件锁定呈现、组件语言环境、App Shortcuts | D | WidgetCore、Widget、App/Intents | 6 |
| 12 | 方法页与实验三态 | E | AppCore Experiment*、AppPresentation/Methods、App/Methods | 10 |
| 13 | 本地化收口与无障碍巡检（中英全量复核、截图巡览、审计、实机清单） | 收尾 | Shared/Localizable.xcstrings、UITests、docs | 2 UI + 审计 |
| 14 | 收口：四条关键流程全绿、接缝核对、发布构建无工装、文档与规格同步 | 收尾 | UITests、tools、README、docs | — |
| | **合计** | | | 约 125 单测 + 13 UI |

**依赖与并行**：1 → 2 → 3 →（地基闸）→ 车道 A（4 → 5）、B（6 → 7 → 8）、C（9 → 10）、D（11）、E（12）五条并行 → 13 → 14 →（收口闸）。车道之间只经 T1 的端口与视图桩衔接，互不引用对方的新类型（例外：T5 用 T4 的 `PaywallModel`，同车道先后）。合并顺序 A → B → C → D → E；`Shared/Localizable.xcstrings` 冲突由合并驱动自动取并集；`tools/ui-strings-legacy.txt` 各车道只删自己的行（按目录分组排序，冲突至多相邻行）。**共享文件的所有权**：`Package.swift`、`project.yml`、`AppEnvironment.swift`（本体）、`DebugLaunchScreen.swift`、`App/Root/AppRootView.swift` 只有地基任务改；`NotificationResponseAdapter.swift` 只有车道 C 改；`App/Settings/SettingsScreen.swift` 只有车道 B 改；各车道只改自己的 `App/Ports/AppEnvironment+<端口>.swift`。

---

## 10. 任务

### Task 1：地基 A——`AppPresentation` 包与端口、根路由、语言环境、跨车道视图桩、全屏声明

**目标**：搭出呈现层的骨架与全部跨车道契约，现有屏幕照常能编能跑（行为不变），之后五条车道只填肉不改骨。

**Files**
- `Package.swift`：`.library(name: "AppPresentation")`；`.target(name: "AppPresentation", dependencies: ["AppCore", "Ingestion", "Storage", "SceneEngine", "FocusSession", "Experiment", "VitalsCore"])`；`.testTarget(name: "AppPresentationTests", dependencies: ["AppPresentation", "AppCore", "Ingestion", "Storage", "SceneEngine", "FocusSession", "Experiment", "VitalsCore", "TestSupport"])`
- `project.yml`：app 的 products 加 `AppPresentation`；`DualVitalsKit-Package` scheme 测试列表加 `AppPresentationTests`（注释 16 → 17）；跑 `tools/generate-project.sh`
- `Sources/AppPresentation/`：`AppPresentation.swift`、`Ports/`（第 7.1 节十个协议各一文件）、`Root/RootRoute.swift`、`Root/RootRouteResolver.swift`
- `Sources/AppCore/HealthProfileFacts.swift`（由 `App/HealthProfileFacts.swift` 迁入，`public`）、`Sources/AppCore/WhoopConnectMethod.swift`、`Sources/AppCore/AppCoreConstants+Whoop.swift`（`connectMethod`）、`Sources/AppCore/NotificationLanding.swift`（最小形状：`notificationID`、`kind`、`title`、`body`）、`Sources/AppCore/ExperimentDisplay.swift`（最小形状：`availability`，T12 补全）
- `Sources/VitalsCore/CopyLanguage+Locale.swift`
- `App/Ports/AppEnvironment+EntitlementPort.swift` … 十个；`App/Root/AppRootView.swift`；`App/DualVitalsApp.swift`（瘦身：只建组合根、注册 BG / 通知代理 / MetricKit，根视图交给 `AppRootView`）
- 顶层屏幕改签名为无参 + `@Environment(AppEnvironment.self)`：`SceneScreen()`、`OnboardingScreen()`、`SettingsScreen()`（内部照旧把 environment 传给各节，行为不变）
- 视图桩（最终 init 签名，body 只放一个带 `AccessibilityID` 的占位 `ContentUnavailableView`）：`App/Paywall/PaywallSheet.swift`、`LockedOverlay.swift`、`PurchaseSection.swift`；`App/Onboarding/WhoopConnectView.swift`、`HealthAccessView.swift`；`App/Settings/RegionPicker.swift`、`ProfileFactsView.swift`、`NotificationPermissionRow.swift`；`App/Screens/NotificationLandingCard.swift`；`App/Focus/SegmentRatingStrip.swift`；`App/Methods/ExperimentStatusSection.swift`
- `App/Info.plist`：~~`UIRequiresFullScreen` = true~~ → `UISupportedInterfaceOrientations~ipad` = 四个方向（R-P6-26）
- `Tests/AppPresentationTests/RootRouteTests.swift`、`Tests/AppPresentationTests/Fakes/`（十个假端口）、`Tests/VitalsCoreTests/CopyLanguageLocaleTests.swift`

**Interfaces**

Consumes：`AppEnvironment` 现有全部入口（第 0.1 节）、`CopyLanguage.resolve(preferredLocalizations:)`、`EngineService.latestCrossSourceStatus()`、`NotificationReadiness`、`ExperimentUnitService.segmentRated`、`BackfillService.progress()`。

Produces：
```swift
public enum RootRoute: Sendable, Equatable { case launching, startupFailed, onboarding, main }
public enum RootRouteResolver {
    public static func route(environmentReady: Bool, startupFailed: Bool, onboardingCompleted: Bool) -> RootRoute
}
extension CopyLanguage {
    /// 视图的环境 locale：语言取本值（en / zh-Hans），地区取设备地区（nil 时只有语言）。
    public func displayLocale(region: Locale.Region?) -> Locale
}
public enum WhoopConnectMethod: String, Sendable, CaseIterable { case developerCredentials, oneTap }
```

**规则**
- `AppRootView`：`switch RootRouteResolver.route(...)`；DEBUG 的 `DebugLaunchScreen` 覆盖在它之上（T3 接齐新值）；根上 `.environment(environment)`、`.environment(\.copyLanguage, AppLanguage.current)`、`.environment(\.locale, AppLanguage.current.displayLocale(region: Locale.current.region))`、`.sceneTint()`。`startupFailed` 的字 T1 先用 `Text(verbatim:)` 的英文占位，T2 换成键 `root.startupFailed`。
- 端口一致性扩展只转发，不含判定。`rateSegment` 调 `experiments.segmentRated(sessionID:readingIndex:rating:at: now())`。
- 跨车道视图桩的 init 签名一经地基闸确认即冻结；车道只改 body 与私有成员。
- 现有 `SceneScreenModel`（app target）T1 不动，T9 删除；`AppPresentation` 里 T1 不建同名类型。

**测试清单**
- `根路由：组合根未建 → launching；建失败 → startupFailed；引导未完成 → onboarding；完成 → main`
- `根路由：同一进程里 onboardingCompleted 翻回 false（删除全部数据后）→ onboarding`
- `displayLocale：en + US 地区 → en_US；zh-Hans + US 地区 → zh-Hans_US；地区 nil → 只有语言`
- `displayLocale 往返：CopyLanguage.resolve([displayLocale.identifier]) 得回同一语言（两种语言 × 五个地区）`
- `一组首选语言（en-US；zh-Hans-CN；fr, zh-Hans；zh-Hant-TW；ja）经 Bundle.preferredLocalizations(from: [en, zh-Hans], forPreferences:) 再 resolve，与 displayLocale 的语言一致`（钉住「按 bundle 首选本地化决定、再注入环境」这条链，不钉具体选哪种）
- `假端口：每个端口协议有假对象，记录调用（编译即覆盖）`
- `HealthProfileFacts 迁入 AppCore 后 Equatable 与字段不变`
- `WhoopConnectMethod：常量为 developerCredentials`

**变异验证**
1. `RootRouteResolver` 不看 `onboardingCompleted` → 前两条红。
2. `displayLocale` 改用 `Locale.current.language` → 往返测试红。

**提交信息**：`feat(ui-foundation): AppPresentation 包与十个端口、根路由、视图语言环境注入、跨车道视图桩、只竖屏全屏声明`

---

### Task 2：地基 B——字串目录机制与守门测试、界面基础件、无障碍规则与场景旁白

**目标**：第 4、5 节的机制落地：语义键、工具、守门测试、棘轮清单；共用的界面基础件；场景旁白补齐。

**Files**
- `tools/strings.py`（`add` / `remove` / `format` / `check` / `merge` / `selftest`）、`tools/ui-strings-legacy.txt`（按目录分组列出全部尚未重建、含中文字面量的 app / widget 文件）、`.gitattributes`、`README.md`（「本地化」一段：语义键、工具、合并驱动的一次性配置）
- `Shared/Localizable.xcstrings`：`common.*`（done、cancel、notNow、continue、retry、learnMore、ok、settings、close）、`root.startupFailed`
- `Tests/VitalsCoreTests/UIStringCatalogTests.swift`（新）、`XcodeCatalogTests.swift`（语义键要显式 en；格式说明符匹配）
- `Sources/VitalsCore/CopyRules.swift`（加 `containsDigitsOutsideFormatSpecifiers`，与现有占位符版并列；VitalsCoreTests 覆盖）
- `Sources/AppPresentation/Common/ProgressBucket.swift`
- `App/Chrome/`：`AccessibilityID.swift`（全部屏幕的标识符常量，UI 测试 target 也编它）、`ChromeMetrics.swift`（间距、圆角、点击区）、`FloatingGlassControl.swift`（`glassEffect` 修饰，R-P6-5）、`FootnoteText.swift`、`QualitativeProgressValue.swift`（把 `ProgressBucket` 映射成 `accessibilityValue` 键）
- `Sources/SceneRendering/SceneVocabulary.swift`（位置三档、精神头四档，进 `accessibilityLabel` 与 `catalog`）、`SceneRendering.swift`（版本 3.1.0）；`Tests/SceneRenderingTests/SceneVocabularyTests.swift`

**Interfaces**

Produces：
```swift
public enum ProgressBucket: String, Sendable, CaseIterable {
    case justStarted, midway, almostDone
    public static func bucket(fraction: Double) -> ProgressBucket     // [0, 1/3) / [1/3, 2/3) / [2/3, 1]，越界钳住
}
// SceneVocabulary（SceneRendering）
public static func positionWord(_ position: Double, language: CopyLanguage) -> String   // 0–0.33 / 0.33–0.67 / 0.67–1
public static func spiritWord(_ spirit: Spirit, language: CopyLanguage) -> String       // 按精神头档
```

**规则**
- 键的正则：`^(common|root|onboarding|paywall|locked|scene|focus|landing|settings|methods|widget)(\.[A-Za-z0-9]+)+$`。
- 守门测试六条见第 4 节；棘轮：清单里的文件豁免第 3、4 条；收口闸要求清单为空（T14 删文件并让测试断言它不存在）。
- 场景旁白的新词两种语言、无数字、过三张禁用表（沿用 `SceneVocabularyTests` 的目录检查）；位置档的边界与 `SceneParameters.position` 同一尺度，不从步数重算。
- `FloatingGlassControl` 只给场景屏两处用；别处用系统件。

**测试清单**
- `目录：语义键两种语言 translated 且 en 显式（en 缺时不许退回键本身）`
- `目录：占位符两种语言成对（%@、%lld、%1$@、%2$lld）`
- `目录：没有死键（每个语义键都在 App / Shared / Widget / AppPresentation 源码里出现）`
- `目录：视图值过 wellness；tone 与 statistics 除 methods.* 外`
- `目录：scene / focus / landing / widget / onboarding.tour 前缀除占位符外无数字`
- `目录：无感叹号、无 emoji`
- `源码：本地化初始化器的字面量都是目录里的语义键（legacy 清单豁免）`
- `源码：App / Widget / AppPresentation 字面量无中日韩字符（注释、#Preview、App/Debug、legacy 清单除外）`
- `源码：legacy 清单里的每个路径都存在（删了文件要删行）`
- `XcodeCatalog：句子键含 %lld 时与源码里的 \(…) 对得上`
- `ProgressBucket：0、0.33、0.34、0.66、0.67、1、−0.1、1.2 的分档`
- `场景旁白：加位置与精神头词后两种语言各档齐全、无数字、过禁用表`
- `场景旁白：线稿态时不读位置档（位置停在起点不是数据）`
- `CopyRules：格式说明符不算数字；「%lld min」过、「25 min」不过`

**变异验证**
1. 删一个键的 zh-Hans → 第一条红。
2. 在 `scene.*` 的值里写「3」→ 数字测试红。
3. 在一个不在 legacy 清单里的 app 文件加中文字面量 → 中日韩测试红。
4. `strings.py merge` 同键不同值时取 theirs → `selftest` 红（工具自带断言）。

**提交信息**：`feat(ui-foundation): 视图字串语义键与目录守门测试、目录工具与合并驱动、界面基础件、场景旁白补位置与精神头（SceneRendering 3.1.0）`

---

### Task 3：地基 C——UI 测试工装（组合根可注入、DEBUG 组合、桩、`DualVitalsUITests`）

**目标**：XCUITest 能在没有 WHOOP、HealthKit 授权页、App Store 确认页、真钥匙串的前提下，确定地跑四条关键流程；生产组合行为逐位不变。

**Files**
- `Sources/WhoopClient/WhoopClientCredentialWriting.swift`（`storeClientCredentials(id:secret:)`；`KeychainCredentialStore` 遵守）
- `Sources/AppCore/NotificationAuthorizing.swift`（`requestAuthorization()`、`permission()`；`UserNotificationScheduler` 遵守）
- `App/Adapters/WhoopAuthorizing.swift`（协议 + `WebWhoopAuthorizer` 包 `WebAuthenticator`）、`App/Adapters/HealthAuthorizing.swift`（协议 + `HealthKitAuthorizer`：请求与 `statusForAuthorizationRequest`）
- `App/AppEnvironment.swift`：init 参数 `credentials: any WhoopCredentialStore & WhoopClientCredentialWriting`、`profileReader: any HealthProfileReading`、`notifications: any NotificationScheduling & NotificationAuthorizing`、新增 `whoopAuthorizer: any WhoopAuthorizing`、`healthAuthorizer: any HealthAuthorizing`、`revokeTransport: any APIDeleteTransport`；`production()` 传原来的实现；`connectWhoop`、`requestHealthAuthorizationOnce`、`healthAuthorizationRequested` 改经新协议；`shared()` 在 DEBUG 且有 `UITestScenario.current` 时建 `uiTest(_:)`
- `App/Debug/UITest/`：`UITestScenario.swift`、`UITestComposition.swift`（`extension AppEnvironment { static func uiTest(_:) throws -> AppEnvironment }`）、`InMemoryCredentialStore.swift`、`ScriptedPurchaseStore.swift`、`StubWhoopReader.swift`、`StubWhoopAuthorizer.swift`、`StubHealthQuerying.swift`、`StubHealthProfileReader.swift`、`StubHealthAuthorizer.swift`、`RecordingNotificationScheduler.swift`、`NoopSystemCleaner.swift`、`NoopLiveActivityPresenter.swift`、`NoopBackgroundScheduler.swift`、`NoopWidgetReloader.swift`、`StubRevokeTransport.swift`、`UITestFixtures.swift`（夹具快照取 `SceneSamples.parameters`，经 `SceneSnapshotCodec` 写库；`unlockedWithHistory` 另写一条周报 `notificationSent`）
- `App/Debug/DebugLaunchScreen.swift`（第 8 节全部新值）、`App/Root/AppRootView.swift`（直达分支接到各视图桩或现有屏）
- `project.yml`：target `DualVitalsUITests`（`bundle.ui-testing`，sources `UITests` + `App/Chrome/AccessibilityID.swift`，`TEST_TARGET_NAME: DualVitals`）；scheme `DualVitals` 的 test 段 `targets: [DualVitalsUITests]`
- `UITests/Support/LaunchScenario.swift`（启动参数组装：场景、语言 `-AppleLanguages`、字号 `-UIPreferredContentSizeCategoryName`、深浅 `-DVColorScheme`）、`UITests/Support/AppLaunch.swift`、`UITests/SmokeTests.swift`
- `tools/check-release-harness.sh`（Release 构建产物里 `strings` 找不到 `DVUITest`、`UITestComposition`、`ScriptedPurchaseStore`）

**Interfaces**

Produces：
```swift
enum UITestScenario: String { case fresh, lockedExpired, unlocked, unlockedWithHistory
    static var current: UITestScenario? { get }        // 读 -DVUITest；Release 恒 nil
}
protocol WhoopAuthorizing: Sendable { @MainActor func authorize(credentials: any WhoopCredentialStore, session: WhoopSession) async throws }
protocol HealthAuthorizing: Sendable { func requestAuthorization() async; func authorizationRequested() async -> Bool? }
public protocol NotificationAuthorizing: Sendable { func requestAuthorization() async; func permission() async -> NotificationPermission }
public protocol WhoopClientCredentialWriting: Sendable { func storeClientCredentials(id: String, secret: String?) throws }
```

**规则**
- 工装全部在 `#if DEBUG`；`UITestScenario.current` 的 Release 分支返回 nil（同 `DebugLaunchScreen` 的写法）。
- 隔离：库在 `FileManager.default.temporaryDirectory/uitest-<UUID>/`；`SharedDefaults` 用易失的 `UserDefaults(suiteName: "dv.uitest.<UUID>")`，私有 defaults（墓碑）同样；不打开 App Group 容器、不碰 `KeychainCredentialStore`。
- 场景：`fresh` = 引导未完成、`trialAvailable`、WHOOP 未连（桩授权成功即存假令牌）、健康档案桩（男、1990）；`lockedExpired` = 引导已完成、已连、有夹具快照、`trialExpired`，恢复购买脚本返回一笔已验证解锁交易；`unlocked`；`unlockedWithHistory`。
- 桩 WHOOP 读取返回空页（回填立即完成），任何网络调用都不发；`StubHealthQuerying` 九个方法都返回空或 nil。
- 生产组合不变：`production()` 传入的实现与改前逐一相同；现有 `swift test` 全过、`xcodebuild build` 零 warning。

**测试清单**
- UI：`SmokeTests.freshLaunchShowsTour`、`unlockedLaunchShowsScene`、`lockedLaunchShowsLockedOverlay`（此时是 T1 的桩，只认标识符）
- `KeychainCredentialStore 遵守 WhoopClientCredentialWriting、存取往返`（WhoopClientTests，真钥匙串不可用时沿用现有跳过方式）
- `NotificationConsent 与 NotificationAuthorizing 的权限映射不变`（AppCoreTests）
- `tools/check-release-harness.sh` 在 Release 构建上通过（地基闸时跑一次）

**变异验证**
1. 让 `UITestScenario.current` 在 Release 也读参数 → `check-release-harness.sh` 失败。
2. 桩授权不存令牌 → `unlockedLaunchShowsScene` 之外的 T5 引导流程在连接步卡住（T5 落地后复验）。

**提交信息**：`test(ui-harness): 组合根的授权与凭据可注入、DEBUG 专用 UI 测试组合与桩、DualVitalsUITests target 与冒烟测试、发布构建工装检查`

---

### Task 4：付费墙、锁定呈现、购买设置节（车道 A）

**目标**：第 3.5 节与 R-P6-8 / R-P6-9；锁定叠层（T9 接到场景屏）；设置里的购买节。

**Files**
- `Sources/AppPresentation/Paywall/`：`PaywallModel.swift`、`PaywallOffer.swift`、`PaywallFailure.swift`、`PaywallEntryPoint.swift`、`LockPresentation.swift`、`LockReason.swift`、`PurchaseStatus.swift`
- `App/Paywall/`：`PaywallSheet.swift`（填桩）、`TrialTermsView.swift`、`IncludedFeatureList.swift`、`LockedOverlay.swift`（填桩）、`PurchaseSection.swift`（填桩）
- `Shared/Localizable.xcstrings`（`paywall.*`、`locked.*`，经 `strings.py`）
- `Tests/AppPresentationTests/PaywallModelTests.swift`、`LockPresentationTests.swift`、`PurchaseStatusTests.swift`；`UITests/PaywallRestoreTests.swift`

**Interfaces**

Consumes：`EntitlementPort`、`EntitlementState`、`EntitlementProduct`、`EntitlementProductInfo`、`EntitlementPurchaseOutcome`。

Produces：
```swift
public enum LockReason: Sendable, Equatable { case trialAvailable, trialEnded, refunded }
public enum LockPresentation {
    /// nil = 不锁；state 为 nil（未判定）也返回 nil（R-P6-23 由场景叠层另判 pending）。
    public static func reason(for state: EntitlementState?) -> LockReason?
}
public struct PaywallOffer: Sendable, Equatable { public let trial: EntitlementProductInfo?; public let unlock: EntitlementProductInfo }
public enum PaywallFailure: Sendable, Equatable { case storeUnavailable, purchaseUnverified, restoreFoundNothing, purchaseFailed }
public enum PaywallEntryPoint: Sendable { case onboarding, locked, settings, sceneTap }
@Observable @MainActor public final class PaywallModel {
    public enum Phase: Sendable, Equatable { case loading, ready(PaywallOffer), unavailable, working(EntitlementProduct?), awaitingApproval, done }
    public private(set) var phase: Phase
    public private(set) var failure: PaywallFailure?
    public init(port: any EntitlementPort, entryPoint: PaywallEntryPoint)
    public func load() async
    public func startTrial() async
    public func unlock() async
    public func restore() async
}
public enum PurchaseStatus: Sendable, Equatable { case pending, trial(endsAt: Date), unlocked, locked(LockReason) }
```

**规则**
- `ready` 的试用项只在 `entitlement == .trialAvailable` 时非 nil；`trialExpired` / `revoked` 只给解锁。商品读不到或缺解锁商品 → `unavailable`（购买按钮不可用，给 Retry）。
- 结果：`purchased` → 等转换回调，`entitlement.admitsPipelines` 变真 → `done`；`pending` → `awaitingApproval`；`cancelled` → 回 `ready`、无错误；`unverified` → `purchaseUnverified`。恢复：成功后仍锁 → `restoreFoundNothing`；抛错 → `storeUnavailable`。`working` 期间重复点按不再调用端口。
- 试用条款（`TrialTermsView`）在试用按钮**之上**、同屏可见，价格用 `displayPrice` 占位（`%@`），不写死任何价格与币种。
- `LockedOverlay`：标题按原因（开始你的免费试用 / 你的免费试用已结束 / 购买已退款，访问暂停），主按钮（Start Free Trial 或 Unlock），Restore Purchases，What's Included（开付费墙），Settings（开设置）；不显示任何上次的数据。
- 设置购买节：试用中「Free trial · ends <日期>」（`Text(date, format: .dateTime.month(.abbreviated).day())`）；已解锁「Unlocked」；锁定显示原因 + Unlock + Restore。

**测试清单**
- `锁定原因：trialAvailable / trialExpired / revoked → 三种；unlocked、trialActive、nil → 不锁`
- `付费墙：trialAvailable 给试用与解锁两项；试用用过（trialExpired / revoked）只给解锁`
- `付费墙：商品读取抛错 → unavailable；只有试用没有解锁 → unavailable`
- `付费墙：价格原样来自 displayPrice（假店给「$8.99」「¥68.00」）`
- `购买：purchased 且权益变放行 → done；purchased 但权益未到（等更新流）→ 保持 working 直到转换`
- `购买：pending → awaitingApproval；cancelled → ready 且 failure nil；unverified → purchaseUnverified`
- `购买中再点 startTrial / unlock / restore 不再调用端口`
- `恢复：成功且放行 → done；成功仍锁 → restoreFoundNothing；抛错 → storeUnavailable`
- `入口不同只影响「Not Now」是否出现（onboarding 有、locked 无）`
- `购买状态：trialActive(until:) → trial(endsAt:)；unlocked → unlocked；锁定三种 → locked(原因)；nil → pending`
- `目录：paywall.* 与 locked.* 的值只有占位符里有数字`（由 T2 的通用测试覆盖，这里加一条断言试用条款键带 %@ 价格占位）
- UI：`PaywallRestoreTests.lockedUserRestoresPurchase`（lockedExpired → 叠层 → Restore → 叠层消失、场景出现）
- UI：`lockedTapOnSceneOpensPaywall`（T9 合并后才绿，收口任务复跑）
- UI：`paywallShowsTermsAboveTrialButton`（fresh → 引导试用步：条款标识符在试用按钮之上可见）

**变异验证**
1. `trialExpired` 也给试用项 → 第二条红。
2. 价格读不到时退回写死的「$8.99」→ 第三、四条红。
3. 恢复成功不看权益直接 `done` → 「成功仍锁」红。

**提交信息**：`feat(paywall): 付费墙与试用条款（指南 3.1.1）、锁定叠层、恢复购买三处入口、设置购买节`

---

### Task 5：引导重建（车道 A）

**目标**：第 3.2 节八步；WHOOP 连接步骤可替换（R-P6-7）；引导与设置共用连接与健康视图。

**Files**
- `Sources/AppCore/OnboardingStep.swift`（加 `tour`、`trial`）、`OnboardingFlow.swift`（`first = .tour`；`next(after:hasWhoopStepWrites:showsTrial:)`、`steps(...)`）
- `Sources/AppPresentation/Onboarding/`：`OnboardingModel.swift`、`TourPage.swift`；`Sources/AppPresentation/Connect/`：`WhoopConnectionModel.swift`、`WhoopConnectOutcome.swift`、`HealthAccessModel.swift`
- `App/Onboarding/`：`OnboardingScreen.swift`（重建）、`OnboardingProgressDots.swift`、`TourPageView.swift`、`WhoopConnectView.swift`（填桩）、`DeveloperCredentialsForm.swift`、`OneTapConnectButton.swift`、`HealthAccessView.swift`（填桩）、`HealthRationaleList.swift`、`OnboardingProfileStep.swift`（嵌 `ProfileFactsView`、`RegionPicker`——车道 B 的桩，签名已冻结）、`WhoopStepWriteNotice.swift`、`NotificationsStep.swift`、`TrialStep.swift`（嵌 T4 的 `PaywallModel` + `TrialTermsView`）、`FinaleStep.swift`；删 `ColdStartTimeline.swift`
- `Tests/AppCoreTests/OnboardingFlowTests.swift`（改）、`Tests/AppPresentationTests/OnboardingModelTests.swift`、`WhoopConnectionModelTests.swift`、`HealthAccessModelTests.swift`；`UITests/OnboardingFlowTests.swift`

**Interfaces**

Consumes：`OnboardingPort`、`WhoopConnectionPort`、`HealthAccessPort`、`NotificationPermissionPort`、`EntitlementPort`、T4 `PaywallModel`；`WhoopError`、`SceneSamples`。

Produces：
```swift
public enum OnboardingFlow {
    public static let first: OnboardingStep                       // .tour
    public static func next(after: OnboardingStep, hasWhoopStepWrites: Bool, showsTrial: Bool) -> OnboardingStep?
    public static func steps(hasWhoopStepWrites: Bool, showsTrial: Bool) -> [OnboardingStep]
}
public enum TourPage: Int, Sendable, CaseIterable { case slope, weather, focus }
@Observable @MainActor public final class OnboardingModel {
    public private(set) var step: OnboardingStep
    public private(set) var isFinishing: Bool
    public var steps: [OnboardingStep] { get }
    public enum PrimaryAction: Sendable, Equatable { case next, connect, allowHealth, allowNotifications, startTrial, unlock, finish }
    public var primaryAction: PrimaryAction { get }              // 本步主按钮（whoop 已连 / 健康已请求 → .next）
    public var offersNotNow: Bool { get }                        // tour、finale 没有「Not Now」
    public init(onboarding: any OnboardingPort, whoop: any WhoopConnectionPort, health: any HealthAccessPort,
                notifications: any NotificationPermissionPort, entitlements: any EntitlementPort, start: OnboardingStep?)
    public func advance(); public func back(); public func finish() async
    public func allowNotifications() async; public func deferNotifications()
}
public enum WhoopConnectOutcome: Sendable, Equatable { case connected, cancelled, rejected(status: Int), credentialsNotSaved, failed }
@Observable @MainActor public final class WhoopConnectionModel {
    public var clientID: String; public var clientSecret: String
    public private(set) var isWorking: Bool
    public private(set) var outcome: WhoopConnectOutcome?
    public var showsCredentialForm: Bool { get }                 // method == .developerCredentials && (未配置 || 正在改)
    public var canSubmitCredentials: Bool { get }
    public init(port: any WhoopConnectionPort)
    public func saveAndConnect() async; public func connect() async; public func editCredentials()
    public static func outcome(for error: any Error) -> WhoopConnectOutcome
}
@Observable @MainActor public final class HealthAccessModel {
    public private(set) var requested: Bool?                       // nil = 设备不支持
    public init(port: any HealthAccessPort)
    public func load() async; public func request() async
}
```

**规则**
- `showsTrial` = `entitlement` 未放行（nil 按未放行：宁可多一步，不跳过试用）。
- 连接结果映射：`WhoopError.needsReauthorization` → `cancelled`（取消或 state 不符）；`WhoopError.http(status)` → `rejected(status)`；存凭据抛错 → `credentialsNotSaved`；其余 → `failed`。Secret 输入后立即清空内存副本（成功保存后），不写日志、不设 `textContentType`（沿用现状）。
- 开发者凭据表单的脚注给回调地址 `WhoopSession.redirectURI`（可选中复制）；`oneTap` 时整个表单不出现。
- 健康理由列表用平常话，不列 HealthKit 类型名；「Allow Access」→ `requestHealthAccess()` 之后刷新状态。
- 地区缺省项写「Match this iPhone (United States)」一类解析结果（`LifeTableRegion.resolve(settings: ProfileSettings(), locale: .current)`）。
- 引导中途被杀：下次从 `tour` 起，但各步显示已完成的状态（已连接、已请求），主按钮变 Continue。
- `finish()` 只调一次 `completeOnboarding()`（`isFinishing` 期间忽略再点）。
- 价值说明页的示例场景用 `SceneView(parameters: SceneSamples.parameters(...), context: .widget(.systemMedium))`（静态），角标 `onboarding.tour.example`。

**测试清单**
- `流程：tour → whoop → health → profile → notifications → trial → finale（无步数写入）`
- `流程：检测到 WHOOP 步数写入时 profile 之后插 whoopWrites`
- `流程：已放行（试用中 / 已解锁）时没有 trial 步；权益未判定时有`
- `模型：back 在第一步是空操作；advance 在 finale 是空操作`
- `主按钮：whoop 步未连 → connect、已连 → next；health 步未请求 → allowHealth、已请求 → next；trial 步 trialAvailable → startTrial、试用用过 → unlock`
- `Not Now：tour 与 finale 没有，其余各步有`
- `模型：finish 只调用一次 completeOnboarding（连点两次）`
- `模型：从中间一步启动（DEBUG -DVStep）按给定步开始`
- `连接映射：needsReauthorization → cancelled；http(401) → rejected(401)；存凭据抛错 → credentialsNotSaved；其他 → failed；成功 → connected`
- `凭据表单：Client ID 空白不可提交；Secret 空按公共客户端保存（端口收到空串）`
- `oneTap：showsCredentialForm 为 false，connect 直接调端口`
- `已连接后 editCredentials 才重新显示表单`
- `健康：请求后 requested 变 true；端口给 nil → 不支持`
- `通知步：Allow → requestNotificationAuthorization 一次；Not Now → deferNotificationAuthorization 一次、不申请`
- `价值说明：三页各有示例场景参数（SceneSamples），无数字的标题键`
- UI：`OnboardingFlowTests.freshInstallReachesSceneWithTrial`（fresh：tour ×3 → 填假 Client ID → Connect（桩授权）→ Allow Access（桩）→ Continue → Not Now → Start Free Trial（脚本购买）→ Get Started → 场景画布标识符可见、无锁定叠层）

**变异验证**
1. `showsTrial` 在权益 nil 时为 false → 「权益未判定时有」红。
2. 结果映射把 `http` 当 `cancelled` → 映射测试红。
3. `finish` 不防重入 → 连点测试红。

**提交信息**：`feat(onboarding): 引导重建——价值说明三页、WHOOP 连接步（开发者凭据 / 一键登录可替换）、健康授权理由、档案与地区、通知、试用步、收尾`

---

### Task 6：设置外壳、连接与档案（车道 B）

**目标**：第 3.4 节的设置根与 Connections、You 两块；换设备日期（承接清单）；跨源提示。

**Files**
- `Sources/AppCore/HardwareChangeDay.swift`；`Tests/AppCoreTests/HardwareChangeDayTests.swift`
- `Sources/AppPresentation/Settings/`：`ProfileSettingsModel.swift`、`HardwareChangeList.swift`、`CrossSourceNotice.swift`、`WhoopDisconnectModel.swift`、`VO2CalibrationMessage.swift`
- `App/Settings/`：`SettingsScreen.swift`（重建根）、`WhoopSettingsPage.swift`（嵌 T5 `WhoopConnectView`）、`WhoopDisconnectDialog.swift`、`HealthSettingsSection.swift`（嵌 T5 `HealthAccessView`）、`CrossSourceNoticeRow.swift`、`ProfileSettingsPage.swift`、`ProfileFactsView.swift`（填桩）、`RegionPicker.swift`（填桩）、`VO2CalibrationRow.swift`、`SleepRHRReferenceRow.swift`、`HardwareChangesPage.swift`；删 `WhoopConnectionSection.swift`、`HealthSection.swift`、`ProfileSection.swift`
- `Tests/AppPresentationTests/ProfileSettingsModelTests.swift`、`HardwareChangeListTests.swift`、`CrossSourceNoticeTests.swift`、`WhoopDisconnectModelTests.swift`

**Interfaces**

Consumes：`SettingsPort`、`HealthAccessPort`、`WhoopConnectionPort`；`ProfileSettings`、`ProfileSettingsEditor`、`VO2CalibrationOutcome`、`LifeTable.bundledRegions`、`LifeTableRegion.resolve`、`CrossSourceRHRStatus`、`AgeParameters.Metric.VO2Max.clampRange`、`AppCoreConstants.Settings.sleepRHRReferenceRange`。

Produces：
```swift
public struct HardwareChangeDay: Sendable, Hashable, Comparable { public let year: Int; public let month: Int; public let day: Int
    public func instant(calendar: Calendar) -> Date                         // 当地当天 12:00
    public init(instant: Date, calendar: Calendar)
    public static func adding(_ day: HardwareChangeDay, to settings: ProfileSettings, calendar: Calendar) -> ProfileSettings   // 同日不重复
    public static func removing(_ day: HardwareChangeDay, from settings: ProfileSettings, calendar: Calendar) -> ProfileSettings
}
public enum CrossSourceNotice { public static func shows(_ status: CrossSourceRHRStatus?) -> Bool }
@Observable @MainActor public final class ProfileSettingsModel { /* 训练者、地区、VO2、RHR 参照、换设备日；每个写入都经 port.updateProfileSettings 一次 */ }
@Observable @MainActor public final class WhoopDisconnectModel {
    public enum Result: Sendable, Equatable { case disconnected(WhoopDisconnectMode), incomplete }
    public private(set) var result: Result?; public private(set) var isWorking: Bool
    public init(port: any WhoopConnectionPort); public func disconnect(_ mode: WhoopDisconnectMode) async
}
```

**规则**
- 设置根只放节与导航入口，第 3.4 节顺序；T7、T8 往里加的行由同车道后续任务补（本任务先放 About / Data 的导航入口指向现有页）。
- WHOOP 页：状态行、重连（嵌 `WhoopConnectView`）、Disconnect… → `confirmationDialog` 两个破坏性选项 + 取消，说明文字兑现隐私政策两句（断开即删手机上的凭据；可选同时删 WHOOP 数据，会话与实验记录保留）。失败提示「没删干净，下次打开 app 会接着删」。
- 跨源提示只在 `isInconsistent` 时出现，定性（R-P6-14），链接到方法页的数据来源一节。
- 换设备：`DatePicker(.date, in: ...today)`；列表降序；左滑删；脚注写更换后约 17 夜急性提醒暂停、约 29 夜皮温通道恢复、14 个合格夜后决策带重建（承接清单原话的英文版；设置页允许数字）。
- VO2 / RHR 的校验与四种结果沿用 `ProfileSettingsEditor`，提示改为枚举 → 键。

**测试清单**
- `换设备日：当地日 → 当天 12:00；由时刻读回同一日（UTC−5、UTC+8、UTC+13）`
- `换设备日：夏令时切换当天仍是 12:00（America/New_York 3 月、11 月）`
- `换设备日：同一当地日加两次只存一条；删除只删那一天；显示降序`
- `换设备日：模型拒绝晚于今天的日期`
- `换设备日：每次增删恰好调用一次 updateProfileSettings`
- `跨源提示：isInconsistent → 显示；一致或 nil → 不显示`
- `断开：两种方式各调用一次 disconnectWhoop(mode:)；抛错 → incomplete；进行中重复点不再调用`
- `VO2：saved / savedWithoutOffset / cleared / outOfRange 四种提示；outOfRange 回填原值`
- `RHR 参照：越界拒绝并回填；清空 → 恢复默认`
- `地区：选择写 lifeTableRegion；「跟随设备」写 nil；缺省项显示解析出的区域`
- `训练者开关写 isRegularlyTrained`
- `档案事实：没读过 → notRead；读过没填 → missing；有值 → 显示（性别、出生年份、经期建模说明）`
- `设置根：锁定时仍能构造全部节（不依赖权益）`
- `目录：settings.* 键齐全`（通用测试覆盖）
- `legacy 清单：本任务删掉的三个旧文件已从清单移除`（通用测试覆盖）

**变异验证**
1. 存当地午夜而不是 12:00 → 第一条红。
2. 同日允许重复 → 第三条红。
3. 跨源提示在 nil 时显示 → 第六条红。

**提交信息**：`feat(settings): 设置根重建、WHOOP 页（断开的两种方式）、健康与跨源不一致提示、档案页（换设备日期、VO2 校准、地区、RHR 参照）`

---

### Task 7：通知、画面与专注、关于（车道 B）

**目标**：R-P6-10 的两个开关层级；个人实验开关；节奏表的逻辑迁入模型；关于（语言、隐私政策、版本、方法入口）。

**Files**
- `Sources/AppCore/AppCoreConstants+Screen.swift`（`Links.privacyPolicy`：Roger 发布的公开隐私政策地址；发布前为现有地址，见 `whoop-developer-app` 记录）
- `Sources/AppPresentation/Settings/`：`NotificationSettingsModel.swift`、`AlertLayerToggles.swift`、`SceneFocusSettingsModel.swift`、`RhythmTableModel.swift`
- `App/Settings/`：`NotificationSettingsSection.swift`、`NotificationPermissionRow.swift`（填桩）、`AlertLayersPage.swift`、`SceneFocusSection.swift`（重建）、`RhythmSettingsScreen.swift`（字换键、逻辑经模型）、`AboutSection.swift`、`LanguageRow.swift`；删 `NotificationSection.swift`
- `Tests/AppPresentationTests/NotificationSettingsModelTests.swift`、`AlertLayerTogglesTests.swift`、`SceneFocusSettingsModelTests.swift`、`RhythmTableModelTests.swift`

**Interfaces**

Consumes：`SettingsPort`、`NotificationPermissionPort`；`NotificationConsent`、`NotificationLayer`、`RhythmOverrides`、`AppCoreConstants.Settings.readingMinutesRange` / `walkingMinutesRange`、`SceneVocabulary.slopeWord`。

Produces：
```swift
public enum AlertLayerToggles {
    public static func strainAlertsOn(_ preferences: AppPreferences) -> Bool                    // !defersAcuteAlertsToWhoop
    public static func setStrainAlerts(_ on: Bool, in preferences: inout AppPreferences)
    public static func toggled(_ layer: NotificationLayer, on: Bool, in layers: Set<NotificationLayer>) -> Set<NotificationLayer>
}
@Observable @MainActor public final class NotificationSettingsModel {
    public private(set) var permission: NotificationPermission?
    public var action: NotificationConsent.SettingsAction? { get }
    public init(settings: any SettingsPort, permission: any NotificationPermissionPort)
    public func load() async; public func requestPermission() async
}
```

**规则**
- Strain Alerts 开关只改 `defersAcuteAlertsToWhoop`；Alert Layers (Advanced) 三个开关只改 readiness；两者互不写对方。脚注：前者「关掉后由 WHOOP 自己的提醒负责，周日小结照常」；后者「用于校准，缺省全开；删除 WHOOP 数据时复位，因为它是按那份数据调的」。
- 个人实验开关写 `experimentEnabled`，脚注一句 + 链到方法页的实验一节（R-P6-21）。
- 语言行显示当前语言的本地名（`AppLanguage.current`），点按开 `UIApplication.openSettingsURLString`；脚注「DualVitals 跟随 iPhone 的语言，可在系统设置里单独为它改」。
- 版本行：`CFBundleShortVersionString (CFBundleVersion)`。

**测试清单**
- `负荷提醒：defers false → 开；拨关写 defers true；拨开写 false`
- `负荷提醒开关不碰 readiness；高级层开关不碰 defers`
- `高级层：逐层开关写 updateNotificationReadiness；三层全关允许`
- `通知权限：notDetermined → request；denied → openSystemSettings；allowed → nil；request 后重读权限`
- `实验开关写 experimentEnabled`
- `节奏表：改读段只改读段、改走动只改走动；越界钳到设置范围；恢复默认删那一档的覆盖`
- `节奏表：显示值 = 覆盖或规格默认`
- `隐藏年龄行、自评开关各写对应偏好`
- `语言行：en → English、zh-Hans → 简体中文（本地名，不随界面语言变）`

**变异验证**
1. 负荷提醒开关不取反 → 第一条红。
2. 负荷提醒同时关掉 readiness.acute → 第二条红。

**提交信息**：`feat(settings): 通知设置（负荷提醒与高级检测层）、画面与专注（个人实验开关、节奏表）、关于（语言、隐私政策、版本）`

---

### Task 8：数据与删除（车道 B）

**目标**：导出 / 导入 / journal / 诊断 / 删除全部，错误映射迁入模型并有单测；锁定时可用（R-P6-9）。

**Files**
- `Sources/AppPresentation/Data/`：`BackupModel.swift`、`BackupFailure.swift`、`ImportReport.swift`、`JournalImportModel.swift`、`DiagnosticsModel.swift`、`DeleteAllModel.swift`
- `App/Settings/`：`DataPage.swift`、`PassphraseSheet.swift`（字换键）、`PassphraseRequest.swift`（标题枚举化）、`DiagnosticsSheet.swift`（预览 + `ShareLink`）、`DeleteAllSection.swift`；删 `DataSection.swift`、`DataRightsSection.swift`
- `Tests/AppPresentationTests/BackupModelTests.swift`、`JournalImportModelTests.swift`、`DiagnosticsModelTests.swift`、`DeleteAllModelTests.swift`；`UITests/DeleteAllDataTests.swift`

**Interfaces**

Consumes：`DataRightsPort`；`ExportError`、`PipelineMaintenanceRefusal`、`JournalCSVError`、`ImportSummary`、`AppStateRestore`、`JournalImportParse`。

Produces：
```swift
public enum BackupFailure: Sendable, Equatable { case wrongPassphrase, corrupted, unsupportedVersion, erasurePending, pipelinesBusy, other }
public struct ImportReport: Sendable, Equatable { public let summary: ImportSummary; public let restoredSettings: Int?   // nil = 旧备份
}
@Observable @MainActor public final class DeleteAllModel {
    public enum Phase: Sendable, Equatable { case idle, confirming, deleting, done, incomplete }
    public private(set) var phase: Phase
    public init(port: any DataRightsPort)
    public func requestDelete(); public func cancel(); public func confirm() async
}
@Observable @MainActor public final class DiagnosticsModel {
    public private(set) var report: String?; public private(set) var isGenerating: Bool
    public init(port: any DataRightsPort); public func generate() async; public func discard()
}
```

**规则**
- 导出只在点按时生成；导出文件经 `ShareLink` 分享；口令两次一致才可提交。
- 诊断只在点「Share Diagnostics」时生成（`generate()`），先在页里预览全文（等宽、可选中、可滚动），再由本人点分享；关掉即丢弃（`discard()`）。不自动上传、不在后台生成。
- 删除：`requestDelete()` 只进 `confirming`；`confirm()` 才调端口一次；成功后根路由回引导（由 `onboardingCompleted` 驱动，不在模型里导航）；失败 `incomplete`。说明文字列清：删什么（库、设置、WHOOP 凭据、导出过的备份文件）、不删什么（Apple 健康、WHOOP 账户、App Store 购买，可恢复）。
- 删除 WHOOP 数据的入口在 WHOOP 页（T6），这里不重复。

**测试清单**
- `导出：口令不一致不可提交；成功给出文件 URL；ExportError 各自映射`
- `导入：wrongPassphrase / corrupted / unsupportedVersion / erasurePending / pipelinesBusy / 其他 → 六种失败`
- `导入报告：appState nil → restoredSettings nil（旧备份）；有 → 恢复项数`
- `journal：missingColumns 带列名；empty；成功计数（新增、更新、未变、跳过五问以外、坏行）`
- `journal：维护被拒两种原因映射`
- `诊断：init 与 load 都不生成；generate 调用一次端口；生成中再点不重复；discard 清空`
- `删除：requestDelete 不调端口；cancel 回 idle；confirm 调一次；抛错 → incomplete；成功 → done`
- `删除：deleting 中再 confirm 不重复调用`
- `目录：删除说明里不出现禁用词`（通用覆盖）
- UI：`DeleteAllDataTests.deleteAllReturnsToOnboarding`（unlocked → 设置 → Data → Delete All Data → 确认 → 价值说明第一页）
- UI：`lockedUserCanReachDataRights`（lockedExpired → 叠层的 Settings → Data 页可见、Delete 按钮可用）

**变异验证**
1. `requestDelete` 直接调端口 → 「不调端口」红。
2. 诊断在 `init` 里生成 → 「不生成」红。
3. `pipelinesBusy` 映射成 `other` → 导入映射红。

**提交信息**：`feat(data-rights): 数据页重建——加密导出与导入、journal 导入、诊断先预览后分享、删除全部数据（锁定时照常可用）`

---

### Task 9：场景屏重建（车道 C）

**目标**：R-P6-6 美术接缝；R-P6-22 叠层；R-P6-23 未判定；锁定接线（T4 的 `LockedOverlay` / `PaywallSheet`）；首跑状态；通知落点卡片（R-P6-12）。

**Files**
- `Sources/SceneRendering/`：`LimbClock.swift`（由 AppCore `KeyframeClock` 迁入，常量随迁：`SceneRenderingConstants+Animation.swift`）、`SceneSchedule.swift`（`TimelineSchedule`：快照的 `SceneTimelineBuilder.entries` 时刻 ∪ 每 60 s）、`PlaceholderRenderer.swift` 与相关视图（`animatesLimbs` 时自己用 `TimelineView(.animation(minimumInterval:))` 驱动相位与走动段位移）；`Tests/SceneRenderingTests/LimbClockTests.swift`、`SceneScheduleTests.swift`
- `Sources/AppCore/`：`SceneScreenFrame.swift`（去掉 `animatesLimbs`，相位恒 0）、删 `KeyframeClock.swift` 与 `AppCoreConstants.Animation`、`NotificationLanding.swift`（补全）、`NotificationLandingResolver.swift`；`AppCoreConstants+Notification.swift`（「有用 / 无关」动作标题改 `LocalizedCopy`）
- `Sources/AppPresentation/Scene/`：`SceneScreenModel.swift`、`SceneChrome.swift`、`SceneChromeInputs.swift`、`SceneChromeState.swift`、`SetupPrompt.swift`、`FirstRunStatus.swift`、`SceneNotice.swift`
- `App/Screens/`：`SceneScreen.swift`（重建）、`SceneChromeLine.swift`、`SettingsButton.swift`、`NotificationLandingCard.swift`（填桩）、`BottomLinks.swift`、`FigureHitArea.swift`、`AgeLineOverlay.swift`（字换键）；删 `App/Screens/SceneScreenModel.swift`
- `App/Ports/AppEnvironment+ScenePort.swift`（`pendingLanding` 实现 + `receiveNotificationTap(id:)`）、`App/Adapters/NotificationResponseAdapter.swift`（默认动作 → `receiveNotificationTap`；动作标题取 `LocalizedCopy`）
- `Tests/AppCoreTests/SceneScreenFrameTests.swift`（改）、`NotificationLandingResolverTests.swift`；`Tests/AppPresentationTests/SceneChromeTests.swift`、`SceneScreenModelTests.swift`

**Interfaces**

Consumes：`ScenePort`、`FocusPort`、`EntitlementPort`、`WhoopConnectionPort`、`HealthAccessPort`、`SettingsPort`；`GestureArbiter`、`TapKind`、`SceneSnapshotCodec`、`SceneTimelineBuilder`、`NotificationCopy.render(_:language:)`、`NotificationRecord`、T4 `LockPresentation`。

Produces：
```swift
// SceneRendering
public enum LimbClock { public static func phase(at: Date, posture: Posture, spirit: Spirit) -> Double }   // 与原 KeyframeClock 逐位相同
public struct SceneSchedule: TimelineSchedule { public init(snapshot: SceneSnapshot?) }
// AppCore
extension SceneScreenFrame {
    public static func parameters(snapshot: SceneSnapshot, at: Date, pendingReadingStart: Bool) -> SceneParameters
    public static func noDataParameters(at: Date, session: FocusSessionState?, pendingReadingStart: Bool) -> SceneParameters
}
public enum NotificationLandingResolver {
    /// 急性与周报的 id → 送出时记下的那条记录，按 language 重新渲染（与预约时同一个 `NotificationCopy.render`）；走动 id、未知 id → nil。
    public static func landing(notificationID: String, records: [NotificationRecord], language: CopyLanguage) -> NotificationLanding?
}
// AppPresentation
public enum SetupPrompt: Sendable, Equatable { case reconnectWhoop, connectWhoop, completeProfileInHealth }
public enum FirstRunStatus: Sendable, Equatable { case fetchingHistory, waitingForFirstScore }
public enum SceneNotice: Sendable, Equatable { case startFailed, endFailed, ratingNotSaved }
public struct SceneChromeInputs: Sendable, Equatable {
    public var entitlement: EntitlementState?; public var cachedEntitlement: EntitlementState?; public var now: Date
    public var pendingStart: Bool; public var notice: SceneNotice?
    public var whoopState: WhoopConnectionState; public var needsProfile: Bool
    public var backfillPhase: BackfillProgress.Phase?; public var hasSnapshot: Bool; public var subtitle: String
}
public enum SceneChromeState: Sendable, Equatable {
    case pendingEntitlement(drawsLastScene: Bool), locked(LockReason), pendingStart, notice(SceneNotice), setup(SetupPrompt)
    case trialEndingSoon, firstRun(FirstRunStatus), subtitle(String), empty
}
public enum SceneChrome { public static func resolve(_ inputs: SceneChromeInputs) -> SceneChromeState }
@Observable @MainActor public final class SceneScreenModel {
    public private(set) var snapshot: SceneSnapshot?; public private(set) var session: FocusSessionState?
    public private(set) var chrome: SceneChromeState; public private(set) var landing: NotificationLanding?
    public private(set) var ageLineVisibleUntil: Date?; public var endSheet: SessionEndSummary?
    public var paywallRequested: Bool
    public func load() async
    public func parameters(at: Date) -> SceneParameters            // 语义参数，相位恒 0
    public func tap(_ kind: TapKind, onFigure: Bool) async
    public func start(_ kind: FocusKind) async; public func endSession() async; public func rate(_ rating: SelfRating) async
    public func landingFeedback(useful: Bool) async; public func dismissLanding()
}
```

**规则**
- **接缝**：`SceneScreen` 用 `TimelineView(SceneSchedule(snapshot:))` 取 `model.parameters(at:)`，交 `SceneView(parameters:, context: .appScreen(focusTimer:))`；app target 里不再出现 `keyframePhase`、`LimbClock`、`TimelineView(.animation`（收口闸 grep）。占位渲染器在 `context.animatesLimbs` 时自驱动；Reduce Motion 已由 `resolved(reduceMotion:)` 关掉。组件路径（`animatesLimbs: false`）逐位不变。
- 叠层按第 3.3 节表；`locked` 与 `pendingEntitlement(drawsLastScene: false)` 时 `parameters(at:)` 给 `SceneScreenFrame.noDataParameters`（绝不画上次的场景）。锁定时单击场景 → `paywallRequested = true`（打开 `PaywallSheet(entryPoint: .sceneTap)`），不调 `GestureArbiter`、不开会话；`pendingEntitlement` 时点按是空操作。
- 试用最后 24 小时（Q5 推荐缺省）：`entitlement == .trialActive(until:)` 且 `until − now < 86 400 s` → `trialEndingSoon`，位于 setup 之下、首跑之上；Q5 若取 (a)，删这一档与它的测试。
- 首跑：`backfillPhase ∈ {whoop, health, replay}` → `fetchingHistory`；无快照、WHOOP 已连、回填 `completed` / `notNeeded` / nil → `waitingForFirstScore`。
- 落点：`receiveNotificationTap(id:)` 读 `notificationSent` 事件、经 resolver 设 `pendingLanding`；模型 `load()` 取走（`consumeLanding()`）；有用 / 无关 → `recordNotificationFeedback` 一次后收起；关闭不记。锁定时不显示（落点留到解锁后的下一次 `load` 也不要——直接丢弃）。
- 浮动控件（设置按钮、会话面板）用 `FloatingGlassControl`，同一 `GlassEffectContainer`。
- 每 60 s 重读快照与 `sceneRevision` 变化重读（现有行为）保留在模型里。

**测试清单**
- `LimbClock 与迁移前的 KeyframeClock 黄金值逐位相同（五种姿态 × 四档精神头 × 三个时刻）`
- `SceneSchedule：给出快照全部转换时刻与其间每分钟；无快照只有每分钟`
- `占位渲染器：appScreen + animatesLimbs 时由自身驱动（context 标志）；Reduce Motion 下 resolved 后不驱动`
- `SceneScreenFrame：相位恒 0；待开始读书时姿态为走路（原有断言迁移）`
- `落点：weekly.<周序号> 与 acute.<周期号> 解析出记录，两种语言的标题正文与 NotificationCopy.render 逐字相同`
- `落点：focus.walk.* 与未知 id → nil；同 id 多条取最后一条`
- `叠层：未判定 → pendingEntitlement（即使 WHOOP 未连）；缓存锁定或无缓存 → drawsLastScene false，缓存放行 → true`
- `叠层：锁定压过一切（待开始、提示、设置、首跑、字幕都在时仍是 locked）`
- `叠层：待开始 > 提示 > 设置 > 试用将尽 > 首跑 > 字幕 > 空，逐对表驱动`
- `试用将尽：剩 23 h 59 min → trialEndingSoon；剩 24 h → 不出；unlocked → 不出`
- `叠层：需要重连 > 连接 > 去健康 app 填档案`
- `首跑：回填三个进行中阶段 → fetchingHistory；完成且无快照 → waitingForFirstScore；有快照不出首跑`
- `模型：锁定时单击场景 → paywallRequested、不调 startFocus`
- `模型：未判定时单击、双击都是空操作`
- `模型：开始失败 → notice(startFailed)，3 秒后清（注入时钟）`
- `模型：sceneRevision 变化触发重读快照`
- `模型：落点有用 / 无关各记一次反馈并收起；关闭不记；锁定时落点被丢弃`
- `模型：隐藏年龄行时点小人不显示年龄行`
- `通知动作标题两种语言（有用 / 无关）来自 LocalizedCopy`

**变异验证**
1. 叠层让设置提示压过锁定 → 「锁定压过一切」红。
2. `SceneScreenFrame` 仍算相位 → 「相位恒 0」红。
3. 关闭落点也记反馈 → 落点测试红。
4. `LimbClock` 常量搬错一位 → 黄金值红。

**提交信息**：`feat(scene): 场景屏重建——肢体动画时钟下沉到渲染层（美术接缝）、叠层优先级与首跑状态、锁定时点场景开付费墙、通知落点卡片`

---

### Task 10：专注会话 UI 与分段自评（车道 C）

**目标**：第 3.3 节会话部分；R-P6-11 三个分段自评入口；结束弹层重建。

**Files**
- `Sources/AppCore/`：`SegmentRatingTarget.swift`、`FocusIntentExecution.swift`（加 `rateSegment`）、`NotificationPlan.swift`（走动通知带 `walkCategoryID`）、`AppCoreConstants.swift` / `+Notification.swift`（`walkCategoryID`、`walkRateActionIDPrefix`）
- `Shared/Intents/RateSegmentIntent.swift`、`Shared/Localizable.xcstrings`（intent 标题与描述，句子键）
- `App/Intents/FocusIntentHandler.swift`（`rateSegment`）、`App/Adapters/NotificationResponseAdapter.swift`（注册 `notification.walk` 类别：五个后台动作，标题 `SceneVocabulary.selfRatingWord`；收到 → `FocusIntentHandler.rateSegment`）
- `App/Focus/`：`SessionPanel.swift`（由 Screens 迁入重建）、`SegmentRatingStrip.swift`（填桩）、`SessionEndSheet.swift`、`RatingFaces.swift`（词与符号取 `SceneVocabulary` / `SceneSymbols`）；删 `App/Screens/` 下三个旧文件
- `Sources/AppPresentation/Focus/`：`FocusPanelState.swift`、`SegmentRatingPrompt.swift`
- `Sources/WidgetCore/FocusActivityPresentation.swift`（`segmentRatingTarget: Date?` = 走动段时刚结束读段的终点）；`Widget/LiveActivity/FocusActivityDetail.swift`、`FocusActivityLockScreenView.swift`、新 `SegmentRatingButtonsView.swift`
- `Tests/AppCoreTests/SegmentRatingTargetTests.swift`、`FocusIntentExecutionTests.swift`（加）、`NotificationPlanTests.swift`（加）；`Tests/WidgetCoreTests/FocusActivityPresentationTests.swift`（加）；`Tests/AppPresentationTests/FocusPanelStateTests.swift`；`UITests/FocusSessionTests.swift`

**Interfaces**

Consumes：`FocusPort`、`FocusSessionState.plannedSegments`、`SegmentKind`、`SessionProgress`、`SessionEndSummary`、`RatingPromptMemory`、`ExperimentUnit.readingIndex`（0 起、只数读段）、`NotificationPlan` 的 id 形状 `focus.walk.<会话 UUID>.<k>`。

Produces：
```swift
public enum SegmentRatingTarget {
    /// 读段终点对上 plannedSegments 里第 k 个读段的终点（±1 s）→ k；否则 nil。
    public static func readingIndex(in state: FocusSessionState, readingEnd: Date) -> Int?
    /// 走动通知 id → （会话号, 读段序号）：走动段 k 紧跟读段 k。
    public static func walkPrompt(notificationID: String) -> (sessionID: UUID, readingIndex: Int)?
    public static func actionID(for rating: SelfRating) -> String
    public static func rating(fromActionID: String) -> SelfRating?
}
extension FocusIntentExecution { public func rateSegment(sessionID: UUID, readingEnd: Date, rating value: Int) async throws -> RateOutcome }
struct RateSegmentIntent: LiveActivityIntent {   // Shared；执行体只在 DUALVITALS_APP
    @Parameter var sessionID: String; @Parameter var readingEnd: Date; @Parameter var rating: Int
}
public struct FocusPanelState: Sendable, Equatable {
    public let progress: SessionProgress; public let bucket: ProgressBucket; public let segmentRating: SegmentRatingPrompt?
    public static func make(session: FocusSessionState, at: Date) -> FocusPanelState?
}
public struct SegmentRatingPrompt: Sendable, Equatable { public let sessionID: UUID; public let readingIndex: Int }
```

**规则**
- 分段自评只在读书会话的**走动段**出现，对象是刚结束的读段；运动会话、读段中、收尾后都没有。app 内条点一次即本地收起（不回读是否已评）；首击为准由 `segmentRated` 保证，第二个入口的点击静默丢弃。
- 走动通知的五个动作不需要解锁、不拉起界面（后台动作）；类别在 `install()` 时按 `AppLanguage.current` 注册标题。
- Live Activity：`FocusActivityPresentation` 在 `isStale`（走动段）时给 `segmentRatingTarget`；视图放五个 `Button(intent: RateSegmentIntent(...))`，会话号取 `context.attributes.sessionID`。`LiveActivityContent` 不改。
- 结束弹层：成本句（唯一的度量，`privacySensitive`）；自评开 → 五个小人 + Skip；关 → OK；跳过记进 `RatingPromptMemory`。进度条旁白用 `ProgressBucket` 三档。
- 读段号必须与 `ExperimentUnit.readingIndex` 同源：测试用实验会话夹具（每对节奏不同、兜底截断末段）对拍。

**测试清单**
- `读段号：标准节奏第 0、1、2 个读段终点 → 0、1、2`
- `读段号：实验会话每对节奏不同（25/10、50/5 交替）仍对；兜底截断的末段终点 → 末段序号`
- `读段号：走动段中间的时刻、会话外的时刻、差 2 s → nil`
- `读段号与 ExperimentUnitService 预排单元的 readingIndex 逐个相同（同一夹具）`
- `走动 id：focus.walk.<UUID>.3 → (UUID, 3)；acute.* / weekly.* / 坏 UUID → nil`
- `动作 id 往返：五个评分 ↔ 五个动作 id；未知 id → nil`
- `rateSegment：找得到读段 → segmentRated 一次；评分越界 → invalidValue；会话不在 → noSession`
- `NotificationPlan：走动通知带 walk 类别，检测器通知仍是 feedback 类别`
- `Live Activity 呈现：读段 → nil；走动段（isStale）→ 刚结束读段的终点；收尾 → nil；运动会话 → nil`
- `面板：读段显示计时与 End、无自评条；走动段有自评条；运动段无`
- `面板：进度三档随时刻变化`
- `结束弹层：自评开 → 五个小人（词来自 SceneVocabulary）；关 → 只有 OK`
- `结束弹层：Skip 记进 RatingPromptMemory，保留期内不再补弹`
- `RatingFaces：五个都有旁白词、无数字`
- UI：`FocusSessionTests.tapSceneStartsReadingThenEndAndRate`（unlocked：单击场景 → 面板出现 → End → 弹层 → 点第四个小人 → 弹层收起）

**变异验证**
1. `walkPrompt` 把走动段 k 对到读段 k − 1 → 走动 id 与夹具对拍两条红。
2. 呈现在读段也给目标 → Live Activity 呈现测试红。
3. `readingIndex` 容差放到 60 s → 「差 2 s → nil」仍过但「走动段中间 → nil」红（容差测试要有牙：夹具里放一个 30 s 的走动段）。

**提交信息**：`feat(focus): 专注会话 UI 重建与分段自评——走动段自评条、走动提醒的五个自评动作、Live Activity 走动段按钮（RateSegmentIntent）、结束弹层`

---

### Task 11：组件锁定呈现、组件语言环境、App Shortcuts（车道 D）

**目标**：锁定在组件上说清楚；widget 的视图字与后端句同一语言；快捷指令收尾。

**Files**
- `Sources/WidgetCore/`：`SceneWidgetPlaceholder.swift`（`case locked`，`allowsFocusButton` 为 false）、`SceneWidgetEntry.swift`（`locked(at:)` 用 `.locked`）、`WidgetCopy.swift`（`locked`：「Unlock in DualVitals」/「在 DualVitals 里解锁」）、`SceneWidgetInline.swift`（锁定时 inline 文本）
- `Widget/`：`WidgetLanguage.swift`（`displayLocale`）、`SceneWidget.swift`、`LiveActivity/FocusLiveActivity.swift`（根上注入 `\.locale`）、`Views/AccessoryRectangularView.swift`、`Views/HomeSceneView.swift`、`Views/SceneCaptionView.swift`（锁定句）、`Previews/SceneWidgetPreviews.swift`（锁定预览）
- `App/Intents/DualVitalsShortcuts.swift`（`shortcutTileColor`）；`App/AppShortcuts.xcstrings`（核对不改短语）
- `Tests/WidgetCoreTests/SceneWidgetEntryTests.swift`、`WidgetCopyTests.swift`（加）

**规则**
- 锁定：线稿（`SceneWidgetPlaceholder.parameters`）+ 锁定句；没有专注按钮、不叠小人点击区；全组件 `widgetURL` 仍进 app（落锁定叠层）。accessoryInline 锁定时只有锁定句、没有天气符号。
- 语言环境：widget 与 Live Activity 根上注入 `\.locale = WidgetLanguage.current.displayLocale(region:)`（R-P6-3）。
- 快捷指令：锁定时「开始」类抛 `FocusIntentError.appUnavailable`（现有），不新增短语；瓷砖色取与 `SceneTint` 最接近的系统色。

**测试清单**
- `锁定条目：占位原因 locked、没有按钮、不许点小人`
- `锁定句两种语言、无数字、过禁用表（WidgetCopy 目录测试自动覆盖）`
- `inline：锁定时是锁定句、无符号；占位（noScene）仍是「打开 DualVitals」`
- `试用中的时间线在 trialEndsAt 换成 locked 条目（原测试改断言为 .locked）`
- `WidgetLanguage.displayLocale 与 AppLanguage 同规则（同一组首选语言同一结果）`
- `快捷指令短语与目录一一对应（XcodeCatalogTests 原有）`

**变异验证**
1. 锁定条目仍用 `.noScene` → 第一条红。
2. 锁定时保留专注按钮 → 第一条红。

**提交信息**：`feat(widget): 组件锁定呈现（线稿 + 解锁说明、无按钮）、组件与实时活动的语言环境、App Shortcuts 瓷砖色`

---

### Task 12：方法页与实验三态（车道 E）

**目标**：R-P6-13；方法页重建（页头、目录、免责）；实验状态读取器。

**Files**
- `Sources/AppCore/`：`ExperimentDisplay.swift`（补全）、`ExperimentFactorDisplay.swift`、`ExperimentDisplayBuilder.swift`、`ExperimentStatusReader.swift`、`ExperimentCopy.swift`（`LocalizedCopy` 目录；方法页口径，statistics 表不查）
- `App/Ports/AppEnvironment+ExperimentStatusPort.swift`（实现）
- `Sources/AppPresentation/Methods/MethodsModel.swift`
- `App/Methods/`：`MethodsScreen.swift`（由 Settings 迁入重建）、`ExperimentStatusSection.swift`（填桩）、`Disclaimer.swift`（迁入）
- `Tests/AppCoreTests/ExperimentDisplayBuilderTests.swift`、`ExperimentStatusReaderTests.swift`、`ExperimentCopyTests.swift`；`Tests/AppPresentationTests/MethodsModelTests.swift`

**Interfaces**

Consumes：`experimentAnalysis` 事件（`AppCoreConstants.ExperimentData.analysisEventKind`，`ExperimentCodec` 解码 `ExperimentAnalysis`）、`ExperimentLifecycleState.load`（`lifecycleDefaultsKey`）、`OutcomeAnalysis.states` / `.decaying`、`FactorState`、`FactorMode`、`ExperimentLifecycleState.concludedAt`、`AppPreferences.experimentEnabled`、`MethodsContent`。

Produces：
```swift
public struct ExperimentDisplay: Sendable, Equatable {
    public enum Availability: Sendable, Equatable { case off, notStarted, running, unavailable }
    public let availability: Availability
    public let factors: [ExperimentFactorDisplay]          // ExperimentFactor.allCases 顺序
    public let analyzedAt: Date?
}
public struct ExperimentFactorDisplay: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        case observing(n: Int, needed: Int), helps, noDifferenceOrHarm
        case settled(FactorMode, since: Date?)             // fixedHigh / fixedLow
        case backToTable(since: Date?)                      // tableDefault
    }
    public let factor: ExperimentFactor; public let status: Status; public let recentlyWeakening: Bool
}
public enum ExperimentDisplayBuilder {
    public static func build(analysis: ExperimentAnalysis?, lifecycle: ExperimentLifecycleState, enabled: Bool) -> ExperimentDisplay
}
public struct ExperimentStatusReader: Sendable {
    public init(store: VitalsStore, defaults: SharedDefaults)
    public func read(enabled: Bool) async -> ExperimentDisplay
}
```

**规则**
- 模式优先于三态：`fixedHigh` / `fixedLow` → `settled`；`tableDefault` → `backToTable`；`randomized` → 取最新分析 `rating.states[factor]`（缺键按 `observing(0, 60)`）。
- `enabled == false`：`availability = .off`，但已定案的因子照样显示结论。没有分析事件 → `notStarted`；最新事件解不开 → `unavailable`（记日志，不崩）。
- 衰减：`rating.decaying[factor] == true` → `recentlyWeakening`（「近 4 周减弱」）。
- 文案：三态原话（规格 9.3）两种语言；因子名「走动段长短」「读段长短」；定案显示赢家（多动 = 10 分钟走动 / 25 分钟读段）与日期。只在方法页，统计术语允许（规格 10.6）。
- 方法页：页头与目录用视图键；正文照旧来自 `MethodsContent`；实验一节插在 `experimentPower` 主题之后；底部免责一次。

**测试清单**
- `三态：observing(12, 60) / helps / noDifferenceOrHarm 原样进显示`
- `模式优先：fixedHigh、fixedLow → settled（带定案日）；tableDefault → backToTable`
- `缺键：rating 为 nil 或 states 缺该因子 → observing(0, 60)`
- `关闭：enabled false → off，已定案因子仍显示 settled`
- `读取器：取最新一条 experimentAnalysis；没有 → notStarted；坏 JSON → unavailable`
- `读取器：生命周期从 App Group 读（缺省 initial）`
- `衰减：decaying true → recentlyWeakening`
- `ExperimentCopy：两种语言齐全、过 wellness 表、数字只在 {n}/{needed} 占位符`
- `方法页模型：章节顺序 = MethodsContent.sections，实验一节在 experimentPower 之后`
- `方法页模型：语言切换只影响渲染（注入 CopyLanguage）`

**变异验证**
1. `helps` 与 `noDifferenceOrHarm` 对调 → 第一条红。
2. 模式不优先（定案后仍显示三态）→ 第二条红。

**提交信息**：`feat(methods): 方法页重建与个人实验三态（读最新周分析、定案与回表、衰减提示）`

---

### Task 13：本地化收口与无障碍巡检（五条车道合并之后）

**目标**：中英文全量复核；截图巡览与无障碍审计；实机清单追加。

**Files**
- `Shared/Localizable.xcstrings`（英文按第 1 节文案标准过一遍：大小写、语气、禁用词；中文校对：术语与后端句一致——「坡度」「精神头」「专注」「走动段」「负荷提醒」；每个改动经 `strings.py`）
- `tools/ui-strings-legacy.txt`（此时应为空；删文件）、`Tests/VitalsCoreTests/UIStringCatalogTests.swift`（断言清单文件不存在）
- `UITests/Support/ScreenshotTour.swift`、`UITests/ScreenshotTourTests.swift`、`UITests/AccessibilityAuditTests.swift`
- `docs/field-validation.md`（第 19–24 项，见第 12 节）

**规则**
- 巡览：场景屏（有快照 / 首跑 / 锁定 / 会话中走动段 / 结束弹层 / 落点卡片）、引导八步、付费墙、设置根与各子页、方法页；× en、zh-Hans、伪语言 × 浅、深 × 默认、AX3；截图附件命名 `<屏>_<语言>_<深浅>_<字号>`。
- 审计：`performAccessibilityAudit(for: .all)`；排除项只有 `AccessibilityID.sceneCanvas` 的 `.contrast`（占位美术）；其余问题一律修。
- 伪语言下任何按钮不许截断（审计的 `.textClipped` 覆盖）。

**测试清单**
- `legacy 清单已删除且没有旧文件残留中文字面量`
- UI：`AccessibilityAuditTests` 五个屏各一条
- UI：`ScreenshotTourTests.tour`（不做断言，只产出附件；失败只在屏打不开时）

**变异验证**
1. 去掉设置按钮的旁白标签 → 审计红。
2. 在某个按钮上写死 `.frame(width: 80)` → 伪语言巡览的审计 `textClipped` 红。

**提交信息**：`test(l10n-a11y): 视图字串中英全量复核、截图巡览（双语、伪语言、深浅、大字号）、无障碍审计、实机清单追加`

---

### Task 14：收口——关键流程全绿、接缝核对、发布构建无工装、文档与规格同步

**目标**：跨车道的接缝在一处验收；为收口闸准备材料。

**Files**
- `UITests/*`（四条关键流程 + 冒烟全绿；T4 的 `lockedTapOnSceneOpensPaywall` 此时应绿）
- `tools/check-release-harness.sh`（跑）
- `README.md`（测试数、UI 测试命令、本地化工具）、`docs/history/phase3-carryover.md`（UI 待做逐条勾：换设备日期、通知层开关、分段自评、分享诊断、横竖屏声明）、`docs/specs/2026-09-12-dual-wearable-health-app-design.md`（附录 A 的规格同步）

**规则（收口前自查，结果写进本计划末尾的实施记录）**
- `grep` app target：没有 `keyframePhase`、`LimbClock`、`TimelineView(.animation`；除 `AppEnvironment` 与 `App/Debug/UITest/` 外没有 `@Observable`；没有 `print(`、`try!`、`DispatchQueue`、`@Published`。
- `swift test --no-parallel` 全过；`DV_SLOW_TESTS=1` 全量全过；`xcodebuild build` 零 `warning:`（模拟器与真机 generic 各一次，真机构建原先唯一的横竖屏警告消失）；UI 测试全过。
- Release 构建过 `check-release-harness.sh`。

**提交信息**：`chore(ui-closing): 关键流程 UI 测试全绿、接缝自查、发布构建工装检查、文档与规格同步`

---

## 11. 闸口

**地基闸（T3 之后，一次）**：只问方向与结构。
1. 设计裁定总表：R-P6-2（语义键）、R-P6-10（通知开关的两层）、R-P6-12（落点卡片）、R-P6-20（引导顺序与试用位置，连同 Q1）、R-P6-21（个人实验不按受试者研究处理）请 Roger 过目；第 13 节五个开放问题要么回答、要么按推荐缺省执行。
2. 契约冻结：第 7.1 节十个端口、跨车道视图桩的 init 签名、美术接缝 R-P6-6 的形状（屏幕只给语义参数，渲染器自带时钟）。
3. 守门有牙：删一个 zh-Hans、在非清单文件写中文、在 `scene.*` 写数字，三处各红一次（控制者亲手做）。
4. 工装隔离：`fresh` 场景跑完后 App Group 容器与真钥匙串无变化；Release 构建过工装检查。

**风险名单**（只有这五个任务在各自完成后审一次；名单外实现者自测 + 控制者看一眼 diff）
- **T3**：DEBUG 工装泄进 Release 等于权益与数据隔离全部失效；UI 测试若碰到 App Group 会毁掉 Roger 真机上的数据。
- **T4**：3.1.1 披露缺一项会被拒审；锁定时放出功能（试用项、价格回退、恢复判定）都是静默的。
- **T8**：不可逆动作；确认前不许调端口；错误映射错了用户以为删干净了。
- **T9**：叠层互相遮挡、锁定被别的提示盖住、渲染接缝改坏减弱动态效果——都不报错。
- **T10**：读段号错一位会把自评写进错的实验单元，实验结论被静默污染，事后无法区分。

**收口闸（T14 之后，唯一一次跨任务审查）**：只看接缝，findings 一轮修完。
1. 权益 × 入口：锁定时场景单击、组件按钮、快捷指令、Live Activity、通知动作五个入口都不开新会话；进行中的会话可结束与自评；设置与数据权利全部可达（UI 测试 + 手工走一遍 `-DVEntitlement locked`）。
2. 根路由 × 删除 × 引导：删除全部数据之后同一进程回到引导、再走完引导进入场景（锁定或试用按 StoreKit）。
3. 语言：`-AppleLanguages (zh-Hans)` 与 `(fr, zh-Hans)` 下 app、组件、Live Activity、通知的字同一种语言。
4. 目录：legacy 清单为空、守门测试全绿、截图巡览人工过目（Roger 看图提意见的唯一环节）。
5. 美术接缝：`SceneRendererRegistry` 之外没有任何代码知道渲染实现；屏幕不算相位。
6. 裁定表逐条勾；附录 A 规格同步逐条勾；承接清单 UI 待做逐条勾。

---

## 12. 实机清单追加（`docs/field-validation.md`，T13 写入）

| # | 项 | 通过标准 | 不通过的退路 |
|---|---|---|---|
| 19 | Live Activity 走动段的五个自评按钮：锁屏不解锁能点、`RateSegmentIntent` 在 app 进程执行、写进对的读段 | 点后调试页最近事件里有该读段的 `segmentPrompt` 自评 | 只留 app 内与通知两个入口 |
| 20 | 走动提醒通知的五个动作在 iOS 26 展开态全部显示 | 长按通知看得到五个 | 通知改为点开进 app 的分段自评条 |
| 21 | StoreKit：本地配置与 TestFlight 沙盒里开始试用 → 加速时钟到期锁定 → 解锁 → 恢复；Ask to Buy 待批 | 与阶段 5 第 6 节实机项合并勾 | — |
| 22 | VoiceOver 全程（引导、场景、专注、设置、付费墙）与 AX5 字号 | 能独立完成引导与一次专注；无截断 | 逐条修 |
| 23 | Liquid Glass 控件叠在场景上（深浅、降低透明度、增强对比度）可读 | 目测 + 审计无对比度问题 | 两处浮动控件退回 `regularMaterial` |
| 24 | 按 app 设语言（设置 → DualVitals → 语言）切换后 app、组件、Live Activity 同一语言 | 与第 18 项合并勾 | — |

---

## 13. 待 Roger 定的开放问题（每个带推荐缺省；地基闸前不回答即按推荐执行）

| # | 问题 | 选项 | 推荐缺省 |
|---|---|---|---|
| Q1 | 付费墙 / 开始试用放在哪 | (a) 引导最前（R-P5-B3 原注）；(b) 连好 WHOOP 与健康之后、收尾之前；(c) 引导不出现，首次进场景才出 | **(b)**：14 天从数据真正开始流动时算；连不上 WHOOP（沙盒 10 人、审批未下）的人不先烧掉试用；审核员在引导里就看得到完整条款 |
| Q2 | 场景上要不要「长按看详情」 | (a) 不要，只有现有两处例外；(b) 长按出**定性**图例（今天的坡、天气、位置各一句读法，无数字）；(c) 长按出数字详情 | **(b)**：帮新用户学会读画，又不破无数字原则；数字深挖仍去 WHOOP / 健康（规格第 3 节非目标） |
| Q3 | 英文文案的语气 | (a) 平静、平实的教练口吻（「Take it easy today」）；(b) 温暖、带一点小人角色的俏皮 | **(a)**：与阶段 5 标准一致、FDA 口径风险最低；定稿时整体再过一遍，改的只是目录值 |
| Q4 | 没有 WHOOP 的人（含 App Review）看到什么 | (a) 只有引导的示例场景 + 审核备注附演示视频；(b) 做一个示例数据模式（写一套假快照） | **(a)**：不造数据（「永远不改数据」）；审核备注写明需要 WHOOP + Apple Watch 并附视频（owner 录） |
| Q5 | 试用快到期要不要提醒 | (a) 不提醒，设置里写到期日；(b) 最后一天在场景叠层行一句（不推送）；(c) 到期前 24 h 一条本地通知 | **(b)**：不推送、不打扰，又不让人被锁住时感到意外；T9 的叠层已按此多写一档「试用将尽」（取 (a) 时删掉它与它的测试） |

---

## 附录 A：规格同步（T14 随提交）

- 10.7 首次启动：顺序改为第 3.2 节八步（价值说明、试用步；R-P6-20）；WHOOP 授权一步按连接方式分两种画法（R-P6-7）。
- 10.6 设置页：按第 3.4 节列全（购买节、通知两层开关、个人实验开关、换设备日期、跨源提示、诊断、语言、隐私政策）；app 屏：叠层表（第 3.3 节）、锁定叠层、落点卡片。
- 10.2 / 10.6：肢体动画时钟归渲染器（R-P6-6），app 屏只按快照转换时刻与每分钟取参数。
- 10.5 自评、9.2 结局：分段自评三个入口（R-P6-11），承接清单「选择偏倚」一条标为已消除入口（偏倚是否消失看实机第 19、20 项之后的数据）。
- 7.4：点开通知的落点卡片（R-P6-12）；「有用 / 无关」多一条 app 内路径。
- 9.5 合规：R-P6-21。
- 11.8 本地化：视图字串走 String Catalog（语义键）、根视图注入 `\.locale`（R-P6-2、R-P6-3）。

## 附录 B：承接清单落点（`docs/history/phase3-carryover.md` 第五节「UI 待做」与相关条目）

| 条目 | 落点 |
|---|---|
| 设置页「换设备日期」入口 | T6（`HardwareChangeDay`、`HardwareChangesPage`） |
| 通知 readiness 切换 | T7（Alert Layers (Advanced)，R-P6-10） |
| 分段自评 | T10（R-P6-11） |
| 分享诊断 | T8（先预览后分享） |
| 横竖屏声明 | T1（`UISupportedInterfaceOrientations~ipad`，R-P6-26） |
| 实验自评的选择偏倚（方法页要写明） | T12 方法页实验一节保留说明；T10 上线后由实机数据判断是否可删 |
| 阶段 5 B 线余量：付费墙、引导试用、锁定画面、组件锁画法 | T4、T5、T9、T11 |
| 阶段 5 A 线余量：屏幕上的布局字 | T2 棘轮 + 各车道 + T13 |
| 阶段 5 C 线：分享诊断按钮 | T8 |

## 附录 C：车道 I（只戴 Apple Watch）之后的调整（2026-10-07，先于 T4–T14 提交）

本计划写于车道 I 之前（第 13 节 Q4 推荐的「需要 WHOOP + Apple Watch」已不成立：owner 2026-09-26 裁定 R-P7-I1 支持只戴 Apple Watch）。
下面几条覆盖正文里相冲突的写法；正文其余照旧。UI 设计讨论（分支 `claude/ui-design-discussion`，D-UI-1…3）目前只涉及最终美术：
最终画面由人手绘、代码只定交互；渲染器接缝 R-P6-6 不变，灰盒屏照计划做，占位渲染器以后整体换掉。

| # | 问题 | 裁定 |
|---|---|---|
| R-P6-34 | 引导的连接步（T5） | `whoop` 一步改为「夜间数据从哪来」：主按钮 **Connect WHOOP**（按 `WhoopConnectMethod` 两种画法不变，已连则 Continue）；次按钮 **Use Apple Watch Instead** → 同一步内的说明（夜里戴着 Apple Watch 睡觉、建议打开睡眠专注以读到腕温、没戴的夜按缺失——R-P7-I2）+ Continue，写 `ProfileSettings.nightSource = .appleWatch`（显式选择：之后连上 WHOOP 不自动换，R-P7-I10）。这一步没有 Not Now（两条路必选一条；设置里随时可换）。健康一步不变（组合根按生效来源申请，Apple Watch 来源自带夜间读项）。试用一步的位置不变（Q1 (b)：连接之后、收尾之前）。 |
| R-P6-35 | 设置里换夜间来源（T6；车道 I T32 缺口 ①） | Connections 最上面一行 **Night Data**：WHOOP / Apple Watch 两选一，当前值取 `WhoopConnectionPort.nightSource`（生效来源），选了写 `ProfileSettings.nightSource`（`SettingsPort.updateProfileSettings`）。改之前 `confirmationDialog` 讲清：换来源等于换设备——从下一夜起按新来源，基线重建要几周，之前的数据保留、不混用。组合根在选择变了时重算来源（库里记换来源，T32 缺口 ②）、重建、Apple Watch 时补申请夜间读项、跑一次结算（`AppEnvironment.applyNightSourceChoice`，本附录同一提交）。生效来源是 Apple Watch 时 WHOOP 页加一句脚注：连接 WHOOP 不会自动换来源，要在 Night Data 里换。 |
| R-P6-36 | 来源中立的字（T4、T5、T9、T11） | 付费墙「到期后停什么」写 nightly data sync，不写 WHOOP sync；首跑两句不点名 WHOOP（「Getting your history」/「Your first hillside arrives after tomorrow morning's data」）；场景叠层第 4 档的「需要重连 WHOOP」「连接 WHOOP」只在 `nightSource == .whoop` 时出现（Apple Watch 时只剩「去健康 app 填生日性别」）；底部入口 Open WHOOP 只在 `.whoop` 时出现，Apple Watch 时只有 Open Health（D-UI-10 起这两个入口在详情页的「数据来源」一节，规则不变）；冷启动时间线的「明早的分数」写「明早的数据」。 |
| R-P6-37 | 第 13 节 Q4 | **作废**：没有 WHOOP 的人（含审核员）走 Apple Watch 路径；审核备注写明「只有 Apple Watch 也能用，WHOOP 可选」，演示视频仍建议录（owner）。 |
| R-P6-38 | 端口 | `WhoopConnectionPort` 加 `var nightSource: NightSource { get }`（组合根现算的生效来源；`AppEnvironment.nightSource` 去掉 `@ObservationIgnored`，视图随它变）；假端口 `FakeWhoopConnectionPort.nightSource` 可改、缺省 `.whoop`。本附录同一提交，车道不再改端口协议。 |

**验证方式（2026-10-07 起）**：GitHub 的 macOS runner 起不来（`docs/progress.md` B6），云端只能编纯逻辑包——`AppPresentation`、app、widget、UI 测试都在 owner 的 Mac 上编：`tools/mac-close-out.sh --skip-replay --with-app`（`swift test` + 编 app 与 widget）。云端写完的车道先过 `swiftc -parse` 与 `tools/strings.py check`，再交 Mac；XCUITest 与截图巡览的跑法见 T13、T14（要在 Mac 上用 `xcodebuild test`，脚本另加 `--ui-tests`）。

## 实施记录（T14 收口自查，2026-10-07，云端）

T4–T12 由五条车道在各自 worktree 里写（波次 1：T4、T6、T9、T11、T12；波次 2：T5、T7、T10；波次 3：T8），控制者逐条看 diff、以 `merge:` 合入工作分支；
T13、T14 由控制者做。云端编不了 app、widget 与 `AppPresentation`（依赖 SwiftUI / SwiftData），每次合并只过了下面这些；**编译、单测、UI 测试、零警告都要在 owner 的 Mac 上
跑 `tools/mac-close-out.sh --skip-replay --ui-tests` 才算数**（附录 C「验证方式」）。

| 自查项 | 结果 |
|---|---|
| `grep` app target：`keyframePhase`、`LimbClock`、`TimelineView(.animation` | 无 |
| `@Observable` 只在 `AppEnvironment` 与 `App/Debug/UITest/` | 是 |
| `print(`、`try!`、`DispatchQueue`、`@Published`（app 与 widget） | 无 |
| 每个模块没有重名类型；`AccessibilityID` 的每个引用都有声明；没有引用已删的类型 | 过（脚本扫） |
| 改过的 Swift 文件 `swiftc -parse` | 全过 |
| `tools/strings.py check`（目录与源码一致、两种语言齐、没有旧清单） | 过 |
| VitalsCore 的目录守门（`UIStringCatalogTests`，Linux） | 过；`tools/ui-strings-legacy.txt` 已删，测试守着它不回来 |
| `swift test --no-parallel`、`DV_SLOW_TESTS=1` 全量、`xcodebuild build` 零 `warning:`、UI 测试、`check-release-harness.sh` | **待 Mac** |

UI 测试共 21 条：冒烟 3、付费墙与恢复 3、引导 3、专注 1、删除与数据 2、截图巡览 1、无障碍审计 8。Mac 第二轮起 app 零警告、
12 条功能流程全过；第三轮审计明细逐条归因后修完（`docs/progress.md` 第 5 节第 0 条），审计规则改为：Dynamic Type 整项不跑、改由源码守门
`DynamicTypeSourceGuardTests`（审计对系统默认字体样式有已知误报）；对比度不算没有元素的与屏幕底部 120 pt；文字截断不算 UIKit 画的系统字。
下面「审计偏离」一句是第一版的写法，以此为准。巡览 28 站（场景屏 7、引导八步、付费墙、设置根与九个子页、方法页两处），
缺省 en、zh-Hans × 浅色 × 默认字号；全矩阵（加伪语言、深色、AX3）用 `TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1`。审计偏离第 13 节规则的一处：场景屏的三条（场景、锁定、专注中）
不跑 Dynamic Type 一项——叠层行与会话面板按第 4 节封顶在 AX2，审计会把封顶记成问题；那里的大字号由巡览的 AX3 与实机第 46 项核对。为巡览的锚点，设置各子页加了页级标识符
（`AccessibilityID.Settings.…Screen`；指向子页的行仍叫 `…Page` 或子页名）。

合并时处理的跟进项：锁定时 Siri 回话（`FocusIntentError.locked`）；`\.locale` 只换语言、保留系统的 24 小时制等偏好（`CopyLanguage.displayLocale(preservingPreferencesOf:)`，app 与组件同一函数）；
周报「可能反效果」与方法页四态同一说法；删除全部数据没删干净时根视图弹说明（`AppEnvironment.erasureIncomplete`）；`resetAfterErasure` 清掉待落点；锁定叠层「恢复购买」没恢复到时与付费墙同一提示；
叠层胶囊直达设置子页（`SettingsScreen(route:)`）；设置加「身体年龄」开关（R-P7-33）；`tools/linux-check/run.sh` 同步 Widget、Shared、UITests、tools。

留下的（不在本计划内或要 owner 定）：跨源「偏移不寻常」要不要在设置里提示（现在只在 shifted 时提示）；预报记分卡（`ForecastScorecardCopy`）没有端口、方法页未接；方法页「Learn More」跳节；
`GestureArbiter.shouldCommitPendingStart` 生产无人用（无害）。Mac 第一次编时要留意的 API（车道报告里没把握的）：玻璃按钮样式、`GlassEffectContainer` 空白处点击穿透到场景、
自定义 `TimelineSchedule` 的隔离、`TextField(_:value:format:)` 绑 `Double?`、`confirmationDialog(presenting:)`、`ShareLink(_:item:)`；`FocusSessionTests` 点画布 (0.5, 0.2) 是否落在场景上。
