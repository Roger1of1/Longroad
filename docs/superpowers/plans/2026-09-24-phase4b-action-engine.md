# 阶段 4b：动作引擎（ActionEngine，规格第 8 节）实现计划（精简简报格式）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. 本计划只给签名、规则与测试名，**不给代码**；实现者自己写。每个任务先写测试再写实现（红 → 绿），完成后跑本任务的变异验证再提交。

**Goal:** 把规格第 8 节（动作引擎：触发、动作库 v1、选择、冷启动、文案）做成一个纯值语义的 `ActionEngine` 包，加非 UI 的落库与接线：每个结算周期恰好一条日动作决定（含空动作 E），每周至多一条周动作 W 交给阶段 4 Task 12 的周报口（`WeeklyActionCandidate`，目前恒 nil）；动作与专注会话、实验、通知三处的接口写死。

**Architecture:** 新包 `ActionEngine` → {Foundation, VitalsCore, ModelEngine, AgeEngine, FocusSession}，不 import SwiftData / HealthKit / os；逐日输入是值类型（`ActionDay`），决定是它们的纯函数，历史（冷却、措辞轮换）也从输入里给，回放与生产逐位相同。主 app 侧是 `AppCore` 的一个 actor（`ActionService`）加一个只读的字幕读取器（`ActionLineReader`），决定与采纳只落**事件表**（不加 SwiftData 表）。**不写任何视图**：字幕行是现成的数据位（`SceneParameters.subtitle` + 20:00 晚间条目），本计划只往里填文本；文案是占位模板，定稿在 UI 阶段。

**Tech Stack:** Swift 6.2 严格并发，Swift Testing，xcodegen（加一个包 product 与一个测试 target）。

**编号：** 任务编号接阶段 4 算法计划（`2026-09-24-phase4-algorithms.md`）的 Task 12 之后，从 **Task 13** 起——可以按工作流缓存规则**追加**到阶段 4 的同一个工作流末尾（只追加、不插入），文中「Task 12」一律指那份计划的通知决策任务。

**范围：** 只做算法与决策逻辑、落库与接线；不做 UI、不定稿文案、不做方法页的动作段、不改实验（`Experiment` 包零改动）、不改引擎数值（`ModelEngine` 只加一个只读访问器，不升版本）。

| 委托要写清的 | 落点 |
|---|---|
| 动作库的数据结构与内容来源（规格 8.2） | Task 13（`ActionLibrary`、`ActionEntry`、`ActionConstants`）；文案来源见 Task 14 规则 D |
| 每天 / 每周的触发与选择规则（确定性、可重放、偏离量来源） | Task 13（触发源判定表 + 下文「偏离量的来源」）、Task 14（选择、回放） |
| 与专注会话（走动段）的接口 | Task 14 规则 E（投放进度只读会话段，不改节奏）、Task 15（会话内采纳信号） |
| 与实验的接口（哪些经会话投放、哪些只显示观察句） | 下文「与实验的接口」+ 裁定 R-A3 |
| 与通知决策的接口（W 候选接 Task 12 的口） | Task 14 规则 F（周选择）、Task 16（`NotificationCoordinator` 接线） |
| 冷却、去重、抑制（急性、设备不一致、校准中） | Task 13（冷启动开放表、急性激活）、Task 14（冷却、抑制矩阵） |
| 落库事件与幂等 | Task 16（事件表、粘性决定、安全降级） |
| 需要真实数据校准的参数清单 | 文末（接阶段 4 清单第 19 条之后，第 20–37 条；36、37 为 Task 15 补） |

---

## Global Constraints

阶段 4 算法计划的 Global Constraints（该文件第 27–41 行：依赖边界、确定性、引擎版本纪律、布局变更、常量集中、公开类型、禁用 API、测试命令、浮点断言、审查节奏）与「命名与版本」表的纪律全部沿用。本计划新增与加强：

- **依赖边界**：`ActionEngine` → {Foundation, VitalsCore, ModelEngine, AgeEngine, FocusSession}。`AppCore` 新增依赖 `ActionEngine`。`Storage` 不动（决定与采纳是事件，`detail` 为不透明 JSON）。widget target **不**链接 `ActionEngine`（它只读快照里的字幕文本）。`Experiment` 不依赖、也不被 `ActionEngine` 依赖。
- **确定性**：`ActionEngine` 包内禁止 `Date()`、`Calendar.current`、`TimeZone.current`、系统随机数、`Hasher`、`Task`。时刻（`decidedAt`、`asOf`）与 `Calendar` 一律由调用方传入。措辞轮换按历史计数，不随机。所有窗口**按 `dayIndex` 取，不按条数取**（缺结算的日子不让「最近 60 条」跨出 60 天；`DailyMicrolifeSettler` 的注释早已点过这个坑）。历史数组进函数后先按 `dayIndex` 排序、同 `dayIndex` 取最后一个。
- **常量集中**：`ActionConstants`（分 `Triggers`、`Parameters`、`ColdStart`、`Cooldown`、`Subtitle`、`Weekly`、`Adoption`、`Calibration`、`Copy` 子枚举，一个子枚举一个文件）。每条带规格章节号；规格没给的写 `// 裁定值，规格未给：<理由>（裁定 R-A<n>）`，并进文末校准清单。与别的包同义的常量（20:00 晚间条目、VO2 max 过期 28 天、周报候选 28 天、TRAINING 的 P90）**引用**原常量；引用不到的（`ActionEngine` 看不见 `SceneEngine` / `AppCore`）在 `AppCoreTests` 里写一条相等测试钉住。
- **事件**：`detail` 一律 `CanonicalJSON`（`.sortedKeys` + 日期 `.secondsSince1970`）；事件只追加，同周期多条时**最后一条为准**。
- **文案**：模板是占位（规格 8.5 的示例 + 每条至少一个等价措辞），测试只钉三件事：`String.count ≤ 12`（规格 10.6 小号字幕；8.5 的 ≤ 20 是中号）、不含 8.5 的禁用词、除动作参数（分钟数、钟点）外不含数字。
- **禁用 API**（沿用）：`try!`、强制解包、`print()`、`DispatchQueue`、`@Published`/`@StateObject`/`@ObservedObject`/`@EnvironmentObject`、手改 `.pbxproj`（改 `project.yml` 后跑 xcodegen）、`@Attribute(.unique)`。
- **一个文件一个类型**（全局 CLAUDE.md）。
- **测试命令**：包 `swift test --no-parallel`；Task 16 另要 `xcodebuild build` 零 warning。
- **审查节奏**：地基闸（Task 14 后）+ 风险名单（Task 14、16）+ 收口闸（Task 16 后），见文末。

### 命名与版本

| 项 | 值 |
|---|---|
| `ActionEngine.version` / 库标签 | `"1.0.0"` / `"actions-v1"`（写进每条决定） |
| `SceneEngine.version` | `"3.2.0"` → `"3.3.0"`（Task 16：`SceneSnapshot.eveningSubtitle`） |
| `ModelEngine` / `AgeEngine` / `FocusSession` / `Experiment` | 不变（只读；`EngineService` 加一个访问器不改数值） |
| Storage schema | 不变（只用事件表） |
| 新事件种类 | `"actionDecision"`、`"actionAdoption"`、`"actionTriggerCalibration"`、`"actionFeedback"` |
| SharedDefaults 新键 | `"action.triggerCalibration"`、`"action.weeklyCache"` |
| 动作码（`ActionID.rawValue`，事件里的稳定键） | `"A"` 走 N 分钟、`"B"` X 点前躺下、`"C"` 多睡 M 分钟、`"D"` 别上强度、`"E"` 这样保持、`"W"` 本周补一次户外有氧 |

### 偏离量的来源（每个触发源读哪个字段）

| 量 | 用于 | 精确来源 | 口径说明 |
|---|---|---|---|
| 急性黄 / 红 | 急性激活（限制） | `DailyEngineOutput.acuteIsYellow`、`.cusumIsRed`（`engineRun` 事件）；R3 撤销取 `EngineService.currentRelabels()` 里的 `.transientImmune` | 红夜被改标 TRANSIENT_IMMUNE 后不算 |
| 7 日 ln rMSSD 相对 SWC 带 | D（`hrvBelowBand`） | `DailyEngineOutput.band == .below` | 规格 5.5；带未建立为 `.unavailable` |
| Kiviniemi 日级触发 + 单夜偏离 | D（`hrvDailyDrop`） | `DailyEngineOutput.kiviniemiTrigger` ∧ `features[.lnRMSSD]?.deviationFromLevel ≤ −0.23` | d_t 是规格 5.4 专为「动作触发」定义的量；0.23 = 规格 6.5 单夜 MDC95（裁定 R-A5） |
| 前两个白天的 strain | D（`consecutiveHardDays`） | `CycleRecord.strain` of 周期 t−1、t−2 | P90 与 `ContextLabelSequencer.strainPercentile90(rows:at:t)` 同窗同法（周期 t−60…t−1，≥ 14 个） |
| 步数行为漂移 | A（`stepsDrift`） | `DailyEngineOutput.behaviorFindings` 里 `key == .steps` 的发现 | 行为层自带「急性红后 14 天屏蔽」（引擎 `lastRedDay`） |
| 昨日行为项岁当量 Y | A（`behaviorAge`，触发 2） | `MicrolifeConverter.stepsYears(steps:ageYears:)` + `MicrolifeConverter.sleepYears(totalSleepTime:)` | 步数 = 周期 N−1 的 `AppleDailyRecord.steps`，TST = 周期 N 主睡眠的 `totalSleepTime`（与 `AgeService` 的「昨日行为项」同一配对）；**表口径，不乘 r·w**（裁定 R-A1） |
| 微生命 | A（`microlifeDip`，触发 3） | `DailySettlementSnapshot.microlives`、`.microlivesIsEvaluable`、`.contextLabels` | TRAVEL 日不可评估（规格 6.6） |
| 入睡时刻 | B（`lateOnset`）、X | 周期主睡眠（`MainSleepIndex.mainSleep(for:recovery:)`）的 `start` + `timezoneOffset` → 当地钟点分钟 | 环形中位，与 `CovariateBuilder.medianSleepOnsetSecondsOfDay` 同一算法（测试对拍） |
| 睡眠中点、TST | X | 同上主睡眠的 `start`、`end`、`totalSleepTime` | 中点 = start + (end − start)/2，当地钟点 |
| 睡眠需求 | C（`sleepDebt`）、M | 主睡眠的 `SleepRecord.sleepNeeded` − `totalSleepTime` | WHOOP 个体化睡眠需求（规格 8.2 原文） |
| 典型步数 | N | 近 28 天（按 dayIndex）非 TRAVEL 日的 `AppleDailyRecord.steps` 中位数 | 裁定 R-A7 |
| VO2 max 最近合格样本 | W（`vo2Stale`） | `HealthKitSource.vo2MaxSamples(from:to:)`，合格口径同 `AgeInputsBuilder.qualifiedVO2Samples`（有限、落在 `AgeParameters.Metric.VO2Max.clampRange`） | 该函数提为 `public` 复用，不另写 |
| 长期层有氧指标恶化 | W（`aerobicDecline`） | `finding` 事件里 `LongTermFinding` 的 `key ∈ {.vo2Max, .walkingSpeed}` 且 `isImprovement == false` | 规格 8.2 W「VO2 max 或步速长期变点向下」 |

### 与专注会话、实验、通知的接口（一页说清）

- **专注会话**：动作引擎**只读**会话，从不改节奏。A 的投放 = 当日读书会话里已开始的走动段分钟累计（规格 8.2 载体表「当日走动段累计 ≥ N 即投放完成」）；会话内采纳 = 走动段的 `ExperimentUnit.walkAdopted`（步数 ≥ 80 × 段长，Task 8 已落库）。D 的会话载体就是现有的 `Rhythm.standard(for: tier)`（Care / Recover 档走动 10 分钟），由今晨状态档决定，动作引擎不参与。
- **实验**：A 与 D 经会话投放，其「剂量」（走动段 5 / 10 分钟、读段 25 / 50 分钟）归实验随机化（规格 9.2），动作引擎不覆盖、不读实验状态；B / C 不随机化，照常在字幕行写动作；W 走周报。中性观察句第一版**没有产生方**（类型保留）——规格 9.2 那半句与 10.6 同日重写的原文冲突，见裁定 R-A3。动作决定与实验单元按 `cycleID` 可连接（Mac 工具做调节分析用），两边都不为对方加字段。急性口径两边不同是有意的：实验只排除 R2 当日的单元（9.2 原文，`acuteIsYellow`），动作的限制按安全方向放宽到「红后 7 天」（R-A16）。
- **通知**：日动作**永不推送**（规格 8.3「不推送」、7.4「组件永不推送」）。W 经 `NotificationCoordinator` 的新注入口进 `WeeklyDigestPolicy.select(… weeklyAction:)`，`NotificationFacts` 加 `actionID`；只有 W 的周报的「有用 / 无关」反馈改落 `actionFeedback`（现在是直接丢弃），不进检测器 PPV。

### 设计裁定总表（规格矛盾与缺口；地基闸请 Roger 过目 R-A1、R-A2、R-A3、R-A4）

| # | 规格原文 | 问题 | 裁定 | 翻转成本 |
|---|---|---|---|---|
| R-A1 | 8.1 触发 2「昨日行为项等效年龄偏移 ≥ +1.5 岁且连续 2 天」 | 按 6.6 的 Δ_behavior = Σ r·w·years，上界 = 0.5·0.5·2.2 + 0.85·0.4·1.3 = **0.99 岁**（r 高端、b 低端的最宽角 1.17），1.5 **永远到不了**，触发 2 是死代码 | 用 6.6 表「换算（b = 0.09）」列的**表岁当量**之和 Y = stepsYears + sleepYears（不乘 r·w），阈值 1.5 可达（< 60 岁约 ≤ 4,640 步，或短睡 + ≤ 5,820 步）；再按规格 8.1 的「≤ 1 次 / 30 天」在前 60 天回放校准（Task 15） | `TriggerEvaluator.behaviorTableYears` 一处 + 网格 |
| R-A2 | 8.3 第二层「同一触发源对应多条候选时由第 9 节的随机化决定显示与否」 | 9.2 已于 2026-09-18 改为按读段随机化节奏，「没有不显示的对照臂」，第二层无所依托；多源同日也没规则 | 固定优先级 **D > A > B > C**：安全在前（D 是恢复不足或负荷过高时的护栏，说错方向的代价高于少一次走路提示），其余按 Roger 的杠杆顺序「日间活动 > 睡眠 > 运动」；B 先于 C：两者常同日（晚睡导致欠觉），B 指向原因且是具体钟点（8.5「具体可完成」） | `ActionConstants.Priority` 一行 |
| R-A3 | 9.2「B / C / W 不随机化，对应字幕行位置显示**中性观察句**」 | 与同日重写的 10.6「动作里的参数（走 25 分钟、**23:00 前躺下**）允许出现在字幕行」、8.2 载体表「B / C 20:00 写字幕行，不变」、8.5 示例、14「第 12 周周动作 W」直接冲突；W 本来就没有字幕位 | B / C 照常写动作文本；W 走周报「一件事」；中性观察句第一版无产生方（`SubtitleKind.neutralObservation` 保留）。那半句读作旧对照臂的残留 | 若 Roger 按字面裁：只改 Task 14 的 `ActionSubtitle`（B / C 的两个时窗换成观察句模板），决定、冷却、采纳都不动 |
| R-A4 | 8.2 D 候选含「急性黄色以上」；7.4 / 10.6「急性层的任何状态都不写字幕行、画面无变化」；8.2 E「急性日默认」 | D 写字幕等于把急性状态写上画面 | 急性激活日只允许 {D, E}：D 仅在它**自己的非急性来源**（带下 / 单夜骤降 / 连续高强度）也成立时出；只有急性 → **E 空行**。急性的「别上强度」由坡度（Recover 档 18°）与 Recover 节奏（25 / 10）承载，字幕不写 | 选择器一处 |
| R-A5 | 8.2 D「或 Kiviniemi 日级触发」 | 回放：Kiviniemi 两条「或」约 21% 的夜（`docs/replay-results.md` 4.6），D 会每 5 天出一次；规格 6.5「单夜 ln rMSSD 变化 < 0.23 不作为任何组件文案的依据」 | Kiviniemi 须同时 d_t(lnRMSSD) ≤ −0.23 才算 D 的来源（回放 5.6 建议的收紧方向，且直接落实 6.5） | 常量 + 一个条件 |
| R-A6 | 8.2 D 参数「硬约束（Javaloyes 2019）：连续中高强度日 ≤ 2，连续完全休息日 ≤ 2」 | 写在参数列，没说怎么用 | 前者按 Javaloyes 的 HRV 引导训练读作 D 的一个来源：前两个白天 WHOOP strain 都 ≥ 个人 P90（TRAINING 同一阈值）→ 今天 D；后者即 D 最多连续 2 天（与冷却「连续 ≤ 2」重合，单独一条测试钉住出处）。「中高强度」取 P90 而不是另立 P75：不新增参数，进校准清单 | 常量 |
| R-A7 | 8.2 A「冷启动无个人 β 时 N = 25」；N = clamp(round_up_5(达标缺口 / 100), 15, 45) | N 的公式里没有 β；「达标缺口」没定义基准 | 按 5.3 / 14「第 90 夜个人 β 可进入动作参数」字面：打分夜 < 90 时 N = 25；之后缺口 = 目标（< 60 岁 8,000、≥ 60 岁 6,000）− 近 28 天非 TRAVEL 日步数中位数（≥ 14 天，否则 25）；缺口 ≤ 0 取 15。附录 A 建议规格删去「个人 β」字样 | 参数函数一处 |
| R-A8 | 8.2 B「昨夜入睡偏离 60 日中位数 > 60 分钟」 | 方向未定 | 只认**晚于**中位 > 60 分钟：动作是「X 前躺下」，早睡给它没有意义（早睡多是生病或补觉） | 一个符号 |
| R-A9 | 8.1「触发（三选一）」vs 8.3 第一层把入睡偏离、睡眠不足、HRV 带外也列为触发源 | 两种读法 | 8.3 的映射是可执行定义：每个源一条动作；8.1 的触发 2、3 是 A 的两个派生来源，触发 1 覆盖其余 | — |
| R-A10 | 8.2 X「粒度 30 分钟」；M 无粒度 | 取整方式 | X 取最近的 30 分钟格、并列取早；M 四舍五入到 10 分钟再 clamp（8.5 示例「多睡 40 分钟」） | 常量 |
| R-A11 | 8.3「只在结算后至当日 12:00 写入；B、C 由 timeline 在 20:00 再渲染一次」 | 显示到何时、12:00 后结算的 B / C 怎么办、隔夜何时清 | 早窗 [决定, 20:00)（仅当决定早于 12:00）；B / C 另有晚窗 [max(20:00, 决定), 次日 04:00)，**不受 12:00 门限**（晚间动作的时段本来就在 20:00）；A / D / E 在 20:00 清空；A 投放完成即清空。04:00 保证昨晚的「前躺下」不带进今天（10.6「绝不用旧值冒充今日值」），残留至多一次刷新间隔、且在夜里 | `ActionConstants.Subtitle` |
| R-A12 | 8.3「周动作每周最多一条」 | 没有周冷却，VO2 长期没样本的人会每周收到 W | W 连续 ≤ 2 周、8 周内 ≤ 3 次（与日冷却同比例：5 / 14 ≈ 3 / 8） | 常量 |
| R-A13 | 8.1「健康期触发率目标 ≤ 1 次 / 30 天，用用户自身前 60 天数据回放校准」 | 滚动还是一次；网格；全超怎么办 | **只校准一次**（首个打分日起第 60 天之后的首次结算），只看首 60 天：滚动重校会让绝对阈值跟着变差的行为上调，正好在最该提醒时变哑。取满足目标的最小网格值；全超取最严值并记 `cappedAtStrictest`；计数日 < 30 保持规格值。重新冷启动（首个打分日变了）重校 | Task 15 |
| R-A14 | 8.2 A「步数行为漂移」 | 行为层周更，漂移源持续多久 | 发现当天起 7 天（到下一次周评估；仍在漂移下周会再出发现） | 常量 |
| R-A15 | 用户委托「设备不一致」抑制 | 动作的来源里只有急性分支读 RHR，而急性分支只做限制 | 设备不一致**不改选择**：放开急性限制就是在 RHR 读数不可信时放出走路类动作——方向不对；RHR 长期发现不是任何动作的来源（W 只看 VO2 max 与步速）。决定里记一位 `deviceInconsistent` 供复盘 | — |
| R-A16 | 8.1「急性层 R2 激活期间」 | 激活期的边界 | 当夜 `acuteIsYellow`，或 [t−6, t] 内有未被 R3 撤销的红夜（与 Task 12 急性事件「7 天链式」同一时间尺度） | 常量 |
| R-A17 | 8.2 E「好转日」 | 未定义 | 昨天投放了 X ∈ {A, B, C, D}、昨天的 X 已判「采纳」、今天 X 的来源全都不成立、今天非急性 → E 巩固句（按 X 选句，如 C 之后「昨晚睡够了，今天照旧」）；其余 E 为空行 | 选择器一处 |
| R-A18 | Task 12「只有周动作时层记在行为层，ActionEngine 接入时再定反馈归属」 | — | 只有 W 的周报的反馈落 `actionFeedback`，不进检测器 PPV（现状是丢弃） | 协调器一处 |
| R-A19 | 8.2 采纳信号；Task 15 实现注「读不到传 nil → 不可判」 | 一次锁屏读失败、一次没打分的早晨就把决定永久记成「不可判」，采纳率的分母系统性偏 | **顺延**（Task 16）：窗口已关但输入这次取不到——HealthKit 读失败、读库失败、次夜已结算却仍是临时结算而 C 要的 TST 未打分——不落事件，下一次结算成功后再判；名义关闭时刻（A / D / W 为 `closesAt`，B / C 为决定当地日的次日零点）+ 72 h 仍取不到才落 `unassessable`，证据记原因码（`readFailed` / `inputPending`）与 `deferralExpired`。WHOOP 锻炼没有拉取水位（只在当日预算有余量时拉），「当天的 WHOOP 锻炼还没拉到」判不出、不顺延——已知缺口，记在账本 | `AppCoreConstants.Action.adoptionDeferralLimit` 一个常量 + `ActionService+Adoption` 一处 |
| R-A20 | 8.4 D「HRV 基线 ≥ 3 周（约 19 有效夜）」 | 累计数要整表解 `engineRun`（每条约 10 KB，三年约 11 MB） | 在读库窗（近 74 天，`AppCoreConstants.Action.historyLookbackDays`）的引擎输出里数：首个打分日后 74 天内即累计值，之后是近 74 天的下界——近 74 天连 19 个有效 HRV 夜都没有，SWC 带与单夜骤降本来也判不出 | `ActionService.decide` 一处 |
| R-A21 | Task 14 规则 F「措辞按已发 W 的 variant 轮换」 | 送出的周报只记文案与动作码（`NotificationFacts.action` / `actionID`），没有 variant | 按送出的文案对回 W 的模板得 variant；对不上（UI 阶段改了模板）按 0 | `ActionService+Weekly` 一处；或给 `NotificationFacts` 加 `actionVariant`（阶段 5 copy-en 已按后者做，裁定 R-P5-A5 取代本条：新记录带 `actionVariant`，旧记录按文字对回，中英文都试） |
| R-A22 | Task 16 规则 D「`eveningSubtitle` = `lines.fromEvening`」 | 最新结算还是昨天的（今天的周期还没结算）时，昨天 B / C 的晚间行会被挂到今天 20:00 的条目上 | `ActionLineReader` 只在决定的晚窗延伸过今天的 20:00 时给晚间行，否则 ""（20:00 清空）；此刻那一行照时窗（昨晚的晚窗到今晨 04:00） | 读取器一处 |
| R-A23 | Task 16 规则 B「重算结果相同 → 不落」 | 「相同」的口径：时窗随决定时刻而变，每次重算都不同 | 比显示内容：动作、参数、措辞序号、巩固对象、文案；时窗与判定细节不比（首条显示过的为准） | `ActionService.sameOutcome` 一处 |
| R-A24 | 「偏离量的来源」表「周期 N − 1 的步数 / strain」 | 没戴 WHOOP 的夜插了占位行时，「N − 1」指上一个真实周期还是上一行 | 指引擎的上一行（`FeatureRowBuilder` 同一套行、同一 Apple 日聚合单日口径）；上一行是占位行 → 昨日步数与前一白天 strain 为 nil（规格 4.4 不插值）；`dayIndex` 用最近一次运行写的 `engineRun` 对齐（回填插入更早的周期后整体平移，投放记录按周期号对回当前下标） | `ActionInputsBuilder` 一处 |
| R-A25 | 8.1「用用户自身前 60 天数据回放校准」；R-A13「只校准一次」（收口闸，2026-09-24） | 首次装机的 90 天回填只写周期、睡眠、Apple 日聚合与 `engineRun`，不写结算；校准只数有结算的日子，新用户的首 60 天全是回填来的——两个触发都「计数日 < 30」保持规格值，而 `isDue` 只看首个打分日变没变、永不重跑：第一天就烧掉 | 校准用窗内**每一天**触发输入齐的日子：没有结算、有引擎输出的行也出 `ActionDay`（`ActionInputsBuilder.calibrationDays`，只在校准路径里用；日常决定照旧只用有结算的）。触发 2 的 Y（昨日步数 + 昨夜 TST）回填日本来就有；触发 3 的微生命是结算同一纯函数（`DailyMicrolifeSettler.settle`：同一行的昨日步数、昨夜主睡眠 TST、引擎标签、同一档案与寿命表）的结果，按它重建（寿命表缺时没有，与年龄结算退回骨架一致；与当时真结算的值只在上一行是占位行时不同）。不另设「首个结算日起再跑一次」：那要在状态里多记锚点与一次性标志，新用户还得再等 60 天。仍只校准一次：输入齐了之后的「计数日 < 30」是真的缺数据；唯一的例外是旧口径（只数结算日）两个触发都 `insufficientData` 的那一次——回填窗上的空跑，已经跑过 195d4ed 的设备上会有——不作数（`TriggerCalibrationState.isBinding`），到期按新口径重跑一次，新事件带 `countsUnsettledRows`；旧口径里有一个触发校准出了值的照旧作数、不重跑。同一首个打分日已有作数的校准事件 → 照事件恢复状态，不重算、不再落（被杀在落事件与存状态之间、另一个实例抢先、加密备份恢复——状态键不进备份，事件进）；落事件是库里原子的「没有才落」 | `ActionService.calibrateIfDue` + `ActionInputsBuilder.calibrationDays` + `TriggerCalibrationState.isBinding` |
| R-A26 | Task 16 规则 B「修正、迟到的 Apple 数据不改已显示的动作」（收口闸，2026-09-24） | 14:30 临时结算（睡眠未打分、TST 缺）决定 E，那时字幕是「等待 WHOOP 打分」，E 从没上过屏；15:00 打分到了（`corrected`），C 该在今晚的晚窗出，粘性却保住了这条没显示过的 E | 粘性只保护**上得了屏**的决定：决定时字幕行被系统状态句占着（`SubtitleComposer.systemState` 非 nil——临时结算或需要重新连接 WHOOP，与场景写快照同一判定）的决定记 `maskedBySystemState = true`；下一次上得了屏的结算的重算替代它，内容相同也替代（替代的这条才是上屏的那条，之后照常粘住；不替代的话它一直带着「上不了屏」，之后的修正会换掉已显示过的动作），`supersedesDecidedAt` = 被替代那条的决定时刻。仍上不了屏的重算照旧（只有安全降级追加，安全降级不变）。`maskedBySystemState` 只在为真时编码，旧事件与可上屏的决定逐位不变。**修订（收口尾项，2026-09-24）**：一整天都上不了屏、从没被替代的决定不算投放——`DailyActionDecision.isIssued` 在 `isMasked` 时为 false，于是不进冷却与措辞轮换的计数（`issued` 为 nil）、没有采纳窗口（`AdoptionJudge.window` 为 nil，与 E 同）、昨天的它不出巩固句；被替代时算的是替代的那条。只看决定自己的标志，同一份事件表逐位同一结论；选择器不产生这个标志，`ActionSelector.replay` 的逐位相同只对没有这种决定的历史成立（与粘性同一类前提，已写进 `replay` 注释）。判不清的那一种（需要重连的标志在两次结算之间解除，字幕换回后它可能上过屏）按没投放算：少数一次冷却，不给可能没显示过的动作记采纳 | `ActionService.recordable` 一处；修订：`DailyActionDecision.isIssued` 一处 |
| R-A27 | 规格 11.4 触发与组合根的档案重建（收口尾项，2026-09-24） | 档案变化时组合根重建引擎服务、编排器、动作服务、通知协调器与触发中枢，旧的只换引用：旧一代在飞的流水线（BG 结算到一半、重放到一半、首次回填）照跑，新一代的第一次运行就是 `profileChanged` 全量重放——两个 `EngineService` / `SettlementCoordinator` 交错写快照、检查点、`engineRun` 与结算；各实例的串行只管自己 | 组合根只建一个**代际闸**（`PipelineGate`），每一代中枢构造时签发新的一代；碰引擎或结算的入口（触发 2、3、睡眠观察者的结算、触发 4、首次回填）先拿本代通行证。同一代并发放行（代内的在飞合并、场景刷新合并不变，不多打 WHOOP 请求）；新一代等更早各代交还，旧一代在新一代签发后不再开始新的流水线（入口直接返回）；限时的几步（BG 结算与回填、动作一步）超时后由通行证持有（`TriggerHub.bounded`），跑完才算交还。不用单一串行队列：代内并发本来就安全，全串行会让解锁即回前台两次结算各打一遍 WHOOP、挂住的一步拖住之后每个触发。旧一代挂住时新一代最多等 `AppCoreConstants.Pipeline.handoverTimeout` = 30 s（校准清单第 41 条），到时记 notice、退回重建之前的行为。不含：周报经通知协调器调的 W 候选（限时后仍在跑的只读库与写本周缓存） | `PipelineGate` + `TriggerHub.gated` / `bounded` + 组合根一处 |
| R-A28 | 契约修订第 7 条（R-17-2 事件集合）（收口尾项，2026-09-24） | 重放时事件集合含上次的最后一行（它的白天字段今天才齐）与同日重跑的目标：它们的 degraded 每次重记一遍；Mac 报告的降级直方图、「事件」一栏的 degraded 计数与调试页最近事件都按条数算 | `EngineService` 写每日降级（引擎输出的与 R-17-4 配对不一致）前按 (周期, key) 查这几个周期已记过的，记过的不再落（与补登换设备日期的补落同一种去重）；重算后新出现的 key 照落，不再出现的 key 旧的那条留着（降级是当时的事实）。读已记的失败只记日志、照落。finding 不在这次范围（周报按候选挑一条，重复不改结果） | `EngineService.run` 一处 + `VitalsStore.events(kind:cycleIDs:)` |

---

## 接口契约总览

各任务 Produces 的签名是唯一真相；后续任务的 Consumes 逐字引用。

| 类型 | 定义于 | 消费于 |
|---|---|---|
| `ActionEngine`、`ActionID`、`ActionCadence`、`ActionCarrier`、`ActionEntry`、`ActionLibrary`、`TriggerSource`、`ActionParameters`、`SleepNight`、`EngineSlice`、`ActionDay`、`TriggerThresholds`、`TriggerContext`、`TriggerQuantities`、`TriggerEvaluation`、`TriggerEvaluator`、`ActionParameterCalculator`、`ActionColdStart`、`CircularMinutes`、`AdoptionOutcome`、`ActionConstants` | Task 13 | Task 14–16 |
| `IssuedAction`、`SubtitleWindow`、`BlockReason`、`BlockedCandidate`、`DailyActionDecision`、`DayDecisionInputs`、`ActionSelector`、`ActionCopy`、`SubtitleKind`、`ActionLines`、`ActionSubtitle`、`WalkProgress`、`WeeklyActionInputs`、`IssuedWeeklyAction`、`WeeklyActionDecision`、`WeeklyActionSelector` | Task 14 | Task 15、16 |
| `ActionAdoption`、`AdoptionWindow`、`AdoptionJudge`、`CalibrationOutcome`、`GridPoint`、`TriggerCalibrationRun`、`TriggerCalibrationState`、`TriggerCalibrator` | Task 15 | Task 16 |
| `EngineService.firstScoredDayIndex()`、`SceneSnapshot.eveningSubtitle`、`SubtitleComposer.subtitle(…action:)`、`NotificationFacts.actionID`、`ActionInputsBuilder`、`ActionLineReader`、`ActionService`、`ActionWiring` | Task 16 | UI 阶段、Mac 工具 |

## 任务索引

| # | 任务 | 包 / target | 规格 | 预计测试 |
|---|---|---|---|---|
| 13 | ActionEngine 包：动作库、触发源判定、偏离量、参数、冷启动开放 | ActionEngine | 8.1, 8.2, 8.4, 5.4, 6.5 | 21 |
| 14 | 选择：急性限制、优先级、冷却、措辞轮换、字幕时窗、周动作、回放 | ActionEngine | 8.1–8.3, 8.5, 10.6 | 23 |
| 15 | 采纳判定与派生触发的健康期校准 | ActionEngine | 8.1, 8.2 | 14 |
| 16 | 落库与接线：事件与粘性决定、输入组装、触发中枢、字幕与 20:00 条目、周报口 | AppCore, Ingestion, SceneEngine, WidgetCore, App/ | 7.4, 8.3, 10.6, 11.1 | 20 |
| | **合计** | | | **78** |

依赖：13 → 14 → 16；13 → 15 → 16。14 与 15 可并行（15 只用 13 的类型；14 的 E 巩固句只消费 `AdoptionOutcome` 这个值，不调判定函数）。建议执行顺序即序号。与阶段 4 的并行修复分支（p4fix-*）可能在 `NotificationCoordinator`、`TriggerHub`、`SceneService.init` 上冲突：本计划在这三处只加可选参数（带缺省 nil），冲突按参数合并。

---

## Task 13：ActionEngine 包——动作库、触发源判定、偏离量、参数、冷启动开放

**目标**：规格 8.1、8.2（候选条件与参数列）、8.4 落成纯函数：给定截至今天的逐日输入，确定性地给出今天成立的触发源、每个源的偏离量（审计用）、不可评估的源、急性是否激活、动作参数、冷启动是否开放。本任务不做选择。

**Files**
- `Package.swift`（`ActionEngine` product 与 target，依赖 VitalsCore、ModelEngine、AgeEngine、FocusSession；`ActionEngineTests` 依赖 ActionEngine、ModelEngine、AgeEngine、FocusSession、VitalsCore、TestSupport）
- `project.yml`（app 的 products 加 `ActionEngine`；`DualVitalsKit-Package` scheme 测试列表加 `ActionEngineTests`，注释里的「15 个 testTarget」改 16；跑 xcodegen）
- `Sources/ActionEngine/`：`ActionEngine.swift`、`ActionConstants.swift`、`ActionConstants+Triggers.swift`、`ActionConstants+Parameters.swift`、`ActionConstants+ColdStart.swift`、`ActionID.swift`、`ActionCadence.swift`、`ActionCarrier.swift`、`ActionEntry.swift`、`ActionLibrary.swift`、`TriggerSource.swift`、`ActionParameters.swift`、`SleepNight.swift`、`EngineSlice.swift`、`ActionDay.swift`、`TriggerThresholds.swift`、`TriggerContext.swift`、`TriggerQuantities.swift`、`TriggerEvaluation.swift`、`TriggerEvaluator.swift`、`TriggerEvaluator+Derived.swift`、`ActionParameterCalculator.swift`、`ActionColdStart.swift`、`CircularMinutes.swift`、`AdoptionOutcome.swift`
- `Tests/ActionEngineTests/`（夹具：`ActionDayFixtures.swift` 造连续 dayIndex 的序列）

**Interfaces**

Consumes：`DailyEngineOutput.{activeLayers, labels, acuteIsYellow, cusumIsRed, band, kiviniemiTrigger, features, behaviorFindings, longTermFindings}`、`BandPosition`、`FeatureKey`、`ActiveLayers`、`ContextLabel.pausesActionTriggerCounting`、`MicrolifeConverter.{stepsYears(steps:ageYears:), sleepYears(totalSleepTime:), stepsTermYears, sleepTermYears}`（后两个只在 R-A1 的钉住测试里用）、`AgeParameters.Microlife.{Steps, Sleep}`、`AgeParameters.Metric.VO2Max.staleAfterDays`、`DeterministicStats.{percentile, median}`。P90 的分位 0.9 在 `ActionConstants.Triggers` 里另写一份（`ActionEngine` 不依赖 Ingestion），与 `ContextLabelSequencer.strainPercentile` 的相等由 Task 16 的常量相等测试钉住。

Produces：
```swift
public enum ActionEngine { public static let version = "1.0.0"; public static let libraryTag = "actions-v1" }
public enum ActionID: String, Sendable, Codable, CaseIterable, Hashable {
    case walk = "A", bedtime = "B", extraSleep = "C", easyDay = "D", hold = "E", weeklyAerobic = "W"
}
public enum ActionCadence: String, Sendable, Codable { case daily, weekly }
public enum ActionCarrier: String, Sendable, Codable { case sessionWalks, slopeAndRhythm, morningLine, eveningLine, weeklyDigest }
public struct ActionEntry: Sendable, Equatable {
    public let id: ActionID
    public let cadence: ActionCadence
    public let carriers: [ActionCarrier]          // 规格 8.2 载体表
    public let templates: [String]                // ≥ 2；占位符 {N} {X} {M}；E 的模板是空串（空行）
}
public enum ActionLibrary {
    public static let v1: [ActionEntry]           // 按 ActionID.allCases
    public static func entry(_ id: ActionID) -> ActionEntry
    /// E 巩固句：按昨日被采纳的动作选句（R-A17），每个 ≥ 2 句。
    public static let consolidation: [ActionID: [String]]
}
public enum TriggerSource: String, Sendable, Codable, CaseIterable, Hashable {
    case acute                                     // 只做限制，不映射动作
    case stepsDrift, behaviorAge, microlifeDip     // → A
    case lateOnset                                 // → B
    case sleepDebt                                 // → C
    case hrvBelowBand, hrvDailyDrop, consecutiveHardDays   // → D
    case aerobicDecline, vo2Stale                  // → W（只在周选择里评估）
    public var action: ActionID? { get }
}
public struct ActionParameters: Sendable, Equatable, Codable {
    public let walkMinutes: Int?                   // A：N
    public let bedtimeMinuteOfDay: Int?            // B：X，当地钟点分钟，30 的倍数，[0, 1440)
    public let extraSleepMinutes: Int?             // C：M，10 的倍数
    public static let none: ActionParameters
}
public struct SleepNight: Sendable, Equatable, Codable {
    public let onset: Date
    public let end: Date
    public let timezoneOffset: TimeInterval
    public let totalSleepTime: TimeInterval?
    public let sleepNeeded: TimeInterval?
    public var localOnsetMinute: Int { get }       // 按本记录自己的偏移（TRAVEL 时即目的地钟点）
    public var localMidpointMinute: Int { get }
}
public struct EngineSlice: Sendable, Equatable, Codable {
    public let activeLayers: ActiveLayers
    public let acuteIsYellow: Bool
    public let cusumIsRed: Bool
    public let band: BandPosition
    public let kiviniemiTrigger: Bool
    public let lnRMSSDDeviation: Double?
    public let hasLnRMSSDObservation: Bool         // D 的冷启动门数它
    public let stepsDecline: Bool                  // behaviorFindings 含 .steps
    public let aerobicDeclines: [FeatureKey]       // longTermFindings 中 vo2Max / walkingSpeed 且未好转，按 FeatureKey.allCases 序
    public init(output: DailyEngineOutput)
}
public struct ActionDay: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int                       // 引擎行下标（DailyEngineOutput.dayIndex），连续
    public let labels: Set<ContextLabel>           // 有效标签，已并入事后改标
    public let isProvisional: Bool
    public let engine: EngineSlice?
    public let yesterdaySteps: Double?             // 周期 N−1 的 Apple 白天
    public let lastNight: SleepNight?              // 周期 N 的主睡眠
    public let precedingDayStrain: Double?         // 周期 N−1 自己白天的 strain
    public let microlives: Double?
    public let microlivesEvaluable: Bool
}
public struct TriggerThresholds: Sendable, Equatable, Codable {
    public var behaviorAgeYears: Double            // θ₂，规格 1.5（表口径，R-A1）
    public var microlifeMargin: Double             // m₃，规格 1.0 微生命
    public static let spec: TriggerThresholds
}
public struct TriggerContext: Sendable, Equatable {
    public let ageYears: Double
    public let daysSinceFirstScored: Int           // 与 ActiveLayers 同一钟（EngineService.firstScoredDayIndex）
    public let scoredNights: Int
    public let hrvNights: Int                      // 有 ln rMSSD 观测的夜
    public let thresholds: TriggerThresholds
    public let revisedTransientDays: Set<Int>      // 被 R3 改标 TRANSIENT_IMMUNE 的 dayIndex
    public init(...)
}
public struct TriggerQuantities: Sendable, Equatable, Codable {
    public var behaviorTableYears: Double?
    public var microlifeMean7: Double?
    public var microlifeMedian60: Double?
    public var onsetDeviationMinutes: Double?
    public var sleepDebtMinutes: Double?
    public var lnRMSSDDeviation: Double?
    public var strainP90: Double?
    public var typicalSteps: Double?
}
public struct TriggerEvaluation: Sendable, Equatable, Codable {
    public let sources: [TriggerSource]            // 成立的，按 allCases 序；不含 aerobicDecline / vo2Stale
    public let notEvaluable: [TriggerSource]
    public let acuteActive: Bool
    public let countedDay: Bool                    // 今天是否派生触发的计数日
    public let quantities: TriggerQuantities
}
public enum TriggerEvaluator {
    /// history：严格早于 today 的日子（任意顺序，函数内按 dayIndex 排序）。
    public static func evaluate(today: ActionDay, history: [ActionDay], context: TriggerContext) -> TriggerEvaluation
    public static func behaviorTableYears(steps: Double?, totalSleepTime: TimeInterval?, ageYears: Double) -> Double?
    public static func isCountedDay(_ day: ActionDay) -> Bool
    public static func behaviorAgeActive(today: ActionDay, history: [ActionDay], threshold: Double, ageYears: Double) -> Bool?
    public static func microlifeDipActive(today: ActionDay, history: [ActionDay], margin: Double) -> Bool?
    public static func isAcuteActive(today: ActionDay, history: [ActionDay], revised: Set<Int>) -> Bool
}
public enum ActionParameterCalculator {
    public static func walkMinutes(today: ActionDay, history: [ActionDay], ageYears: Double, scoredNights: Int) -> Int
    public static func bedtime(today: ActionDay, history: [ActionDay]) -> Int?
    public static func extraSleep(lastNight: SleepNight) -> Int?
}
public enum ActionColdStart {
    public static func isOpen(_ action: ActionID, daysSinceFirstScored: Int, hrvNights: Int, longTermActive: Bool, source: TriggerSource?) -> Bool
}
public enum CircularMinutes {
    public static func median(_ minutes: [Int]) -> Int?                 // 环形中位，与 CovariateBuilder 同算法
    public static func signedDifference(_ a: Int, from b: Int) -> Int   // (−720, 720]
}
public enum AdoptionOutcome: String, Sendable, Codable { case adopted, notAdopted, unassessable }
```

**规则 A：触发源判定表**（t = 今天的 dayIndex；「窗」一律按 dayIndex）

| 源 | 成立 | 不可评估 |
|---|---|---|
| acute（限制） | `engine.acuteIsYellow`，或 ∃ s ∈ [t−6, t]：`cusumIsRed(s)` ∧ s ∉ `revisedTransientDays`（R-A16） | 今天无 `engine` → 按不激活，`notEvaluable` 记 `.acute` |
| stepsDrift | ∃ s ∈ [t−6, t]：`engine(s).stepsDecline`（R-A14） | — |
| behaviorAge（触发 2） | 今天是计数日 ∧ Y_t ≥ θ₂ ∧ 上一个计数日的 Y ≥ θ₂ | 今天 Y 缺 |
| microlifeDip（触发 3） | 今天是计数日 ∧ mean7 < median60 − m₃ | mean7 的样本 < 5 或 median60 的样本 < 28 |
| lateOnset | `CircularMinutes.signedDifference(onset_t, from: 环形中位(onset, [t−60, t−1]))` > 60（R-A8） | 窗内有入睡的夜 < 14，或今晚主睡眠缺 |
| sleepDebt | `sleepNeeded − TST ≥ 30 min` ∧ TRAVEL ∉ labels（规格 8.1 禁忌） | 任一缺 |
| hrvBelowBand | `band == .below` | `band == .unavailable` |
| hrvDailyDrop | `kiviniemiTrigger` ∧ `lnRMSSDDeviation ≤ −0.23`（R-A5） | deviation 缺 |
| consecutiveHardDays | `precedingDayStrain(t) ≥ P90` ∧ `precedingDayStrain(t−1) ≥ P90`（R-A6） | P90 样本 < 14，或 t−1 不在历史里，或任一 strain 缺 |

- **计数日**（规格 8.1 禁忌「计数器暂停而非清零」）：有 `ActionDay`、`labels ∩ {TRAVEL, TRAINING, EXOGENOUS, TRANSIENT_IMMUNE}` 为空（即 `ContextLabel.pausesActionTriggerCounting`）、且该触发要的输入齐（触发 2：Y；触发 3：`microlives` 且 `microlivesEvaluable`）。非计数日既不推进也不清零：触发 2 的「上一个计数日」跨过它往前找；触发 3 的 7 日窗跳过它往前补。往前找的上限：触发 2 的上一个计数日距今 ≤ 14 天（与规格 12「连续缺失 > 14 天重置检测器」同尺度，超出视为断链）；触发 3 的 mean7 取 [t−13, t] 里最近 7 个计数日（≥ 5 个）；median60 取 [t−59, t] 里的全部计数日（≥ 28 个）。暂停日当天两个派生触发都不成立。
- Y_t = `stepsYears(yesterdaySteps, age)` + `sleepYears(lastNight.totalSleepTime)`，任一缺为 nil。≥ 60 岁的步数节点平移沿用 AgeEngine（`over60Shift`），不另写。
- P90 = `DeterministicStats.percentile` 于 {`precedingDayStrain(s)` : s ∈ [t−59, t]}（= 周期 t−60…t−1 的 strain，恰是 `ContextLabelSequencer.strainPercentile90(rows:at:t)` 的窗），分位 0.9。

**规则 B：参数**

| 参数 | 公式 | 取不到时 |
|---|---|---|
| N（A） | `scoredNights < 90` → 25；否则 gap = target − median(`yesterdaySteps`，[t−27, t] 非 TRAVEL，≥ 14 个)，target = age < 60 ? 8,000 : 6,000；N = clamp(⌈gap / 100 / 5⌉ × 5, 15, 45)，gap ≤ 0 → 15（R-A7） | 样本不足 → 25 |
| X（B） | mid = 环形中位(`localMidpointMinute`，[t−59, t] 的主睡眠)；T = 中位 TST（同窗，有 TST 的夜）；X = 最近 30 分钟格(mid − T/2 + 30)，并列取早，mod 1440（R-A10） | 窗内 < 14 夜 → nil（B 不可出） |
| M（C） | raw = (sleepNeeded − TST) / 60；M = clamp(四舍五入到 10(raw), 30, 90) | 任一缺 → nil |

TRAVEL：X 的中位数按每夜自己的当地钟点算、X 按当地钟点给，因此跨时区后 X 自然落在目的地钟点（规格 8.1「按目的地时区的个人中位入睡时刻计算」）；不给 C（源已排除）。

**规则 C：冷启动开放**（规格 8.4、14；`daysSinceFirstScored` 与 `ActiveLayers` 同一钟）

| 动作 | 开放 |
|---|---|
| E | 恒开 |
| A、B、C | `daysSinceFirstScored ≥ 42`（第 6 周；派生触发同日起用） |
| D | `hrvNights ≥ 19`（「HRV 基线 ≥ 3 周，约 19 有效夜」；实际还要 SWC 带或急性层有输出） |
| W（vo2Stale） | `daysSinceFirstScored ≥ 84`（第 12 周） |
| W（aerobicDecline） | `activeLayers.longTerm`（第 27 周） |

**测试清单**
- `动作库：六条齐、原始值为规格字母、每条 ≥ 2 措辞、节奏与载体与规格 8.2 载体表一致`
- `源 → 动作映射与规格 8.3 第一层一致（acute 不映射）`
- `acute：当夜黄、7 天内红算激活；第 8 天不算；红夜被 R3 改标后不算`
- `stepsDrift：步数行为发现当天起 7 天有效，第 8 天失效`
- `behaviorAge 表口径黄金值：4,000 步 + 睡 7 h = 2.2；5,000 步 + 睡 5 h = 2.4；65 岁 3,000 步 + 睡 7 h = 1.1（节点平移 −2,000）`
- `R-A1 钉住：r·w 加权口径中心集合上界 0.99、最宽角 1.17，都 < 1.5`
- `behaviorAge：连续两个计数日 ≥ θ 成立；中间夹 TRAINING / TRAVEL / EXOGENOUS / TRANSIENT_IMMUNE 日暂停不清零；夹一个 < θ 的计数日清零；上一个计数日远于 14 天断链`
- `派生触发：暂停日当天不成立（LATE、WEEKEND、LUTEAL 不暂停）`
- `microlifeDip：7 个计数可评估日均值 < 60 日中位 − 1.0 成立；TRAVEL 日不入窗；样本不足不可评估`
- `窗口按 dayIndex 取：缺结算的日子不让 60 日窗跨出 60 天`
- `lateOnset：晚 70 分钟成立；早 90 分钟不成立；跨午夜（中位 23:40、昨夜 00:50）按环形差 70 分钟`
- `环形中位与 CovariateBuilder.medianSleepOnsetSecondsOfDay 在同一组夜上同一数`
- `sleepDebt：差 30 分钟成立、29 不成立；TRAVEL 夜不成立；sleepNeeded 缺不可评估`
- `hrvBelowBand / hrvDailyDrop：带下成立；Kiviniemi 且 d = −0.25 成立；Kiviniemi 但 d = −0.20 不成立（规格 6.5）`
- `consecutiveHardDays：前两个白天都 ≥ P90 成立、只一个不成立；P90 样本 < 14 不可评估`
- `N 黄金值：打分夜 89 → 25；中位 5,200 → 30；8,500 → 15；2,000 → 45；≥ 60 岁目标 6,000`
- `X 黄金值：中点中位 03:15、TST 中位 7 h 20 min → 00:05 → 00:00（并列取早的格另测 23:45 → 23:30）；TRAVEL 夜按各自当地钟点`
- `M 黄金值：44 → 40；45 → 50；130 → 90；30 → 30`
- `冷启动开放：第 41 天 A/B/C 关、第 42 天开；D 看 HRV 夜 18 / 19；W 两个开放点`
- `偏离量随判定一并给出；不可评估的源进 notEvaluable、不进 sources`
- `ActionDay / TriggerEvaluation Codable 往返 ==`

**变异验证**
1. Y 改用 r·w 加权（`stepsTermYears + sleepTermYears`）→ 「behaviorAge 表口径黄金值」红。
2. 暂停日清零计数（而非跳过）→ 「中间夹 TRAINING … 暂停不清零」红。
3. 去掉 hrvDailyDrop 的 d ≤ −0.23 条件 → 「Kiviniemi 但 d = −0.20 不成立」红。

**提交信息**：`feat(action): 动作引擎包——动作库 v1、触发源判定与偏离量、N / X / M 参数、冷启动开放（触发 2 用表岁当量）`

---

## Task 14：选择——急性限制、优先级、冷却、措辞轮换、字幕时窗、周动作、回放

**目标**：规格 8.1 禁忌、8.3 选择规则、8.5 文案、10.6 字幕行落成纯函数：每个周期恰好一条日决定（含 E），每周至多一条 W；可重放（回放一次跑完与逐日生产路径逐位相同）。

**Files**
- `Sources/ActionEngine/`：`ActionConstants+Cooldown.swift`、`ActionConstants+Subtitle.swift`、`ActionConstants+Weekly.swift`、`ActionConstants+Copy.swift`、`IssuedAction.swift`、`SubtitleWindow.swift`、`BlockReason.swift`、`BlockedCandidate.swift`、`DailyActionDecision.swift`、`DayDecisionInputs.swift`、`ActionSelector.swift`、`ActionSelector+Replay.swift`、`ActionCopy.swift`、`SubtitleKind.swift`、`ActionLines.swift`、`ActionSubtitle.swift`、`WalkProgress.swift`、`WeeklyActionInputs.swift`、`IssuedWeeklyAction.swift`、`WeeklyActionDecision.swift`、`WeeklyActionSelector.swift`
- `Tests/ActionEngineTests/`

**Interfaces**

Consumes：Task 13 全部；`FocusSessionState.{kind, plannedSegments, end}`、`Segment.{kind, start, end}`、`SegmentKind`、`FocusKind`。

Produces：
```swift
public struct IssuedAction: Sendable, Equatable, Codable {       // 已投放（有非空时窗）的 A–D 与 E 巩固句
    public let dayIndex: Int
    public let action: ActionID
    public let variant: Int
    public let consolidatedAfter: ActionID?                        // E 巩固句时 = 被巩固的动作
}
public struct SubtitleWindow: Sendable, Equatable, Codable { public let from: Date; public let until: Date; public let text: String }
public enum BlockReason: String, Sendable, Codable { case coldStart, acuteRestriction, cooldownConsecutive, cooldownWindow, lowerPriority, parameterUnavailable }
public struct BlockedCandidate: Sendable, Equatable, Codable { public let action: ActionID; public let source: TriggerSource; public let reason: BlockReason }
public struct DailyActionDecision: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int
    public let decidedAt: Date
    public let action: ActionID                    // A–E
    public let chosenSource: TriggerSource?
    public let parameters: ActionParameters
    public let variant: Int
    public let consolidatedAfter: ActionID?
    public let text: String?                       // E 空行为 nil
    public let morning: SubtitleWindow?
    public let evening: SubtitleWindow?
    public let evaluation: TriggerEvaluation
    public let blocked: [BlockedCandidate]
    public let deviceInconsistent: Bool
    public let engineVersion: String
    public let libraryTag: String
    public let supersedesDecidedAt: Date?          // Task 16 安全降级时填
    public var isIssued: Bool { get }              // morning 或 evening 非 nil
    public var issued: IssuedAction? { get }       // isIssued 时的冷却 / 轮换记录
}
public struct DayDecisionInputs: Sendable, Equatable {
    public let today: ActionDay
    public let history: [ActionDay]                // 严格早于今天，≥ 60 天（不足给多少算多少）
    public let issued: [IssuedAction]              // 严格早于今天的已投放记录，≥ 近 60 天
    public let yesterdayDecision: DailyActionDecision?
    public let yesterdayAdoption: AdoptionOutcome?
    public let context: TriggerContext
    public let deviceInconsistent: Bool
    public let decidedAt: Date
    public let calendar: Calendar                  // 当地 12:00 / 20:00 / 次日 04:00 用它
}
public enum ActionSelector {
    public static func decideDay(_ inputs: DayDecisionInputs) -> DailyActionDecision
    /// 从头逐日决定：第 k 天的 issued / yesterdayDecision 取自前 k−1 天的输出；adoption 由调用方按决定给。
    public static func replay(days: [ActionDay], decidedAt: (ActionDay) -> Date, context: (ActionDay) -> TriggerContext,
                              adoption: (DailyActionDecision) -> AdoptionOutcome?, deviceInconsistent: (ActionDay) -> Bool,
                              calendar: Calendar) -> [DailyActionDecision]
}
public enum ActionCopy {
    public static func render(_ action: ActionID, parameters: ActionParameters, variant: Int) -> String?
    public static func consolidation(after action: ActionID, variant: Int) -> String
    public static func clock(_ minuteOfDay: Int) -> String                 // "23:00"
    public static let forbiddenWords: [String]                             // 规格 8.5 与 7.4
}
public enum SubtitleKind: String, Sendable, Codable { case action, consolidation, neutralObservation, systemState }  // neutralObservation 第一版无产生方（R-A3）
public struct ActionLines: Sendable, Equatable {
    public let now: String?                        // 此刻应显示的动作行；nil = 无
    public let fromEvening: String?                // 今天 20:00 起的行：nil = 无决定（沿用基准），"" = 清空，其余 = 替换
}
public enum ActionSubtitle {
    public static func lines(decision: DailyActionDecision?, at: Date, walkedMinutes: Double) -> ActionLines
}
public enum WalkProgress {
    /// 当地日 `day` 内、读书会话里已开始的走动段分钟（截到 min(段尾, 会话 end, now)）。
    public static func walkedMinutes(sessions: [FocusSessionState], day: DateInterval, now: Date) -> Double
    /// 给 UI 画形状用（不出数字）：min(1, walked / N)；非 A 决定为 nil。
    public static func fraction(decision: DailyActionDecision, walkedMinutes: Double) -> Double?
}
public struct WeeklyActionInputs: Sendable, Equatable {
    public let weekIndex: Int
    public let deliverAt: Date
    public let daysSinceFirstScored: Int           // 按 deliverAt 算
    public let longTermActive: Bool
    public let aerobicDeclines: [FeatureKey]       // (deliverAt − 28 d, deliverAt] 内的长期层恶化发现
    public let lastQualifiedVO2At: Date?
    public let acuteActive: Bool
}
public struct IssuedWeeklyAction: Sendable, Equatable, Codable { public let weekIndex: Int; public let variant: Int }
public struct WeeklyActionDecision: Sendable, Equatable, Codable {
    public let weekIndex: Int
    public let deliverAt: Date
    public let action: ActionID?                   // .weeklyAerobic 或 nil
    public let variant: Int
    public let text: String?
    public let sources: [TriggerSource]
    public let blocked: [BlockedCandidate]
}
public enum WeeklyActionSelector {
    public static func decide(_ inputs: WeeklyActionInputs, issued: [IssuedWeeklyAction]) -> WeeklyActionDecision
}
```

**规则 A：日选择**（按序）
1. 候选 = {`source.action` : source ∈ evaluation.sources}，每个动作记下使它成立的第一个源（allCases 序）。冷启动未开放 → `blocked(coldStart)`。
2. **急性激活**（R-A16）：候选只留 D；A、B、C → `blocked(acuteRestriction)`。D 在这里只可能来自它自己的非急性来源（R-A4）。
3. **冷却**（规格 8.3「同一动作连续 ≤ 2 天，14 天内 ≤ 5 次」；D 的「连续 ≤ 2」同时是 Javaloyes 的连续休息上限，R-A6）：只数 `issued`（已投放）——昨天与前天（dayIndex t−1、t−2）都投放了同一动作 → `cooldownConsecutive`；[t−13, t−1] 内投放 ≥ 5 次 → `cooldownWindow`。
4. **参数**：B 的 X 为 nil、C 的 M 为 nil → `parameterUnavailable`。
5. **优先级** D > A > B > C（R-A2）：取第一个没被挡的，其余 → `lowerPriority`。
6. 都没有 → E：满足 R-A17 → 巩固句（按被巩固的动作选句）；否则空行（`text = nil`，没有时窗）。急性激活日 E 恒空行。
7. **设备不一致**（R-A15）：选择不变，`deviceInconsistent` 照抄输入。

**规则 B：措辞轮换**（规格 8.3「每条动作 ≥ 2 种等价措辞轮换」）：variant = (该动作最近一次 `issued` 的 variant + 1) mod 模板数，60 天内没投放过为 0；E 巩固句按 (E, consolidatedAfter) 分别轮换。无随机、可重放。

**规则 C：字幕时窗**（R-A11；时刻都按 `calendar` 的当地日）

| 决定 | 早窗 | 晚窗 |
|---|---|---|
| A、D、E 巩固句 | 决定 < 12:00 → [决定, 20:00) | 无（20:00 起清空） |
| B、C | 决定 < 12:00 → [决定, 20:00) | [max(20:00, 决定), 次日 04:00)，决定 < 次日 04:00 即有，**不受 12:00 门限** |
| E 空行 | 无 | 无 |

`ActionSubtitle.lines`：`now` = at 落在早窗或晚窗内的那一行，A 在 `walkedMinutes ≥ N` 后为 nil（投放完成）；`fromEvening` = 晚窗的文本，决定存在但无晚窗时为 `""`，决定为 nil 时 nil。

**规则 D：文案**（规格 8.5）：模板存 `ActionConstants.Copy`，每条动作 ≥ 2 句，例：A「今天走 {N} 分钟，够了」「走 {N} 分钟就好」；B「今晚 {X} 前躺下」「{X} 前上床」；C「今晚多睡 {M} 分钟」「今晚补 {M} 分钟觉」；D「今天别上强度」「今天轻松点动」；E 巩固句（C 之后）「昨晚睡够了，今天照旧」「睡够了，照旧就好」，A / B / D 之后各两句；W「本周补一次户外有氧」「这周出门快走或跑一次」。全部占位，UI 阶段定稿；测试只钉长度、禁用词、数字三条。

**规则 E：与会话的关系**：`WalkProgress` 只读 `FocusSessionState`；动作引擎不产生、不修改任何 `Rhythm`。无会话的日子 A 只有字幕这一个载体（规格 8.2）。

**规则 F：周选择**（规格 8.2 W、8.4、8.1 禁忌）
1. 源：`aerobicDecline`（`aerobicDeclines` 非空且 `longTermActive`）；`vo2Stale`（`daysSinceFirstScored ≥ 84` 且 `lastQualifiedVO2At` 为 nil 或早于 deliverAt − 28 天，`AgeParameters.Metric.VO2Max.staleAfterDays`）。
2. 急性激活 → `blocked(acuteRestriction)`（「禁用 A 与 W」）。
3. 周冷却（R-A12）：上两周（weekIndex w−1、w−2）都发了 W → `cooldownConsecutive`；[w−7, w−1] 内发了 ≥ 3 次 → `cooldownWindow`。只数**实际送出**的周报里带 W 的那些（Task 16 从 `notificationSent` 取）。
4. 措辞按已发 W 的 variant 轮换。

**测试清单**
- `单源：每个源给出对应动作、参数与文案`
- `优先级：D、A、B、C 四源同日成立取 D，其余记 lowerPriority`
- `急性激活：A/B/C 被挡；D 自身来源成立 → D；只有急性 → E 空行`
- `急性激活：W 被挡`
- `TRAVEL：C 不出，B 照常且 X 为目的地钟点`
- `冷却：同一动作连续第 3 天被挡，降到下一个候选`
- `冷却：[t−13, t−1] 内第 6 次被挡（按 dayIndex 窗，不按条数）`
- `冷却只数已投放：12:00 后决定的 A（无时窗）不算`
- `Javaloyes：D 最多连续 2 天，第 3 天换下一个候选或 E（R-A6 出处）`
- `措辞轮换：同一动作相邻两次投放措辞不同并循环；E 巩固句按被巩固的动作分别轮换`
- `E 巩固句：昨日 C 已采纳且今天 sleepDebt 不成立 → C 的巩固句；昨日未采纳、来源仍成立或今天急性 → 空行`
- `时窗：A/D/E 早窗 [决定, 20:00)；12:00 后决定无早窗`
- `时窗：B/C 早窗 + 晚窗 [20:00, 次日 04:00)；13:00 决定只有晚窗；20:30 决定晚窗从 20:30 起`
- `字幕：A 在当日走动段累计 ≥ N 后 now 为 nil`
- `字幕：fromEvening 对 A/D/E 为 ""、对 B/C 为晚窗文本、无决定为 nil；次日 04:00 后 now 为 nil`
- `文案：全部模板 × 参数极值（N 15/45、X 00:00–23:30 每格、M 30/90）≤ 12 字、无禁用词、除参数外无数字`
- `设备不一致：选择逐位不变，只多一位标记`
- `确定性：同一输入两次逐位相同；history 与 issued 乱序给入结果不变`
- `回放：replay 一次跑完与逐日 decideDay（历史取前几天的输出）逐位相同（120 天合成序列）`
- `周动作：第 84 天起 VO2 28 天无合格样本 → W；第 182 天起长期层 VO2 / 步速恶化 → W；好转与第 83 天不触发`
- `周冷却：连续 2 周后第 3 周被挡；8 周内第 4 次被挡`
- `走动进度：只数读书会话、只数已开始的走动段、跨午夜的会话按当地日切、提前结束按 end 截`
- `DailyActionDecision / WeeklyActionDecision Codable 往返 ==；未知动作码解码失败`

**变异验证**
1. 冷却数进未投放的决定 → 「冷却只数已投放」红。
2. 急性分支放出 A → 「急性激活：A/B/C 被挡」红。
3. 措辞恒取 0 → 「措辞轮换」红。

**提交信息**：`feat(action): 动作选择——急性只留 D / E、优先级 D > A > B > C、连续 2 天与 14 天 5 次冷却、措辞轮换、字幕早晚时窗、周动作 W 与周冷却、逐日回放`

---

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
    public static func window(for decision: DailyActionDecision, calendar: Calendar) -> AdoptionWindow?   // E 与没投放的决定为 nil
    public static func window(for decision: WeeklyActionDecision) -> AdoptionWindow?                     // 送达 + 7 天；不给 W 为 nil
    public static func weeklyInterval(deliverAt: Date) -> DateInterval                                   // [送达, 送达 + 7 天)
    public static func walk(minutes n: Int, adoptedWalkMinutes: Double, stepsWindowToday: Double?, stepsWindowYesterday: Double?) -> AdoptionOutcome
    public static func bedtime(targetMinuteOfDay x: Int, nextNight: SleepNight?) -> AdoptionOutcome
    public static func extraSleep(minutes m: Int, lastNight: SleepNight, nextNight: SleepNight?) -> AdoptionOutcome
    public static func easyDay(workouts: [WorkoutRecord]?) -> AdoptionOutcome                             // nil = 读不到（≠ 没有锻炼）
    public static func weeklyAerobic(workouts: [WorkoutRecord]?, vo2SampleDates: [Date]?, window: DateInterval) -> AdoptionOutcome  // 任一 nil → 不可判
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
    public func thresholds(forFirstScoredDayIndex: Int?) -> TriggerThresholds   // 首个打分日对得上用校准值，否则 .spec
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

实现注（Task 15 落地时补的可执行细节，Task 16 按此取输入）：
- 没投放的决定（`!isIssued`，如 12:00 后才决定的 A）与 E 巩固句不判采纳（`window` 为 nil）：没显示过的动作谈不上采纳，也不该进采纳率。
- A 的两条判据是「或」：会话那条不成立而步数那条判不出 → 不可判（不只是「无会话」）。
- D / W 的锻炼先按规格 4.2 合成「一次训练」（`WorkoutDeduplicator.merge`），区间取 Apple 的，Apple 的不可用时回退同一次训练的 WHOOP `zone_durations`（规格 8.2 D 原文的回退；`MergedWorkout` 的注释把这一步留给动作引擎）。D 按当日各次训练**合计**判；有训练缺区间但已知的 zone 4–5 已 ≥ 300 s → 未采纳（缺的只会更多），否则不可判。
- D / W 的锻炼与 W 的 VO2 max 样本是可选输入：nil = 读不到（HealthKit 锁屏、当天的 WHOOP 锻炼还没拉取）→ 不可判。**「读不到」不能传空数组**，否则 D 会被判成「无锻炼 → 采纳」。Task 16 只在当天的 Apple 与 WHOOP 锻炼都取到后才给数组。
- B / C 的「下一个主睡眠」= 周期 t + 1 的主睡眠；周期 t + 1 已结算却没有主睡眠 → 不可判。
- 窗口的钟点按当地日历（跨夏令时按当地钟面，不是「零点 + n 小时」）；W 的 7 天按秒（与周选择的 28 天同一算术）。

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

## Task 16：落库与接线——事件与粘性决定、输入组装、触发中枢、字幕与 20:00 条目、周报口

**目标**：规格 7.4「所有本地通知只由主 app 调度」、8.3「每天最多一条日动作、周动作每周最多一条」、10.6 字幕行与 20:00 晚间条目、11.1 数据流。决定只在主 app 进程做；每个周期至多一条有效决定、每条决定至多一条采纳；事件可复盘。

**Files**
- Ingestion：`EngineService.swift`（`firstScoredDayIndex()`，只读快照、不改数值、不升版本）；`AgeInputsBuilder.swift`（`qualifiedVO2Samples` 提为 `public`）
- SceneEngine：`SceneSnapshot.swift`（`eveningSubtitle`，手写 `init(from:)` 用 `decodeIfPresent`）、`SceneTimelineBuilder.swift`（≥ 20:00 的条目用它）、`SceneEngine.swift`（3.3.0）
- WidgetCore：`SceneWidgetPlanner.swift`（两处 `SceneSnapshot` 复制带上新字段）
- AppCore：`ActionInputsBuilder.swift`、`ActionLineReader.swift`、`ActionService.swift`、`ActionService+Adoption.swift`、`ActionService+Weekly.swift`、`ActionWiring.swift`、`AppCoreConstants+Action.swift`（事件种类、defaults 键）、`SubtitleComposer.swift`、`SceneService.swift`（可选 `actionLines` 闭包）、`TriggerHub.swift`（可选 `actions`）、`NotificationCoordinator.swift`（可选 `weeklyAction` 闭包；W 反馈改落 `actionFeedback`）、`NotificationFacts.swift`（`actionID`）、`WeeklyDigestPolicy.swift`（写 `actionID`）
- `Package.swift`（AppCore、AppCoreTests 加 ActionEngine）
- App target：`App/AppEnvironment.swift`（`ActionLineReader` 随 `SceneService` 建一次；`ActionService` 随档案重建，交给 `TriggerHub` 与 `NotificationCoordinator`）

**Interfaces**

Consumes：Task 13–15 全部；`VitalsStore.{latestSettlement, settlements(from:to:), events(kind:from:to:), appendEvent, cycles(from:to:), sleeps(from:to:), recoveries(forCycles:), appleDailies(from:to:), focusSessions(from:to:), experimentUnits(from:to:)}`、`EngineService.{engineRunEventKind, findingEventKind, currentRelabels(), latestCrossSourceStatus()}`、`MainSleepIndex`、`HealthKitSource.{vo2MaxSamples, intradayBuckets, appleWorkouts}`、`RecoveryRecord.scoreState`（打分夜数 = 有已打分 recovery 的周期数，与 `FeatureRow.isScored` 同口径）、`FocusSessionCodec`、`ExperimentCodec`、`NotificationCoordinator.sentRecords(store:)`（现为 `private static`，放宽为 internal，同模块复用，不另写一份解码）、`WeekIndex`、`SharedDefaults`、`CanonicalJSON`。

Produces：
```swift
// Ingestion
extension EngineService { public func firstScoredDayIndex() async -> Int? }   // 快照的 firstScoredDay；进程重启后回退读库（同 currentRelabels）
extension AgeInputsBuilder { public static func qualifiedVO2Samples(_:now:) -> [(date: Date, value: Double)] }  // 原 internal
// SceneEngine 3.3.0
extension SceneSnapshot {
    /// 20:00 晚间条目起的字幕：nil = 沿用 base.subtitle（旧快照、系统状态句在显示时）；"" = 清空；其余 = 替换。
    public let eveningSubtitle: String?
}
// init 的新参数**不给缺省值**：WidgetCore 的两处复制在编译期就必须带上它（给缺省会静默丢字段）。
// AppCore
extension SubtitleComposer { public static func subtitle(isProvisional: Bool, needsReauth: Bool, action: String?) -> String }  // 系统状态句优先
extension NotificationFacts { public let actionID: String? }                  // decodeIfPresent；周动作 "W"
public enum ActionInputsBuilder {
    public static func days(settlements: [DailySettlementSnapshot], engineRuns: [DailyEngineOutput], cycles: [CycleRecord],
                            sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord], appleDailies: [AppleDailyRecord],
                            relabels: [Int: ContextLabel]) -> [ActionDay]
    public static func hrvNights(engineRuns: [DailyEngineOutput]) -> Int
}
public struct ActionLineReader: Sendable {
    public init(store: VitalsStore, calendar: Calendar)
    /// 最新结算周期的最后一条 actionDecision + 当日读书会话的走动分钟 → ActionSubtitle.lines。读不到 → 全 nil。
    public func lines(at: Date) async -> ActionLines
}
public actor ActionService {
    public init(store: VitalsStore, engine: EngineService, health: HealthKitSource, defaults: SharedDefaults,
                profile: UserProfile, now: @escaping @Sendable () -> Date, calendar: Calendar)
    /// 结算成功后：到期校准 → 窗口已关的采纳 → 今天的决定（粘性 + 安全降级）。
    public func afterSettlement() async
    /// 周报重算时调：W 候选；HealthKit 读失败回退本周缓存。
    public func weeklyCandidate(deliverAt: Date, weekIndex: Int) async -> WeeklyActionCandidate?
}
public enum ActionWiring {
    public static func lineReader(store: VitalsStore, calendar: Calendar) -> ActionLineReader
    public static func service(store: VitalsStore, engine: EngineService, health: HealthKitSource, defaults: SharedDefaults,
                               profile: UserProfile, now: @escaping @Sendable () -> Date, calendar: Calendar) -> ActionService
}
// 加可选参数（缺省 nil，nil 时行为与现在逐位相同）：
// TriggerHub.init(…, actions: ActionService? = nil)
// SceneService.init(…, actionLines: (@Sendable (Date) async -> ActionLines)? = nil)
// NotificationCoordinator.init(…, weeklyAction: (@Sendable (Date, Int) async -> WeeklyActionCandidate?)? = nil)
```

**规则 A：事件表**

| 事件 | 何时落 | detail | 幂等 |
|---|---|---|---|
| `actionDecision` | 结算成功后，本周期还没有决定；或安全降级 | `DailyActionDecision` | 同周期同结果不追加；最后一条为准 |
| `actionAdoption` | 决定的窗口已关、且该决定（cycleID 或 weekIndex）还没有采纳事件 | `ActionAdoption` | 每条决定至多一条；重跑先查 |
| `actionTriggerCalibration` | `TriggerCalibrator.isDue` 那次结算 | `TriggerCalibrationRun` | 先落事件再存状态；被杀后补跑得出同一结果 |
| `actionFeedback` | 只有 W 的周报收到「有用 / 无关」 | `NotificationFeedback`（layer 记 behavior，不进 `DetectorTightening` 的读取） | 同 Task 12 |

`cycleID` 挂决定所属周期；W 的采纳挂最新结算周期。

**规则 B：粘性决定与安全降级**（「每天最多一条」+ 画面不来回跳）
- 本周期没有决定 → 落 `decideDay` 的结果。
- 已有决定：重算结果相同 → 不落；不同但**不是**安全降级 → 保持首条、不落（修正、迟到的 Apple 数据不改已显示的动作）；是安全降级（重算时急性激活、而首条是 A / B / C）→ 追加重算结果，`supersedesDecidedAt` = 首条的 `decidedAt`。
- 只在 `settled / provisional / corrected` 之后做；`alreadySettled / pending / noData / rateLimited / needsReauthorization` 不做。临时结算（14:00 后）只会得到晚窗，照规则 C 处理。
- 回放等价只在「首条之后输入不再变」时成立；输入变了以事件为准（它记的是实际显示过的）。

**规则 C：触发中枢顺序**：`settle` → **`actions.afterSettlement()`** → `refreshScene` → `notifications.afterSettlement()` → 补填 → 周任务。决定排在场景刷新前，结算后的第一张快照就带字幕；采纳里的 HealthKit 查询（A 的两段步数、D 的锻炼）只在窗口已关的决定上做，一天一两次。

**规则 D：字幕与 20:00 条目**：`SceneService.writeSnapshot` 调 `actionLines(now)`：`base.subtitle = SubtitleComposer.subtitle(isProvisional:needsReauth:action: lines.now)`（系统状态句优先）；有系统状态句时 `eveningSubtitle = nil`，否则 `= lines.fromEvening`。`SceneTimelineBuilder` 对 ≥ `eveningEntryAt` 的条目用 `eveningSubtitle ?? base.subtitle`。`actionLines` 为 nil（测试、旧组合）时与 3.2.0 逐位相同。

**规则 E：周报口**：`NotificationCoordinator.refreshWeekly` 把 `weeklyAction: nil` 换成 `await weeklyAction?(deliverAt, weekIndex)`；`WeeklyDigestPolicy.select` 把 `weeklyAction?.actionID` 写进 `facts.actionID`。`ActionService.weeklyCandidate`：读 (deliverAt − 28 d, deliverAt] 的 `finding` 事件、近 60 天 VO2 样本、最新 `engineRun` 的急性状态、已送出周报里 `facts.actionID == "W"` 的记录（周冷却与轮换）→ `WeeklyActionSelector.decide` → `WeeklyActionCandidate(actionID: "W", text:)`；结果按 weekIndex 缓存在 `"action.weeklyCache"`，HealthKit 读失败回退缓存（周报内容不因一次锁屏读失败而翻动）。

**实现注**（Task 16 落地时补的可执行细节与从 Task 14 / 15、阶段 4 收口接过来的五件事）
- 20:00 晚间条目（`SceneInputsBuilder.eveningEntry`）改为当地**钟面** 20:00（原「零点 + 20 h」在夏令时切换日与动作的字幕时窗差一小时）。
- `MergedWorkoutReader.records(from:to:)`：两个来源的原始记录（WHOOP 读库同一 `whoopLookback` 与「结束 > from」、转成通用记录；Apple 现查），`workouts` 即它的合并；采纳判定吃 `records`（判据自己合并、回退 WHOOP 区间）。`ActionService` 经 `ActionSources`（闭包集合）读引擎快照、HealthKit 与锻炼，测试注入假的。
- 锻炼读不到传 nil、绝不传 []；读不到时顺延（R-A19）。
- `ActionAdoption.evidence` 填判据实际比较的量（`AdoptionJudge+Evidence`，与判据同一中间量）：A `walkMinutes` / `adoptedWalkMinutes` / `stepsToday` / `stepsYesterday` / `stepsRequired`；B `targetMinute` / `onsetMinute` / `lateMinutes`；C `extraSleepMinutes` / `requiredGainMinutes` / `lastNightSleepMinutes` / `nextNightSleepMinutes` / `gainedMinutes`；D `sessions` / `zonedSessions` / `highZoneSeconds` / `lowZoneFraction`；W `sessions` / `qualifyingSessions` / `vo2Samples`；顺延到期另加原因码。
- `weeklySports` 与 `HKWorkoutActivityType.name` 的相等在 `AppCoreTests` 钉住（`@testable import HealthKitSource`）；WHOOP 的 `sport_name` 词表（夹具只见 "running"、"walking"，徒步的写法未知）进 `docs/field-validation.md` 第 17 节，行为不变（判据比较前转小写）。
- 一次结算里决定与采纳事件各读一次（近 74 天的有效决定、全部采纳），判完的采纳并进去再做今天的决定（昨天的采纳当天就用得上）。

**测试清单**
- `输入组装：周期 N 的昨日步数取 N−1 的 Apple 日聚合、昨夜取 N 的主睡眠（MainSleepIndex 同口径）、strain 取 N−1 的周期`
- `输入组装：历史标签并入 currentRelabels（次夜改标 EXOGENOUS 后那天变成暂停日）`
- `结算成功后落一条 actionDecision，detail 解得开且 == 同输入的纯函数结果`
- `同周期同输入重结算不追加`
- `修正后动作变了但不是安全降级 → 保持首条、不追加`
- `修正后急性激活、首条是 A → 追加替代决定（supersedesDecidedAt = 首条时刻），字幕读最新一条`
- `非成功结算不决定`
- `TriggerHub：决定先于场景刷新（结算后第一张快照就带字幕）`
- `采纳：窗口已关的决定各落恰好一条 actionAdoption；重跑不重复；E 不落`
- `校准：到期那次结算先校准再决定（当天就用新阈值）；状态存 App Group、落一条事件`
- `字幕合成：需要重连 / 等待打分优先于动作`
- `SceneEngine 3.3.0：≥ 20:00 条目用 eveningSubtitle，"" 清空；旧快照 JSON 无键解出 nil、时间线展开与 3.2.0 逐位相同`
- `widget：SceneWidgetPlanner 的年龄行复制与隐藏年龄行复制都保留 eveningSubtitle`
- `周报：W 候选进 select、facts.actionID = "W"；旧 NotificationFacts JSON 无键解出 nil`
- `周报：只有 W 的周报的反馈落 actionFeedback、收紧级不变`
- `周候选：HealthKit 读失败时回退本周缓存；换周不用上周缓存`
- `W 采纳：送出的 W 周报过 7 天后落一条 actionAdoption`
- `firstScoredDayIndex：与快照同源；新实例未跑时读库回退`
- `常量相等：ActionConstants 的 20:00 / 28 天 / P90 分位与 SceneConstants、AppCoreConstants、ContextLabelSequencer 一致`
- `端到端（ActionWiring）：合成 120 天——前 41 天只有 E、第 42 天起出 A/B/C、第 60 天校准、冷却与轮换生效、每个周期恰好一条有效决定、事件逐位可复现`

**变异验证**
1. `actions.afterSettlement()` 挪到 `refreshScene` 之后 → 「决定先于场景刷新」红。
2. 任何不同的重算都追加 → 「修正后动作变了但不是安全降级」红。

**提交信息**：`feat(action): 动作接线——结算后粘性决定与安全降级、采纳与一次性校准落事件、字幕行与 20:00 晚间条目（SceneEngine 3.3.0）、W 接周报口`

---

## 闸口

**地基闸（Task 14 之后，一次）**：只问方向与结构。
1. 设计裁定总表：R-A1（触发 2 的口径）、R-A2（优先级）、R-A3（中性观察句）、R-A4（急性日 E 空行）请 Roger 过目；其余按表执行。
2. 回放等价：120 天合成序列上 `replay` 与逐日 `decideDay` 逐位相同，且没有任何地方读时钟。
3. 偏离量来源：`TriggerQuantities` 的每一项与上文「偏离量的来源」表逐项对得上（特别是步数与 TST 的周期配对）。

**风险名单**（只有这两个任务在各自完成后审一次；名单外实现者自测 + 控制者看一眼 diff）
- Task 14：选错或不出动作都不会报错——优先级、急性限制、冷却只数已投放，只有表驱动测试能看见。
- Task 16：静默失败最多的一处——顺序（决定晚于场景刷新就整天没字幕）、粘性（覆盖会让字幕来回跳）、`SceneSnapshot` 的复制点（丢字段不报错）。

**收口闸（Task 16 之后，唯一一次跨任务审查）**：只看接缝，findings 一轮修完。
1. 数据链：结算 → `ActionDay` 组装 → 决定 → 事件 → `ActionLineReader` → 快照字幕 → widget 时间线 20:00 条目，一条合成的端到端测试走通（Task 16 最后一条）。
2. 周报链：finding / VO2 → `weeklyCandidate` → `WeeklyDigestPolicy.select` → `notificationSent`（带 actionID）→ 下周冷却读回 → 7 天后采纳。
3. 版本：真机库上 SceneEngine 3.2.0 的旧快照照常展开；widget 与 app 同时升级前后不崩。
4. 设计裁定表逐条勾；附录 A 规格同步逐条勾。

---

## 需要真实数据校准的参数清单（接阶段 4 清单第 19 条之后）

Mac 工具（`dv-inspect`）能读到新事件（`actionDecision`、`actionAdoption`、`actionTriggerCalibration`、`actionFeedback`），并可链接 `ActionEngine` 在真实历史上 `ActionSelector.replay`（纯函数、无 HealthKit）。

| # | 参数（现值） | 所在 | Mac 工具要算的量 | 改值规则 |
|---|---|---|---|---|
| 20 | 触发 2：表口径 θ₂ = 1.5，网格 {1.5 … 3.5}（R-A1） | `ActionConstants.Triggers`、`TriggerCalibrator` | Roger 首 60 天的 Y 分布；各网格值的上升沿与计数日 | `cappedAtStrictest` → 交 Roger 裁「接受更高频率」还是「改回加权口径 + 可达阈值」 |
| 21 | 触发 3：m₃ = 1.0，网格 {1.0 … 2.0} | 同上 | mean7 − median60 的分布 | 同上 |
| 22 | 校准：率 ≤ 1 / 30、只看首 60 天、可评估计数日 ≥ 30（R-A13） | `ActionConstants.Calibration` | 触发 3 在首 60 天的可评估日数 | 常态 < 30 → 窗口延到首 90 天 |
| 23 | D 的 Kiviniemi 须 d ≤ −0.23（R-A5） | `ActionConstants.Triggers` | D 按来源分的频率（带下 / 单夜骤降 / 连续高强度） | 单夜骤降 > 每 10 天 1 次 → 只留带下 |
| 24 | C：欠账 ≥ 30 分钟 | 同上 | `sleepNeeded − TST` 的分布与 C 的出现频率 | C 出现 > 1 / 4 的日子 → 阈值 45 |
| 25 | B：晚于中位 > 60 分钟、60 日窗、≥ 14 夜 | 同上 | 入睡偏离分布；B 的频率 | B > 1 / 6 的日子 → 90 分钟 |
| 26 | 步数漂移有效 7 天（R-A14） | 同上 | 行为层步数发现后 7 天内 A 的次数 | 一次发现带出 ≥ 4 次 A → 改 3 天 |
| 27 | 优先级 D > A > B > C（R-A2） | `ActionConstants.Priority` | 多源同日的比例、各动作被 `lowerPriority` 挡下的次数 | 某动作被挡 > 一半 → 交 Roger 裁顺序 |
| 28 | 可见动作占比（规格 10.6「多数日子为空」） | — | 有非空时窗的日子占比 | > 50% → 先抬 C、再抬 B 的阈值 |
| 29 | 连续高强度 = 两日 strain ≥ P90（R-A6） | `ActionConstants.Triggers` | 半年内触发次数 | 从不触发且 Roger 常有连续训练日 → 改 P75 |
| 30 | 字幕时窗 12:00 / 20:00 / 次日 04:00（R-A11） | `ActionConstants.Subtitle` | 结算时刻分布（多少天晚于 12:00）、28 日中位入睡 | 按 Roger 作息改；晚于 12:00 的天 > 20% → 交 Roger 裁是否放宽门限 |
| 31 | 周冷却：连续 ≤ 2 周、8 周 ≤ 3 次（R-A12） | `ActionConstants.Weekly` | W 的频率与采纳率 | 采纳率 < 20% 且频率顶格 → 8 周 ≤ 2 |
| 32 | 采纳判据：A 100 步 / 分与 12:00–20:00；B +15 分钟；C 0.6 M；D 0.7 与 300 s；W 20 分钟 | `ActionConstants.Adoption` | 各判据的余量分布（离门槛多远）；D 的 `unassessable` 比例 | D 不可判 > 50% → 先做 WHOOP 锻炼入库（附录 B 第 3 条） |
| 33 | N：打分夜 < 90 恒 25、典型步数 28 日中位（R-A7） | `ActionConstants.Parameters` | N 的分布；A 采纳与 N 的关系 | N 几乎恒顶格 45 → 目标步数按 Roger 近 90 天中位重设（需 Roger 同意） |
| 34 | 急性激活 = 黄或 7 天内红（R-A16） | `ActionConstants.Triggers` | 红后第 1–7 天被挡的 A 次数 | — （安全方向，只记录） |
| 35 | E 巩固句（R-A17） | 选择器 | 巩固句频率、之后次日的动作 | 巩固句 > 每周 2 次 → 只在连续 2 天采纳后出 |
| 36 | 采纳窗口宽限：A 20:00 + 2 h、D 24:00 + 2 h（裁定值，Task 15） | `ActionConstants.Adoption.closingGraceSeconds` | 判定时刻之后才到库的步数分桶与锻炼（按 `updatedAt`）占比 | 迟到 > 5% → 宽限延到 4 h |
| 37 | W 采纳：徒步算户外有氧、「户外」由窗内合格 VO2 max 样本兜住、区间在时 zone 4–5 ≥ 15 分钟；D：各次训练合计、有训练缺区间但已知 zone 4–5 ≥ 300 s 判未采纳（裁定值，Task 15） | `ActionConstants.Adoption`、`AdoptionJudge` | 有合格锻炼却没有 VO2 样本（因而判未采纳）的周数；D 有训练缺区间时「已知超限 → 未采纳」的比例 | W 常因「有锻炼没样本」判未采纳 → 交 Roger 裁是否去掉样本条件 |
| 38 | 采纳顺延上限：名义关闭时刻 + 72 h（R-A19，Task 16） | `AppCoreConstants.Action.adoptionDeferralLimit` | 证据带 `deferralExpired` 的采纳占比、按原因码（`readFailed` / `inputPending`）分；顺延后成功判定的等待时长分布 | 到期占比 > 5% → 延到 120 h；几乎都在 24 h 内判成 → 缩到 48 h |
| 39 | D 冷启动的 HRV 有效夜在近 74 天的读库窗里数（R-A20，Task 16） | `AppCoreConstants.Action.historyLookbackDays` | 首个打分日 74 天之后「窗内 < 19 夜」而挡下 D 的次数 | 出现过 → 改为整表累计（加一行派生状态计数，不整表解 `engineRun`） |
| 40 | 动作一步与周候选的时限 5 s（收口闸，`AppCoreConstants.Action.stepTimeout`） | `AppCoreConstants.Action` | `afterSettlement` / `weeklyCandidate` 的耗时分布（日志「超过 … 秒」的次数） | p99 > 2 s → 先查慢在哪一步；超时每周 > 1 次 → 放宽到 8 s |
| 41 | 档案重建时新一代等旧一代交还的上限 30 s（R-A27，收口尾项） | `AppCoreConstants.Pipeline.handoverTimeout` | 日志「等旧一代交还通行证超过 … 秒」的次数；重建后第一次结算的等待时长 | 出现过且当时旧一代在做首次回填 → 回填的重放改为按当前引擎取（不等它）；等待 p95 > 10 s → 先查旧一代慢在哪一步 |
| 42 | DLM 观测噪声初值（规格 5.6 / 15；SpO2 1.0 %、呼吸率 1.0 rpm 等） | `EngineParameters.FeatureModel.observationNoiseSD` | `dv-inspect` 第 4 节的差分噪声 √(Var(Δx)/2) 对初值的倍数 | 实地核对 1（n = 1，约 90 夜）：SpO2 ×2.3、呼吸率 ×0.17，其余 ×0.8–1.8。观测方差本来就在线学习（逆伽马、δ_v = 0.98、初值自由度 1）：初值在 14 个观测夜后的权重约 6%、28 夜后约 3%，只影响头两周的增益——**不改**，攒到 ≥ 5 个用户同向偏离 ×2 以上再议 |
| 43 | SWC 带建立后每天以最近 28 行重算（R-F1，实地核对 1） | `EngineParameters.SWC.recomputeWindowCycles` | 真实用户的档位分布（`dv-inspect` 第 3 节）、最长 Care 段、Care 直接跳 Go 的次数；体感对照（机主自述） | Care > 30% 或最长段 > 7 天 → 先查数据（标签、校准夜）再议窗长；Go 几乎为 0 → 交 Roger 裁 |
| 44 | DLM 水平进年龄要有观测：步速近 8 周 ≥ 4 周、睡眠 RHR 近 28 行（实地核对 1，AgeEngine 3.3.0） | `AgeInputsBuilder.sleepRHRStaleAfterRows`、`AgeParameters.Display.CalibrationExit.walkingSpeedWeeks` | 步速有样本的周数分布（iPhone 步速每天 10–30 条是规格 4.2 的假设）、睡眠 RHR 连续缺失的最长段 | 常见用户步速周数 < 4 → 查来源分类（`docs/field-validation.md` 第 5b 项）而不是降门槛 |
| 45 | 长期层 ln rMSSD（R-F2，ModelEngine 2.11.0）：MCID 0.075 ln（= 0.5 × 典型日间 SD 0.15）、MDC95 单次 0.23、样本门槛同睡眠 RHR（56 天 ≥ 32 夜）、专用趋势滤波器折扣 0.97、不加红色后屏蔽 | `EngineParameters.LongTerm.mcid`、`EngineParameters.LongTerm.trendFilterKeys`、`FeatureModelSpecs.longTermTrendSpec` | 真实用户 ln rMSSD 的日间 SD（`dv-inspect` 第 4 节差分噪声 √(Var(Δx)/2)）；专用滤波器 56·β̂ 的逐月分布与 ln rMSSD 长期发现的频率；这类周报的「有用 / 无关」反馈；季节相位（冬 / 夏）与发现的关系 | 常见用户日间 SD 中位 > 0.2（MCID 远低于个人 SWC）→ 交 Roger 裁 MCID 按 0.5 × 个人 SD 个体化；ln rMSSD 发现 > 1 / 人年或 PPV < 50% → 先查季节与标签（TRAVEL / EXOGENOUS 是否漏打），再议 MCID 0.10（回放第 14 节 T 表的代价）；发现集中在急性红色之后 → 再议红色后 14 天屏蔽 |
| 46 | 长期层 ln rMSSD 的四个旋钮（R-F3，2026-09-25，保留 R-F2 的值：专用滤波器折扣 0.97、90% 可信区间、每 4 周、幅度门 max(MDC95_week, MCID)）；回放的「月尺度慢波动」空跑假设 ln rMSSD 周节点 SD 0.03–0.05、e 折 3–6 周 | `EngineParameters.LongTerm.trendFilterDiscount` / `trendFilterCredibleLevel` / `trendFilterEvaluationIntervalDays` / `trendFilterMagnitudeGate`（`LongTermTrendSettings.production`） | 真实用户 ln rMSSD 的月尺度波动：4 周均值去掉季节与线性趋势后的 SD、相邻 4 周均值差的 SD（与回放 U 表的 8 周前后差 SD 0.05 对照）；专用滤波器 56·β̂ 在每次评估日的分布（`lr-inspect` 需加一节）；ln rMSSD 长期发现的频率与「有用 / 无关」反馈 | 月尺度波动 SD 明显小于 0.03（8 周前后差 SD < 0.035）→ 交 Roger 裁是否换第 15 节 W 表的第一行（折扣 0.975 · 80% · 每 4 周，回放 −0.12 检出 20% → 28%、误报 0.21 → 0.36）；大于 0.05 → 2.11.0 的误报会高于回放的 0.33，先看 PPV 再议收紧（第 14 节 T 表的 MCID 0.10）；机主的 HRV 长期发现第一次可能出现在历史第 27 周（长期层启用），届时对照他的体感 |

---

## 附录 A：规格同步改动（随任务提交）

| 任务 | 规格位置 | 改动 |
|---|---|---|
| 13 | 8.1 触发 2 | 写明「表岁当量（6.6 表的换算列，不乘 r·w）」与上界理由；「计数器暂停」的可执行形式（跳过、14 天断链） |
| 13 | 8.2 A、D、B、C | A：打分夜 < 90 时 N = 25，典型步数 = 28 日中位，删「个人 β」字样；D：Kiviniemi 须 d ≤ −0.23；加「前两日 strain ≥ P90」来源；B：只认晚于；X / M 的取整 |
| 14 | 8.3 | 第二层改为固定优先级 D > A > B > C（理由见 R-A2）；冷却只数已投放；加周冷却 |
| 14 | 8.2 载体表、10.6 | 急性日 E 空行、D 只看非急性来源；字幕早窗 / 晚窗 / 次日 04:00 |
| 14 | 9.2 | 「对应字幕行位置显示中性观察句」改为「B / C 不随机化，字幕行照常写动作；中性观察句是字幕行允许的内容，第一版无产生方」（待 Roger 在地基闸裁 R-A3） |
| 15 | 8.1 末段 | 校准写成「首个打分日 + 60 天一次、网格、全超取最严」 |
| 16 | 11.2 数据流 | Settlement → ActionEngine → 字幕 / 周报口 |
| 13–15 | 15 参数总表 | 加 θ₂ / m₃ 网格、单夜 MDC 门、连续高强度、字幕时窗、周冷却各一行 |

## 附录 B：自审记录（起草后）

1. **签名引用核对**：Consumes 里的现有签名逐个对照了 `Sources/`：`DailyEngineOutput` 的 `band`、`kiviniemiTrigger`、`features`、`behaviorFindings`、`longTermFindings`、`activeLayers` 都已公开；`ContextLabel.pausesActionTriggerCounting` 阶段 1 已给出正是这四个标签；`MicrolifeConverter.stepsYears / sleepYears` 公开且含 ≥ 60 岁平移；`WorkoutRecord.lowIntensityFraction / highIntensitySeconds` 阶段 1 已为动作 D 写好；`WeeklyActionCandidate` 与 `WeeklyDigestPolicy.select(… weeklyAction:)` 已在，`NotificationCoordinator.refreshWeekly` 目前传 `nil`；`NotificationCoordinator.recordFeedback` 现在对只有周动作的周报直接返回 nil（R-A18 改为落 `actionFeedback`）；`EngineSnapshot.firstScoredDay` 存在但 `EngineService` 没有访问器（Task 16 加）；`AgeInputsBuilder.qualifiedVO2Samples` 是 internal（Task 16 提为 public）；`NotificationCoordinator.sentRecords(store:)` 是 private static（Task 16 放宽为 internal，W 的周冷却读已送出的周报）。
2. **`SceneSnapshot` 复制点**：`SceneWidgetPlanner` 有两处逐字段重建快照（年龄行、隐藏年龄行）。新字段若给 init 缺省值，这两处会静默丢掉晚间字幕——所以 Task 16 规定不给缺省值，让编译器找出所有构造点。
3. **D 的采纳数据缺口（不在本计划修）**：`HealthKitQuerying.zoneDurations(from:)` 在 Xcode 26.3 SDK 下返回空（`zoneGroupsByType` 符号缺失）；WHOOP 锻炼有 `ingest(workout:)` 但全仓没有调用方，也没有读取 API。于是「有锻炼」的日子 D 的采纳一律 `unassessable`，只有「无锻炼视为采纳」这条能判。建议另开任务：每天拉一次前一日的 WHOOP 锻炼（1 次请求，在 ≤ 12 次 / 日预算内）并入库、加读取 API；或等 Xcode 27。校准清单第 32 条盯着这个比例。
4. **触发 2 的口径**（R-A1）是本计划最大的一处规格改动：按规格字面实现就是一个永不成立的触发。改用表口径后阈值可达，但频率可能偏高——所以把规格自己的「≤ 1 次 / 30 天」校准落实为硬流程（Task 15），并把「全网格都超」的情形留给 Roger 裁。
5. **中性观察句**（R-A3）：委托说明把 9.2 读作「B / C / W 只显示观察句」；逐条对照 10.6（同日重写，明文允许「23:00 前躺下」）、8.2 载体表（B / C「不变」）、8.5 示例与 14（「第 12 周周动作 W」）后，本计划按「B / C 照常写动作」执行，翻转成本只在 `ActionSubtitle` 一处，已列入地基闸第 1 条。
6. **急性口径两处不同**（实验 = 当夜黄；动作 = 黄或 7 天内红）是有意的，理由写在「与专注会话、实验、通知的接口」一节，收口闸不应把它当接缝缺陷。
7. **为什么决定是事件而不是表**：每周期一行、只追加、需要「最后一条为准」与替代记录——事件表本来就是这个语义，也天然进导出；加 SwiftData 表要升 schema（V5）与迁移，得不偿失。字幕每次刷新读一次近 2 天的事件，量级可忽略。
8. **粘性 vs 回放**：生产里的决定是「首次显示过的」，回放用的是最终输入，输入事后变了两者就会不同。这是有意的（画面不回头改），测试只在输入不变时要求逐位相同。
9. **测试数**：21 + 23 + 14 + 20 = 78（新增；现有测试不计）。
