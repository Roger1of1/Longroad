# 架构

本文讲代码怎么分层、数据怎么流、哪些约束不能破。细节以[规格](specs/2026-09-12-dual-wearable-health-app-design.md)第 11 节为准，
数字与口径以规格第 15 节参数总表为准；本文只做导航，与规格冲突时以规格为准。

## 1. 总体

- **纯设备端**：没有服务器、没有账号、不接任何第三方 SDK（`ThirdPartyDependencyGuardTests` 守门）。数据从 WHOOP API v2 与 HealthKit 读进本机
  SwiftData 库，引擎在主 app 进程里跑，组件只读一张快照表。
- **两种用户，一套引擎**：Apple Watch 即可，WHOOP 可选。夜间来源二选一（`NightSource`）；Apple 的夜在 Ingestion 里组装成与 WHOOP 同形的
  周期 / 睡眠 / 恢复记录（`AppleNightAssembler`、`AppleNightlyReader`），之后的结算、引擎、报告不分来源。
  **Public release: Apple Watch only** ([public release scope](plans/2026-10-22-public-release-apple-watch-only.md), Roger,
  22–23 October 2026). The App Store build has one kind of user: Apple Watch is the only night source and WHOOP is neither visible
  nor reachable. WHOOP stays in the code, its tests and the Internal build (section 2, build variants).
- **确定性**：计算包是纯值语义，不读时钟、不用系统随机源、不依赖 SwiftData / HealthKit / os。同样的观测重放到同一天，输出逐位相同；
  这是检测器校准、实验事后分析、导入后重建与回放实验室的前提。
- **规则可审计**：没有 LLM、没有黑箱模型。每个阈值在规格第 15 节有出处；凡是会触发推送或通知的参数，改之前先预注册、在合成人群上回放
  （[阶段 7 计划](plans/2026-09-25-phase7-algorithms-and-data.md)第 6.2 节）。

## 2. 构建产物

| Xcode target（`project.yml`，xcodegen 生成工程） | 源码 | 链接的包 |
|---|---|---|
| `Longroad`（iOS app） | `App/`、`Shared/` | 除 WidgetCore、工具包以外的全部库 |
| `LongroadWidget`（WidgetKit + Live Activity） | `Widget/`、`Shared/` | 只有 Storage、SceneEngine、FocusSession、SceneRendering、VitalsCore、WidgetCore：不跑引擎、不调 WHOOP. FigureRig (the figure's pose, pure values) comes in with SceneRendering since 28 October 2026 |
| `LongroadUITests`（XCUITest） | `UITests/`、`App/Chrome/AccessibilityID.swift` | — |

**Build variants** (compile-time, never a runtime or remote switch; guideline 2.5.19). `SWIFT_ACTIVE_COMPILATION_CONDITIONS` in
`project.yml` reaches only the App and Widget targets. The App reads `LONGROAD_WHOOP` and `LONGROAD_FREE` once (`App/BuildVariant.swift`)
and passes plain `Bool`s into the composition root (`AppEnvironment.production(whoopAvailable:purchasesAvailable:)`), which hands them to
the models (`OnboardingModel`, `MethodsModel`, `SettingsSection`), to the pure night-source rule (`Ingestion.NightSourceResolution`) and
to the entitlement service (`EntitlementService.purchaseFree` when there is no purchase). The widget reads `LONGROAD_FREE` itself
(`Widget/WidgetStoreAccess.swift`, `WidgetCore.EntitlementAccess.current`), so it never depends on the App Group's access cache in a
purchase-free build.

**Release = Beta + the purchase, and nothing else differs** (Roger, 28 December 2026: "测试版总是要放到正式版上的，这是不用商量的"; D-UI-34).
`LONGROAD_FREE` says only that a build has no purchase, and those two files alone read it. What a person sees, the resources and the
Info.plists are the same in every build: the scene Home, the drawn person, the coast, the sample day, and on the Home Screen the drawn
widget (`Widget/DrawnFigure/`, small and medium) beside the painted scene's widget in the three Lock Screen sizes
(`SceneWidget.families`). `BuildVariantGuardTests.releaseIsBetaAndThePurchase` fails a setting, a resource or a reader of the flag that
parts the two builds. The classic Home is compiled in DEBUG alone (`-DVHome classic`, its default there, for the UI suite). Package code
never reads the flags. A third flag, `LONGROAD_MOTION_TEST` (17 December 2026; Internal alone),
compiles the drawn widget's touch test in (`Widget/DrawnFigure/TouchTestWidget.swift`, registered in
`Widget/LongroadWidgetBundle.swift`; since 26 December 2026, D-UI-31, in the place of a motion test and a words test): the same widget
over a made-up morning, for the simulator check and Roger's own build, so the gallery of the builds other people get shows no test
widget. It compiles the testers' tools in too, in the widget and in Settings (the diagnostic line, the stopwatch, "Widget clip (beta)"
and the figure preview); `tools/check-release-harness.sh` fails a Beta or a Release build that holds any of them. What the drawn widget
does and how: [living-widget.md](handoffs/living-widget.md).

| Configuration | Conditions | WHOOP | Purchase (trial, unlock) | Build number | What it is |
|---|---|---|---|---|---|
| Debug | `DEBUG LONGROAD_WHOOP` | yes | yes | `<commits>` | Development, UI tests. DEBUG launch arguments compose the other variants for UI tests and the screenshot tour: `-DVPublicBuild YES` (no WHOOP), `-DVFreeBuild YES` (no purchase), both together (Beta) |
| Release | (none) | no | yes | `<commits>` | **Public**, the App Store build (scheme `Longroad`, archive), the only one App Review sees. Night source fixed to Apple Watch; the WHOOP reader, authorizer, keychain credential store, traffic governor and revoke transport are not constructed (`WhoopUnavailable` placeholders); no WHOOP screen, row or wording |
| Beta | `LONGROAD_FREE` | no | no | `<commits>.2` | The public experience without any purchase, for TestFlight (scheme `Longroad Beta`; decision of 27 October 2026). Unlocked for good: no trial page, lock card, paywall, "Longroad Unlock" section, price or restore; the StoreKit purchase store is not constructed and `Transaction.updates` is not observed. Never added to an App Store version |
| Internal | `LONGROAD_WHOOP LONGROAD_FREE LONGROAD_MOTION_TEST` | yes | no | `<commits>.1` | Release + WHOOP, without the purchase, with the drawn widget's touch test: Roger's own build (scheme `Longroad Internal`; Xcode install or TestFlight internal only) and the one the widget's simulator check builds. Never submitted for App Store review |

Swift package `LongroadKit` (`Package.swift`): 16 library products, 3 executables (`lr-inspect`, `EngineReplayCLI`, `CalibrationTrialCLI`) and 21 test targets, plus the test-only `TestSupport`, the `FigureRig` target that SceneRendering brings in, and the tool targets `InspectCore`, `EngineReplayLab`, `CalibrationTrial` and `ForecastScoring` (no products of their own).

## 3. 包的分层

```mermaid
flowchart TB
  subgraph targets["Xcode targets"]
    App["App"]
    Widget["Widget"]
  end
  subgraph presentation["呈现"]
    AppPresentation
    SceneRendering
    WidgetCore
  end
  subgraph services["应用服务"]
    AppCore
  end
  subgraph orchestration["编排"]
    Ingestion
  end
  subgraph engines["计算引擎（纯值、确定性、Linux 可编）"]
    ModelEngine
    AgeEngine
    SceneEngine
    ActionEngine
    Experiment
    FocusSession
    Insights
  end
  subgraph io["数据源与存储"]
    WhoopClient
    HealthKitSource
    Storage
  end
  VitalsCore["VitalsCore（领域模型、日历、双语目录）"]
  subgraph tools["Mac 端工具（不进 app）"]
    InspectCore["InspectCore / lr-inspect"]
    EngineReplayLab["EngineReplayLab / EngineReplayCLI"]
    CalibrationTrial["CalibrationTrial / CalibrationTrialCLI (LP6 trial analysis)"]
    ForecastScoring["ForecastScoring (EV-3 proper scores)"]
  end

  App --> AppPresentation --> AppCore
  App --> SceneRendering
  Widget --> WidgetCore --> Storage
  WidgetCore --> SceneRendering --> SceneEngine
  AppCore --> Ingestion
  AppCore --> ActionEngine & Experiment & Insights & FocusSession
  Ingestion --> WhoopClient & HealthKitSource & Storage
  Ingestion --> ModelEngine & AgeEngine & SceneEngine & Insights
  HealthKitSource --> ModelEngine & SceneEngine
  AgeEngine --> ModelEngine
  ActionEngine --> ModelEngine & AgeEngine & FocusSession
  Experiment --> FocusSession
  Insights --> ModelEngine & AgeEngine
  InspectCore --> Ingestion & Insights & Experiment & CalibrationTrial & ForecastScoring
  CalibrationTrial --> SceneEngine & Insights
  ForecastScoring --> ModelEngine
  EngineReplayLab --> Ingestion & ActionEngine & Insights
  engines --> VitalsCore
  io --> VitalsCore
```

（图里省略了传递依赖与指向 VitalsCore 的箭头；准确的依赖表在 `Package.swift`，每一条依赖旁边都写着它为什么在那里。）

| 层 | 包 | 职责 | 不许做的 |
|---|---|---|---|
| 基础 | **VitalsCore** | 领域模型与 DTO（`CycleRecord`、`AppleDailyRecord`、`UserStateTag`…）、日历与周期工具、假日表、后端句子的双语目录 `LocalizedCopy`; the figure's age level `FigureAgeLevel` (child / middle / old, encoded by name; here because the widget does not link Insights) | 依赖任何别的包 |
| 数据源 | **WhoopClient** | OAuth（PKCE）、令牌 actor、v2 端点、分页、429 与退避 | 落库 |
| | **HealthKitSource** | 读项清单与受众、来源过滤与去重、后台交付、Apple 夜间读项、日内 5 分钟桶 | 写 HealthKit |
| 存储 | **Storage** | SwiftData `VersionedSchema`、单一写 actor `VitalsStore`、App Group 容器、加密导出 / 导入、清除 | 被 widget 写（widget 只读 `ReadOnlyVitalsStore`） |
| 计算引擎 | **ModelEngine** | 折扣 DLM、滞后稳健基线、急性层 CUSUM、确认层、SWC 带与坡度档、长期层趋势检验、上下文标签; RD-1's band uncertainty (`SWCBandUncertainty`, shadow only: P(below / within / above) of the band position, outside every output and fingerprint); CY-1's temperature-anchored ovulation detector and cycle RHR amplitude (`TemperatureOvulationShadow`, shadow only, read by lr-inspect section 15); RD-2's changepoint shadow (`LevelShiftShadow` on `OnlineChangepoint`, shadow only: Bayesian online changepoint alarms for unlabelled level shifts in sleeping RHR and nightly HRV, read only by the replay lab's section 41 and lr-inspect section 16); the Apple acute-gap candidates' parts (`AcuteTuning.apple`, `AppleAcuteParts`; Stage A of [their preregistration](plans/2026-11-02-apple-acute-gap-preregistration.md): lab tunings read only on Apple Watch profiles and off in production, run by the replay lab's section 42) | 读时钟、随机源、SwiftData、HealthKit、os |
| | **AgeEngine** | 基准年龄、Δ_base、区间传播、微生命、寿命表 | 同上 |
| | **SceneEngine** | 坡度 / 位置 / 精神头 / 两过程预报 / 姿态 → `SceneParameters`；活动识别、体型平滑、线稿态 | 同上 |
| | **FocusSession** | 专注会话状态机、专注成本、自评 | 依赖 ActivityKit |
| | **Experiment** | 个人随机化实验：按读段抽臂、中心化回归 + Newey–West、置信序列、有效性门 | 系统随机源（只用计数器式 SplitMix64） |
| | **ActionEngine** | 日动作的触发、选择、粘性与安全降级、采纳判定、周动作 W | 推送（日动作永不推送） |
| | **Insights** | 数据产品：每天一份 `DailyReport`（画面与详情的唯一来源）、置信与 haze、图表序列、周报 v2、行为关联、感觉打卡统计; since 10 November 2026 the figure's daily age (`DailyFigureAge`, rule A of [the design note](plans/2026-11-10-figure-daily-age-design.md), its own rules version; the settlement records it once per cycle, `FigureAgeShadow`; since phase 2, 11 November 2026, the picture draws the recorded level and Home's Notes say it, never a recomputation) | 依赖 Experiment / ActionEngine / SceneEngine（它们的状态由 AppCore 映射成中立输入） |
| 编排 | **Ingestion** | 拉取与回填、按周期幂等的结算 `SettlementCoordinator`、建特征行、引擎服务（检查点续跑与全量重放）、年龄服务、Apple 夜组装、跨源检查、WHOOP 请求预算 | 画图、调度通知 |
| 应用服务 | **AppCore** | 触发中枢 `TriggerHub`（前台、后台刷新、HealthKit 观察者、标签变化 → 同一条流水线）、场景 / 动作 / 实验 / 洞察 / 权益 / 通知 / 诊断 / 数据权利各服务 | import ActivityKit、WidgetKit、BackgroundTasks、UserNotifications（这些在 app target 的适配器里） |
| 呈现 | **AppPresentation** | `@Observable @MainActor` 视图模型与纯函数判定；经 `Ports/` 里的 12 个端口协议读写组合根 | import SwiftUI、UIKit、HealthKit、StoreKit |
| | **SceneRendering** | 只读 `SceneParameters` 画山坡与小人（SwiftUI）；美术接缝（R-P6-6）。Since 24 October 2026 (D-UI-13) the watercolor renderer (the illustrator's figure, watercolor sky and hill from the package's resources, `Resources/watercolor-*.png`), the placeholder as its fallback. Since 28 October 2026 the figure is the PSD's 20 parts (`Resources/figure-part-*.png`) in a `FigurePose` from a pose source (FigureRig), drawn strip by strip. Since 9 November 2026 (D-UI-17) a painted picture is lit by the local time of day the caller passes (`SceneRenderContext.daylight`, `SceneDaylight`), not by the appearance. Since 3.27.0 (21 November 2026) the full-screen composition of the scene Home also takes the screen's bottom safe-area inset (`SceneRenderContext.screenBottomInset`, `appFullScreen(screenBottomInset:)`): the ground's low end, at 0.75 of the height, keeps 112 pt over the foot's top, which follows from the inset and fixed metrics (`SceneLayoutMetrics.FullScreen.footTop`), never from a measure, so the picture never waits for the overlay; the picture and the host's `SceneGeometry` must be given the same inset. The Notebook's handle on the scene Home is a pure rule beside it (`SceneNotebookHandle`, Foundation only, tested on Linux): the host measures the caption and the foot and asks where the handle stands and how much of it shows (full, the grabber alone, nothing) | 读库；读时钟（时刻由调用方给） |
| | **FigureRig** | The walking figure (D-UI-13; the parts lab ported, `tools/figure-rig/README.md`): animation time and `WalkParameters` → `FigurePose`, the PSD's 20 parts as strips (a source rect and an affine map each) in figure space, which SceneRendering draws. Since 10 November 2026 per body (`FigureBody`: the reference by default; another age or build from its `figure-body-<id>.json`, measured, its clips retargeted, drawn in its own slots); `FigureBodyCatalog` is where the choice of body plugs in. Fixed 240 Hz steps, deterministic, Foundation only, built and tested on Linux | Read a clock or a random source; import SwiftUI or CoreGraphics |
| | **WidgetCore** | widget 进程的纯逻辑：快照 → 时间线条目、占位判定、按钮状态 | 链接 AppCore |
| 工具 | **InspectCore / lr-inspect** | 把手机上的库拷到 Mac、在真实历史上重放、出核对报告（第 0–17 节；section 14 is DQ-1's shadow, which replays the engine a second time with the shadow's values; section 15 is CY-1's, which replays it with the temperature-anchored LUTEAL labels; section 16 is RD-2's changepoint shadow over section 3's rows and the engine's labels, with what production did beside each alarm, and no second replay; section 17 is the figure's daily age over section 3's replay, the last 90 days as a strip with each day's parts, beside the phone's own shadow records) | 进 app 链接集合 |
| | **EngineReplayLab / EngineReplayCLI** | 合成人群上的误报率与检出回放，预注册选参的唯一依据，写 `docs/replay-results.md` | 同上 |
| | **CalibrationTrial / CalibrationTrialCLI** | The LP6 personal-calibration trial analysis ([how to run it](plans/2026-10-31-lp6-trial-analysis.md)): matching, baselines, λ selection, the final metrics with bootstrap intervals, the promotion and stability reports, on neutral types with one adapter file for the stored records and check-ins. Pure, Foundation only, Linux-tested; `lr-inspect lp6` runs it on copied stores and encrypted exports | Read a clock or the system random source; enter the app's link set |
| | **ForecastScoring** | EV-3's scoring harness ([research report](research/2026-11-01-backend-and-prediction-research.md)): the RPS and its skill scores (classical, and Weigel et al.'s debiased one for small ensembles), CORP reliability with the MCB/DSC/UNC decomposition for binary events, the Student-t and normal CRPS and log score, the PIT and counters for interval coverage and the PIT histogram. Pure, deterministic, Linux-tested, golden values from `tools/forecast_scoring_reference.py`; uses ModelEngine's Student-t CDF. Since 2 November 2026 (1.1.0) `IssuedTierEvaluation` scores RD-1's tier probabilities against tomorrow's issued tier, which lr-inspect section 12 shows as an operations view under the draft EV-4 targets ([plans/2026-11-02-rd1-slope-tier-validation-targets.md](plans/2026-11-02-rd1-slope-tier-validation-targets.md)); other probabilistic metrics wait for a preregistration (LP3 §6, LP6 §8.2, EV-4) | Enter the app's link set; change an engine's output |

大包按功能分子目录（SwiftPM 递归编，子目录只为导航，不是模块边界）：AppCore 分 `Pipeline`（触发中枢、代际闸、后台刷新）、`Scene`、`Actions`、
`Focus`、`Experiment`、`Insights`、`Notifications`、`WeeklyJobs`、`Entitlement`、`DataRights`、`Diagnostics`、`Settings`、`Constants`；
Ingestion 分 `Settlement`、`Engine`、`Backfill`、`Whoop`、`AppleNight`、`Age`、`CrossSource`、`Reports`、`Profile`；ModelEngine 分 `Inputs`、`Filter`、
`Baseline`、`Acute`、`LongTerm`、`Menstrual`、`Runner`、`Parameters`；Insights 分 `Report`、`Readiness`、`OffSignal`、`Series`、`Digest`、
`Associations`、`CheckIn`、`Export`、`IssuedForecast`、`Constants`。新文件放进对应的子目录；包根只留入口（版本常量）与跨子目录共用的小类型。

app target 自己只放组合根与系统框架的适配器：`App/AppEnvironment*.swift`（组合根，遵守全部端口）、`App/Adapters/`（HealthKit 授权、
通知、后台任务、StoreKit、Live Activity…）、各区的视图（`App/Home`（首页与四个详情页）、`App/Focus`、`App/Screens`（首页的宿主、打卡、落点卡片）、
`App/Onboarding`、`App/Paywall`、`App/Settings`、`App/Methods`、`App/Example`（"See an example", below)），以及只在 DEBUG 编进来的 UI 测试工装
（`App/Debug/`，发布构建由 `tools/check-release-harness.sh` 查）。`App/Chrome/` 只剩 `AccessibilityID.swift`（UI 测试 target 按路径编它）。

**Field Notebook 设计系统**（D-UI-9、D-UI-10，2026-10-10 起；app 外框的唯一一套样式，画面本身归画师与 SceneRendering）：

| 位置 | 内容 | 编进 |
|---|---|---|
| `Shared/Notebook/` | 颜色令牌 `NotebookColor`、字体 `NotebookFont`（唯一一处 `Font.custom(_:size:relativeTo:)`）与字样 `NotebookTextStyle`（`.notebookText(_:)`）、版面度量 `NotebookMetrics`、记号 `NotebookMark` / `MarkImage`、五个评分小人 `RatingFigureStrip`、纸上的方格与双页边线（`NotebookPaperShapes`） | app 与 widget（Live Activity 用同一套），只 import SwiftUI |
| `Shared/Notebook.xcassets`、`Shared/Fonts/` | 记号与颜色的生成物（浅深两版 colorset、`AccentColor` = 钢笔蓝）；四个字族的 TTF 与各自的 OFL 许可，两个 target 的 Info.plist 都注册 | 同上 |
| `App/Notebook/` | 只有 app 用的组件：纸与页边栏、读数条目、详情页框、斜线阴影、铅笔圈、按钮（实心、描边、钢笔链接、锈红）、横线行、索引卡、页脚、胶带、索引页与几个跨屏共用件（试用条款、WHOOP 连接、健康授权、档案事实、选地区…），各带浅深 `#Preview` | app |
| `tools/notebook-icons/` | 一个笔压模型生成全部记号；`tokens.json` 是颜色的唯一来源；`build.py --check` 逐字节核对生成物（`linux-check` 先跑它） | — |

读数与详情页的数据由 `HomeReadoutsModel`（AppPresentation，`@Observable @MainActor`，读 Insights / Scene / Experiment / HealthAccess / Settings 端口）给，
判定都在 `Sources/AppPresentation/Readouts/` 的纯函数里（今天的报告、坡度与天气的读数、身体年龄的数、每周的线与缺数时在等什么、回填细线、projected values' fit (`ProjectionLabelFit`)、
数据来源行、首页版面……）。这些文件只 import 纯包（例外 E10：Foundation、VitalsCore、Insights、AgeEngine、SceneEngine、FocusSession；`HomeUsuals` also AppCore, for the typical day's steps, one rule with the widget），
所以虽然 AppPresentation 整体只在 Mac 上编，它们可以在云端另搭的探测包里编译、跑测试。视图只排版：数字的格式化、字的选择都来自模型与纯函数。
What a touch on the scene Home does (D-UI-29, 25 December 2026) is decided the same way, in pure files of `Sources/AppPresentation/Scene/`: which page a part of the picture
opens (`SceneTouch`: `ScenePart.page`) and how long the line that says so stands (`SceneTouchHint`); where a finger lands, and where that line has room, are `SceneTouchMap` and
`SceneNotebookHandle` in SceneRendering. What the parts mean in one sentence is `SceneAnswer` (each a line of the catalogue as a value, `CatalogLine`), which the pages'
headlines and Home's headline on a day without advice say.

**See an example** (Roger, 31 October 2026; App Review guideline 2.1, and 2.5.19 against hidden features): a visible pen link on the
onboarding night-data page (Apple Watch path, in the footer) and on Home until the first settled picture (on the verdict card, or
under the lock card when the trial was skipped; `ExampleEntry`) opens Home on sample data, full screen, in every build. `Sources/AppPresentation/Example/` holds the sample day
(`ExampleDay`: deterministic, plausible, a calm day and a steep, rainy one, each at one moment of today) and `ExampleHome`, which
answers every port Home's two models read from it, holds no store, HealthKit, notification, widget, Live Activity or App Store
service, and refuses every write. `App/Example/` draws it with Home's own views (`HomePage` with the example's header and footer,
`HomeDetailSheet` with an "Example" stamp). The DEBUG harness's Home scenarios read the same `ExampleDay` scripts; only their
mapping from launch scenarios (`App/Debug/UITest/UITestReadouts.swift`) stays in DEBUG, so the release harness check still finds
none of its names in Release.

## 4. 数据流

```mermaid
flowchart LR
  WHOOP["WHOOP API v2"] --> Ingest
  HK["HealthKit"] --> Ingest
  Ingest["拉取 / 回填<br/>（幂等，按 cycle_id 等键）"] --> Raw[("rawObservation")]
  Raw --> Settle["结算<br/>SettlementCoordinator"]
  Settle --> Engine["引擎服务<br/>ModelEngine：特征行 → DLM / 检测器"]
  Settle --> Age["AgeEngine：年龄与微生命"]
  Engine --> Report["Insights：DailyReport"]
  Age --> Report
  Report --> DS[("DailySettlement + 事件表")]
  DS --> Action["ActionEngine：今天的动作"]
  DS --> Scene["SceneEngine：SceneParameters"]
  Action --> Scene
  Focus["FocusSession"] --> Scene
  Scene --> Snap[("SceneSnapshot")]
  Snap --> Widget["组件 / Live Activity"]
  Snap --> AppScreen["app 屏"]
  DS --> Notify["通知（急性红、周报）"]
```

- **触发**：`TriggerHub` 是唯一入口（回前台、后台刷新、HealthKit 观察者、身体不适标签变化; since 30 October 2026 also the live
  refresh after each 5-minute bucket while the app is in the foreground and a recorded check-in, [update latency](research/2026-10-30-update-latency.md)）。同一时刻只有一条流水线在跑（代际闸
  `PipelinePass`），删除与导入期间整条流水线停下（墓碑 + 写入栅栏）。
- **结算**：按周期幂等；WHOOP 打分前先做临时结算，打分后重算并标 `rescored` / `corrected`。没有结算时场景照样画线稿态（T36）。
- **引擎运行**：平日只推进新的天，从检查点续跑；口径变化（引擎版本、档案、换设备日期、假日表、身体不适标签）从受影响的那天续跑或整段重放。
  **一天上屏的判定不回改**（R-P7-3），重算只追加记录。
- **事件口径（R-17-2）**：每次运行把逐日输出写成事件表里的 `engineRun`（发现 `finding`、降级 `degraded`）；同一周期可以有多条，消费方一律取
  记录时刻最新的一条。全量重放重写全部天的 `engineRun`，`finding` 与 `degraded` 只写新天、按键去重，不重复推送。
- **Issued records** (scored later, never drawn): the energy forecast each snapshot issues (`issuedForecast`, LP3, one per
  30-minute slot) and, since 1 November 2026, the readiness tier as first drawn (`issuedReadiness`, EV-1): the scene's first
  drawing of a cycle's tier writes the `dailyReportShown` mark and this record in one store call (`IssuedReadinessLog`), one per
  cycle, never rewritten. Both sit behind the erasure write fence and are read only by lr-inspect and the evaluations.
  Since 2 November 2026 (RD-1, shadow only) the readiness record also carries the probability of each tier
  (`tierProbabilities`): the engine service records the settled day's band uncertainty (`bandUncertainty` event, beside the day's
  `engineRun`, from the same run's rows and states), and the record copies the one of the run behind its engine facts, with the
  acute and display rules applied as the report applied them. Never drawn; no engine output, version or fingerprint moved.
- **The figure's daily age, phase 1** (10 November 2026, shadow only; [design note](plans/2026-11-10-figure-daily-age-design.md)):
  after each settlement's row and report, `FigureAgeShadowLog` reads the stored `engineRun` outputs of the 118 days before the
  cycle (the rule's look-back) and the settlement's fresh output, runs `Insights.DailyFigureAge` and appends one
  `figureAgeShadow` event per cycle, from the cycle's first settlement that has a level, in a store call that checks again that
  the cycle has none. Later settlements of the cycle add nothing, so the level never changes after the fact (the stickiness that
  pins the shown slope tier); a failure is logged and never stops the settlement. Read only by lr-inspect section 17; it travels in
  the encrypted backup with the event log and never in the wellness export. No engine output, version or fingerprint moved.
- **The figure's daily age, phase 2** (11 November 2026, the picture; pending the Mac round): AppCore's `SceneService` reads the
  current settlement's cycle's `figureAgeShadow` record (never recomputing the rule) into `SettlementFacts.figureAge`, only while
  the settlement is current; `SceneComposer` turns it into `SceneParameters.figureAge` (body age off: a grown-up's day; the
  no-data sketch: none) and the expansion carries it all day, so the stored snapshot gives the widgets the day's age with the app
  asleep. Since 25 December 2026 the record's reason travels beside the level (`figureAgeCause`, SceneEngine 3.15.0) and the
  record's time in the snapshot (`figureAgeSetAt`), for the Home Screen widget's words. All that is said of last night (his age and its
  reason, the night's hours, what Home prints of its report) ends twenty hours after that night's main sleep ended (`AppCore.LastNight`,
  the one rule; the snapshot carries the moment as `lastNightUntil`), while the settlement itself stays current for 36: a day without the
  watch keeps its hill and its sky and says nothing of an earlier night. Since 1 January 2027 (SceneEngine 3.16.0, D-UI-35) he then
  stays who he was: where the picture has no age of today it carries the newest morning's (`SceneService.newestFigureAge(at:)` →
  `SettlementFacts.lastFigureAge` → `SceneParameters.lastFigureAge`), and everything that draws him asks `SceneParameters.drawnFigureAge`,
  everything that speaks of his age `figureAge`. Home's picture (`App/Home/DrawnFigure.swift`) and the widgets (`WidgetStoreAccess.figureBody`) resolve it, with the
  person's figure family (`AppPreferences.figureFamily`, default `first`, no picker yet; the widget reads it from the same App
  Group JSON, `WidgetCore.FigureFamilyPreference`), to a painted body (`SceneRendering.SceneFigureBody.resolved(family:level:)`
  over FigureRig's `FigureBodyCatalog`) and set it as `sceneFigureBody`; with only the reference painted every age draws the
  reference. Home's Notes say it (`AppPresentation.FigureAgeReadout`, `FigureAgePage`, read through `InsightsPort.figureAgeRecords`),
  and the first need of the page "You today" records the last seven settled cycles that have none, once (`FigureAgeShadowLog.backfill`,
  marked `backfilled`). The Internal build adds a drawing-only preview (`LONGROAD_MOTION_TEST`, `FigureAgeOverride`), never
  recorded and absent from the Beta and Release builds.
- **The first day** (UI plan lane 3, 21 November 2026; [lane note](reviews/2026-11-21-ui-plan-first-day.md); pending the Mac
  round): before onboarding is completed nothing settles, refreshes the scene, reloads widgets or notifies from a HealthKit
  observer (`AppPresentation.OnboardingPipelineHold.deliveryDrivesHub`: the delivery is counted and answered). For the Apple Watch
  night source the history is read early, after the Health request and on the last page, through the pipeline gate without the
  engine (`AppEnvironment.readHistoryDuringOnboarding`, `BackfillService.run(engine: nil)`): the nights and daytime aggregates are
  stored and the run stops at the replay. At "Get started" (`completeOnboarding`) a history waiting for its replay is replayed
  first, through the hub, with its one `.backfill` settlement; the foreground trigger follows, and a scene-phase foreground
  trigger meanwhile waits for that replay (`firstDayReplay`). A read-only probe (`probeNightHistory`, cached ten minutes) reads the
  watch's nights in the backfill's window and counts them with `Ingestion.AppleNightHistory` by the engine's own gate and band
  rules (a parity test holds it to `EngineRunner`); `AppPresentation.FirstPictureOutlook` turns that and the backfill's progress
  into the words of the last page, Home's first-run page and its line. No engine output, version or fingerprint moved.
  Health allowed late (25 December 2026): HealthKit answers a refusal like an empty record, so a finished read that found no night
  that counts looks again at every run and starts over once there is one (`BackfillPlanner.looksAgain`; `BackfillService` type doc); a
  foreground trigger then reads before it settles (`OnboardingPipelineHold.foregroundReadsFirst`). A first settlement of a night that was over for
  more than 20 hours when the history was read is not yet a picture of one's own on the scene Home (`AppCore.FirstDayPicture`).
  `entitlementChanged` (a trial admitted during onboarding) is unchanged and can still settle before "Get started".
- **组件**：主 app 每次场景变化写一行 `SceneSnapshot`，widget 只读最新一行（内存目标 < 15 MB）。

## 5. 存储

SwiftData 单库，放在 App Group 容器（`group.com.longroad.app`）里，`cloudKitDatabase: .none`、排除 iCloud 备份；只有 app 进程能迁移。
表分三层（规格 11.1）：原始观测（WHOOP / HealthKit 原样字段）、引擎状态（带 `engineVersion` 的快照与检查点）、只追加的事件表（superseded rows pruned weekly, below）；另有
`DailySettlement` 与 `SceneSnapshot`。备份只有用户主动点的加密导出（AES-GCM，PBKDF2 派生密钥）；导入按键合并后整段重放重建引擎状态。
WHOOP 凭据只在钥匙串里，永不进备份。

**Export and backup formats** (TS-5, 2 November 2026): [schemas/](schemas/README.md) is the contract for every file a person's data
leaves the phone in: the encrypted container's layout, JSON Schemas (draft 2020-12) for the backup envelope
(`backup-envelope.schema.json`) and the wellness export (`wellness-export.schema.json`), column contracts for the wellness CSV and
WHOOP's journal CSV, and one committed sample per format version. Since 3 November 2026 also two of the payloads nested in the
backup: the observation records per kind (`observation-payloads.schema.json`, dates since 2001) and the App Group values
(`app-group-values.schema.json`). Tests validate the production encoders' output against them
(`StorageTests/Schemas/`, `WellnessExportSchemaTests`, `ExportFormatContractTests`; the envelope's and the wellness export's parts
also on Linux), check that every sample still decodes to its value, and fail on a member renamed, dropped or added without a schema
change. A format change updates the schema in the same commit ([schemas/README.md](schemas/README.md#changing-a-format)).

**Stored names** (6 December 2026, Roger: updates without worries later). An update keeps everything the phone holds and finds
each part again by its name: the App Group's and the standard defaults' keys, the event log's kinds, the engine state's feature
keys and the keys readers look for inside events, the App Group itself, the store's files, the Keychain items, the widgets'
kinds, the notifications' identifier prefixes. A renamed one is not an error: the new version finds nothing and starts over,
and the person's data stays under the old name. `Tests/VitalsCoreTests/StoredNameGuardTests.swift` pins about 120 such names
with every file that keeps a copy (the app and the widget each hold some), and fails on any constant named like a stored name
(…Key, …Kind, …Identifier, …FileName, …Prefix) that its tables lack. To rename one: move the value in a migration first
(`MigrationPlan` for the store; for defaults, read the old key once, write the new one, remove the old), then change the table
in the same commit. Not covered by it: the shapes of the events' own payloads, which docs/schemas describes by name only.

**Import and export in the background** (research BG-2, 1 November 2026). Both keep running when the person leaves the app: the
tap starts a `DataJobRun` (AppCore, `DataRights/`) that holds iOS 26's continued-processing task (the system's progress display,
per stage) with UIKit's background-task assertion as the bridge and the fallback; the system calls are in
`App/Adapters/DataJobBackgroundAdapter.swift`, the decisions in `DataJobCover`. The work is unchanged. When the time runs out,
or the person stops the job in the system's display, the job stops at its next safe point: before the import writes anything,
after its records and settings are in (the replay is then left to the next engine run, with the snapshot dropped, as when no
engine is available), between the export's stages (the file is written atomically). Settings shows the result it already shows
for a failure.

**Data Protection.** (Research PR-1, 1 November 2026.) The store directory and the MetricKit archive are class C (complete until the
first unlock), set explicitly (`VitalsStoreLocation.storeProtection`), because the widget and background work (HealthKit
deliveries, BGAppRefresh, MetricKit's deliveries) read or write them while the phone is locked; export files are class A (`AppCoreConstants.DataRights.exportWritingOptions`),
written for the share sheet when the person asks. Since BG-2 an export can finish in the background; once the phone has been
locked for about 10 seconds a class A file cannot be created, and the export fails as any failed export does (field check 77).
`LockedReadAndFileProtectionGuardTests` keeps class A to the exports.

**Schema versions.** The store is at schema 5.0.0 (`VitalsSchema.V5`, eight tables), and **V4 (4.0.0) is the floor**. V1–V3
(1.0.0–3.0.0), their frozen model classes and their three lightweight migration stages were removed before launch on Roger's ruling
of 28 October 2026: every store the app can open was created at 4.0.0 or later, 4.0.0 predates the App Group move to
`group.com.longroad.app` on 25 September 2026, and backups are imported by the envelope's own `schemaVersion` (1–5 are accepted),
not by SwiftData migration. V4's layout never changes: its two changed classes stay frozen in the `V2` / `V3` namespaces
(`EngineStateRecordV4.swift`, `DailySettlementV4.swift`), exactly the classes that wrote every 4.0.0 store, and `SchemaV4Tests` pins
the layout column by column. Changes stay additive (new tables, new columns with defaults; indexes on the file, below), with the two
deliberate exceptions below (5.0.0's replaced columns and the prune of superseded event rows).

**5.0.0: no array columns** (owner decision 10, option B, research ST-1, 1 November 2026). 4.0.0 declared three Swift array columns
(`DailySettlement.contextLabels`, the legacy `EngineStateRecord.mean` and `.covariance`), which SwiftData maps to a transformable
attribute of its own choosing; iOS 26.1 changed that mapping once and left shipped stores unopenable. 5.0.0 stores them as explicit
`Data` (`contextLabelsPayload`, `meanPayload`, `covariancePayload`) in formats fixed by `ArrayColumnCoding`: the labels as a JSON array
in their stored order, the doubles as little-endian IEEE 754 binary64, an empty array as zero bytes, every value bit for bit. Typed
accessors keep the old names (`contextLabels: [String]`, `mean`, `covariance`), so no caller outside Storage changed; no `#Predicate` or
sort names them, and none may (they are not columns). The schema holds no array and no transformable attribute (`SchemaV5Tests`
pins it); a new array-like value is stored as `Data` from the start. `MigrationPlan` is `V4 → V4_1 → V5`: a lightweight stage adds
the three `Data` columns beside the arrays (4.1.0, a bridge that exists only inside the plan), then a custom stage's `willMigrate`
copies each row's arrays into them in one save and the stage's lightweight part drops the arrays. Every state an interrupted
migration can leave (4.0.0, 4.1.0 before the copy, 4.1.0 after it) is a whole store from which the next open resumes, and the copy
is idempotent (`SchemaMigrationV5Tests` opens each). The 4.0.0 fixture stores committed from Xcode 26.3 and Xcode 27.1
(`Tests/StorageTests/Fixtures/`) migrate with every value intact on every toolchain that runs the tests, and are kept for good. The
widget's read-only container opens only a store whose marker is the current version, so it never migrates; until the app has
migrated a store, the widget shows its "open Longroad" placeholder. The committed 5.0.0 fixture stores are kept for good too. A
later schema migrates on from V5 (`V5 → V6`), keeps the V4 floor tests and fixtures, and freezes V5's classes as V4's are frozen.

**Indexes on the file, not in the model** (the data review's D5; Roger, 9 November 2026: "清理旧记录加索引"). Every read of the
event log names one `kind` and then a recording time or some cycles, and every read of the raw observations one `kind` and then the
source's identifier or a time; without an index each was a scan of the whole table, details included. Four SQLite indexes serve
them: `LR_EVENT_KIND_RECORDEDAT` (ZKIND, ZRECORDEDAT) and `LR_EVENT_KIND_CYCLEID` (ZKIND, ZCYCLEID) on `ZEVENTLOGENTRY`,
`LR_OBSERVATION_KIND_EXTERNALID` (ZKIND, ZEXTERNALID) and `LR_OBSERVATION_KIND_OBSERVEDAT` (ZKIND, ZOBSERVEDAT) on `ZRAWOBSERVATION`
(Core Data's names for the two entities' tables and columns, read from the committed fixture stores). They are made on the store's
file at launch (`VitalsStoreIndexes`), in `VitalsSchema.container(at:)` after the compaction and before the container opens, on a
plain SQLite connection while no Core Data connection of the process has the file open, as the compaction does: `CREATE INDEX IF
NOT EXISTS`, each in its own transaction, within 1 s (a busy timeout and a progress handler), then a `wal_checkpoint(TRUNCATE)`
that a reader in the widget may keep from emptying the log without harm. Once the four exist a launch reads `sqlite_master` and
writes nothing. A store with no file or no tables yet (the first launch) is left alone and indexed at the next launch, when its
tables hold a day's rows at most; a second connection beside Core Data's right after the first open is never opened. A failure
(a lock held past the budget, the budget spent, a column a later schema renamed) is logged, the container opens as before, and the
next launch tries again; nothing here can fail the launch. The widget's read-only path never writes.

They are not a schema change: no model declares them, the schema stays 5.0.0, the version hashes, the metadata and the marker are
unchanged, Core Data neither records nor checks them, and every build, older ones included, opens the file as before
(`StoreIndexesTests`). Additive, with no version change; Roger's approval of the indexes stands. This replaces schema 6.0.0
(`#Index` on new classes nested in a `V6`, with a hash modifier on `kind`; never shipped), which on Roger's Mac (Xcode 26.3,
9 November 2026) hashed exactly like 5.0.0: Core Data's version hash leaves indexes out and the modifier did not reach the model,
so the plan held two versions with one checksum and a 5.0.0 store would never have migrated. A later Core Data migration that
rebuilds one of the two tables (a changed entity is copied into a new table) drops its indexes with it; the next launch makes them
again, and a schema that renames an indexed column updates `VitalsStoreIndexes.all` in the same commit. An index changes no row:
every read returns the same rows, and the ascending reads (by kind and time, by kind and cycles, by one cycle and kinds) return them
in the same order, equal times included (SQLite's sorter keeps the scan's order on ties, and an index orders ties by row id, which is
insertion order; `StoreIndexesSQLiteTests`, `StoreIndexesTests.readersAgree`). Only exact ties in three kinds of read can come out in
another order, and none of their readers depends on it: the unsorted fetches (sets, counts, the import's multiset, dictionaries by a
unique key), the newest-first reads (`latestDegradationReason`, whose holiday caller checks every recorded reason; `latestCycle(before:)`
and the Apple night restamp, where two starts never tie), and `cycleEvents`, which splits its kinds apart. The export sorts the
whole table, which no index orders, so backups are byte for byte as before.

**Superseded rows are pruned** (the data review's D3; Roger, 9 November 2026: "清理旧记录加索引"; the one exception to the event
log's append-only rule). Every semantic full replay records every day's `engineRun` again (about 10 KB each) and every engine, Age
or Insights upgrade appends a revised `dailyReport` per cycle, so without a prune a three-year store could hold 40–60k rows. A
weekly job (`SupersededEventPruneJob`, the last of the weekly jobs after a successful settlement: in the pipeline's pass and its
background-task assertion, on the store's actor, after that pass's replay and report rebuild) removes the rows a newer row of the same
cycle replaced for every reader, and nothing else. The rule (`SupersededEvents`, Ingestion, pure and tested on Linux, with the
readers listed in its type doc): a cycle keeps its newest `engineRun` that decodes as its own output and every row recorded at that
moment or later; it keeps its latest report in `DailyReportOrder` (the order `DailyReportLog` reads in), the report its shown mark
points at (`ReportStickiness.anchor`), every report the order cannot tell apart from those, and every row that does not decode; and
nothing recorded in the last week goes. So every reader returns what it did, and a second prune removes nothing. Each batch of
cycles is one store call that reads, decides and deletes with one save (`VitalsStore.removeEvents`); a cancelled or failed run
leaves whole batches and is retried at the next settlement. Each run examines only the cycles with a row recorded since the last
completed run's cutoff (`weeklyJobs.eventPrune.examinedBefore` in the App Group defaults). The file does not shrink (SQLite reuses
the freed pages; the launch compaction, bounded to half a second, is for deletions). The launch compaction is no place for the
prune: it runs on a plain SQLite connection before the container opens, and the decisions need SwiftData and the report decoders.

**Backups carry the store as it is.** The export writes every row the store holds, so a pruned store's backup holds the pruned set
(and whatever the last week still keeps); the import writes what a backup carries and never prunes, so export → import → export of a
pruned store is byte-identical (the envelope but its export time). An older, unpruned backup brings its superseded rows back; the
import then forgets the prune's mark and week (`BackupImport`), and the next settlement's prune removes exactly those rows
(`SupersededEventPrunerTests.prunedStoreRoundTrips`).

**Compaction after a deletion.** Deleted rows keep their bytes in SQLite's free pages and in `default.store-wal` until they are
overwritten. After "Delete All Data" the erasure service leaves a `compact-pending` marker file beside the store
(`VitalsStore.scheduleCompaction()`). The next launch, in `VitalsSchema.container(at:)` before the container opens, runs
`wal_checkpoint(TRUNCATE)`, `VACUUM` and `wal_checkpoint(TRUNCATE)` on a plain SQLite connection (`VitalsStoreCompaction`) within
0.5 s, and clears the marker only when all three succeed. A failure (the widget in the middle of a read, an I/O error) is logged and
leaves the marker for the next launch; a VACUUM that runs out of time on three launches is given up; the container opens as before
in every case. The widget's read-only path never compacts.

## 6. 版本与确定性

| 包 | 版本 | 升版的后果 |
|---|---|---|
| ModelEngine | 2.19.0 | 全量重放、重写全部 `engineRun` |
| AgeEngine | 3.8.0 | 年龄账本重算 (the bump expires `_ageWeekly`, so the current week is recomputed at the next settlement, `_ageLag` and `_bodyShape` are kept, and the stored daily reports are rebuilt once with their body age as shown); 3.7.0 (2 November 2026): body age no longer uses blood pressure, neither cuff readings nor Apple Watch's hypertension notifications, and the weekly SRI leaves out, after an unrecorded night, the minutes a sleep running past noon fills (open decision 11); stored estimates and lag states from 3.6.0 and earlier still decode, without the blood pressure entries (`AgeMetric.retiredRawValues`); 3.7.1 (25 December 2026, D-UI-25): when there is a number. Without a counted cardio fitness reading or sleeping heart rate, or with fewer than 7 scored nights, there is none and the estimate says why (`BaselineAgeEstimate.missing`); while there is none it is worked out again at every written settlement (`WeeklyAgeRhythm`); 3.8.0 (the same day, [preregistration](plans/2026-12-25-age-engine-3-8-preregistration.md), specification 6.2–6.4): one factor for how well a watch reading stands for the true value, no age factor on the total, the FRIEND medians for fitness, a fitness reading counts for 90 days, no body age under 18. **A version that changes the number** also moves `AgeEngine.currentFormulaSince`: the first settlement after the update then shows the new whole number at once, past the integer lag, one time (`_ageLag` keeps its row; its version says which formula made it), and the weekly series and the export leave out the weeks of older formulas (`BodyAgeWeeks`); stored rows are never rewritten |
| SceneEngine | 3.16.0 | 场景参数口径；3.7.0 (LP2): forecast labels carry an outcome and only energy answers calibrate / score the forecast; 3.8.0 (LP1): the spirit forecast propagates sleep pressure through completed daytime sleep known at issue time (bitwise 3.7.0 without such sleep); 3.9.0 (30 October 2026, update latency): snapshots carry the pose's own changes while the user sits (`basePostureTimeline`: reading after 10 minutes, resting before bed, reading again as E(t) falls), so the widget changes the pose on time (bitwise 3.8.0 expansion without them); 3.10.0 (9 November 2026, Roger's figure-color decision): the figure is sketched only when the picture has none of today's data (no sleep record, no step sample, no score); calibration only locks the body and low watch wear changes nothing in the picture; 3.11.0 (10 November 2026, LP4 Step C): the figure's spirit follows current energy (`SpiritPolicy.currentEnergy` in the composition root: a valid energy answer, else the body's prediction, else unknown; never above steady on an acute yellow or red day), carried as `SceneParameters.spiritReading` and changed on time by the expansion from `SceneSnapshot.currentEnergyInputs`; the `.morningTier` rollback reproduces 3.10.0 apart from `sceneVersion`; 3.12.0 (11 November 2026, the figure's daily age, phase 2): `SettlementFacts.figureAge` (the cycle's recorded level) → `SceneParameters.figureAge` (a grown-up's day when body age is off, none while sketched), carried unchanged by the expansion; optional and not encoded when nil, so a composition without a level is bitwise 3.11.0 apart from `sceneVersion` (`MorningTierGoldenTests`, `FigureAgeSceneTests`); 3.13.0 (14 November 2026, the action pruning, `docs/research/2026-11-14-action-pruning.md` section 10): `SceneParameters.recovering`, true while E(t) of the last workout is above the resting threshold (0.1), whatever the posture, and `SceneSnapshot.recoveringUntil`, when it ends, so the expansion turns it off on time; both written only when set, so a composition at rest is bitwise 3.12.0 apart from `sceneVersion` (`MorningTierGoldenTests`; the recovering grid's own hash in `RecoveringSceneTests`); 3.14.0 (2 December 2026, D-UI-24, Roger's four kinds of slope): `SlopeTier.degrees` is −6° for Go (a downhill), 0° for Steady and a missing tier, 11° for Care and 18° for Recover (Go was 0°, Steady 5°); the tier each morning gets and `SlopeTier`'s raw values are unchanged, so every encoded snapshot is too and compositions and expansions are bitwise 3.13.0 apart from `sceneVersion` (`MorningTierGoldenTests`); 3.15.0 (25 December 2026, D-UI-25, a clear first minute): the figure is never faded (`SceneParameters.figureOpacity` is always 1; a body-age range wider than 1.5 years to either side used to fade it, to 0.7 at 3 years), and the reason of the recorded figure age travels beside its level (`SettlementFacts.figureAgeCause` → `SceneParameters.figureAgeCause`, VitalsCore's `FigureAgeCause`, optional and not encoded when nil, never one without the other), so the widget can say today's reason, with the time the record was written in the snapshot (`SceneSnapshot.figureAgeSetAt`), which ends the morning in which the widget leads with that reason; beside the day's sentence travels what it asks for (VitalsCore's `DayAdvice`: ActionEngine's lines → `SceneInputs.advice` → `SceneParameters.advice`, and `SceneSnapshot.eveningAdvice` for the line from 20:00; nil without a sentence and beside a sentence about the system), so the widget words its own line and reads no sentence back; and the day's numbers beside the person's usual ones travel as one optional value (VitalsCore's `DayReadout`: `SceneInputs.readout` → `SceneParameters.readout`; last night's hours beside the usual night, the week's recovery off the usual in per cent, the typical day's steps beside the goal, and whether his age is the morning before's for the same reason), from today's settled report only, put together in AppCore's `UsualDay.swift` from the one rule each that Home prints too; the level, its reason and these numbers end with last night (`AppCore.LastNight`), whose end the snapshot carries for Home (`SceneSnapshot.lastNightUntil`); everything else is bitwise 3.14.0 apart from `sceneVersion` (`MorningTierGoldenTests`, `FigureAgeSceneTests`, `AdviceSceneTests`); 3.16.0 (1 January 2027, D-UI-35): a picture without an age of today carries who he was last (`lastFigureAge`) and draws him so (`drawnFigureAge`), where it drew the reference, a child; with an age of today, and where none was ever known, bitwise 3.15.0 apart from `sceneVersion` |
| ActionEngine | 1.2.0 | 新决定按新库；旧决定按旧模板重渲染 |
| SceneRendering | 3.43.0 | Drawing only: no stored data or engine output depends on it. A bump records a change in what a build draws (the picture, the figure's poses, a new body); each version's note is in `SceneRendering.swift`, the pin in `SceneRenderingPackageTests`, and `tools/figure-rig/app-probe/run.sh check`'s `release-poses` digests say which of Release's poses moved. Lanes that bump it in parallel take the next free number when they merge (3.16.0 to 3.18.0 and 3.19.0, 11 November 2026; product v3's 3.21.0 and 3.22.0, built in parallel with the work branch's own 3.21.0 and 3.22.0, are 3.23.0 and 3.24.0 since its merge into the work branch, 17 November 2026; the idle minute's and the four slopes' 3.30.0, built in parallel on 2 December 2026, are 3.30.0 and 3.31.0 since both met on `claude/drawn-frames-handover`; CHANGELOG) |
| Experiment | 1.3.0 | 周分析口径; 1.3.0 (25 December 2026, D-UI-25 item 7): the first stretch of a session has the day's own length, which the focus button names, and is not drawn. The randomization protocol is `rhythm-2x2-v2`; units keep the probabilities they were drawn with, so those of both protocols go into one analysis, whose tag stays `analysis-v2` ([the paper](plans/2026-12-25-focus-first-stretch.md)) |
| Insights | 1.4.0 | 历史报告重算一次; the figure's daily age carries its own rules version, `DailyFigureAge.version` 1.0.0 (10 November 2026: rule A of the design note, moved from the replay lab unchanged), recorded in every `figureAgeShadow` record; a change to its weights, clips, cuts, history or overrides bumps it, and it does not bump the package version while no report or other data product reads it (so no stored report is rebuilt); 1.4.0 (9 November 2026, engines review E1): the rows Insights rebuilds the engine's windows from carry each night's labels as the engine's later days read them (`DailyEngineOutput.persistentLabels(relabel:)`, `Ingestion.InsightsNightRows`), so an R1 night the next night did not confirm is back in the band, the typical ranges, the week's count and the charts from the next day on, as in the engine; 1.3.0: a night whose band position alone is unavailable shows Recover when the acute layer is yellow or red or "something's off" is likely (display only), and bedtimes wrap to 0, not 1440. Chart-only values computed on read (`SeriesPoint.rolling7`) do not bump (LP5 G7 exception, recorded in `Insights.swift`; kept at the 23 October lanes integration, which checked that only the charts read them; Roger may still reject it) |

- 改引擎输出的提交必须升版，并在测试里更新按位指纹。Since TS-4 (1 November 2026) each bitwise fingerprint carries two values,
  selected by `PlatformFingerprint.expected(macOS:linux:)` (`Tests/TestSupport`), because Darwin's libm and glibc round some
  results differently in the last place (B3). The macOS value is the authority: re-pin it from a Mac run. The glibc value only
  guards the Linux check: recompute it on Linux from the same source. The decisions the fingerprints feed are pinned once for
  both platforms (`CrossPlatformDecisionTests` and `EngineDecisions` in ModelEngineTests; the weather timelines in
  `ForecastVersionParityTests`, SceneEngineTests). Re-pin those only when a decision changes; a decision that differs between the
  platforms fails on both. Swift does not fuse `a*b + c` into an FMA on either platform (checked 1 November 2026: separate
  multiply and add on arm64-apple-macosx and on x86_64 Linux, even for an FMA-capable CPU), so the libm calls are the only known
  source of the difference.
- 编码与存储契约（`FeatureKey` 的原始值、`lnRMSSD` 等键名、事件 detail 的 JSON 形状）只追加、不改名；旧 JSON 缺键按旧口径解。
  The exceptions are the pre-launch removal of schemas V1–V3 (28 October 2026), the pre-launch move of the three array columns to
  explicit `Data` in 5.0.0 (owner decision 10, 1 November 2026), which migrates every value and changes no engine output (section 5),
  and the weekly prune of superseded `engineRun` and `dailyReport` rows (Roger, 9 November 2026: "清理旧记录加索引"; section 5),
  which removes only rows no reader reads any more and changes no output; otherwise schema changes are additive and the event log is
  append-only. The four indexes of 9 November 2026 live on the store file, not in the model (section 5), so they changed no schema
  version and no stored value. The backup envelope's JSON shape did not change with 5.0.0; its `schemaVersion` follows the schema's
  major (5), and backups from 1 to 5 import. The envelope's members, closed sets and samples are pinned by
  [schemas/backup-envelope.schema.json](schemas/backup-envelope.schema.json) and its tests (section 5).
  A retired value keeps decoding: since AgeEngine 3.7.0 (2 November 2026) the age estimate no longer writes a `systolicBP`
  contribution or `interval.hypertensionUpperExtension`, and the lag state no longer a `systolicBP` level; `ageWeekly` events,
  `_ageWeekly` and `_ageLag` rows and backups written before still decode, the readers skipping those entries
  (`AgeMetric.retiredRawValues`, `AgeCodableTests`). Any other unknown metric still fails to decode.
- 回放实验室的随机流编号只追加（R-P7-43），已用过的种子不复用于新的预注册。
- macOS 的 debug 构建以 `-O` 编 ModelEngine 与 Experiment（缘由写在 `Package.swift`），不改语义。

## 7. 平台边界

| 在 Linux 上编、测（云端自查 `tools/linux-check/`） | 只能在 macOS 上编 |
|---|---|
| VitalsCore、ModelEngine、AgeEngine、SceneEngine、ActionEngine、Experiment、Insights、FocusSession、FigureRig；HealthKitSource（配 `os` 替身，HealthKit 那几个文件跳过）；Ingestion 里只 import 纯包的文件；EngineReplayLab / CLI；CalibrationTrial / CLI and ForecastScoring；以及它们的测试；since TS-5 (2 November 2026) Storage's two Foundation-only envelope files (`ExportEnvelope*.swift`) with the export schema tests in `StorageTests/Schemas/` (all but the Mac-only `BackupContainerSchemaTests`); since D-UI-17 (9 November 2026) SceneRendering's picture light by the time of day (`SceneDaylight.swift` with its constants) and `SceneDaylightTests`; since picture 2 (10 November 2026) its composition, and since 21 November 2026 the Notebook handle's rule (`SceneNotebookHandle.swift`, `SceneNotebookHandleTests`); since 9 November 2026 Storage's index step (`VitalsStoreIndexes.swift`, Foundation and SQLite) with `StoreIndexesSQLiteTests` against the system SQLite, when libsqlite3-dev's header is installed (`tools/linux-check/sqlite3-shim/`); since 27 November 2026 WidgetCore's drawn-figure arithmetic (`DrawnFigureLoops`, `DrawnFigurePrototype`, `DrawnFigureTimeline`, `DrawnFigureStartFrame`: `pureWidgetCore`, with `DrawnFigureLoopsTests` and `DrawnFigureStartFrameTests`; since 28 November 2026 the drawn packs' `DrawnFigureAges` and `DrawnFigurePlays` with `DrawnFigureAgesTests` and `DrawnFigurePrototypeTests`, and since 25 December 2026 what reads a scene, `DrawnFigurePrototype+Scene.swift` with `DrawnFigureAgesSceneTests` and `DrawnFigurePrototypeSceneTests`) and SceneRendering's `DrawnFigureStopwatch` with its tests; since 25 December 2026 all of AppPresentation's `Readouts/` with its tests (all but `FigureAgeReadoutTests` and `NotebookWeekTests`), beside its `Motion/` and the few pure files of its other folders that `Package.swift.linux` names。另可在探测包里编：WidgetCore 的 Live Activity 呈现 | Storage（SwiftData、CryptoKit）、WhoopClient、AppCore、the rest of AppPresentation、SceneRendering、WidgetCore、InspectCore / lr-inspect、Ingestion 的其余文件、App / Widget / UITests |

正式的回放数字与合入前的验证一律在 macOS 上跑（owner 的 Mac，`tools/mac-close-out.sh`）。

Since TS-4 (1 November 2026) the full Linux run (`tools/linux-check/run.sh`) is expected to be fully green. The bitwise
fingerprint tests carry a glibc value beside the macOS one (section 6), so `run.sh` no longer skips tests named with 指纹 or 逐位:
any failed test, a non-zero exit without a named test, or a run without the Swift Testing summary (a crash) fails it. Known
issues (`withKnownIssue`) are not failures. The glibc values were computed with Swift 6.2.4 on Ubuntu 24.04 (glibc 2.39, x86_64
with FMA), the image `setup-swift.sh` installs; another glibc or CPU may round differently again. Linux numbers stay previews:
the macOS values remain the authority. `CLAUDE.md` still says that roughly 16 fingerprint tests are known Linux failures; that
sentence is Roger's to update.

**The Mac-only packages' tests on Linux (28 December 2026).** `tools/linux-check/app-tests/run.sh` builds AppCore, AppPresentation,
WidgetCore, SceneRendering, InspectCore, Ingestion and WhoopClient with their tests against the type check's stand-ins, which work as
far as the tests need them (rows in memory for SwiftData, a keychain in memory, real SHA-256, AES-GCM and PBKDF2, a small bitmap), and
runs them. The table above says what Linux compiles from Apple-free sources; this is a second kind of evidence, about the logic above
the frameworks, and the Mac's result decides wherever the two differ. The tests that need the frameworks themselves (a renderer, a
picture's pixels, a file left out of a backup, SQLite's own files) are listed one by one in its `known-gaps.txt`; any other red test
fails the run, and so does a listed one that passes. Two things it cannot see are checked elsewhere: SIL-stage diagnostics of the test
targets it does not build (`app-typecheck/silcheck.sh tests`), and a public default argument that names a value of CoreGraphics in a
file that imports only Foundation, which Linux accepts and the Mac rejects (`tools/repo-check`, `defaults`).

**Slow type-checks (12 November 2026).** The Mac's type checker is slower than Linux's on long chained expressions: the Mac round
on `78226561` stopped at its compile step on one expression in `HomeLivelyTests` ("unable to type-check this expression in
reasonable time", Xcode 26.3) that Linux had accepted after 10.7 s. `tools/linux-check/typecheck-time.py` compiles with the
frontend's timing warnings (`-Xfrontend -warn-long-expression-type-checking=2000 -Xfrontend -warn-long-function-bodies=6000`,
ms of the frontend's CPU time) and fails on every expression or function body over them, with its file, line and time:
`run.sh` type-checks every module of the Linux package again after its build (SwiftPM's own commands with `-typecheck`, so
every file on every run; about 1.5 minutes on 4 cores; `LINUX_CHECK_TYPECHECK_TIME=0` skips it for a quick filtered run, never
before a Mac round), and `app-typecheck/` adds the flags to its full-body steps (App, Widget, UITests, the Mac-only packages and
test targets) and lists the offenders at the end of `run-all.sh`. The limits were measured on the 4-core cloud container with
Swift 6.2.4: the rejected expression 10.7 s (its function 10.75 s); the slowest the Mac had compiled 2.9–3.8 s for an
expression and 5.2 s for a function (five places in test code, rewritten the same day; the function's time was a `for` loop's
untyped literal, which counts toward its function only); the slowest left 1.2–1.5 s for an expression and 4.7 s for a function
body (EngineReplayLab's `menstrualRecordsGrid`, no expression in it over 0.45 s). A reported line is fixed by breaking it into
explicitly typed steps (`CLAUDE.md`), with no change in behaviour. The guard cannot see what only the Mac's SDK makes slow (its
overloads), and a machine or toolchain change moves every time: measure again with low limits (the script's docstring) before
moving them.

## 8. 测试

- 每个库一个测试 target（Swift Testing）。必须 `swift test --no-parallel`：建 `ModelContainer` 的 suite 串行才稳。
- **慢测试**：规模本身就是目的的测试（蒙特卡洛、多种子收敛、长序列）默认跑缩小版，完整版打 `.slowGate`，`DV_SLOW_TESTS=1` 才跑。
- **源码守门**（`Tests/VitalsCoreTests`、`Tests/InsightsTests`）：字串目录的语义键与双语齐全、界面字面量无中文、不写死字号、
  Insights 不读时钟 / 不用随机源、无第三方依赖、隐私清单「不追踪、不收集」、随包字体、记号目录与颜色令牌（`NotebookFontTests`、
  `NotebookMarkCatalogTests`、`NotebookColorTests` 核对令牌表、colorset 与对比度，`NotebookTextStyleTests` 核对字样的缩放；
  记号与颜色的生成物另由 `tools/notebook-icons/build.py --check` 逐字节核对）。Since research BG-1 (1 November 2026)
  `SignpostGuardTests` keeps `os` and signposts out of the pure packages and every `OSSignposter` in its subsystem's one file
  (`AppCoreSignposts`, `IngestionSignposts`, `HealthKitSignposts`, `StorageSignposts`, `WidgetSignposts`: subsystem
  `com.longroad.app`, categories `pipeline`, `healthkit`, `engine`, `store`, `widget`).
- **金标准**：实验分析与 Joseph 更新的期望值由 `tools/*.py` 参考实现生成，测试里写明出处。
- **UI 测试**（`UITests/`）：app 以 `-DVUITest <场景>` 启动 DEBUG 专用组合（临时库、桩数据源、脚本化购买），只按 `AccessibilityID` 定位；
  另有截图巡览与无障碍审计（审计规则写在 `AccessibilityAuditTests` 的类型注释里）。

## 9. 扩展时照这几条做

- **加一个 HealthKit 读项**：`HealthReadItem` 加一项（受众、用途说明两种语言）→ 读取与映射测试 → 规格第 4 节 → 隐私政策两份逐字同步
  （`PrivacyPolicyContent` 与 `docs/privacy-policy.md`）→ 实机清单加一项。
- **加一个引擎特征或改阈值**：先看规格第 15 节；会触发推送的，先在阶段 7 计划第 6.2 节的格式下预注册、再回放；`FeatureKey` 追加在末尾；
  升 ModelEngine 版本；更新指纹。
- **加一个屏**：视图模型进 AppPresentation，读写经端口协议，组合根在 `App/AppEnvironment` 里遵守；字串用语义键经 `tools/strings.py add`
  （英文句首大写）；样子只用 Field Notebook 的令牌、字样与组件（`Shared/Notebook`、`App/Notebook`），不写死颜色与字号；
  给 `AccessibilityID`、巡览站点与审计用例（深色另审一遍）。
- **加一个后台任务或通知**：调度只在 app target 的适配器里；AppCore 只出决定。日动作永不推送。
- **Add or rename a name the phone keeps data under** (a defaults key, an event kind, a feature key, a file, a Keychain item, a
  widget kind, a notification prefix): add it to `StoredNameGuardTests` in the same commit; a rename moves the old value in a
  migration first (section 5, "Stored names").
- **加一个包**：在 `Package.swift` 的依赖旁写明理由；纯逻辑包同时加进 `tools/linux-check/Package.swift.linux`；进不进 widget 的链接集合要在
  `project.yml` 里显式决定。
