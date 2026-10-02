# 阶段 7：算法与数据（Algorithms & Data）实现计划（精简简报格式）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. 本计划只给签名、规则与测试名，**不给代码**；实现者自己写。每个任务先写测试再写实现（红 → 绿），完成后跑本任务的变异验证再提交。

**Goal:** 把 2026-09-25 两份调研（`docs/research/2026-09-25-algorithm-audit.md` 的 15 项改进与 18 条缺陷、`docs/research/2026-09-25-user-needs.md` 的 P0 / P1 / P2 数据产品）落成代码：先修真实的正确性缺陷（SRI 把漏戴当清醒、实验结局的选择偏差、急性刻度太吵与 ARL0 失准、月经周期按日历取模、跨源 RHR 悄悄静音、协变量缺失丢观测），再把引擎的输出做成**可直接渲染的数据产品**：每天一份 `DailyReport`（画面与详情的唯一来源，不会互相矛盾）、带解释的准备度、分级的「有点不对劲」、一键感觉打卡、周报 v2 与导出、行为关联、统一样式契约的图表序列；最后做证据支持的科学升级（精神 / 精力预报、新情境标签、白天零步心率佐证、心肺适能通道、长期层推断、动作采纳、身体年龄）。

**Owner 的方向（原话）：** 「UI 先不要你管，你把算法和逻辑搞透搞到顶尖，把数据做的漂亮要是用户想看到的就行」。本阶段**不写任何视图**；数据产品是纯值、确定性、可编码、句子经 `LocalizedCopy` 双语渲染，将来的 UI 只排版。

**Architecture:** 新包 `Insights`（纯值、确定性，→ {Foundation, VitalsCore, ModelEngine, AgeEngine}，不 import SwiftData / HealthKit / os / SwiftUI）承载全部数据产品的类型与计算；`Ingestion` 的结算在写 `DailySettlement` 前调用它的准备度核心（显示档、haze、置信、「有点不对劲」三级），`AppCore` 的 `InsightsService` 组装完整报告、周报、序列、关联并落事件。引擎侧改动按包分车道：`AgeEngine`（SRI、身体年龄）、`Experiment`（提示与等价）、`ModelEngine` 急性（刻度、校准、周期、白天心率）、`ModelEngine` 长期与标签（协变量、标签、坡度滞回、长期推断、心肺通道）、`SceneEngine`（预报）、`ActionEngine`（采纳）、`HealthKitSource` / `Ingestion`（新读项、跨源偏移）。每个改数值的任务先在回放实验室离线评估（按**预注册**的目标与约束、在调参种子上选、在留出种子上确认），再进生产引擎并用生产引擎重跑复核。

**Tech Stack:** Swift 6.2 严格并发，SwiftPM `LongroadKit` + xcodegen，Swift Testing（`Attachment` 记录回放报告），`EngineReplayLab` / `EngineReplayCLI`，`lr-inspect`（`InspectCore`）。

**基线：** main `4ac4b31`（17 个测试 target、2,516 个测试全过；`ModelEngine` 2.11.0、`AgeEngine` 3.3.0、`SceneEngine` 3.3.0、`ActionEngine` 1.1.0、`Experiment` 1.0.0）。本计划在分支 `p7-plan`；实现按车道各开 worktree（`claude -w p7-<车道>`）。

**编号：** 本阶段任务从 Task 1 起（新工作流）。若用 Workflow 工具执行：续跑前只能**追加**任务、不能插入（缓存按下标）；本计划 28 个任务，按车道并行时建议每条车道一个工作流。

**范围（owner 的裁定 → 落点）**

| 委托项 | 落点 |
|---|---|
| A1 SRI：漏戴按缺失、只比覆盖的分钟；剂量曲线中位以上变平；回放加 SRI 通道；AgeEngine 升版 | T1（通道）、T6 |
| A2 实验结局：走动段开始一键提示、固定与臂无关的概率（设计上 MCAR）、只分析被提示单元；等价态；臂依赖停止的零假设模拟；只做后端 | T8、T9 |
| A3 急性刻度：更长干净窗的 Qn / Sn、逐通道绝对下限、相邻对 φ 向 0.4 收缩、经验方差或块自助法校准 ARL0、未确认 R1 夜补喂、SpO₂ / REM 改 z 基、重调门；硬指标红 ≤ 3 / 年、感染检出 ≥ 现行、无意义推送 ≤ 6；在 `hrv-tuning` 合入之后 | T2（诊断）、T10、T11 |
| A4 月经周期：从预测下次往回数、不取模、超期变未知；避孕 / 妊娠 / 哺乳门控；显式相位偏移代替 R0；锚定的 Fourier 项与锚点变化续跑；Bull 水平回放、P 表按性别与相位分 | T1（Bull）、T4（读项）、T12 |
| A5 跨源 RHR：学个人偏移、检测偏移变化、设置可见、不静默 | T2（Apple RHR 模型）、T5 |
| A6 协变量缺失边缘化 | T14 |
| 缺陷 11、13、14、15、16 | T9、T17、T27、T26、T7 |
| B1 统一 `DailyReport`（覆盖、置信、暂定、haze） | T3（契约与覆盖）、T19 |
| B2 准备度解释（带位置、2–3 个贡献因素、没有明显原因、滞回） | T16（引擎滞回）、T20 |
| B3「有点不对劲」三级、良性原因、「身体不适」标签保护基线、与急性层对齐 | T15（标签与基线保护）、T21 |
| B4 感觉打卡数据模型与一致性 | T22 |
| B5 周报 v2、12 个月序列与标注、给医生 / 教练的导出结构 | T24 |
| B6 行为关联（每态 ≥ 5 天、调星期与前日负荷、FDR、「关联，未证实」、转自我实验的钩子） | T25 |
| B7 图表序列 API 与统一样式契约 | T3（契约）、T23 |
| C1 精神 / 精力预报（E₀ 可负、网格 [−0.2, 0.4]、慢性睡眠债、打卡校准、命中率） | T26 |
| C2 新标签（高原、轻度夏令时、良性原因文案） | T2（场景）、T15 |
| C3 白天零步心率佐证（实验室先建模） | T2、T4、T13 |
| C4 心肺适能融合（步行平均心率、心率恢复、VO2 高温剔除、VO2 单样本 SD） | T4、T7、T18 |
| C5 HRV + RHR 联合解读（回放把关） | T16 |
| C6 长期层推断（AR(1) GLS / HAC、满 52 周同比；协调 `hrv-tuning`） | T17 |
| C7 动作引擎（采纳对照个人 28 天基线、「提前 M 分钟上床」、线索） | T27 |
| C8 身体年龄（非步数活动、±5 岁持平、3 个月平滑、可关闭） | T7 |
| 推迟：夜内心率区分酒精（需实机核对样本密度）；一切需要 UI 的 | 附录 B |

**不在本阶段：** 任何视图、组件画法、方法页排版（只给数据与双语句子）；PDF 渲染（只给导出数据结构与 CSV 行）；夜内心率的前后半夜对比（审计第 14 项，等实机第 25 项之后）；BOCPD；自适应随机化；缺陷 17（行为层丢周压缩时间轴，记录在案、低）；把行为关联真正跑成分块自我实验的分析器（本阶段只给钩子与排程）。

---

## 0. 依据与现状（一页）

- **审计总判断**：架构达到或超过现有水平；要修的是 SRI 的漏戴偏差（每周漏 1 晚长期如此 ≈ 身体年龄老 1.2 岁）、CUSUM 的 ARL0 失准（φ 拼接估计偏低约 40%、干净夜 z-SD 1.31–1.38 → 实际 ARL0 约 33–80 天，假阳靠次要门兜住）、月经周期按日历取模、实验结局的碰撞因子。**不要改的**（审计第二节）：滞后稳健基线的结构、R1–R4 与次要通道门、DLM 的 Student-t 与 Joseph 更新、SWC 带与 R-F1、行为层去月份项、回放实验室的成对设计、分层误报预算、实验的中心化回归 + 按日 HAC + 置信序列、身体年龄的收缩与保留比、微生命口径、情境标签的东西向不对称。本计划对这些只加不改。
- **用户需求的 P0**：数据质量与来源层（永不填补、低质量变朦胧、已显示的判定固定）、准备度 = 在个人范围里的位置（暂定、滞回、一键感觉）、「为什么」只引用测到或记下的原因、「有点不对劲」分级且坦白会有误报。
- **现状要点**（本计划依赖的事实，逐条核过代码）：
  - `SleepRegularityIndex.weekly` 的有效日 = 有非小睡记录与该日相交，没戴的夜在相邻两日里被算成清醒；剂量为线性 HR 0.87 / 10 分、参照 80、截断 [60, 95]（`AgeParameters.Metric.SleepRegularity`）。
  - `ExperimentAnalyzer.state(estimate:n:days:)`：上界 < 0 才「看不出差别或反效果」，零效应最长 365 天停在「还在观察」；`RatingSource` 已有 `.segmentPrompt`，`ExperimentUnitService.segmentRated` 已能收段级自评，但**没有**任何提示机制，UI 也还没调它（阶段 6 车道 C 的 T10 在做入口）。
  - `ARCalibrator.estimatePhi` 在剔除 R0 / R1 / 缺失后**拼接**的残差上做 Yule–Walker，估不出取 0；模拟假设单位方差（`EngineRunner.calibrateIfDue`）。
  - `RobustBaseline.assess` 的刻度 = 15 夜窗的 1.4826 × MAD，只有女性皮温有下限 0.3 °C（`femaleSkinTempScaleFloor`）。
  - R1 夜残差在确认层恒为 nil（`Runner.cusumExcludedLabels` 含临时 EXOGENOUS），次夜未确认也不补；R1 的「睡眠变差」是 REM −15 分、TST −30 分、SpO₂ −0.5 点三选一（`AcuteRuleEngine.sleepWorsened`）。
  - `MenstrualAnchor.phase` 按 L 取模、黄体 = 相位 ≥ π；`StateBlock.fourier` 是从 dayIndex 0 转的旋转块，锚点相位**不进** F（`CovariateBuilder` 送进 `DLMObservation.phase` 但没人用）；锚点变化只写 `snapshot.anchor`、不重放（`EngineService` `.advance` 路径）；锚点取 180 天回看（`AppEnvironment.anchorProvider`）。LUTEAL 在 R0 集合里（×1.5、不单独触发）。
  - `CrossSourceRHRCheck`：固定带 [0, 10] bpm，最近 14 天全越界即 `isInconsistent`，抑制急性推送（`NotificationGuards.deviceInconsistent`）；`CrossSourceRHRStatus` 是结构体，设置页还没显示它（`SettingsPort.crossSourceStatus()` 已有、没有视图调）。
  - `CovariateBuilder` 三个协变量全有或全无，缺一个 → `FeatureFilter.step` 走 `UpdateMask.none`。
  - `LongTermChangeTest.evaluate` 用趋势块斜率后验的 90% 区间，假设残差独立。
  - 回放实验室**没有**白天心率、没有高原、没有避孕、周期的黄体长度固定为 14 天且全部变异落在卵泡期、SRI 与身体年龄不在实验室里；有睡眠起止时刻与小睡（`NightObservation.onset` / `sleepEnd` / `hasNap`），有夏令时近似（`CivilDate.isNorthernDST`）。
  - `DataQualityAssessor` 只给 complete / partial / unavailable；没有每夜覆盖（WHOOP 佩戴、有效 HRV）的显式记录；`SettlementFacts` → `SceneComposer` 的 `SketchFlags`（`dashedGround`、`emptySky`、`figureSketch`、`lockedBody`）就是现在的线稿态。
  - `JournalQuestion` 有 `.sick` 但没人读；英文 wellness 禁用表含 sick / ill / illness（规格 8.6）——本阶段所有「不适」相关文案用 feeling unwell / 身体不适。

---

## 1. Global Constraints

阶段 4、4b、6 计划的 Global Constraints 全部沿用（依赖边界、确定性、引擎版本纪律、布局变更、常量集中、公开类型 `Sendable + Equatable`、持久化加 `Codable`、事件 `CanonicalJSON`、禁用 API、一个文件一个类型、测试命令、浮点断言、慢测试门控）。本阶段新增与加强：

- **依赖边界**：`Insights` → {Foundation, VitalsCore, ModelEngine, AgeEngine}。`Ingestion` 新增依赖 `Insights`（结算时算准备度核心）；`AppCore` 新增依赖 `Insights`；`EngineReplayLab` 新增依赖 `Insights`、`Experiment`（后者只为 T9 的零假设模拟共用单元生成器时需要，可选）；`InspectCore` 新增依赖 `Insights`。widget target **不**链接 `Insights`（它只读快照里渲染好的字与档位）。`Insights` 不依赖 `Experiment` / `ActionEngine` / `SceneEngine`：这些包的状态由 `AppCore` 映射成 `Insights` 的中立输入事实（`ExperimentStatusFact`、`ActionLineFact`、`ForecastFact`）。
- **确定性**（`Insights` 与各引擎包）：禁止 `Date()`、`Calendar.current`、`TimeZone.current`、系统随机数、`Hasher`、`Task`；`LocalDay` 由调用方用 `Calendar.deterministic(offset:)` 从周期自己的时区算出；字典遍历前按键排序；所有窗口按 `dayIndex` / `LocalDay` 取，不按条数取。
- **增量 = 全量**：凡新增状态（R1 待补残差、坡度滞回、锚点续跑、跨源学习期、粘性报告）都必须是「从原始输入全量重放」与「逐日推进 / 检查点续跑」逐位相同，每个任务各写一条这样的测试。
- **永不改数据**：不插值、不填补、不「校正」测量值。剔除（VO2 高温样本、离群夜排出基线）要带原因留痕；缺数据时数据产品给 haze / 「数据不够」，不猜。原始观测表一行不改。
- **数字只在详情层**：`DailyReport`、序列、周报、导出可以有数字；场景快照与组件只取其中的**类别**字段（显示档、haze、身体年龄的呈现类别），`scene.*` 与 `widget.*` 文案仍不含度量数字（阶段 6 守门测试不放宽）。
- **健康框架**（规格 8.6，FDA 一般健康）：新增的每句文案过 wellness / tone / statistics 三张禁用表；「不适」一律 feeling unwell / 身体不适，「良性原因」一律 common everyday reasons / 常见的日常原因；不点病名、不下判断。英文为主、简体中文第二，经 `LocalizedCopy`，句子里的数字只来自占位符。
- **只在设备端**：没有服务器；新读的 HealthKit 类型（T4）只在本机，不进诊断报告的数值（诊断只写有 / 无与天数）。
- **引擎版本纪律（加强）**：每个改 `ModelEngine` / `AgeEngine` / `SceneEngine` / `ActionEngine` / `Experiment` 数值或决定的任务各升一次 minor，并写「新版本在改动触及不到的输入上与旧版本逐位相同」的测试。`ModelEngine` 的版本号**按合入先后分配**（两条引擎车道并行开发、串行合入），每次合入在合并后的 main 上重跑 `EngineReplayCLI --preset full` 与 `--preset holdout`，在 `docs/replay-results.md` 追加一节（第 15 节起，一个任务一节，旧节冻结），并由常驻测试钉住生产引擎与所采纳的实验室变体逐夜 / 逐周一致。
- **预注册（新）**：凡由回放实验室决定取值的改动，任务正文先写死**目标、约束、候选网格、平局规则**，再跑；在调参种子（20260923–25，现有）上选，在留出种子（20260926–28，T1 新增 `--preset holdout`）上确认；留出种子的点估计须满足预算（容差见各任务），不满足就不采纳、停在风险名单审查裁定，**不许**换网格重跑到过为止。「现行」一律指 V₀ 引擎在 P7 实验室人群（T1、T2 扩展后的人群）上的值，不是第 14 节的旧数。
- **常量集中**：`InsightsConstants`（子枚举一个文件一个：`Coverage`、`Confidence`、`Readiness`、`OffSignal`、`Series`、`Digest`、`Associations`、`CheckIn`、`Export`）；`EngineParameters` 新文件（`+AcuteScale`、`+Menstrual`、`+Labels`、`+SustainedBand`、`+LongTermInference`、`+Cardio`、`+Daytime`）；`AgeParameters`、`ExperimentConstants`（`+Prompt`、`+Equivalence`）、`SceneConstants.Forecast`、`ActionConstants`。每条带规格章节号、文献与日期；规格没给的写 `// 裁定值，规格未给：<理由>（裁定 R-P7-<n>）` 并进文末校准清单。
- **车道与共享文件的所有权**：`Package.swift`、`project.yml` 只有 T3（加 `Insights`）与 T4（HealthKit 类型若需 entitlement / Info.plist 键）改；`EngineRunner.swift` 的急性段（第 3–5 步、校准）归车道 C，长期段与 SWC 段归车道 D，两边只在各自 `// MARK:` 区块里改、合入时按区块合并；`EngineParameters+Detection.swift` 只由车道 C 改，车道 D 的新常量放新文件；`SettlementCoordinator.swift` 只由车道 E（T19、T21）改（T5 只改 `CrossSourceRHRCheck*`）；`EngineService.swift` 的续跑机制由 T12 建、T15 复用；`docs/replay-results.md` 各任务只追加自己的节。
- **与并行车道的协调**：`hrv-tuning`（在跑，改长期层）——车道 C、D 的**合入**都排在它之后，T17 以它合入后的长期层为「现行」（开放问题 Q1）。阶段 6：T5 的 `CrossSourceRHRStatus` 加字段要在阶段 6 T6（设置 · 连接）合入之后或在其上 rebase；T8、T9 要在阶段 6 T10（分段自评入口）与 T12（方法页与实验三态）之后合入，只在 `ExperimentDisplay` 的映射加一个态。
- **测试命令**：包 `swift test --no-parallel`；T3、T4 另要 `xcodebuild build` 零 warning；慢测试（完整规模的回放、实验零假设蒙特卡洛）打 `.slowGate`，缩小版在默认套件里。
- **审查节奏**（owner 的三个闸）：地基闸（T1–T3 之后）、风险名单（A3 = T11、A4 = T12、B1 = T19、B3 = T21，各自完成后审一次）、收口闸（T28 之后）。名单外实现者自测 + 变异验证 + 控制者看一眼 diff。

## 2. 命名与版本

| 项 | 值 |
|---|---|
| `ModelEngine.version` | 起点 **V₀** = `hrv-tuning` 合入后的版本（它升版则预计 2.12.0，不升则 2.11.0）。本计划按合入先后各 +1 minor，预计顺序：T11 A3 → T14 A6 → T12 A4 → T15 标签 → T16 持续带 → T17 长期推断 → T18 心肺通道 → T13 白天心率（达标才有），即 V₀+1 … V₀+8。T10 只加注入口、不改数值，不升版 |
| `AgeEngine.version` | 3.3.0 → 3.4.0（T6 SRI）→ 3.5.0（T7 身体年龄）→ 3.6.0（T16 档位读持续带） |
| `Experiment.version` / 标签 | 1.0.0 → 1.1.0（T8 提示与分析集）→ 1.2.0（T9 等价与四态）；随机化协议 `rhythm-2x2-v1` **不变**；分析口径新标签 `analysis-v2`（写进 `experimentAnalysis` 事件） |
| `SceneEngine.version` | 3.3.0 → 3.4.0（T7 拐杖阈值）→ 3.5.0（T26 预报） |
| `ActionEngine.version` / 库标签 | 1.1.0 → 1.2.0 / `actions-v1` → `actions-v2`（T27；C 的语义与措辞变了） |
| `Insights.version` / `DailyReport.schema` | `"1.0.0"` / `1`（T3） |
| `FeatureRowDigest.domain` | `Longroad.FeatureRowDigest.v3` → v4 → v5（按给 `FeatureRow` 加字段的任务合入顺序：T18 心肺通道、T13 白天心率） |
| Storage schema | **不变**（新数据走事件表与现有原始观测；`AppleDailyRecord`、`WorkoutRecord` 加可选字段、`decodeIfPresent`） |
| 新事件种类 | `"dailyReport"`、`"feelCheckIn"`、`"userStateTag"`、`"segmentPrompt"`、`"weeklyDigest"`、`"behaviorAssociations"`、`"forecastScorecard"`（`crossSourceRHR` 沿用，detail 加字段） |
| 新 degraded key | `menstrual.anchorStale`、`menstrual.gatedByStatus`、`apple.zeroStepHeartRateUnavailable`、`insights.reportFailed` |
| `AppPreferences` 新字段 | `bodyAgeOptOut: Bool`（缺省 false，`decodeIfPresent`；为真时隐含 `hidesAgeLine`） |
| `ContextLabel` 新 case | `altitude = "ALTITUDE"`、`clockShift = "CLOCK_SHIFT"`（夏令时）、`feelingUnwell = "FEELING_UNWELL"`（用户标签；rawValue 不含禁用词） |
| `FeatureKey` 新 case | `walkingHeartRate`、`heartRateRecovery`（T18，只进长期层） |
| `EngineReplayCLI` | 新预设 `holdout`（种子 20260926、20260927、20260928）；新节标记 `replay-results-p7-<任务号>:begin/end`；新表 U–Z、AA–AD（第 6 节） |
| `lr-inspect` 新节 | 第 8 节 SRI 与漏戴、第 9 节急性刻度诊断、第 10 节周期相位与门控、第 11 节跨源偏移与白天心率、第 12 节数据产品分布（全部只列比例） |
| 实机清单 | `docs/field-validation.md` 第 25–35 项（接阶段 6 计划的 19–24 之后） |
| 校准清单 | 第 46 条起（接阶段 4b 清单第 45 条之后） |

## 3. 设计裁定总表（地基闸请 Roger 过目带 ★ 的七条）

| # | 问题 | 裁定 | 理由 / 证据强度 / 翻转成本 |
|---|---|---|---|
| ★R-P7-1 | 规格第 3 节「不做数据深挖页」、10.6「无数字」与 owner 新方向的关系 | 数据层按「可选的详情层」做全：数字只在 `DailyReport` / 序列 / 周报 / 导出里；主画面与组件仍无数字、只读类别字段；本阶段不做任何视图。规格第 3 节改为「深挖**视图**不在第一版，数据产品在」 | owner 原话；用户需求第一、二、三条都是「放在我的范围里看」「为什么」「长期趋势」。翻转：数据产品照样服务周报与导出，零作废 |
| ★R-P7-2 | 数据产品放哪 | 新包 `Insights`（纯值）+ `AppCore.InsightsService`（组装、落事件）；结算时的准备度核心由 `Ingestion` 直接调 `Insights` 的纯函数 | AppCore 已 164 个文件、依赖 SwiftData，测不到确定性；与阶段 4b ActionEngine、阶段 6 AppPresentation 同一做法。翻转：整包搬家 |
| ★R-P7-3 | 画面与详情「永不矛盾」怎么保证 | `DailyReport` 是唯一来源：`DailySettlement.statusTier` 写报告的**显示档**，场景的线稿态由报告的 haze 映射；不变式测试逐日断言快照档位 = 报告显示档、`SketchFlags` = haze 映射。报告落事件 `dailyReport`（同周期最后一条为准）；同一周期正式结算后首次显示的档位**粘住**，之后的修正与引擎升版只追加 `revision`（原档、新档、原因），不改当天已显示的 | 用户需求第三「矛盾」、P0「已显示的当日判定固定；模型版本变化时重算历史并标注」；与动作决定的粘性（R-A23、R-A26）同一模式。翻转：粘性一个开关 |
| R-P7-4 | 两种「暂定」 | 分开命名：`settlementKind == .provisional`（14:00 超时的临时结算，已有）与 `baseline.isTentative`（累计有效 HRV 夜 < 21，用户需求「暂定」） | 同名会让详情把「WHOOP 还没打分」说成「基线还在建」。零成本 |
| R-P7-5 | 置信三档 | high：7 日窗有效 HRV 夜 ≥ 5、昨夜 HRV 质量好、累计有效夜 ≥ 21；medium：7 日窗 3–4 夜，或昨夜 HRV 质量降低（SWS < 30 分、校准夜）或结算为部分；low：基线暂定、或 haze 为部分。带未建立或 7 日窗 < 3 夜 → 没有档（haze 全） | Plews 2014「一周至少 3 天、理想 5 天」；规格 5.5 的 ≥ 3 夜门。证据中。常量三处 |
| R-P7-6 | 把握低、或「可能不对劲」时画面怎么办 | 显示档 = 持续档（T16）经两道**只朝 Steady 收**的规则：置信 low → 向 Steady 收一档（Go→Steady、Care→Steady，Recover 不动）；「有点不对劲」= possible → 上限 Steady（不给 Go）；= likely（红事件期）→ Recover（已有） | 用户需求 P0-2「把握低时坡度变缓」、第三「矛盾」；Padilla 2021、Joslyn & LeClerc 2012：表达不确定比给单值好。只动显示档，不动引擎档与动作来源。翻转：`ReadinessPolicy.displayTier` 返回持续档 |
| R-P7-7 | SRI 的漏戴 | 栅格改「睡眠日」（当地正午到次日正午，与 `nightAnchorDate` 同一口径）；某睡眠日有非小睡记录开始才算覆盖；只比较两日都覆盖的分钟；窗 8 个睡眠日内可比对 ≥ 4 才给周值 | Phillips 2017 只比较两日都有效的时段；审计复现：规律者漏 1 晚 100 → 81。证据强。AgeEngine 一处 |
| R-P7-8 | SRI 剂量曲线 | 分段对数线性：节点 = Windred 2024 五分位的中位 SRI（实现者从原文 Table 1 抄录并注页码，本计划不写数）× 全调整 HR 1.00 / 0.80 / 0.75 / 0.72 / 0.70；Q1 中位以下、Q5 中位以上**平坦**（不外推）；参照点 = 队列中位 SRI（Δ = 0）；区间按「节点横坐标 ±5 分」（处理方式差，Fischer 2021、Cribb 2023）盒子取端 | Windred 2024 Q4→Q5 变平、Cribb 2023 同队列不同处理中位 60 vs 81；现行线性在中位以上高估「年轻」。证据中（单队列、62 岁）。翻转：常量表 |
| ★R-P7-9 | 实验提示的概率 | 每个走动段开始都提示（π = 1，固定、与臂无关），提示即现有的「起身走走」通知 + 阶段 6 的一键自评入口；π 是常量，可降到 0.5（仍 MCAR）；主分析只用「被提示且在提示窗内应答」的单元，自愿（未提示）自评与会话结束自评只进敏感性分析 | 审计第 6 项；Intille 2016 μEMA、Silvia 2014 计划缺失设计。走动通知本来每段都发，π = 1 零额外打扰。翻转：一个常量 |
| R-P7-10 | 提示消除不了的选择 | 单元能否被提示取决于是否读到走动段开始（25 vs 50 分钟），这是**完成**的选择；加有效性门：按臂的完成率、应答率之差的置信序列不含 0 且 |差| > 0.10 → 该因子停在「还在观察」并记原因 `armDependentAttrition` | 把碰撞因子从「只剩会话末一段」降到「读没读完这一段」，剩下的用门挡、用零假设模拟量；证据强（设计推理 + 模拟）。常量两个 |
| R-P7-11 | 「没有差别」怎么可达 | 等价态：置信序列 ⊂ (−0.5, +0.5) 分 → `probablyNoDifference`（Lakens 2017，±0.5 = 五点量表半档，规格 9.2 效应先验同一尺度）；σ ≈ 1 时约 150 个单元可达。四态：helps / probablyNoDifference / possiblyWorse（沿用 `.noDifferenceOrHarm` 的编码）/ observing。定案：possiblyWorse 与 probablyNoDifference 都投 −1（固定少动的水平，规格 9.3 原意） | 缺陷 11。翻转：一个区间常量 |
| ★R-P7-12 | 急性刻度 | 位置仍用 15 夜滞后中位；刻度改用 t−67…t−7 的「干净夜」（有效标签不含基线剔除集、非急性激活、检测器可用）的 **Qn**（Rousseeuw & Croux 1993，高斯效率 82%），干净夜 ≥ 30 才用、否则退回 15 夜 MAD；每通道绝对下限（候选网格见 T10，预注册选取）；皮温女性下限 0.3 °C 保留 | 审计第 2 项：MAD 效率 37%、干净夜 z-SD 1.31–1.38、RR z ≥ 2 仅 +0.35 rpm。证据强（统计）、下限取值中（回放选）。翻转：`AcuteTuning` 默认值 |
| R-P7-13 | φ 的估计 | 只用日历上**相邻**且两夜都干净的对估 r₁，按 n₀ = 30 对向 0.4 收缩：φ̃ = (n·r₁ + 30·0.4)/(n + 30)，裁到 [0, 0.8]；< 10 对取 0.4（不再取 0） | 审计模拟：拼接 φ̂ 0.28（真 0.45），相邻对无偏 0.44；0.4 = 规格 7.1「健康人 0.3–0.6」中点。证据强（模拟）、0.4 与 n₀ 中。常量两个 |
| R-P7-14 | ARL0 校准 | 主方案：AR(1) 模拟的边际 SD 取用户干净夜 z 的经验 SD（Qn），不再假设 1；变体：带种子的平稳块自助法（Politis & Romano 1994，均块长 7）重采用户自己的干净 z，R0 夜残差除以 1.5 后纳入；两者由实验室预注册比较后二选一 | 审计第 4 项。证据强（原理）、二选一交回放。翻转：`AcuteTuning.calibration` 一个枚举 |
| R-P7-15 | 未确认 R1 夜 | R1 夜的残差暂存；次夜 R1b（RHR 回到 < 基线 + 2）不成立 → 按确定顺序先喂昨夜再喂今夜：S = max(0, max(0, S + z₍t−1₎ − k) + z_t − k)；成立 → 丢弃（EXOGENOUS 照旧） | 审计第 7 项（Mishra 2020：RR 常晚一天升）。暂存进快照，增量 = 全量。证据中 |
| R-P7-16 | R1 的「睡眠变差」 | 改 z 基：REM 与 SpO₂ 各自的 15 夜滞后基线（辅助通道，不做检测）z ≤ −1.5 之一，或 TST 比前夜短 ≥ 30 分（保留，TST 噪声约 33 分可比）；SpO₂ −0.5 点与 REM −15 分删去 | SpO₂ 实测噪声约 2.3 点，−0.5 点约 44% 的夜偶然满足。证据中（n = 1 的噪声）。翻转：常量 |
| R-P7-17 | 黄体窗 | 预测下次开始 = 最近一次开始 + 个人中位周期（≥ 3 个已登记周期，否则档案值）；黄体 = [预测下次 − 13 天, 预测下次)，**不取模**；超期 ≤ 7 天仍算黄体，> 7 天或最近一次开始早于 60 天 → 相位**未知**（不打 LUTEAL、Fourier 该夜不贡献） | Bull 2019：黄体 12.4 ± 2.4、卵泡 16.9 ± 5.3，周期长度变化主要来自卵泡期 → 从下次往回数；13 = 12.4 取整并含排卵夜。证据中–强。常量三个 |
| ★R-P7-18 | 避孕 / 妊娠 / 哺乳 | HealthKit `contraceptive` 为口服 / 贴片 / 环 / 植入 / 注射 → 不建周期（没有 LUTEAL、没有 Fourier、没有相位偏移；撤退性出血不是月经周期）；宫内节育器（HealthKit 不分铜 / 激素）→ 只在已登记周期规律（≥ 3 个、周期长 CV < 20%）时建；`pregnancy` 与 `lactation` 区间内及结束后 12 周 → 不建周期，且睡眠 RHR、ln rMSSD 的长期层不评估、身体年龄的 RHR 项标灰；急性层照常 | 周期生理被激素避孕抑制；孕期 RHR 渐进升高会被长期层读成「变差」。证据：避孕抑制排卵（强）、孕期 RHR 变化（强）、「12 周」为裁定值（弱）。需扩大 HealthKit 读取（开放问题 Q2）。翻转：门控表 |
| R-P7-19 | 周期效应怎么扣 | 显式相位偏移：每人对 RHR、皮温、呼吸率、ln rMSSD 估「黄体 − 卵泡」的稳健差（近 ≥ 3 个周期，向人群先验收缩 n₀ = 2 个周期：RHR +2.5 bpm、皮温 +0.3 °C、RR +0.2 rpm、ln rMSSD −0.05），黄体夜先扣偏移再进基线与 z；LUTEAL 移出 R0 集合；分层窗保留为变体。取舍由 V 表预注册决定 | 审计第 3 项；Schmalenberger 2019（迷走 d = −0.39）、规格 5.1（RHR +2.7–3.9、皮温 +0.5）。证据中。翻转：`AcuteTuning.menstrual` 一个枚举 |
| R-P7-20 | Fourier 项 | 改回归形式：F_j = [cos(jφ_t), sin(jφ_t)]、G_j = I，φ_t 取锚点相位；相位未知的夜 F_j = 0（该块不贡献、不学） | 规格 5.1 的「周期项」本意；现形式与锚点无关（`StateBlock` 注释记载的待裁定）。所有女性序列数值会变 → 升版全量重放 |
| R-P7-21 | 锚点变化 | 锚点（经期起点、门控区间）变化时找最早受影响的夜 d，从 ≤ d 的最近检查点续跑；没有检查点 → 全量 | 缺陷 10：晚登记月经的女性增量 ≠ 全量。机制复用检查点 |
| R-P7-22 | 跨源 RHR | 前 56 天学个人偏移 = median(D_d)，带 = 偏移 ± max(5, 3 × 1.4826 × MAD)；学完前**不抑制**；最近 14 天全在带外 → `shifted`（抑制 RHR 急性推送，但状态在设置与报告里可见）；持续 28 天 → 以新偏移重学；偏移本身在 [−5, +25] 之外 → `unusualOffset` 提示、不抑制 | 审计第 5 项：Fenland 坐位 − 睡眠 +10.7 bpm，固定 [0, 10] 的人群中心就在上界。证据中。无状态纯函数（从全部 D_d 算） |
| R-P7-23 | 协变量缺失 | 高斯边缘化：缺失的回归量 F_j = 该回归量的经验均值（z 化量为 0，入睡偏移为 28 日均值），观测方差加 Var(x_j)·(a_j² + R_jj)；其它量照常更新；冷启动前 14 夜（统计量未建立）仍按规格 5.6 只累积 | 缺陷 9；矩匹配的标准做法（West & Harrison 第 17 章缺失回归量）。证据强。一处 |
| R-P7-24 | 高原与夏令时 | ALTITUDE：连续 ≥ 2 夜 SpO₂ 相对滞后基线中位降 ≥ 3 点（辅助通道）且 RHR z ≥ 1 → 打标签至 SpO₂ 回到降幅 < 1.5 点后再 1 夜；按 R0 处理（×1.5、不单独触发）并排出基线与校准。CLOCK_SHIFT：时区偏移变化恰为 ±1 小时 → 3 夜轻度 R0（阈值 ×1.25），不排出基线 | Boos 2018（ECG、非可穿戴，弱）；Harrison 2013（弱）。滑雪旅行易收红色推送是审计推断，交 W 表量。翻转：常量 |
| R-P7-25 | 用户「身体不适」标签 | 用户一键标「身体不适」（开始日、可选结束日）→ 这些夜打 FEELING_UNWELL：排出滞后基线、校准残差、SWC 带、长期层与 β 更新（同 TRANSIENT_IMMUNE），急性规则照常评估（供「有点不对劲」），急性推送在标签期内抑制（用户已知道）；可事后补标，按 R-P7-21 续跑 | 用户需求 P0-4「用户『我生病了』标签保护基线」；阶段 4 已有 journal `.sick` 没人读——导入的 sick = yes 也映射到这个标签。证据：设计推理 |
| R-P7-26 | 坡度档滞回放哪 | 引擎 SWC 状态里加「持续带位置」：进入带下 / 带上要 7 日均值越过带沿外 m × 半宽、连续 n 个可评估日；回带内同理对称；急性 Recover 不滞回。m、n 由 Z 表预注册选（候选 m ∈ {0, 0.1, 0.2, 0.3}、n ∈ {1, 2, 3}） | 滞回需要记忆，放进引擎快照才有检查点与增量 = 全量；AgeEngine 与实验室都只读输出。档位数保持 4（与 Apple Readiness 同，owner 的 3–5 之内） |
| R-P7-27 | C5 联合解读 | 默认**不**改档：只在报告的贡献因素里给「睡眠静息心率 vs 你的范围」；「高负荷期 HRV 上 + RHR 下 → Steady」与「HRV 带内 + RHR 带上持续 ≥ 3 夜 → Care」作实验室变体，达到 T16 的预注册条件才在收口闸另裁 | Buchheit 2014、Le Meur 2013 证据弱–中，实验室没有「过度训练」的真值可对。零成本 |
| ★R-P7-28 | 「有点不对劲」三级与急性层 | 只读急性层现有输出、不另设检测：likely ⇔ 当夜在未被 R3 撤销的红事件期（红夜及其后 6 天，与 R-A16 同口径，= 推送的那一件事）；possible ⇔ 非 likely 且（黄、或确认成立但门没开、或当夜 ≥ 2 个通道超出典型范围、或同一通道连续 2 夜超出）；「超出」= 基线 z 过 ±2（T11 的刻度与下限之后）；R4 热夜的皮温不算；none 其余。**不推送**；显示档规则见 R-P7-6 | 用户需求 P0-4；Quer 2021：单看 RHR 几乎分不出、多信号可达 AUC 0.80；苹果两项及以上才提醒。空跑 possible ≤ 12 天 / 年由 Y 表预注册核。翻转：判据常量 |
| R-P7-29 | 贡献因素 | 候选 = 测到的（7 日 HRV vs 带、睡眠 RHR vs 典型范围、昨夜睡眠 vs WHOOP 睡眠需求、入睡 vs 28 日环形中位、前一白天负荷 ≥ P90、呼吸率、皮温）+ 记下的（感觉打卡、身体不适标签、导入的饮酒 / 晚间咖啡因）+ 标签（出行、高原、夏令时）；偏离 = (值 − 中心) / 个人范围半宽，|偏离| ≥ 1 且方向与档一致者按 |偏离| 降序取 ≤ 3；没有 → `noClearDriver`。WHOOP 的 Recovery / Strain / 睡眠表现分不出现在任何数据产品里 | 用户需求第二条（只引用测到或记下的；Oura 咖啡指控反例）；WHOOP 条款与规格 5.7「recovery_score 在任何地方都不使用」。零成本 |
| R-P7-30 | 周报 v2 与周日推送 | 推送仍是规格 7.4 的一条（`WeeklyDigestPolicy` 不改）；v2 是同一周的 ≤ 5 句结构化报告（落 `weeklyDigest` 事件），第二句必须包含推送的那条发现（不变式测试）；每句低于门槛说「变化不够判断」 | 不搅动已校准的推送与 PPV 收紧；详情与通知不矛盾 |
| R-P7-31 | 行为关联的统计 | 每个（行为，结局）对在近 120 天的日序列上做 OLS：结局 ~ 行为 + 休息日指示 + z(前一白天负荷)，Newey–West（滞后 7）标准误；每态 ≥ 5 天；全部对一起做 Benjamini–Hochberg q = 0.10；再过实际意义门；标「关联，未证实」；高度共现（φ 系数 > 0.5）的行为合并说「常一起出现」 | 用户需求第四条（天天都记的习惯没有对照、Bearable 误导）；BH 在正相关检验下有效（PRDS）。AA 表用实验室的行为真值核 FDR 与检出。翻转：q 常量 |
| R-P7-32 | 预报的运动项与睡眠债 | 运动后 E₀：一般锻炼缺省 0、校准网格 [−0.2, 0.4]（可学到「提神」）；长（≥ 60 分）或高强度（zone 4–5 ≥ 10 分）锻炼固定 +0.20；慢性睡眠债项 D = 近 14 天「清醒超过 15.84 小时」的漏积（时间常数 7 天），R += κ·D，κ 缺省使「连续两周每晚 6 小时」+0.10，网格 {0, 0.003, 0.006, 0.012}；标签 = 会话自评 ∪ 感觉打卡的精力，≥ 30 条启用校准；命中率对照「总报多云」与「照抄昨天」两个基线 | Loy 2013（一次运动提升精力 Δ 0.47）；Van Dongen 2003（临界清醒 15.84 h、慢性限睡累积）；McCauley 2009。κ、时间常数弱。翻转：常量 |
| R-P7-33 | 身体年龄的呈现与活动 | 非步数锻炼（骑行、游泳、划船、椭圆机、轮椅等）按 METs 折步当量：中等（3–6 MET）100 步 / 分、剧烈（≥ 6 MET）130 步 / 分（Tudor-Locke 2018），扣去锻炼窗内已计的步；轮椅用户（HealthKit `wheelchairUse`）以推动次数 + 锻炼当量代替步数并标低置信；数据产品的呈现类别：|显示 Δ| ≤ 4 为「与同龄人持平」，≥ 5 才说年轻 / 偏老（Oura ±5）；画面拐杖阈值 4 → 5（离开 < 4.5）与之对齐；体型平滑维持 4 周半衰期（均龄 ≈ 5.3 周 ≈ 11–12 周滑动窗，即约 3 个月，数学等价、不改）；可关闭 | 用户需求第八条（WHOOP Age 罚骑行者、轮椅）、P2-10；Bonner 2022（年龄框架的负面情绪）。换算为模型假设（弱）。翻转：常量 |
| R-P7-34 | VO2 的样本 | 高温锻炼（HealthKit 锻炼气温 ≥ 30 °C）后的 VO2 样本**剔除**（不校正：永不改数据），留痕；单样本 SD 按人估：近 180 天相邻样本差的 1.4826 × MAD / √2，≥ 8 个样本才用，夹在 [1.2, 3.0] | Arngrímsson 2004（35 °C VO2max −4%，对可穿戴是推断，弱）；Lambe 2025 一致性界宽。缺陷 16 |
| R-P7-35 | 长期层推断 | 每 4 周对 56 天的「协变量调整后残差」（趋势滤波器的 y − β̂′x − 周期项；无回归块的特征就是 y）做 OLS 斜率 + Newey–West 标准误（Bartlett，滞后 = min(7, ⌊n/4⌋)），t₍n−2₎ 分位；AR(1) GLS（Prais–Winsten，φ 用相邻对）作变体；两者预注册二选一；Δ̂ = 56·b̂，判定其余不变。满 52 周后加同比：近 56 天 vs 去年同期 56 天，同一设备才比，HAC 标准误，进周报、计入长期层预算 | 审计第 8 项、缺陷 13；Quer 2020 RHR 季节 2 bpm 与 MCID 同量级 → 同比最干净。以 `hrv-tuning` 合入后的规则为「现行」（Q1） |
| R-P7-36 | 动作采纳 | 采纳的对照改为个人近 28 天（非 TRAVEL、同一时段）的中位，不再是触发日（Barnett 2005 均值回归）；C 改说「提前 M 分钟上床」（以 60 日环形中位入睡为锚），采纳 = 入睡早于中位 − M/2 + 15 分；A 的措辞绑到读书会话的走动段（Lally 2010 稳定线索）；库标签升 `actions-v2` | 审计第 15 项、缺陷 14；Tasali 2022（多睡可行）。证据中 |
| R-P7-37 | 版本号与回放节 | 引擎版本按合入先后分配；每次合入在合并后的 main 上重跑 full + holdout，追加一节；两条引擎车道不预留版本号 | 两车道并行开发、串行合入，预留号会在合入顺序变化时撒谎 |
| R-P7-38 | 白天零步心率 | 只确认不触发：作为次要通道门的第三个 OR 通道——**前一白天与再前一白天**（夜 t 之前的 t−1、t−2 白天，结算时已定稿）零步心率的滞后基线 z ≥ 2；不进 R2、不单独报红；默认不采纳，X 表预注册条件达标才采纳 | 规格 4.2 原意；Mishra 2020。用「夜前的白天」区分饮酒（次日才升）与感染前驱（夜前已升）。证据弱（实验室模型本身是推断） |
| R-P7-39 | 数据产品的单位与刻度 | 一张样式契约（第 4.3 节）：HRV 存 ms 并给 ln、对数刻度；其余 SI 单位；显示单位制（英制）由 UI 用 `Measurement` 转，数据层不转；每个点带来源设备与设备代次；离群只标不删 | 用户需求第八条（每个数来自哪台设备）、「每个指标一种图表风格」的批评 |
| R-P7-40 | 感觉打卡 | 一键 1–5「现在感觉怎样」，可选同一张卡的「精力」1–5；早（< 12:00）/ 午 / 晚三个时段，同时段后写覆盖前写（事件全留）；与数据的一致性按「感觉档 vs 显示档」相邻即算一致；≥ 60 条后每 4 周出一致率，只记录与报告，不自动改阈值 | 用户需求 P0-2「一键你感觉怎样」、第九条「尊重我的感觉」；Ibrahim 2024。阈值个体化交真实数据（校准清单） |
| R-P7-41 | 「第 15 节」已被占用（计划起草于 4ac4b31，R-F3 的第 15 节在其后合入） | 阶段 7 的现行基线是**第 16 节**：调参种子子表小标题前缀 `16.`、标记 `replay-results-p7-2`；留出种子子表前缀 `16h.`、标记 `replay-results-p7-2-holdout`。计划里「第 15 节（现行）」一律读作第 16 节，各任务自己的节从第 17 节起（仍一个任务一节、旧节冻结） | 实施时发现（T1）。零成本 |
| R-P7-42 | 表字母 U–X 与 R-F3 撞车；R-F3 的 110 点网格 | 阶段 7 的 `--preset full` / `holdout` 不再跑 R-F3 网格（已裁定维持 2.11.0，且占完整版大半时间），第 15 节的 U–X（慢波动幅度、网格、两张前沿表）只在配了网格时出现，于是计划第 6.1 节的 U–AD 字母照写；慢波动两种空跑照留（C、O、P 表的行）。旧完整版改名 `--preset rf3`（阶段 6 人群 + 网格），逐位复现第 15 节；`--preset rf3 --null-only` 与 main 的 `--preset full --null-only` 除命令行一行外逐字节相同——这是「T1、T2 没动引擎」的回放证据 | 实施时发现（T1）。翻转：`full` 加回 `hrvTuningGrid` |
| R-P7-43 | 人群换了，旧节还要能复现 | `ReplayPopulation`（`phase6` / `phase7`）：阶段 7 的新成分只从新加的随机流取数（第 6 条起：生殖档案、逐周期、T2 各成分各一条），旧流的取数顺序与次数一处不改——旧口径的周期照抽（阶段 7 不用），所以同一 (种子, 序号) 的男性两个人群逐夜噪声相同，差别只来自新成分 | 预注册与成对比较的前提；实施时定（T1） |
| R-P7-44 | U 表的漏戴率分箱 | 8 日窗漏 1 夜就是 11–12.5%，计划的「0、0–5%、5–10%、> 10%」对周值分不出来：周值按与窗相交的 9 夜里没戴的夜数分 0 / 1 / 2 / ≥ 3；计划的四个百分比箱用在 4 周平滑值上（5 窗 36 日、相交 37 夜，漏 1 夜 = 2.7%）。年数 = 身体年龄 SRI 项收缩之前的年数（r_mid、w、HR 0.87 / 10 分、b = 0.09、参照 80）；区间按用户整群自助（1,000 次、百分位法、固定种子） | 实施时发现（T1）。零成本 |
| R-P7-45 | 实验室的逐日锚点怎么对齐生产 | 夜 n 的结算在当地日 n + 1 清晨；可见的经期起点 = 登记日 ≤ 当地日 n 且起点 ≥ 运行日 − 180 天（`AppEnvironment.menstrualLookbackDays`）；锚点一变就用生产序列器按新锚点重贴全部行的标签、写进快照再推进当天，已处理过的天不重算——与 `EngineService` 的增量路径同一语义（缺陷 10 如实保留，T12 修）。不记经期的女性没有锚点；激素避孕有记录者登记撤退性出血、档案周期长 28 | 实施时定（T1）。180 天回看是生产的现状，不是新裁定 |
| R-P7-46 | V 表的「记录状态」与「未知」相位 | 记录状态 = 男 / 女·有记录 / 女·未记录 / 女·激素避孕（激素避孕不论记不记单列；宫内节育器按记不记归前两类）。真实相位取实验室真值：卵泡期、黄体期（排卵夜起到下次开始前）、无相位（无排卵周期、激素避孕、男性）——计划的「未知 = 无记录或无排卵」读作「没有周期生理或无排卵」；未记录的女性真值相位照样已知（引擎不知道，正是要量的） | 实施时定（T1）。零成本 |
| R-P7-47 | 步行心率与 VO2 下降的耦合：规则写「VO2 −4 同步 +3」，注入与第 6.1 节 AD 表写「8 周 +4 / −4」 | 取 AD 表：系数 1 bpm / (mL/kg/min)，大幅度 VO2 −4 → 步行心率 +4、心率恢复 −4（中等 −2 → ±2）；不另设场景，`.slow(.large)` 里 VO2 下降的同一用户同一时点就是这一注入 | 实施时发现（T2）。翻转：`CardioChannels.vo2Coupling` |
| R-P7-48 | T4 没合入时白天字段放哪 | 零步心率、步行平均心率、一分钟心率恢复放实验室的 `SyntheticAppleDay`（按周期存在 `SyntheticRecords.appleDays`）；Apple 日间 RHR 写进已有的 `AppleDailyRecord.restingHeartRate`，手表那天没记白天心率时心率桶记 0——这两个字段不进 `FeatureRow`、不进引擎（生产的 `CrossSourceRHRCheck` 才读），引擎输入逐位不变。T4 合入后 `RecordAssembler` 改写正式字段 | 计划 Task 2「Consumes」的退路（T2） |
| R-P7-49 | 高原行与 WHOOP 阶跃算不算「效应」 | 不是要检出的效应：`EffectEvaluator.kind(of:)` 对它们为 nil，不进 G、H、K 表的检出；W、X 表单独量。高原段避开普通出行（段首前 14 夜——出行回来的 TRAVEL 最长 7 天——与段尾后 3 夜），不跨时区的段才真的没有标签；跨时区的段只改当夜时区（生产序列器打 TRAVEL），不另建时差生理 | 实施时定（T2） |
| R-P7-50 | 夏令时的切换夜与对照 | 切换夜 = 实验室夏令时窗（`CivilDate.isNorthernDST`，03-25 起、10-28 前）进出的第一夜；夏令时效应在空跑里、没有「不切换」的成对跑，W 表的对照取同一空跑里提前 28 夜的同长窗 | 实施时定（T2） |
| R-P7-51 | AB 表的 φ 与实际 ARL0 怎么量 | 干净夜 = 有效标签与 `calibrationExcludedLabels` 不相交、有 RHR 基线 z（与校准残差同一口径），z 裁 ±3；拼接 = 生产的 `ARCalibrator.estimatePhi`；相邻对 = 日历相邻且两夜都干净的对的合并均值相关。另在同一掩码下对生成用的 AR(1) 噪声本身估一遍，把估计器偏差与滞后基线带来的相关分开。实际 ARL0 = 校准日次日起到第一次越阈的暴露天数 ÷ 越阈次数（截尾到下一次校准，右删失指数模型） | 实施时定（T2）。计划的测试「相邻对偏差 < 0.05」在引擎 z 与噪声本身上都成立 |
| R-P7-52 | X 表的零步心率 z 与跨源参考学习器 | 零步心率的滞后基线取与夜间同一窗形（第 d−21…d−7 天，≥ 8 个值，1.4826 × MAD，暂无下限——T13 加 1.5 bpm）；「首夜前 1–2 天」= 簇首夜前两个白天任一 z ≥ 2；学到的偏移用 R-P7-22 的学习期作参考学习器（前 56 个有 D 的日的中位），对照长程真值（全程中位）与结构真值（个人偏移 − Apple 差） | 实施时定（T2）；T5 实现后替换参考学习器 |
| R-P7-53 | 「感染用户 50% 标身体不适」按人还是按簇 | 按簇：每个感染簇独立 50%，同一个人有标的簇也有不标的簇（T15 / T21 两种情形都要）；空跑的无效应标签在急性注入里照样在 | 实施时定（T2） |
| R-P7-54 | `BodyAgePresentation` 放哪（第 4.2 节的 `BodyAgeSummary` 要它，第 4.7 节说它属于 AgeEngine / T7） | T3 在 **AgeEngine** 先立这个纯枚举（三个 case，rawValue 是契约），不带任何规则、不改 AgeEngine 数值与版本；T7 在同一处加分类规则与 ±4 / 5 的阈值。`Insights` → AgeEngine 本来就有依赖，不会重名 | 实施时定（T3）。翻转：搬进 `Insights`（T7 就得依赖 Insights，方向反了） |
| R-P7-55 | `UserStateTag`（第 4.6 节代码块里有，注明「VitalsCore（引擎要读）」；第 4.8 节归 T15） | T3 不建它，由 T15 在 VitalsCore 建（引擎要读、`Insights` 只消费）；第 4.6 节的形状照旧是冻结的草图 | 实施时定（T3） |
| R-P7-56 | 覆盖的「桶 ≥ 120（`DataQualityAssessor.minimumHeartBuckets`，引用不复制）」 | `Insights` 不能依赖 Ingestion（Ingestion 结算时要调 `Insights`，会成环），`InsightsConstants.Coverage.minimumHeartBuckets = 120` 写字面量，`AppCoreTests` 对拍两处相等；不去动车道 G 正在改的 VitalsCore 文件 | 实施时发现（T3） |
| R-P7-57 | `ExportAudience` 的 `self` 是 Swift 关键字 | case 名叫 `personal`，rawValue 仍是 `"self"`（编码契约不变）；不用反引号的 `` `self` ``（`ExportAudience.self` 会变成元类型，易错） | 实施时发现（T3） |
| R-P7-58 | 谁给 Ingestion / AppCore / InspectCore / EngineReplayLab 加 `Insights` 依赖（Package.swift 只归 T3、T4） | T3 一次加齐（加上 `AppCoreTests`，haze 对拍用）；project.yml 给 app 加 `Insights` 产品、`LongroadKit-Package` scheme 加 `InsightsTests`（18 个测试 target），widget 不链接 | 实施时定（T3） |
| R-P7-59 | 第 4 节只点了名、没给字段的中立类型 | T3 给出最小形状并随地基闸冻结：`ActionLineFact`（actionKey、variant、sourceKey、parameter、basisDays）、`ExperimentStatusFact`（factorKey、verdict、units、estimatedUnitsNeeded）+ `ExperimentVerdict` 四态、`SuggestionFact`（weeklyAction(actionKey, variant) / tryAssociation / keepGoing）、`DataNote`（kind、value、unit、since）+ `DataNoteKind`、`TierChange`（from、to、evaluableDaysHeld）、`MonthSummary`、`TrendStatement` + `TrendKind`、`EpisodeSummary` + `EpisodeKind`、`ExperimentBlock`（days、withBehavior）、`HazeFacts`（与 `SettlementFacts` 同义的十个事实位）。`ForecastFact`、`SeriesInputs`、`MetricSeriesBuilder` 不在第 4.1–4.6 节的类型里，留给 T26 / T23 | 实施时定（T3） |
| R-P7-60 | 第 4.3 节表没写死的样式 | 步数与活动当量的来源记 Apple Watch（HealthKit 已合并手表与手机）；皮温「0 ± 2 × 刻度」、SpO₂「辅助通道滞后范围」、白天零步心率「滞后范围」都用 `laggedTypicalRange`；VO2 `higherIsBetter = true` 且 `directionOnly = true`；显示小数位 HRV / RHR / 步数 0、呼吸率 / 皮温 / SpO₂ / 睡眠时长 / VO2 1、步速 2。置信里「昨夜没有 HRV」按「不是好」归 medium（R-P7-5 只列了降低） | 实施时定（T3）；T23 复核 |
| R-P7-G1 | T4 的生殖健康三类（避孕、妊娠、哺乳）读不读（车道 G 实现时，2026-09-25） | **推迟**：owner 还没批准读取（Q2 未答复）。T4 不读这三类：不加 `HealthCategory` case、不加 `ReproductiveStatusInterval` 与 `HealthKitSource.reproductiveStatus(from:to:)`、不加 Info.plist 用途说明。授权页的读项改由 `HealthKitSource.HealthReadItem` 一张表给出（唯一来源，取代 `HealthKitProfileReader.readTypes` 与 app 观察者适配器里的两份清单；`HealthReadAudience.femaleProfile` 预留「只对女性档案申请」）。批准后作为**一次独立的改动**：表里加三个 case（audience = `.femaleProfile`）与 HealthKit 映射；用途说明两种语言各补一句（`HealthReadRegistryTests` 逼着补）；查询层、值类型与 `reproductiveStatus`（规则照本任务原文：不过来源白名单、不落库、不进导出与诊断）；组合根读到性别为女性后在前台补申请 `HealthReadItem.additions(for: .female)`。在那之前 T12 按 Q2 的「不同意」分支实现门控（只按周期规律性，宫内节育器规则对所有人），生殖区间作为可选输入、缺省为空；实机第 28 项随之推迟 | owner 指示（车道 G 派工）；隐私面扩大要 owner 定（Q2）。翻转：见左，一次独立改动 |
| R-P7-G2 | 零步桶怎么认（T4） | 有手表心率均值、且同一 5 分钟桶里**没有步数样本或步数和为 0**；没有步数来源 → nil（分不出零步与没数据） | HealthKit 累计统计对没有样本的桶给 nil；手表在戴（该桶有心率）却一步没走时不写 0 步的样本，只认「和为 0」在真机上几乎凑不够 24 个桶。与 `SceneEngine.ActivityRecognizer.baseline`（只认 `steps == 0`）口径不同——那边是活动识别的白天基线，不在本车道改；实机第 5d 项同时核两者 |
| R-P7-G3 | 新读项出错会不会拖累原有读取（T4） | 不会：补充量（`HealthQuantity.isSupplementary`）的来源枚举出错按「没有来源」、查询出错只让该字段为 nil（记 notice）；锁屏照抛（整条留到下次） | 已装机用户升级后、新读项的授权页弹出之前，这些类型的授权是「未决定」；照原契约整条抛会让结算记 `heartSampleCount.unavailable`、数据质量掉成 partial。新读项不进引擎，不能让引擎的输入倒退 |
| R-P7-G4 | 新读项存在哪（T4） | 不加 `ObservationKind`、不升 schema：五个日聚合补充字段随 `appleDaily` 载荷（可选，`decodeIfPresent`；nil 不编码，旧记录字节不变）；`hasSameMeasurements` 纳入补充字段（否则重读落不了库），只有补充字段变了的重拉也是 `.replaced` → 日常结算要求一次重放，引擎行与 `FeatureRowDigest` 不变、从检查点续跑。Apple 锻炼仍不落库（现查），锻炼元数据只在 `WorkoutRecord` 上；轮椅使用只进 `HealthProfileFacts`（读档案时读，不进 `UserProfile`、不进引擎快照）。备份：`appleDaily` 已在加密导出与 WHOOP 断开清除的集合里，分类不变 | 第 2 节「Storage schema 不变」；与阶段 4 T6 的 `restingHeartRate` 同一加法 |
| R-P7-G5 | 补充字段的一次性回填（T4） | `BackfillPlanner.appleFieldsRevision = 1`：库里**全部**日聚合（不限 90 天：T13、T18 要长历史）按原窗口重读、**只写补充字段**（`AppleDailyRecord.withSupplementaryFields(from:)`，原有六个量照库里的），不记待重放、不要求重结算；断点 `appleFieldsCursor`；同一趟来源分类重读**从头**整条重读时它被涵盖、直接记版本（来源分类重读被打断过则不涵盖：断点之前的可能是升级前读的）。新装机的首次回填按现行代码读，90 天自带补充字段 | 本任务「只写新字段、旧字段不变 → 不触发引擎重放」；断点续做与 `appleSourceRevision` 同一套 |
| R-P7-G6 | T4 的 lr-inspect 放哪 | 只在第 1 节「Apple 日聚合」一行加补充字段的有值天数（零步心率另记「零步桶读到」的天数），不新开第 11 节；第 11 节由 T5 建、T13 补 | 第 8–12 节归各自任务；只列天数，不列数值 |
| R-P7-G7 | T4 的实机核对放哪 | `docs/field-validation.md` 第 5d 项（紧挨 5b / 5c 的 HealthKit 来源核对），不占第 25–35 项（T28 写，它们消费 T4 的数据） | 读项的真机形态（来源、元数据键、零步桶的 nil / 0）是 T4 自己的前提 |
| R-P7-G8 | 锻炼活动类别表（T4） | 本任务列的五类之外多收三项：爬楼机、爬楼 → 走跑类（产生步数，否则 T7 会再折一遍步当量）；手摇车 → 非步数（骑行一族）；表外一律 other | 查表穷举有测试 |
| R-P7-G9 | 锻炼活动能量（T4） | 取 `HKWorkout.statistics(for: activeEnergyBurned)`，不另申请 `activeEnergyBurned` 读权限；HealthKit 不给就是 nil（实机第 5d 项核） | 不扩大授权面；T7 用 METs，不依赖能量 |
| R-P7-G10 | T5 的日期与重起点用什么类型（车道 G，T5 实现时补） | `shifted(since:)`、`relearning(since:)` 与 `status(days:restarts:)` 的 `restarts` 都是 `CrossSourceRHRDay.date` 的 `yyyy-MM-dd` 当地日历日串，与原有的 `latestDate: String?` 同一口径（计划草图写 `Date`，`latestDate` 也写成了 `Date`，而它原本就是串）。`days(rows:appleDailies:)` 不再在换设备处截断、展开全部历史；`restartDays(rows:)` 给换设备行（含占位行）的夜锚点日。重起点有两个作用：D_d 的 28 日窗不跨它（R4-C-2 原样保留）、从它起重学——状态是 `learning`，不是 `relearning`（后者只给「shifted 满 28 天」）。另加 `timeline(days:restarts:tuning:)`（逐日状态，实验室与 `lr-inspect` 一遍走完）、`differences(days:restarts:)` 与 `CrossSourceRHRTuning`（`.production` 唯一生产值；`.preregisteredFallback` 只给实验室，同 `AcuteTuning` 的做法） | 这些「日」是周期自己时区里的当地日，换成 `Date` 要么丢时区、要么假装是 GMT 零点；R-P7-22 要求「无状态纯函数、从全部 D_d 算」，重起点在函数里处理才是唯一真相。翻转：类型换回 `Date`（由调用方给时区） |
| R-P7-G11 | 阶段 7 之前落的 `crossSourceRHR` 事件（只有 `isInconsistent`，没有 `state`）怎么读 | 解成 `.learning(daysWithDifference: 0)`、`unusualOffset = false`：**不抑制**。只在进程重启后、下一次引擎运行之前起作用（`EngineService.latestCrossSourceStatus()` 的回退）；下一次运行按全部历史重算、状态翻转落新事件。编码只写 `latestDate`、`recentDifferences`、`state`、`unusualOffset`（偏移与带就在 `state` 的关联值里，不在外层重复）；`isInconsistent` 成为 `suppressesRHRAlerts` 的计算别名 | 旧的「不一致」来自固定带 [0, 10]，正是本任务撤掉的判据（第 17 节：它在检出的感染簇里挡掉 6–7% 的推送）；按它继续抑制等于在升级后再悄悄静音一段。翻转：旧 `isInconsistent == true` 解成一个带 NaN 偏移的 shifted（不推荐） |
| R-P7-G12 | R-P7-22 与 Task 5 规则里没写死的状态机细节 | ① **学习**：学习起点起满 56 个日历日、且最近 56 天（不早于学习起点）有 ≥ 28 个 D_d 的第一天学完；偏移与 MAD 取那个窗；D_d 不够的人一直学习（窗随日子前滑，`learning(daysWithDifference:)` = 当前窗里的 D_d 数）。② **shifted** 的 `since` = 条件成立的第一天，`recentMedian` = 这 14 个 D_d 的中位；条件一断（缺一天或回带内一天）即回 `consistent`（同一偏移），连续计数清零。③ **重学**：shifted 第 since … since + 27 天（28 天），第 since + 28 天起 `relearning`，D_d 不截断（同一台设备）；学完回 `consistent`（新偏移，可能是异常偏移）。④ **异常偏移**只提示：`suppressesRHRAlerts` ⇔ `shifted`，不看 `unusualOffset`；学习与重学期间恒 false。⑤ 事件的「翻转」= `state.kind` 或 `unusualOffset` 变了（学习天数、最近 D_d 的变化不算） | 「56 个日历日内 ≥ 28 个 D_d」按滑动窗读，Apple 日间 RHR 稀疏的人（实地核对 1：88 天里 10 天）永远不会被一个没学好的偏移抑制；异常偏移仍可能是真的（个人差），它之后的变化照样是变化。翻转：各一处 |
| R-P7-G13 | 预注册的 X 表结果：空跑达标，「阶跃 21 天内 ≥ 80%」主设定与备选都不达标（第 17 节） | 按预注册协议**不采纳备选**，生产保留 R-P7-22 的主设定（max(5, 3s)），这一条**停在收口闸由 Roger 裁定**。数：空跑抑制段 0.01 / 0.00 段 / 人年（调参 / 留出，≤ 0.5 达标）；阶跃 21 天内 1 / 120、0 / 120（备选 0 / 0）；112 夜内 82 / 86 人，延迟中位 36 天；检出的感染簇里推送全被挡 0（固定带 7% / 6%）。可选的改法（都**未试跑**，需 Roger 定后另行预注册）：(a) 接受结构延迟，把条件改成「112 夜内 ≥ 80%」（现 68% / 72%，也不达标）；(b) 偏移变化的判据改用 14 日窗的 D_d（结构下限约第 24 天）；(c) 连续天数 14 → 7（约第 29 天）；(d) 两者都改（约第 17 天，唯一进得了 21 天的组合，空跑误判要重新量） | 结构上达不到：D_d 是 28 日窗均值（计划「D_d 的算法不变」），+6 bpm 的阶跃第 k 天只移过 6(k + 1)/28，越出 ±5 最早第 23 天，再连续 14 天 → 最早第 36 天；备选带半宽 6 时阶跃走完 D_d 恰在带沿，无噪声永远判不出。预注册写死时没算这个下限 |
| R-P7-G14 | T5 的回放节与 lr-inspect 节放哪 | 回放：`EngineReplayCLI --cross-source`（只配 `full` / `holdout`；只跑空跑、急性注入、WHOOP 阶跃，不跑冻结上限的重跑，每份约 2 分钟）写第 17 节（标记 `replay-results-p7-5` / `-holdout`，小标题 `17.` / `17h.`）；X 表的跨源行从 `DaytimeHeartTally` 搬进新的 `CrossSourceTally`，三列（旧固定带作对照、生产、预注册备选）同一次回放逐日跑，旧固定带列逐位复现第 16 节 X 表的固定带行；`--preset full` 的完整版此后 X 表也是这张三列表（第 16 节冻结）。lr-inspect：第 11 节「跨源偏移与白天心率」排在第 7 节之后（第 8–10 节归 T6、T11、T12），白天零步心率一段留给 T13 | 引擎未改，重跑完整版只会复制第 16 节的 A–W；节号按合入先后，与并行车道撞号时合入者改一个前缀 |
| R-P7-B1 | 哪些读段能被提示（车道 B，T8 实现时补） | 只有后面紧跟一个发通知的走动段（段表读走交替，走动段 k 紧跟读段 k；序号 < 通知上限 8）的读段有提示决定；兜底截断、后面没有走动段的末段没有——它要么读到兜底（整场兜底截断、不合格），要么没读完，永远进不了主分析集。跳过随机化的会话（急性候选日、实验关闭、显式 / 覆盖节奏）照样有提示决定：提示与实验与否无关，分段自评也喂精神预报标签；分析只看随机化的单元 | 提示就是走动通知（R-P7-9），没有通知就没有提示；实验节奏一场最多 6 个走动段，上限只对不在实验里的长节奏起作用 |
| R-P7-B2 | 自评在设置里关掉时的提示 | 提示决定照写进单元，π 记 0、不提示；走动通知不带自评类别 | 设置是会话开始前就定的、与臂无关的事实，按它不提示不破坏 MCAR；照写决定让事件与单元对得上（「为什么没提示」有记录）。翻转：`ExperimentContext.segmentPromptsEnabled` 恒 true |
| R-P7-B3 | 「读到走动段开始」与「应答」的精确口径 | 完成 ⇔ 截止 min(结束 ?? 兜底, 兜底) **严格晚于**读段计划终点（恰在走动段开始时结束不算：通知随结束取消）；应答 ⇔ 抽中 ∧ 来源 `.segmentPrompt` ∧ 自评时刻 ∈ [走动段开始, +30 分]（两端含），在写下首击时记（`ExperimentUnit.recordRating`）。在走动段里结束、用结束弹层给的自评（`.sessionEnd`）即使先到也**不算**应答，只进敏感性分析 | 结束弹层是用户选择停下才出现的入口——正是审计第 6 项的碰撞因子；它若抢了首击，这一单元按「没应答」进有效性门的应答率，按臂的差由门挡 |
| R-P7-B4 | 有效性门数哪些单元、区间怎么算 | 数：该因子在实验里（处理列非 0：p ∈ (0, 1) 且水平已知；走动因子不含 k = 0）∩ 有提示决定 ∩ 除「过短」外合格（已结束、未兜底截断、当日无排除标签、非急性候选）∩ 读段开始了（有效 > 0）。完成率 = 读到走动段开始 / 这些；应答率 = 窗内应答 / 其中被提示的。差的置信序列 = Agresti–Caffo 调整的 Wald（每臂加 1 个成功 1 个失败）× m(nₕ + nₗ)，裁到 [−1, 1]；任一臂没有单元 → [−1, 1]（不挡）；「|差| > 0.10」用原始点估计 | 原始 Wald 在 p̂ = 0 / 1 时方差为 0，3 对 3 的小样本会「确定地」挡住（Agresti & Caffo 2000）；「过短」本身就是没读完，不能从完成率的分母里剔掉。翻转：一个函数 |
| R-P7-B5 | 分析口径变化时清零连号放在哪 | 放进纯函数 `ExperimentLifecycle.advance`：状态加 `analysisTag`（阶段 7 之前存的状态解出 nil，视作口径变化），本周分析的口径与之不同 → 先清零全部因子的连号与计票截止，再计本周一票；已定案、已回表、一年期限的起点不动。不在 `ExperimentLifecycleState+Defaults`（AppCore 的读取）里做 | 纯函数可测、周任务之外（导入备份、lr-inspect 重放）同一口径；读取时改状态会让「读」有副作用 |
| R-P7-B6 | 走动通知的一键自评（owner 暂停全部 UI 工作后） | 只做后端与数据接口：AppCore 的类别与动作 id（`walkCategoryID`、`walkRateActionIDPrefix`）、`SegmentRatingTarget`（按阶段 6 Task 10 的契约：通知 id 与 Live Activity 读段终点的解析、动作 id 往返）、`NotificationPlan` 只给抽中的读段挂类别、`ExperimentUnitService.promptPlan`；app 适配器注册五个后台动作并转给 `segmentRated`（不是视图）。Live Activity 按钮、app 内自评条、结束弹层留给 UI 阶段；阶段 7 计划原「T8、T9 在阶段 6 T10、T12 之后合入」的条件按 owner 的新指示取消 | 提示要真的发到才有应答；通知动作是唯一不需要视图的入口 |
| R-P7-B7 | 衰减门挡不挡「大概没差别」（车道 B，T9 实现时补） | 只挡方向性结论：近 4 周判衰减时 helps / noDifferenceOrHarm 改为「还在观察（decaying）」，probablyNoDifference 照出；投票同理（「大概没差别」衰减时照投 −1，方向性两态衰减时 0 票，旧规则） | 衰减 = 近窗反号或不到全程一半；真效应为 0 时这本就是常态。T9 模拟 5（N = 1,000）：n = 365 时等价可达 87.8% / 86.9%（走动 / 间隔）；若按计划原文把「非衰减」放进门，只剩 48% / 48%，「≥ 80%」达不到。翻转：`state` 一处、`vote` 一处 |
| R-P7-B8 | 「所需单元」的式与功效 | 检出：(m(n) + Φ⁻¹(π)) · 2σ/√n ≤ δ（规格 9.3 功效段原式）；等价：(m(n) + Φ⁻¹((1 + π)/2)) · 2σ/√n < 0.5（整个置信序列以概率 π 落进 ±0.5）。计划原式 m(n) · 2σ/√n < 0.5 是 π → 0 的「最早可达」点（σ = 1：152 个，即审计与 R-P7-11 的「约 150」）；给用户的「开始前要多少天」用 π = 0.8（σ = 1：316 个；σ = 1.3：551 个）。n 在 60…2,000 里找，找不到为 nil；σ 取本人（由主效应 SE 反推 σ ≈ SE·√n/2），不可得时 1.0；所需日 = max(56, ⌈单元 / 每日单元⌉) | 在 152 个单元时等价的概率约为 0（半宽刚好等于界）；说「约 150 天就能知道没差别」会系统地过度承诺。模拟 5 在 n = 365（> 316）时实测 87%，与式一致。翻转：`ExperimentConstants.Equivalence.defaultPower` |
| R-P7-B9 | 零假设模拟里计划没写死的量 | 状态 = 本读段的潜在状态 s = u_d + σ_ε·z（与结局同一个 z），s < 0 为「差」；停止 = 读段内每分钟风险 h 的指数分布，h 取网格 {0.005, 0.01, 0.02, 0.03}（计划只定了 ×1.5、×2 两个倍数）；看点 = 一年内第 56–364 天每周一次、走生产的周分析路径；1,000 条的完整版（`DV_EXPERIMENT_MC_FULL=1`）在每个 h 上都断言、全部通过，120 条的完整版取 h = 0.01 与 0.02，缩小版用 h = 0.02（网格上「无门」假结论率最高、对门最苛刻的一点——按最坏情形选，不按过关选）；模拟 4 的「≤ α」与其余一样带 3 个蒙特卡洛标准误；模拟 5 的「≥ 80%」在 N ≥ 100 时按点估计、缩小版放宽 3 SE。缩小版另核「门确实接进四态」（末看点间隔因子停在 observing(attrition) ≥ 90%），去掉门的变异在默认套件里就红 | 基线风险决定选择偏倚有多强；网格 + 最坏点比挑一个值更诚实（全部行见 `docs/replay-results.md`「实验：臂依赖停止的零假设模拟」） |
| R-P7-B10 | 模拟太慢 | `Package.swift` 里 `Experiment` 与 `ModelEngine` 同一写法：macOS 的 debug 构建以 `-O` 编（iOS 的 Debug 构建不受影响） | 臂依赖停止的缩小版未优化约 66 秒、`-O` 后约 6 秒，完整版（120 条 × 4 个 h）约 1 分钟；不改语义（不开 fast-math，与 Python 金标准的 1e-9 对拍照过）。与计划「Package.swift 只由 T3、T4 改」的车道约定不同：owner 允许 Package.swift 冲突，改动只有一个 target 的 swiftSettings |
| R-P7-B11 | owner 暂停 UI 后 T9 的两处映射 | 不做：`ExperimentDisplay` 的四态映射等阶段 6 T12（它还没把三态接进 `ExperimentDisplay`，main 上只有最小形状）；`ExperimentStatusFact` 映射等 T3 的 `Insights` 包（本分支没有）。数据都在：`experimentAnalysis` 事件里有四态与原因、有效性门、敏感性分析，`ExperimentForecast` 给所需单元与日 | 映射是纯转写，接的时候按 `FactorState` 的四个 case 与 `ObservingReason` 一一对应即可 |
| R-P7-A1 | SRI 的周窗落在哪 8 个睡眠日、覆盖按哪个时区（车道 A，T6 实现时补） | 以 `weekEnding` 所在当地日 E 为最后一个睡眠日的锚点：睡眠日 E−7 … E（窗口日历，`AgeInputsBuilder` 的周界不变），周一清晨周更时最后一个睡眠日就是周日晚那一觉；结算时刻之后到周一正午的几个小时还没有记录，按清醒计（只可能漏掉周一上午的小睡）。覆盖按记录**自己的** `timezoneOffset` 取 `start − 12 h` 的当地日（与 `nightAnchorDate` 用周期自己的时区同理），分钟比较在窗口日历的栅格上（「跨时区……窗口按周期时区（沿用）」）；实验室的真值记录随之带上这一夜的偏移（原为 0；日历日口径不读它，第 16 节 U 表逐位不变） | 最后一个睡眠日取 E−1 会丢掉最近一夜；覆盖按窗口栅格判会让出行首夜的归属随时差漂移。零成本 |
| R-P7-A2 | 计划 Task 6 规则「年数 = −(ln HR(SRI) − ln HR(参照)) / b × r × w」多了负号 | 按正负号的本意实现：years = r·w·(ln HR(SRI) − ln HR(参照)) / b，正 = 偏老（SRI 低 → HR 高 → 偏老），与其余四项、第 16 节 U 表「SRI 偏低 → 偏老」、测试「年数偏差的符号与 SRI 偏差相反」一致 | 照原文会让规律的人显得更老。零成本 |
| R-P7-A3 | 分段剂量的区间怎么进现有的五源传播（计划只写了「节点 ±5 的盒子」与「与现有 r / b / CI 的盒子一起传播」） | `MetricHazardSpec` 加 `Dose`（`.logLinear` / `.sleepRegularityCurve`），SRI 行没有「每单位 HR」（取不到，不会被误当斜率用）。系统项：SRI 一项在 b 两端 × r 两端 × 平移 s ∈ {−5, 0, +5} 上逐项取极值（节点与参照整体平移 s ⇔ 在 SRI − s 处求值、参照不动）；HR CI 项：Table 2 全调整模型各组的 95% CI 下沿 / 上沿逐节点连成两条曲线（Q1 恒 1），取与中心较大的差；后验项：有限差分 max\|years(SRI ± 1.96·SD) − years(SRI)\|（曲线两端平坦，局部斜率会把 Q5 以上的后验不确定性算成 0）。其余四项逐位不变 | CI 对 Q1 的对比含 Q1 水平本身的不确定，当作曲线形状的不确定偏保守（宽）；典型用户（SRI 88）半宽 2.04 → 2.07 岁，仍在规格「典型 ±2–3」。翻转：一个函数 |
| R-P7-A4 | 「3.4.0 在无漏戴、SRI 恰为参照值的输入上与 3.3.0 逐位相同」——参照从 80 变成 81，同一个 SRI 值不可能两边都恰为参照 | 按「改动触及不到的输入」读：没有 SRI 时中心与区间与 3.3.0 的位模式逐位相同；SRI 恰为**各自**的参照（3.3.0 的 80、3.4.0 的 81）时该项恰为 0 年、中心逐位相同（区间不同：3.4.0 在参照处也有处理方式带，这正是改动本身）。金标准是 3.3.0 在 main 3252a45 上算出的位模式 | 零成本 |
| R-P7-A5 | T6 的回放放哪、怎么跑、旧口径留在哪 | `EngineReplayCLI --sri-only`：只跑 SRI 通道（不跑引擎，约 3 秒），写进第 18 节「SRI：覆盖感知与剂量曲线」（标记 `replay-results-p7-6` / `-holdout`，小标题 `18.` / `18h.`；节号按合入先后分配——第 17 节是车道 G 的 T5，本分支 rebase 到它之后取下一个空号），第 16 节不动。`SRIVariant.production` 仍指 V₀（3.3.0：日历日、有效日 ≥ 5、线性剂量、参照 80），`.coverageAware` 是 3.4.0；每个变体的真值也用该变体的算法（真值全覆盖），偏差只剩漏戴那一部分。3.3.0 的周值与剂量作为只供对照的函数留在 AgeEngine（`SleepRegularityIndex.legacyCalendarDayWeekly`、`SleepRegularityDose.legacyLinearYears`）：实验室与 lr-inspect 第 8 节都要它，年龄换算不读 | 整套 `--preset full` 要 8 分钟且只为一张不涉及引擎的表；两处各抄一份旧算法会漂。翻转：删两个函数与一个变体 |
| R-P7-A6 | 规格 6.2 一致性检查（引擎测试）要 SRI 的「每 SD 边际 ln HR」，分段曲线没有 | 取 Q1→Q5 中位的端到端斜率 ln(0.70) / 24.7 = −0.01444 / 分（× SD 12 = −0.1733；3.3.0 的 −0.1671）；联合保留比 SRI 0.741 → 0.752，被标记的轴不变（VO2 max、睡眠 RHR） | 只在测试里用，不是运行时路径。零成本 |
| R-P7-A7 | 年龄服务从哪读锻炼与「锻炼窗内已计的步」（车道 A，T7 实现时补） | Ingestion 新协议 `DaytimeActivityReading`（`appleWorkouts`、`countedTotal(.steps / .pushes)`），`AgeService` 的可选依赖（缺省没有 = 不折、不剔除，与 3.4.0 输入相同）；生产实现 `HealthKitSummaryAdapter`（Apple 锻炼经 `HealthKitSource.appleWorkouts`，窗内总和经新加的一个公开包装 `HealthKitSource.total(_:from:to:)`，与日聚合同一查询与白名单）。只读 Apple 锻炼、不经 `MergedWorkoutReader`：WHOOP 的锻炼没有活动类别与气温，本来就不折、不剔除，合并只会多一次读库。不加进 `HealthSummarising`（在结算编排器的文件里，车道 E 的地盘，替身遍地）。轮椅使用经 `AgeService(usesWheelchair:)` 传入（`UserProfileBuilder.usesWheelchair(HealthProfileFacts.usesWheelchair)`，app 组合根；它不在档案里，变了档案不变也强制重建引擎一侧） | 最小的接缝：一个协议、一个适配、一行包装。翻转：换成 `MergedWorkoutReader` 只改适配 |
| R-P7-A8 | 当量的几处没写死的细节 | 缺 METs 时的缺省：非步数类 5.0（`WorkoutActivityKind` 分不出骑行与游泳，取这一类里一般强度条目最低的一档，落在 100 步 / 分），轮椅锻炼 4.0（同落中等档；弱）——校准清单。锻炼先裁到白天窗（跨窗只算窗内那段）。「扣去窗内已计的步」按总量：净当量 = max(0, Σ 当量 − Σ 窗内已计)，只往上加、总量不低于实测；轮椅使用者扣推动。底数（步数 / 推动）缺时总量缺，不拿当量顶替。锻炼或窗内计数读不到 → 不折（宁可少折也不重复计），记日志、结算照常。「当量占比 > 50%」= 净当量 / 总量，恰 50% 不标 | 计划只给了分档与「扣去已计的步」；总量扣减比逐次扣减少一次近似，但可复算、不会把实测往下扣 |
| R-P7-A9 | 微生命与触发 2「读同一 total」怎么落地（Apple 锻炼不落库，动作引擎逐日回看时查不回当时的锻炼） | 结算时 `AgeService` 算出活动步数，与只看步数不同时（有折当量的锻炼，或轮椅使用者）落一条事件 `activityEquivalents`（`ActivityEquivalentsEvent`：白天所属周期、窗、`ActivityEquivalents`、折了几次）；`ActionService` 读近期这些事件、`ActionInputsBuilder` 把上一行周期的那条挂到 `ActionDay.yesterdayActivity`，触发 2 读 `yesterdayActivitySteps`（有记录读它的 total，否则读步数），回填日重建的微生命同样读它；没有事件的白天与之前逐位相同。动作 A 的步数漂移与典型步数仍读步数（走路本身）。不改存储 schema（事件表）；ActionEngine 不升版（决定逻辑不变，只换输入口径） | 计划第 2 节「新数据走事件表」；派生量留痕与 `ageWeekly` 同理。新事件种类不在第 2 节的清单里，按本裁定加 |
| R-P7-A10 | VO2 高温剔除与个体 SD 的口径 | 剔除作用在 60 日均值与 180 日个体 SD 的样本集上，**不**作用在校准门的计数上（计数数的是合格估计）；设置页之外的临时校准偏置用剔除后的均值。一条样本匹配前后 2 小时内结束的锻炼里气温最高的那次（≥ 30 °C 即剔，含 30、含 2 h）。个体 SD 的 MAD 以相邻差的中位为中心。证据（剔除、参与条数、SD）随 `ageWeekly` 事件留痕（`AgeWeeklyEvent.vo2`，可选键）；lr-inspect 第 5 节读这些事件（锻炼不落库，库里看不到气温） | 「永不改数据」：只动样本集、留原因；门不因剔除推迟解除 |
| R-P7-A11 | 关闭身体年龄的落点（UI 暂停） | `AppPreferences.bodyAgeOptOut`（缺省 false，`decodeIfPresent`；进备份的六项之一；`effectivelyHidesAgeLine` = 隐藏年龄行 ∨ 关闭）。场景：`SettlementFacts.bodyAgeOptOut`（可选键，false 不编码）→ 体型锁持平、`lockedBody` 不带 `figureSketch`（压过「校准中」的线稿）、不透明度 1、年龄行空；`SceneService` 每次合成读一次偏好。组件的 `AgeLinePreference` 同时认这个键。`AgeService` 不读它（年龄照算，关了再开历史都在）。不做：设置页的开关（owner 暂停 UI）；`DailyReport.bodyAge = nil`、周报与导出不含身体年龄——T19 / T24 组装时读同一个偏好（本分支没有组装器） | 计划「关闭」一条的数据面全做；视图与尚不存在的组装器留给各自任务 |
| R-P7-A12 | SceneEngine 升版的「逐位相同」 | 3.4.0 只改拄杖阈值（+4 / +3.5 → +5 / +4.5）与关闭身体年龄的一支：平滑 Δ 不在 [4, 5) 且没关的输入上，画面与 3.3.0 逐位相同（只有 `sceneVersion` 不同）；没关的事实位编码与 3.3.0 逐字节相同 | 零成本 |
| R-P7-D1 | 入睡偏移列的经验矩取什么（车道 D，T14 实现时补） | 第 t 夜 28 日窗（`rows[t−28..<t]`，与当夜 bedtimeShift 同一窗）里每个入睡时刻相对**当夜的** 28 日环形中位的偏移（小时，折到 ±12）——正是当夜 bedtimeShift 的参照分布——的均值与样本方差（n − 1，平方和直接累加、不开方再平方）；窗内入睡 ≥ 14 即建立，方差可以为 0（作息极规律时缺这一列不加方差） | 计划原文「近 28 夜均值 / 方差」有两种读法：各夜各自的 bedtimeShift（每夜对自己的中位）要回算 28 夜、且参照点不同；按当夜中位的偏移是缺列那一夜 x_j 的边缘分布本身，矩匹配要的正是它。零成本 |
| R-P7-D2 | 「已建立」按列还是整体 | 整体：三列的历史统计量（strain、TST 的 60 日窗各 ≥ 14 个有效值且样本 SD > 0，入睡的 28 日窗 ≥ 14）**都**建立才边缘化；任一列未建立 → 三列全空、有回归块的特征当夜不入滤波，与 2.11.0 的冷启动同一路径（长时间没戴后 60 日窗凑不满 14 个值时也回到这里） | 计划 `Regressors.isEstablished` 的定义；只对一列未建立就边缘化，要给那一列编一个没有数据支撑的均值与方差。降级：未建立记 `regressors.missing`（语义收窄），已建立而缺列记新键 `regressors.marginalized`（占位行照记，它们本来就没有观测；`lr-inspect` 第 3 节只数入了滤波的夜）|
| R-P7-D3 | V′ 怎么进 Student-t 与方差学习 | V′ = S·k_obs + Σ_缺 σ_j²(a_j² + R_jj) 整个当作这一步的观测方差：一步预测 Q = FᵀRF + V′、z = e/√Q、w = (ν + 1)/(ν + z²)、稳健观测方差 V′/w、Joseph 形式与 `.regressionOnly` 的 q_R 都用它；方差学习的式子不变（S′ = (δ_v·n·S + S·z²)/n′，z 按 Q′ 标准化） | 计划「观测方差 V′ = V + …；Student-t 稳健权重照常」的字面；只对 S·k_obs 除以 w、边缘化项不除是另一种同样可辩的写法，差别只在离群的缺列夜，量级远小于缺列本身。翻转：`DiscountDLM.step` 一行 |
| R-P7-D4 | 缺列的 β 是否直接更新 | 按 F̄（缺列取均值）做普通的线性最小均方误差更新：Cov(θ, y) = R F̄ 恰好成立（x_j 与 θ 独立），所以缺列 β_j 的增益是 (R F̄)_j / Q′。z 化的两列 μ_j = 0，β_j 只经它与水平、别的 β 的协方差联动（计划原文）；入睡列 μ_j ≠ 0 时多一项 μ_j·R_jj（μ_j 是窗内偏移对中位的均值，量级 ±0.1 h），这是矩匹配推出来的，不另设掩码把它压成 0 | 不把 β_j 强行冻住：冻住不是任何一致的条件更新，协方差会与均值脱节（R4-5-2 同一教训）。零成本 |
| R-P7-D5 | 协变量值非有限 | 前一白天 strain 或当夜 TST 非有限（NaN / ±∞）按该列缺失、边缘化（与 `zScore` 对非有限返回 nil 同一口径）；历史窗里的非有限值让均值 / SD 非有限 → 该列未建立 | 与 2.11.0 的 nil 条件逐条对应（`CovariateBuilder.zMoments` 与 `zScore` 共用），齐全的列逐位不变 |
| R-P7-D6 | T14 的版本号、回放节与表字母 | 版本按合入先后（R-P7-37）：T14 先于车道 C 的 T11 合入，取 **ModelEngine 2.12.0**，T11 取下一个号（计划第 2 节的「预计顺序」T11 → T14 不再适用）。回放写**第 19 节**（第 17 节已归 T5 的跨源行、第 18 节归 T6 的 SRI 通道；标记 `replay-results-p7-14` / `-p7-14-holdout`，前缀 `19.` / `19h.`；第 16 节冻结，`--preset full / holdout` 默认写第 19 节，`--cross-source`、`--sri-only` 仍写第 17、18 节），新表字母 **AF**（AE 归 T10） | 控制者 2026-09-25 按合入顺序定号；实施时起先按预计顺序取 2.13.0 / 第 17 节，rebase 到 main（T5、T6–T7 已合入）时改成这里的号。标记按任务号，不撞 |
| R-P7-D7 | 「红色、黄、行为层逐夜相同」怎么证 | 两层证据：(1) 常驻测试——去掉 ln rMSSD / 睡眠 RHR 两个 DLM 与其长期发现后的指纹在三条有缺列夜的序列（男、女）上等于 2.11.0 源码算出的值；(2) 回放全人群（调参 + 留出两个预设，各 17 个场景 × 120 人，共 4,080 条轨迹）逐夜的急性判定、黄、确认层统计量与 h、红、标签、SWC 带、行为发现、另三个特征的长期发现、SpO₂ 水平、校准结果、RHR 基线 z 与终态改标的散列，2.11.0 与新版逐人逐场景相同（一次性的核对工具，不进仓库；结果记在第 17 节） | 引擎版本不保留旧行为的开关（不给 `replay` / `advance` 加变体参数，避免与车道 C 的 `tuning:` 在同一签名上冲突），所以逐夜对拍靠改动前后各跑一遍 |
| R-P7-D8 | 采纳 T14，虽然留出种子红色 3.19 > 3.15、较快下降检出一格低于容差（控制者裁定，2026-09-25） | **采纳**。(1) 硬预算里「红 ≤ 3.15（留出）」是给改急性层的 T11 的；T14 让每一个红、黄、行为夜都逐夜不变（R-P7-D7），这正是计划 T14 自己的预注册判据，所以 V₀ 继承的 3.19 不挡它。(2) 计划为 T14 预注册的其余判据全过：长期层空跑 +0.04（调参）/ +0.02（留出），在 ≤ +0.05 内；DLM 失效 0；缓慢 RHR 上升 −1 / +2 个百分点，在 −2 内；「ln rMSSD 下降」的正式场景是第 13 节 Q 表的 −0.12 × 8 周，检出 19% → 21%（调参）/ 19% → 22%（留出），上升。(3) −0.24 × 8 周的较快下降在调参种子上 64% → 62%（−2.5 个百分点，77 → 74 / 120）、留出 68% → 67%（−1），约 3 / 120 人，在二项噪声之内，记为次要观察、不作采纳条件 | 缺陷 9 的修法不碰急性层；把 T11 的绝对红色门槛套在它身上，会让一个逐夜证明不动红色的改动永远排在 T11 后面。数字以 rebase 到 main（9242bc8）后重跑的第 19 节为准 |
| R-P7-E1 | T20 之前准备度的解释字段（车道 E，T19 实现时补） | `contributors` 空、`driver` 取 `.noClearDriver`（冻结契约里非可选，空列表配 `.contributors` 自相矛盾）；`bandPosition` / `band` / `tierChange` nil；`rolling7LnRMSSD` 照填引擎的 7 日均值。`ReportRenderer` 在 T20 之前**不**说「今天没有明显原因」——没排过就说「没有」是没看就下结论（用户需求第二条） | 计划写「driver = .noClearDriver 不写，字段 nil」，字段非可选，取「值写、句不说」。T20 接管这一句 |
| R-P7-E2 | 坡度的「上过屏」与记号 | 场景快照按报告画出了档（报告有显示档、结算是今天的）并写成功 = 上过屏；每个周期记第一次，新事件种类 `dailyReportShown`（detail = `ReportShown`：画的是哪一份、哪一档；事件记录时刻 = 上屏时刻）。「需要重新连接 WHOOP」只占字幕行、坡度照画，所以算上过屏——与动作的 R-A26 不同（动作那一行被系统状态句盖住了）；临时结算是虚线占位、没有档，不算。锚点 = 记号的 `reportGeneratedAt` 指向的那一份（容差 1 ms；风险名单审查第 5 条，原为「生成不晚于首次上屏、有准备度的最后一份」，见 R-P7-E19） | 场景快照表只留 48 行，事后查不了「画过没有」；记号一天一条。翻转：R-A26 口径只差 needsReauth 一位 |
| R-P7-E3 | 粘性与修订的细节 | 粘住的是显示档与说明它的 `displayAdjustment`，其余字段取新算的；新算的已没有档（haze 变全）→ 准备度、haze、置信都保持上屏的（否则坡面变虚线，也是改了已显示的判定）。原因从数据推：ModelEngine / AgeEngine / Insights 版本变 → `engineUpgraded`（没上过屏、档没变也标注，「重算历史并标注」）；WHOOP 事后重算（`SettlementKind.corrected`）→ `whoopRescored`；「身体不适」有无变 → `userTagged`；其余（回填后重结算、迟到数据）→ `inputsLate`。likely → Recover 记 `possibleOffSignal`（冻结的枚举只有两个 case，读作「有点不对劲改了显示档」，分级看 `offSignal.grade`） | 计划只给了 `resolve(new:previous:shownAt:)` 的签名，原因由数据推，不另加参数 |
| R-P7-E4 | 「haze 为部分 → 置信 low」接进显示档后与 `Haze.partial`「坡度照常」矛盾 | 置信（因而显示档）只看关系到 HRV 读数的部分原因（`InsightsConstants.Confidence.readinessPartialReasons`，目前为空）：昨天手表佩戴不足、HealthKit 读不到、身体年龄校准中只关小人与体型，不说「今天的判断数据偏少」、不把坡度收向 Steady。T3 的 `ConfidenceAssessor` 不改（它的「部分 → low」照旧成立，报告组装交给它的是 `readinessHaze`） | 真实引擎的逐日结算测试：照字面，身体年龄校准的那几周（新用户；VO2 与步速的门没有样本时要等满 8 周才豁免）每个 Care / Go 都显示成 Steady——用户需求第二条「永远叫人休息」的反面。**控制方已批准（T19 风险名单审查）**。下游文案（T20 的原因句、T24 的周报）不得把「haze 为部分」当成低置信来说；翻转：把三个原因加进那个集合 |
| R-P7-E5 | 报告核心放在结算里还是 `InsightsService` 里 | 放在结算里：`SettlementCoordinator.writeSettlement` 建核心（覆盖、基线、haze、置信、持续档、显示档）并按已有报告与上屏记号粘住，同一步写 `statusTier` 与 `dailyReport` 事件；`InsightsService` 只做结算之后才有的——补齐动作行、数据说明、动作引擎版本（原子的「取最后一份 → 补齐 → 不同才落」，改不了档），升版后按库重算历史（`DailyReportAssembler.rebuiltInputs` 与结算时同一个纯函数）。画面读「生成不早于这行结算」的最后一份报告，没有就按结算画。持续档由报告自己用 `StatusItem.tier` 算（与年龄引擎同一个函数），「显示档 nil ⇔ haze 全」按构造成立；年龄引擎的状态项只在报告没建成时退回。结算种类：临时 / WHOOP 事后重算 = corrected / 其余（含回填后重结算）= final。身体年龄的呈现类别在 T7 合入后由补齐填（R-P7-E21） | 放在服务里时，报告一步超时（与动作一步同一时限）就会让画面先按结算画、报告落了再按粘住的档画——一天翻两次；列与画面也会在修正后分叉。计划的 T21 本来就把三级放进结算 |
| R-P7-E6 | 置信的两个夜数与带是否建立 | 7 日窗 = 目标及之前 6 行（按行下标，空洞补占位行），SWC 带的有效口径（检测器可用、有 ln rMSSD、有效标签不含带的排除集；标签取每个周期最后一条 `engineRun` 并上引擎此刻的事后改标）；引擎说 7 日均值可评估时按至少 3 夜算。硬件更换下界不看：带建立时 7 日窗整段在更换之后。累计有效 HRV 夜 = 到目标为止已打分、非校准、rMSSD > 0 的周期数（不看标签）。带是否建立：带层未激活，或有 7 日均值却没有带位置 → 未建立 | 引擎输出里没有带的状态与窗内夜数；不动 ModelEngine（车道 C、D） |
| R-P7-E7 | `NightCoverage.channelsPresent` 是 `Set`，合成编码的字节随实例的哈希种子变 | 编码按 `NightChannel.allCases` 顺序写数组（JSON 形状不变，解码照旧）；同一份报告两次编码逐字节相同 | 事件 detail 的约定是「同一内容编出同一串字节」 |
| R-P7-E8 | T19 的回放与 lr-inspect | lr-inspect 第 12 节先于第 8–11 节落地（它们归各自的任务）；Z 表的「显示档规则改变的天数占比」等 T16 的 Z 表合入再加一行——T21 之前显示档只在「基线暂定且带已建立」时与持续档不同，实验室里接近 0。`IngestionTests`、`InspectCoreTests` 加 `Insights` 依赖（只动测试 target） | 车道依赖 |
| R-P7-E9 | 感觉打卡的几处口径（车道 E，T22 实现时补） | ① 打卡与报告按**日期**对：起床日 = 打卡的当地日（打卡自己的时区），不按「打卡时库里最新的周期」——结算前醒来就打卡时库里最新的还是昨天的周期；结算后的补齐与打卡时的更新都按这个日期挂上。起床日 = 报告新加的 `wakeDay`（主睡眠结束的当地日）；没有它的旧报告退回夜锚点日 + 1（风险名单审查第 8 条：正午之后才睡的夜班，夜锚点 + 1 会错一天）。② 当天的感觉摘要 = 最新一条（哪个时段都行）+ 当天最后一条**早上**打卡对显示档的一致性；当天还没有早上打卡 → noData。③ 滚动一致率：可比（有档）的早上打卡、每天一条，最近 60 条，< 20 条不出；R-P7-40 的「≥ 60 条后每 4 周出一次」是周报与校准清单第 57 条的报告节奏，常量留着给 T24。④ 精力标签落在新事件种类 `forecastCheckInLabel`（`ForecastLabel` 同一结构），现行校准作业只读 `forecastLabel`——「只落标签、不改校准」，两种一起用由 T26 接。⑤ `latest(for:)` 取当地日（可选时段）。⑥ 服务没有接进组合根：入口（app、组件、通知、Live Activity）都是 UI | 计划的时段、映射、门槛照写；这几处计划没说 |
| R-P7-E10 | HRV 序列的派生量用 ms 还是 ln（车道 E，T23 实现时补） | 值是 ms、另给 `lnValue`；7 日线、带、不确定度、摘要的均值与差都在 ln 上（SWC 带、DLM 水平、0.075 ln 门槛本来就在 ln 上，对数刻度的轴直接画 exp）。其余指标全按存储单位 | 同一个点上 ms 与 ln 各一套会让带与 7 日线比不了；契约写「HRV 另有 lnValue」 |
| R-P7-E11 | 第 4.3 节表没写死的带 | 滞后典型范围 = 滞后中位 ± 2 × MAD（规格 7.1、15 的「个人典型范围」，与 R3「回到带内」同一个带，皮温女性刻度下限照用；表里「± 2 × 刻度」是 T11 换刻度之后的说法）；滚动中位 ± IQR = 当天之前 28 天、≥ 14 个值、中位 ± 1 个 IQR（第 7 型分位；[Q1, Q3] 会让一半的日子落在带外）；入睡带 = 之前 28 夜 ≥ 14 个的环形中位 ± 60 分（带的两端可越出 [0, 1440)）；SRI 带 = 含本周的近 8 个周值 ≥ 4 个的中位 ± 5；SpO₂ 用同一滞后窗形的中位 ± 2 MAD（T11 的辅助通道之前）；白天零步心率按 R-P7-52 的窗形；稀疏指标的平滑线 VO2 60 日、心率恢复 28 日，≥ 1 个 | 计划的「± IQR」「± 刻度」有两种读法，取与引擎、规格已有定义一致的 |
| R-P7-E12 | 摘要的门槛与周值 | 计划给了 HRV 0.075 ln、睡眠 RHR 2、TST 0.5 h、步数 1,000、SRI 5；其余取引擎的 MCID（VO2 1、步速 0.05）或 T18 的 3 bpm（步行心率、心率恢复），没有 MCID 的是裁定值：呼吸率 0.5 rpm、皮温 0.3 °C、SpO₂ 1 点、入睡 30 分、步当量 1,000、白天零步心率 2 bpm、身体年龄 1 岁（校准清单第 70 条）。进摘要与 7 日线的点：有值、不排出基线（标签夜、校准夜、身体不适）、不是高温剔除。周值（SRI、身体年龄）：最近一个周值对之前四周的周值均值（前段 ≥ 3），标准误 s₂√(1 + 1/n₂)。同一设备：两段里最后一次更换当天起才算，前段因此不够 → 数据不够 | 周值每周一个点，「最近 7 天 ≥ 4 个」永远达不到 |
| R-P7-E13 | 「SWC 带取引擎当日带」而引擎输出里没有带 | 用引擎公开的 `SWCBand.step` 在窗前 ≥ 120 天起逐夜推进（引擎当夜没激活带层 → 清空不推进；更换 WHOOP 那一行先清空；R1 的临时 EXOGENOUS 并进覆盖），标签取每个周期最后一条 `engineRun` 并上此刻的事后改标；滞后典型范围调 `RobustBaseline.assess`；皮温 60 日趋势照引擎规则写（引擎的实现不公开），对拍它的单窗参考实现。常驻测试：真实引擎 130 天，HRV 7 日线落在带的哪一侧 = 引擎的带位置、7 日线 = 引擎的 7 日均值，睡眠 RHR / 呼吸率 / 皮温（女性）由带反推的 z = 引擎的基线 z。事后改标来得比当夜晚时，图上用改过的标签（与引擎当夜看到的差这一处） | 不动 ModelEngine（车道 C、D，版本纪律）；给 `DailyEngineOutput` 加带要升版 |
| R-P7-E14 | 序列输入放哪、哪些来源还没有 | `SeriesInputsAssembler` 放 Ingestion（纯函数；`lr-inspect` 第 12 节不依赖 AppCore 也要用），`InsightsService.series` 读库后交给它，窗截到 400 天。Apple 的白天按起床日（日聚合窗起点的当地日）。还没有来源、先空着的：步当量与高温日（T7 / T18）、身体不适 / 高原 / 夏令时（T15）、周期建模暂停（R-P7-G1）、Apple 来源设备变化（日聚合不记来源）、实验定案日。HealthKit 没有数据 → Apple 的指标整段没有值、摘要「数据不够」、覆盖 0（`MetricSeries` 没有说明字段，数据说明在当天报告里）。`InsightsService` 的生产 init 多两个带缺省的参数：档案的基线选项（女性皮温下限）与居住地假日表。400 天窗的全部 16 个指标在 debug 构建里约 1.2 秒（每条门槛 2 秒）；release 的 200 ms 没在本机量（测试都是 debug 构建） | 车道依赖；性能门槛按构建方式取 |
| R-P7-E15 | T5 的跨源状态进报告的数据说明（T5 合入之后，车道 E 在 rebase 上补） | `.learning` → `crossSourceLearning`；`.relearning` 也是 `crossSourceLearning`（按新的差重学，`since` = 重学首日）；`.shifted` → `crossSourceShifted`（`value` = 近 14 天中位差 − 学到的偏移，bpm；`since` = 成立首日）；`.consistent` 不说；`unusualOffset` 另加 `crossSourceUnusualOffset`（`value` = 学到的偏移，可与 shifted 同时出现）。状态里的 `yyyy-MM-dd` 解不开时不填 `since` | 数据说明只陈述：重学与学习对用户是同一件事（还在认两台设备的差、不挡推送） |
| R-P7-E16 | 结算时刻与报告的对应（T19 风险名单审查第 1 条） | 结算时刻在 `performSettlement` 里截到整毫秒一次（`SettlementCoordinator.settlementInstant`），结算行的 `settledAt` 与报告的 `generatedAt` 用同一个值；「这行结算自己的报告」按 1970 起的秒比较、留 1 ms 容差（`ReportStickiness.generatedAtTolerance`），记号指报告、报告排序也用同一容差 | 报告经 `CanonicalJSON`（1970 起的秒）往返会丢最后一位、结算行不会；亚毫秒的时钟下约四分之一的结算找不到自己的报告：不记上屏（之后的修正粘不住），没有档的报告被列上沿用的旧档顶替。端到端测试走真实编排器与场景服务、带亚毫秒零头的时钟 |
| R-P7-E17 | 结算行与报告的写入（审查第 2 条） | 一步写、一次存：`VitalsStore.upsertSettlement(cycleID:reading:at:decide:)` 在库的 actor 里读这一周期的报告与上屏记号、已有结算行与最新一行 → 粘住 → 写结算行与 `dailyReport`，一次 `save()`。报告核心没建成（引擎没有当夜输出——真实 `AgeService` 此时状态项也没有档——或库读失败）：这个周期上过屏 → 列取上屏记号的档；否则退回持续档，持续档也没有 → 这个周期上次的列 / 最新一行 / Steady | 分两步写时，中间崩溃或抛错会留下「有结算没报告」；上过屏的周期退回持续档会改掉已显示的判定 |
| R-P7-E18 | 上屏记号的去重（审查第 3 条） | 场景服务不在本实例里记「哪些周期记过了」，每次画出档都调 `DailyReportLog.markShown`，由库的 actor 原子查重 | 删除全部数据后同一个周期号重新连上时，内存里的「记过了」会让记号永远不再写 |
| R-P7-E19 | 同一周期多份报告的先后与并发写（审查第 4、5、6 条） | 「最后一条为准」按报告自己的生成时刻（1 ms 内算同时），同时的补齐过的（`versions.action` 非空）排在核心之后，再按记录时刻、库给的顺序。补齐、打卡、升版重算都在库的一步里取此刻最新的一份改（`DailyReportLog.update`），此刻最新的已是新核心就改它、升版重算见到已是当前版本就不写；结算的粘性也在写的同一步里对照此刻的报告与记号。锚点 = 记号的 `reportGeneratedAt` 指向的那份（找不到时按记号的档画；`ReportStickiness.resolve(new:previous:shown:)`，计划签名里的 `shownAt` 换成记号本身）；「升版」对照锚点那份的版本（没上过屏时对照最后一份），所以升版后同版本再结算仍标 `engineUpgraded` | 按记录时刻排时，晚落的旧补齐会盖掉新核心；在库外「读 → 决定」再写，并发的结算会被覆盖 |
| R-P7-E20 | 升版重算不在每次启动整表读（审查第 7 条） | App Group 记「查过历史的版本」（ModelEngine / AgeEngine / Insights 三个版本，`AppCoreConstants.Reports.historyCheckedDefaultsKey`），与当前相同就不查；查完（含重建不了而跳过的周期）就记。导入备份时清掉（备份可能带进旧版本的报告），删除全部数据时随整个域清掉 | 只有进程内的「查过了」时，每次冷启动的第一次结算都要读全部报告 |
| R-P7-E21 | `DailyReport.bodyAge` 从哪来（T7 合入之后，控制方要求补上） | 补齐这一步填（`InsightsService`，与动作行、数据说明同一步；报告核心不带它）：这个周期结算行上的周估计——显示整数 Δ 按 `BodyAgePresentation.classify` 分类，Δ 区间 = 结算行的 [下沿, 上沿]，周序号照抄；校准中、没有显示整数 → nil。`AppPreferences.bodyAgeOptOut` 为真 → 补齐写 nil（已补上的下一次补齐清掉），读口（`report(for:)`、`reports(days:)`）立刻不给；事件原样留着，关了再开历史都在。`lowConfidenceItems` 为空：周估计的指标（VO2 max、睡眠 RHR、步速、SRI、血压）目前没有一项带低置信标记，活动当量（轮椅、锻炼占比 > 50%）的低置信只进每日微生命的步数项（`ActivityEquivalents.lowConfidence`），不进身体年龄——契约注释里的 `activityEquivalentsForWheelchair` 等某个周估计的指标真的读活动当量时再填 | 关闭是呈现层的选择，报告核心（结算里建、按库重建逐位相同）不该随偏好变；把不属于身体年龄的低置信挂上去会误导 |
| R-P7-E22 | 周报与导出里的幅度怎么说（车道 E，T24 实现时补） | 只说走高 / 走低，不说变好变差（与推送里 HRV 的「走低 / 走高」同一处理）；夜间 HRV 的 ln 差换成百分比 100·\|e^Δ − 1\|，导出的区间两端各自换（单调，区间照样是区间）；行为层的作息波动（睡眠中点周内 SD，秒）记在规律性下、单位小时、句子说分钟；手表的最大摄氧量只说方向、不写幅度（样式契约 `directionOnly`，Lambe 2025）；句子里的数只经占位符，按单位取位数、与区域设置无关（`ReportNumber`） | 「约低 8%」比「低 0.08 ln」读得懂；对数刻度上的差就是比值。零成本 |
| R-P7-E23 | 「至多五句」与「每个因子一句」「另可加一条」 | 第二、四两个话题可能各有两句：先放必有的——第一句（总有）、推送那条（没有推送时第二个话题的第一条）、规律性、第一个实验因子、建议，这五样至多五句——再按话题顺序补可选的（第二个话题的另一条、其余实验因子），满五句为止。推送那条永远是全文第二句。「持续多久」= 往回逐周（每个周日）重算同一个 T23 摘要、同方向连着几周，至多 8 周（长期层与行为层的累计窗） | 计划的「≤ 5」与「每个因子」「另加一条」同时成立的唯一确定写法；不变式由性质测试钉住。翻转：一个优先级表 |
| R-P7-E24 | 周报何时、按什么组装 | 周任务 `WeeklyDigestJob`（每周，注册在实验周分析之后）在下一周第一次结算成功后组装**上一周**：周日 20:00 的推送此刻已确认送达（中枢先跑通知、后跑周任务），周报与推送同一个周序号。推送那条 = 这一周 `notificationSent` 的 (层, 指标, 方向)，幅度取候选窗里同一身份的发现；其余发现走 `WeeklyDigestPolicy.rankedEligible`（从 `select` 抽出的同一过滤与全序，选题逐位不变），条件按组装时读；推送带的 W 认不得措辞序号时记 −1，句子说「在周日的通知里」。`weeklyDigest` 事件与这一周最后一条逐字节相同就不落（幂等），读口取同一周最后一条。数据产品的服务随档案重建，周任务只建一次，经 `InsightsServiceSlot` 取这一代的服务，没有就抛错、下次补跑。T17 的同比与新推断经同一个口子（`DigestFinding` / `TrendStatement.longTerm`）进来 | 计划「每周日与周报推送同一时刻组装」：app 不会恰在 20:00 运行，同一周序号、同一条推送是可验证的等价。零成本 |
| R-P7-E25 | 第一句与第三句没写死的边 | 第一句：四项都没有足够的数 → 「数据还不够」（记 HRV）；有数但都不过门槛 → 「变化不够判断」（记最接近门槛的一项，校准清单第 70 条的将来规则）。第三句：「平常」= 本周之前至多 8 个周值的中位，不到 4 个不比（省略，不说「差不多」）；本周算不出 SRI 时，这周有主睡眠或有 SRI 历史才说「戴得不够」，否则省略。第五句的「照这样保持」只在这周有数据时说。于是完全没有数据的新用户周报只有「数据还不够」一句 | 没看就说「差不多」「照旧」是没看就下结论（用户需求第二条）。零成本 |
| R-P7-E26 | 周报里报哪些实验因子 | 还在随机化的；以及本周分析刚定案的（`concludedAt` = 本周分析的截止，只报这一次）；一年期满回表的不报。四态取自评结局上的因子态（`noDifferenceOrHarm` 读作「可能反效果」），固定高 = 有帮助，固定低取分析态。读段数 = 主效应的 n；所需读段只对「还在观察」给：等价目标、功效 0.8（R-P7-B8 同一口径），σ 由本人估计反推，不多于已有读段时不给。实验关闭或没有周分析时整句省略 | 与方法页同一套说法；定案的结论在默认节奏里，不每周重复 |
| R-P7-E27 | 第五句从关联里挑哪条 | 只挑 clear（按定义已过实际意义门）；q 最小的一条，并列按行为、再按结局的声明顺序；suggestive 永不进建议 | 关联的效应按结局的展示单位存（HRV 为百分比），跨结局比幅度比没有共同尺度；q 是共同尺度。零成本 |
| R-P7-E28 | 导出的受众与内容 | 医生不含身体年龄；教练不含周期建模暂停的说明（「不含生殖区间」在现有结构里唯一能表达的一项；生殖区间本身推迟，R-P7-G1）；自己全部；关闭身体年龄时哪个受众都不含（R-P7-A11）。「训练负荷」只取测到的步数、活动当量与手表的心肺量（WHOOP 的 Strain / Recovery 分不出现在任何数据产品里，R-P7-29）。月摘要取全部测到的值（离群只标不删，照样进中位），只去掉 VO2 的高温剔除样本；入睡按环形取四分位。片段只列发生过的类；高原按 T15 的 `ALTITUDE` rawValue 取，合入后自动出现。趋势 = 窗内每个指标最新的一条长期层发现 | 计划的受众表逐条落在现有字段上。零成本 |
| R-P7-E29 | 导出文件怎么加密、怎么防误导入 | 只经加密备份同一个函数 `VitalsExport.encrypt`（AES-GCM + PBKDF2，同一种文件格式）：导出结构 + CSV（`WellnessExportFile`）包进只有一条事件的 `ExportEnvelope`，`engineVersion` 写标记 `wellness-export-v1`；`BackupImport.run` 见到标记直接拒绝（`NotABackup`），不写库、不清记号、不重放。只在用户主动导出时调用（没有周任务、后台或结算路径调它）；明文的导出结构只在内存里 | owner 的隐私承诺；不改 Storage。翻转：换一种文件格式 |
| R-P7-E30 | CSV 的数怎么写 | 每日一行、每指标一列（按 `MetricID` 顺序，只含这份导出的指标）、日期 `YYYY-MM-DD`、缺值空格子、LF 行尾；值四舍五入到 4 位小数再去掉末尾的 0（HRV 在序列里经 ln 往返，50 ms 会成 49.99999999999999） | 与区域设置无关、逐字节确定。零成本 |
| R-P7-E31 | 免责句放哪 | `Insights` 不能依赖 AppCore，导出的免责句在 `ReportCopy.exportDisclaimer` 另写一份，与方法页的逐字相同（AppCore 测试对拍）；目录测试只对这一条豁免 wellness 表，并钉住它是全部数据产品文案里唯一含「医疗 / medical」的一句 | 规格 10.6「免责句是 wellness 表唯一例外」。零成本 |
| R-P7-E32 | 行为关联里计划没给的几个数与口径（车道 E 的 T25） | 「步数多」的个人中位至少 14 个值（与序列滚动带同一个 14，半个 28 日窗）；「训练特别重」的第 90 百分位至少 30 个值（尾部至少 3 个才站得住）；锻炼只读库里的 WHOOP 锻炼（全天佩戴、自动识别；Apple 锻炼经 HealthKit 现查、不落库，一周一次回看 180 天不值得）；「训练特别重」这一行为的回归改调**前一天**的负荷（它本身就是这一天的负荷过线，调这一天的会把效应调掉）；窗里全是休息日或全是工作日时不放休息日列、负荷全相同时不放负荷列，自由度照 n − q | Mac 快照 `mac/wt/p7-digest` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-E33 | 次晨感觉结局的单位（T25） | `MetricUnit.checkInPoints`（1–5 分）追加在枚举末尾，已有的 rawValue 不变（`ContractCodableTests` 钉住前 13 个） | Mac 快照 `mac/wt/p7-digest` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-E34 | AA 表不达标时的 q（T25，计划的预注册唯一备选） | 计划的 q = 0.10 在 AA 表上掷币报出 10.5%（调参）/ 10.6%（留出）的运行，不达 ≤ 10%；按预注册的唯一备选改 0.05 再评：掷币 6.1% / 6.1%、饮酒检出 64% / 64%、中位偏差 −12% / −8%，全部达标 → **生产采纳 0.05**（`InsightsConstants.Associations.reportQ = clearQ`），报出的都是 clear，suggestive 在生产里不再出现（契约照留）。数字是 Mac 会话在 T11 之前的树上跑的（Mac 分支上的第 20 节，未随快照推上来）；合入后在当前引擎上重跑写第 28 节，以重跑为准 | Mac 快照 `mac/wt/p7-digest` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-E40 | 前一天负荷的「个人范围」（计划写「前一白天负荷 vs P90」；T20，2026-09-26 云端） | 近 28 行（不含前一行）strain 有值 ≥ 14 个 → 中位 m、第 90 百分位 P90（第 7 型），范围 [2m − P90, P90]：偏离 ≥ 1 ⇔ 负荷 ≥ 个人 P90，与其余信号同一「(值 − 中心) / 半宽」口径；P90 = m 时半宽为 0、不参与。Apple 夜没有 strain（T33b 之前）不给 |
| R-P7-E41 | 档位变化给多久（T20） | 今天的显示档连同之前同档的可评估日一起计持续日数；再往前那一档不同 → `TierChange(from: 那一档, to: 今天, evaluableDaysHeld: n)`；之前全同档或没有之前 → nil。显示几天由 UI 定 |
| R-P7-E42 | 记下的与标签放哪、Steady 的「值得注意」（T20） | 记下的 / 标签都往休息推，只在 Care、Recover 出现：按 `ContributorSignal` 声明顺序取第一条，占测到的之后的空位（测到的满三条就不出现）。Steady：不作解释，|偏离| 最大且 ≥ 1.5 的那一条测到信号（两个方向都算）给「值得注意」，`driver` 仍为 `.noClearDriver` |
| R-P7-E43 | 7 日 HRV 的单位（T20） | 在 ln 空间排序与算带位置（与引擎 SWC 带同一口径），给人看的值与范围换成毫秒（exp），`Contributor.unit = .milliseconds` |
| R-P7-E44 | 解释在哪一步给（T20 AppCore 接线，2026-09-26 云端） | **结算后的补齐**给，不在结算的报告核心里：核心照 T19（`ReportInputs.readiness` 为 nil），`InsightsService` 补齐时按此刻最新那一份的显示档排（`ReportStickiness` 粘住的档也照它排，方向与画面一致）；打卡（感觉 1、2）经 `FeelCheckInService` → `InsightsService.refreshExplanation` 即时换上；升版重算历史按日升序重给，之前的显示档随刚写下的更新，最后今天那份也重给。测到的用与图表同一份夜序列（`seriesInputs`）；journal 的饮酒 / 晚间咖啡因取**前一行**的周期的答案（WHOOP 的周期从入睡起，答案挂在喝的那一天的周期上；与实验的调节项同一对齐，`journalAnswers`；前一行是占位行没有答案）。读库失败解释原样不动 |
| R-P7-E45 | 「有点不对劲」的执行口径与 Y 表选格（T21，2026-09-26 云端，先于任何 Y 表回放） | 见计划 Task 21「执行口径」一条：likely = 未撤销的红事件期；超出与 possible 的定义、θ × 连续规则六格、早期命中为目标、空跑 possible ≤ 12（留出 13）/ 激活人年与 likely 一致 100% 为约束，并列取更严；不采纳时 possible 恒不出、只给 likely；日常原因的来源与 journal 对齐；`JournalQuestion` 挪进 VitalsCore |
| R-P7-E46 | 「有点不对劲」第二次口径（T21，2026-09-26 云端，先于任何这张网格的回放） | 见计划 Task 21「第二次口径」：门扣住只算起始夜或不算，θ 加到 3.0，二十格；目标、约束同第一次，并列取更严；留出与 `fresh` 两组确认；possible 只影响画面，按 R-P7-I22 ⑤ 放宽 |
| R-P7-H10 | 白天零步心率进门的执行口径（T13，2026-10-02 云端，先于任何 T13 回放） | 见计划 Task 13「执行口径」：一个候选（生产的门 + 白天 z ≥ 2，查行 t、t − 1），X2 表按有没有白天值分组；调参与留出都要检出 +2 个百分点、红色 ≤ 3.00 / 3.15、推送 ≤ 6.0、没有白天值的用户逐日相同；行摘要只在有值时追加，不升域 |
| R-P7-H11 | 心肺通道 AD 表的执行口径（T18，2026-10-02 云端，先于任何 T18 回放） | 见计划 Task 18「执行口径」：`--cardio` 在生产引擎上跑空跑与 VO2 大幅度下降；一个通道在调参与留出两组种子上都满足本通道空跑发现 ≤ 0.2、长期层合计 ≤ 2、推送 ≤ 6.0 才进周报（从 `longTermDigestExcludedKeys` 删掉），否则照算、照记、不进；不选参、没有平局；行摘要用标记字节、不升域 |
| R-P7-H1 | 持续带的「同一候选连续 n 日」遇到从带下一路走到带上怎么办（车道 D，T16 实现时补，先于任何 Z 表回放提交） | 候选**按方向累计**：当前在带下时，每个 7 日均值进到下沿内 m 个半宽的日子都是「回带内」的候选日，其中同时越过上沿外 m 个半宽的尾段另记 `pendingFartherDays`；尾段满 n 日直接换到带上，否则候选日满 n 日换到带内、尾段日数带进下一档当「带上」候选的连续日数（带上对称）。当前在带内时候选就是越过的那一侧。换档因此只落在「最近 n 个可评估日都达到了」的那一档。`SustainedBandState` 比计划的接口草图多一个字段 `pendingFartherDays`（状态是新的，没有兼容负担）。(0, 1) 与逐日带位置逐日相同（四条沿与 `SWCBand` 同一个浮点式子） | 字面读法（每天只认一个候选、换了候选就从 1 数起）在「带下 → 带内不足 n 日 → 带上」时持续带会从 Care 直接跳 Go，而逐日档是经过 Steady 的：滞回自己造出计划约束 (iii) 要挡的台阶。按方向累计仍是「越沿 m 个半宽、连续 n 日才换」，只是一天可以同时支持同一侧的两个候选。翻转：`SustainedBandState.stepFromOutside` 改回单一候选 |
| R-P7-H2 | 「可评估日」与重置 | 可评估 ⇔ SWC 层激活且当天有逐日带位置（带已建立、7 日均值可算），与 `SWCBand.bandPosition` 的前提逐条相同；TRAVEL 日若 7 日均值可算照样推进（窗里的非出行夜是合法证据），档位照旧缺。不可评估日不推进也不清零，输出 `sustainedBand = .unavailable`（档位缺、画面照旧朦胧）；2.13.0 起输出恒非 nil，nil 只表示旧输出（消费方退回 `band`）。硬件更换与冷启动重置把整个 `SWCState` 换成初值（持续带回带内、候选清空）；15 天的检测器重置不动它（R-14-1 同一理由）。动作 D 的「带下」来源仍读逐日 `band`（R-A5 不变） | 计划 T16 规则原文；持续带放在 `SWCState` 里，两种重置自然生效。零成本 |
| R-P7-H3 | Z 表的计数口径（先于回放写死） | 只数 SWC 带层激活的天；激活人年 = 这些天 ÷ 365.25。**翻档** = 档位与上一个**有档日**不同（跳过缺档日；四档都算，急性 Recover 的进出各变体相同）；**段** = 相同档位的最长连续（跳过缺档日，长度 = 有档日数，首尾截断的段照算）；**看到的 Care→Go** = 上一个有档日 Care、当天 Go（隔着缺档日也算：用户周一看到上坡、周三直接看到平地），约束 (iii) 用它，P 表的相邻口径另列；**爬坡期 Care 占比** = −0.12 × 8 周注入开始后第 0–55 夜的 SWC 激活日里 Care 的占比，成对空跑同窗同规则，按人合并（Σ Care ÷ Σ 激活日）；**进入延迟** = 爬坡窗里第一个 Care 夜 − 开始夜，窗内没进为 +∞，中位按 R type 7、邻点任一为 +∞ 即 +∞。「仍为 0」读作「≤ 现行」（现行为 0 时即 0）。实验室没有真值档位，不报一致率；(i) 是它的代用量。计划第 6.1 节 Z 表的「显示档规则（R-P7-6）改变的天数占比」归 T19（车道 E）加 | 计划只点了量的名；翻档跳过缺档日才是用户看到的「换档」。计数由 `AgeEngine.StatusTierStability` 给出，回放与 lr-inspect 共用。零成本 |
| R-P7-H4 | 平局与留出确认的细则 | 目标与最小值相差 < 0.05 / 激活人年视为并列（计划第 6.2 节第 5 条）；并列里取离 (0, 1) 的网格步数（m 每 0.1 一步、n 每 1 天一步）最少的，再取 n 小的、再取 m 小的——一个点在 m、n 上都不大于另一个时步数必然更少，即计划「取更小的 m、n」。留出种子上：选中的点对留出种子自己的现行满足 (i)–(iii)，且翻档 / 激活人年低于现行；不满足 → 不采纳、停下报告，不换网格重跑 | 计划没给 m、n 互有大小时的次序与留出的判据。零成本 |
| R-P7-H5 | C5 的两个变体与睡眠 RHR 的范围怎么算 | 范围（`RollingPersonalRange`，`EngineParameters.SleepRHRRange`）：最近 28 行 `rows[t−28..<t]`（不含当夜）里检测器可用、有效标签与 SWC 剔除标签不相交的睡眠 RHR，中位 ± max(0.5 × 样本 SD, 1 bpm)，≥ 14 个值才有。J1：近 7 天（当夜与前 6 行）≥ 3 个 TRAINING 夜、持续带在带上、当夜睡眠 RHR 低于范围 → 生产档 Go 改 Steady；J2：持续带在带内、当夜与前两行睡眠 RHR 都高于各自那一夜的范围 → 生产档 Steady 改 Care。底座 = 生产持续档（急性 Recover 不动）；没有范围的夜不触发。J2 的「可提请」按计划原文：缓慢 RHR 上升（+0.1 bpm/日 × 8 周）爬坡期 Care 占比 − 成对空跑 ≥ 5 个百分点，且空跑 Care 占比比底座增加 ≤ 2 个百分点，留出种子确认；满足也只在收口闸提请 | 1 bpm 下限：WHOOP 的睡眠 RHR 是整数，0.5 × SD 在作息极规律的人身上可不到 1 bpm（与 SWC 带宽下限 0.06 同理）。T20 的「睡眠 RHR vs 你的范围」共用同一函数与常量。翻转：常量 |
| R-P7-H6 | 版本号、回放节与接口落点 | `ModelEngine` 取 **2.13.0**（写本版时 main 在 2.12.0；车道 C 的 T11 若先合入则合入时顺延，R-P7-37）；`AgeEngine` 3.6.0。回放写**第 22 节**（第 20 节归车道 C、第 21 节预留给 T12；标记 `replay-results-p7-16` / `-p7-16-holdout`，前缀 `22.` / `22h.`；第 16、19 节冻结，`--preset full / holdout` 默认写第 22 节），表字母 **Z**（计划第 6.1 节）。`StatusItem.tier(output:isScored:)` 读 `sustainedBand ?? band`（结算、数据产品、实验室都走它），`StatusItem.rawTier(output:isScored:)` 读 `band`（`ReadinessSummary.rawTier`、lr-inspect 对照）；车道 E 的 T19 先合入（main `3825b19`），本任务 rebase 后把 `DailyReportBuilder.sustainedTier` 改调前者、`ReadinessSummary.rawTier` 取 `DailyReportBuilder.rawTier`（报告的持续档与结算的状态项同一个函数，画面 = 报告不变） | 控制者派工（节号）；R-P7-37 |
| R-P7-H7 | 预注册网格的结果：采纳哪一点（回放第 22 节） | **采纳 (m, n) = (0.1, 1)**，`ModelEngine` 2.13.0 / `AgeEngine` 3.6.0 生效。调参种子：12 个点里只有 (0, 1) 与 (0.1, 1) 过约束 (ii)（首次进入 Care 的延迟中位 ≤ 现行 10 + 3 夜；n ≥ 2 为 15–29 夜、m ≥ 0.2 为 13.5–17.5 夜），(i)、(iii) 全过；目标最小的可行点 (0.1, 1)：翻档 63.2 → 52.4 次每激活人年，Care 段中位 2 → 3 天，看到的 Care→Go 26 → 22，−0.12 爬坡 Care 差 5.1 → 5.5 个百分点，延迟中位 10 → 12 夜。留出种子：(i)–(iii) 对留出自己的现行照样满足、翻档 62.9 → 51.8，确认（留出自己的最优可行点是 (0, 2)，只作参考，不改选取）。滞后代价：逐个注入配对的延迟差中位 0、均值 +1.2…+2.0 夜；红、黄、推送、长期、行为层与第 19 节逐字节相同。C5：J2 的「可提请」两条都不满足（RHR 上升爬坡差 4.0 / 3.6 < 5；空跑 Care +3.7 / +3.5 > 2），不提请；J1 只报告 | 计划第 6.2 节：调参种子上选、留出种子上确认、不换网格。每月约 4.4 次翻档仍高于实机清单的 ≤ 4——更稳的点都要多付 3.5 夜以上的滞后，预注册的约束挡住了它们；实机第 30 项与校准清单第 61 条再看。翻转：`EngineParameters.SustainedBand` 两个常量 |
| R-P7-H8 | T15 的执行口径与 W2 表选格（车道 D，2026-09-26 云端，先于任何 T15 回放） | 见计划 Task 15「执行口径」一条：SpO₂ 降幅 = 滞后稳健基线中心 − 当夜，不可判的行跳过；起段要连续 K 个可判行合格（D、R 两个阈），续段只看降幅 ≥ 1.5、回落那一夜仍打；8 格 × 目标「高原段红色 / 100 段」按实时输出（补标续跑、已推的不撤回），约束空跑起段 ≤ 0.5 / 人年与第 6.2 节预算，并列取更严（D、K、R 依次）；CLOCK_SHIFT 与 FEELING_UNWELL 不选格，另跑 T15₀ 过预算；身体不适的标签行为用第 16.AA 表的实验室模型；第 31 节 | 计划 Task 15 只给了网格、目标、约束与「平局取更严」 |
| R-P7-H9 | T17 的执行口径与 AC 表（车道 D，2026-09-26 云端，先于任何 T17 回放） | 见计划 Task 17「执行口径」一条：候选 C0 现行 / C1 hacOLS / C2 ar1GLS 对四个长期键一起换；目标 = 五个慢变化注入同方向检出的不加权平均；约束按未取整点估计：空跑长期发现 ≤ C0、只有噪声下 ln rMSSD ≤ 0.05（C0 在 2.11.0 上是 0.10，超了就只作对照）、长期 ≤ 2、推送 ≤ 6.0；并列取改动更少（C0 < C1 < C2）；目标比 C0 低 5 个百分点以上不自动采纳（owner 裁）；留出照同样约束；同比在选中 C1 / C2 后另判（空跑 ≤ 0.3 / 激活人年才进周报）；第 32 节 | 计划 Task 17 的「检出均值」「长期层空跑」的口径没写 |
| R-P7-C1 | Qn 刻度与黄体期分层、皮温、辅助通道（车道 C，T10 实现时补） | 位置照旧（分层窗或标准窗的中位）；分母一律取 t−67…t−7 干净窗的 Qn（两个相位都在里面，比同相位窗宽，偏保守），T12 的相位偏移再议；皮温的 Qn 取各夜逐值去趋势后的值；辅助通道（SpO₂、REM）同一窗、同一刻度来源、不设下限；某通道干净值 < 30 或 Qn 为 0 → 该通道退回 15 夜 MAD，通道在不在字典里的规则不变 | 计划只写了「位置不变、刻度改 Qn」；分层窗只有 ≥ 10 个同相位夜，拿它估 Qn 比 MAD 还吵。翻转：`RobustBaseline.CleanWindow` 一处 |
| R-P7-C2 | Qn 的常数取哪一版 | 经典版：c = 2.2219、d_n 用 Croux & Rousseeuw 1992 的表与近似式（robustbase ≤ 0.92、原作者 Fortran 同值）；robustbase 0.93 起的 2.21914 与新修正式在 n ≥ 30 时相差 < 1%。参考值由独立的 Python 蛮力实现钉住（本机没有 R） | 计划 Task 10 规则原文。翻转：两个常量 |
| R-P7-C3 | 未确认 R1 补喂的边界 | 补 ⇔ 步前待定的正是昨夜、昨夜没被改标 EXOGENOUS / TRANSIENT_IMMUNE、今夜检测器可用且有 RHR z；今夜缺失或被剔除 → 丢弃（不跨缺失补）；今夜自己又判 R1 → 照样补昨夜（RHR 没回落，R1b 不成立），今夜的残差另存；补喂用昨夜自己的 R0 倍数判越阈、记 `alarmDay` = 昨夜，不另记一天（本段天数由今夜的步照常记）、不判确认——今夜越阈即确认，与两夜按时喂入相同；检测器重置清掉待补残差 | 计划 R-P7-15 只给了两夜的递推。翻转：`EngineRunner.feedUnconfirmedR1IfDue` |
| R-P7-C4 | AE 表平局与无可行格 | 检出与可行格的最高值相差 < 0.5 个百分点为并列；并列时依次取改动更少（刻度、每个下限、φ、校准、R1 补喂、R1 判据、门各算一处）、RHR 与 RR 下限在候选表里的位次之和更小、检出更高、红色事件更低、网格序号更小；某阶段没有可行格 → 没有赢家、网格停在该阶段、不采纳（不许换网格重跑） | 计划只写了「取改动更少的 / 离生产值更近的网格点」，补成全序免得靠字典顺序。翻转：`AcuteVariantSelection` |
| R-P7-C5 | 预算按什么数比 | 按未取整的点估计比（红色 ≤ 3.0、推送 ≤ 6.0；T11 另加留出红色 ≤ 3.15、长期 ≤ 2），表里显示两位小数；不按显示值比（3.004 显示为 3.00 也算超） | 硬预算宁严勿松。零成本 |
| R-P7-C6 | 「急性激活」怎么进入增量 = 全量 | 黄夜与红夜的行下标记进快照 `acuteActivity`（全部历史，只在 Qn 刻度时写；校准要重算早年的 z），「撤销」读的时候按当时的改标判（红夜被改标 TRANSIENT_IMMUNE）；校准残差备忘的作废范围随之从 49 夜加到 73 夜（干净窗 67 + 红事件期 6） | 黄与红是引擎输出、不在行里；只追加当天，已算过的夜不受影响（窗止于 t−7）。常驻测试：逐日推进、每天编解码快照 = 全量 |
| R-P7-C7 | 门变体「皮温夜要 RR z ≥ 1」的窗 | 门开 ⇔ 当夜或前 2 夜有呼吸率 z ≥ 2，或有非热夜皮温 z ≥ 2 且同一窗里有一夜呼吸率 z ≥ 1（不要求同一夜）；记忆分通道存进快照 `gateMemory`（只在变体开启时写） | 计划原文「当夜或前 2 夜 RR z ≥ 1」；与实验室反事实 `CUSUMVariant.skinRequiresRespiratory`（要同一夜）口径不同，AE 表以引擎为准 |
| R-P7-C8 | 经验方差与块自助法的输入 | 经验方差 σ = 校准残差（裁到 ±3，与 φ 同一份）的 Qn，< 30 个或无定义取 1；块自助法的池 = 确认层照常喂的夜（剔除 EXOGENOUS / TRANSIENT_IMMUNE，含 R0 夜并除以 1.5），按天序、裁到 ±3、循环接续，≥ 60 个才用；结果里记 σ 或重采个数（可选字段，单位方差时不写键）；块自助的 φ 只作记录 | 计划 R-P7-14 的可执行形式。翻转：`EngineRunner.calibrateIfDue` |
| R-P7-C9 | 「入围者跑全场景」与留出种子上的 AE 表 | 阶段 1、2 的推送按计划用「本格红色事件 + 现行周报误报」近似选，表里并列本格自己空跑的精确推送；阶段 3 按本格自己的空跑；全部场景由 T11 以生产引擎在 full 与 holdout 上重跑（第 18 节）。留出种子上把调参种子上跑过的每一格原样重跑，只报告、不参与选择 | 各格的空跑本来就是引擎整段重跑，精确推送白来；留出种子的整表让「交互作用只带赢家」的风险看得见 |
| R-P7-C10 | lr-inspect 与回放报告的节号 | lr-inspect 新节叫「9. 急性刻度诊断」（第 8 节归 T6 SRI）；回放报告 T10 的 AE 表与 T11 的采纳判定合为第 20 节（第 17 节归车道 G 的 T5、第 18 节归车道 A 的 T6、第 19 节归车道 D 的 T14；标记 `replay-results-p7-10`）；A3 未采纳，没有生产引擎重跑的节 | 各车道并行追加节，节号靠标记定位 |
| R-P7-C11 | T11：A3 采不采纳（车道 C，2026-09-25） | **不采纳**。预注册三阶段选出 3-03（MAD15 + RR 下限 0.3 + 男皮温 0.2 + ln rMSSD 0.05 + z 基 R1 判据）：调参种子红色 3.00 → 2.40、检出 379 → 388 / 574、推送 5.44 → 4.90；留出种子红色 3.19 → 2.62（≤ 3.15），但检出 393 → **386** / 579——owner 给本车道的门槛「两组种子上检出都 ≥ 现行」不过（计划第 6.2 节的「留出 ≥ 现行 − 2 个百分点」本会过）。`AcuteTuning.production` 维持现行，`ModelEngine` 不升版（原定 2.13.0，排在 T14 的 2.12.0 之后），T11 只合入第 20 节与审查材料；没有别的格在两组种子上都过，不事后挑。给风险名单审查的选项见 `docs/replay-results.md` 20.2 第 6 条：维持 / 只采纳下限 / 按计划原容差采纳 3-03 / 重新预注册（放开 h 的倍数） | owner 的采纳规则不可协商；A3 的其余部件是否单独进由审查裁定（计划 Task 11） |
| R-P7-C12 | T11 第四轮（控制者 2026-09-25：看过留出后不放宽规则，改跑一轮新的预注册，用没跑过的种子确认） | 规则原文（逐字）：**Round 4 — selection on tuning seeds only.** Base cells: 3-03 (z-R1), 3-06 (R1 feed + skin gate), 3-08 (R1 feed + z + skin gate), each crossed with the red-threshold multiplier ("h multiplier" / whichever threshold knob §19.2(d) meant) at {1.00, 1.05, 1.10, 1.15, 1.20, 1.25}. That makes 18 cells. Feasible means all of: red ≤ 3.0, pushes ≤ 6, long-term ≤ 2, no numerically broken users. Among feasible cells, pick max detection. Break ties by lower red, then lower cell id. If the knob doesn't exist as a single multiplier, use the closest single scalar on the red/CUSUM threshold. Document it; don't add more knobs.  **Fresh confirmation set.** Choose 3 new seeds that have never been run in any preset (e.g. 20261001–20261003, as long as they aren't already used anywhere; check the preset definitions). Run V₀ on the same fresh seeds for the paired comparison.  **Decision rule.** (i) Adopt the round-4 winner if, on BOTH the existing holdout and the fresh set: red ≤ 3.15, detection ≥ V₀ on those seeds, pushes ≤ 6, long-term ≤ 2, and no broken users. (ii) Otherwise, adopt 3-03 at multiplier 1.00 if, on the fresh set alone: red ≤ 3.15, detection ≥ V₀, pushes ≤ 6, long-term ≤ 2, and no broken users. The rationale for this fallback: 3-03 would then pass strictly on 2 of 3 seed sets, and its pooled detection is ≥ V₀. (iii) Otherwise keep production. T10 still merges as infrastructure. No other choices. Report every number either way. 落地口径见 `docs/replay-results.md` 20.3：旋钮 = 新增唯一标量 `AcuteTuning.thresholdScale`（校准后的 h × m，m = 1 逐位不变）；编号 4-01…4-18（3-03、3-06、3-08 各 × m 升序）；新种子 20261001–20261003（核过从没用过），V₀ 同批成对。本条在任何第四轮回放之前提交 | 控制者裁定；预注册先于结果（提交哈希早于结果） |
| R-P7-C13 | T11 第四轮的结果与采纳（车道 C，2026-09-25） | 按 R-P7-C12 跑完（回放第 20.4 节）：调参种子上的赢家 4-15（3-08 × h 1.10：检出 392 / 574、红 2.96）在新种子上过、在留出种子上红 3.33 > 3.15 → (i) 不成立；4-01（3-03、h × 1.00）在新种子上红 2.25、检出 379 ≥ V₀ 378、推送 4.58、长期 0.41、失效 0 → **(ii) 成立，采纳 4-01**：`AcuteTuning.production` = MAD15 + RR 下限 0.3 + 男皮温 0.2 + ln rMSSD 0.05 + z 基 R1 判据（−1.5），其余现行；`ModelEngine` 2.14.0（2.12.0 归 T14、2.13.0 归 T16，控制者按合入顺序顺延）；生产引擎 full + holdout 重跑见第 20.5 节（第 21 节预留给 T12） | 预注册的判定，没有别的选择 |
| R-P7-C14 | 采纳后数据产品的「个人典型范围」与引擎 z 同刻度（车道 C，T11 rebase 到车道 E 之上时补） | `Insights.BandCalculator.laggedTypicalRange` 的半宽下限改取 `AcuteTuning.production.denominatorFloor(for:options:)`：女性皮温 0.3 °C（照旧），另加 2.14.0 的呼吸率 0.3 rpm、男性皮温 0.2 °C（睡眠 RHR 不设）——否则图上的带与引擎的 z 不在同一刻度，车道 E 的不变式测试「（值 − 带中心）换算成 z = 引擎的基线 z」在 A3 之后 73 处不等。只改带的半宽下限，中位、趋势与哪天有带都不变 | 「画面与详情永不矛盾」（R-P7-3）同一精神；零成本 |
| R-P7-M1 | 相位只看过去还是事后改写（车道 C，T12 实现时，先于任何 T12 回放） | **as-of**：第 n 夜的相位只看不晚于 n 的经期起点与覆盖 n 的生殖区间；周期长取起点 s₀…s_k（s_k = 最近一次开始）之间的已登记周期。事后知道的「下次实际开始」不改写已经过去的夜的相位（R-P7-17 本来就是「预测下次」），只用在相位偏移的估计里（R-P7-M5）。于是晚登记只动登记的那次开始及以后的夜，最早受影响夜就是它（R-P7-21 的续跑有检查点可用）；实时打的 LUTEAL 与事后全量重放的一致 | 用事后的下次开始改写过去 13 夜会让每个周期都往回改两周、天天续跑、已上屏的判定反复修订（T19）；计划 R-P7-17 写的是预测。翻转：`CycleModel.resolve` 一处 |
| R-P7-M2 | 周期长与黄体窗的整数化（同上） | 「已登记周期」= 相邻起点间隔落在 20–45 天（`UserProfileBuilder.menstrualCycleLengthRange` 同一区间；越界多半是漏登一次或误登，不进中位与 CV）；个人周期长 = 最近 6 个已登记周期的中位（≥ 3 个）；预测下次 P = 最近一次开始 + round(L) 天；黄体 = 第 P−13…P+6 夜（超期第 1–7 天含预测日当夜），之后未知；最近一次开始 > 60 天未知。回归 Fourier 的相位角 φ = 2π · min(d, P − 1) / P（d = 距最近一次开始的夜数；超期的夜停在最后一个黄体夜的角度）。天数按两个当地日零点之差四舍五入 | 计划只给了 13 / 7 / 60 与「≥ 3 个已登记周期的中位」。6 个 ≈ 半年，跟得上漂移又比 3 个稳。常量在 `EngineParameters.Menstrual`，进校准清单第 56 条 |
| R-P7-M3 | Q2 未获批时的门控与以后接 HealthKit（owner 未批准读取生殖三类，R-P7-G1） | 引擎输入分「没读到」与「读到了（可空）」：`ReproductiveStatusCoverage.unavailable / .available([ReproductiveStatusInterval])`。**现在生产恒为 `.unavailable`**：宫内节育器规则对所有人——已登记周期 < 3 个 → 相位未知（`fewLoggedCycles`），CV ≥ 20% → 未知（`irregularCycles`）；孕期不特殊处理（Q2「不同意」分支原文）。`.available` 按 R-P7-18 全表（激素避孕五类与未写方式 → `suppressed(.hormonalContraception)`，宫内节育器不规律 → `suppressed(.irregularIntrauterine)`，妊娠 / 哺乳与其后 84 天 → `suppressed`，妊娠三种门控期内睡眠 RHR 与 ln rMSSD 的长期层不评估）。值类型 `ReproductiveStatusInterval` 放 VitalsCore（原 T4 的签名）。**以后接来源 = 一个文件**：组合根 `App/ReproductiveStatusWiring.swift` 的 `reproductiveStatus(health:)` 现在返回「没读到」，批准后改成读 `HealthKitSource.reproductiveStatus(from:to:)` 并返回 `.available`（查询层、授权页读项与用途说明是 R-P7-G1 自己那次独立改动）；引擎、续跑与实验室不用动。身体年龄 RHR 项标灰（`AgeInputsBuilder`，车道 A 的文件）不在本任务：`CycleModel.isPregnancyRelatedGate(at:)` 是给它的读口，随上面那次改动一起接 | owner 指示（Q2 未答）。不读就分不出激素避孕，撤退性出血周期规律（CV ≈ 0）照样建周期——见 R-P7-M9 |
| R-P7-M4 | 锚点的回看窗 | **锚定相位规则下不设相对今天的回看**：锚点读全部历史的经期起点（计划写 180 → 400 天）；旧相位规则（T12 未采纳时的生产）保留 180 天——旧锚点取模、没有「过期」，读全部历史会让很久以前的一次起点一直外推（组合根按 `MenstrualTuning.production` 分）。相对今天的窗会让最早的起点逐月滑出，旧夜的相位随日期变，锚点续跑每月一次退回全量、且全量与之前的增量不同。锚定规则下档案周期长用同一组起点（`UserProfileBuilder.menstrualCycleLengthDays(periodStarts:)`：≥ 3 个已登记周期取中位，有起点但不足 3 个取 28，没有起点为 nil——统一到锚点的起点口径，不再用 HealthKit 的「周期开始」元数据样本） | 增量 = 全量是全局约束；经期样本一年约 60 条，读全部历史的代价可以忽略 |
| R-P7-M5 | 相位偏移怎么估、怎么扣（R-P7-19 的可执行形式） | 估：只用下次开始不晚于第 t − 7 夜的已完成周期（长度 20–45、起点不在门控里），取最近 6 个；每个周期按事后边界分段（下次开始前 13 夜为黄体、其余为卵泡），每段取合格夜（检测器可用、**行自带**标签与基线剔除集不相交——不看急性层的事后改标，偏移只由行与模型决定、校准重算不用随改标作废）该通道值的中位，两段各 ≥ 3 夜才有这个周期的差；个人 = 各周期差的中位，(n·个人 + 2·先验)/(n + 2)；皮温用原值。扣：窗里打了 LUTEAL 的夜与 LUTEAL 当夜先减偏移（皮温在去趋势前减，60 日趋势不扣）；当夜是黄体夜时报告的中位 = 扣后的中位 + 偏移，所以 R2 / R1b 的「+4 / +2 bpm」拿原始 RHR 比与扣后比较等价；校准残差按各夜自己那天的偏移重算 | 计划只给了「已完成周期、黄体中位 − 卵泡中位、n₀ = 2、位置与刻度都在扣后的值上算」 |
| R-P7-M6 | 锚点续跑的「最早受影响夜」（R-P7-21 的可执行形式；T15 复用） | 最早受影响夜 = 新旧模型最早不同的**输入日**所在的第一行：只在一边出现的最早起点、或只在一边出现的最早区间的开始（改了结束日也从开始算，偏早是安全方向）；档案周期长或「读没读到区间」不同 → 第 0 行（`CycleModel.earliestDifference` → `EngineService.earliestAffectedDay`）。as-of 保证更早的夜两边输入逐位相同（相位看不晚于当夜的起点，偏移看不晚于 t − 7 的起点）。与观测变化的最早行取小，挑 ≤ 它 − 1 的检查点；检查点的核对由「锚点相等」改为「检查点的模型与新模型在它处理过的夜上没有不同的输入」；理由 `menstrualAnchorChanged`，为续跑算过的每一天重写 engineRun。当天登记的开始只影响目标这一夜 → 照常增量推进。保留集不变（晚 1–3 天登记落在密集段）。**只在锚定相位规则下续跑**：旧规则（T12 未采纳时的生产）保持 2.12.0 的行为（锚点变化写进快照、只推进新行，检查点要求锚点相等）——旧锚点相对今天回看 180 天，起点逐月滑出，续跑会每月退回一次全量、且旧锚点取模外推，续跑它没有意义；这样不采纳时生产与 main 逐位相同。通用：任何会改动已处理夜的输入都算出一个最早行、并进 `changeRow` 取小、按「输入是否一致」核对检查点——T15 的用户标签照这个接 | 计划只写「两者相位不同的第一夜」。逐夜比相位会漏掉「相位相同而已完成周期不同」的边角（门控夜、规律性不足的夜），按输入日比更简单且不会晚。变异验证 2（最早受影响夜晚一夜）在卵泡期补登的续跑 = 全量测试上红 |
| R-P7-M7 | 可换部件放哪 | `MenstrualTuning`（相位规则 × `MenstrualHandling`）独立成一个值，`EngineRunner` / `EngineRunnerDriver` 的 `menstrual:` 缺省 `.production`；不并进 `AcuteTuning`（T10 / T11 与本任务两条车道并行，并进去两边会改同一个类型；合入后语义相同，将来要并随手一处）。旧相位规则（`MenstrualAnchor`、旋转 Fourier `StateBlock.fourier`、分层 + R0）保留为可执行的对照（V0）与旧快照解码；新 Fourier 是新 case `StateBlock.anchoredFourier`，形式随相位规则走（`MenstrualTuning.fourierForm`）；快照新增可选键 `cycleModel`（旧规则下不写，2.12.0 的快照 JSON 不变） | 与 R-P7-C 系列 `AcuteTuning.legacy` 同一做法 |
| R-P7-M8 | V 表预注册选择的执行口径（先于任何 T12 回放提交） | 候选 M1–M4 = 新相位 × 四种处理、生殖区间没读到（会进生产的样子）；对照 V0 = 2.12.0 的月经处理（旧相位、旋转 Fourier、分层 + R0、锚点变化不续跑）。约束按未取整的点估计比（R-P7-C5）；「全人群红色 ≤ 3.00」按 owner 给本任务的预算读作 ≤ max(3.00, 同一组种子上的现行)；「全人群检出 ≥ T11 之后的值」= ≥ 同一组种子上 V0 的点估计；「有记录女性红色 ≤ 男性」同一格内比；平局 = 目标差 < 0.5 个百分点，依次取改动更少（扣偏移、LUTEAL 移出 R0 各算一处，`stratifiedR0` 为 0）、全人群红色更低、网格序更小。采纳 = 调参种子上预注册选中，且两组种子各自：红色 ≤ max(3.00 / 3.15, 现行)、检出 ≥ 现行 − 1 个百分点、推送 ≤ 6.0、长期 ≤ 2、DLM 失效 0。实验室照 `EngineService` 续跑：锚定规则下模型一变就从最早受影响夜之前重算（实时推送已发生，轨迹记实时输出，之后的状态用重算的）。男性、不记经期的女性在各格下引擎逐位相同（没有锚点、没有 Fourier 块、没有 LUTEAL），差别只来自记经期的人 | 计划 Task 12 只给了目标、约束与「平局取 stratifiedR0」 |
| R-P7-M9 | 「激素避孕组 LUTEAL 精确率 ≥ 0.9」在 Q2 未获批时（先于任何 T12 回放提交） | 这条约束预设读得到避孕（R-P7-18 的门控）；按 R-P7-G1 生产读不到，撤退性出血的间隔恒 28 天（CV 0），宫内节育器规则对所有人照样建周期，**任何候选都不可能满足它**。实现者不能自行删改预注册约束（第 6.2 节第 1 条），所以**照原文判**：它不成立就没有可行格、T12 不采纳，停在风险名单审查。审查材料另报两样，都**不是**选择：去掉这一条会选哪一格及其两组种子上的预算；Q1–Q4（同 M1–M4，但按实验室真值读到避孕，「owner 批准且用户都记了避孕方式」的上限） | 预注册原文不可协商；把约束写进网格前就知道它在当前前提下必然失败，所以在看结果之前留痕 |
| R-P7-M10 | T12 采不采纳（车道 C 的 T12 分支，2026-09-25；V 表网格见回放第 21 节） | **不采纳**。预注册选择没有可行格：M1–M4 两条约束都不成立——全人群红色（调参种子 V0 3.000 → 3.144 / 3.194 / 3.306 / 3.263 > max(3.00, 现行)）与激素避孕组 LUTEAL 精确率（0%，3,978 夜；Q2 未获批时必然不成立，R-P7-M9）。去掉精确率一条也没有可行格（红色）；Q2 假设 Q1–Q4 精确率成立、红色同样超。`MenstrualTuning.production` 维持 `.legacy`，`ModelEngine` 不升版（仍 2.12.0），生产与 main 逐位相同；新周期模型、门控、回归 Fourier、锚点续跑、实验室网格与 lr-inspect 第 10 节作为基础设施合入，等风险名单审查。有记录女性的检出 57.7% → 62.8–69.3%（M4 最高）是 A4 的收益，代价是红色：新相位的 LUTEAL 召回 83% → 72%（规律性门控对所有人、as-of 预测在周期波动时放偏），黄体期红色 3.92 → 5.1–5.6；扣偏移再把卵泡期被黄体抬升掩住的感染与误报一起放出来。基线是 T11 合入之前的 main（2.12.0）：T11 合入后本分支 rebase、按同一网格重跑，结论以重跑为准 | 预注册原文；选项见回放第 21 节末 |
| R-P7-M11 | 「女·未记录·黄体期」这一格（全表最差，6.69 / 8.81） | T12 结构上动不了：相位要经期起点（R-P7-17），不记经期的女性没有锚点、没有 Fourier 块、没有 LUTEAL，各格下引擎对她们逐位相同（男性同样，`MenstrualTuningEngineTests` 钉住）。要动它只能不靠登记的相位：计划附录 B 推迟的「皮温升温再锚定排卵」（本任务不做，皮温同时受热夜与感染影响），或按性别的刻度 / 下限（车道 C 的 T11 部件）。记进风险名单审查 | V 表各格逐位相同即证据 |
| R-P7-M12 | T12 在 2.15.0 上重跑后采不采纳（R-P7-M10 要求的重跑，2026-09-26 云端，回放第 21 节 21.G） | **仍不采纳**：预注册选择没有可行格——红色约束已全过（T11 之后全人群红色 2.40 / 2.63），但激素避孕组 LUTEAL 精确率一条在读不到避孕时结构上必然不成立（0%），M3 / M4 另有「有记录女性红色 ≤ 男性」不成立。生产 `.legacy`、ModelEngine 不升版。审查材料：去掉精确率一条会选 M2，其采纳预算两组种子全过；Q1、Q2 两组种子约束全过。下一步：T34（读 HealthKit 生殖健康，R-P7-I4 已批准）合入后另写预注册，候选 Q1–Q4、约束与平局同 M8，在从没跑过的种子上选并确认（本次两组种子的 Q 数字已看过，不作选择） | 预注册原文；数字见回放第 21 节 |
| R-P7-M13 | T12 第二次预注册（2026-09-26 云端，先于任何这张网格的回放） | 见计划 Task 12「第二次预注册」：候选 Q1–Q4（读得到健康 app 记的避孕）；实验室的记录模型——记经期的激素避孕 / 宫内节育器使用者以概率 p 记了避孕方式，p = 0.5（选择用）与 1.0 两档都要过；目标 = 有记录女性检出；约束沿用 M8 并把避孕一条拆成「记了的：LUTEAL 精确率 ≥ 0.9」「没记的：LUTEAL 夜 ≤ V0」「合计红色 ≤ 男性」；平局同 M8；选择种子 20261004–06、确认种子 20261007–09（都没跑过）；采纳则 `MenstrualTuning.production` 改锚定 + 选中处理、ModelEngine +1、T34 读取生效；第 21.Q 节 | 第 21 节两组种子的 Q 数字已看过，不用来选 |
| R-P7-F1 | 慢性睡眠债的临界清醒时长（车道 F 的 T26，Mac 会话里定、2026-09-26 云端补记入表） | **16 h**（计划写 15.84 h）。Van Dongen 2003 的估计 15.84 h（标准误 0.73 h）与 16 h 差 0.22 个标准误、统计上分不开；16 h 正是 S 过程自己的稳态醒段——取 15.84 h 时 16 / 8 稳态每天记 0.16 h 债，与「稳态 8 h：D = 0、算例不变、3.5.0 在稳态睡眠下与 3.4.0 逐位相同」冲突。按本条与 F2 的口径，「两周每晚 6 小时」的 κ·D ≈ 0.064（计划原估 0.10）；κ 缺省仍 0.006，网格上限 0.012 给 0.127，交真实数据（校准清单第 73 条）。置信 中 | Mac 快照 `mac/wt/p7-forecast` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-F2 | 哪些清醒段记债（同上） | 近 14 天、按 7 天时间常数漏积；**最近一段清醒（昨夜入睡之前那一段）不算**——它的效果 S₀ 已经带着，再算就记两次，于是只晚睡一晚 D = 0、与 3.4.0 逐位相同，连续两晚以上才开始记；小睡切开清醒段（与 S 过程一致）；空档 > 36 h 是缺记录、不记债；`usesSteadyStateStart`（没有睡眠记录）时 D 取 0 | Mac 快照 `mac/wt/p7-forecast` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-F3 | 「最近一次运动」的类别怎么定（同上） | 当天的 Apple 与 WHOOP 锻炼按规格 4.2 合成一次训练（`WorkoutDeduplicator.merge`）；[开始, 结束 + 30 分钟] 盖住 `lastWorkoutEnd` 的训练就是它（活动识别记下的结束比真实结束晚：退出宽限 1–4 桶 + 整理活动）；其中有长（≥ 60 分钟）或高强度（zone 4–5 ≥ 10 分钟，区间先看 Apple、不可用时回退同一次训练的 WHOOP `zone_durations`，与动作 D 同一回退）→ `longOrHard`（E₀ 固定 +0.20）；否则 `general`（E₀_general，缺省 0、可校准），包括没有记录盖住（只被活动识别看到）。WHOOP 锻炼只定类别，不挪 `lastWorkoutEnd` | Mac 快照 `mac/wt/p7-forecast` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-F4 | 3.4.0 之前存的个人参数怎么解（同上） | 旧 JSON 的 `"e0"`（一切运动共用的 E₀）**不读**——它是在「一切运动后都加阻力」的旧模型下拟合的；三个新键（`e0LongOrHard`、`e0General`、`sleepDebtKappa`）缺席取规格初值，θ、A₁₂ 与 `lastRunAt` 照读。所以已校准过的个人参数只有运动项回到初值。编码只写新键 | Mac 快照 `mac/wt/p7-forecast` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-F5 | 打卡并入标签的去重（同上） | 同一当地日（打卡自己的时区）同一时段（< 12:00 早、< 18:00 午、其余晚，`FeelCheckInRules.slot`）只留记录时刻最晚的一条（再按参考时刻、评分），与 R-P7-40「后写覆盖前写」同一口径；结果与输入顺序无关 | Mac 快照 `mac/wt/p7-forecast` 的代码注释（Mac 会话里定、未进表），合入时照录 |
| R-P7-F6 | 记分卡的诚实口径（同上；用户需求 P2-11、校准清单第 73 条、实机第 32 项） | **样本外**：每条标签按它参考时刻当时生效的个人参数（校准运行记录）重算天气档，第一次运行之前用初值；窗内（近 26 周）按参考时刻排序后第一条只当「前一条」、不评分，三种规则（预报、恒报多云、照抄前一条的档）在同一批 n 条上算，都带 Wilson 95% 区间；< 20 条不出记分卡（一句「攒够 N 条后给预报打分」）。与基线的配对比较：预报命中数不多于基线 → `notBetter`（方法页如实写「预报目前不比简单规则好」）；多于且精确 McNemar（只看一中一不中的，二项 p = ½，双侧）p < 0.05 → `better` | Mac 快照 `mac/wt/p7-forecast` 的代码注释（Mac 会话里定、未进表），合入时照录 |

---

## 4. 接口契约（数据产品；各任务 Produces 的签名是唯一真相，这里是冻结前的草图，地基闸定稿）

共同规则：全部 `Sendable + Equatable`；持久化或进事件的加 `Codable`（合成编码、后加字段 `decodeIfPresent`）；**不存文字**——类型里只放枚举、数与键，句子由 `ReportRenderer` 按 `CopyLanguage` 从 `LocalizedCopy` 目录渲染（`LocalizedCopy` 本身不 `Codable`）；没有视图代码、不 import SwiftUI。数值单位一律按第 4.3 节样式契约。

### 4.1 基础类型（`Sources/Insights/`，T3）

```swift
public enum Insights {
    public static let version = "1.0.0"
}

/// 当地日（周期自己的时区；夜的日 = `FeatureRow.nightAnchorDate`，白天的日 = 起床所在日）。调用方算，包内不碰 Calendar.current。
public struct LocalDay: Sendable, Hashable, Comparable, Codable {
    public let year: Int, month: Int, day: Int
    public func adding(days: Int) -> LocalDay            // 纯公历算术
    public static func days(from: LocalDay, to: LocalDay) -> Int
}

public enum SourceDevice: String, Sendable, Codable, CaseIterable { case whoop, appleWatch, iPhone, userLogged, derived }

public enum ConfidenceLevel: Int, Sendable, Codable, Comparable, CaseIterable { case low = 0, medium = 1, high = 2 }

public enum SignalQuality: String, Sendable, Codable { case good, reduced, missing }   // reduced = SWS < 30 分或校准夜

/// 每夜覆盖（B1 的「数据质量」，T3 计算）。全部来自已有记录，不另测。
public struct NightCoverage: Sendable, Equatable, Codable {
    public let sleepDetected: Bool            // 配到主睡眠（`DayBoundary.mainSleep`）
    public let recoveryScored: Bool
    public let inBedHours: Double?            // 主睡眠 end − start
    public let asleepHours: Double?           // TST
    public let hrvQuality: SignalQuality
    public let channelsPresent: Set<NightChannel>   // restingHeartRate, hrv, respiratoryRate, skinTemperature, bloodOxygen
    public let watchWearHours: Double?        // 上一白天窗的心率 5 分钟桶 × 5 / 60
    public let watchWearAdequate: Bool        // 桶 ≥ 120（规格 4.4）
}
public enum NightChannel: String, Sendable, Codable, CaseIterable { case restingHeartRate, hrv, respiratoryRate, skinTemperature, bloodOxygen }

/// haze：数据不全时画面变朦胧而不是猜。原因一一对应规格 10.6 线稿态表（T3 钉映射）。
public enum HazeReason: String, Sendable, Codable, CaseIterable {
    case awaitingScore, unscorable, noSleepRecord, travelNotAssessed, weekWindowThin, bandNotEstablished,
         watchWearLow, appleDataUnavailable, bodyAgeCalibrating, stale
}
public enum Haze: Sendable, Equatable, Codable {
    case clear
    case partial([HazeReason])    // 小人线稿 / 体型锁，坡度照常
    case full([HazeReason])       // 坡面虚线、档位不评估
}
```

### 4.2 `DailyReport`（T3 定义，T19–T22 填充）

```swift
public struct DailyReport: Sendable, Equatable, Codable {
    public static let schema = 1
    public let schemaVersion: Int
    public let cycleID: CycleID
    public let day: LocalDay
    public let generatedAt: Date
    public let versions: EngineVersions                 // ModelEngine / AgeEngine / SceneEngine / ActionEngine / Insights
    public let settlementKind: SettlementKind           // final, provisional, corrected
    public let coverage: NightCoverage
    public let baseline: BaselineDepth
    public let confidence: ConfidenceLevel?             // haze 全时 nil
    public let haze: Haze
    public let readiness: ReadinessSummary?             // haze 全时 nil
    public let offSignal: OffSignalSummary
    public let bodyAge: BodyAgeSummary?                 // 关闭或校准中 nil
    public let action: ActionLineFact?                  // 今天的一行（语言中立，AppCore 映射自 ActionEngine）
    public let feel: FeelSummary?                       // 当天最近一次打卡与一致性
    public let dataNotes: [DataNote]                    // 跨源偏移、周期门控、VO2 剔除、设备更换……（只陈述，不判断）
    public let revision: ReportRevision?                // 修正或引擎升版后的重算：原显示档、新档、原因
}
public enum SettlementKind: String, Sendable, Codable { case final, provisional, corrected }
public struct EngineVersions: Sendable, Equatable, Codable { public let model, age, scene, action, insights: String }
public struct BaselineDepth: Sendable, Equatable, Codable {
    public let validHRVNights: Int          // 累计（封顶 999）
    public let isTentative: Bool            // < 21（R-P7-4）
    public let bandEstablished: Bool
}
public struct ReportRevision: Sendable, Equatable, Codable {
    public let shownTier: StatusTier?; public let recomputedTier: StatusTier?
    public let reason: RevisionReason       // whoopRescored, engineUpgraded, inputsLate, userTagged
    public let at: Date
}

// —— 准备度（B2；T16 引擎持续带 + T20 解释）——
public struct ReadinessSummary: Sendable, Equatable, Codable {
    public let displayTier: StatusTier      // 画面用的那一个（R-P7-6）
    public let sustainedTier: StatusTier    // 引擎持续带 + 急性（T16），未经显示规则
    public let rawTier: StatusTier          // 无滞回的逐日档（审计用）
    public let displayAdjustment: DisplayAdjustment?   // lowConfidence, possibleOffSignal
    public let bandPosition: Double?        // (7 日 ln 均值 − 带中心) / 半宽，裁到 ±3
    public let rolling7LnRMSSD: Double?
    public let band: ClosedRange<Double>?   // ln
    public let contributors: [Contributor]  // ≤ 3，|偏离| 降序
    public let driver: DriverVerdict        // contributors, noClearDriver
    public let tierChange: TierChange?      // 与前一个可评估日不同时：from、to、持续可评估日数
}
public struct Contributor: Sendable, Equatable, Codable {
    public let signal: ContributorSignal    // hrvWeek, sleepingHeartRate, sleepVersusNeed, bedtime, priorDayLoad,
                                            // respiratoryRate, skinTemperature, feelCheckIn, feelingUnwellTag,
                                            // loggedAlcohol, loggedLateCaffeine, travel, altitude, clockShift
    public let evidence: EvidenceKind       // measured, logged, label
    public let direction: Direction         // towardRest, towardGo
    public let deviation: Double?           // (值 − 中心) / 个人范围半宽；logged / label 为 nil
    public let value: Double?; public let range: ClosedRange<Double>?; public let unit: MetricUnit?
}

// —— 「有点不对劲」（B3；T21）——
public enum OffSignalGrade: Int, Sendable, Codable, Comparable { case none = 0, possible = 1, likely = 2 }
public struct OffSignalSummary: Sendable, Equatable, Codable {
    public let grade: OffSignalGrade
    public let channelsOutOfRange: [OffSignalChannel]   // restingHeartRateUp, respiratoryRateUp, skinTemperatureUp, hrvDown, daytimeHeartRateUp
    public let consecutiveNights: Int
    public let everydayReasons: [EverydayReason]        // 只列测到或记下的：travel, altitude, clockShift, lateWorkout, hardTrainingDay,
                                                        // warmNight, lateBedtime, loggedAlcohol, lutealPhase
    public let showsGenericReasons: Bool                // 没有可指名者时给常见日常原因的通用句
    public let userMarkedUnwell: Bool
    public let alignedWithAlert: Bool                   // likely ⇔ 红事件期（不变式）
}

// —— 身体年龄（C8；T7）——
public struct BodyAgeSummary: Sendable, Equatable, Codable {
    public let displayDelta: Int; public let interval: ClosedRange<Double>
    public let presentation: BodyAgePresentation        // onParWithPeers（|Δ| ≤ 4）、youngerThanPeers、olderThanPeers
    public let weekIndex: Int; public let lowConfidenceItems: [String]   // 如 activityEquivalentsForWheelchair
}

// —— 感觉（B4；T22）——
public struct FeelSummary: Sendable, Equatable, Codable {
    public let latest: FeelCheckIn; public let agreement: FeelAgreement
}
```

### 4.3 序列与统一样式契约（B7；T3 定义，T23 实现）

一张表管全部指标（`MetricStyleCatalog.style(for:)`，测试逐项钉住）：

| `MetricID` | 来源 | 存储单位（`MetricUnit`） | 刻度 | 节奏 | 每日值 | 7 日线 | 个人带（`BandKind`） | 不确定度 | 离群标记 | 方向 |
|---|---|---|---|---|---|---|---|---|---|---|
| `hrv` | WHOOP | ms（另给 ln） | 对数 | 每夜 | rMSSD | 7 日 ln 均值（≥ 3 夜） | `swc28`：SWC 带（R-F1） | DLM 水平 90% 区间 | |标准化新息| = 3 或带基线剔除标签 | 高为好（文案说走高 / 走低） |
| `sleepingHeartRate` | WHOOP | bpm | 线性 | 每夜 | 睡眠 RHR | 7 日均 | `laggedTypicalRange`：15 夜滞后中位 ± 2 × 刻度（T11 后） | DLM 水平 90% 区间 | 基线 z ≥ 3 或剔除标签 | 低为好 |
| `respiratoryRate` | WHOOP | 次 / 分 | 线性 | 每夜 | RR | 7 日均 | 同上 | — | 同上 | 无 |
| `skinTemperature` | WHOOP | °C（相对 60 日趋势的偏离） | 线性 | 每夜 | x − 趋势 | 7 日均 | 0 ± 2 × 刻度 | — | 同上 | 无 |
| `bloodOxygen` | WHOOP | % | 线性 | 每夜 | SpO₂ | 7 日均 | 辅助通道滞后范围（T11） | — | 同上 | 无 |
| `sleepDuration` | WHOOP | 小时 | 线性 | 每夜 | TST | 7 日均 | `personalNeed`：WHOOP 睡眠需求 ± 0.5 h | — | 小睡不计 | 无（对照需求） |
| `sleepRegularity` | WHOOP | SRI 分 | 线性 | 每周 | 周 SRI（T6） | — | `rollingMedian8Weeks` ± 5（MCID） | — | — | 高为好 |
| `bedtime` | WHOOP | 当地钟面分钟 | 24 h 环形 | 每夜 | 入睡 | 7 日环形均 | 28 日环形中位 ± 60 分（LATE 口径） | — | — | 无 |
| `steps` | Apple Watch + iPhone | 步 | 线性 | 每日 | 步数 | 7 日均 | `rollingMedianIQR28` | — | — | 高为好 |
| `activityEquivalents` | Apple Watch | 步当量 | 线性 | 每日 | 步 + 非步数锻炼当量（T7） | 7 日均 | 同上 | — | — | 高为好 |
| `cardioFitness` | Apple Watch | mL/kg/min | 线性 | 稀疏 | VO2 样本 | 60 日均（年龄口径） | — | ± 个人单样本 SD | 高温剔除（标出不画） | 只看方向（Lambe 2025） |
| `walkingSpeed` | iPhone | m/s | 线性 | 每日 | 日均 | 7 日均 | `rollingMedianIQR28` | DLM 水平 90% 区间 | — | 高为好 |
| `walkingHeartRate` | Apple Watch | bpm | 线性 | 每日 | 步行平均心率（T4） | 7 日均 | `rollingMedianIQR28` | — | 高温日标注 | 低为好 |
| `heartRateRecovery` | Apple Watch | bpm | 线性 | 稀疏 | 一分钟恢复 | 28 日均 | — | — | — | 高为好 |
| `daytimeRestingHeartRate` | Apple Watch | bpm | 线性 | 每日 | 零步白天心率（T4） | 7 日均 | 滞后范围（T13） | — | — | 无 |
| `bodyAge` | 派生 | 年（Δ） | 线性 | 每周 | 显示 Δ | — | 持平带 ±4 | 年龄区间 | — | 无（文案只说持平 / 年轻 / 偏老） |

```swift
public enum MetricID: String, Sendable, Codable, CaseIterable { /* 上表顺序 */ }
public enum MetricUnit: String, Sendable, Codable { case milliseconds, beatsPerMinute, breathsPerMinute, degreesCelsiusDelta, percent,
                                                   hours, sriPoints, minuteOfDay, steps, stepEquivalents, mlPerKgPerMin,
                                                   metersPerSecond, years }
public enum AxisScale: String, Sendable, Codable { case linear, logarithmic, circular24h }
public enum Cadence: String, Sendable, Codable { case nightly, daily, weekly, sparse }
public enum BandKind: String, Sendable, Codable { case swc28, laggedTypicalRange, personalNeed, rollingMedian8Weeks,
                                                  rollingMedianIQR28, circularMedian28, onParBand, none }
public struct MetricStyle: Sendable, Equatable, Codable {
    public let metric: MetricID, source: SourceDevice, unit: MetricUnit, scale: AxisScale, cadence: Cadence, band: BandKind
    public let displayFractionDigits: Int          // UI 用 `Text(n, format: .number.precision(...))`
    public let higherIsBetter: Bool?               // nil = 不评价方向
    public let directionOnly: Bool                 // VO2：只说方向
}
public enum OutlierReason: String, Sendable, Codable { case extremeInnovation, baselineZ, excludedLabel, heatExcluded, userTagged }
public enum AnnotationKind: String, Sendable, Codable { case deviceChange, travel, feelingUnwell, altitude, holiday,
                                                        clockShift, engineRevision, reproductiveStatus, experimentLocked }
public struct SeriesPoint: Sendable, Equatable, Codable {
    public let day: LocalDay
    public let value: Double?, rolling7: Double?          // 存储单位；HRV 另有 lnValue
    public let lnValue: Double?
    public let band: ClosedRange<Double>?
    public let uncertainty: ClosedRange<Double>?
    public let outlier: OutlierReason?
    public let excludedFromBaseline: Bool
    public let source: SourceDevice?, deviceEpoch: Int     // 换设备次数（WHOOP 更换登记、Apple 来源 bundle 变化）
    public let annotationIDs: [String]
}
public struct SeriesAnnotation: Sendable, Equatable, Codable {
    public let id: String, kind: AnnotationKind, days: ClosedRange<LocalDay>, detailKey: String?   // 渲染用键，不存文字
}
public struct SeriesSummary: Sendable, Equatable, Codable {
    public let latestWeekMean: Double?, previousFourWeekMean: Double?, change: Double?
    public let verdict: ChangeVerdict     // higher, lower, notEnoughChangeToCall, insufficientData
    public let validDays: Int, coverage: Double
}
public struct MetricSeries: Sendable, Equatable, Codable {
    public let metric: MetricID, style: MetricStyle, days: ClosedRange<LocalDay>
    public let points: [SeriesPoint], annotations: [SeriesAnnotation], summary: SeriesSummary
}
public enum MetricSeriesBuilder {
    public static func series(_ metric: MetricID, inputs: SeriesInputs, days: ClosedRange<LocalDay>) -> MetricSeries
}
```

### 4.4 周报 v2 与导出（B5；T24）

```swift
public enum DigestTopic: String, Sendable, Codable, CaseIterable { case weekVersusMonth, meaningfulTrends, sleepRegularity, experiment, oneSuggestion }
public enum DigestVerdict: Sendable, Equatable, Codable {
    case changed(metric: MetricID, direction: ChangeVerdict, magnitude: Double, unit: MetricUnit, weeks: Int)
    case notEnoughChangeToCall(metric: MetricID)
    case insufficientData(metric: MetricID)
    case experiment(ExperimentStatusFact)
    case suggestion(SuggestionFact)                  // weeklyAction(id, variant) / tryAssociation(behavior) / keepGoing
}
public struct DigestSentence: Sendable, Equatable, Codable { public let topic: DigestTopic; public let verdict: DigestVerdict }
public struct WeeklyDigest: Sendable, Equatable, Codable {
    public let weekIndex: Int, days: ClosedRange<LocalDay>
    public let sentences: [DigestSentence]            // ≤ 5，按 DigestTopic 顺序
    public let pushedFindingKey: String?              // 周日推送的那条（R-P7-30 不变式）
    public let charts: [MetricID]                     // 建议配的 12 个月图
}
public struct WellnessExport: Sendable, Equatable, Codable {
    public let generatedAt: Date, days: ClosedRange<LocalDay>, audience: ExportAudience   // doctor, coach, self
    public let monthly: [MetricID: [MonthSummary]]    // 中位、四分位、有效天数、来源设备
    public let trends: [TrendStatement]               // 长期层与同比发现（自然单位与 90% 区间）
    public let episodes: [EpisodeSummary]             // 负荷提醒次数、身体不适标签、出行、高原
    public let coverage: [MetricID: Double]
    public let methodNotes: [String]                  // 键，渲染时取句子
    public let excludesBodyAge: Bool                  // 用户关闭或受众为医生时 true
}
public struct ExportCSVRow: Sendable, Equatable, Codable { public let day: LocalDay; public let values: [MetricID: Double?] }
```

### 4.5 行为关联与自我实验钩子（B6；T25）

```swift
public enum BehaviorKey: String, Sendable, Codable, CaseIterable {
    case highStepDay, workoutDay, lateWorkout, lateBedtime, shortSleep, hardTrainingDay, napDay, loggedAlcohol, loggedLateCaffeine
}
public enum AssociationOutcome: String, Sendable, Codable, CaseIterable { case nextNightHRV, nextNightSleepingHeartRate, nextNightSleepDuration, nextMorningFeel }
public struct BehaviorAssociation: Sendable, Equatable, Codable {
    public let behavior: BehaviorKey, outcome: AssociationOutcome
    public let daysWith: Int, daysWithout: Int
    public let effect: Double, interval95: ClosedRange<Double>, unit: MetricUnit
    public let qValue: Double
    public let strength: AssociationStrength         // clear（q ≤ 0.05 且过实际意义门）、suggestive（q ≤ 0.10 且过门）
    public let coOccursWith: [BehaviorKey]           // φ > 0.5
    public let label: AssociationLabel               // 恒为 associationNotProven
    public let proposal: SelfExperimentProposal?
}
public struct SelfExperimentProposal: Sendable, Equatable, Codable {
    public let behavior: BehaviorKey, outcome: AssociationOutcome
    public let blockLengthDays: Int                  // 2–4（SleepBandits 2020：越短越多人做完）
    public let estimatedDaysNeeded: Int              // 按本人结局 SD 与效应估
    public let schedule: [ExperimentBlock]           // 带种子的随机块（提前显示接下来的条件）
}
```

### 4.6 感觉打卡与用户标签（B4、B3；T22、T15）

```swift
public struct FeelCheckIn: Sendable, Equatable, Codable {
    public let id: String                 // "feel.<秒>"
    public let recordedAt: Date, timezoneOffset: TimeInterval
    public let slot: CheckInSlot          // morning (< 12:00)、afternoon、evening
    public let feel: Int                  // 1…5
    public let energy: Int?               // 1…5，可选
    public let entry: CheckInEntry        // app, widget, notification, liveActivity
}
public enum FeelAgreement: String, Sendable, Codable { case agrees, feelsBetterThanData, feelsWorseThanData, noData }
public struct FeelAgreementStats: Sendable, Equatable, Codable {
    public let count: Int, agreeRate: Double, betterRate: Double, worseRate: Double
    public let agreeInterval95: ClosedRange<Double>          // Wilson
}
public struct UserStateTag: Sendable, Equatable, Codable {  // VitalsCore（引擎要读）
    public let id: String, kind: UserStateKind               // feelingUnwell
    public let firstDay: Date, lastDay: Date?                // 当地日零点；lastDay nil = 仍在进行（至多 14 天自动收）
    public let createdAt: Date, source: UserStateSource      // userTag, importedJournal
}
```

### 4.7 引擎与服务侧新增的公开类型（摘要；签名以各任务为准）

| 类型 | 定义于 | 用途 |
|---|---|---|
| `AcuteTuning`（`scale`、`floors`、`phi`、`calibration`、`r1Feed`、`r1SleepCriteria`、`gate`、`menstrual`、`daytimeChannel`） | ModelEngine，T10 | 急性层变体的注入口；`.production` 是唯一生产值 |
| `QnScale`、`AdjacentPairPhi`、`BlockBootstrap` | ModelEngine，T10 | 刻度、φ、自助法的纯函数 |
| `AuxiliaryChannel`（`bloodOxygen`、`remMinutes`、`daytimeRestingHeartRate`） | ModelEngine，T10 / T13 | 只进判据与标签的辅助基线 |
| `MenstrualPhase`（`follicular`、`luteal`、`unknown`、`suppressed(ReproductiveGate)`）、`CycleModel`、`PhaseOffsets` | ModelEngine，T12 | 周期相位与偏移 |
| `ReproductiveStatusInterval`、`ReproductiveGate` | VitalsCore，T4 / T12 | 避孕、妊娠、哺乳区间 |
| `SustainedBandState`、`DailyEngineOutput.sustainedBand` | ModelEngine，T16 | 坡度滞回 |
| `LongTermInference`（`dlmPosterior`、`hacOLS`、`ar1GLS`）、`YearOverYearFinding` | ModelEngine，T17 | 长期层推断 |
| `CrossSourceRHRState`、`CrossSourceRHRStatus`（加字段） | Ingestion，T5 | 跨源偏移 |
| `SegmentPromptPolicy`、`PromptDecision`、`AttritionDiagnostics` | Experiment，T8 | 提示与完成率 |
| `FactorState.probablyNoDifference`、`ExperimentForecast` | Experiment，T9 | 等价与所需单元 |
| `ForecastScorecard`、`SleepDebtTerm` | SceneEngine，T26 | 预报命中率与睡眠债 |
| `ActivityEquivalents`、`BodyAgePresentation` | AgeEngine，T7 | 非步数活动与呈现 |

### 4.8 接口契约总览（定义于 → 消费于）

| 类型 | 定义于 | 消费于 |
|---|---|---|
| `LocalDay`、`SourceDevice`、`NightCoverage`、`Haze`、`HazeReason`、`ConfidenceLevel`、`DailyReport` 及其组成、`MetricStyle` 目录、`MetricSeries` 骨架、`ReportRenderer` 骨架 | T3 | T19–T25、T28、InspectCore |
| `ReproductiveStatusInterval`、`WorkoutRecord` 新字段、`AppleDailyRecord` 新字段、`HealthKitSource.reproductiveStatus` | T4（生殖两项推迟，R-P7-G1） | T7、T12、T13、T18 |
| `CrossSourceRHRStatus` 新字段 | T5 | T19、阶段 6 设置页 |
| `SleepRegularityIndex.weekly`（覆盖感知）、SRI 剂量表 | T6 | T23、T24 |
| `ActivityEquivalents`、`BodyAgePresentation`、`AppPreferences.bodyAgeOptOut` | T7 | T19、T23、T24 |
| `SegmentPromptPolicy`、`PromptDecision`、`AttritionDiagnostics` | T8 | T9 |
| `FactorState.probablyNoDifference`、`ExperimentForecast` | T9 | T24、阶段 6 `ExperimentDisplay` |
| `AcuteTuning` 及变体 | T10 | T11、T12、T13、实验室 |
| `ContextLabel.altitude / clockShift / feelingUnwell`、`UserStateTag` | T15 | T19、T21、T23 |
| `DailyEngineOutput.sustainedBand` | T16 | T19、T20、实验室 |
| `ReadinessPolicy`、`OffSignalGrader`（纯函数） | T19、T21 | Ingestion 结算、实验室 |
| `FeelCheckIn`、`FeelAgreement` | T22 | T24、T25、T26 |
| `MetricSeriesBuilder` | T23 | T24、T25、InspectCore |

---

## 5. 车道、依赖与任务索引

| 车道 | worktree | 主要包 | 任务 | 开工条件 | 合入条件 |
|---|---|---|---|---|---|
| 0 地基 | `p7-foundation` | EngineReplayLab、Insights | T1 → T2；T3 | 立即 | — |
| G HealthKit / Ingestion 融合 | `p7-ingest` | HealthKitSource、VitalsCore、Ingestion | T4；T5（需 T2） | T4 立即 | T5 在阶段 6 T6 之后 |
| A AgeEngine | `p7-age` | AgeEngine、Ingestion（年龄输入） | T6 → T7（需 T4） | 地基闸 | — |
| B Experiment | `p7-experiment` | Experiment、AppCore（实验服务） | T8 → T9 | 立即（不依赖地基） | 阶段 6 T10、T12 之后 |
| C ModelEngine 急性 | `p7-acute` | ModelEngine（急性段）、Ingestion | T10 → T11 → T12 → T13 | 地基闸 | **`hrv-tuning` 合入之后** |
| D ModelEngine 长期与标签 | `p7-longterm` | ModelEngine（长期段、SWC、标签）、VitalsCore、AgeEngine | T14 → T15 → T16 → T17 → T18 | **`hrv-tuning` 合入之后** | 同左 |
| E Insights 数据产品 | `p7-insights` | Insights、AppCore、Ingestion（结算） | T19 → T20、T21、T22；T23 → T24、T25 | 地基闸 | 见下 |
| F SceneEngine 预报 | `p7-forecast` | SceneEngine、AppCore（校准作业） | T26（需 T22） | 地基闸 | — |
| H ActionEngine | `p7-action` | ActionEngine、AppCore（动作服务） | T27 | 地基闸 | W 的新来源部分在 T18 之后 |
| 收口 | main | 全部 | T28 | 全部合入 | — |

```
                  ┌── T1 ─→ T2 ──┐                     (hrv-tuning 合入) ──┬──────────────────────────────┐
立即 ─────────────┤              ├─→【地基闸】─┬─ T6 ─→ T7 ◄── T4          │                              │
                  └── T3 ────────┘             │                          ▼                              ▼
立即 ── T4 ─────────────────────────────────── │ ─→ T5(需 T2)      T10 ─→ T11★ ─→ T12★ ─→ T13     T14 ─→ T15 ─→ T16 ─→ T17 ─→ T18
立即 ── T8 ─→ T9                               │                   (C 急性；T12 需 T4，T13 需 T4)   (D 长期与标签)
                                               ├─ T19★ ─┬─ T20 (需 T16)
                                               │        ├─ T21★ (需 T11、T15)
                                               │        └─ T22 ─→ T26 (F)
                                               ├─ T23 ─┬─ T24 (需 T6、T9；T17 可选)
                                               │       └─ T25 (需 T22)
                                               └─ T27 (H；W 新来源需 T18)
全部 ─→ T28 ─→【收口闸】                                                           ★ = 风险名单
```

**ModelEngine 版本线**：车道 C 与 D 串行合入，版本号按合入先后分配（R-P7-37）；预计 V₀ → T11 → T14 → T12 → T15 → T16 → T17 → T18 → T13。后合入的车道先 rebase、在合并结果上跑本任务的全部测试与 full + holdout 回放，再合入。**实验室改动**（T1、T2 与各任务加的变体表）只进 `EngineReplayLab`，不改引擎，可随时合入。

| # | 任务 | 车道 | 包 / target | 规格 / 调研 | 预计测试 |
|---|---|---|---|---|---|
| 1 | 回放实验室 A：睡眠真值与 SRI 通道、Bull 周期、激素避孕与晚登记、按性别 × 相位分表、留出种子 | 0 | EngineReplayLab、EngineReplayCLI | 审计 1、3；13 | 20 |
| 2 | 回放实验室 B：白天零步心率与 Apple 日间 RHR、高原与夏令时、身体不适标签、行为真值与打卡、步行心率与心率恢复、急性诊断 | 0 | EngineReplayLab | 审计 2、4、5、10、11、12 | 22 |
| 3 | `Insights` 包与数据产品契约、每夜覆盖、置信、haze 映射、样式目录、双语目录骨架 | 0 | Insights、Package.swift | 用户需求 P0-1、第三节 | 26 |
| — | **地基闸** | | | | |
| 4 | HealthKit 新读项：生殖健康三类、轮椅与推动、步行平均心率、心率恢复、锻炼元数据、白天零步心率日聚合 | G | HealthKitSource、VitalsCore、Ingestion | 4.2；审计 3、11、12 | 20 |
| 5 | 跨源 RHR：个人偏移与偏移变化、可见而不静默 | G | Ingestion | 4.4；审计 5、缺陷 3 | 14 |
| 6 | SRI：覆盖感知与剂量曲线（AgeEngine 3.4.0） | A | AgeEngine、Ingestion、InspectCore | 6.3；审计 1、缺陷 1 | 16 |
| 7 | 身体年龄：非步数活动、持平呈现与关闭、VO2 个体 SD 与高温剔除（AgeEngine 3.5.0、SceneEngine 3.4.0） | A | AgeEngine、Ingestion、SceneEngine、AppCore | 6.3–6.6；C8、C4；缺陷 16 | 20 |
| 8 | 走动段开始的提示与 MCAR 分析集（Experiment 1.1.0） | B | Experiment、AppCore、FocusSession | 9.2；审计 6、缺陷 2 | 16 |
| 9 | 等价判定、四态、臂依赖停止的零假设模拟、所需单元估算（Experiment 1.2.0） | B | Experiment、AppCore | 9.3；缺陷 11 | 18 |
| 10 | 急性变体注入口与实验室变体（不改默认值） | C | ModelEngine、EngineReplayLab | 7.1；审计 2、4、7 | 18 |
| 11 | **采纳 A3**：刻度、下限、φ、校准、R1 补喂、z 基判据、门（V₀+k）★ | C | ModelEngine、InspectCore | 7.1；缺陷 4、5、7、8 | 16 |
| 12 | **月经周期**：黄体窗、门控、相位偏移、回归 Fourier、锚点续跑 ★ | C | ModelEngine、Ingestion、AppCore | 5.1、7.1；审计 3；缺陷 6、10、12 | 26 |
| 13 | 白天零步心率只确认通道（达标才采纳） | C | ModelEngine、Ingestion | 4.2；审计 11；缺陷 18 | 12 |
| 14 | 协变量缺失的高斯边缘化 | D | ModelEngine | 5.3；缺陷 9 | 12 |
| 15 | 标签：高原、夏令时、身体不适（基线保护） | D | VitalsCore、ModelEngine、Ingestion、AppCore | 5.2、7.1；审计 10；B3 | 22 |
| 16 | 坡度档滞回（持续带位置）与 C5 联合解读变体（AgeEngine 3.6.0） | D | ModelEngine、AgeEngine、EngineReplayLab | 5.5、6.5；B2、C5 | 16 |
| 17 | 长期层推断：HAC / AR(1) GLS 与同比 | D | ModelEngine、EngineReplayLab | 7.2；审计 8；缺陷 13 | 18 |
| 18 | 心肺适能长期通道：步行平均心率、心率恢复 | D | ModelEngine、Ingestion | 7.2；审计 12 | 14 |
| 19 | **`DailyReport` 组装**、显示档、粘性与修订、画面一致性 ★ | E | Insights、Ingestion、AppCore、SceneEngine（输入） | 10.1、10.6；B1 | 24 |
| 20 | 准备度解释：带位置、贡献因素、没有明显原因 | E | Insights、AppCore | 6.5；B2 | 18 |
| 21 | **「有点不对劲」三级** ★ | E | Insights、Ingestion、EngineReplayLab | 7.1；B3 | 20 |
| 22 | 感觉打卡的数据模型与一致性 | E | Insights、AppCore | B4 | 14 |
| 23 | 图表序列 API 与样式契约实现 | E | Insights、AppCore、InspectCore | B7 | 22 |
| 24 | 周报 v2、12 个月序列与标注、导出结构 | E | Insights、AppCore | 7.4；B5 | 22 |
| 25 | 行为关联与自我实验钩子 | E | Insights、AppCore、EngineReplayLab | B6 | 20 |
| 26 | 精神 / 精力预报：运动项可负、慢性睡眠债、打卡校准、命中率（SceneEngine 3.5.0） | F | SceneEngine、AppCore | 10.3；审计 9；缺陷 15 | 18 |
| 27 | 动作引擎：采纳对照个人基线、提前上床、线索、W 新来源（ActionEngine 1.2.0） | H | ActionEngine、AppCore | 8.2；审计 15；缺陷 14 | 14 |
| 28 | 收口：合并后全量回放（调参 + 留出）、端到端、规格与文档同步 | 收口 | 全部 | — | 6 |
| | **合计** | | | | **约 504** |

---

## 6. 回放实验室：扩展、新表与预注册协议

### 6.1 新表（T1、T2 建表与基线值；各任务加变体行）

| 表 | 内容 | 建于 | 用于 |
|---|---|---|---|
| U | SRI：真值（全部计划睡眠，含没戴的夜）vs 观测（生产 `weekly`）的偏差，按漏戴率分箱（0、0–5%、5–10%、> 10%）；可评估周占比；身体年龄 SRI 项的年数偏差；注入「作息不规律」时 SRI 的响应 | T1 | T6 |
| V | 按性别 × 记录状态（有记录 / 未记录 / 激素避孕）× 真实相位（卵泡 / 黄体 / 未知）：红色事件、黄簇、感染检出（按簇首夜相位）、坡度档占比、LUTEAL 标签对真黄体的精确率与召回率 | T1 | T12 |
| W | 高原与夏令时：段内红色 / 黄 / 无意义推送，ALTITUDE 标签的灵敏度（段内第 2 夜）与空跑误标段数 / 人年 | T2 | T15 |
| X | 白天零步心率：有效天数占比、z-SD、感染簇前 1–2 天 z ≥ 2 的比例 vs 饮酒次日；跨源偏移：学到的偏移 vs 真值、空跑「偏移变化」段数 / 人年、注入 WHOOP 阶跃（+6 bpm）的识别与被挡红色 | T2 | T5、T13 |
| Y | 「有点不对劲」：空跑 possible / likely 天数 / 人年，likely 与红事件的一致率（应为 100%），感染簇到第 2 夜 ≥ possible 的比例，疫苗、热夜、高原段的 possible 天数与被指名的日常原因 | T21 | T21 |
| Z | 坡度档稳定性：翻档次数 / 激活人年、档段长度中位 / P90、Care 直接跳 Go、缓慢 HRV 下降爬坡期的 Care 占比与进入延迟；显示档规则（R-P7-6）改变的天数占比 | T16 | T16、T19 |
| AA | 行为关联：零效应行为（掷币）被报出的比例、报出里零效应行为的占比（FDR）、真效应（登记的饮酒 → HRV）的检出率与效应估计偏差 | T2（真值）、T25 | T25 |
| AB | 急性诊断：逐人真 φ vs 拼接估计 vs 相邻对估计；逐通道干净夜 z-SD 与 z ≥ 2 占比；逐人红色事件率分布；逐次校准的实际 ARL0（空跑首次越阈的夜数） | T2 | T10、T11 |
| AC | 长期层推断变体（CrI / HAC / GLS）：四个特征的空跑发现率（含「只有噪声」）、慢变化检出与延迟、同比发现率 | T17 | T17 |
| AD | 心肺通道：步行心率、心率恢复的空跑发现率与注入（8 周 +4 bpm / −4 bpm）检出 | T2（模型）、T18 | T18 |

### 6.2 预注册协议（所有「由回放决定取值」的任务共用）

1. **写死再跑**：任务正文里的目标函数、约束、候选网格与平局规则就是预注册；实现者不得在看到结果后改网格或约束（要改，停在风险名单审查、由 Roger 裁定并在计划里留痕）。
2. **调参种子**：20260923、20260924、20260925（`--preset full`）；**留出种子**：20260926、20260927、20260928（`--preset holdout`，T1 新增，人群构成与 full 相同）。
3. **「现行」**：V₀ 引擎在 P7 实验室人群上的值（T2 合入后在第 15 节记下）。第 14 节的 3.00 / 67% / 5.42 不再作为比较基准——人群变了（Bull 周期、避孕、白天心率、高原、夏令时）。
4. **硬预算**（owner）：红色事件 ≤ 3.00 / 激活人年；感染检出 ≥ 现行（点估计）；无意义推送 ≤ 6.0 / 人年；长期层 ≤ 2 / 激活人年；行为层 ≤ 4。调参种子上是点估计；留出种子上容差：红色 ≤ 3.15（约一个整群自助标准误）、感染检出 ≥ 现行 − 2 个百分点、推送 ≤ 6.0（不放宽）。
5. **平局**：目标相差 < 0.5 个百分点（检出）或 < 0.05 / 人年（率）视为并列，取改动更少的（离生产值更近的网格点）。
6. **记录**：每次选择在 `docs/replay-results.md` 本任务节里列出全部候选行（不只列赢家），并写明「预注册于计划 T<n>，未改动」。

### 6.3 各层预算的计数口径（与第 14 节相同）

红色事件 = 7 天内合并；无意义推送 = 红色事件 + 含误报的周报（第 14.B 表口径）；长期 / 行为按各自激活人年；「有点不对劲」不推送，不进推送预算，按 Y 表单列。

---

## 7. 任务

### Task 1：回放实验室 A——睡眠真值与 SRI 通道、Bull 周期、激素避孕与晚登记、按性别 × 相位分表、留出种子（引擎未改）

**目标**：让实验室能回答 A1（SRI 的漏戴偏差）与 A4（周期）的问题，并给整个阶段一套留出种子。人群变了，所以同时产出「现行」基线（第 15 节）。

**Files**
- `Sources/EngineReplayLab/`：`SleepTruth.swift`（新）、`SRIVariant.swift`（新）、`SRITally.swift`（新）、`ReproductiveProfile.swift`（新）、`CyclePhaseTally.swift`（新）、`MenstrualCycle.swift`、`UserTraits.swift`、`LifePlanner.swift`、`SyntheticUser.swift`、`UserReplay.swift`（逐日锚点）、`ReplayConfiguration.swift`（`holdout`）、`ReplayReport.swift`（U、V 表与新节标记）、`ReplayResults.swift`
- `Sources/EngineReplayCLI/main.swift`（`--preset holdout`）
- `Tests/EngineReplayLabTests/`：`SleepTruthTests.swift`、`SRITallyTests.swift`、`BullCycleTests.swift`、`ReproductiveProfileTests.swift`、`HoldoutPresetTests.swift`（新）
- `docs/replay-results.md`（第 15 节「P7 实验室人群上的现行基线」，T2 合入时一并生成）

**Interfaces**

Consumes：`LifePlanner.plan`、`NightPlan`、`NightObservation.{onset, sleepEnd, hasNap}`、`RecordAssembler.assemble`、`SyntheticUser.anchor`、`UserTraits.Menstrual`、`SleepRegularityIndex.weekly(sleeps:weekEnding:calendar:)`、`AgeParameters.Metric.SleepRegularity.spec`、`UserReplay.rows / run`、`EngineRunner.advance(&snapshot, rows:at:memo:levelFreezeCapDays:)`、`StatusItem.tier`、`ReplayReport.Section`。

Produces：
```swift
struct SleepTruth: Sendable { let night: Int; let onset: Date; let end: Date; let napStarts: [Date]; let worn: Bool }
enum SRIVariant: Sendable, CaseIterable { case production /* 现行 weekly */ /* T6 加 .coverageAware */ }
struct SRITally: Sendable { static func rows(truth: [SleepTruth], observed: [SleepRecord], calendar: Calendar, variant: SRIVariant) -> [SRIWeekRow] }
struct ReproductiveProfile: Sendable { enum Kind { case natural, hormonalContraception, intrauterineCopper, intrauterineHormonal }; let kind: Kind; let logging: LoggingBehavior }
struct CyclePhaseTally: Sendable { /* V 表 */ }
extension ReplayConfiguration { static let holdout: ReplayConfiguration }
```

**规则**
- **睡眠真值**：每一夜（含没戴的夜）都记计划的入睡、起床与小睡，`worn` 标戴没戴；没戴的夜人照样睡（规格 4.3 的假设）。观测侧（给引擎的 `SleepRecord`）不变。
- **SRI 通道（U 表）**：每人每周（与 `AgeInputsBuilder` 同一周界）算真值 SRI（全部真值，Phillips 2017 定义，全覆盖）与观测 SRI（`SRIVariant.production` = 现行 `weekly`）；按该周漏戴率分箱报均值偏差与 95% 自助区间；再按 `AgeParameters.Metric.SleepRegularity.spec` 把 4 周平滑值换成年数，报年数偏差。注入场景「作息不规律」（已有 `SlowChange` 的中点 SD 爬升）也报 SRI 下降量，供 T6 核「覆盖修正不钝化真实变化」。
- **Bull 周期**：每人卵泡期均值 μ_F 与黄体期均值 μ_L（μ_L ~ U(11, 14)，μ_F 使 μ_F + μ_L ~ U(26, 32)）；每个周期卵泡 ~ N(μ_F, σ_F)、σ_F ~ U(1.5, 5.0)，黄体 ~ N(μ_L, σ_L)、σ_L ~ U(0.8, 2.0)；周期长裁到 [21, 45]；5% 无排卵周期（无黄体效应，长度按卵泡 + 14 抽）。黄体效应从排卵（开始 + 卵泡长）起，不再是固定的 `length − 14`。出处写进代码注释：Bull 2019 人群黄体 12.4 ± 2.4、卵泡 16.9 ± 5.3（含人间变异；个体内区间为裁定，弱）。
- **激素避孕**：女性的 25% 为激素避孕（无黄体生理、每 28 天一次撤退性出血，有记录者会登记为「经期」）；5% 铜 IUD（自然周期）、5% 激素 IUD（50% 周期无排卵）。其余自然周期。
- **登记行为**：有记录者（70%）80% 当天登记、15% 晚 1–3 天、5% 整个周期漏登；实验室按「第 t 天为止已登记的起点」逐日给引擎锚点（生产 `.advance` 每次运行取当时的 HealthKit 状态，同一语义），于是晚登记会让锚点在事后变化——现行引擎不续跑，这正是 T12 要修的缺陷 10，V 表如实量出。
- **V 表**：按第 6.1 节。真实相位由实验室真值给；「未知」= 无记录或无排卵。
- **留出种子**：`holdout` 与 `full` 同构成、同场景，只换三个种子。`--preset holdout --output` 写本任务之后各节的「留出」子表。
- **不改引擎**：本任务只动实验室；已有常驻测试（生产与实验室逐夜对拍、并行 = 串行）必须照绿。

**测试清单**
- `睡眠真值：没戴的夜也有计划入睡与起床，worn = false`
- `真值 SRI：每天同一时刻入睡起床（含小睡规律）→ 100`
- `现行观测 SRI：规律者漏 1 晚的那一周 ≈ 81（审计复现，±1）`
- `现行观测 SRI：规律者漏 2 晚 ≈ 62（±1）`
- `U 表：漏戴率 0 的箱偏差 < 0.5`
- `U 表：年数偏差的符号与 SRI 偏差相反（SRI 偏低 → 偏老）`
- `Bull：1000 个周期的黄体长均值 ≈ μ_L（±0.3）、SD ≈ σ_L（±0.2）`
- `Bull：周期长的方差主要来自卵泡期（卵泡方差 / 总方差 > 0.7，σ_F ≥ 2σ_L 时）`
- `黄体效应从排卵夜起、到下次开始前止`
- `无排卵周期没有黄体效应`
- `激素避孕：没有黄体效应、登记的「经期」每 28 天一次`
- `晚登记：第 t 天的锚点只含 t 之前已登记的起点`
- `漏登的周期不出现在任何一天的锚点里`
- `V 表：相位 × 性别 × 记录状态各格人年之和 = 总激活人年`
- `V 表：LUTEAL 精确率与召回率在「按真相位打标签」的替身上 = 1`
- `holdout 的种子是 20260926–28，人数与夜数分布与 full 相同`
- `新组件并行与串行逐位相同`
- `生产引擎与实验室逐夜对拍（原有测试在新人群上照绿）`
- `U、V 表的生成段有 begin / end 标记且重跑不覆盖人写的节`
- `smoke 预设含一名激素避孕用户与一名晚登记用户（缩小版能覆盖到）`

**回放实验室验证**：本任务就是实验室。产出第 15 节：P7 人群上的 A–T 表 + U、V 表（T2 合入后一起生成），作为全阶段的「现行」。

**变异验证**
1. `SRITally` 的观测侧误用真值 → 「漏 1 晚 ≈ 81」红。
2. 黄体起点改回 `length − 14` → 「黄体效应从排卵夜起」红。

**提交信息**：`test(replay-lab): 阶段 7 实验室扩展 A——睡眠真值与 SRI 通道、Bull 水平的周期变异、激素避孕与晚登记、按性别 × 相位分表、留出种子预设（引擎未改）`

---

### Task 2：回放实验室 B——白天零步心率与 Apple 日间 RHR、高原与夏令时、身体不适标签、行为真值与打卡、步行心率与心率恢复、急性诊断（引擎未改）

**目标**：给 A3、A5、B3、B6、C2、C3、C4 的离线评估备齐模型与诊断；产出 W、X、AA（真值部分）、AB、AD（模型部分）表的现行基线。

**Files**
- `Sources/EngineReplayLab/`：`DaytimeHeartModel.swift`、`AltitudeTrip.swift`、`ClockShift.swift`、`UnwellTagBehavior.swift`、`BehaviorTruth.swift`、`FeelCheckInModel.swift`、`CardioChannels.swift`、`AcuteDiagnostics.swift`（新）；`UserTraits.swift`、`LifePlanner.swift`、`PhysiologyModel.swift`、`RecordAssembler.swift`（`AppleDailyRecord` 新字段、`restingHeartRate`）、`TripSchedule.swift`、`ReplayScenario.swift`（`.altitudeTrips`、`.whoopStep`）、`EffectSchedule.swift`、`ReplayReport.swift`
- `Tests/EngineReplayLabTests/`：对应各一个测试文件

**Interfaces**

Consumes：T1 全部；`TripSchedule`、`CivilDate.isNorthernDST`、`EffectLoad`、`AcuteCluster`、`CUSUMVariant`、`ResidualDiagnostics`、`ARCalibrator.estimatePhi`；T4 的 `AppleDailyRecord` 新字段名（T2 先按本计划第 4.7 节的名字写，T4 合入时对齐；若 T4 未合入，实验室里的字段放在实验室自己的 `SyntheticAppleDay` 里，由 `RecordAssembler` 在 T4 合入后改为写入正式字段）。

Produces：
```swift
struct DaytimeHeartModel: Sendable { /* 每人偏移、日噪声、效应 */ func zeroStepHeartRate(day: Int) -> Double?; func appleRestingHeartRate(day: Int) -> Double? }
struct AltitudeTrip: Sendable { let nights: ClosedRange<Int>; let meters: Double }
struct BehaviorTruth: Sendable { let night: Int; let drinks: Double; let alcoholLogged: Bool; let lateCaffeine: Bool; let lateCaffeineLogged: Bool; let lateWorkout: Bool; let coinFlip: Bool }
struct AcuteDiagnostics: Sendable { /* AB 表 */ }
```

**规则**（区间逐人均匀抽；出处与证据强度写进代码注释）
- **白天零步心率**：每人偏移 ~ N(+9, 3) bpm（相对睡眠 RHR 基线；Fenland 坐位 − 睡眠 +10.7，审计建议 N(+9, 3)）；日噪声 AR(1)，SD ~ U(1.5, 3.0)、φ ~ U(0.2, 0.5)；季节同睡眠 RHR。效应：感染簇首夜前 U(1, 2) 天起 +U(2, 6) bpm 并随簇形（Mishra 2020 前驱，弱）；饮酒夜**次日** +U(2, 5) × √(杯/2)（宿醉心动过速，推断）；大强度训练次日 +U(0, 2)；热天 +U(0.5, 2)。Apple 日间 RHR = 零步心率 − U(1, 3)。**手表不记心率的人群**：20% 的用户 60–90% 的天没有白天心率（实地核对 1：78 / 88 天为 0），其余按现有的 1–6% 缺失。
- **高原**：30% 的用户每年 1–2 次高原行 3–10 夜、海拔 U(2000, 3500) m、70% 不跨时区。第 k 夜效应 × 0.8^k（习服）：SpO₂ −3.5 点 / 每 1000 m（1500 m 以上部分）、RHR +12 bpm / 每 1000 m、呼吸率 +U(0.3, 1.2) rpm、ln rMSSD U(−0.05, 0)、皮温 0（Boos 2018：2840 m 处夜 HR 53 → 69、SpO₂ 96.8 → 92.2；ECG 数据，可穿戴为推断，弱）。场景 `.altitudeTrips` 与空跑成对。
- **夏令时**：`observesDST` 的用户在春季切换后 U(3, 5) 夜 TST −U(10, 40) 分、ln rMSSD −U(0.02, 0.05)、RHR +U(0.5, 1.5)；秋季切换 1 夜 TST +U(0, 30) 分（Harrison 2013，弱）。
- **身体不适标签**：急性注入场景里感染用户 50% 在簇第 2–3 夜开始标、到簇末 + 1；空跑里每人每年 0.3 次「只是觉得不舒服」的 2–4 天标签（无生理效应）。
- **行为真值**：饮酒（已有）；50% 用户「用 journal」，其中饮酒夜 60% 被登记；晚间咖啡因 10% 的夜（TST −U(10, 30) 分、ln rMSSD −0.02，弱）、同样按 journal 登记；晚锻炼 = 训练日里锻炼结束到入睡 < 3 h 的 20%（额外 RHR +1、ln rMSSD −0.03）；**掷币行为** 30% 的夜、零效应、全部「登记」（AA 表的零假设）。
- **感觉打卡**：每天 40% 的早上打卡，feel = clamp(round(3 + ℓ), 1, 5)，ℓ = −0.8·(睡眠欠债小时 / 2) − 0.6·(前夜饮酒杯数 / 2) − 1.2·(感染簇内) + N(0, 0.8)（产品假设，只供 B4 的一致率与 B6 的结局测试用，不做任何参数的依据）。
- **心肺通道**：步行平均心率（当日步数 ≥ 3000 才有）每人 U(95, 115)、SD U(3, 5)、热天 +U(2, 4)，随慢变化 VO2 −4 同步 +3；心率恢复（训练日 50% 有）每人 U(20, 40)、SD U(4, 7)。注入场景：8 周步行心率 +4（与 VO2 大幅度下降同一用户同一时点）。
- **WHOOP 阶跃**（A5 用）：场景 `.whoopStep`：第 300 ± 30 夜起 WHOOP 睡眠 RHR 读数 +6 bpm（传感器 / 固件），Apple 不变。
- **急性诊断（AB 表）**：每人真 φ（特质里有）、生产拼接估计、相邻对估计（用 T10 的公式先在实验室里实现一份参考版）；每通道干净夜 z-SD、z ≥ 2 占比；逐人红色事件率分布；每次校准后的实际 ARL0（空跑里从校准日到下一次越阈的夜数，截尾到下一次校准）。
- **不改引擎**；第 15 节的生成段在本任务合入时连同 T1 一起生成。

**测试清单**
- `零步心率偏移的人群均值 ≈ +9（±0.5，120 人）`
- `感染前驱：簇首夜前 1–2 天零步心率已升`
- `饮酒只让次日白天升，不让当天白天升`
- `不记心率的人群：该天 zeroStepHeartRate 为 nil`
- `Apple 日间 RHR 低于零步心率`
- `高原：SpO₂ 降幅随海拔单调、随夜数按 0.8^k 衰减`
- `高原段 70% 不改时区（不会被 TRAVEL 吃掉）`
- `夏令时：只在切换后的夜、只对 observesDST 的用户`
- `身体不适标签：感染用户在簇第 2–3 夜起标，空跑有零星无效应标签`
- `journal 登记率：用 journal 的饮酒者约 60%`
- `掷币行为对任何通道没有效应（成对比较逐夜相同）`
- `晚锻炼只出现在训练日`
- `打卡：40% 的早上有，1–5 取整`
- `步行心率只在步数 ≥ 3000 的天有`
- `VO2 大幅度下降的用户步行心率同步上升`
- `WHOOP 阶跃只改 WHOOP 的 RHR`
- `AB 表：拼接 φ̂ 的中位低于真 φ（复现审计方向）`
- `AB 表：相邻对 φ̂ 的中位偏差 < 0.05`
- `AB 表：干净夜 z-SD 在「只有噪声」下 > 1.2（复现 1.31 的方向）`
- `W、X 表的列与成对空跑对齐`
- `新组件并行与串行逐位相同`
- `生产引擎与实验室逐夜对拍照绿`

**回放实验室验证**：与 T1 一起生成第 15 节（A–T 与 U、V、W、X、AB 的现行值、full 与 holdout 各一份）。之后所有任务的「现行」取自这一节。

**变异验证**
1. 饮酒效应改到当天白天 → 「饮酒只让次日白天升」红。
2. 相邻对估计误用拼接序列 → 「相邻对 φ̂ 偏差 < 0.05」红。

**提交信息**：`test(replay-lab): 阶段 7 实验室扩展 B——白天零步心率与 Apple 日间 RHR、高原与夏令时、身体不适标签、行为真值与打卡、心肺通道、急性诊断表（引擎未改）；第 15 节 P7 人群现行基线`

---

### Task 3：`Insights` 包与数据产品契约、每夜覆盖、置信、haze 映射、样式目录、双语目录骨架

**目标**：冻结第 4 节的类型（地基闸审的就是它），实现其中不依赖后续任务的三件：每夜覆盖（B1 前半）、置信三档（R-P7-5）、haze 与现行线稿态的一一映射；样式目录（第 4.3 节表）；`ReportRenderer` 的目录骨架与守门测试。

**Files**
- `Package.swift`：新 target `Insights`（→ VitalsCore、ModelEngine、AgeEngine）与 `InsightsTests`
- `Sources/Insights/`：第 4.1–4.6 节全部类型（一个文件一个类型）、`NightCoverageAssessor.swift`、`ConfidenceAssessor.swift`、`HazeResolver.swift`、`MetricStyleCatalog.swift`、`ReportRenderer.swift`、`ReportCopy.swift`（`LocalizedCopy` 目录）、`InsightsConstants.swift` 与子枚举文件
- `Tests/InsightsTests/`：`ContractCodableTests.swift`、`NightCoverageTests.swift`、`ConfidenceTests.swift`、`HazeMappingTests.swift`、`MetricStyleCatalogTests.swift`、`ReportCopyTests.swift`、`LocalDayTests.swift`

**Interfaces**

Consumes：`FeatureRow`（`isScored`、`isCalibrating`、`lnRMSSD`、`slowWaveTime`、`hrvNoiseMultiplier` 等）、`SleepRecord`、`RecoveryRecord.userCalibrating`、`AppleDailyRecord.heartSampleCount`、`DailyEngineOutput.{band, swcRolling7Mean, labels}`、`StatusTier`、`ContextLabel`、`LocalizedCopy`、`CopyLanguage`、`CopyRules`、`ForbiddenList`、`SceneEngine.SettlementFacts` 的字段语义（只在测试里对拍，`Insights` 不依赖 SceneEngine——对拍测试放 `AppCoreTests`，见下）。

Produces：第 4 节 4.1–4.6 的类型；以及
```swift
public enum NightCoverageAssessor { public static func assess(row: FeatureRow, mainSleep: SleepRecord?, recoveryScored: Bool, apple: AppleDailyRecord?) -> NightCoverage }
public enum ConfidenceAssessor { public static func level(coverage: NightCoverage, baseline: BaselineDepth, validNightsInWeek: Int, settlementKind: SettlementKind, haze: Haze) -> ConfidenceLevel? }
public enum HazeResolver { public static func haze(from facts: HazeFacts) -> Haze }   // HazeFacts = 与 SettlementFacts 同义的中立输入
public enum MetricStyleCatalog { public static func style(for metric: MetricID) -> MetricStyle }
public enum ReportRenderer { public static func catalog() -> [CopyEntry] }   // T19–T25 往里加句子
```

**规则**
- **覆盖**：`hrvQuality` = missing（未打分或 `lnRMSSD` nil）/ reduced（`isCalibrating` 或 SWS < 30 分，与 `hrvNoiseMultiplier` 同一判据）/ good；`watchWearHours` = 桶 × 5 / 60；`watchWearAdequate` = 桶 ≥ 120（`DataQualityAssessor.minimumHeartBuckets`，引用不复制）。
- **置信**：R-P7-5 的表逐字实现；haze 为全 → nil。
- **haze 映射**（与规格 10.6 线稿态表逐行对应，是「画面与详情同源」的地基）：awaitingScore / unscorable / travelNotAssessed / weekWindowThin / bandNotEstablished → `.full`（坡面虚线）；noSleepRecord → `.full` 且带 emptySky 语义；watchWearLow / appleDataUnavailable / bodyAgeCalibrating → `.partial`；stale（快照超过 36 h，`SettlementFreshness.stale`）→ `.full`。
- **样式目录**：第 4.3 节表逐项；HRV 对数刻度且 `lnValue` 必给；VO2 `directionOnly`；WHOOP 的 Recovery / Strain / 睡眠表现分**不是** `MetricID`（R-P7-29）。
- **文案目录**：键前缀 `report.`、`readiness.`、`offsignal.`、`contributor.`、`digest.`、`series.`、`association.`、`export.`、`feel.`；本任务只放骨架句（haze 原因、置信三档、「数据不够」「变化不够判断」「没有明显原因」），每句过三张禁用表、中英占位符成对、除占位符外无数字。
- **编码**：全部可编码类型合成编码，往返 `==`；`Haze` 的关联值编码为 `{kind, reasons}`；枚举 rawValue 是契约（写测试钉住，不许重排）。

**测试清单**
- `全部 Codable 类型往返相等（含空数组、nil、极值）`
- `枚举 rawValue 钉住（MetricID、HazeReason、ContributorSignal、OffSignalGrade、BehaviorKey…）`
- `LocalDay：跨月、跨年、闰年加减与间隔`
- `覆盖：未打分 → hrvQuality missing`
- `覆盖：校准夜 → reduced；SWS 29 分 → reduced；30 分 → good`
- `覆盖：桶 119 → watchWearAdequate false，120 → true`
- `覆盖：没有 Apple 日聚合 → watchWearHours nil`
- `置信：7 日窗 5 夜 + 好 + 累计 21 → high`
- `置信：7 日窗 4 夜 → medium；累计 20 → low`
- `置信：haze 全 → nil`
- `haze：规格 10.6 每一行情况各一条（8 条，参数化）`
- `haze：多个原因并存时取最重（full 压过 partial）且原因全列`
- `样式：每个 MetricID 都有样式、单位与第 4.3 节表一致（参数化）`
- `样式：HRV 为对数刻度，VO2 为只看方向`
- `样式：没有任何 WHOOP 专有分数的 MetricID`
- `文案：全部句子过 wellness / tone / statistics 三张表（两种语言）`
- `文案：中英占位符集合相同；去掉占位符后无数字`
- `文案：「身体不适」相关句不含 sick / ill / illness`
- `渲染：同一报告两次渲染逐字相同（确定性）`
- `包内不引用 Date()、Calendar.current、TimeZone.current（源码扫描，沿用阶段 4 的守门写法）`
- `AppCoreTests：HazeResolver 与 SceneComposer 的 SketchFlags 在 10.6 八种情况上一一对应`（对拍放 AppCore，`Insights` 不依赖 SceneEngine）
- 其余 5 条：`BaselineDepth` 的暂定边界 21、`DisplayAdjustment` 编码、`ReportRevision` 编码、`SeriesPoint` 的 `lnValue` 与 `value` 一致、`DailyReport.schema == 1`

**回放实验室验证**：不改数值；无。

**变异验证**
1. haze 映射里把 watchWearLow 放进 `.full` → 10.6 对拍测试红。
2. 置信把「7 日窗 ≥ 5」改成 ≥ 4 → 置信边界测试红。

**提交信息**：`feat(insights): 新包 Insights——数据产品契约（DailyReport、序列与样式、周报、导出、关联、打卡）、每夜覆盖、置信三档、与线稿态同源的 haze、双语目录骨架`

---

### 地基闸（T1–T3 之后，一次）

见第 8 节。

---

### Task 4：HealthKit 新读项——生殖健康三类、轮椅与推动、步行平均心率、心率恢复、锻炼元数据、白天零步心率日聚合（只落库，不进引擎）

> **范围调整（owner，2026-09-25；裁定 R-P7-G1）**：生殖健康三类（避孕、妊娠、哺乳）**推迟**——owner 尚未批准读取。本任务不读它们、不加 `ReproductiveStatusInterval` 与 `reproductiveStatus(from:to:)`、不加 Info.plist 用途说明；授权页读项改由 `HealthReadItem` 一张表给出，批准后按 R-P7-G1 作为一次独立的改动加上。下文标「（推迟，R-P7-G1）」的条目不在本次实现里；实现时的其余裁定见 R-P7-G2…G9。

**目标**：给 A4、C3、C4、C8 备齐输入；本任务不改任何数值（引擎不消费新字段）。

**Files**
- `Sources/HealthKitSource/`：`HealthCategory.swift`（`contraceptive`、`pregnancy`、`lactation`——推迟，R-P7-G1）、`HealthQuantity.swift`（`walkingHeartRateAverage`、`heartRateRecoveryOneMinute`、`pushCount`）、`HealthKitProfileReader.swift`（`wheelchairUse`、读类型清单）、`HealthKitQuerying.swift`（生殖区间——推迟；零步心率聚合）、`HealthKitSource.swift`（`reproductiveStatus(from:to:)`——推迟；`appleDaily` 扩字段、`appleWorkouts` 带元数据）、`SourceAllowlist.swift`
- `Sources/VitalsCore/`：`ReproductiveStatusInterval.swift`（新；推迟，R-P7-G1）、`AppleDailyRecord.swift`、`WorkoutRecord.swift`、`WorkoutActivityKind.swift`（新）
- `Sources/Ingestion/`：`BackfillPlanner.swift`（`appleFieldsRevision`：一次性按原窗口重读日聚合补新字段，不发 WHOOP 请求，照 `appleSourceRevision` 的做法）、`UserProfileBuilder.swift`（`usesWheelchair`）
- `App/InfoPlist.xcstrings`（HealthKit 用途说明补一句「周期与生殖健康记录只在本机用来理解你的周期」，中英——推迟，R-P7-G1；本次只为轮椅使用、推动次数、步行心率、心率恢复、锻炼详情各补一句，中英，`App/Info.plist` 的英文同步）
- 测试：`Tests/HealthKitSourceTests/`、`Tests/VitalsCoreTests/`、`Tests/IngestionTests/` 各加文件
- 实现时另加（R-P7-G1…G6）：`HealthKitSource/`：`HealthReadItem.swift`、`HealthReadItem+HealthKit.swift`、`HealthReadAudience.swift`（授权页读项表）、`ZeroStepHeartRate.swift`、`WorkoutActivityKindTable.swift`；`HealthProfileReading.swift`（`wheelchairUse()`）；`Ingestion/`：`BackfillProgress.swift`、`BackfillService.swift`；`AppCore/HealthProfileFacts.swift`（`usesWheelchair`）；`InspectCore/CoverageSection.swift`；app：`HealthKitAuthorizer`（读 `HealthReadItem`）、`AppEnvironment`（读轮椅使用）

**Interfaces**

Produces（`ReproductiveStatusInterval` 与 `reproductiveStatus(from:to:)` 推迟，R-P7-G1）：
```swift
// VitalsCore
public struct ReproductiveStatusInterval: Sendable, Equatable, Codable {
    public enum Kind: String, Sendable, Codable { case contraceptionOral, contraceptionPatch, contraceptionRing, contraceptionImplant,
                                                  contraceptionInjection, contraceptionIntrauterine, contraceptionUnspecified, pregnancy, lactation }
    public let kind: Kind; public let start: Date; public let end: Date?
}
public enum WorkoutActivityKind: String, Sendable, Codable { case ambulatory, nonAmbulatory, wheelchair, lowIntensity, other }
extension AppleDailyRecord { /* 新增可选字段 */ zeroStepHeartRate: Double?, zeroStepBucketCount: Int?, walkingHeartRateAverage: Double?, heartRateRecovery: Double?, pushCount: Double? }
extension WorkoutRecord { /* 新增可选字段 */ activityKind: WorkoutActivityKind?, averageMETs: Double?, weatherTemperatureCelsius: Double?, activeEnergyKilocalories: Double? }
// HealthKitSource
extension HealthKitSource { public func reproductiveStatus(from: Date, to: Date) async throws -> [ReproductiveStatusInterval] }
```

**规则**
- **零步心率**：白天窗（`DayBoundary.daytimeWindow`，≤ 18 h）内 5 分钟桶，步数和 = 0 且有心率均值的桶取心率中位；这类桶 < 24 个（2 h）→ nil；桶数照记。与现有 `heartSampleCount` 同一次统计集合查询（不多拉）。
- **步行平均心率 / 心率恢复**：窗内样本均值；来源白名单 = 手表（`SourceAllowlist`）。
- **生殖区间**（推迟，R-P7-G1；批准后照本条）：`contraceptive` 的枚举值映射到 `Kind`；`pregnancy`、`lactation` 取样本区间；这三类只有健康 app 手动记录（Cycle Tracking），**不过**来源白名单（与 `menstrualFlow` 同一处理，注释写明理由）；每次运行实时读（与经期同一模式，`loadAnchor` 失败时沿用快照），**不落库**、不进导出（隐私面最小；引擎快照里的锚点会带上它，T12）。
- **锻炼元数据**：`HKMetadataKeyAverageMETs`、`HKMetadataKeyWeatherTemperature`（换算 °C）、活动能量；`activityKind` 由 `HKWorkoutActivityType` 查表（步行、跑、徒步 → ambulatory；骑行、游泳、划船、椭圆机、滑雪 → nonAmbulatory；轮椅走 / 跑 → wheelchair；瑜伽、拉伸 → lowIntensity），表写成常量并测穷举。
- **轮椅**：`HKCharacteristicTypeIdentifier.wheelchairUse` 读一次进 `UserProfileBuilder`（`UserProfile` 不加字段，放 `AgeEngine` 输入，T7）。
- **回填**：`appleFieldsRevision` 一次性重读历史日聚合，只写新字段（旧字段不变 → 不触发引擎重放，因为引擎还不读它们）。
- **授权**：读类型清单扩展；首启流程的系统授权页会多出几行（不改任何视图）。女性以外不请求生殖三类（推迟，R-P7-G1；机制 `HealthReadAudience.femaleProfile` 已备）。

**测试清单**（约 20）
- `零步心率：步数 > 0 的桶不计；只取有心率的零步桶的中位`
- `零步心率：23 个桶 → nil，24 个 → 有值`
- `零步心率只在白天窗内（窗外的夜间桶不计）`
- `步行心率与心率恢复只收手表来源`
- `生殖区间：六种避孕值与 unspecified 的映射（参数化）`（推迟，R-P7-G1）
- `生殖区间：pregnancy / lactation 开区间（进行中）end = nil`（推迟，R-P7-G1）
- `生殖三类不过来源白名单（健康 app 手动记录能读到）`（推迟，R-P7-G1）
- `男性档案不请求生殖三类`（推迟，R-P7-G1；本次测的是机制：`HealthReadAudience.femaleProfile` 不对男性与性别未知申请）
- `锻炼：METs 与气温元数据读出（°F 样本换 °C）`
- `锻炼：activityKind 查表穷举 HKWorkoutActivityType（新类型落 other）`
- `AppleDailyRecord / WorkoutRecord 旧 JSON（无新键）解码为 nil`
- `回填：appleFieldsRevision 只写新字段、不改旧字段、不发 WHOOP 请求`
- `回填：锁屏打断后从断点接着读`
- `引擎行（FeatureRow）不因新字段变化——FeatureRowDigest 不变`
- `诊断报告的 HealthKit 来源节只写有无与天数，不写数值`
- 其余 5 条：`wheelchairUse` 读取、推动次数白名单、零步心率与 `heartSampleCount` 同一查询、`InfoPlist.xcstrings` 两种语言齐全（`XcodeCatalogTests`）、`xcodebuild build` 零 warning

**回放实验室验证**：不改数值。**lr-inspect**：第 11 节加「零步心率有值的天数占比、步行心率有值占比、心率恢复样本 / 周」（只列比例）——实现改为第 1 节「Apple 日聚合」一行的有值天数，第 11 节留给 T5 / T13（R-P7-G6）。

**变异验证**：零步心率门槛 24 → 0 → 「23 个桶 → nil」红。

**提交信息**：`feat(healthkit): 新读项——轮椅与推动、步行平均心率、心率恢复、锻炼 METs 与气温、白天零步心率日聚合与一次性回填（引擎未读；生殖健康三类按 owner 推迟，裁定 R-P7-G1）`（原文含「生殖健康区间（只在本机、不落库）」，随范围调整去掉）

---

### Task 5：跨源 RHR——个人偏移与偏移变化、可见而不静默

> **实现时的裁定（车道 G，2026-09-25）**：日期与重起点用当地日历日串、`days` 不再截断（R-P7-G10）；旧事件解成学习中、不抑制（R-P7-G11）；状态机细节（R-P7-G12）；X 表「阶跃 21 天内 ≥ 80%」结构上达不到，主设定与备选都不达标，生产保留主设定、停在收口闸（R-P7-G13）；回放第 17 节与 lr-inspect 第 11 节（R-P7-G14）。

**目标**：审计第 5 项、缺陷 3：固定带 [0, 10] 换成个人偏移；学完前不抑制；偏移变化才抑制且状态可见；持续变化 28 天后重学（R-P7-22）。

**Files**
- `Sources/Ingestion/`：`CrossSourceRHRCheck.swift`、`CrossSourceRHRStatus.swift`、`CrossSourceRHRState.swift`（新）、`CrossSourceRHRDay.swift`
- `Sources/AppCore/`：`NotificationGuards` 读 `suppressesRHRAlerts`（语义同旧 `isInconsistent`）、`ActionSources` 同
- `Sources/EngineReplayLab/CrossSourceTally.swift`（新，X 表行）
- `Sources/InspectCore/`：第 11 节「跨源偏移」

**Interfaces**

Consumes：`CrossSourceRHRDay`（D_d 的日序列）、`ProfileSettings.whoopHardwareChanges`（重起点）、T2 的 `DaytimeHeartModel.appleRestingHeartRate`。

Produces：
```swift
public enum CrossSourceRHRState: Sendable, Equatable, Codable {
    case learning(daysWithDifference: Int)
    case consistent(offset: Double, band: ClosedRange<Double>)
    case shifted(since: Date, offset: Double, band: ClosedRange<Double>, recentMedian: Double)
    case relearning(since: Date)
}
public struct CrossSourceRHRStatus: Sendable, Equatable, Codable {
    public let latestDate: Date?; public let recentDifferences: [Double?]      // 原有
    public let state: CrossSourceRHRState
    public let unusualOffset: Bool
    public var suppressesRHRAlerts: Bool { get }    // 仅 .shifted
    public var isInconsistent: Bool { get }          // = suppressesRHRAlerts（旧消费方兼容）
}
extension CrossSourceRHRCheck { public static func status(days: [CrossSourceRHRDay], restarts: [Date]) -> CrossSourceRHRStatus }   // 纯函数，全部历史
```

**规则**：R-P7-22 逐条；D_d 的算法不变（28 日窗、每源 ≥ 14）。学习期 = 重起点起 56 个日历日内 ≥ 28 个 D_d；偏移 = 中位；刻度 = 1.4826 × MAD。`shifted` 判据 = 最近 14 个日历日 D_d 全在且全在带外；任一天缺失 → 不判（对抑制保守，沿用）。`shifted` 持续 28 天 → `relearning`（从那天起按学习期重学，期间不抑制）。`crossSourceRHR` 事件在状态翻转与每 ISO 周首次运行时落（沿用），detail 加 `state`、`offset`、`band`。

**测试清单**（约 14）
- `学习期：D_d 不足 28 个 → learning，不抑制`
- `学完：偏移 = 中位；带 = ± max(5, 3 × 1.4826 × MAD)`
- `人群中心 +10.7 的用户（D_d ≈ 11 ± 2）不被判 shifted（旧带会判）`
- `最近 14 天全在带外 → shifted、抑制`
- `14 天里缺 1 天 → 不判`
- `shifted 28 天 → relearning，不再抑制；学完回 consistent（新偏移）`
- `换设备登记日 → 从该日重学`
- `偏移 −8 或 +27 → unusualOffset，不抑制`
- `纯函数：同一历史两次逐位相同；逐日推进 = 全量`
- `旧事件 JSON（无 state）解码`
- `NotificationGuards 与 ActionSources 读 suppressesRHRAlerts`
- `设置端口 crossSourceStatus() 返回新字段（AppPresentation 端口测试的假实现同步）`
- `X 表：空跑 shifted 段数 / 人年 ≤ 0.5（预注册，见下）`
- `X 表：WHOOP 阶跃在 21 天内判 shifted ≥ 80%`

**回放实验室验证**
- 场景：空假设、`.whoopStep`（T2）。预注册：空跑「偏移变化」段 ≤ 0.5 / 人年，阶跃 21 天内识别 ≥ 80%，阶跃期间被挡的红色事件记录在 X 表（红色本身不变，推送层之外离线算）。不达标 → 带宽 max(5, 3·s) 改 max(6, 3.5·s) 一档再评一次（预注册的唯一备选），仍不达标停在收口闸裁定。
- 预算：不影响引擎红色、长期、行为（引擎未改）；无意义推送的计数里扣掉被挡的红色事件，报「挡掉的无意义推送 / 人年」。
- **lr-inspect**：第 11 节「学到的偏移、带宽、学习期是否结束、shifted 天数占比」。
- 版本：`ModelEngine` 不变；无版本号（Ingestion 无版本常量），事件 detail 加字段。

**变异验证**：学习期内也按固定 [0, 10] 抑制 → 「学习期不抑制」红。

**提交信息**：`fix(cross-source): 跨源静息心率改为个人偏移——学完前不抑制、偏移变化才抑制且状态可见、持续 28 天重学（裁定 R-P7-22，审计第 5 项）`

---

### Task 6：SRI——覆盖感知与剂量曲线（AgeEngine 3.4.0）

**目标**：审计第 1 项、缺陷 1。漏戴的夜按缺失（R-P7-7）；剂量曲线中位以上变平（R-P7-8）。

**Files**
- `Sources/AgeEngine/`：`SleepRegularityIndex.swift`（睡眠日栅格与覆盖）、`SleepRegularityDose.swift`（新：分段对数线性）、`AgeParameters+Metrics.swift`（`SleepRegularity` 改为节点表；删 `clampRange` 的剂量用途，平滑截断保留为展示护栏）、`AgeParameters+Microlife.swift`（`SRI.minimumComparablePairs`）、`MetricHazardSpec.swift`（支持分段曲线，或 SRI 走专用路径）、`AgeIntervalPropagator.swift`（节点横坐标 ±5 的盒子）、`AgeEngine.swift`（3.4.0）
- `Sources/Ingestion/AgeInputsBuilder.swift`（周界与传入不变，只换函数语义；`SleepRecord` 过滤不变）
- `Sources/EngineReplayLab/SRIVariant.swift`（加 `.coverageAware`，U 表多一行）
- `Sources/InspectCore/`：第 8 节「SRI 与漏戴」

**Interfaces**

Consumes：`SleepRecord.{start, end, isNap, timezoneOffset}`、`Calendar.deterministic(offset:)`、`AgeParameters.Metric.SleepRegularity`、`AgeIntervalPropagator`、`AgeService`（版本不等时 `_ageWeekly` 视为过期 → 重算，现有机制）。

Produces：
```swift
extension SleepRegularityIndex {
    /// 8 个睡眠日（当地正午到次日正午），覆盖 = 该睡眠日有非小睡记录开始；只比较两日都覆盖的分钟；可比对 < 4 → nil。
    public static func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double?
    public static func coverage(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> (coveredDays: Int, comparablePairs: Int)
}
public enum SleepRegularityDose {
    public static let knots: [(sri: Double, hazardRatio: Double)]   // Windred 2024 Table 1 五分位中位 × 1.00/0.80/0.75/0.72/0.70
    public static let referenceSRI: Double                          // 队列中位
    public static func lnHazardRatio(sri: Double) -> Double         // 分段线性（对 ln HR），节点外平坦
    public static func years(sri: Double, retention: Double, weight: Double, b: Double) -> Double
}
```

**规则**
- 栅格：睡眠日 k = [D_k 12:00, D_{k+1} 12:00)（当地，与 `nightAnchorDate` 同口径；轮班者以主睡眠开始落在哪个睡眠日为准）；小睡贡献 asleep 分钟但不定义覆盖（WHOOP 在没戴的夜也不会有小睡记录，覆盖以主睡眠为准）。可比对 = 相邻两睡眠日都覆盖的对；< 4 对 → nil（原「有效日 ≥ 5」按对数改写，意义等价且不再被「隔天戴」钻空子）。
- 剂量：`lnHazardRatio` 在 Q1 中位以下与 Q5 中位以上平坦；参照点 = 队列中位，所以参照处年数为 0；年数 = −(ln HR(SRI) − ln HR(参照)) / b × r × w（b、r、w 不变）。**节点的 SRI 值由实现者从 Windred 2024 原文 Table 1 抄录并在常量注释写页码与 DOI**；抄不到原文时停下问控制者，不凭记忆填。
- 区间：节点横坐标整体 ±5 分平移的两条曲线取端（Fischer 2021：处理方式可让 SRI 偏移达量程 16%；Cribb 2023 同队列中位 60 vs 81），与现有 r / b / CI 的盒子一起传播。
- 4 周平滑不变；平滑值的 [60, 95] 截断保留（只作展示护栏，剂量曲线本身已平坦）。
- 版本：AgeEngine 3.4.0；`AgeService` 按现有机制在版本变化后重算年龄账本（`_ageWeekly` 过期）。周更年龄与区间会变，显示整数受整数滞后保护（规格 6.4）。

**测试清单**
- `完全规律、全覆盖 → 100`
- `完全规律、漏 1 晚 → 100（旧实现 81）`
- `完全规律、漏 2 晚（不相邻）→ 100`
- `可比对 3 对 → nil；4 对 → 有值`
- `小睡：规律的午睡计入 asleep、不改变覆盖`
- `轮班：凌晨 06:00 入睡的主睡眠归到它开始所在的睡眠日`
- `跨时区：用各自记录的 timezoneOffset，窗口按周期时区（沿用）`
- `剂量：Q5 中位以上 ln HR 不再下降（平坦）`
- `剂量：参照 SRI 处年数为 0`
- `剂量：Q1–Q5 之间单调、分段线性（节点处连续）`
- `区间：节点 ±5 平移后区间变宽、中心不变`
- `U 表：coverageAware 在各漏戴率箱 |偏差| < 1 分（实验室，缩小版）`
- `U 表：注入作息不规律时 coverageAware 的 SRI 下降 ≥ 真值下降的 90%`
- `AgeEngine 3.4.0 在无漏戴、SRI 恰为参照值的输入上与 3.3.0 的年龄逐位相同`
- `年龄账本在版本变化后重算一次、之后增量 = 全量`
- `InspectCore 第 8 节：漏戴夜占比、新旧 SRI 周值之差的分布（只写比例与分）`

**回放实验室验证**
- 场景：空假设（全部数据口径）、慢变化注入（中等 / 大幅度，含作息不规律）。U 表加 `.coverageAware` 行。
- 预注册：coverageAware 在 0 / 0–5% / 5–10% / > 10% 四箱的 |均值偏差| 全部 < 1 分，身体年龄 SRI 项的年数偏差在 5–10% 箱 |·| < 0.1 岁；不规律注入的 SRI 响应 ≥ 真值的 90%。不达标 → 不采纳、停在收口闸。
- 预算：不涉及急性 / 长期 / 行为（SRI 不在 `ModelEngine`）。
- **lr-inspect**：第 8 节（`docs/field-validation.md` 第 25 项只记比例：漏戴夜占比、周 SRI 新旧之差的中位与 P90、身体年龄 SRI 项的年数变化）。
- 版本：AgeEngine 3.3.0 → 3.4.0。

**变异验证**
1. 覆盖判据改回「有记录相交」→ 「漏 1 晚 → 100」红。
2. 剂量在 Q5 以上继续外推 → 「平坦」红。

**提交信息**：`fix(age): SRI 以睡眠日为栅格只比较两日都覆盖的分钟、剂量按 Windred 2024 五分位分段且中位以上变平（AgeEngine 3.4.0，裁定 R-P7-7、R-P7-8，审计第 1 项）`

---

### Task 7：身体年龄——非步数活动、持平呈现与关闭、VO2 个体 SD 与高温剔除（AgeEngine 3.5.0、SceneEngine 3.4.0）

**目标**：C8、C4 的 VO2 部分、缺陷 16（R-P7-33、R-P7-34）。

**Files**
- `Sources/AgeEngine/`：`ActivityEquivalents.swift`（新）、`MicrolifeConverter.swift`（步数项改读 `activitySteps`）、`DailyMicrolifeSettler.swift`、`BodyAgePresentation.swift`（新）、`AgeParameters+Activity.swift`（新）、`AgeEngine.swift`（3.5.0）
- `Sources/Ingestion/`：`AgeInputsBuilder.swift`（`vo2MaxSampleSD` 改为按人估；高温剔除；读 T4 的锻炼元数据）、`AgeService.swift`
- `Sources/SceneEngine/`：`BodyShapeSmoother.swift`（拐杖阈值 4 → 5、离开 < 4.5）、`SceneEngine.swift`（3.4.0）
- `Sources/AppCore/`：`AppPreferences.swift`（`bodyAgeOptOut`）、`SceneInputsBuilder.swift`（关闭 → `lockedBody` 不画线稿）
- `Sources/ActionEngine/`：`TriggerEvaluator+Derived.swift` 的表岁当量改读同一 `activitySteps`（只换输入口径，不升 ActionEngine 版本：决定逻辑不变；测试钉住只对非步数锻炼日不同）

**Interfaces**

Consumes：T4 `WorkoutRecord.{activityKind, averageMETs, weatherTemperatureCelsius}`、`AppleDailyRecord.pushCount`、`MergedWorkoutReader.records(from:to:)`、`MicrolifeConverter.stepsYears(steps:ageYears:)`、`BodyShapeSmoother`、`SketchFlags.lockedBody`。

Produces：
```swift
public struct ActivityEquivalents: Sendable, Equatable, Codable {
    public let steps: Double?, workoutEquivalents: Double, pushEquivalents: Double?
    public let total: Double?                       // steps + 当量（扣去锻炼窗内已计的步）；轮椅用户 = 推动 + 当量
    public let lowConfidence: Bool                  // 轮椅用户、或当量占比 > 50%
    public static func compute(steps: Double?, stepsDuringWorkouts: Double, workouts: [WorkoutRecord], pushCount: Double?, usesWheelchair: Bool) -> ActivityEquivalents
}
public enum BodyAgePresentation: String, Sendable, Codable { case onParWithPeers, youngerThanPeers, olderThanPeers
    public static func classify(displayDelta: Int) -> BodyAgePresentation }
extension AgeInputsBuilder { static func vo2SampleSD(samples: [(date: Date, value: Double)]) -> Double; static func heatExcluded(...) -> [VO2Exclusion] }
```

**规则**
- **当量**（R-P7-33）：`nonAmbulatory` 与 `wheelchair` 锻炼的分钟 × 每分钟步当量：METs（元数据；缺时按 `activityKind` 的 Compendium 缺省值表，常量）< 3 → 0；3–6 → 100；≥ 6 → 130（Tudor-Locke 2018）；扣去锻炼窗内手表已计的步；`ambulatory` 锻炼不加（步数已计）；`lowIntensity` 不加。日总量进微生命步数项与动作触发 2（同一口径），**不进基准年龄**（基准年龄本来不含步数）。
- **轮椅**：`wheelchairUse = yes` → 步数项输入 = 推动次数 + 锻炼当量（1 次推动按 1 步，无剂量证据，`lowConfidence`，方法页写明）。
- **呈现**：`BodyAgePresentation.classify`：|显示 Δ| ≤ 4 → 持平；≤ −5 → 年轻；≥ +5 → 偏老。拐杖 ≥ 5 出现、< 4.5 收起（与「偏老」同阈）。体型插值与 4 周半衰期平滑不变（R-P7-33 的数学等价写进 `BodyShapeSmoother` 注释并测试钉住）。
- **关闭**：`bodyAgeOptOut` → 年龄行隐藏、体型锁持平（`lockedBody`，不画线稿）、`DailyReport.bodyAge = nil`、周报与导出不含身体年龄；年龄照常在后台算（关了再开不丢历史）。
- **VO2**：高温（锻炼气温 ≥ 30 °C，VO2 样本时间落在该锻炼结束 ± 2 h 内）剔除并记 `VO2Exclusion`（原因、日期）；单样本 SD = 近 180 天相邻样本差的 1.4826 × MAD / √2，样本 ≥ 8 才用、夹 [1.2, 3.0]，否则 1.2。只影响区间，不改中心。
- 版本：AgeEngine 3.5.0（微生命与区间变）；SceneEngine 3.4.0（拐杖阈值）。

**测试清单**（约 20）
- `骑行 60 分、8 MET → +7800 步当量（130 × 60）`
- `游泳 30 分、缺 METs → Compendium 缺省`
- `瑜伽不加；步行锻炼不加（步已计）`
- `锻炼窗内手表已计的步从当量里扣掉（不重复）`
- `当量占比 > 50% → lowConfidence`
- `轮椅：推动 + 当量，lowConfidence`
- `微生命步数项与触发 2 的表岁当量读同一 total（对拍）`
- `纯步行的日子与 3.4.0 逐位相同`
- `呈现：Δ = −4 / −5 / +4 / +5 的分类（参数化）`
- `拐杖：Δ 5.0 出现、4.6 仍在、4.4 收起`
- `体型平滑：4 周半衰期的均龄 ≈ 5.3 周（钉住「约 3 个月窗」的等价）`
- `关闭：年龄行隐藏、lockedBody 为真、figureSketch 为假、报告无 bodyAge`
- `关闭再打开：历史年龄照在`
- `VO2 高温：31 °C 锻炼后 1 h 的样本剔除；29 °C 保留；无气温元数据保留`
- `VO2 SD：7 个样本 → 1.2；相邻差 MAD 大 → 夹 3.0`
- `VO2 剔除只影响 60 日均值的样本集，不改任何样本值（永不改数据）`
- `AppPreferences 旧 JSON 解码 bodyAgeOptOut = false`
- 其余 3 条：`年龄账本升版重算`、`InspectCore 第 5 节加 VO2 剔除比例与个体 SD`、`增量 = 全量`

**回放实验室验证**：身体年龄与微生命不在推送预算里；实验室不模拟年龄。以单元测试的合成序列为准。**lr-inspect**：第 5 节（第 33 项：VO2 高温剔除占比、个体 SD、非步数当量天数占比）。版本：AgeEngine 3.5.0、SceneEngine 3.4.0。

**变异验证**：当量不扣锻炼窗内的步 → 「不重复」红；拐杖阈值留 4 → 「Δ 4.4 收起」红。

**提交信息**：`feat(age): 身体年龄计入骑行游泳等非步数活动与轮椅、±5 岁以内呈现为持平且可关闭、拐杖阈值对齐、VO2 高温样本剔除与个体单样本 SD（AgeEngine 3.5.0、SceneEngine 3.4.0，裁定 R-P7-33、R-P7-34）`

---

### Task 8：走动段开始的提示与 MCAR 分析集（Experiment 1.1.0）

**目标**：审计第 6 项、缺陷 2 的设计修正（R-P7-9、R-P7-10）；只做后端与数据接口，入口画法归阶段 6 T10。

**Files**
- `Sources/Experiment/`：`SegmentPromptPolicy.swift`、`PromptDecision.swift`、`AttritionDiagnostics.swift`、`ExperimentConstants+Prompt.swift`（新）、`ExperimentUnit.swift`（新字段）、`ArmRandomizer.swift`（独立的提示流）、`ExperimentAnalyzer+Rows.swift`（主分析集）、`ExperimentAnalysis.swift`（诊断与分析标签）、`Experiment.swift`（1.1.0、`analysisTag = "analysis-v2"`）
- `Sources/AppCore/`：`ExperimentUnitService.swift`（`plan` 时算提示决定、`promptPlan(sessionID:)`、`segmentRated` 判提示窗、`segmentPrompt` 事件）、`AppCoreConstants+ExperimentData.swift`（事件种类）、`ExperimentLifecycleState+Defaults.swift`（分析标签变更时清零连号）
- 测试：`Tests/ExperimentTests/`、`Tests/AppCoreTests/`

**Interfaces**

Consumes：`ExperimentUnit`、`ArmRandomizer`（SplitMix64 计数器）、`FocusSessionMachine.plannedSegments(kind:start:rhythms:)`、`FocusSessionMachine.transitionTimes`、`ExperimentUnitService.{plan, sessionRated, segmentRated, sessionEnded}`、`RatingSource.segmentPrompt`。

Produces：
```swift
public struct PromptDecision: Sendable, Equatable, Codable {
    public let unitID: String, walkStart: Date, probability: Double, prompted: Bool
}
public enum SegmentPromptPolicy {
    /// 与臂无关：只用会话号、读段号与种子派生的独立流；π 固定（ExperimentConstants.Prompt.probability = 1.0）。
    public static func decide(sessionID: UUID, readingIndex: Int, walkStart: Date, seed: UInt64) -> PromptDecision
}
public struct AttritionDiagnostics: Sendable, Equatable, Codable {
    public let factor: ExperimentFactor
    public let completionByArm: (high: Proportion, low: Proportion)   // 读到走动段开始 / 开始的读段
    public let responseByArm: (high: Proportion, low: Proportion)     // 窗内应答 / 被提示
    public let completionDifferenceCS: ClosedRange<Double>, responseDifferenceCS: ClosedRange<Double>
    public let blocksConclusion: Bool
}
extension ExperimentUnit { promptDecision: PromptDecision?; readingCompleted: Bool?; promptAnswered: Bool? }
extension ExperimentUnitService { public func promptPlan(sessionID: UUID) async -> [PromptDecision] }
```

**规则**
- 提示的时刻 = 读段 k 的计划终点（= 走动段 k 开始，正是现有「起身走走」通知的时刻）；决定在 `plan` 时一次算好（与臂独立，所以提前算不改变分布），通知与 Live Activity 据 `promptPlan` 决定是否带一键自评（阶段 6 T10 读这个口）。
- 被提示单元 = `prompted` 且会话在走动段开始时仍在进行（`readingCompleted`）。
- 应答 = 来源 `.segmentPrompt`、落到该读段、且在走动段开始后 `ExperimentConstants.Prompt.responseWindow`（30 分）内；之后到的自评照记但不进主分析。
- **主分析集**（近端主结局）= 合格（原规则）∩ 被提示 ∩ 应答；会话结束自评（`.sessionEnd`）与窗外自评只进敏感性分析 `OutcomeKind.ratingSensitivity`（新，只报方向）。
- 诊断：每个因子按臂的完成率与应答率；差的置信序列用 Bernoulli 方差的同一 `ConfidenceSequence.multiplier`；`blocksConclusion` = 任一差的 CS 不含 0 且 |差| > `ExperimentConstants.Prompt.attritionTolerance`（0.10）。门挡下的因子在 T9 的状态里显示「还在观察」并带原因。
- 分析标签 `analysis-v1` → `analysis-v2`：生命周期的连号在标签变化时清零（不同口径的票不累加）；已定案的因子保持定案（不在用户那里来回改节奏）。
- 随机化协议与臂分布不变（`rhythm-2x2-v1`）。

**测试清单**（约 16）
- `提示决定与臂无关：同一会话号与读段号，换臂决定不变`
- `π = 1：每个读段都 prompted；π = 0.5：10⁴ 个读段的比例 ≈ 0.5（±3 SE）`
- `提示流与臂流独立（相关 ≈ 0）`
- `提示时刻 = 走动段开始`
- `会话在读段中结束 → 该单元不被提示、readingCompleted = false`
- `窗内 .segmentPrompt 自评进主分析；窗外与 .sessionEnd 不进`
- `首击为准（沿用）`
- `主分析集 = 合格 ∩ 被提示 ∩ 应答（表驱动）`
- `敏感性分析含会话结束自评，只报方向`
- `诊断：完成率与应答率按臂正确计数`
- `诊断：差 0.2 且 n 足够 → blocksConclusion`
- `分析标签变化 → 连号清零、定案保留`
- `segmentPrompt 事件：plan 时落、同一会话幂等`
- `promptPlan 与通知的走动时刻一一对应`
- `旧 ExperimentUnit JSON 解码（新字段 nil）`
- `Experiment 1.1.0 在全部单元都被提示且应答的数据上与 1.0.0 的点估计逐位相同`

**回放实验室验证**：不涉及引擎。零假设模拟在 T9。**lr-inspect**：无（实验单元在 `ExperimentUnitRecord`；第 32 项实机记应答率与按臂完成率）。版本：Experiment 1.1.0。

**变异验证**：提示决定改为读臂（如只在走动 10 分钟臂提示）→ 「与臂无关」红。

**提交信息**：`fix(experiment): 走动段开始按固定概率提示一键自评、主结局只用被提示且窗内应答的单元、按臂完成率与应答率的有效性门（Experiment 1.1.0，裁定 R-P7-9、R-P7-10，审计第 6 项）`

---

### Task 9：等价判定、四态、臂依赖停止的零假设模拟、所需单元估算（Experiment 1.2.0）

**目标**：缺陷 11（R-P7-11）；用模拟证明 T8 + 本任务的分析在「停在哪依赖臂」时不产生假结论；给「开始前要多少天」。

**Files**
- `Sources/Experiment/`：`FactorState.swift`（`.probablyNoDifference`）、`ExperimentAnalyzer.swift`（`state(estimate:n:days:attrition:)`）、`ExperimentConstants+Equivalence.swift`（新）、`ExperimentLifecycle.swift`（投票）、`ExperimentForecast.swift`（新）、`Experiment.swift`（1.2.0）
- `Sources/AppCore/`：`ExperimentDisplay.swift`（映射一个新态；与阶段 6 T12 协调）、`ExperimentStatusFact` 映射（给 Insights）
- `Tests/ExperimentTests/`：`EquivalenceStateTests.swift`、`AttritionNullSimulationTests.swift`（新）、`ExperimentForecastTests.swift`；`Support/ExperimentSimulator.swift`（加停止与应答模型）

**Interfaces**

Produces：
```swift
public enum FactorState: Sendable, Equatable, Codable {
    case observing(n: Int, needed: Int, reason: ObservingReason?)   // reason: attrition, decaying, notEnoughDays
    case helps
    case noDifferenceOrHarm          // 编码不变；语义 = 可能反效果（上界 < 0）
    case probablyNoDifference        // 新：CS ⊂ (−0.5, +0.5)
}
public enum ExperimentForecast {
    /// 置信序列下达到「等价」或「检出 δ」所需的单元数（σ 为本人自评残差 SD，未知时 1.0）。
    public static func unitsNeeded(sd: Double, goal: ForecastGoal, power: Double) -> Int?
    public static func daysNeeded(units: Int, unitsPerDay: Double) -> Int?
}
```

**规则**
- 判定顺序：门（n ≥ 60、日 ≥ 56、T8 诊断不挡、非衰减）→ 下界 > 0：helps → 上界 < 0：noDifferenceOrHarm → 下界 > −0.5 且上界 < +0.5：probablyNoDifference → 否则 observing。helps 与「在 (0, 0.5) 内」同时成立时取 helps（正向结论优先，规格 9.3 三态原意）。
- 只对近端主结局（自评）判等价；心率次要结局与远端 d 只报方向（不变）。
- 生命周期：helps +1；noDifferenceOrHarm 与 probablyNoDifference 都 −1（固定少动的水平，规格 9.3）；其余不变（连续两次有新单元的周同号才定案）。
- 所需单元：对 n = 60…2000 找最小 n 使 m(n)·2σ/√n < 0.5（等价，真效应 0）或 (m(n) + z₀.₈)·2σ/√n ≤ δ（检出），与规格 9.3 功效段同一式。
- **零假设模拟**（`ExperimentSimulator` 扩展，预注册）：
  1. 停止依赖臂、与状态无关（50 分钟臂读段内每分钟停止风险 ×1.5）：假结论（helps 或 noDifferenceOrHarm）率 ≤ α + 3 SE（沿用现有界）；
  2. 停止依赖臂 × 潜在状态（状态差时停止风险 ×2，且 50 分钟臂再 ×1.5）：**有门**时假结论率 ≤ α + 3 SE；无门的率用 `Attachment` 记录（证明门有牙）；
  3. 应答依赖状态（状态差时应答率 0.5，否则 0.9）、与臂无关：假结论率 ≤ α + 3 SE；
  4. 真效应 0.6 分：probablyNoDifference 的误判率 ≤ α；
  5. 真效应 0、σ ≈ 1：到 n = 365 时达到 probablyNoDifference 的比例 ≥ 80%。
  缩小版在默认套件（12–20 条序列），完整版 `.slowGate`（120 条；`DV_EXPERIMENT_MC_FULL=1` 时 1000 条）。
- 版本：Experiment 1.2.0。

**测试清单**（约 18）
- `CS (−0.3, 0.4) 且门过 → probablyNoDifference`
- `CS (0.1, 0.4) → helps（优先）`
- `CS (−0.4, −0.1) → noDifferenceOrHarm`
- `CS (−0.6, 0.2) → observing`
- `n = 59 → observing(needed 60)`
- `T8 诊断挡 → observing(reason: attrition)`
- `生命周期：probablyNoDifference 连续两周 → fixedLow`
- `旧 experimentAnalysis 事件（无新态）解码`
- `unitsNeeded：σ = 1 等价 ≈ 150（±10）`
- `unitsNeeded：σ = 1、δ = 0.5、power 0.8 与规格 9.3 功效段一致`
- 零假设模拟 1–5 的缩小版各一条（5 条）
- 零假设模拟完整版（`.slowGate`，1 条参数化）
- `ExperimentDisplay 映射四态（AppCore）`
- `ExperimentStatusFact 映射（给 Insights）`

**回放实验室验证**：不涉及引擎回放；本任务的「回放」是上述零假设模拟，结果写进 `docs/replay-results.md` 的第 15 节后的一个短节「实验：臂依赖停止的零假设模拟」（缩小版与完整版的假结论率表）。**lr-inspect**：无。版本：Experiment 1.2.0。

**变异验证**：去掉 T8 的门 → 模拟 2（有门）红；等价区间改成 ±1.0 → 「真效应 0.6 误判 ≤ α」红。

**提交信息**：`feat(experiment): 等价判定（置信序列落在 ±0.5 分内即「大概没差别」）、四态与投票、臂依赖停止与应答的零假设模拟、按本人变异估所需单元（Experiment 1.2.0，裁定 R-P7-11，缺陷 11）`

---

### Task 10：急性变体注入口与实验室变体（A3 前半；不改默认值、不升版）

**目标**：把 A3 的七个部件做成**可注入的变体**（生产默认 = 现行，逐位不变），实验室按变体整段重跑引擎，得到预注册网格的全部行（AE 表）。选择与采纳在 T11。

**Files**
- `Sources/ModelEngine/`：`AcuteTuning.swift`（新）、`QnScale.swift`、`AdjacentPairPhi.swift`、`BlockBootstrap.swift`、`AuxiliaryChannel.swift`（新）、`EngineParameters+AcuteScale.swift`（新：候选常量与生产值）、`RobustBaseline.swift`（刻度来源、下限、辅助通道）、`BaselineAssessment.swift`（`auxiliaryZ`、`auxiliaryMedian`，可选）、`ARCalibrator.swift`（边际 SD 参数；自助法路径）、`AcuteRuleEngine.swift`（睡眠变差判据变体）、`EngineRunner.swift`（`tuning:` 参数贯穿 `replay` / `advance`，缺省 `.production`；R1 待补残差、门变体）、`EngineSnapshot.swift`（`pendingR1Residual: Double?`，只在变体开启时写，缺省不写键）
- `Sources/EngineReplayLab/`：`AcuteVariant.swift`（新：网格）、`AcuteVariantTally.swift`（新：AE 表）、`UserReplay.swift`（按变体重跑）、`ReplayReport.swift`
- 测试：`Tests/ModelEngineTests/`（`QnScaleTests`、`AdjacentPairPhiTests`、`BlockBootstrapTests`、`AcuteTuningParityTests`）、`Tests/EngineReplayLabTests/AcuteVariantTests.swift`

**Interfaces**

Consumes：`RobustBaseline.assess(rows:at:labelOverrides:options:)`、`BaselineOptions`、`ARCalibrator.{estimatePhi, calibrate}`、`EngineRunner.calibrateIfDue`、`calibrationResiduals`、`UnivariateCUSUM.step`、`secondaryGateOpen`、`AcuteRuleEngine.sleepWorsened`、`CalibrationMemo`、T2 的 `AcuteDiagnostics`。

Produces：
```swift
public struct AcuteTuning: Sendable, Equatable {
    public enum ScaleSource: Sendable, Equatable { case mad15, qnClean(windowStart: Int, windowEnd: Int, minimumNights: Int) }
    public struct Floors: Sendable, Equatable { public let sleepRHR: Double?; public let respiratoryRate: Double?; public let skinTempMale: Double?; public let lnRMSSD: Double? }
    public enum PhiEstimator: Sendable, Equatable { case splicedYuleWalkerZeroFallback, adjacentPairs(shrinkTarget: Double, priorPairs: Double, minimumPairs: Int, bounds: ClosedRange<Double>) }
    public enum Calibration: Sendable, Equatable { case unitVarianceAR1, empiricalVarianceAR1, blockBootstrap(meanBlockLength: Double, r0Scale: Double) }
    public enum SleepWorsenedCriteria: Sendable, Equatable { case fixedDeltas, zBased(threshold: Double) }
    public enum GateVariant: Sendable, Equatable { case current, skinNightsNeedRespiratory(z: Double) }
    public let scale: ScaleSource, floors: Floors, phi: PhiEstimator, calibration: Calibration
    public let feedUnconfirmedR1: Bool, sleepWorsened: SleepWorsenedCriteria, gate: GateVariant
    public static let production: AcuteTuning          // = 现行，逐位不变
}
public enum QnScale { public static func qn(_ values: [Double]) -> Double? }            // Rousseeuw & Croux 1993，含有限样本修正 d_n
public enum AdjacentPairPhi { public static func estimate(z: [(day: Int, value: Double)], shrinkTarget: Double, priorPairs: Double, minimumPairs: Int, bounds: ClosedRange<Double>) -> Double }
public enum BlockBootstrap { public static func calibrate(residuals: [Double], meanBlockLength: Double, targetARL0: Double, k: Double, simulations: Int, maxLength: Int, seed: UInt64) -> ARCalibrationResult }
public enum AuxiliaryChannel: String, Sendable, Codable, CaseIterable { case bloodOxygen, remMinutes }   // T13 加 daytimeRestingHeartRate
```

**规则**
- **Qn**：Qn = d_n · 2.2219 · {|x_i − x_j|; i < j} 的第 C(h, 2) 个次序统计量，h = ⌊n/2⌋ + 1；d_n 用 Croux & Rousseeuw 1992 的有限样本修正（n ≤ 9 查表，否则 n 奇 n/(n + 1.4)、n 偶 n/(n + 3.8)）；n ≤ 61，O(n²) 直接算，确定性排序。
- **干净窗**：t−67…t−7 中有效标签与基线剔除集无交集、检测器可用、且非急性激活（当夜不黄、不在未撤销红事件的 7 天内）的夜；≥ 30 夜用 Qn，否则退回 15 夜 MAD（冷启动第 5–9 周）。位置仍为 15 夜滞后中位（不变）。
- **下限**：z 的分母 = max(刻度, 下限)；女性皮温下限 0.3 保留（`femaleSkinTempScaleFloor`）。
- **φ**：相邻对 = 日历上相差 1 天、两夜都是校准残差夜；估计 r₁ 后按 R-P7-13 收缩；< 10 对取目标值。
- **校准**：`empiricalVarianceAR1` = AR(1) 的边际 SD 取用户校准残差的 Qn（≥ 30 个），不足取 1；`blockBootstrap` = Politis–Romano 平稳块自助法（几何块长、均 7），R0 夜残差除以 `r0Scale`（1.5）后纳入，≥ 60 个残差才用，否则退回 `empiricalVarianceAR1`；两种都与现行同一套二分与截断（`ARCalibrator` 的契约不变），种子来自快照。
- **R1 补喂**：R-P7-15；待补残差进快照（`pendingR1Residual`），次夜判定后清空；缺失夜 → 丢弃（不跨缺失补）。
- **z 基判据**：R-P7-16；辅助通道 REM、SpO₂ 用同一滞后窗与同一刻度来源；阈值候选 −1.5。
- **门变体**：`skinNightsNeedRespiratory(z: 1)` = 仅由皮温开门的夜，还要当夜或前 2 夜 RR z ≥ 1（第 14.H 表「门 + 皮温夜要 RR z ≥ 1」）。
- **不变式**：`AcuteTuning.production` 下 V₀ 的全部输出、快照 JSON 与现行逐位相同（常驻测试：固定合成行 + 实验室 smoke 人群）。

**预注册网格（AE 表；只在 `--preset full` 的空假设 + 急性注入上筛，入围者跑全场景）**
- 阶段 1（18 格）：刻度 {mad15, qnClean(67, 7, 30)} × RHR 下限 {无, 1.0, 1.5} bpm × RR 下限 {无, 0.3, 0.5} rpm（男性皮温下限固定 0.2、ln rMSSD 下限固定 0.05，理由：WHOOP 对 ECG 的 LoA ln 0.057，皮温无男性证据取女性值的 2/3）。
- 阶段 2（6 格）：阶段 1 的赢家 × φ {现行, 相邻对（0.4, 30, 10, [0, 0.8]）} × 校准 {单位方差, 经验方差, 块自助}。
- 阶段 3（8 格）：阶段 2 的赢家 × R1 补喂 {关, 开} × 睡眠判据 {固定, z ≤ −1.5} × 门 {现行, 皮温夜要 RR z ≥ 1}。
- **目标**：感染检出最大；**约束**：红色事件 ≤ 3.00、无意义推送 ≤ 6.0（阶段 3 的入围者跑全场景后才能算推送，阶段 1、2 用「红色事件 + 现行周报误报」近似并在表里注明）；平局按第 6.2 节。每阶段只把赢家带到下一阶段（交互作用的风险写进 T11 的节里）。
- 同表另报：干净夜 z-SD（目标 ≈ 1.1，只报告不作约束）、逐人红色事件率 P90、φ̂ 相对真 φ 的偏差、实际 ARL0 中位。

**测试清单**（约 18）
- `Qn：已知样本对拍 R robustbase::Qn 的参考值（手算表，n = 5、10、31、61）`
- `Qn：常数序列 → nil；单个离群值影响有界`
- `干净窗：剔除标签、急性激活与校准夜；< 30 → 退回 MAD`
- `下限：刻度低于下限时 z 用下限`
- `相邻对：不相邻的夜不配对（拼接序列的 φ 与相邻对不同）`
- `相邻对：收缩公式与边界；< 10 对 → 0.4`
- `块自助：同种子逐位相同；块长均值 ≈ 7`
- `块自助：iid 残差上的 h 与单位方差 AR(1)(φ = 0) 的 h 相差 < 5%`
- `经验方差：残差 SD 1.35 时 h 高于单位方差时`
- `R1 补喂：次夜未确认 → S 按两步递推；确认 → 丢弃`
- `R1 补喂：逐日推进 = 全量重放（待补残差跨检查点）`
- `z 基判据：SpO₂ 下降 0.6 点但 z > −1.5 → 不算变差`
- `门变体：只有皮温 z ≥ 2 且 RR z < 1 的三夜 → 门关`
- `AcuteTuning.production：V₀ 输出与快照逐位相同（合成行）`
- `AcuteTuning.production：实验室 smoke 人群逐夜相同`
- `实验室按变体整段重跑（不是离线重算）`
- `AE 表三阶段的行数与预注册网格一致`
- `AE 表「现行」行与第 15 节的现行值相同`

**回放实验室验证**：本任务产出 AE 表（full 调参种子），写进 `docs/replay-results.md` 第 16 节（「A3 变体网格，引擎默认未改」）。**lr-inspect**：第 9 节「急性刻度诊断」（现行与各入围变体下：逐通道干净夜 z-SD、z ≥ 2 夜占比、相邻对 vs 拼接的 φ̂）——实机第 26 项只记比例。版本：不升。

**变异验证**
1. `AcuteTuning.production` 的刻度误设为 Qn → 「逐位相同」两条红。
2. 相邻对判据改成「残差序列里相邻」→ 「不相邻的夜不配对」红。

**提交信息**：`feat(acute): 急性层变体注入口（Qn 干净窗刻度、逐通道下限、相邻对 φ 收缩、经验方差与块自助校准、未确认 R1 补喂、z 基睡眠判据、皮温门）与实验室三阶段预注册网格（生产默认逐位不变）`

---

### Task 11：采纳 A3（ModelEngine 升版）★ 风险名单

**目标**：按 T10 的预注册选出的组合设为 `AcuteTuning.production`，生产引擎重跑（full + holdout）复核；达不到硬预算就**不采纳**。

**Files**
- `Sources/ModelEngine/`：`EngineParameters+AcuteScale.swift`（生产值）、`AcuteTuning.swift`（`production` 指向赢家）、`ModelEngine.swift`（升版）、`EngineParameters+Detection.swift`（R1 的 SpO₂ / REM 常量若被取代则标弃用并注明）
- `Sources/EngineReplayLab/`：常驻测试钉住「生产 = 所采纳变体」逐夜一致
- `Sources/InspectCore/`：第 9 节切到生产值
- `docs/replay-results.md`：第 17 节（生产引擎 V₀+k，full 与 holdout）
- 规格：7.1 基线、确认层、R1；15 参数表（附录 A）

**Interfaces**：Consumes T10 全部；Produces：无新类型（`AcuteTuning.production` 换值）。

**规则**
- 采纳条件（预注册，第 6.2 节）：调参种子上红色事件 ≤ 3.00、感染检出 ≥ 现行、无意义推送 ≤ 6.0、长期 ≤ 2、行为 ≤ 4；留出种子上红色 ≤ 3.15、感染检出 ≥ 现行 − 2 个百分点、推送 ≤ 6.0。
- 生产引擎整段重跑结果须与 AE 表赢家行逐夜一致（红色夜、黄簇）；长期层与周报允许有二阶差（冻结上限的连锁），在节里写出差值。
- 不达标：本任务不合入数值，只合入「为什么」的节与风险名单审查材料；A3 的其余部件（如只采纳门变体）是否单独进，由审查裁定——**不许**在审查前自行缩小组合。
- 女性皮温下限、R2、R3、R4 不动（审计第二节「不要改」）。

**测试清单**（约 16）
- `新版本在「急性层未激活」的输入上与 V₀ 逐位相同（前 8 周）`
- `新版本在只有 DLM 相关的输出（features、band）上与 V₀ 逐位相同（刻度不进 DLM）`
- `校准：同一残差序列 φ̃ 与 h 的黄金值（手算）`
- `R1 补喂的黄金序列（两夜、三夜、跨缺失）`
- `检查点跨版本只全量一次`
- `实验室：生产 = 采纳变体，逐夜对拍（smoke）`
- `EngineService：升版后首次运行全量重放、之后增量`
- 其余 9 条：各部件在生产值下的边界（Qn 退回、下限生效、门变体、z 基判据）与 `engineRun` JSON 旧键兼容

**回放实验室验证**
- 场景：全部现有场景 + T1、T2 新增（`.altitudeTrips`、`.whoopStep`），full 与 holdout。
- 预算：红 ≤ 3.00（holdout ≤ 3.15）、推送 ≤ 6.0、长期 ≤ 2、行为 ≤ 4、感染检出 ≥ 现行（holdout − 2）。另报：男 / 女有记录 / 女无记录的红色与检出（V 表）、干净夜 z-SD、逐人红色事件率 P90。
- **lr-inspect**：第 9 节（实机第 26 项：逐通道干净夜 z-SD、z ≥ 2 夜占比，新旧版本的红色夜数之比）。
- 版本：ModelEngine V₀ → V₀+1（若先于 T14 合入）。

**变异验证**：把生产值的 RHR 下限改为 0 → 「生产 = 采纳变体逐夜对拍」红。

**提交信息**：`feat(acute): 采纳 A3——Qn 干净窗刻度与逐通道下限、相邻对 φ 向 0.4 收缩、<经验方差 / 块自助>校准、未确认 R1 补喂、z 基睡眠判据<、皮温门>（ModelEngine V₀+k；回放第 17 节，调参与留出种子均达硬预算）`

---

### Task 12：月经周期——黄体窗、门控、相位偏移、回归 Fourier、锚点续跑 ★ 风险名单

> **实现状态（车道 C 的 T12 分支 `p7-menstrual`，2026-09-25；裁定 R-P7-M1…M11）**：全部部件已实现并测过（相位、Q2 未获批的门控、偏移、回归 Fourier、锚点续跑、实验室 V 表网格、lr-inspect 第 10 节）；预注册选择没有可行格（全人群红色与激素避孕组精确率），**不采纳**，`MenstrualTuning.production` 维持 `.legacy`、`ModelEngine` 不升版（R-P7-M10），停在风险名单审查。生殖区间不读（R-P7-G1），以后接来源只改 `App/ReproductiveStatusWiring.swift`（R-P7-M3）。

**目标**：审计第 3 项；缺陷 6、10、12（R-P7-17 … R-P7-21）。

**Files**
- `Sources/ModelEngine/`：`MenstrualAnchor.swift`（预测下次、往回数、未知、门控区间）、`MenstrualPhase.swift`、`CycleModel.swift`、`PhaseOffsets.swift`（新）、`EngineParameters+Menstrual.swift`（新）、`StateBlock.swift`（`fourier` 改回归形式；旧形式保留为解码兼容的 case、生产不再构造）、`DiscountDLM.swift`（F 由相位给）、`CovariateBuilder.swift`（`anchoredMenstrualPhase` 用新相位；未知 → nil）、`RobustBaseline.swift`（黄体夜扣偏移的变体、分层窗变体）、`AcuteTuning.swift`（`menstrual: MenstrualHandling`）、`FeatureModelSpecs.swift`、`EngineSnapshot.swift`（锚点带门控区间与偏移估计）、`ModelEngine.swift`（升版）
- `Sources/Ingestion/`：`EngineService.swift`（锚点变化 → 找最早受影响的夜 → 从 ≤ 它的检查点续跑；删去 `.advance` 路径「锚点变化不重放」的例外与注释）、`ContextLabelSequencer.swift`（LUTEAL 用新相位）、`EngineCheckpointPolicy.swift`、`UserProfileBuilder.swift`（周期长 = 已登记周期的中位，≥ 3 个）
- `App/AppEnvironment.swift`（`anchorProvider(for:)`：回看 180 → 400 天；并读 T4 的生殖区间）
- `Sources/EngineReplayLab/`：`MenstrualVariant.swift`（新）、V 表变体行
- 测试：`Tests/ModelEngineTests/`（`MenstrualAnchorTests`、`PhaseOffsetsTests`、`FourierRegressionTests`）、`Tests/IngestionTests/`（`AnchorResumeTests`）、`Tests/EngineReplayLabTests/`

**Interfaces**

Consumes：T1 的 Bull 人群与晚登记、T4 的 `ReproductiveStatusInterval`、`HealthKitSource.menstrualPeriodStarts`、`EngineCheckpoint`、`FeatureRowDigest`、`BaselineOptions.stratifyByLuteal`、`EngineParameters.AcuteRules.contextLabels`。

Produces：
```swift
public enum MenstrualPhase: Sendable, Equatable, Codable { case follicular(day: Int), luteal(daysToNext: Int), unknown(UnknownReason), suppressed(ReproductiveGate) }
public enum ReproductiveGate: String, Sendable, Codable { case hormonalContraception, irregularIntrauterine, pregnancy, lactation, postpartum }
public struct CycleModel: Sendable, Equatable, Codable {
    public let periodStarts: [Date], loggedCycleLengths: [Double], medianCycleLength: Double?, gates: [ReproductiveStatusInterval]
    public func phase(at: Date) -> MenstrualPhase
    public func phaseAngle(at: Date) -> Double?      // 回归 Fourier 用；未知 / 抑制 nil
}
public struct PhaseOffsets: Sendable, Equatable, Codable {
    public let sleepRHR: Double, skinTemp: Double, respiratoryRate: Double, lnRMSSD: Double, cyclesUsed: Int
    public static func estimate(rows: [FeatureRow], phases: [MenstrualPhase], through t: Int) -> PhaseOffsets
}
public enum MenstrualHandling: Sendable, Equatable { case stratifiedR0 /* 现行 */, stratifiedNoR0, offsetNoR0, offsetR0 }
extension EngineService { /* 内部：earliestAffectedDay(old: CycleModel?, new: CycleModel, rows:) -> Int? */ }
```

**规则**
- 相位（R-P7-17）：黄体 = [预测下次 − 13, 预测下次)；超期 1–7 天仍黄体；> 7 天、或最近一次开始 > 60 天、或周期长未知 → `unknown`；门控区间内 → `suppressed`（R-P7-18：激素避孕五类；宫内节育器且已登记周期 < 3 个或周期长 CV ≥ 20%；妊娠、哺乳与其后 12 周）。
- 门控的下游：`suppressed` / `unknown` 的夜不打 LUTEAL、回归 Fourier 该夜 F = 0、不扣偏移；妊娠 / 哺乳 / 产后区间内 sleepRHR 与 ln rMSSD 的长期层不评估（`LongTermChangeTest` 前置条件）、身体年龄 RHR 项标灰（`AgeInputsBuilder` 读同一门控，`dataNotes` 记一条）。
- 偏移（R-P7-19）：每人按已完成周期估「黄体中位 − 卵泡中位」（每通道），向人群先验收缩 n₀ = 2 个周期；< 1 个完整周期用先验；只在 `offset*` 变体下使用；黄体夜的基线值与当夜值都先扣偏移（位置与刻度都在扣后的值上算）。
- 回归 Fourier（R-P7-20）：`StateBlock.fourier(harmonics:period:discount:)` 的观测向量改为 [cos(jφ_t), sin(jφ_t)]、演化 = 单位阵；φ_t = `phaseAngle`；nil → 该块 F = 0（先验只折扣不学）。所有女性序列数值会变 → 升版全量。
- 续跑（R-P7-21）：`EngineService` 每次运行比较新旧 `CycleModel`：最早受影响的夜 = 两者相位不同的第一夜（含门控变化）；从 ≤ 它的最近检查点续跑；没有 → 全量。检查点复用条件里的 `saved.anchor == anchor` 改为「≤ 最早受影响夜的检查点」。
- **预注册选择（V 表，full 调参种子）**：候选 = `MenstrualHandling` 四种（都在新相位与回归 Fourier 之上）+ 现行（旧相位、旧 Fourier、`stratifiedR0`）作对照。目标：有记录女性的感染检出最大；约束：全人群红色 ≤ 3.00、有记录女性的红色 ≤ 男性红色、无意义推送 ≤ 6.0、全人群感染检出 ≥ T11 之后的值、激素避孕组 LUTEAL 误标（精确率）≥ 0.9；平局取 `stratifiedR0`（改动最少）。holdout 确认同第 6.2 节。
- 可选的皮温再锚定（审计「可用 WHOOP 皮温升温重新锚定」）：本任务**不做**，写进附录 B 的推迟项（皮温同时受热夜与感染影响，需要先有 V 表的真值对照再议）。

**测试清单**（约 26）
- 相位：`按时开始的周期：黄体 = 下次前 13 天`、`周期拉长 5 天（卵泡延长）：黄体仍是下次前 13 天，不绕回卵泡`（缺陷 6）、`超期 3 天 → 黄体`、`超期 8 天 → unknown`、`最近一次开始 61 天前 → unknown`（旧外推 180 天）、`已登记周期 < 3 → 用档案周期长`、`周期长取已登记周期中位`
- 门控：`口服避孕区间内 → suppressed，无 LUTEAL`、`宫内节育器 + 规律周期 → 照常建`、`宫内节育器 + 周期 CV 25% → suppressed`、`妊娠区间及其后 12 周 → suppressed、长期层 RHR / HRV 不评估`、`门控区间外恢复`
- 偏移：`三个周期的稳健差`、`向先验收缩（n₀ = 2）`、`扣偏移后黄体夜的 z 不再系统性偏高（合成序列）`
- Fourier：`回归形式的 F 与相位对拍`、`相位未知的夜 F = 0、状态只折扣`、`男性档案不建 Fourier（不变）`
- 续跑：`晚 3 天登记一次开始 → 从受影响夜之前的检查点续跑，结果 = 全量重放`（缺陷 10）、`门控区间新增 → 同上`、`锚点不变 → 不重放`、`没有更早检查点 → 全量`
- 版本：`男性档案的全部输出与上一版逐位相同`、`无经期记录的女性（没有锚点）逐位相同`
- 实验室：`V 表四种处理各一行、现行对照一行`、`生产 = 采纳处理，逐夜对拍（smoke）`

**回放实验室验证**
- 场景：全部 + 晚登记与避孕人群（T1），full 与 holdout；V 表按性别 × 记录状态 × 相位。
- 预算：同 T11 的硬预算；另：有记录女性的红色 ≤ 男性、避孕组 LUTEAL 精确率 ≥ 0.9。
- **lr-inspect**：第 10 节「周期相位与门控」（有女性用户数据时；实机第 27 项只记比例：黄体 / 卵泡 / 未知 / 抑制的夜占比、超期天数分布、续跑次数）。
- 版本：ModelEngine +1（按合入顺序）。

**变异验证**
1. 相位恢复取模 → 「周期拉长 5 天不绕回」红。
2. 续跑的最早受影响夜 +1（晚一夜）→ 「续跑 = 全量」红。

**提交信息**：`fix(menstrual): 黄体窗从预测下次往回数且超期变未知、激素避孕 / 妊娠 / 哺乳门控、<相位偏移 / 分层>代替 R0 放大、锚定的回归 Fourier、锚点变化从检查点续跑（ModelEngine +1，裁定 R-P7-17…21，审计第 3 项，缺陷 6、10、12）`

**第二次预注册（2026-09-26 云端，先于任何这张网格的回放；裁定 R-P7-M13，owner 的授权见 R-P7-M12「T34 之后另写预注册」）**

背景：第一次预注册（R-P7-M8）的候选 M1–M4 读不到避孕，「激素避孕组 LUTEAL 精确率」结构上必然不成立（R-P7-M9、M10、M12）。T34 让生产读得到健康 app 里记的避孕、妊娠、
哺乳（只在锚定规则下读），所以这一次的候选是**读得到的样子**。第 21 节两组种子上 Q1–Q4 的数字已经看过，**不再用这两组种子选或确认**。

- **候选**：Q1–Q4 = 新相位 × `MenstrualHandling` 四种（stratifiedR0 / stratifiedNoR0 / offsetNoR0 / offsetR0），生殖区间按下面的「健康 app 记录」读到；对照 V0 = 同一组种子上的现行生产（`.legacy`）。
- **实验室的读取模型（新，产品假设，弱）**：记经期的激素避孕者与宫内节育器使用者，每人以概率 p 在健康 app 记了避孕方式（按人独立抽，新的种子流
  `ReplaySeed.Stream.contraceptionLogging`，不动已有的流）：记了 → 一段从头到尾的区间（激素避孕记为口服，宫内节育器记为宫内节育器）；没记 → 读到了、没有区间
  （`.available([])`，按自然周期的规则）。自然周期的女性 → `.available([])`。不记经期的女性照旧没有周期模型。实验室人群没有妊娠与哺乳，那两类门控只有单元测试。
  p 不知道真实值，所以**两档都要过**：p = 0.5（选择用）与 p = 1.0（上限）。
- **种子（从没跑过的）**：选择 20261004、20261005、20261006（每种子 40 人，人群构成同 `full`）；确认 20261007、20261008、20261009（同构成）。
- **目标**（选择种子、p = 0.5）：有记录女性（自然周期与宫内节育器，记没记避孕方式都算）的感染检出最大。
- **约束**（选择种子，p = 0.5 与 p = 1.0 **都**要过；未取整的点估计，R-P7-C5；对照同一组种子与同一 p 下的 V0）：
  (i) 全人群红色 ≤ max(3.00, V0)；(ii) 有记录女性红色 ≤ 男性；(iii) 无意义推送 ≤ 6.0；(iv) 全人群感染检出 ≥ V0；
  (v) **记了避孕方式**的激素避孕者 LUTEAL 精确率 ≥ 0.9（这一群一夜 LUTEAL 都没有算过——门控本来就该让它为 0）；
  (vi) **没记避孕方式**的激素避孕者 LUTEAL 夜数 ≤ V0 同一群的（引擎读不到的人不比现行更差）；(vii) 激素避孕者（记没记合计）红色 ≤ 男性。
- **平局**：同 R-P7-M8——目标差 < 0.5 个百分点为并列，依次取改动更少（扣偏移、LUTEAL 移出 R0 各算一处）、全人群红色更低、网格序更小。没有可行格 → 不采纳，生产留 `.legacy`（T34 的读取随之不生效）。
- **确认**（确认种子，p = 0.5 与 p = 1.0 都要）：选中的格红色 ≤ max(3.15, V0)、感染检出 ≥ V0 − 1 个百分点、推送 ≤ 6.0、长期 ≤ 2、DLM 失效 0，且 (v)(vi)(vii) 成立 → 采纳：
  `MenstrualTuning.production` 改为锚定规则 + 选中的处理，`ModelEngine` +1，T34 的申请与读取随之生效（`ReproductiveStatusWiring.isActive`）；否则不采纳。
- **表**：回放第 21 节新子节 21.Q（标记 `replay-results-p7-12-q`，与 21.G 分开）：两组种子 × 两档 p 各一张预算表（全部格，不只列赢家）、V 表按「记录状态 × 真实相位」且激素避孕分「记了 / 没记避孕方式」两行，写明「预注册于计划 T12 第二次预注册（R-P7-M13），未改动」。
- **实验室要加的**（下一个 agent 做，纯逻辑包）：`MenstrualVariant.StatusSource.healthRecords(share:)`、新种子流、两组新种子的预设、V 表激素避孕分两行与 LUTEAL 夜数、CLI `--menstrual-grid-2`
  （跑两组种子 × 两档 p × V0 + Q1–Q4，写 21.Q）。第一次预注册的 `--menstrual-grid`（21.G）保留为记录，不再重跑。

---

### Task 13：白天零步心率只确认通道（C3；达标才采纳）

**目标**：审计第 11 项、缺陷 18（R-P7-38）。先作为辅助通道**输出**（不参与任何决定），再按预注册看门的第三通道能不能进。

**Files**
- `Sources/ModelEngine/`：`FeatureRow.swift`（`precedingDaytimeZeroStepHR: Double?`，与 `precedingDaytimeStrain` 同一配对）、`AuxiliaryChannel.swift`（`daytimeRestingHeartRate`）、`RobustBaseline.swift`（辅助基线）、`AcuteTuning.swift`（`gate: .withDaytimeHeartRate(z:)`）、`EngineRunner.swift`（门的第三通道，变体下）
- `Sources/Ingestion/`：`FeatureRowBuilder.swift`、`FeatureRowDigest.swift`（域升一版）
- `Sources/EngineReplayLab/`：X 表变体行
- 测试

**规则**
- 行 t 的白天值 = 夜 t 之前那个白天（上一周期白天窗）的零步心率（T4）；门在夜 t 查行 t 与行 t−1 的白天值（即夜前的 t−1、t−2 白天），滞后基线同 t−21…t−7、刻度同 T11 的生产刻度，下限 1.5 bpm。
- 只确认：只作为次要通道门的第三个 OR 通道；不进 R2、R1、CUSUM 残差、黄；不单独报红。
- **不采纳时**：辅助 z 仍输出（`baselineAuxiliaryZ[.daytimeRestingHeartRate]`），只供 T21 作「有点不对劲」的一个通道；决定逐位不变 → 不升 ModelEngine 版本，只升 `FeatureRowDigest` 域（行变了，全量一次）。
- **预注册采纳条件**（X 表，full）：门加第三通道后感染检出 ≥ T11 / T12 之后的值 + 2 个百分点，且红色 ≤ 3.00、推送 ≤ 6.0；「手表不记心率」人群单列（他们应与不采纳时逐位相同）；holdout 确认。达标 → 采纳并升 ModelEngine。

**测试清单**（约 12）
- `行 t 的白天值取上一周期白天窗（与 precedingDaytimeStrain 同配对）`
- `占位行（没戴 WHOOP 的夜）之后：白天值 nil（规格 4.4 不插值）`
- `辅助基线：有效天 < 10 → 无 z`
- `门第三通道：只有白天 z ≥ 2、RR / 皮温都不够 → 门开（变体下）`
- `门第三通道：当夜之后的白天（饮酒次日）不参与`
- `不采纳：决定与上一版逐位相同、只多辅助 z 输出`
- `FeatureRowDigest 域升一版、旧检查点失配全量一次`
- `手表不记心率的用户：采纳与否逐位相同`
- 其余 4 条：变体注入、实验室 X 表行、`engineRun` 旧 JSON 解码、增量 = 全量

**回放实验室验证**：场景：空假设、急性注入（含前驱与宿醉模型）、full 与 holdout；预算同 T11；另报饮酒多夜的红色富集倍数（F 表那一行）是否上升。**lr-inspect**：第 11 节（实机第 29 项：零步心率可用天数占比、辅助 z 的 SD）。版本：采纳则 ModelEngine +1，否则只升摘要域。

**执行口径（2026-10-02 云端补，裁定 R-P7-H10；先于任何 T13 回放提交）**：
- 候选只有一个：生产（T11 的 4-01，`AcuteTuning.production`）的门加第三个 OR 通道——行 t 或行 t − 1 的夜前白天零步心率辅助 z ≥ 2（`AcuteTuning.daytimeHeartRateGateVariant`）；
  辅助 z 与急性四通道同一滞后窗（t − 21…t − 7 的可用夜）与同一刻度来源，分母不低于 1.5 bpm；当夜不是检测器可用夜时没有 z（与急性通道同一口径）。不进 R2、R1（R1 的 z 基判据只看 SpO₂ 与 REM）、CUSUM 残差、黄。
- 夜前白天值 = 上一行周期的 Apple 日聚合 `zeroStepHeartRate`（白天窗是单个清醒日时才取；上一行是占位行为 nil）；行摘要只在有值时追加，没有它的行字节不变——所以不升 `FeatureRowDigest` 的域
 （计划原文的「域升一版」改为这一做法：有白天值的用户的行自然变、检查点失配全量一次，WHOOP 单持的不必重放）。
- X2 表（`--daytime-gate`，第 33 节，标记 `replay-results-p7-13` / `-holdout`）：生产与变体各整段重跑空跑与急性注入；人群按「空跑的行里有没有夜前白天值」分两组单列，另给全人群。
- 采纳（全人群、未取整的点估计）：调参种子上变体的感染检出 ≥ 生产 + 2 个百分点、红色 ≤ 3.00 / 激活人年、推送 ≤ 6.0 / 人年、没有白天值的用户与生产红色逐日相同；
  留出种子上同四条（红色 ≤ 3.15，沿用 T11 的留出口径）。两组都过 → 采纳（`AcuteTuning.production` 的门改成变体，ModelEngine +1）；否则不采纳，辅助 z 只输出
  （`DailyEngineOutput.baselineAuxiliaryZ`，给「有点不对劲」与详情层）。
- X3（只报告）：有夜前白天值的行占比、空跑白天 z 的 SD、感染簇首夜或前一夜白天 z ≥ 2 的簇占比、饮酒次日白天 z ≥ 2 的占比。

**变异验证**：门取「夜后」的白天 → 「饮酒次日不参与」红。

**提交信息**：`feat(acute): 白天零步心率作辅助通道（只确认不触发）<并进入次要通道门 / 未达预注册条件、只输出>（裁定 R-P7-38，审计第 11 项，缺陷 18）`

---

### Task 14：协变量缺失的高斯边缘化（A6）

**目标**：缺陷 9（R-P7-23）：任一协变量缺失不再整条丢掉 HRV / 睡眠 RHR 的观测。

**Files**
- `Sources/ModelEngine/`：`Regressors.swift`（`values: [Double?]`、每列的经验均值与方差、`isEstablished`）、`CovariateBuilder.swift`（逐列给值与矩；统计量未建立时仍整体 nil）、`FeatureFilter.swift`（R-6-1 分支改为边缘化）、`DiscountDLM.swift`（观测方差加项）、`EngineParameters+FeatureFilter.swift`、`ModelEngine.swift`（升版）
- 测试：`Tests/ModelEngineTests/CovariateMarginalizationTests.swift`

**Interfaces**
```swift
public struct Regressors: Sendable, Equatable {
    public let values: [Double?]                  // 列：z(strain_{t−1})、z(TST_t)、bedtimeShift_t
    public let columnMeans: [Double]              // z 化列为 0；入睡偏移为近 28 夜均值
    public let columnVariances: [Double]          // z 化列为 1；入睡偏移为近 28 夜方差
    public let isEstablished: Bool                // 三列的历史统计量都已建立（各 ≥ 14 个值）
    public let indicator: Double; public let phase: Double?
}
```

**规则**
- 统计量未建立（冷启动前约 14 夜）→ 与现行相同，整条不入滤波（规格 5.6「只累积」）。
- 已建立、某列当夜缺（前一白天是占位行、TST 缺、入睡缺）→ F_j = 该列均值；观测方差 V′ = V + Σ_缺 Var(x_j)·(a_j² + R_jj)（a、R 为该步折扣后先验的均值与协方差）；更新掩码 = 水平 + 已知列的 β（缺列的 β 只经协方差联动）；Student-t 稳健权重照常。
- 全缺（三列都缺）且已建立 → 同上（等于只用水平更新、方差加大），不再跳过。
- 长期层专用趋势滤波器共用 `FeatureFilter.step`，同一规则自动生效。

**测试清单**（约 12）
- `统计量未建立 → UpdateMask.none（与现行逐位相同）`
- `全部齐全 → 与现行逐位相同`
- `缺 strain：F = 0、V′ 加 (a² + R)，水平照常更新`
- `缺入睡偏移：F = 28 夜均值`
- `边缘化后的一步预测方差 ≥ 不缺时（单调）`
- `β 的方差只经协方差变化；Joseph 形式下协方差正定（数百步）`
- `占位行之后的那一夜：现在入滤波（缺陷 9 的原场景）`
- `趋势滤波器同样生效`
- `增量 = 全量；检查点跨版本全量一次`
- 其余 3 条：`Regressors` 编码兼容、`FeatureStateGuard` 在边缘化步上照常、观测方差学习（δ_v）照常

**回放实验室验证**
- 场景：全部（full + holdout）。
- 预注册验收：长期层空跑 ≤ 现行 + 0.05 / 人年；O 表 DLM 失效 0；缓慢 RHR 上升与 ln rMSSD 下降的长期检出 ≥ 现行 − 2 个百分点；红色、黄、行为层逐夜相同（急性不读 DLM；冻结信号不变）——若红色有差，说明 DLM 泄漏进了急性，停下查。另报：入滤波的 HRV / RHR 夜数增加的比例。
- **lr-inspect**：第 3 节加「因协变量缺失而被边缘化的夜占比」。
- 版本：ModelEngine +1。

**变异验证**：V′ 不加方差项 → 「一步预测方差单调」红。

**提交信息**：`fix(dlm): 协变量缺失改为高斯边缘化——冷启动外不再整条丢掉 HRV / 睡眠 RHR 观测（ModelEngine +1，裁定 R-P7-23，缺陷 9）`

---

### Task 15：标签——高原、夏令时、身体不适（基线保护）

**目标**：C2、B3 的基线保护（R-P7-24、R-P7-25）；「常见的日常原因」文案加高原。

**Files**
- `Sources/VitalsCore/`：`ContextLabel.swift`（`altitude`、`clockShift`、`feelingUnwell` 与两个谓词的表态）、`ContextLabeler.swift`（`clockShift`：时区偏移变化恰为 ±3600 s）、`UserStateTag.swift`（新）
- `Sources/Ingestion/`：`ContextLabelSequencer.swift`（ALTITUDE：调 `RobustBaseline.assess` 取 SpO₂ 辅助基线与 RHR z；FEELING_UNWELL 来自标签）、`EngineService.swift`（标签或事后改标让某行摘要变 → 从 ≤ 该行的检查点续跑，复用 T12 的机制）
- `Sources/ModelEngine/`：`EngineParameters+Labels.swift`（新：每标签的 R0 倍数表、剔除集）、`AcuteRuleEngine.swift`（R0 倍数取当夜标签里最大的）、`EngineParameters+Baseline.swift`（剔除集加 `altitude`、`feelingUnwell`）、`FeatureFilter.swift`（`feelingUnwell` 同 `transientImmune` 的掩码）、`SWCStep.swift`（带的剔除集加 `feelingUnwell`、`altitude`）、`ModelEngine.swift`（升版）
- `Sources/AppCore/`：`UserStateTagService.swift`（新：开始 / 结束 / 删除 → `userStateTag` 事件）、`JournalImport`（`.sick = yes` → `UserStateTag(source: .importedJournal)`）、`NotificationGuards`（`userMarkedUnwell`）、`AcutePushPolicy`（事件起于标签期内则整件不推）、`NotificationCopy`（常见日常原因列表加「高原 / high altitude」）
- `Sources/EngineReplayLab/`：W 表变体行、Y 表的基线保护列
- 测试

**Interfaces**
```swift
public enum UserStateKind: String, Sendable, Codable { case feelingUnwell }
public enum UserStateSource: String, Sendable, Codable { case userTag, importedJournal }
extension EngineParameters { public enum Labels {
    public static let thresholdMultipliers: [ContextLabel: Double]    // travel/training/late/weekend/luteal/altitude 1.5；clockShift 1.25
    public static let altitudeSpO2Drop: Double; static let altitudeConsecutiveNights: Int; static let altitudeRHRZ: Double
    public static let clockShiftNights: Int                           // 3
} }
public actor UserStateTagService { public func begin(kind: UserStateKind, on: Date) async; public func end(id: String, on: Date) async; public func remove(id: String) async; public func tags() async -> [UserStateTag] }
```

**规则**
- ALTITUDE（R-P7-24）：候选网格（预注册）SpO₂ 降幅 {3, 4} 点 × 连续 {2, 3} 夜 × RHR z {≥ 1, ≥ 0.5}；满足的连续段从第一夜起全部打标签（事后改标第一夜 → 续跑），到 SpO₂ 降幅 < 1.5 点后再 1 夜结束；按 R0（×1.5、不单独触发），排出基线、校准、SWC 带与水平更新。SpO₂ 缺失的夜不判（不打）。
- CLOCK_SHIFT：偏移变化恰为 ±1 h 的周期起 3 夜，R0 ×1.25；不排出基线（轻度）；与 TRAVEL（≥ 2 h）互斥。
- FEELING_UNWELL（R-P7-25）：标签覆盖的夜；进行中的标签 14 天自动收（防忘关）；排出滞后基线、校准残差、SWC 带；长期层与 β 按缺失；急性规则照常评估；推送：标签期内的红夜不推，起于标签期内的整个红事件不推（7 天链）。
- 良性原因句（规格 7.1 文案）加「高原」；「身体不适」相关句不含 sick / ill / illness（禁用表测试）。

**测试清单**（约 22）
- ALTITUDE：`连续 2 夜 SpO₂ 降 3.5 且 RHR z 1.2 → 两夜都打`、`只 1 夜 → 不打`、`SpO₂ 缺 → 不打`、`回落后再 1 夜结束`、`第一夜事后改标 → 续跑 = 全量`、`R0 ×1.5 且不单独触发`、`排出基线`
- CLOCK_SHIFT：`+1 h → 3 夜、×1.25`、`+2 h → TRAVEL 不是 CLOCK_SHIFT`、`不排出基线`
- 倍数：`同夜 LATE 与 CLOCK_SHIFT → 取 1.5`
- FEELING_UNWELL：`标签夜排出基线与 SWC 带`、`长期层视为缺失、β 不更新`、`急性规则照常出黄`、`进行中 14 天自动收`、`事后补标 → 续跑 = 全量`、`导入 journal sick = yes → 同一标签`、`标签期内红夜不推、起于标签期的事件整件不推`
- 文案：`常见日常原因含高原（两种语言）`、`「身体不适」句过禁用表`
- 版本：`无新标签的行逐位相同`、`ContextLabel 旧 rawValue 不变、谓词表态穷举`

**回放实验室验证**
- 场景：空假设、`.altitudeTrips`、夏令时人群、急性注入（含不适标签行为），full 与 holdout。
- 预注册：ALTITUDE 网格的目标 = 高原段内红色事件减少最多；约束 = 空跑误标段 ≤ 0.5 / 人年、全人群感染检出 ≥ 现行 − 1 个百分点、红 ≤ 3.00、推送 ≤ 6.0；平局取阈值更严的。FEELING_UNWELL：M 表同式的「簇末后第 2 周基线残留」在打了标签的簇上 ≤ 未打标签的一半（只报告，不作采纳条件——标签是用户输入，不是可调参数）。
- **lr-inspect**：第 3 节标签列出现新三类；实机第 30 项记 ALTITUDE / CLOCK_SHIFT / FEELING_UNWELL 的夜占比。
- 版本：ModelEngine +1。

- **执行口径（2026-09-26 云端补，先于任何 T15 回放提交；裁定 R-P7-H8）**：
  - **SpO₂ 降幅**：d_t = 当夜 SpO₂ 的滞后稳健基线中心（`RobustBaseline.assess` 对 SpO₂ 的辅助基线，与急性层同一窗与同一剔除集）− 当夜 SpO₂；基线不可用或当夜没有 SpO₂
    的行**不可判**。RHR z = 急性层当夜的睡眠 RHR 基线 z（同一个 `RobustBaseline`）；缺它的行也不可判。
    （实现时的澄清，2026-09-26、仍先于任何 T15 回放：判定在引擎之前跑，刻度与下限取 `AcuteTuning.production`，但急性激活日集合取空——
    拿不到引擎状态；档案选项取 `BaselineOptions.forProfile`。见 `Ingestion/AltitudeDetector`。）
  - **合格夜**：可判且 d_t ≥ D 且 RHR z ≥ R。**起段**：连续 K 个可判行都合格（不可判的行跳过、不打断也不计数）→ 从这 K 行的第一行起打 ALTITUDE；
    **续段**：之后每个可判行只看 d_t ≥ 1.5 点（不再要求 RHR z）；第一次 d_t < 1.5 的那一行**仍打**（「回落后再 1 夜」），其后结束；不可判的行在段内不打、不结束段。
    一段结束后，下一段要重新满足起段条件。
  - **与 TRAVEL 的关系**：同一行两个标签都可以有（跨时区的高原行）；倍数取当夜标签里最大的（都是 1.5）；剔除集取并集。
  - **网格（W2 表，8 格）**：D ∈ {3, 4} 点 × K ∈ {2, 3} 夜 × R ∈ {1, 0.5}；对照「现行」= 同一组种子上跑回放时的生产引擎（没有 ALTITUDE，其余 T15 的改动也没有）。
    每格都带着 CLOCK_SHIFT 与 FEELING_UNWELL 一起跑（两者是规则、不选格），另跑一行「只有 CLOCK_SHIFT 与 FEELING_UNWELL」（记作 T15₀），把 ALTITUDE 的作用与另两者分开。
  - **计数（WHOOP 口径，实时输出）**：实验室照 `EngineService` 续跑——事后给第一夜补标时从最早受影响行之前的检查点重算，但**已经发生的推送不撤回**：
    轨迹记实时输出，之后的状态用重算的（与 T12 的 R-P7-M8 同一做法）。目标与约束都按实时输出数。
    - 目标 = 高原段（`.altitudeTrips` 场景，跨时区与不跨时区合并）的「红色事件 / 100 段」，按第 16.W 表口径（窗 = 段首到段尾 + 2 夜、7 天合并、按窗内开始计），越低越好；
      另报 ALTITUDE 的灵敏度（段内第 2 夜及之前打上的段占比）、段内打上的夜占比、黄簇 / 100 段。
    - 约束（调参种子 `--preset full`，按未取整的点估计，R-P7-C5）：(i) 空跑（没有高原行）里 ALTITUDE 起段的次数 ≤ 0.5 / 人年（人年 = 空跑全部引擎行 ÷ 365.25）；
      (ii) 急性注入的感染检出 ≥ 现行 − 1 个百分点；(iii) 空跑红色 ≤ 3.00 / 激活人年；(iv) 无意义推送 ≤ 6.0 / 人年；(v) 长期 ≤ 2、行为 ≤ 4 / 激活人年；(vi) DLM 失效 0。
    - 平局：目标相差 < 0.5 / 100 段为并列，依次取 D 大、K 大、R 大（阈值更严）。没有可行格 → 不采纳 ALTITUDE（`ContextLabelSequencer` 不打这个标签，其余照下）。
    - 留出（`--preset holdout`）：选中的格与 T15₀ 同时跑；该格 (i) ≤ 0.5 / 人年、感染检出 ≥ 现行 − 2 个百分点、红色 ≤ 3.15、推送 ≤ 6.0、长期 ≤ 2，且高原段红色 / 100 段低于留出上的现行 → 采纳；否则不采纳 ALTITUDE。
  - **CLOCK_SHIFT 与 FEELING_UNWELL 的采纳**（规则、不选格）：T15₀ 在两组种子上各自过第 6.2 节的预算（调参：红 ≤ 3.00、检出 ≥ 现行 − 1 个百分点、推送 ≤ 6.0、长期 ≤ 2、行为 ≤ 4；
    留出：红 ≤ 3.15、检出 ≥ 现行 − 2 个百分点，其余同）→ 采纳；不过则停在风险名单审查（不自行改规则）。W 表的夏令时两行与感染簇的「簇末后第 2 周基线残留」（打了标签 / 没打，只报告）并列在旁。
  - **身体不适标签的行为**用第 16.AA 表已有的实验室模型（空跑无效应标签 0.31 次 / 人年、感染簇被标 52%，阶段 7 Task 2 的产品假设），本任务不另设；它只影响「标签期内不推」的计数，不作任何参数的依据。
  - **Apple 口径**：Apple 夜的 SpO₂ 同样走这条规则（不另设阈），Apple 队列的复验归车道 I T37；SpO₂ 缺的 Apple 表（没有血氧）按不可判，永远不打 ALTITUDE。
  - 回放节号：第 31 节（标记 `replay-results-p7-15`），调参 31.1、留出 31.2；W2 表列全部 8 格与 T15₀、现行（不只列赢家），写明「预注册于计划 T15（R-P7-H8），未改动」。

- **生产接线（2026-10-02 云端，W3 的 Linux 预览判定之后；正式回放若结论不同就退回 `.legacy` 与 2.16.0）**：
  - 采纳 T15₀：`LabelSettings.production = .withoutAltitude`，ModelEngine 2.17.0（引擎规则不变，升版让已处理过的行按新标签重放一次）。ALTITUDE 不进生产。
  - 标签的来源：`userStateTag` 事件（`UserStateTagChange` 的 upsert / remove，按记录时刻折叠，`UserStateTagLedger`）加导入 journal 里「生病」答「是」的周期——
    不在导入时落事件，读的时候推出（`UserStateTagSources.importedJournal`：覆盖那个周期的夜与下一夜，id `journal.<周期号>`；计划只写「同一标签」，覆盖两夜是实现时定）。
  - 事后补标的续跑（计划的「事后补标 → 续跑 = 全量」）：`EngineService` 存上次用的标签（`_userStateTags`），不同就用旧标签再贴一遍、第一行标签不同的行并进 `changeRow`，
    理由 `userStateTagsChanged`（语义性）；进行中的标签按运行时刻收。
  - 推送：`AcutePushPolicy` 读引擎输出的标签——今夜带 FEELING_UNWELL 不推，事件第一个红夜带它整件不推；没有另设 `NotificationGuards.userMarkedUnwell`（标签已在输出里，口径只有一处）。
  - `UserStateTagService`（AppCore）按接口写了，返回值改为 `throws`（落库失败要让入口知道，同 `FeelCheckInService`）；没有视图，组合根等 UI。

**变异验证**：FEELING_UNWELL 不进基线剔除集 → 「标签夜排出基线」红；CLOCK_SHIFT 误判 ±2 h → 「+2 h 是 TRAVEL」红。

**提交信息**：`feat(labels): 高原、夏令时（轻度 R0）与用户「身体不适」标签——排出基线与长期层、标签期内不推负荷提醒、日常原因加高原（ModelEngine +1，裁定 R-P7-24、R-P7-25）`

---

### Task 16：坡度档滞回（持续带位置）与 C5 联合解读变体（AgeEngine 3.6.0）

**目标**：B2 的「只在明确、持续的变化后才换档」（R-P7-26）；C5 在实验室里评估、默认不改档（R-P7-27）。

**Files**
- `Sources/ModelEngine/`：`SustainedBandState.swift`（新）、`SWCState.swift`（带上它）、`SWCStep.swift`（算持续带）、`DailyEngineOutput.swift`（`sustainedBand: BandPosition?`，`decodeIfPresent`）、`EngineParameters+SustainedBand.swift`（新：m、n）、`RollingPersonalRange.swift`（新：纯函数，28 行滚动中位 ± 0.5 × SD、下限，供 C5 变体与 T20 的睡眠 RHR 范围共用）、`ModelEngine.swift`（升版）
- `Sources/AgeEngine/`：`StatusItem.swift`（`tier` 读 `sustainedBand`，nil 时退回 `band`，旧输出兼容）、`AgeEngine.swift`（3.6.0）
- `Sources/EngineReplayLab/`：`SlopeTierTally.swift`（Z 表：翻档次数、段长、进入延迟）、`TierPolicyVariant.swift`（新：滞回网格 + C5 两个变体）
- 测试

**Interfaces**
```swift
public struct SustainedBandState: Sendable, Equatable, Codable { public var current: BandPosition; public var pendingPosition: BandPosition?; public var pendingDays: Int }
public enum RollingPersonalRange { public static func range(values: [Double?], halfWidthSDMultiplier: Double, floor: Double, minimumCount: Int) -> (center: Double, range: ClosedRange<Double>)? }
```

**规则**
- 持续带：7 日均值越过带沿外 m × 半宽 → 候选位置；同一候选连续 n 个可评估日 → 换档；回带内要进入带沿内 m × 半宽、同样 n 日；不可评估日（7 日窗不足、带未建立）不推进也不清零；SWC 带重建日（硬件更换）清零为 `within`。急性（黄、红事件）不经滞回：`StatusItem` 直接 Recover（不变）。
- **预注册网格（Z 表，full 空假设 + 三个 HRV 注入）**：m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3}；(0, 1) = 现行。目标：翻档次数 / 激活人年最少；约束：(i) 缓慢下降 −0.12 爬坡期的 Care 占比 − 空跑 Care 占比 ≥ 现行差 − 1 个百分点；(ii) 爬坡期首次进入 Care 的延迟中位 ≤ 现行 + 3 天；(iii) Care 直接跳 Go 仍为 0；平局取更小的 m、n。
- C5 变体（只报告）：J1「近 7 天 ≥ 3 个 TRAINING 夜时 HRV 带上 + 睡眠 RHR 低于其范围 → Steady」；J2「HRV 带内 + 睡眠 RHR 高于其范围（`RollingPersonalRange`）连续 ≥ 3 夜 → Care」。J2 的预注册「可提请采纳」条件：缓慢 RHR 上升期 Care 占比比空跑多 ≥ 5 个百分点、空跑 Care 占比增加 ≤ 2 个百分点、holdout 确认；满足也只在收口闸提请 Roger 裁（改一眼画面的语义），不在本任务合入。J1 只报告（实验室没有「过度训练」真值）。

**测试清单**（约 16）
- `m = 0.2、n = 2：越沿 0.25 半宽一天 → 不换；两天 → 换`
- `回带内同样对称`
- `不可评估日不推进也不清零`
- `带重建日清零`
- `急性黄 → Recover 立即（不滞回）`
- `(m, n) = (0, 1) 与现行 band 逐日相同`
- `StatusItem：sustainedBand nil（旧输出）退回 band`
- `持续带进快照：检查点续跑 = 全量`
- `RollingPersonalRange：不足最少个数 → nil；下限生效`
- `Z 表：翻档次数的计数口径（手算序列）`
- `C5 变体在实验室离线计算、不改生产`
- 其余 5 条：`DailyEngineOutput` 旧 JSON 解码、AgeEngine 3.6.0 在 (0,1) 下逐位相同、P 表与 Z 表一致、`engineRun` 体积增量、`SlopeTierTally` 并行 = 串行

**回放实验室验证**
- 场景：空假设（全部口径）、缓慢 / 较快 HRV 下降、HRV 回升、缓慢 RHR 上升，full 与 holdout。
- 预算：不影响红色、长期、行为（持续带只进档位）——测试钉住这三层逐夜相同；Z 表与 P 表更新。
- **lr-inspect**：第 3 节加「持续带」列与翻档次数；实机第 30 项（与 19 项合并看）：翻档次数 / 月、最长 Care 段、体感对照。
- 版本：ModelEngine +1；AgeEngine 3.6.0。

**变异验证**：不可评估日清零 pending → 「不推进也不清零」红。

**提交信息**：`feat(readiness): 坡度档滞回——SWC 持续带位置进引擎状态（越沿 m 个半宽且连续 n 日才换档，预注册网格选定）、档位读持续带、C5 联合解读作实验室变体（ModelEngine +1、AgeEngine 3.6.0，裁定 R-P7-26、R-P7-27）`

---

### Task 17：长期层推断——HAC / AR(1) GLS 与同比（C6、缺陷 13）

**目标**：审计第 8 项、缺陷 13（R-P7-35）；在 `hrv-tuning` 合入后的长期层之上做（开放问题 Q1）。

**Files**
- `Sources/ModelEngine/`：`LongTermInference.swift`（新：`dlmPosterior` / `hacOLS` / `ar1GLS`）、`HACSlope.swift`、`AR1GLSSlope.swift`、`AdjustedResidualSeries.swift`（新：从行与趋势滤波器当前 β̂、周期项算 56 天调整后序列）、`YearOverYear.swift`（新）、`LongTermChangeTest.swift`（推断方法注入）、`LongTermFinding.swift`（`method`、`kind: .eightWeek / .yearOverYear`，`decodeIfPresent`）、`EngineParameters+LongTermInference.swift`（新）、`EngineRunner.swift`（长期段）、`ModelEngine.swift`（升版）
- `Sources/AppCore/`：`WeeklyDigestPolicy.candidates` 认同比发现（优先级排在「长期好转」之后；幅度比同式）
- `Sources/EngineReplayLab/`：`LongTermInferenceVariant.swift`（新，AC 表）
- 测试

**规则**
- 调整后序列：r_t = y_t − β̂′x_t − 周期项_t（β̂、周期状态取评估日的滤波器状态，应用到窗内全部天；无回归块的特征 r = y）；只收入滤波的夜（标签剔除同滤波器）；56 天内 ≥ 32 个（与现行样本门同）。
- `hacOLS`：r_t = a + b·t（t = 日下标），OLS；Newey–West Bartlett 核，滞后 L = min(7, ⌊n/4⌋)，按日历间隔算（空日计入间隔，与实验的 HAC 同一写法），小样本因子 n/(n − 2)；90% 区间用 t₍n−2₎。
- `ar1GLS`：Prais–Winsten，φ 用相邻对估计（同 T10 的相邻对，不收缩），迭代一次。
- Δ̂ = 56·b̂；判定：区间不含 0 且 |Δ̂| > max(MDC95_week, MCID)（不变）；方向与周报文案不变。
- 同比：首个打分日 + 365 + 56 天起，每 4 周：近 56 天调整后均值 − 去年同期 56 天调整后均值（两段都 ≥ 32 夜、中间没有硬件更换登记、门控区间外）；差的标准误 = 两段各自 HAC 方差之和的平方根；判定同上幅度门；`kind = .yearOverYear`；进周报、计入长期层预算。
- **预注册（AC 表，full）**：候选 {现行（`hrv-tuning` 合入后的规则）, hacOLS, ar1GLS}；目标：五个慢变化注入（缓慢 RHR 上升、ln rMSSD −0.12 / −0.24 / +0.12、VO2 大幅度）的检出均值最大；约束：长期层空跑 ≤ 现行、「只有噪声」下 ln rMSSD ≤ 0.05 / 人年（AR 忽略的症状）、长期 ≤ 2、推送 ≤ 6.0；同比另要空跑同比发现 ≤ 0.3 / 人年，不达标则同比只记录不进周报。holdout 确认。

**测试清单**（约 18）
- `HAC：iid 残差时标准误 ≈ OLS 标准误（±10%）`
- `HAC：AR(1) φ = 0.5 残差时标准误大于 OLS（覆盖率模拟 ≥ 0.87，名义 0.90，2000 次）`
- `AR(1) GLS：已知 φ 的合成序列恢复斜率`
- `调整后序列：β̂ 与周期项扣除正确（手算）`
- `标签剔除与滤波器一致`
- `样本门 < 32 → 不评估`
- `同比：不足 365 + 56 天 → 不评估`
- `同比：中间有硬件更换 → 不评估`
- `同比：季节项相同的两段 → 差 ≈ 0`
- `LongTermFinding 旧 JSON 解码（method nil = dlmPosterior）`
- `周报候选认同比发现、优先级在长期好转之后`
- `现行方法下与上一版逐位相同`
- 其余 6 条：各方法在 VO2（稀疏）与步速上的样本门、方向、幅度门、增量 = 全量、AC 表行数、`FindingRates` 的同比计数

**回放实验室验证**：场景：全部（空假设各口径、慢变化注入、HRV 三注入、缓慢 RHR 上升），full 与 holdout；预算如上。**lr-inspect**：第 3 节长期层发现列加 `method` 与同比；实机第 31 项记长期层发现 / 人年。版本：ModelEngine +1。

**执行口径（2026-09-26 云端补，先于任何 T17 回放提交；裁定 R-P7-H9）**：
- **候选**：C0 = 现行（`dlmPosterior`：R-F2 / R-F3 之后的长期层，含 ln rMSSD 专用趋势滤波器的可信水平与节拍）；C1 = `hacOLS`；C2 = `ar1GLS`。C1、C2 对**全部**长期层键
  （睡眠 RHR、ln rMSSD、VO2 max、步速）一起换；评估节拍与样本门不变（整体每 28 天，ln rMSSD 的加评节拍照 R-F3）。同比（`yearOverYear`）在 C1、C2 上另作开关，单独判（见下）。
- **检出（目标）**：五个慢变化注入各自的检出率 = 效应开始后 112 夜内长期层报出**同方向**该特征发现的效应占比（第 16.G / 16.R 表口径）：缓慢 RHR 上升（睡眠 RHR 恶化）、
  ln rMSSD −0.12 与 −0.24（恶化）、ln rMSSD +0.12（好转）、VO2 max 大幅度下降（恶化）。目标 = 五个率的**不加权平均**，越高越好。另报延迟中位、窗内反方向发现、同窗背景。
- **约束**（调参种子 `--preset full`，按未取整的点估计，R-P7-C5）：(i) 生产口径空跑的长期层发现（四个特征合计、两个方向合计）/ 长期层激活人年 ≤ C0 的同一数；
  (ii) 「空假设·只有噪声」里 ln rMSSD 发现（恶化 + 好转）≤ 0.05 / 长期层激活人年（C0 在第 16.R 表（2.11.0）是 0.10；C0 在当时的引擎上若同样超过，
  C0 不是可行格、只作对照；没有可行格就保留 C0）；(iii) 长期 ≤ 2 / 激活人年；(iv) 无意义推送 ≤ 6.0 / 人年（长期层发现进周报的口径照第 14.B 表）；
  (v) 急性与行为层逐夜不变（测试钉住，不是回放约束）。
- **防「变哑」**：选中者的目标比 C0 低 5 个百分点以上（任一组种子）→ 不自动采纳，停在风险名单审查由 owner 裁（第 6.2 节第 1 条）——修推断是为了区间诚实，
  但一个几乎不报的长期层也不是想要的。
- **平局**：目标相差 < 0.5 个百分点为并列，取改动更少的：C0 < C1 < C2（C0 不可行时从 C1 起）。
- **留出**（`--preset holdout`）：选中者 (i)(ii)(iii)(iv) 照调参口径都过、且没有触发「防变哑」→ 采纳；否则保留 C0。
- **同比**：只在选中 C1 或 C2 之后判：两组种子上空跑同比发现（两个方向合计）≤ 0.3 / 长期层激活人年 → 同比进周报（`WeeklyDigestPolicy`）并计入长期层预算（(iii) 用含同比的数再判一次，
  超了就不进周报）；否则同比只进引擎输出与 lr-inspect，不进周报。同比的「门控区间外」= 两段 56 天都不落在 T12 的生殖健康门控里（T12 未采纳时没有门控，这条恒真）。
- 实验室里 C1、C2 按引擎整段重跑（长期层发现进快照的 `lastLongTermEvalDay` 等状态，不做离线变体）；「现行」一行与生产引擎逐位一致（测试钉住）。
- 回放节号：第 32 节（标记 `replay-results-p7-17`），调参 32.1、留出 32.2；AC 表列三个候选的全部行，写明「预注册于计划 T17（R-P7-H9），未改动」。

**实现记录（2026-09-26 云端，先于任何 T17 回放；不改上面的口径）**：
- 调整后序列按评估日的滤波器后验扣回归、指示与周期项：旋转 Fourier（`StateBlock.fourier`，T12 未采纳时的生产）按 G 倒转到第 s 天（谐波 j：cos(kω_j)·a_j + sin(kω_j)·b_j，k = s − t）；
  锚定 Fourier 按第 s 天的相位；协变量按第 s 行重算（`CovariateBuilder`，同一条相位规则），缺列取列均值。「入滤波的夜」= 观测非 nil（按行的标签 ∪ 此刻的事后改标，评估日取当夜标签）
  且掩码不是 `.none` 且（有回归块时）协变量已建立；确认层冻结只让掩码成 `.regressionOnly`，照收。样本门用这个夜数过现行的门（≥ 32，VO2 ≥ 4）。
- AR(1) GLS 有缺夜时按间隔 g 变换（ρ = φ^g，乘 √((1 − φ²)/(1 − ρ²))）；φ̂ 取 OLS 残差日历相邻对的相关（`AdjacentPairPhi.correlation`，合并均值），裁到 ±0.99，拟合一次。
- 同比的方差 = 两段各自 HAC 均值方差（n/(n − 1) 校正）之和，自由度 n₁ + n₂ − 2；在长期层整体评估日、首个打分日 + 421 天起评；两段之间登记过硬件更换、或锚定规则下两段里有门控夜就不评。
- 测试清单里「HAC：iid 时 ±10%」与「AR(1) 0.5 覆盖率 ≥ 0.87」照本口径做不到（实测 HAC / OLS ≈ 0.81、覆盖 ≈ 0.74：56 天趋势回归上 OLS 残差的负相关与 L = 7 的截断让 Newey–West 偏小）。
  口径不改；测试钉住实测性质并写明，空跑误报交给 AC 表的约束 (i)(ii) 判。

**变异验证**：HAC 滞后固定为 0 → 「AR(1) 残差时标准误大于 OLS」红。

**提交信息**：`feat(long-term): 长期层推断改为调整后残差的<HAC / AR(1) GLS>斜率区间、满 52 周加同比对照（ModelEngine +1，裁定 R-P7-35，审计第 8 项，缺陷 13）`

---

### Task 18：心肺适能长期通道——步行平均心率、心率恢复（C4 余下）

**目标**：审计第 12 项：把 T4 读到的两个量作为长期层通道（不进年龄、不进急性、不进动作 D），给周报与周动作 W 的新来源。

**Files**
- `Sources/ModelEngine/`：`FeatureKey.swift`（`walkingHeartRate`、`heartRateRecovery`，追加在末尾）、`FeatureRow.swift`（两字段）、`FeatureModelSpecs.swift`（局部线性趋势、宽先验）、`EngineParameters+Cardio.swift`（新：先验、观测噪声、MDC95 单次、MCID、方向、样本门）、`EngineParameters+LongTerm.swift`（两键表态）、`LongTermChangeTest.effectiveWeeklySampleCount`（两键：步行心率同步速门槛、心率恢复同 VO2 稀疏口径）、`ModelEngine.swift`（升版）
- `Sources/Ingestion/`：`FeatureRowBuilder.swift`、`FeatureRowDigest.swift`（域升一版）
- `Sources/AppCore/`：`NotificationCopy`（两个特征名，中英）
- `Sources/EngineReplayLab/`：AD 表
- 测试

**规则**
- 步行平均心率：MCID 3 bpm、MDC95 单次 6 bpm、低为好；心率恢复：MCID 3 bpm、MDC95 单次 10 bpm、高为好。**这四个数是裁定值（证据弱：Apple 估计的重测变异未发表）**，进校准清单，规则是用本人数据的差分噪声重估。
- 高温日（锻炼气温 ≥ 30 °C 或当日 Apple 记录的最高气温元数据 ≥ 30 °C）的步行心率不入滤波（剔除、留痕，同 VO2）。
- 周报文案：「走低 / 走高」式的中性说法，不说变好变差（与 HRV 同一处理）；恶化（步行心率升、恢复降）且同窗 VO2 或步速也恶化 → 周动作 W 的候选来源（T27 接）。
- **预注册验收（AD 表）**：每个新通道空跑发现 ≤ 0.2 / 人年、长期层合计 ≤ 2、推送 ≤ 6.0；不达标的通道照算、照记 `finding` 事件，但 `readiness` 里该键默认不进周报（`WeeklyDigestPolicy` 的键白名单），待真实数据。

**测试清单**（约 14）
- `FeatureKey 追加在末尾、旧 rawValue 不变、快照解码兼容`
- `两特征只有长期层消费（急性、年龄、动作 D 不读）`
- `高温日剔除`
- `样本门：心率恢复稀疏口径`
- `方向：步行心率低为好、恢复高为好`
- `周报文案两种语言、过禁用表`
- `FeatureRowDigest 域升一版`
- `其余特征输出与上一版逐位相同`
- 其余 6 条：先验、观测噪声、检查点全量一次、增量 = 全量、AD 表行、白名单开关

**回放实验室验证**：场景：空假设、慢变化（含步行心率 +4）、full 与 holdout；预算如上。**lr-inspect**：第 4 节特征分布加两特征；实机第 33 项记有值的周占比与差分噪声（倍数，不记数值）。版本：ModelEngine +1。

**执行口径（2026-10-02 云端补，裁定 R-P7-H11；先于任何 T18 回放提交）**：
- **回放**：`--cardio`（第 34 节，标记 `replay-results-p7-18`；调参 `--preset full` → 34.、留出 `--preset holdout` → 34h.）。阶段 7 人群每人在**生产引擎**（ModelEngine 2.18.0：两通道已是长期层对象）上跑空跑与慢变化（大幅度，含 VO2 max −4 与同步的步行心率 +4、心率恢复 −4，R-P7-47）。实验室把 `CardioChannels` 的两个量写进 Apple 日聚合（生产的 `FeatureRowBuilder` 读），热白天记锻炼气温 32 °C（生产的高温日规则剔除步行心率）；Apple 单持队列没有这两个量（`AppleRecordAssembler` 不生成），不在本表。
- **计数**（按未取整点估计，R-P7-C5）：(i) 每通道空跑 8 周发现（两个方向）/ 长期层激活人年；(ii) 长期层合计（全部键，含两通道）/ 长期层激活人年；(iii) 推送 = 红色事件 / 确认层激活人年 + 含误报的周报 / 行为层激活人年（周报数含两通道的发现，即「进了周报」时的口径，与 `LongTermInferenceCounts.pushRate` 同一算法）。
- **判定**：一个通道在调参与留出两组种子上都满足 (i) ≤ 0.2、(ii) ≤ 2、(iii) ≤ 6.0 → 从 `AppCoreConstants.Weekly.longTermDigestExcludedKeys` 删掉（进周报）；否则留在里面（照算、照记 finding、不进周报，待真实数据）。(ii)(iii) 是全人群量、两通道共用，它们不过时两个通道都不进。不选参、没有网格与平局；VO2 大幅度下降期间的同方向（变差）检出只作记录。
- **实现时的偏离（同一时间写下）**：行摘要按 T38 / T13 的做法用标记字节（4、5）、只在有值时追加，不升域（计划原写「域升一版」）；高温日只看当日 Apple 锻炼的气温元数据（HealthKit 没有别的气温来源），新补充字段 `AppleDailyRecord.maxWorkoutTemperatureCelsius`，回填的补充字段重读版本 2（进引擎的补充字段变了就重放——这一条同时补上 T13 零步心率留下的同一个缺口）；周报的「键白名单」写成排除集（缺省排除这两键）。

**变异验证**：方向写反 → 「方向」红。

**提交信息**：`feat(cardio): 长期层加步行平均心率与一分钟心率恢复（只进长期层与周报，高温日剔除；ModelEngine +1，审计第 12 项）`

---

### Task 19：`DailyReport` 组装、显示档、粘性与修订、画面一致性 ★ 风险名单

**目标**：B1（R-P7-3、R-P7-4、R-P7-6）：每个结算周期恰好一份当前有效的报告；画面（快照）与报告逐日不矛盾；已上屏的当日判定不被修正悄悄改掉。

**Files**
- `Sources/Insights/`：`ReadinessPolicy.swift`（显示档规则）、`DailyReportBuilder.swift`、`ReportStickiness.swift`、`ReportInputs.swift`（中立输入：行、引擎输出、覆盖、年龄、动作行、打卡、标签、跨源状态、门控）
- `Sources/Ingestion/`：`SettlementCoordinator.swift`（写 `DailySettlement.statusTier` = 报告显示档；`dataQuality` 不变；报告核心失败 → 退回持续档并落 `insights.reportFailed` 降级）、`AgeService.swift`（交出 `sustainedTier` / `rawTier`，不再直接决定 `statusTier`）
- `Sources/AppCore/`：`InsightsService.swift`（actor：结算后组装完整报告、粘性、落 `dailyReport` 事件）、`InsightsInputsBuilder.swift`、`SceneInputsBuilder.swift`（`SettlementFacts` 的档位与 haze 类别从报告取；无报告的旧周期照旧从结算取）、`TriggerHub.swift`（结算成功后、场景刷新前调 `InsightsService`，与动作一步同一时限模式）
- 测试：`Tests/InsightsTests/`、`Tests/AppCoreTests/ReportSceneConsistencyTests.swift`、`Tests/IngestionTests/`

**Interfaces**
```swift
public enum ReadinessPolicy {
    /// R-P7-6：持续档经「置信 low 向 Steady 收一档」「possible 上限 Steady」「likely → Recover」三条规则，只朝 Steady 收。
    public static func displayTier(sustained: StatusTier, confidence: ConfidenceLevel?, offSignal: OffSignalGrade) -> (tier: StatusTier, adjustment: DisplayAdjustment?)
}
public enum DailyReportBuilder { public static func build(_ inputs: ReportInputs) -> DailyReport }
public enum ReportStickiness {
    /// 同周期已有「上过屏」的报告时：显示档保持首条，新算的档记进 revision；否则取新报告。
    public static func resolve(new: DailyReport, previous: [DailyReport], shownAt: Date?) -> DailyReport
}
public actor InsightsService {
    public init(store: VitalsStore, engine: EngineService, preferences: SharedDefaults, now: @escaping @Sendable () -> Date)
    public func afterSettlement(cycleID: CycleID) async -> DailyReport?
    public func report(for cycleID: CycleID) async -> DailyReport?          // 详情层的读口
    public func reports(days: ClosedRange<LocalDay>) async -> [DailyReport]
}
```

**规则**
- 组装顺序（确定性）：覆盖 → 基线深度 → haze → 置信 → 持续档（引擎 `sustainedBand` + 急性，AgeEngine `StatusItem`）→「有点不对劲」（T21 之前恒 none）→ 显示档 → 贡献因素（T20 之前为空、`driver = .noClearDriver` 不写，字段 nil）→ 身体年龄 → 动作行 → 打卡（T22 之前 nil）→ 数据说明。
- 结算写 `statusTier` 用显示档 → 场景坡度、精神头、实验协变量「今晨坡度档」都读它（实验的协变量本来就是「显示的档」，语义不变）。**动作引擎的来源不读显示档**（它读引擎带位置，R-A5 等不变）。
- 粘性（R-P7-3）：「上过屏」= 该报告对应的快照被写出且当时不是系统状态句占位（与 R-A26 同一判定）；同周期后续报告（修正、迟到的 Apple 数据、引擎升版的全量重放）若显示档不同 → 保持首条的显示档、`revision = (shown, recomputed, reason)`；报告其余字段（贡献因素、覆盖）取新的。引擎升版后的历史报告按新引擎重算、全部带 `revision(reason: .engineUpgraded)`（「模型版本变化时重算历史并标注」）。
- 一致性不变式（常驻测试）：每个周期 `SceneSnapshot` 的坡度档 = 报告显示档（有报告时）；`SketchFlags` = `HazeResolver` 的映射；显示档为 nil（haze 全）时快照为虚线坡、Steady。
- 失败隔离：报告组装抛错不挡结算（结算照写持续档，落降级），画面仍一致（两边都退回持续档）。
- 不改 `DataQualityAssessor`（`dataQuality` 列保留，作旧读者兼容）。

**测试清单**（约 24）
- 显示档：`low 置信的 Go → Steady`、`low 置信的 Care → Steady`、`low 置信的 Recover 不动`、`possible 的 Go → Steady`、`likely → Recover`、`high 置信 + none → 持续档原样`、`规则只朝 Steady 收（性质测试：显示档与持续档同侧或为 Steady）`
- 组装：`未打分 → haze 全、readiness nil、confidence nil`、`佩戴不足 → haze 部分、readiness 照出`、`暂定基线 → baseline.isTentative、置信 low`、`临时结算 → settlementKind provisional（与暂定分开）`
- 粘性：`上屏后修正档变 → 显示档不变、revision 记新档`、`没上过屏（系统状态句占位）→ 直接替换`、`引擎升版全量重算 → 历史报告带 engineUpgraded`、`同周期多条事件 → 最后一条为准`
- 一致性：`全部 10.6 情况 × 四档：快照档 = 报告显示档`、`SketchFlags = haze 映射`、`报告失败 → 两边都退回持续档`
- 确定性：`同一输入两次组装逐位相同`、`重放全部结算得到同一串报告（增量 = 全量）`
- 其余 4 条：`dailyReport` 事件 JSON 往返、旧周期（无报告）场景照旧、`TriggerHub` 调用顺序（动作一步之后、场景之前）、时限超时不挡场景

**回放实验室验证**：显示档不影响引擎；Z 表加「显示档规则改变的天数占比」（空假设 ≤ 15%，预注册的只报告项，超出在风险名单审查看分布）。**lr-inspect**：第 12 节「数据产品分布」：haze 全 / 部分 / 清的天数占比、置信三档占比、显示档 vs 持续档不同的天数占比、revision 次数（实机第 34 项）。版本：`Insights` 1.0.0（本任务起有产出）。

**变异验证**
1. `SceneInputsBuilder` 改回读结算的旧档 → 一致性测试红。
2. 粘性判定忽略「上过屏」→ 「没上过屏直接替换」红。

**提交信息**：`feat(insights): 每日报告——覆盖、置信、haze、暂定基线、显示档（低把握与可能不对劲只朝 Steady 收），结算与画面读同一份，已上屏的判定粘住、修正与升版只追加修订（裁定 R-P7-3…6）`

---

### Task 20：准备度解释——带位置、贡献因素、没有明显原因

**目标**：B2 的详情层（R-P7-29）。

**Files**
- `Sources/Insights/`：`ContributorRanker.swift`、`PersonalRanges.swift`（睡眠 RHR 用 T16 的 `RollingPersonalRange`；睡眠 vs 需求、入睡 vs 环形中位、前一白天负荷 vs P90、呼吸率 / 皮温用急性基线的典型范围）、`ReportCopy+Readiness.swift`
- `Sources/AppCore/InsightsInputsBuilder.swift`（导入 journal 的饮酒 / 晚间咖啡因、身体不适标签、打卡）
- 测试

**规则**
- 偏离 = (值 − 中心) / 半宽；只收 |偏离| ≥ 1 且方向与显示档一致者（档低于 Steady 收 `towardRest`；Go 收 `towardGo`；Steady 只在 |偏离| ≥ 1.5 时给一条「值得注意」、不作解释）；按 |偏离| 降序取 ≤ 3；logged / label 类排在 measured 之后、至多 1 条；没有 → `noClearDriver`（句子「今天没有明显的原因」）。
- 只引用测到或记下的：饮酒只在导入 journal 且当夜答「是」时出现；咖啡因同；绝不出现「可能喝了酒」一类推测（Oura 反例）。
- 带位置：(7 日 ln 均值 − 带中心) / 半宽，裁 ±3；`tierChange` 在显示档与前一可评估日不同时给出持续日数。
- 句子：「你的 {signal} 为 {value}{unit}，你的范围是 {low}–{high}」式（详情层允许数字；单位按样式契约，UI 负责本地化单位）。

**测试清单**（约 18）
- `Care：7 日 HRV 偏离 −1.4、睡眠 RHR +1.2 → 两条、按 |偏离| 排`
- `只有 |偏离| < 1 → noClearDriver`
- `方向不一致的不收（Care 日的「睡得比需要多」不作原因）`
- `≤ 3 条`
- `logged 至多 1 条且排在 measured 后`
- `饮酒只在 journal 答是时出现；没导入 → 永不出现`
- `TRAVEL / ALTITUDE / CLOCK_SHIFT 以 label 出现`
- `WHOOP Recovery / Strain 分从不出现（源码与输出双检）`
- `Steady 日 |偏离| ≥ 1.5 → 一条「值得注意」，driver 仍为 noClearDriver`
- `带位置裁 ±3`
- `tierChange 的持续日数`
- `句子两种语言、过禁用表、占位符成对`
- 其余 6 条：各范围的缺数据退化（没有范围的信号不参与）、确定性、编码、打卡作为 logged、身体不适标签作为 logged、并列按 `ContributorSignal` 声明顺序

**回放实验室验证**：不改数值；实验室里「贡献因素」无真值可对（不做预算）。**lr-inspect**：第 12 节加「noClearDriver 的天数占比、各信号作为首因的频率」（实机第 34 项）。

**变异验证**：去掉方向一致性 → 「方向不一致的不收」红。

**提交信息**：`feat(insights): 准备度解释——7 日 HRV 在个人带里的位置、按偏离排的至多三个测到或记下的因素、允许「没有明显原因」（裁定 R-P7-29）`

---

### Task 21：「有点不对劲」三级 ★ 风险名单

**目标**：B3（R-P7-28）：只读急性层输出、与推送对齐、列出测到或记下的日常原因、尊重「身体不适」标签；空跑误报率由回放把关。

**Files**
- `Sources/Insights/`：`OffSignalGrader.swift`、`EverydayReasonFinder.swift`、`ReportCopy+OffSignal.swift`
- `Sources/Ingestion/SettlementCoordinator.swift`（结算时算三级，供显示档；同一纯函数）
- `Sources/EngineReplayLab/OffSignalTally.swift`（新，Y 表；实验室调同一个 `OffSignalGrader`）
- 测试

**Interfaces**
```swift
public struct OffSignalNight: Sendable, Equatable, Codable {   // 从 DailyEngineOutput 映射的中立输入
    public let dayIndex: Int, baselineZ: [String: Double], auxiliaryZ: [String: Double], acuteIsYellow: Bool, cusumIsRed: Bool,
               cusumGateWithheld: Bool, isHotNight: Bool, labels: Set<ContextLabel>, redRevoked: Bool
}
public enum OffSignalGrader {
    public static func grade(tonight: OffSignalNight, history: [OffSignalNight], userTags: [UserStateTag], workouts: [WorkoutRecord], sleepOnset: Date?, journal: [JournalFact]) -> OffSignalSummary
}
```

**规则**
- likely ⇔ 当夜在未被 R3 撤销的红事件期内（红夜 + 其后 6 天；= `ActionSources` 的急性激活口径里的「红」部分，也就是推送的那件事）。
- possible ⇔ 非 likely 且：黄；或 `cusumGateWithheld`；或当夜 ≥ 2 个通道「超出」；或同一通道当夜与前一夜都「超出」。「超出」：RHR z ≥ 2、RR z ≥ 2、皮温 z ≥ 2（R4 热夜不算）、ln rMSSD z ≤ −2、白天零步心率 z ≥ 2（T13 的辅助通道，存在时）。候选网格（预注册，Y 表）：阈值 {2.0, 2.25, 2.5} × 连续夜规则 {同一通道 2 夜, 任意通道 2 夜}。
- none 其余；haze 全的夜仍评估（有观测的通道照算），缺观测的通道不算「正常」也不算「超出」。
- 日常原因（只列测到或记下的）：TRAVEL / ALTITUDE / CLOCK_SHIFT 标签；手表锻炼结束到入睡 < 3 h（`lateWorkout`）；TRAINING；R4 热夜形态（`warmNight`）；LATE；导入 journal 的饮酒（当夜或前夜答是）；LUTEAL（有记录且相位已知）。都没有 → `showsGenericReasons`（通用句沿用规格 7.4 的常见日常原因列表）。
- 身体不适标签期内：`userMarkedUnwell = true`，分级照算（用户能看到身体在恢复），句子改为「你标了身体不适，这几天的数不会进你的基线」。
- 不推送；显示档规则见 T19；`alignedWithAlert` 恒 = (grade == .likely) 与「该事件推送了或被抑制」一致（被跨源 shifted 或不适标签抑制时仍 likely，报告写明「提醒已暂停」的原因）。
- **预注册（Y 表，full）**：目标 = 感染簇在第 2 夜及之前达到 ≥ possible 的比例最大；约束：空跑 possible 天数 ≤ 12 / 激活人年（约每月一天）、likely 与红事件一致率 100%、疫苗簇 possible 不作约束只报告；平局取阈值更严的。holdout：possible ≤ 13 / 人年。
- **执行口径（2026-09-26 云端补，先于任何 Y 表回放提交；裁定 R-P7-E45）**：
  - likely：[t − 6, t] 内有确认红、且那一夜此刻没有被 R3 改标 TRANSIENT_IMMUNE（与动作引擎急性激活的红那一半同一口径，R-A16）。当夜黄不算 likely（黄 → possible）。
  - 「超出」（阈 θ）：睡眠 RHR z ≥ θ、呼吸率 z ≥ θ、皮温 z ≥ θ（当夜急性判定为 R4 热夜时不算）、ln rMSSD z ≤ −θ；白天零步心率等 T13 合入后再加。缺 z 的通道既不算超出也不算正常。
  - possible：非 likely 且（黄；或 `cusumGateWithheld`；或当夜 ≥ 2 个通道超出；或连续规则）。连续规则两种：**同一通道**（同一通道今夜与前一行都超出）/ **任意通道**（今夜与前一行各有 ≥ 1 个通道超出）；前一行 = 行下标 t − 1，没有它（首行）不算连续。
  - 网格 θ ∈ {2.0, 2.25, 2.5} × {同一通道, 任意通道}，6 格。
  - Y 表计数（按引擎行，WHOOP 口径）：空跑 possible 的天数 ÷ 确认层激活人年（与红色事件率同一分母，`NullTally.cusumDays`）；likely 天与「红事件期」天逐日一致的比例（应为 100%）；急性注入跑里感染簇的**早期命中** = 簇首夜与次夜里有一夜 ≥ possible 的簇 ÷ 感染簇；另报全簇命中、疫苗簇的 possible 占比、空跑里 possible 的来源（黄 / 门 / 两通道 / 连续）与显示档因 possible 或 likely 改变的天占比。改标时间线用轨迹的 `DayTrace.relabelsChanged`（与生产结算时引擎此刻的改标同一口径）。
  - 选格：可行 = 调参种子上空跑 possible ≤ 12 / 激活人年且 likely 一致 100%；目标 = 早期命中最大；差 < 1 个百分点为并列，取 θ 大的、再取「同一通道」。留出：选中的格 ≤ 13 / 激活人年且一致 100% → 采纳；否则不采纳 possible，生产只给 likely（红事件期），possible 恒不出。
  - 日常原因只在 ≥ possible 时列：TRAVEL（及 T15 之后的 ALTITUDE、CLOCK_SHIFT）、LATE → 入睡晚、TRAINING → 训练重、LUTEAL（有记录才有这个标签）、当夜 R4 热夜 → 睡得热、WHOOP 锻炼（库里的，同 R-P7-E32）结束到当夜入睡 < 3 小时 → 晚锻炼、导入的 journal 在前一行或再前一行的周期答了饮酒「是」（与 T20 同一对齐，R-P7-E44）→ 饮酒；都没有 → 通用句。`JournalQuestion` 从 AppCore 挪到 VitalsCore（结算在 Ingestion，要按同一关键词认）。
  - 身体不适标签（`userMarkedUnwell`）等 T15；在那之前恒 false。
  - 在哪算：结算的报告核心（`DailyReportAssembler`，结算与按库重建同一个纯函数 `OffSignalGrader`）；实验室调同一个函数。Apple 队列的复验归车道 I T37。
- **第二次口径（2026-09-26 云端，裁定 R-P7-E46；先于任何这张网格的回放提交）**：第一次的 Y 表（Linux 预览，`docs/replay-previews-linux.md` 第 30 节）六格都不可行——空跑 possible 30–47 / 激活人年，
  其中「确认层门扣住」一个来源每格就 4532 天（约 16 / 激活人年，单它就超 12）：门一旦扣住常连着扣好几天，第一次口径每一天都算 possible。possible 只把 Go 收成 Steady、
  加一句说明，**不推送**（R-P7-I22 ②），属于「只影响画面」的参数，按 R-P7-I22 ⑤ 放宽：看过第一次的调参结果后改口径、写明依据，调参种子上选、确认种子上确认。
  第一次的结论照记（不采纳），这里是新的一次，不是改第一次的网格。
  - 新增「门」的规则 `OffSignalSettings.GateRule`：**起始夜**（`onsetOnly`：当夜门扣住、且前一行没扣住或没有前一行——一段连着扣住只算第一夜）/ **不算**（`ignored`：门不作 possible 的来源）；
    第一次的「每夜都算」（`everyNight`）只留作生产的缺省与第一次的格，不进这张网格（单门就超预算）。
  - 网格：θ ∈ {2.0, 2.25, 2.5, 2.75, 3.0} × 连续规则 {同一通道, 任意通道} × 门 {起始夜, 不算}，20 格。θ 往上加两档的依据：第一次 θ 2.0 → 2.5 时「两通道」与「连续」两个来源
    合计约减半（7855 → 3939 天），照这个斜率 θ 3.0 大约再减半，才可能落进 12 / 激活人年。其余口径（超出、连续、黄、likely）同第一次。
  - 目标与约束同第一次：目标 = 感染簇早期命中（首夜与次夜里有一夜 ≥ possible）最大；可行 = 调参种子上空跑 possible ≤ 12 / 激活人年且 likely 与红事件期一致 100%。
    平局：早期命中差 < 1 个百分点为并列，取更严的——θ 大的，再「同一通道」，再门「不算」。
  - 确认：选中的格在**留出种子**（20260926–28）与**新种子**（`fresh` 组 20261001–03：T11 第四轮确认用过，没跑过 Y 表）上都要 possible ≤ 13 / 激活人年且 likely 一致 100%
    （第一次的留出种子上 Y 表已看过，所以多加一组没看过的）→ 采纳：`OffSignalSettings.production` 改成选中的格，`Insights.version` 升 minor（报告的显示档会变；历史报告按升版重算重给）。任一组不过 → 不采纳，生产照旧只给 likely。
  - 回放：`--off-signal-2`（`--preset full` / `holdout` / `fresh`），写第 30 节之后的 **30b 节**（标记 `replay-results-p7-21b` / `-21b-holdout` / `-21b-fresh`），新表 Y3（二十格）与 Y4（判定）。

**测试清单**（约 20）
- `红夜 → likely；红后第 6 天 → likely；第 7 天 → 不是`
- `R3 撤销的红 → 不 likely`
- `黄 → possible`、`门挡下 → possible`
- `当夜 RHR z 2.3 与 RR z 2.1 → possible`
- `RHR z 2.3 两夜 → possible；只一夜 → none`
- `R4 热夜的皮温不算超出`
- `缺观测的通道既不算正常也不算超出`
- `日常原因：跨时区 → travel；锻炼结束 2 小时后入睡 → lateWorkout`
- `饮酒只在 journal 答是时列出`
- `没有可指名者 → showsGenericReasons`
- `身体不适标签期：userMarkedUnwell、句子换`
- `跨源 shifted 抑制推送时仍 likely、说明提醒已暂停`
- `alignedWithAlert 不变式（性质测试，随机引擎输出序列）`
- `实验室与生产调同一纯函数（Y 表对拍）`
- `句子两种语言、过禁用表（不含 infection、sick、fever…）`
- 其余 5 条：确定性、编码、history 按 dayIndex 排序去重、白天通道缺失时退化、网格常量钉住

**回放实验室验证**：场景：空假设（全部口径）、急性注入、`.altitudeTrips`、夏令时，full 与 holdout；Y 表。**lr-inspect**：第 12 节「三级天数占比、possible 的首要通道、likely 与红一致」（实机第 35 项，体感对照：possible 的日子自己觉得怎样）。版本：不涉及引擎。

**变异验证**：likely 窗改为红后 7 天 → 「第 7 天不是」红；热夜皮温计入 → 「R4 热夜不算」红。

**提交信息**：`feat(insights): 「有点不对劲」三级——只读急性层、likely 即推送的那件事、多信号或连续两夜为 possible、只列测到或记下的日常原因、身体不适标签期说明基线已保护（裁定 R-P7-28；回放 Y 表）`

---

### Task 22：感觉打卡的数据模型与一致性

**目标**：B4（R-P7-40）：一键打卡的数据、与数据的一致 / 分歧、给预报校准与将来个体化的输入。

**Files**
- `Sources/Insights/`：`FeelCheckIn*`（T3 已定义）、`FeelAgreementClassifier.swift`、`FeelAgreementStats.swift`、`ReportCopy+Feel.swift`
- `Sources/AppCore/`：`FeelCheckInService.swift`（actor：`record(feel:energy:entry:at:)` → `feelCheckIn` 事件；`latest(for:)`；`stats(through:)`）、`ForecastLabelRecorder.swift`（打卡的精力 → 预报标签，T26 用；本任务只落标签、不改校准）
- 测试

**规则**
- 时段：当地 < 12:00 早、< 18:00 午、其余晚；同一当地日同一时段后写覆盖前写（报告取最后一条），事件全留。
- 一致性：感觉档 = {1, 2} → 低、3 → 中、{4, 5} → 高；显示档 Recover / Care → 低、Steady → 中、Go → 高；相同或相邻（低–中、中–高）→ `agrees`；低 vs 高 → 感觉更好 / 更差；显示档 nil → `noData`。只用**早上**的打卡算一致性（坡度是今晨的判定）。
- 统计：近 60 条早上打卡的一致率、更好率、更差率与 Wilson 95% 区间；< 20 条不出统计。
- 预报标签：精力（没有精力时用感觉）作为 1–5 标签、参考时刻 = 打卡时刻，与会话自评同一 `ForecastLabel` 结构。
- 永不据打卡改任何阈值（只记录与报告；校准清单第 57 条是将来的规则）。

**测试清单**（约 14）
- `时段划分与覆盖`、`事件全留`、`一致性映射（3 × 4 表驱动）`、`午 / 晚打卡不进一致性`、`noData`、`< 20 条不出统计`、`Wilson 区间`、`精力 → 预报标签；没有精力用感觉`、`打卡超出 1…5 被拒`、`句子两种语言与禁用表`、其余 4 条：编码、确定性、`latest(for:)` 取最后一条、备份导出含 `feelCheckIn` 事件（事件表本来就导）

**回放实验室验证**：不改数值；T2 的合成打卡只用于测试一致率的计算。**lr-inspect**：第 12 节「打卡条数、一致率」（实机第 34 项）。

**变异验证**：相邻不算一致 → 映射表测试红。

**提交信息**：`feat(insights): 一键感觉打卡——早中晚时段、与今晨显示档的一致与分歧、滚动一致率、精力作为预报标签（只记录，不改阈值；裁定 R-P7-40）`

---

### Task 23：图表序列 API 与样式契约实现

**目标**：B7：每个指标的日值、7 日线、个人带、离群标记、来源设备、不确定度、统一单位与对数 HRV（第 4.3 节表）。

**Files**
- `Sources/Insights/`：`MetricSeriesBuilder.swift`、`SeriesInputs.swift`、`SeriesAnnotator.swift`、`SeriesSummarizer.swift`、`BandCalculator.swift`（每种 `BandKind` 一个纯函数）
- `Sources/AppCore/`：`InsightsService+Series.swift`（`series(_:days:)`；读 `engineRun` 事件、行与 Apple 日聚合；窗 ≤ 400 天）、`InsightsInputsBuilder.swift`
- `Sources/InspectCore/`：第 12 节用序列摘要出比例
- 测试

**规则**
- 每点：值（存储单位）、`lnValue`（仅 HRV）、7 日线（按样式：均值 / 环形均值，窗内有效 ≥ 3，否则 nil）、带（按 `BandKind`：SWC 带取引擎当日带；滞后典型范围取急性基线中位 ± 2 × 刻度；滚动中位 ± IQR 取近 28 天有效值 ≥ 14）、不确定度（DLM 水平 90% 区间；VO2 为 ± 个人单样本 SD）、离群（|标准化新息| = 3 或基线 z 过 ±3 或带剔除标签；VO2 高温剔除；用户标签）、`excludedFromBaseline`、来源与设备代次。
- 缺的天就是 nil，**不插值**；序列覆盖率 = 有值天数 / 窗长。
- 标注：设备更换（WHOOP 更换登记、Apple 来源设备变化）、出行、身体不适、高原、夏令时、公共假日（假日表）、引擎修订（报告的 `revision` 汇总到日）、生殖状态区间（只标「周期建模暂停」，不写原因细节）、实验定案日。
- 摘要：近 7 天均值 vs 前 28 天均值；变化判「更高 / 更低」要 |差| > max(该指标门槛, 1.96 × 差的标准误（两段各自 SD / √n））；否则「变化不够判断」；有效天 < 4 → 「数据不够」。门槛：HRV 0.075 ln（SWC）、睡眠 RHR 2 bpm、TST 0.5 h、步数 1,000、SRI 5、其余取各自 MCID（进 `InsightsConstants.Series`）。
- 同一设备才比较：摘要窗内若有设备更换标注 → 只用更换后的点，不足 → 「数据不够」（用户需求 P1-8）。

**测试清单**（约 22）
- 每个 `MetricID` 一条端到端小序列（参数化，16 条中合并为 4 组测试）
- `HRV：value 为 ms、lnValue = ln(value)、刻度对数`
- `缺失天为 nil、不插值`
- `7 日线有效 < 3 → nil`
- `SWC 带取引擎当日带`
- `离群三种原因各一条`
- `VO2 高温剔除的点标 heatExcluded 且不进 7 日线`
- `标注：出行段、身体不适段、设备更换日`
- `摘要：|差| 在噪声内 → notEnoughChangeToCall`
- `摘要：有效 3 天 → insufficientData`
- `摘要：窗内换设备 → 只用更换后`
- `入睡的环形均值跨午夜`
- `400 天窗的构建在 release 下 < 200 ms（性能测试，打 .slowGate）`
- 其余 6 条：确定性、编码、`MetricStyle` 与目录一致、来源设备、设备代次递增、HealthKit 读失败时 Apple 指标整段 nil 并有数据说明

**回放实验室验证**：不改数值。**lr-inspect**：第 12 节「各指标 12 个月覆盖率、摘要判定的分布」（实机第 34 项）。

**变异验证**：7 日线门槛 3 → 1 → 「有效 < 3 → nil」红；缺失插值 → 「不插值」红。

**提交信息**：`feat(insights): 图表序列——每个指标的日值、7 日线、个人带、离群与剔除、来源设备、不确定度与标注，统一样式契约（HRV 对数刻度，缺失不插值，同设备才比较）`

---

### Task 24：周报 v2、12 个月序列与标注、导出结构

**目标**：B5（R-P7-30）。

**Files**
- `Sources/Insights/`：`WeeklyDigestBuilder.swift`、`SuggestionPicker.swift`、`WellnessExportBuilder.swift`、`ExportCSV.swift`、`ReportCopy+Digest.swift`、`ReportCopy+Export.swift`
- `Sources/AppCore/`：`InsightsService+Weekly.swift`（每周日与周报推送同一时刻组装，落 `weeklyDigest` 事件；`export(audience:days:)`）、`WeeklyJob` 注册
- 测试

**规则**
- 五句（按 `DigestTopic` 顺序，缺的跳过，≤ 5）：
  1. 本周 vs 前 4 周：HRV、睡眠 RHR、睡眠时长、步数里**过门槛且幅度比最大**的一项（T23 的摘要口径）；都不过 → 「这周和前四周比，变化不够判断」。
  2. 有意义的趋势：周日推送选中的那条（`WeeklyDigestPolicy.select` 的结果）必须在这里（不变式）；另可加一条同窗的长期 / 同比 / 行为发现（去重规则同推送）；没有 → 省略该句。
  3. 规律性：本周 SRI（T6）vs 近 8 周中位，|差| ≥ 5 分才说高 / 低，否则「和平常差不多」；本周 SRI 为 nil → 「这周戴得不够，算不出规律性」。
  4. 实验：每个因子的四态与 n / 所需单元（T9）；关闭或未开始 → 省略。
  5. 一条建议：周动作 W（有则优先）> 过实际意义门、strength = clear 的行为关联的「试一试」提议（T25）> 「照这样保持」。
- 句子写清多少、持续多久（「比前四周平均高 4 bpm」「连续 3 周」），数字只来自占位符。
- 12 个月图：`charts` 列出本周有句子的指标，UI 用 T23 的 `series(_:days:)` 取近 365 天。
- 导出：`WellnessExport` 按受众：医生（不含身体年龄、不含微生命、不含行为关联）、教练（含训练负荷与 HRV 细节、不含生殖区间）、自己（全部）；按月摘要、趋势（自然单位与 90% 区间）、事件（负荷提醒次数、身体不适标签、出行、高原）、覆盖率、方法说明键、免责（「仅供健康参考，非医疗器械」，免责句是 wellness 表唯一例外，沿用）；另给 CSV 行（每日一行、每指标一列、缺失为空）。PDF 渲染不在本阶段。
- 周报不推送（推送仍是规格 7.4 那一条）；报告只在详情层。

**测试清单**（约 22）
- `五句的顺序与 ≤ 5`
- `推送选中的发现一定在第二句（性质测试）`
- `第一句：都不过门槛 → 变化不够判断`
- `第一句：取幅度比最大的一项`
- `SRI：差 4 → 和平常差不多；差 6 → 说高 / 低；nil → 戴得不够`
- `实验：关闭 → 省略；四态各一条`
- `建议：W > 关联 > 保持`
- `只有 suggestive 的关联不进建议`
- `数字只来自占位符、两种语言、禁用表`
- 导出：`医生受众不含身体年龄与关联`、`教练受众不含生殖区间`、`月摘要的中位与四分位`、`趋势带 90% 区间`、`CSV：缺失为空、列顺序 = MetricID 顺序`、`免责句存在且只此一处含「医疗」字样`
- 其余 7 条：`weeklyDigest` 事件幂等（同周覆盖）、确定性、编码、周界与周报推送同一 `WeekIndex`、跨夏令时、没有任何数据的新用户周报 = 「数据还不够」一句、同一设备才比较

**回放实验室验证**：不改数值（推送选择不变）。**lr-inspect**：第 12 节「周报各句的出现率、变化不够判断的比例」。

**变异验证**：第二句不强制包含推送那条 → 性质测试红。

**提交信息**：`feat(insights): 周报 v2（至多五句：本周对前四周、有意义的趋势、规律性、实验、一条建议；门槛以下说变化不够判断）与按受众的导出结构和 CSV（裁定 R-P7-30）`

---

### Task 25：行为关联与自我实验钩子

**目标**：B6（R-P7-31）。

**Files**
- `Sources/Insights/`：`BehaviorDays.swift`（每日行为与结局的中立表）、`DailyNeweyWest.swift`、`BenjaminiHochberg.swift`、`BehaviorAssociationRunner.swift`、`SelfExperimentPlanner.swift`、`ReportCopy+Associations.swift`
- `Sources/AppCore/`：`InsightsService+Associations.swift`（每周一次，落 `behaviorAssociations` 事件）
- `Sources/EngineReplayLab/AssociationTally.swift`（新，AA 表）
- 测试

**规则**
- 行为定义（每日二值，全部来自测到或记下的数据）：`highStepDay` = 步当量 ≥ 个人近 60 天中位 + 2000；`workoutDay`；`lateWorkout` = 锻炼结束到入睡 < 3 h；`lateBedtime` = LATE；`shortSleep` = TST < 6 h；`hardTrainingDay` = strain ≥ 个人 P90；`napDay` = WHOOP 小睡；`loggedAlcohol` / `loggedLateCaffeine` = 导入 journal 答是（只在有答案的日子里比，没答案的日子不当「否」）。
- 结局：次夜 ln rMSSD 的 d_t、次夜睡眠 RHR 的 d_t、次夜 TST、次晨感觉（≥ 20 条打卡才评）。
- 模型：近 120 天，y ~ 1 + B + 休息日 + z(前一白天负荷)；OLS；Newey–West 滞后 7（按日历，空日计间隔）；每态 ≥ 5 天且总日 ≥ 30；p 用 t₍n−4₎。
- 多重比较：本次运行全部可评估的（行为，结局）对一起 BH，q = 0.10；报出 = q ≤ 0.10 且 |效应| ≥ 实际意义门（HRV 0.075 ln、RHR 1.5 bpm、TST 20 分、感觉 0.5 分）；strength：q ≤ 0.05 为 clear，否则 suggestive。
- 共现：两行为日序列的 φ 系数 > 0.5 → 互相列在 `coOccursWith`，句子说「这两件事常一起出现，分不开」。
- 标签恒为「关联，未证实」；句子写「在 {n} 个 {behavior} 的日子，你次夜的 {outcome} 平均 {更高 / 更低} {effect}」。
- 钩子：每条 clear 的关联给 `SelfExperimentProposal`：块长 3 天（SleepBandits 2020），所需天数 = 按本人结局残差 SD 与观测效应，用配对块设计的正态近似 n = 2(z₀.₉₇₅ + z₀.₈)²σ²/δ² 天、再乘 1.2 容忍漏天；排程 = 带种子（引擎种子派生）的随机块序列（每两块一对、对内随机先后）。**本阶段不做块实验的分析器**（附录 B）。
- **预注册（AA 表，full）**：零效应掷币行为被报出的比例 ≤ 10%（BH 在每人每次运行上的 FDR 目标 0.10，按人年汇总）；登记饮酒 → 次夜 HRV 的检出 ≥ 50%（在「用 journal 且登记饮酒 ≥ 10 夜」的用户里）、效应估计的中位偏差 < 30%。不达标 → q 改 0.05 再评一次（预注册的唯一备选），仍不达标只记录、不进周报建议。

**测试清单**（约 20）
- `每态 < 5 天 → 不评`、`没答案的日子不当否`、`OLS + 休息日 + 前日负荷的系数（手算）`、`Newey–West 与 Experiment 的 DayClusteredHAC 在「每日一个单元」时逐位相同`、`BH：已知 p 列的 q 值（手算）`、`实际意义门`、`clear / suggestive`、`共现 φ > 0.5`、`标签恒为未证实`、`句子两种语言、禁用表、不出现「导致」「因为」类因果词（新加的 causal 词表，只用于本目录）`、`提议：所需天数公式`、`排程：同种子逐位相同、对内平衡`、`AA 表：掷币报出率`、`AA 表：饮酒检出`、其余 6 条：确定性、编码、120 天窗、打卡结局门 20 条、事件幂等、没有任何行为可评时返回空

**回放实验室验证**：AA 表（full 与 holdout）如上。**lr-inspect**：第 12 节「可评估的对数、报出条数」（实机第 34 项）。

**变异验证**：去掉 BH → 「掷币报出率」红；不按日历算 HAC 间隔 → 与 DayClusteredHAC 对拍红。

**提交信息**：`feat(insights): 行为关联——每态 ≥ 5 天、调休息日与前日负荷、Newey–West、BH 控制错误发现、实际意义门、标「关联，未证实」，附自我实验提议与带种子的块排程（裁定 R-P7-31）`

---

### Task 26：精神 / 精力预报——运动项可负、慢性睡眠债、打卡校准、命中率（SceneEngine 3.5.0）

**目标**：C1、审计第 9 项、缺陷 15（R-P7-32）。

**Files**
- `Sources/SceneEngine/`：`SceneConstants+Forecast.swift`（E₀ 分两类、网格、κ、时间常数、`minimumLabels = 30`）、`TwoProcessModel.swift`（E 按锻炼类别；D 项）、`SleepDebtTerm.swift`（新）、`ForecastInputs.swift`（`lastWorkoutIntensity`、`recentSleepEpisodes` 已有 → 14 天）、`ForecastCalibrator.swift`（网格含 E₀ 与 κ；四维时「一步」的邻格 ≤ 81）、`ForecastScorecard.swift`（新）、`SceneEngine.swift`（3.5.0）
- `Sources/AppCore/`：`ForecastCalibrationJob.swift`（标签 = 会话自评 ∪ 打卡；落 `forecastScorecard` 事件）、`ForecastLabelRecorder.swift`
- 测试

**规则**
- E：锻炼 ≥ 60 分或 zone 4–5 ≥ 10 分 → E₀ = +0.20（固定、不校准）；其它锻炼 → E₀_general，缺省 0，校准网格 [−0.2, 0.4] 步长 0.05。
- D（慢性睡眠债）：每个清醒段超过 15.84 h 的部分（小时）按时间常数 7 天指数漏积，取近 14 天；R += κ·D；κ 缺省 0.006（「两周每晚 6 小时」≈ +0.10），网格 {0, 0.003, 0.006, 0.012}。S 过程与其余项不变。
- 校准：≥ 30 条标签启用；目标仍是 ρ(评分, −天气档)；每 4 周、一步；网格维度 θ、A₁₂、E₀_general、κ。
- 记分卡：近 26 周每条标签的天气档 vs 评分三分档（1–2 低、3 中、4–5 高；雨 ↔ 低、多云 ↔ 中、晴 ↔ 高）的命中率，与两个基线（恒报多云；照抄前一条标签的档）的命中率并列；< 20 条不出。
- 典型日与算例（规格 10.3）的黄金值在 κ = 0.006、E₀_general = 0 下重算并更新（D 在稳态 8 h 睡眠下为 0，所以算例不变——测试钉住）。

**测试清单**（约 18）
- `稳态 8 h 睡眠：D = 0，算例黄金值不变`、`连续两周每晚 6 h：D·κ ≈ 0.10`、`D 的 7 天漏积`、`一般锻炼 E₀ = 0 → 运动后不加阻力`、`长锻炼 E₀ = +0.20`、`zone 4–5 ≥ 10 分算高强度`、`网格可取负 E₀，负值时运动后更晴`、`校准 < 30 条 → 初值`、`标签含打卡`、`四维一步邻格 ≤ 81`、`记分卡三分档映射`、`两个基线的命中率`、`< 20 条不出记分卡`、`规格 13 的精神预报性质测试全部照绿（睡得少低谷早、起床晚右移、滞回不抖）`、其余 4 条：确定性、`ForecastCalibrationState` 旧 JSON 解码、`forecastScorecard` 事件、SceneEngine 3.5.0 在无锻炼、稳态睡眠下与 3.4.0 逐位相同

**回放实验室验证**：预报不在引擎回放里；以性质测试与多种子收敛慢测试为准（现有 `.slowGate` 测试扩到四维网格）。**lr-inspect**：第 6 节加「记分卡：命中率与两个基线、当前参数」（实机第 32 项）。版本：SceneEngine 3.5.0。

**变异验证**：D 不漏积（只累加）→ 「7 天漏积」红；一般锻炼仍 +0.20 → 「运动后不加阻力」红。

**提交信息**：`feat(forecast): 精神预报——一般锻炼不再默认加阻力且可学成提神、长或高强度锻炼保留回落、慢性睡眠债项（临界清醒 15.84 h 漏积）、打卡并入标签（≥ 30 条启用）、命中率对照两个基线（SceneEngine 3.5.0，裁定 R-P7-32，缺陷 15）`

---

### Task 27：动作引擎——采纳对照个人基线、提前上床、线索、W 新来源（ActionEngine 1.2.0）

**目标**：审计第 15 项、缺陷 14（R-P7-36）。

**Files**
- `Sources/ActionEngine/`：`AdoptionJudge.swift`（A、C 的对照改个人 28 天基线）、`AdoptionJudge+Evidence.swift`、`ActionConstants+Adoption.swift`、`ActionConstants+Copy.swift`（C 改「提前 M 分钟上床」、A 绑读书走动段的等价措辞）、`ActionParameterCalculator.swift`（C 的钟点 = 60 日环形中位入睡 − M）、`TriggerSource.swift` / `WeeklyActionSelector.swift`（W 加「步行心率或心率恢复长期恶化」来源，需 T18）、`ActionEngine.swift`（1.2.0、`actions-v2`）
- `Sources/AppCore/`：`ActionService+Adoption.swift`（取近 28 天同一时段的步数：一次小时桶统计查询）
- 测试

**规则**
- A 采纳：当日 12:00–20:00 步数 ≥ 近 28 天（非 TRAVEL、有数据 ≥ 14 天）同时段中位 + 0.8 × N × 100；会话内的走动段采纳不变。
- C：措辞「今晚提前 {M} 分钟上床 / In bed {M} min earlier tonight」；参数 M 不变（WHOOP 睡眠需求缺口）；采纳 = 次夜入睡早于 60 日环形中位 − M/2 + 15 分。
- B、D、E、W 的采纳不变；`actions-v1` 的旧决定照旧渲染（库标签不同 → 显示存的旧文字，R-P5-A4 机制）。
- W 的新来源（T18 合入后）：长期层步行心率恶化或心率恢复恶化 → W 候选（与 VO2 / 步速同一优先级）。
- 措辞仍过 12 字 / 22 字符宽度与禁用表（规格 8.5、10.6）。

**测试清单**（约 14）
- `A：触发日很低、今天只回到平常 → 不算采纳（均值回归不再被夸）`、`A：今天 ≥ 基线 + 0.8N×100 → 采纳`、`A：基线样本 < 14 天 → 不可判`、`C：新措辞两种语言、宽度`、`C：钟点 = 环形中位 − M（跨午夜）`、`C：采纳判据`、`actions-v1 旧决定渲染旧文字`、`W 新来源（有 T18 发现时）`、`W 新来源缺席时与 1.1.0 逐位相同`、`回放的选择器 replay 与生产逐位相同`、其余 4 条：证据记对照量、顺延规则不变（R-A19）、库标签、`ActionLine` 编码

**回放实验室验证**：动作不在引擎回放里；P 表的 D 来源不变（不改来源）。**lr-inspect**：无（`actionAdoption` 事件的采纳率在调试页）；实机第 32 项顺带记 A / C 的采纳率新旧口径。版本：ActionEngine 1.2.0。

**变异验证**：A 对照改回昨日 → 「均值回归不再被夸」红。

**提交信息**：`feat(action): 采纳对照个人近 28 天同时段基线（不再以触发日为对照）、「提前 M 分钟上床」保护规律、走动绑读书线索、W 加步行心率与心率恢复来源（ActionEngine 1.2.0，裁定 R-P7-36，审计第 15 项，缺陷 14）`

---

### Task 28：收口——合并后全量回放（调参 + 留出）、端到端、规格与文档同步

**目标**：全部车道合入后，在 main 上一次性核对：数值（引擎终版的 full + holdout 回放，一节）、接缝（端到端）、文档。

**Files**：`docs/replay-results.md`（终节）、`docs/superpowers/specs/2026-09-12-dual-wearable-health-app-design.md`（附录 A 逐条）、`docs/field-validation.md`（第 25–35 项）、`README.md`（状态、测试数、新包）、`Tests/AppCoreTests/Phase7EndToEndTests.swift`（新）

**端到端测试**（6）
- `十二周合成库：结算 → 报告 → 快照 → 周报 → 序列 → 导出，每一步确定、两次运行逐位相同`
- `报告与快照在十二周里每天一致；修正与升版只追加修订`
- `身体不适标签事后补标 → 引擎续跑 = 全量、报告与序列同步更新`
- `晚登记月经 → 续跑 = 全量`
- `跨源 shifted 期间：likely 仍显示、推送被挡、原因可见`
- `实验：提示 → 应答 → 四态 → 周报第四句`

**回放**：终版引擎在 full 与 holdout 上的 A–AD 全表；与第 15 节现行逐项对照；硬预算逐条勾。

**执行口径（2026-10-02 云端补，裁定 R-P7-H12；先于任何 T28 回放提交）**：
- **终版引擎** = 车道 I T33b 合入 main 之后的生产引擎（ModelEngine 2.19.0 起；之后再有合入就在合入后的 main 上重跑本节）。
- **回放**：`--final` 配四个预设——`--preset full` / `holdout` 写第 37 节（37. / 37h.）：与第 20.5 节同一个生成器的 A–AF 全表，前面加一张
  **37.Ω「硬预算逐条勾、对第 16 节现行」**；`--preset apple` / `apple-holdout` 写 37a. / 37ah.：第 27 节同一套 AG–AJ、AL（只戴 Apple Watch 的人群，
  按性别硬预算，R-P7-I20）。
- **硬预算**（第 6.2 节第 4 条原样，不改）：调参种子 红色事件 ≤ 3.00 / 激活人年、感染检出 ≥ 现行（点估计）、无意义推送 ≤ 6.0 / 人年、长期层 ≤ 2、
  行为层 ≤ 4 / 激活人年、「有点不对劲」possible ≤ 12 / 确认层激活人年；留出种子 红色 ≤ 3.15、感染检出 ≥ 现行 − 2 个百分点、推送 ≤ 6.0、长期 ≤ 2、行为 ≤ 4、
  possible ≤ 13。**现行** = 第 16 节（V₀，ModelEngine 2.11.0，阶段 7 人群；第 6.2 节第 3 条的「第 15 节」在回放文档里编号为 16）：感染检出 379 / 574（调参）、
  393 / 579（留出），红色 3.00 / 3.19、推送 5.44 / 5.68、长期 0.46 / 0.50、行为 2.13 / 2.14——37.Ω 逐项并列。Apple 人群按第 27 节 AJ 的 (iii)。
- **不选参**：任何一条不过不在本任务里重调，写进收口闸的报告（第 8 节收口闸第 1 条），由 owner 裁。

**提交信息**：`docs(p7): 阶段 7 收口——终版引擎全量回放（调参与留出种子）、十二周端到端、规格与实机清单同步`

---

## 8. 闸口（owner 的三个闸，只在这三处审）

**地基闸（T1–T3 之后，一次）**：只问方向与结构。
1. 裁定表带 ★ 的七条（R-P7-1、2、3、9、12、18、28）请 Roger 过目；第 11 节开放问题 Q1、Q2 要么回答、要么按推荐缺省执行。
2. **契约冻结**：第 4 节全部类型、枚举 rawValue、`BandKind` / `MetricStyle` 目录（第 4.3 节表）、文案键前缀；`DailyReport` 的「唯一来源」不变式（报告显示档 = 快照档、haze = 线稿态映射）；冻结后只加字段、不改名。
3. **实验室**：第 15 节（P7 人群的现行值，full 与 holdout）；生产引擎与实验室逐夜对拍在新人群上照绿；T1 的 U 表是否复现审计（漏 1 晚 ≈ 81）、T2 的 AB 表是否复现拼接 φ 偏低与干净夜 z-SD > 1.2——复现不了说明实验室模型与审计不符，先查再往下走。
4. **预注册冻结**：T10、T12、T13、T15、T16、T17、T21、T25 正文里的网格、目标、约束与平局规则在这一闸定稿，之后不改（第 6.2 节）。
5. `hrv-tuning` 的状态：已合入 → 车道 C、D 开工；未合入 → C、D 只做不改默认值的部分（T10）与测试，合入排队。

**风险名单**（只有这四个任务在各自完成后审一次；名单外实现者自测 + 变异验证 + 控制者看一眼 diff）
- **T11（A3）**：阈值与校准错了照样出红、只是频率不对，只有回放看得见。审：预注册是否逐字执行（全部候选行都在节里）、留出种子是否过预算、生产 = 采纳变体逐夜对拍、R1 待补残差跨检查点、男女亚组。
- **T12（A4）**：续跑算错最早受影响夜是静默的（增量 ≠ 全量却不报错）；所有女性序列数值都变。审：续跑 = 全量的测试覆盖晚登记与门控变化、V 表按相位的红色与检出、激素避孕组不再被打 LUTEAL、生殖区间不落库不进导出与诊断（隐私面）。
- **T19（B1）**：`statusTier` 的语义从「持续档」变成「显示档」，场景、实验协变量都跟着变；粘性错了会让画面与详情分叉或把修正藏起来。审：一致性不变式、粘性的「上过屏」判定、报告失败时两边一起退回、引擎升版后的历史修订。
- **T21（B3）**：「可能不对劲」说多了就是 Oura 式的误报焦虑，说少了没用；与推送不一致会直接矛盾。审：Y 表的空跑 possible 天数、likely 与红事件 100% 一致、日常原因只列测到或记下的、文案过 wellness 表。

**收口闸（T28 之后，唯一一次跨任务审查）**：只看接缝，findings 一轮修完。
1. **数值**：终版引擎 full + holdout 的 A–AD 全表对第 15 节现行；硬预算（红 ≤ 3、感染检出 ≥ 现行、推送 ≤ 6、长期 ≤ 2、行为 ≤ 4）逐条勾；「有点不对劲」possible ≤ 12 / 人年。
2. **接缝**：报告 ↔ 快照（每天一致）；周报第二句 ↔ 周日推送；序列的带 ↔ 引擎当日带；「有点不对劲」likely ↔ 急性推送事件；实验四态 ↔ 阶段 6 `ExperimentDisplay`；跨源状态 ↔ 设置端口与报告数据说明；身体年龄关闭 ↔ 场景、报告、周报、导出四处。
3. **确定性**：全部新状态（R1 待补、持续带、锚点续跑、跨源学习、报告粘性、打卡覆盖、预报记分卡）增量 = 全量；十二周端到端两次逐位相同。
4. **版本**：真机库从 V₀ 升到终版，每次升版只全量重放一次（`lr-inspect` 核）；AgeEngine、SceneEngine、ActionEngine、Experiment 的升版在真机库上各重算一次。
5. **待裁的两项**：C5 的 J2 若达到 T16 的「可提请采纳」条件，请 Roger 裁是否改一眼画面的语义；C3 若 T13 未达标，确认「只输出、不进门」。
6. 附录 A 规格同步逐条勾；附录 B 调研落点逐条勾；第 9 节校准清单逐条有 `lr-inspect` 的量。

---

## 9. 需要真实数据校准的参数清单（接阶段 4b 清单第 45 条之后，第 46 条起）

`lr-inspect` 能读：原始观测、事件（含新增的 `dailyReport`、`feelCheckIn`、`userStateTag`、`segmentPrompt`、`weeklyDigest`、`behaviorAssociations`、`forecastScorecard`）、实验单元、专注会话，并链接各引擎包与 `Insights` 直接重算。报告只列比例与倍数，不列健康数值（R-P6 以来的口径）。

| # | 参数（现值） | 所在 | `lr-inspect` 要算的量 | 改值规则 |
|---|---|---|---|---|
| 46 | SRI 覆盖：睡眠日正午边界、可比对 ≥ 4 对（R-P7-7） | `AgeParameters.Microlife.SRI` | 第 8 节：可评估周占比、漏戴夜占比、新旧周值差 | 可评估周 < 70% 且漏戴夜 < 10% → 查睡眠日边界（轮班）再议 3 对 |
| 47 | SRI 剂量节点（Windred 五分位）与处理方式带 ±5（R-P7-8） | `SleepRegularityDose` | 用户周 SRI 的中位与分布 | ≥ 5 个用户的中位比 Windred 中位高 > 10 分（WHOOP 整段在床偏高，Fischer 2021）→ 交 Roger 裁改用个人内变化或百分位映射 |
| 48 | 置信：7 日窗 ≥ 5 / 3–4 夜、累计 21 夜（R-P7-5） | `InsightsConstants.Confidence` | 第 12 节：三档占比 | low 占可评估日 > 25% → 先查佩戴率；high < 30% → 交 Roger 裁把 5 改 4 |
| 49 | 显示档规则：low → 向 Steady 收一档、possible 上限 Steady（R-P7-6） | `ReadinessPolicy` | 显示档 ≠ 持续档的天数占比；那些天的早上打卡 | 占比 > 15% 或这些天打卡与持续档更一致（一致率高 10 个百分点以上）→ 只保留 possible 一条 |
| 50 | 提示 π = 1、应答窗 30 分、完成 / 应答差容差 0.10（R-P7-9、10） | `ExperimentConstants.Prompt` | 应答率（按臂）、应答延迟分布、完成率（按臂） | 应答率 < 50% 持续 4 周 → π 可降到 0.5（仍 MCAR）；延迟中位 > 15 分 → 窗改 45 分（改前重跑 T9 模拟） |
| 51 | 等价界 ±0.5 分（R-P7-11） | `ExperimentConstants.Equivalence` | 自评残差 SD | SD 中位 > 1.3 → 界不变、所需单元随之增加（写进方法页）；不因 SD 改界 |
| 52 | 急性刻度：15 夜 MAD（Qn 干净窗未采纳）；逐通道 z 分母下限 RR 0.3 rpm、男皮温 0.2 °C、ln rMSSD 0.05（T11 第四轮采纳 4-01，ModelEngine 2.13.0） | `EngineParameters+AcuteScale` | 第 9 节：逐通道干净夜 z-SD、z ≥ 2 夜占比、下限生效的夜占比 | z-SD 中位 > 1.25 或 < 0.9 → 查窗；下限生效 > 50% 的通道 → 下限可能过高，重跑 AE 表该通道一行（先实验室） |
| 53 | φ 收缩目标 0.4、n₀ = 30 对、< 10 对取目标、界 [0, 0.8]（R-P7-13） | 同上 | 相邻对 r₁ 与对数（实机第 4 项） | 用户 r₁ 稳定落在 0.4 ± 0.2 之外且对数 ≥ 60 → n₀ 可降到 15 |
| 54 | 校准方法（T11 选定）、块长 7、R0 缩放 1.5（R-P7-14） | 同上 | 校准后的实际 ARL0（空跑首次越阈夜数） | 实际中位 < 90 天 → 查残差尾部，考虑块自助法；> 180 → 灵敏度可能损失 |
| 55 | R1 z 基判据 −1.5、TST −30 分（R-P7-16） | `EngineParameters+AcuteScale` | R1 判定率、EXOGENOUS 确认率 | R1 > 10% 的夜 → 阈值改 −2 |
| 56 | 周期：黄体 13 天、超期 7 天、锚点过期 60 天、IUD CV 20%、产后 12 周、偏移先验与 n₀ = 2（R-P7-17…19） | `EngineParameters+Menstrual` | 第 10 节：相位占比、超期天数分布、个人偏移 vs 先验 | 个人 RHR 偏移中位 ≥ 5 个用户偏离先验 > 1.5 bpm → 先验改为用户中位；超期 > 7 天的周期 > 20% → 查登记习惯再议 |
| 57 | 感觉打卡一致性映射（相邻即一致）、统计门 20 条（R-P7-40） | `FeelAgreementClassifier` | 一致率与方向性分歧率（Wilson） | ≥ 60 条且同一方向分歧 > 40%（区间下界 > 30%）→ 交 Roger 裁是否按人收窄 / 放宽 SWC 带（先在实验室模拟，**不自动改**） |
| 58 | 跨源：学习 56 天 / 28 值、带 max(5, 3s)、重学 28 天、异常偏移 [−5, 25]（R-P7-22） | `CrossSourceRHRCheck` | 第 11 节：偏移、带宽、shifted 天数占比 | shifted > 10% 的天且无设备更换 → 带宽改 max(6, 3.5s)；偏移落在 [−5, 25] 外的用户 > 1 个 → 查 Apple RHR 取值 |
| 59 | ALTITUDE（T15 选定的降幅 / 夜数 / RHR z）、CLOCK_SHIFT 3 夜 ×1.25（R-P7-24） | `EngineParameters+Labels` | 标签夜占比；高原标签夜的 SpO₂ 降幅分布（倍数） | 用户自述没去高原却被标 → 降幅 +1 点；夏令时周前后红色富集 > ×2 → 夜数改 5 |
| 60 | 身体不适标签自动收 14 天（R-P7-25） | `UserStateTagService` | 标签时长分布、被自动收的比例 | 自动收 > 30% → 改 21 天 |
| 61 | 持续带 m、n（T16 选定） | `EngineParameters+SustainedBand` | 翻档次数 / 月、最长 Care 段、体感对照（实机第 19、30 项） | 翻档 > 4 次 / 月 → n + 1；Roger 觉得「转档太慢」→ n − 1（先重跑 Z 表） |
| 62 | 睡眠 RHR 个人范围 0.5 SD、下限 1 bpm | `RollingPersonalRange` 调用处 | 睡眠 RHR 作为首要贡献因素的频率 | > 30% 的非 Steady 日都是它 → 下限改 1.5 |
| 63 | 长期推断（T17 选定）、HAC 滞后 min(7, n/4)、同比 365 + 56 天 | `EngineParameters+LongTermInference` | 长期层发现 / 人年、同比发现 / 人年、有用 / 无关反馈 | 发现 > 1 / 人年或 PPV < 50% → 先查季节与标签，再议 1.5 × MCID |
| 64 | 心肺通道：步行心率 MCID 3 / MDC 6、心率恢复 MCID 3 / MDC 10、高温 30 °C（证据弱） | `EngineParameters+Cardio` | 第 4 节：差分噪声 √(Var(Δx)/2) 对 MDC 的倍数 | 倍数偏离 > 2 → 按本人噪声重设 MDC（MDC95 = 2.77 × 噪声）；MCID 不按个人改 |
| 65 | VO2 高温剔除 30 °C、± 2 h；个体 SD 门 8 样本、夹 [1.2, 3.0]（R-P7-34） | `AgeInputsBuilder` | 剔除样本占比、个体 SD 的分布 | 剔除 > 30% 的样本 → 阈值改 32 °C；个体 SD 常触顶 3.0 → 查来源（第三方写入） |
| 66 | 非步数当量 100 / 130 步每分、MET 分界 3 / 6、轮椅推动 = 1 步（R-P7-33，模型假设） | `AgeParameters+Activity` | 当量占日总量的比例、当量日与自评精力 | 当量占比 > 50% 的用户的微生命分布与纯步行用户明显不同（中位差 > 1）→ 交 Roger 裁换算 |
| 67 | 身体年龄持平带 ±4、拐杖 5 / 4.5 | `BodyAgePresentation`、`BodyShapeSmoother` | 呈现类别占比 | 不按数据改（呈现口径）；只随规格裁定改 |
| 68 | 「有点不对劲」阈值与连续夜规则（T21 选定）、目标 possible ≤ 12 天 / 年 | `OffSignalGrader` | 第 12 节：possible / likely 天数、首要通道、体感对照（实机第 35 项） | possible > 2 天 / 月 → 阈值升一格（先重跑 Y 表）；体感对照「possible 的日子多半觉得没事」> 70% → 同 |
| 69 | 贡献因素：|偏离| ≥ 1、Steady 注意 1.5、≤ 3 条 | `ContributorRanker` | noClearDriver 占比、首因频率 | noClearDriver > 60% 的非 Steady 日 → 门改 0.8 |
| 70 | 序列摘要：门槛表 + 1.96 SE、7 日线 ≥ 3 | `InsightsConstants.Series` | 「变化不够判断」占比 | > 80% 的周都「不够判断」→ 门槛表不改（是诚实的结果），在周报第一句改为只说最接近门槛的一项 |
| 71 | 周报 SRI ±5、第一句的候选指标 | `InsightsConstants.Digest` | 各句出现率 | 第三句「差不多」> 90% → 不改（规律稳定是好事） |
| 72 | 关联：q 0.10、120 天窗、每态 ≥ 5、实际意义门、φ 0.5、块长 3（R-P7-31） | `InsightsConstants.Associations` | 可评估对数、报出条数、提议被采纳的比例 | 报出 > 3 条 / 月 → q 改 0.05；可评估对 < 5 → 窗改 180 天 |
| 73 | 预报：长 / 高强度界 60 分 / zone 4–5 10 分、E₀ 0.20；κ 0.006、漏积 7 天；启用 30 条；记分卡 20 条（R-P7-32） | `SceneConstants.Forecast` | 第 6 节：记分卡命中率 vs 两个基线；校准参数轨迹 | 命中率不高于「照抄昨天」→ 方法页如实写「预报目前不比简单规则好」，并停止校准移动（冻结）；κ 轨迹一直在 0 → 保留项但默认 0 |
| 74 | 动作采纳：A 0.8 × N × 100 对 28 天同时段中位（≥ 14 天）；C 早于中位 − M/2 + 15 分（R-P7-36） | `ActionConstants.Adoption` | A / C 采纳率新旧口径对照 | A 采纳率 < 10% → 系数改 0.6；> 70% → 改 1.0 |
| 75 | 白天零步心率：≥ 24 个桶、下限 1.5 bpm、门的采纳条件（R-P7-38） | `HealthKitSource`、`EngineParameters+Daytime` | 第 11 节：有值天数占比、辅助 z-SD | 有值天 < 50% → 该通道对这个用户不起作用（不改参数，报告里说明）；桶门槛 24 → 12 仅在手表常开省电模式时议 |
| 76 | 留出种子容差：红 3.15、检出 − 2 个百分点 | 本计划第 6.2 节 | — | 只随 Roger 裁定改 |

---

## 10. 实机清单追加（`docs/field-validation.md` 第 25–35 项，T28 写入；只记比例与是 / 否）

| # | 项 | 通过标准 | 不通过的退路 |
|---|---|---|---|
| 25 | SRI 与漏戴（T6）：漏戴夜占比、新旧周 SRI 差、身体年龄 SRI 项的年数变化 | 新口径下漏戴周与未漏戴周的 SRI 无系统差 | 查睡眠日边界（轮班、跨时区） |
| 26 | 急性刻度（T10、T11）：逐通道干净夜 z-SD、z ≥ 2 夜占比、升版前后红色夜之比 | z-SD 在 0.9–1.25；RR z ≥ 2 所需的 rpm 升幅接近 +0.6–1.0 | 清单第 52 条 |
| 27 | 周期（T12，有女性用户数据时）：相位占比、超期分布、续跑次数 | 晚登记后增量 = 全量（`lr-inspect` 全量重放对拍） | 清单第 56 条 |
| 28 | 生殖健康类型可读（T4；推迟到读取获批，R-P7-G1）：避孕、妊娠、哺乳样本能读、授权页文字两种语言 | 读得到且不出现在诊断报告与导出里 | 类型读不到 → 门控只按周期规律性（R-P7-18 的 IUD 规则对所有人） |
| 29 | 跨源偏移与白天零步心率（T5、T13）：学到的偏移、shifted 天数、零步心率有值天数、省电模式下的桶数 | 偏移在 [−5, 25]；零步心率有值 ≥ 50% 的天 | 清单第 58、75 条 |
| 30 | 标签与坡度（T15、T16）：高原 / 夏令时 / 身体不适夜占比；翻档次数 / 月、最长 Care 段、体感对照 | 翻档 ≤ 4 / 月、上坡的日子大多对得上体感 | 清单第 59–61 条 |
| 31 | 长期层（T17、T18）：发现 / 人年、同比出现与否、有用 / 无关 | ≤ 1 / 人年、PPV ≥ 50% | 清单第 63、64 条 |
| 32 | 实验、预报、动作（T8、T26、T27）：提示应答率（按臂）、记分卡对两个基线、A / C 采纳率 | 应答 ≥ 50%；记分卡不低于「恒报多云」 | 清单第 50、73、74 条 |
| 33 | 心肺与活动（T7、T18）：VO2 高温剔除占比、个体 SD、步行心率与心率恢复有值周占比、非步数当量天占比 | 数据在、剔除 < 30% | 清单第 64–66 条 |
| 34 | 数据产品分布（T19–T25）：haze / 置信占比、显示档 ≠ 持续档占比、修订次数、noClearDriver 占比、打卡一致率、序列覆盖、周报各句出现率、关联报出条数 | 显示档 ≠ 持续档 ≤ 15%；修订只出现在修正与升版日 | 清单第 48、49、57、69–72 条 |
| 35 | 「有点不对劲」（T21）：possible / likely 天数、首要通道、那几天自己觉得怎样 | possible ≤ 2 天 / 月；likely 只在推送的那几天 | 清单第 68 条 |

---

## 11. 待 Roger 定的开放问题（只有真需要 owner 的；地基闸前不回答即按推荐缺省执行）

| # | 问题 | 为什么需要你 | 推荐缺省 |
|---|---|---|---|
| Q1 | `hrv-tuning` 车道改了长期层的什么、会升到哪个版本？ | 它在另一个工作区、还没有提交，我读不到。车道 C、D 的合入、T17 的「现行」对照、版本号的起点都取决于它 | 车道 C、D 等它合入再合；T17 把它合入后的长期层规则当「现行」，C6 的 HAC / GLS 在 AC 表里与它公平比较，谁赢用谁（可能就是它） |
| Q2 | （2026-09-25 部分答复：生殖健康三类暂不读，其余照读——R-P7-G1）同意扩大 HealthKit 读取范围吗：避孕、妊娠、哺乳（生殖健康，只对女性档案请求）、轮椅使用与推动次数、步行平均心率、心率恢复、锻炼的 METs 与气温元数据？连带：妊娠 / 哺乳期（及其后 12 周）暂停睡眠 RHR 与 HRV 的长期层发现、身体年龄 RHR 项标灰 | 这是隐私面与 App Store 隐私标签的扩大（生殖健康属敏感数据），也是一个对孕期用户的产品立场，不是算法能自己定的 | **同意**：只在本机、不落库（只进引擎快照）、不进导出与诊断；只在档案为女性时请求生殖三类；孕期处理按 R-P7-18。不同意 → T4 去掉生殖三类，A4 的门控只按周期规律性（宫内节育器规则对所有人适用），孕期不特殊处理 |

---

## 附录 A：规格同步改动（随任务提交）

| 任务 | 规格位置 | 改动 |
|---|---|---|
| T3 / R-P7-1 | 3 非目标、10.6 无数字原则 | 「深挖**视图**不在第一版」；数据产品（详情层）在；数字只在详情层 |
| T3 | 11.1 包表、11.8 本地化 | 加 `Insights`（纯值）与文案键前缀 |
| T1 | 13 测试策略 | 预注册协议与留出种子（第 6.2 节） |
| T4 | 4.2 来源表 | 加生殖健康三类（推迟，R-P7-G1）、轮椅与推动、步行平均心率、心率恢复、锻炼元数据、白天零步心率日聚合 |
| T5 | 4.4 一致性检查 | 个人偏移、偏移变化、学习期不抑制、状态可见（R-P7-22） |
| T6 | 6.3 SRI 行、16 | 睡眠日栅格与覆盖；Windred 五分位分段剂量、中位以上平坦、处理方式带 |
| T7 | 6.4、6.6、10.2 体型表 | 呈现类别（±4 持平）、拐杖 5 / 4.5、非步数当量与轮椅、可关闭；平滑等价说明 |
| T8、T9 | 9.2 结局、9.3 显示 | 走动段开始的提示与分析集、有效性门；四态与等价界、投票 |
| T10、T11 | 7.1 基线、R1、确认层、15 参数表 | Qn 干净窗刻度与下限、相邻对 φ、校准方法、R1 补喂与 z 基判据、门变体（按采纳结果写） |
| T12 | 5.1 周期项、7.1 R0 与女性用户、16 | 黄体窗、门控、偏移（或分层）、回归 Fourier、锚点续跑；LUTEAL 是否留在 R0 按采纳结果写 |
| T13 | 4.2 日间 RHR 行、7.1 门 | 白天零步心率只确认（按采纳结果写） |
| T14 | 5.3 协变量 | 缺失边缘化 |
| T15 | 5.2 标签表、7.1 文案、7.4 抑制 | ALTITUDE、CLOCK_SHIFT、FEELING_UNWELL；日常原因加高原；标签期不推 |
| T16 | 5.5、6.5 四档 | 持续带位置；档位读持续带；C5 结论 |
| T17、T18 | 7.2 长期层、15 | 推断方法、同比；两个心肺通道与其 MCID（标低置信） |
| T19 | 10.1 坡度行、10.6 线稿态、14 | 显示档与报告唯一来源、粘性与修订；基线暂定 < 21 夜 |
| T21 | 7.1、7.4、10.6 | 「有点不对劲」三级只在详情层、与推送对齐、不改画面以外的任何东西 |
| T24 | 7.4 周报 | 周报 v2 与推送的关系 |
| T26 | 10.3 模型与参数表 | E 分两类、慢性睡眠债项、标签含打卡、30 条启用、记分卡 |
| T27 | 8.2、8.5 | A / C 采纳口径、C 的新措辞、W 新来源 |

## 附录 B：调研落点（审计 15 项 + 18 条缺陷 + 用户需求 P0–P2）与推迟项

**审计 15 项**：1 → T1、T6；2 → T10、T11；3 → T1、T4、T12；4 → T10、T11；5 → T5；6 → T8、T9；7 → T10、T11；8 → T17；9 → T26；10 → T2、T15；11 → T2、T4、T13；12 → T4、T7、T18；13 → T16（变体）；14 → **推迟**；15 → T27。

**18 条缺陷**：1 → T6；2 → T8；3 → T5；4 → T10、T11；5 → T10、T11；6 → T12；7 → T10、T11；8 → T10、T11；9 → T14；10 → T12；11 → T9；12 → T12；13 → T17；14 → T27；15 → T26；16 → T7；17 → **推迟**（记录在案，低）；18 → T13。

**用户需求**：P0-1 数据质量与来源层 → T3、T19、T23；P0-2 准备度在个人范围里的位置（暂定、一键感觉、低把握变缓、滞回）→ T16、T19、T20、T22；P0-3「为什么」→ T20；P0-4「有点不对劲」→ T15、T21；P1-5 周报与导出 → T24；P1-6 个人实验（四态、所需天数）→ T8、T9；P1-7 行为关联 → 提议 → T25；P1-8 长期趋势（同设备、VO2 只看方向、设备标注）→ T17、T23；P1-9 每天一件事 → T27（「依据是 N 个相似的日子」只在动作证据里记数，不写字幕）；P2-10 身体年龄 → T7；P2-11 精力预报 → T26；P2-12 睡眠规律性与需求 → T6、T23（睡眠对照 WHOOP 个体化需求）。「WHOOP 缺失时用手表夜间数据兜底」不适用（用户夜里不戴手表，规格 4.2）。

**推迟**
- 夜内心率的前后半夜对比区分酒精（审计第 14 项）：等实机核对 WHOOP 写进 HealthKit 的睡眠期心率样本密度（新实机项，收口闸后排）。
- 行为层丢周压缩时间轴（缺陷 17）：记录在案、低；行为层下一次改动时一并处理。
- 皮温升温再锚定排卵（审计第 3 项的可选部分）：皮温同时受热夜与感染影响，先看 V 表真值对照。
- 分块自我实验的分析器：本阶段只给提议与排程（T25），分析与界面在 UI 阶段。
- PDF 渲染、全部视图、组件画法、方法页排版：UI 阶段（数据与双语句子已备）。
- BOCPD、自适应随机化：规格第二版。

## 附录 C：自审记录（起草后）

1. **签名引用核对**：计划引用的现有签名逐个对过代码——`DailyEngineOutput`（`band`、`swcRolling7Mean`、`cusumGateWithheld`、`baselineZ`、`recalibratingFeatures`）、`FeatureDailyOutput`、`RobustBaseline.assess(rows:at:labelOverrides:options:)`、`ARCalibrator.{estimatePhi, calibrate}`、`EngineRunner.calibrateIfDue` / `calibrationResiduals`、`AcuteRuleEngine.sleepWorsened`、`MenstrualAnchor.{phase, isLuteal}`、`StateBlock.fourier`、`FeatureFilter.step` 的 R-6-1 分支、`LongTermChangeTest.evaluate` / `effectiveWeeklySampleCount`、`SleepRegularityIndex.{weekly, smoothed}`、`StatusItem.tier`、`ExperimentAnalyzer.state(estimate:n:days:)`、`RatingSource.segmentPrompt`、`ExperimentUnitService.segmentRated`、`CrossSourceRHRCheck` 常量与 `CrossSourceRHRStatus`（结构体）、`DataQualityAssessor`、`SettlementFacts` / `SketchFlags`、`JournalQuestion.sick`、`AppPreferences`、`ForbiddenList`、`LocalizedCopy`、回放实验室的 `ReplayScenario` / `EffectSchedule` / `ReplayReport.Section`。新类型的名字在第 4 节，地基闸冻结。
2. **「现行」换了人群**：T1、T2 改了实验室人群（Bull 周期、避孕、白天心率、高原、夏令时），第 14 节的 3.00 / 67% / 5.42 不能再当基准；第 15 节是新基准。这一点必须在风险名单审查时反复提醒，否则「感染检出 ≥ 现行」会被拿错的数比。
3. **预注册与留出种子**是本计划唯一新增的方法纪律：回放实验室的变体越来越多，在同一批种子上反复挑最好的，终会「挑」出一个只对这批合成人群好的组合。三阶段网格（T10）也有交互作用的风险（只把赢家带到下一阶段），T11 的节里要写明；这是用计算量换的近似，留出种子兜底。
4. **证据弱的地方**（已在各裁定里标）：高原效应来自 ECG 研究；白天零步心率的感染前驱与宿醉模型是推断；夏令时效应量；心肺通道的 MCID / MDC；非步数当量与轮椅换算；慢性睡眠债的 κ 与时间常数；孕期 12 周；SRI 剂量的单队列与处理方式依赖；感觉打卡的合成模型（只用于测试，不作任何参数依据）。凡是这些，都有「只报告 / 达标才采纳 / 进校准清单」三道护栏之一。
5. **`statusTier` 的语义变化**（T19）：从「持续档」变成「显示档」。消费方逐个核过：场景（坡度、精神头）——正是要它；实验协变量「今晨坡度档」——本来就是显示给用户的档，语义不变；动作引擎——读引擎带位置、不读 `statusTier`，不受影响；Mac 工具第 3 节——列名改为「显示档」并加「持续档」列。
6. **不改的东西**（审计第二节）：R1–R4 与次要通道门的结构、DLM 的 Student-t 与 Joseph 更新、SWC 带与 R-F1、行为层、实验的中心化回归与置信序列、身体年龄的收缩与保留比、微生命口径、周日推送与 PPV 收紧——本计划只在其外加东西或换其中一个可注入的部件，并逐个写「逐位相同」的测试。
7. **与阶段 6 的冲突面**：`CrossSourceRHRStatus` 加字段（阶段 6 T6 的设置页读它）、`FactorState` 加一个态（阶段 6 T12 的方法页显示它）、`promptPlan` 给阶段 6 T10 的入口读——三处都只加不改，合入排在对应的阶段 6 任务之后。
8. **隐私面**：生殖健康区间只进引擎快照（`EngineStateRecord` 不导出、不进诊断）；`feelCheckIn`、`userStateTag` 是事件，随加密备份导出（与自评同一待遇）；导出结构按受众裁剪。
9. **测试数**：20 + 22 + 26 + 20 + 14 + 16 + 20 + 16 + 18 + 18 + 16 + 26 + 12 + 12 + 22 + 16 + 18 + 14 + 24 + 18 + 20 + 14 + 22 + 22 + 20 + 18 + 14 + 6 = **504**（新增；现有 2,516 条不计；慢测试的完整版计在内、默认套件跑缩小版）。
