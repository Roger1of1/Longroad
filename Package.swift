// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LongroadKit",
    // 最低系统 iOS 26（owner 2026-10-08 裁定，升 Xcode 27 也不改）：iOS 27 才有的读项与 API（有限历史、锻炼心率区间、RMSSD）
    // 按系统版本开关（`#available`；Xcode 27 之前的工具链编不进那几个符号，另套 `#if compiler(>=6.4)`），还没升 iOS 27 的 iPhone 也能装。
    // `project.yml` 的 deploymentTarget 与这里保持同一个值（阶段 3 Task 1）。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
        .library(name: "WhoopClient", targets: ["WhoopClient"]),
        .library(name: "Storage", targets: ["Storage"]),
        .library(name: "HealthKitSource", targets: ["HealthKitSource"]),
        .library(name: "Ingestion", targets: ["Ingestion"]),
        .library(name: "ModelEngine", targets: ["ModelEngine"]),
        .library(name: "AgeEngine", targets: ["AgeEngine"]),
        .library(name: "SceneEngine", targets: ["SceneEngine"]),
        .library(name: "FocusSession", targets: ["FocusSession"]),
        .library(name: "Experiment", targets: ["Experiment"]),
        .library(name: "ActionEngine", targets: ["ActionEngine"]),
        .library(name: "SceneRendering", targets: ["SceneRendering"]),
        .library(name: "AppCore", targets: ["AppCore"]),
        .library(name: "WidgetCore", targets: ["WidgetCore"]),
        // 阶段 6 灰盒 UI：呈现层（`@Observable @MainActor` 视图模型 + 纯函数判定，经端口协议读写组合根）。只进 app，widget 不链接。
        .library(name: "AppPresentation", targets: ["AppPresentation"]),
        // 阶段 7 Task 3：数据产品（纯值、确定性；裁定 R-P7-2）。app 链接它，widget 不链接（组件只读快照里渲染好的字与档位）。
        .library(name: "Insights", targets: ["Insights"]),
        // Mac 端真实数据核对工具：`swift run -c release lr-inspect <store 目录>`。不进 app / widget 的链接集合（project.yml 不列它）。
        .executable(name: "lr-inspect", targets: ["lr-inspect"]),
    ],
    targets: [
        // 阶段 4 收口：各测试 target 共用的慢测试门控（`SlowTests` 与 `.slowGate`，环境变量 DV_SLOW_TESTS=1 跑全量）。
        // 只被测试 target 依赖，不是 product、不进 app 与 widget 的链接集合；源码放在 Tests/ 下以示它只属于测试。
        .target(name: "TestSupport", path: "Tests/TestSupport"),
        // 阶段 4 Task 3：带 `Resources/Holidays.json`（按地区的静态休息日表，`HolidayCalendar.bundled(region:)` 经 Bundle.module 读）。
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
        .target(name: "WhoopClient", dependencies: ["VitalsCore"]),
        .testTarget(name: "WhoopClientTests", dependencies: ["WhoopClient"]),
        .target(name: "Storage", dependencies: ["VitalsCore"]),
        // ST-2 (1 November 2026): `Tests/StorageTests/Fixtures/` holds fixture stores and their README. `StoreFixtureTests`
        // reads them by path (`#filePath`); they are neither compiled nor bundled.
        // TS-5 (2 November 2026): TestSupport (the JSON Schema validator and the schema files under docs/schemas/), VitalsCore and
        // FocusSession (the export schema tests pin the schemas' closed sets to `StatusTier`, `ContextLabel`, `FocusKind` and
        // `EndReason`). `Schemas/` holds those tests; tools/linux-check runs the Foundation-only ones on Linux.
        .testTarget(name: "StorageTests", dependencies: ["Storage", "TestSupport", "VitalsCore", "FocusSession"], exclude: ["Fixtures"]),
        // 阶段 3 Task 1：`HealthProfileReading.biologicalSex()` 返回 `ModelEngine.Sex`，故加 ModelEngine。
        // 阶段 3 Task 12：`HealthKitSource.intradayBuckets` 返回 `SceneEngine.ActivityBucket`，故加 SceneEngine（它只依赖 VitalsCore）。
        .target(name: "HealthKitSource", dependencies: ["VitalsCore", "ModelEngine", "SceneEngine"]),
        .testTarget(name: "HealthKitSourceTests", dependencies: ["HealthKitSource", "ModelEngine", "SceneEngine"]),
        // 阶段 3 Task 11：结算接进年龄引擎（AgeEngine）与体型平滑状态（SceneEngine 的 BodyShapeState / BodyShapeSmoother）。
        // 阶段 7 Task 3：加 Insights（结算写 `DailySettlement` 前调它的准备度核心——显示档、haze、置信、「有点不对劲」三级，T19 / T21 接线）。
        .target(
            name: "Ingestion",
            dependencies: [
                "VitalsCore", "WhoopClient", "Storage", "HealthKitSource", "ModelEngine", "AgeEngine", "SceneEngine", "Insights",
            ]
        ),
        // 阶段 7 Task 19：加 Insights（结算写的 `dailyReport` 事件解回报告、按库重建的报告与结算时的逐位相同）。
        .testTarget(
            name: "IngestionTests",
            dependencies: ["Ingestion", "Storage", "HealthKitSource", "ModelEngine", "AgeEngine", "SceneEngine", "WhoopClient", "Insights"]
        ),
        // 阶段 2 计算引擎。只依赖 VitalsCore；不 import SwiftData / HealthKit / os(Global Constraints)。
        //
        // 阶段 4 收口：macOS 上的 debug 构建（`swift test`、`swift build`、Mac 端工具的 debug 版）以 `-O` 编本 target。
        // 缘由：`swift test --no-parallel` 的时间几乎全花在未优化的引擎逐日推进上（泛型元数据查找、区间迭代），开 `-O` 后默认套件
        // 从约 180 秒降到约 65 秒，不必再把引擎的长序列性质测试门控掉。不改语义：Swift 的 `-O` 不开 fast-math，溢出与 precondition
        // 照常陷入；本 target 没有 `assert` / `#if DEBUG`；比特级的版本指纹测试在 `-O` 下同样全过（与 release 构建一致）。
        // 只作用于 macOS：iOS 上的 app / widget 的 Debug 构建（Xcode）不受影响，仍是 `-Onone`。要在 lldb 里单步引擎测试时临时去掉这一行。
        .target(
            name: "ModelEngine", dependencies: ["VitalsCore"],
            swiftSettings: [.unsafeFlags(["-O"], .when(platforms: [.macOS], configuration: .debug))]
        ),
        // TS-1 (1 November 2026): adds TestSupport (the DLM's simulation-based calibration has a full-size run behind `.slowGate`).
        .testTarget(name: "ModelEngineTests", dependencies: ["ModelEngine", "VitalsCore", "TestSupport"]),
        // 阶段 3 三个纯值语义引擎包（依赖边界见阶段 3 计划 Global Constraints）。
        // AgeEngine 带 `Resources/LifeTables.json`（阶段 3 Task 5 寿命表，`LifeTable.bundled(region:)` 经 Bundle.module 读）。
        .target(name: "AgeEngine", dependencies: ["VitalsCore", "ModelEngine"], resources: [.process("Resources")]),
        .testTarget(name: "AgeEngineTests", dependencies: ["AgeEngine", "VitalsCore", "ModelEngine"]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        // 阶段 7 Task 3 数据产品包（裁定 R-P7-2）：纯值语义，依赖 {Foundation, VitalsCore, ModelEngine, AgeEngine}；不 import SwiftData /
        // HealthKit / os / SwiftUI，包内不读时钟、不用 `Calendar.current` / `TimeZone.current`、不用系统随机源（`InsightsSourceGuardTests` 扫源码）。
        // 不依赖 Experiment / ActionEngine / SceneEngine：它们的状态由 AppCore 映射成中立的输入事实。
        .target(name: "Insights", dependencies: ["VitalsCore", "ModelEngine", "AgeEngine"]),
        // 阶段 7 Task 23：加 TestSupport（400 天图表序列的性能测试打 `.slowGate`）。
        .testTarget(name: "InsightsTests", dependencies: ["Insights", "VitalsCore", "ModelEngine", "AgeEngine", "TestSupport"]),
        .testTarget(name: "SceneEngineTests", dependencies: ["SceneEngine", "VitalsCore", "TestSupport"]),
        .target(name: "FocusSession", dependencies: ["VitalsCore"]),
        .testTarget(name: "FocusSessionTests", dependencies: ["FocusSession", "VitalsCore"]),
        // 阶段 4 规格第 9 节个人随机化实验：纯值语义，依赖 {Foundation, VitalsCore, FocusSession}；不 import SwiftData / HealthKit / os，
        // 包内不读时钟、不用系统随机源（随机化只经 `ArmRandomizer` 的计数器式 SplitMix64）。widget 不链接它。
        // 阶段 7 Task 9（裁定 R-P7-B10）：与 ModelEngine 同一理由、同一写法，macOS 的 debug 构建以 `-O` 编本 target——臂依赖停止的零假设
        // 模拟每条序列要做 45 次周分析，未优化时缩小版约 66 秒、开 `-O` 后约 6 秒；不改语义（不开 fast-math，precondition 照常陷入，
        // 与 Python 的金标准对拍照过）。iOS 的 Debug 构建（Xcode）不受影响。
        .target(
            name: "Experiment", dependencies: ["VitalsCore", "FocusSession"],
            swiftSettings: [.unsafeFlags(["-O"], .when(platforms: [.macOS], configuration: .debug))]
        ),
        .testTarget(name: "ExperimentTests", dependencies: ["Experiment", "FocusSession", "VitalsCore", "TestSupport"]),
        // 阶段 4b 规格第 8 节动作引擎：纯值语义，依赖 {Foundation, VitalsCore, ModelEngine, AgeEngine, FocusSession}；不 import SwiftData /
        // HealthKit / os，包内不读时钟、不用系统随机源，窗口按 dayIndex 取（阶段 4b 计划 Global Constraints）。FocusSession 给 Task 14 的
        // 走动进度（只读会话段）。Experiment 不依赖它、它也不依赖 Experiment；widget 不链接它（只读快照里的字幕文本）。
        .target(name: "ActionEngine", dependencies: ["VitalsCore", "ModelEngine", "AgeEngine", "FocusSession"]),
        .testTarget(
            name: "ActionEngineTests",
            dependencies: ["ActionEngine", "ModelEngine", "AgeEngine", "FocusSession", "VitalsCore", "TestSupport"]
        ),
        // 只读 SceneParameters 画图的 SwiftUI 包；快照测试在 macOS `ImageRenderer` 里跑。
        // The watercolor art (D-UI-13): `Resources/watercolor-*.png`, read through `Bundle.module` by `WatercolorArt`, written by
        // tools/watercolor-art/build_scene_art.py and build_sky_pieces.py (the sun, the moon, the clouds and the rain, D-UI-32).
        // The figure's skeleton (D-UI-13 and the parts lab): pure values on Foundation only, no SwiftUI, CoreGraphics or clock, so it
        // builds and tests on Linux. It turns time and walk parameters into `FigurePose`, which SceneRendering draws. Its resources
        // are the parts lab's action clips (`FigureActionPlayer`), copied by tools/figure-rig/sync_clips.py.
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .testTarget(name: "FigureRigTests", dependencies: ["FigureRig"]),
        // FigureRig: SceneRendering draws its `FigurePose` (the figure's parts, `Resources/figure-part-*.png`, written by
        // tools/watercolor-art/build_figure_parts.py). So FigureRig joins the widget's link set through SceneRendering.
        .target(name: "SceneRendering", dependencies: ["SceneEngine", "VitalsCore", "FigureRig"], resources: [.process("Resources")]),
        .testTarget(name: "SceneRenderingTests", dependencies: ["SceneRendering", "SceneEngine", "VitalsCore", "FigureRig"]),
        // 主 app 进程的服务层；不 import ActivityKit / WidgetKit / BackgroundTasks / UserNotifications。
        // 阶段 4 Task 8：加 Experiment（会话按实验计划预排、单元入库）；ModelEngine 原本经 Ingestion 传递可见，
        // `ExperimentContextBuilder` 直接读 `DailyEngineOutput`，改为显式依赖。
        // 阶段 4b Task 16：加 ActionEngine（结算后的日动作决定、采纳与校准落事件、字幕行、W 接周报口；`ActionService` 等）。
        // 阶段 7 Task 3：加 Insights（`InsightsService` 组装完整报告、周报、序列、关联并落事件，T19 起）。
        .target(
            name: "AppCore",
            dependencies: [
                "Ingestion", "AgeEngine", "SceneEngine", "FocusSession", "Experiment", "ActionEngine", "ModelEngine", "Storage",
                "HealthKitSource", "Insights",
            ]
        ),
        // 阶段 5 copy-en：加 TestSupport（字幕宽度量尺 `SubtitleWidth`，系统状态句的宽度测试用）。
        // 阶段 7 Task 3：加 Insights（haze 与 `SceneComposer` 线稿态的对拍、心率桶门槛与 `DataQualityAssessor` 的对拍放这里）。
        .testTarget(
            name: "AppCoreTests",
            dependencies: [
                "AppCore", "Ingestion", "AgeEngine", "SceneEngine", "FocusSession", "Experiment", "ActionEngine", "ModelEngine", "Storage",
                "HealthKitSource", "WhoopClient", "TestSupport", "Insights",
            ]
        ),
        // 阶段 3 Task 14：widget 进程的纯逻辑（只读快照 → 时间线条目、占位判定、年龄行标志、会话按钮状态、Live Activity 的呈现选择）。
        // widget 不链接 AppCore（它拖着 Ingestion / WhoopClient / ModelEngine / AgeEngine），这些逻辑又必须有测试，故单独成包；
        // 依赖只在 widget 的链接集合 {Storage, SceneEngine, FocusSession, SceneRendering, VitalsCore} 之内。不 import WidgetKit / ActivityKit。
        // Since 28 October 2026 that link set also holds FigureRig, which comes with SceneRendering (the figure's pose types and
        // skeleton: pure values on Foundation, no engine).
        .target(name: "WidgetCore", dependencies: ["Storage", "SceneEngine", "FocusSession", "SceneRendering", "VitalsCore"]),
        .testTarget(
            name: "WidgetCoreTests",
            // AppCore 只进测试 target：核对组件读「隐藏年龄行」与主 app 写偏好是同一份 JSON（widget target 本身不链接 AppCore）。
            // Insights likewise: the widget's words name as many nights as the Recovery page (`AppContractTests`).
            // TestSupport: a finger at every tenth of a minute has a full-size run behind `.slowGate` (26 December 2026).
            dependencies: ["WidgetCore", "Storage", "SceneEngine", "FocusSession", "SceneRendering", "VitalsCore", "AppCore", "Insights", "TestSupport"]
        ),
        // 阶段 6 灰盒 UI（裁定 R-P6-1）：视图模型与呈现判定，经 `Ports/` 里的十二个端口协议读写组合根（`AppEnvironment` 在 app target
        // 里逐个遵守）。依赖边界：{Foundation, Observation, AppCore, Ingestion, Storage, SceneEngine, FocusSession, Experiment, VitalsCore,
        // WhoopClient, Insights, AgeEngine, ActionEngine}；不 import SwiftUI / UIKit / HealthKit / StoreKit / ActivityKit / WidgetKit / UserNotifications。widget 不链接它。
        .target(
            name: "AppPresentation",
            // 阶段 6 T5：连接结果的映射要认 `WhoopError`（WhoopClient），显式声明，不靠 AppCore → Ingestion 的传递可见。
            // 2026-10-08：感觉打卡与详情层的端口要认 Insights 的类型（`FeelCheckIn`、`DailyReport`、`MetricSeries`…），同样显式声明。
            // 2026-10-10（Field Notebook 例外 E4）：身体年龄的早期估计与校准门（`BaselineAgeEstimate`、`CalibrationGate`、
            // `BodyAgePresentation`、`MetricContribution`）在 AgeEngine，`Readouts/` 的纯函数与 `InsightsPort.latestAgeWeekly()` 要认它们，显式声明。
            // 31 October 2026 ("See an example"): the example day's verdict is the action engine's own sentence (`ActionCopy`,
            // `ActionID`, `ActionParameters` in `Example/ExampleDay.swift`), declared explicitly as well.
            dependencies: [
                "AppCore", "Ingestion", "Storage", "SceneEngine", "FocusSession", "Experiment", "VitalsCore", "WhoopClient", "Insights",
                "AgeEngine", "ActionEngine",
            ]
        ),
        .testTarget(
            name: "AppPresentationTests",
            // 2026-10-10（E4）：加 AgeEngine（`Readouts/` 的测试造 `BaselineAgeEstimate`、核对 `CalibrationGate` 与 `AgeLineFormatter`）。
            // 25 December 2026 (D-UI-25): ActionEngine, whose sentences `SceneDayAdviceTests` puts behind the day's headline and the
            // sample days are held to.
            dependencies: [
                "AppPresentation", "AppCore", "Ingestion", "Storage", "SceneEngine", "FocusSession", "Experiment", "VitalsCore", "WhoopClient",
                "Insights", "AgeEngine", "ActionEngine",
                "TestSupport",
            ]
        ),
        // Mac 端真实数据核对（lr-inspect）：把手机上拷下来的库只读打开、在真实历史上跑引擎、出 Markdown 核对报告。
        // 报告逻辑全在 InspectCore（可测）；可执行 target 只做参数解析与打印。两者都只依赖现有的计算与存储库，
        // 不依赖 AppCore / HealthKitSource 的查询路径，也**不**进 app 与 widget 的链接集合（project.yml 不列它们）。
        // 阶段 7 Task 3：加 Insights（`lr-inspect` 第 12 节数据产品分布，T19 起）。
        .target(
            name: "InspectCore",
            // 阶段 7 T28：加 Experiment（第 12 节读 `experimentAnalysis` 事件里的有效性门，实机第 32 项的按臂应答率）。
            // LP6: CalibrationTrial (`lr-inspect lp6 <manifest>` runs the trial analysis on copied stores and encrypted exports).
            // RD-1: ForecastScoring (section 12 scores the issued tier probabilities against tomorrow's issued tier, EV-3 and EV-4).
            dependencies: [
                "Storage", "Ingestion", "ModelEngine", "AgeEngine", "SceneEngine", "VitalsCore", "Insights", "Experiment", "CalibrationTrial",
                "ForecastScoring",
            ]
        ),
        .testTarget(
            name: "InspectCoreTests",
            // 阶段 7 Task 19：加 Insights（第 12 节「数据产品分布」的样本报告）。
            dependencies: [
                "InspectCore", "Storage", "Ingestion", "ModelEngine", "AgeEngine", "SceneEngine", "VitalsCore", "Insights", "Experiment",
                "CalibrationTrial",
            ]
        ),
        .executableTarget(name: "lr-inspect", dependencies: ["InspectCore", "CalibrationTrial"]),
        // 规格 13 的误报率回放（阶段 3 承接清单第一节第 9 条）。不是 product、project.yml 不链接它：不进 app。
        // 依赖 Ingestion 是为了走生产的建行（FeatureRowBuilder）与打标签（ContextLabelSequencer）路径，不另写一套。
        // 实地核对 1（裁定 R-F1 的回放对照）：加 AgeEngine（坡度档 `StatusItem.tier`）与 ActionEngine（动作 D 单夜骤降的阈值），只读常量与纯函数。
        // 阶段 7 Task 3：加 Insights（T21 的「有点不对劲」Y 表等在实验室里直接调它的纯函数）。
        .target(
            name: "EngineReplayLab", dependencies: ["ModelEngine", "VitalsCore", "Ingestion", "AgeEngine", "ActionEngine", "Insights"]
        ),
        .testTarget(name: "EngineReplayLabTests", dependencies: ["EngineReplayLab", "ModelEngine", "VitalsCore", "Ingestion", "Insights", "TestSupport"]),
        // 完整回放的命令行入口：`swift run -c release EngineReplayCLI --preset full --output <路径>`。
        .executableTarget(name: "EngineReplayCLI", dependencies: ["EngineReplayLab"]),
        // LP6 personal-calibration trial analysis (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md; how to run it:
        // docs/plans/2026-10-31-lp6-trial-analysis.md). Pure and deterministic, Foundation only, Linux-tested; not a product and not
        // in project.yml, so never linked into the app or widget. The analysis works on its own neutral types; the adapters from
        // the stored records (SceneEngine) and check-ins (Insights) are one file, `TrialAdapters.swift`.
        .target(name: "CalibrationTrial", dependencies: ["VitalsCore", "SceneEngine", "Insights"]),
        .testTarget(name: "CalibrationTrialTests", dependencies: ["CalibrationTrial", "SceneEngine", "Insights", "VitalsCore"]),
        // `swift run -c release CalibrationTrialCLI synthetic` (any platform) or `... development|final <manifest.json>` on decrypted
        // exports. Copied stores go through `lr-inspect lp6 <manifest.json>` (macOS: it opens SwiftData stores).
        .executableTarget(name: "CalibrationTrialCLI", dependencies: ["CalibrationTrial"]),
        // EV-3 (docs/research/2026-11-01-backend-and-prediction-research.md): proper scores for offline evaluation (the RPS and its
        // skill scores, CORP reliability for binary events, Student-t and normal CRPS and log score, PIT and interval coverage). Pure
        // and deterministic, Linux-tested; not a product and not in project.yml, so never linked into the app or widget. A target of
        // its own so that the replay lab, lr-inspect and the LP6 trial analysis can each use it without depending on one another.
        // ModelEngine: the engine's Student-t CDF and quantile (`DeterministicStats`, a VitalsCore type), so a PIT is the engine's own.
        .target(name: "ForecastScoring", dependencies: ["ModelEngine", "VitalsCore"]),
        .testTarget(name: "ForecastScoringTests", dependencies: ["ForecastScoring", "ModelEngine", "VitalsCore"]),
    ]
)
