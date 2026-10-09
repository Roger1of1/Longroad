# Longroad

**An on-device iOS readiness app. Works with Apple Watch alone or with WHOOP; auditable rules, no server, one glanceable hillside.**

配 Apple Watch 的个人身体状态 app（WHOOP 5.0 / MG 可选，双持时夜间数据取 WHOOP）。全部计算在设备端，没有服务器、没有账号、
不接任何第三方 SDK。iOS 26 起可装（iOS 27 才有的功能按系统版本开关），Swift 6.2、SwiftUI、SwiftData。

---

- [它是什么](#它是什么)
- [现状](#现状)
- [架构一览](#架构一览)
- [仓库结构](#仓库结构)
- [上手](#上手)
- [测试](#测试)
- [设计原则](#设计原则)
- [文档](#文档)

## 它是什么

一眼产品，不是数据产品。打开 app 或看一眼组件，只有一个卡通小人在山坡上：坡度是身体今天的阻力，小人走到哪是今天走到哪，
天空是接下来一到三小时的精神预报，点一下他才给一行精确的年龄差值。

底下跑的是个体化状态模型（折扣 DLM、急性变化检测、确认层、长期趋势）、基准年龄与微生命、两过程精神预报、活动识别、日动作与周报、
个人随机化实验。全部规则可审计、全部在设备端；画上不出现度量数字（UI 定稿中：D-UI-8 在 app 屏画面之外加读数区，D-UI-9 定了 Field Notebook 风格，
见 `docs/specs/ui-design-decisions.md`，分支 `claude/ui-design-discussion`）。

| | |
|---|---|
| 产品名 | Longroad（App Store：「Longroad: Daily Readiness」；开发代号 DualVitals） |
| 标识符 | 前缀 `com.longroad.app`；App Group `group.com.longroad.app`；URL scheme `longroad://`；WHOOP 回调 `longroad://whoop/callback` |
| 内购 | `com.longroad.app.unlock`（$8.99 一次性解锁）、`com.longroad.app.trial14`（14 天试用） |
| 平台 | iPhone，iOS 26+；Apple Watch 提供 HealthKit 数据（没有表端 app） |

## 现状

**后端与灰盒 UI 全部完成，合入 `main`（2026-10-09）**。剩下的是 UI 定稿（美术与版式）和上架的人工项。
逐任务的结果、仍有效的 owner 裁定、阻断与下一步见 [docs/progress.md](docs/progress.md)；历史见 [CHANGELOG.md](CHANGELOG.md)。

| 阶段 | 内容 | 状态 |
|---|---|---|
| 1–3 | 数据地基、模型引擎、场景与专注 | 已合入 |
| 4 / 4b | 算法（实验、预报校准、假日、换设备…）、动作引擎 | 已合入 |
| 5 | 英文文案、购买与数据权利、运维加固 | 已合入 |
| 6 | 灰盒 UI（付费墙、引导、设置、场景屏、专注、组件、方法页、本地化、无障碍） | 已合入；美术与版式定稿中 |
| 7 + 车道 I | 算法与数据（数据产品 Insights、急性层 A3、标签、心肺通道…）、只戴 Apple Watch | 已合入 |

| 引擎 | 版本 |
|---|---|
| ModelEngine | 2.19.0 |
| AgeEngine | 3.6.0 |
| SceneEngine | 3.6.0 |
| ActionEngine | 1.2.0 |
| Experiment | 1.2.0 |
| Insights | 1.2.0 |

最近一次全量验证（owner 的 Mac，2026-10-09）：`swift test` 全量 3,576 条全过，app 与 widget 零警告，XCUITest 24 条全过。
正式回放数字在 [docs/replay-results.md](docs/replay-results.md)（终版第 37 节，两组种子硬预算全过）。

## 架构一览

```
App / Widget（Xcode targets）
  └─ AppPresentation（视图模型，经端口读写组合根）· SceneRendering（画山坡）· WidgetCore
       └─ AppCore（触发中枢、场景 / 动作 / 实验 / 洞察 / 权益 / 通知 / 诊断 / 数据权利服务）
            └─ Ingestion（拉取、回填、结算、引擎服务、Apple 夜组装）
                 ├─ 计算引擎：ModelEngine · AgeEngine · SceneEngine · ActionEngine · Experiment · FocusSession · Insights
                 └─ 数据源与存储：WhoopClient · HealthKitSource · Storage
                      └─ VitalsCore（领域模型、日历、双语目录）
Mac 端工具：InspectCore / lr-inspect（真实数据核对）· EngineReplayLab / EngineReplayCLI（回放实验室）
```

计算引擎是纯值语义、确定性的（不读时钟、不用系统随机源、不依赖 SwiftData / HealthKit），同样的观测重放到同一天，输出逐位相同。
分层、数据流、存储、版本规则与扩展指南见 [docs/architecture.md](docs/architecture.md)。

## 仓库结构

```
.
├── App/                 iOS app target：组合根（AppEnvironment*）、系统框架适配器、视图、DEBUG 的 UI 测试工装
├── Widget/              WidgetKit 组件与 Live Activity
├── Shared/              app 与 widget 共用：Live Activity 属性、App Intents、字串目录 Localizable.xcstrings
├── Sources/             Swift 包 LongroadKit 的 16 个库与 2 个 Mac 端可执行
├── Tests/               每个库一个测试 target（Swift Testing），加共用的 TestSupport
├── UITests/             XCUITest：关键流程、截图巡览、无障碍审计
├── docs/                规格、计划、架构、进度、实机清单、回放结果、调研（索引见 docs/README.md）
├── tools/               工程生成、验证、核对、字串与参考实现脚本（说明见 tools/README.md）
├── .github/workflows/   macOS 验证（只手动触发，备用）
├── Package.swift        包与依赖（每条依赖旁写着理由）
├── project.yml          Xcode 工程声明（xcodegen；Longroad.xcodeproj 是生成物，不进仓库）
└── VERSION              app 的 MARKETING_VERSION
```

## 上手

要求：macOS 15+、Xcode 26.3+（Swift 6.2；Xcode 27 的升级步骤见 [docs/release/xcode27-upgrade-and-energy.md](docs/release/xcode27-upgrade-and-energy.md)）、
[xcodegen](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）。

```sh
git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"   # 每个克隆配一次：字串目录的合并驱动
swift test --no-parallel                  # 包的快速套件
tools/generate-project.sh                 # 生成 Longroad.xcodeproj（装真机时先 export DEVELOPMENT_TEAM=<团队 ID>）
open Longroad.xcodeproj                   # scheme Longroad：app + widget；LongroadKit-Package：包的全部测试
```

WHOOP 是可选的：不连 WHOOP 时 app 读 Apple Watch 的夜间数据。连 WHOOP 现在要在引导或设置里填 WHOOP 开发者应用的 Client ID / Secret
（只存在钥匙串里）；正式版改为一个按钮（PKCE 公共客户端或登录中继，等 WHOOP 答复，裁定 R-P6-7）。

开发流程、提交格式、预注册、本地化与验证见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 测试

```sh
swift test --no-parallel                      # 日常：快速套件（Mac 上约 5 分钟）
DV_SLOW_TESTS=1 swift test --no-parallel      # 合入前：全量（约 15 分钟）
```

- **必须 `--no-parallel`**：建 `ModelContainer` 的 suite 串行才稳定。
- **慢测试**（`Tests/TestSupport`）：规模本身就是目的的测试（实验分析的蒙特卡洛、预报校准的多种子收敛、回放实验室的冒烟、400 天图表序列）默认跑
  缩小版，完整版带 `.slowGate`、只在 `DV_SLOW_TESTS=1` 时跑。新加的慢测试照此办理。再加 `DV_EXPERIMENT_MC_FULL=1` 跑实验零效应蒙特卡洛的
  1,000 条（约 5 分钟）。
- macOS 上的 debug 构建以 `-O` 编 ModelEngine 与 Experiment（缘由在 `Package.swift`），长序列测试因此不必门控；iOS 的 app 构建不受影响。
- **源码守门**：字串目录（语义键、两种语言齐全、无死键、禁用词）、界面字面量无中文、不写死字号（`DynamicTypeSourceGuardTests`）、
  Insights 不读时钟与随机源、无第三方依赖与隐私清单（`ThirdPartyDependencyGuardTests`）。
- **UI 测试**（`UITests/`，24 条）：冒烟 3、付费墙与恢复 3、引导 3、专注与自评 1、删除全部 2、我的感觉 1、截图巡览（29 站 × en / zh-Hans；
  `TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1` 加伪语言、深色、AX3；`DV_SCREENSHOT_TOUR_ONLY` 只拍列出的站）、无障碍审计（9 个屏 10 条）。
  app 以 `-DVUITest <场景>` 启动 DEBUG 专用组合（临时库、桩数据源、脚本化购买），只按 `AccessibilityID` 定位；
  发布构建里不许有这套工装（`tools/check-release-harness.sh`）。

```sh
xcodebuild test -project Longroad.xcodeproj -scheme Longroad \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LongroadUITests
```

- **一次跑完**（合入前在 Mac 上）：`caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`——全量测试、编 app 与 widget（数警告）、
  UI 测试与截图；结果作为一条提交推回工作分支（摘要、失败行、编译错误与警告在提交信息里，截图在 `docs/ui-screenshots/`）。
- **云端（Linux）**：只能编纯逻辑包，用 `tools/linux-check/`（见 [tools/README.md](tools/README.md)）。

## 设计原则

- 规则显式可审计，第一版不用 LLM 生成任何建议。
- 显示不确定度：数值区间而非口头模糊；低把握只让画面变阴，不推送。
- 数据质量差时显式降级，绝不用旧值冒充今日值。
- 一天上屏的判定不回改；重算只追加记录。
- 隐私：数据只在本机；不进 iCloud 备份；没有第三方 SDK；隐私标签「不收集数据」。
- wellness 工具，不是医疗器械。

## 文档

| | |
|---|---|
| [docs/specs/](docs/specs/2026-09-12-dual-wearable-health-app-design.md) | 设计规格，唯一的真相来源（第 15 节参数总表、第 16 节证据薄弱处的诚实清单） |
| [docs/architecture.md](docs/architecture.md) | 架构：分层、数据流、存储、版本与确定性、扩展指南 |
| [docs/progress.md](docs/progress.md) | 现状、仍有效的 owner 裁定、阻断、下一步 |
| [docs/README.md](docs/README.md) | 全部文档的索引（计划、实机清单、回放、上架、调研、历史） |
| [CONTRIBUTING.md](CONTRIBUTING.md) | 开发流程与约定 |
| [CHANGELOG.md](CHANGELOG.md) | 按阶段的变更记录 |

本仓库私有，未经许可不得使用或分发。
