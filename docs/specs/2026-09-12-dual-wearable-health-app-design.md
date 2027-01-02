# Longroad 设计规格（双持机能 app）

- 日期：2026-09-12
- 状态：草稿，待用户审阅
- 目标平台：iPhone，iOS 26 起（owner 2026-10-08 裁定；原写 iOS 27 / watchOS 27，iOS 27 才有的读项与 API 按系统版本开关，见第 4.5 节）；不做手表 app。Swift 6.2，SwiftUI，SwiftData，纯设备端
- 设备：Apple Watch Series 12（白天佩戴，不戴睡）+ WHOOP 5.0/MG（全天佩戴）；2026-09-26 起也支持**只戴 Apple Watch**（戴表睡觉，阶段 7 车道 I，裁定 R-P7-I1、I2；来源与口径见第 4.1–4.4 节各处的「Apple 单持」）
- 产品名：**Longroad**（App Store 名「Longroad: Daily Readiness」）。2026-09-25 由开发期代号改名，标识符前缀 `com.longroad.app`；缘由与新旧标识符对照见阶段 6 计划裁定 R-P6-33

本文档是头脑风暴的产出，经过六个角度的文献与行业调研、九项决策各两个视角的对抗性反驳、以及最终综合。每个参数都标注来源与置信度；证据薄弱的地方在第 16 节明说。

---

## 1. 一句话目标

一个山坡上的小人代表身体机能：坡度是身体今天的阻力，位置是今天走到哪了，体型是几个月才变的基准年龄 (since 10 November 2026, adopted: the figure is painted at the day's age, today against the person's own recent days, section 10.2; body age still shapes its walk's lean κ and stride σ)，精神头是此刻的精力 (the figure's energy now: the latest answer to "How do you feel?" while it is valid, else an estimate from the body; since 10 November 2026, LP4 Step C, section 10.2)，天气是接下来一到三小时的精神预报。看一眼就懂，**画上**不出现任何数字；app 在画面之外给每个元素一个读数与一页解释（D-UI-8，2026-10-09 修订）；更深的数据去 WHOOP 和健康 app。复杂算法全在内部：基准年龄（周更）与微生命（日更）成为内部货币。只在有意义变化时被通知，只在偏离时得到一条具体动作，所有行为被动采集，不需要手动记录任何东西。

**Adopted 10 November 2026 (the figure's daily age; [design note](../plans/2026-11-10-figure-daily-age-design.md), Roger's "可以"
to its section 11):** the figure's age is no longer the months-long body age: it is **today against the person's own recent
days**, a child's, a grown-up's or an old-timer's day, set each morning from last night's heart and sleep and yesterday's steps
(section 10.2). Body age stays what it is, a weekly estimate against peers, in the readouts. Phase 1 (10 November 2026) computes
and records the daily age in shadow only; phase 2 (11 November 2026, built, pending the Mac round) draws the recorded age on Home
and the widgets and says it in Home's summary line and Notes ("A child's day", "A grown-up's day", "An old-timer's day").

**Guiding direction, 10 November 2026 (Roger: "我们的数据计算都是相对于自己（此刻，几小时前，几天前，几周前，一个月前……）所以我们每个
变量都要灵活，有代表性而且在组合里合理，这是整个app的foundation"):** every quantity the app shows is the person against
themselves at a stated time scale: now, hours, days, weeks, a month or more. Each variable must be flexible (it really moves
at its scale), representative (it stands for one real thing about the body) and sensible in combination with the others. He
added that it is a reference for the work, not a mandate, and that the app should not compare too much: it guides how the
existing quantities are tuned and does not call for new comparisons. The consequences, the time scale of each part of the picture and the pinned rules being revised are in the
[picture-combinations plan](../plans/2026-11-10-picture-combinations-plan.md); sections below that still describe a rule
under revision stay as written until the revision is adopted.

**Built 10 November 2026 (LP4 Step C, SceneEngine 3.11.0; Roger's go in the
[picture-combinations plan](../plans/2026-11-10-picture-combinations-plan.md) section 3; design
[LP4](../plans/2026-10-22-lp4-scene-axes-design.md)):** the figure's spirit no longer copies the morning's slope tier. It follows
the person's energy **now** (section 10.2, axis two), so a steep week can carry a bright afternoon and a flat one a heavy
evening; the slope still changes only once a morning. Pending the Mac round and the check of lr-inspect section 6f on Roger's
store before it ships.

## 2. 目标、约束与成功标准

**用户目标**
- 长期指标往好的方向走：心肺、恢复、睡眠规律、行动力。
- 简单、易理解、有科学依据、显示不确定度。
- 不增加生活负担，不分散注意力。

**硬约束**
- 用户白天戴 Apple Watch，夜间只戴 WHOOP。（2026-09-26 起另支持没有 WHOOP、夜里也戴 Apple Watch 的用户——「Apple 单持」，裁定 R-P7-I1、I2：没戴的夜按缺失，与 WHOOP 没戴同口径；白天项照常。下文写「WHOOP」的夜间来源，Apple 单持时按第 4.2 节的 Apple 单持表读。）
- 可接受的杠杆按优先级：日间活动 > 睡眠 > 运动。不做饮酒、饮食、体重记录。
- 每天一次晨间查看，只在有意义变化时通知，建议只在偏离时出现。

**成功标准（12 周后自评）**
- 基准年龄的周更值不出现"无解释的跳动"：任何整数变化都能在当周的周通知里看到对应慢指标的变化。
- 健康期误报推送每年不超过 6 条。
- 用户在晨间 10 秒内能回答三个问题：今天状态如何、哪一项拖了后腿、今天要不要做点什么。
- 每类动作累积到足够合格日后，能给出"看起来有帮助 / 看不出差别 / 还在观察"三态之一（2026-09-25 起四态：看起来有帮助 / 可能反效果 / 大概没差别 / 还在观察，第 9.3 节）。

## 3. 非目标（第一版明确不做）

- 不做 LLM 生成建议；所有规则显式可审计。
- 不做后端服务器；WHOOP webhook 与推送唤醒留到第二版。
- 不做 Apple Watch 表盘复杂功能（v1.1）。
- 不做 BOCPD 变点检测（第二版，≥26 周数据后）。
- 不做日内实时更新的任何数字。**修订（D-UI-8、D-UI-9，2026-10-09）**：画与组件仍不做；app 读数区的「今天的路」随步数在日内更新（owner 按样稿原样认可的首页，D-UI-9），其余三条读数每天结算后不变。
- 不做月度累计求和（改为 28 天滚动均值，理由见第 6 节）。
- 不做"老化速度 / ×倍速变老"类语句。
- 不接入 Apple 的 Readiness / Health Age（HealthKit 不开放，且语义重叠）。
- 不做急性预警的"医疗级"声明；本 app 是 wellness 工具。
- 不做数据深挖页：趋势图、各特征的水平与区间、分解条形图、通知历史界面一律不做；深挖去 WHOOP 与健康 app（2026-09-18）。
  **2026-09-25 阶段 7 裁定 R-P7-1 修订**：深挖**视图**不在第一版；数据产品（`Insights` 包的「可选的详情层」：`DailyReport`、准备度解释、
  「有点不对劲」三级、图表序列与统一样式契约、周报 v2 与导出、行为关联）在——数字只在这一层，主画面与组件仍只读其中的类别字段（第 10.6 节）。
  **2026-10-09 D-UI-8 再修订**：第一版有四个详情页（坡度、天气、身体年龄、今天的路），各一张图与一页白话解释，数据只取 Insights 详情层
  （`DailyReport`、序列、每周的年龄估计）；分解条形图、通知历史界面仍不做，更深的数据仍去 WHOOP 与健康 app（详情页的「数据来源」一节）。

---

## 4. 数据源与来源策略（原 D1）

### 4.1 原则

每个特征只允许**一个正式来源**，按生理构念而非按设备划分。"两源不平均"保留，但理由修正为：WHOOP 的 RHR 是睡眠期向慢波睡眠加权的读数，Apple 的 RHR 是清醒静止读数，二者是不同的生理量（Fenland 研究同一人坐位 67.6 / 卧位 63.5 / 睡眠 56.9 bpm，相关仅 r 0.65–0.81），不是"同一个量的两个传感器"。

**Apple 单持（2026-09-26，阶段 7 车道 I，裁定 R-P7-I1、I9、I10）**：仍是「每个特征一个正式来源」——夜间来源按档案的 `nightSource` 二选一（未设时 WHOOP 已连接 → WHOOP，否则 Apple Watch），不混、不平均。Apple 的夜合成与 WHOOP 同形的周期、睡眠、recovery 记录（周期号前缀 `aw-`），下游（建行、主睡眠配对、白天窗、夜锚点、年龄、报告）零改动，差异集中在组装与按设备的参数。换夜间来源等同换设备：那一夜标硬件更换（第 5.7 节），档案变了所以全量重放（裁定 R-P7-I10）。换来源记在库里（一条换来源事件，生效时刻 = 旧来源最后一夜的入睡 + 12 h：那一夜仍归旧来源，之后的夜归新来源）；库里两种周期可以并存（换之后回填会把换之前的 Apple 夜也读进来），读的一侧按这条时间线只留当时生效来源的周期与睡眠、段与段之间把周期接上，所以引擎、年龄、报告、序列都只看一个来源；Apple 的校准夜从换到 Apple 的那一夜起重新数。同一天里换过去又换回来（还没有新来源的夜）合成没换。没换过来源的库逐位照旧（2026-10-07，T32 缺口 ②）。双持用户的来源与口径不变。

### 4.2 来源表

| 特征 | 唯一来源 | 说明 |
|---|---|---|
| 睡眠 RHR、rMSSD（SWS 加权）、呼吸率、皮温、SpO2 | WHOOP API v2 `recovery` | 仅 `score_state == SCORED`；`user_calibrating == true` 的夜按第 5.7 节降权处理 |
| 睡眠分期、总睡眠时长 TST、入睡/起床时刻、睡眠需求 `sleep_needed`、小睡 | WHOOP API v2 `sleep` | nap 单独标记，不计入 TST |
| Strain、周期边界 | WHOOP API v2 `cycle` | cycle = 主睡眠入睡到下一次主睡眠入睡（见 4.3） |
| 步数、站立小时、爬楼速度 | HealthKit，来源限定 Apple Watch / iPhone | 用 `predicateForObjects(from:)` 白名单；显式排除 `com.whoop.iphone`；步数用 `HKStatisticsCollectionQuery(.cumulativeSum)` 加来源谓词，禁止无谓词求和 |
| 步速、步长、双支撑时间 | HealthKit，来源 **iPhone**（手机放腰部口袋时产生，每天 10–30 条） | 不是手表数据；需在健康档案里设置身高 |
| VO2 max | HealthKit `vo2Max`，来源 Apple Watch，且 `HKMetadataKeyVO2MaxTestType` 非第三方写入 | 稀疏观测：仅户外走/跑/徒步 ≥20 分钟、坡度 <5%、GPS 良好时产生；该类型第三方可写，必须按来源过滤 |
| 日间 RHR（仅急性层旁证） | HealthKit `restingHeartRate`，来源 Apple Watch | Apple 会在当天与前一天内删除并替换早期估计，须用 `HKAnchoredObjectQuery` 处理 `deletedObjects`，次日只取前一天终值（2026-09-24 实现：随日聚合在次日 04:00 定稿后一次性查询，不订阅，见 4.4） |
| 心率区间 | HealthKit `HKWorkout.zoneGroupsByType`（iOS 27） | 供动作 D 的采纳信号；缺失时回退 WHOOP `workout.score.zone_durations`。Apple 的区间 1–5（`HKWorkoutZone.index` 0–4）进下标 1–5、下标 0 记 0，不是恰好 5 个区间的组按缺失（2026-10-08 接上，Xcode 27 编的版本才生效） |
| 锻炼记录 | HealthKit `workoutType`，来源 Apple Watch | 与 WHOOP 记录做重叠去重（重叠 ≥50% 且起始差 ≤10 分钟视为同一次，保留 Apple 记录） |
| 步行稳定性 | HealthKit `appleWalkingSteadiness` | 由 iPhone 计算，约 7 天一个样本，只作展示 |
| 高血压提示事件 | **Not read** (Roger, 2 November 2026; AgeEngine 3.7.0) | From 2026-10-08 to 3.6.0 HealthKit `hypertensionEvent` (iOS 26.2+, probed at run time) widened body age's range: a notification in the last 90 days added 2 years to the upper end (section 6.3), and until decision 12 (F1, 1 November 2026) it was followed by a 「建议测血压」 push. The app no longer requests or reads the type: Apple's hypertension notifications are a regulated feature, and a wellness number should not depend on them (EU launch research, `docs/research/2026-11-01-eu-launch-regulatory.md`; wellness wording audit) |
| 血压数值 | **Not read** (Roger, 2 November 2026; AgeEngine 3.7.0) | From 2026-10-08 to 3.6.0 systolic cuff readings (`bloodPressureSystolic`, any source; at least 3 in 30 days, their mean) entered body age (section 6.3). Blood pressure stays out of body age for 1.0 (wellness wording audit F6: a row that says blood pressure "adds years" is a verdict on a vital parameter); the app no longer requests the type |
| 月经周期（可选） | HealthKit `menstrualFlow` | 仅用于状态模型的周期相位项 |
| 日间 HRV（iOS 27 起 Apple 每 5 分钟采样） | HealthKit `heartRateVariabilityRMSSD`，来源 Apple Watch | 第一版**不入模**，只记录；第二版作为协变量候选（2026-10-08 接上：白天窗内样本的中位数与个数随 Apple 日聚合落库，`AppleDailyRecord.daytimeRMSSD`，不进引擎；回填补充字段重读第 4 版） |
| 步行平均心率、一分钟心率恢复（阶段 7） | HealthKit `walkingHeartRateAverage` / `heartRateRecoveryOneMinute`，来源 Apple Watch | 白天窗内样本均值，随 Apple 日聚合落库；2026-10-02 起（阶段 7 T18，ModelEngine 2.18.0）两者都是长期层的心肺通道并进周报（第 7.2 节），不进急性、年龄、行为层与动作 D；窗内有锻炼气温 ≥ 30 °C 的日子步行平均心率置缺（高温剔除，图表同标） |
| 轮椅使用、推动次数（阶段 7） | HealthKit 特征 `wheelchairUse`；`pushCount`，来源 Apple Watch | 轮椅使用只进档案事实、不进引擎档案；推动次数为白天窗内总和，随日聚合落库；身体年龄（阶段 7 T7）才用 |
| 白天零步心率（阶段 7） | HealthKit `heartRate` 与 `stepCount` 的 5 分钟桶（与佩戴时长代理共用那张心率桶表） | 白天窗内有手表心率、没有步数（或步数和为 0）的桶的心率中位，≥ 24 桶才给值，桶数照记；随日聚合落库。阶段 7 T13 的「只确认」门变体（次要通道门加第三个 OR 通道）**没有采纳**（回放第 33 节，执行口径 R-P7-H10：调参种子上检出 67.2% 对生产 67.6%，要 +2 个百分点；白天 z 在感染簇首夜或前一夜 ≥ 2 只有 19.0%、饮酒次日 20.5%，分不开前驱与宿醉）：门不变，这个量只作辅助基线 z（分母下限 1.5 bpm）输出，给「有点不对劲」与详情层，不进任何检测 |
| 锻炼元数据（阶段 7） | Apple Watch 锻炼的 `HKMetadataKeyAverageMETs`、`HKMetadataKeyWeatherTemperature`（换算 °C）、活动能量、活动类型查表 | 随锻炼记录现查、不落库；身体年龄的非步数当量与 VO2 max 高温剔除（阶段 7 T7）才用 |
| 生殖健康（避孕、妊娠、哺乳） | HealthKit `contraceptive` / `pregnancy` / `lactation`（健康 app「周期跟踪 → 因素」；2026-09-26 阶段 7 T34 接上，裁定 R-P7-I4，撤回 R-P7-G1 的推迟） | 只对女性档案、读到性别后在前台二次授权；只在本机、不落库（只进引擎周期模型）、不进导出与诊断；与 `menstrualFlow` 一样不过来源白名单。只在月经新口径（锚定相位）采纳后才申请与读取——旧口径用不到它 |

**Apple 单持的夜间来源**（2026-09-26 起，阶段 7 车道 I T30–T33、T38；上表其余行——步数、步速、VO2 max、锻炼、步行心率等——两种用户相同）：

| 特征 | Apple 单持的唯一来源 | 说明 |
|---|---|---|
| 主睡眠、TST、入睡 / 起床、小睡、睡眠分期 | HealthKit `sleepAnalysis` 的 asleep*（Core / Deep / REM / Unspecified），来源 Apple Watch | 间隙 ≤ 90 分并成段；夜锚点日里最长、且睡着 ≥ 3 h 的段为主睡眠，其余 ≥ 1 h 的段为小睡（裁定 R-P7-I11，第 4.3 节）；深睡进慢波时长；没有睡眠需求（`sleep_needed` 恒缺，下游的替代见第 8.2 节） |
| 睡眠 RHR | HealthKit `heartRate`，主睡眠区间内的 5 分钟桶 | 最低 10% 桶的均值，≥ 12 个桶才给值（R-P7-I13）；与 WHOOP 同为睡眠构念，所以年龄的参照点沿用 |
| ln rMSSD | `heartRateVariabilityRMSSD`（Series 12 / Ultra 4，运行时按原始标识符探测） | 主睡眠区间内样本的中位取 ln（R-P7-I12）；当夜样本数记下，< 3 个时报告的 HRV 质量降低（第 10.6 节，R-P7-I25） |
| ln SDNN（只写 SDNN 的表：Series 8–11 / Ultra 1–3、SE） | `heartRateVariabilitySDNN` | **只进 SWC 带**（坡度）：带的建立、重算、7 日均值与持续带位置在没有 ln rMSSD 时读它，半宽下限 0.20；主滤波、长期层、急性层、确认层不读，也永不冒充 rMSSD（阶段 7 T38，ModelEngine 2.16.0，回放第 29 节） |
| 呼吸率、SpO2 | `respiratoryRate`、`oxygenSaturation`，主睡眠区间 | 某通道在这个来源上从未有值 → 结构性缺失，只关那个通道（R-P7-I6、I18） |
| 皮温 | `appleSleepingWristTemperature`（Series 8+ / Ultra / SE 3，要睡眠专注模式） | 每夜一个绝对值；与 WHOOP 皮温测量部位不同，不共用先验 |
| 白天负荷（strain 的替代量） | `activeEnergyBurned`，来源 Apple Watch，白天窗内求和（千卡） | 进 `aw-` 行的 strain 槽：协变量第一列（第 5.3 节）、TRAINING 标签、动作 D 的 P90（车道 I T33b，裁定 R-P7-I24，ModelEngine 2.19.0） |
| 打分态与校准夜 | 由上面几行合成 | 主睡眠 ≥ 3 h 且睡眠 RHR 有值 → SCORED；主睡眠已结束而起床后的心率还没同步 → PENDING（结算等，14:00 截止同 WHOOP）；否则 UNSCORABLE。该来源（或换来源、换表后）的前 4 个打分夜是校准夜（第 5.7 节，R-P7-I15） |
| 换手表 | 主睡眠区间心率样本的 `productType` | 型号变了（如 Watch7,x → Watch8,x）自动在那一夜标硬件更换（R-P7-I16；WHOOP 做不到自动检测，第 5.7 节） |
| 有限历史授权 | `HKHealthStore.earliestAuthorizedSampleDate(for:)`（iOS 27；各读项取最晚的那个） | 回填起点 = max(90 天前, 最早可读样本)，落 `apple.limitedHistory`，冷启动照常从第一夜数（R-P7-I17）。日聚合与四项修订只读窗起点不早于界的，界之前的行原样留着；Apple 夜只出入睡在「界 + 并段间隙」之后的；放开后补读一次（2026-10-08 接上，Xcode 27 编的版本才生效） |

**删除的来源**（双持时）：Apple 腕温（不戴睡永远为空）、Apple SDNN（MAPE 约 29%，LoA ±45 ms，不可作基线）、Apple 日间 RHR（不进入任何基线与年龄换算，仅作急性预警的"只确认不触发"旁证通道）、HealthKit 里 WHOOP 写入的睡眠/RHR/呼吸率/SpO2 副本（一律忽略，从 API 取）。Apple 单持时腕温是皮温通道、SDNN 只进 SWC 带（上表）；日间 RHR 与 WHOOP 副本照旧不用。

### 4.3 日边界（2026-09-17 改写为 WHOOP 官方周期模型）

所有"一天"以 WHOOP `cycle_id` 为键。**WHOOP 周期 = 主睡眠入睡 → 下一次主睡眠入睡；recovery 由周期首那一觉算出，属于该周期。** 依据 developer.whoop.com 三处原文（2026-09-17 核对）：Sleep 文档 "the sleep activity that **starts** a Cycle"；Recovery 文档 "The Recovery represents how recovered the user is **for** this physiological cycle"；Sleep 文档 "Naps reduce the amount of sleep needed by a member for the **next** Cycle"。

```
WHOOP 周期 N = [主睡眠 N 入睡 ─────────────────────────── 主睡眠 N+1 入睡)
                ├── 主睡眠 N ──┤├──── 白天 N（strain_N、steps_N 累积）────┤
                recovery_N 由主睡眠 N 算出，起床后 SCORED
```

- **结算对象是清晨的进行中周期**（`end == null`）：它的 recovery 是今早这份、主睡眠是昨夜那觉、strain 今天才开始累积。刚闭合的上一个周期属于前天的 recovery，不是结算对象。`/v2/cycle?limit=2` 按 `start` 取最大的一条，不看开闭（`CycleSelection.latest`）。
- **主睡眠配对**（`DayBoundary.mainSleep`）：优先按 `recovery.sleep_id` 精确配对；没有 recovery 或它指向的睡眠不在回看窗口里时，取非小睡、且 |`sleep.start` − `cycle.start`| ≤ 30 分钟里最接近的一条；都没有则当日不结算。
- **白天窗口**（`DayBoundary.daytimeWindow`，Apple 行为项的聚合区间）= [主睡眠 `end`, min(`cycle.end`, 主睡眠 `end` + 18 h))：起床到下一次入睡，最长 18 小时，**一行的白天字段只代表一个清醒日**。周期未闭合时白天尚未结束，不聚合。
  - 上限的由来（2026-09-24，依据 `docs/replay-results.md` 4.4 的回放结论与控制者裁定）：WHOOP 没记录到的夜不开新周期，前一周期一直延到下一次记录到的入睡（假设，实机第 0d 项待核），[主睡眠 `end`, `cycle.end`) 会跨两三个白天，步数与站立按窗累加（那一行翻倍），流进 DLM 步数特征、行为层、微生命与年龄。
  - 18 h 的依据：清醒 = 24 h − 睡眠，睡 ≥ 6 h 的日子整个清醒日都在窗内，更短的夜只截掉起床 18 h 之后的深夜尾巴；没戴的那一夜人照样睡了，下一次起床最早约在起床后 20 h（周末晚起、周一早起的社会时差 2–4 h），留 ≥ 2 h 余量；固定时长与时区无关（不用「当地次日某时刻」：跨时区时会跳，早班起床的人会被截在当天清晨）。
  - 被截掉的白天不归任何行：引擎为没记录的夜插的占位行（相邻周期开始相差 > 36 h）没有主睡眠，窗口起点无从锚定，周期号随 WHOOP 补数会消失，按 4.4 缺失不插值。代价是每个没戴的夜丢一个白天的步数（行为层与微生命都是多日平均，按缺失处理）。
  - 旧口径落库的日聚合（窗长 > 18 h）建行时按缺失步数与站立；回填服务在下一次触发按现行窗重拉一次、有变化就全量重放（`BackfillPlanner.dailyWindowRevision`）。
- "昨天的行为" = 上一个周期（N−1）的白天。协变量 `Strain_{t−1}` 取上一行的 strain（第 5.3 节）。
- 跨时区用 `timezone_offset`。日历锚点：夜间特征用 `cycle.start`（入睡时刻），白天特征用主睡眠 `end`（起床时刻）。
- **Apple 单持的周期**（2026-09-26，阶段 7 车道 I T31，裁定 R-P7-I9、I11）：周期 = Apple 主睡眠入睡 → 下一次主睡眠入睡，与 WHOOP 周期同义，最新一条开放，周期号 `aw-`；主睡眠按第 4.2 节 Apple 单持表（间隙 ≤ 90 分并段、夜锚点日里最长且睡着 ≥ 3 h，夜锚点日用样本的 `HKMetadataKeyTimeZone`，缺则设备时区）。没有主睡眠（没戴、充电）的夜不出周期，与 WHOOP 没记录同口径——引擎插占位行，白天窗与上面三条规则不变。recovery 由周期首那一觉合成，属于该周期。

### 4.4 回退规则

- 夜间来源缺失（WHOOP 未记录、PENDING、UNSCORABLE）：当天不结算状态相关内容，组件显示占位；行为项照常结算并标"部分"。Apple 单持同一口径（2026-09-26，车道 I T32，R-P7-I15）：Apple 的夜在主睡眠结束、起床后的心率同步到之前是 PENDING，结算等，到 14:00 截止转临时结算（第 11.4 节）；同一周期的 Apple 夜内容变了（迟到的样本、手表晚同步）按修正结算重算，与 WHOOP 的 `updated_at` 变化同一条路。没有结算时场景照样画（Apple 白天数据给位置与姿态，坡度与天空取线稿态，车道 I T36，第 10.6 节）。
- 跨源一致性检查（下一条）只对双持用户：Apple 单持没有第二个夜间来源，`aw-` 夜不进 WHOOP 一侧，D_d 恒缺，状态停在学习中、永不抑制（`CrossSourceRHRCheck`）。
- 白天来源缺失（上一周期白天窗口（4.3：起床到下一次入睡、最长 18 h）内有 Apple Watch 心率样本的 5 分钟桶 <120 个，约 <10 小时佩戴；桶聚合见 4.5，阶段 2 计划 R-16-1）：日间维度缺失不插值；步数自动回退 iPhone（HealthKit 已合并）。「读不到」（HealthKit 未授权、没有 Apple Watch 来源、查询失败）与「算不出昨天的白天窗」（没有上一周期、配不到它的主睡眠）与「佩戴不足」分开：前两者当日仍标"部分"并各落一条 `degraded` 事件写明原因（key 不同），后者只是数据、不落事件。
- 每周做一次跨源一致性检查：28 日窗内 Apple 日间 RHR 均值减 WHOOP 睡眠 RHR 均值的差（D_d）先学出**个人偏移**，差**变了**（连续 14 天落在个人带外）才标记"偏移变化"（`shifted`），抑制 RHR 相关通知，状态在设置与报告里可见（2026-09-25，阶段 7 Task 5，裁定 R-P7-22；原文的固定带 [0, +10] 撤下：Fenland 坐位 − 睡眠的人群均值 +10.7 就在上界，回放空跑 7% 的天被悄悄判「不一致」，审计第 5 项、缺陷 3）。
  - 实现（2026-09-24，阶段 4 Task 6；`CrossSourceRHRCheck`）：
    - **日间 RHR 取法**：每个周期白天窗起点（主睡眠 `end`）所在当地日 D 的 Apple Watch `restingHeartRate` 终值——次日 04:00 之前为缺失（Apple 仍可能替换），之后取 D 当日最晚一条。随 Apple 日聚合一起取、一起落库（`AppleDailyRecord.restingHeartRate`，日常结算与首次回填同一个入口）。不用锚定查询：4.2 要 `HKAnchoredObjectQuery` 是为增量同步处理删除，这里是定稿后的一次性样本查询，被替换的估计 HealthKit 已经删掉。日间 RHR 不进任何基线与引擎（4.2「删除的来源」）。
    - **WHOOP 侧**：该周期的睡眠 RHR，只收打分且非校准的夜（5.7）。两源按周期的夜锚点日（`cycleStart − 12 h` 的当地日，周期自己的时区）落到日历日上；没有周期或只有占位行的日两边都缺。
    - **D_d** = mean{Apple over [d − 27, d]} − mean{WHOOP over [d − 27, d]}（日历日），两源各需 ≥ 14 个值，否则 D_d 缺失（裁定值：窗长的一半，校准清单第 2 条）。
    - ~~**判定（无状态）**：最近 14 个日历日的 D_d 全部存在且全部落在 [0, 10] 之外 → 设备不一致~~（阶段 4 口径，2026-09-25 由下一条取代）。
    - **判定（2026-09-25，阶段 7 Task 5，裁定 R-P7-22；无状态纯函数 `CrossSourceRHRCheck.status(days:restarts:)`，从全部 D_d 按日历日走一遍状态机，只看当天及以前——逐日推进 = 全量）**：
      1. **学习**（`learning`）：从第一天、每个换设备重起点起；满 56 个日历日且最近 56 天（不早于重起点）里 ≥ 28 个 D_d → 学完：偏移 = 这些 D_d 的中位，带 = 偏移 ± max(5, 3 × 1.4826 × MAD)。D_d 不够的人一直在学习（窗随日子前滑）。**学完前不抑制。**
      2. **学完**：最近 14 个日历日的 D_d 全部存在且全部落在带外（端点算带内）→ `shifted`（抑制睡眠 RHR 相关推送）；否则 `consistent`。任一天缺失即打断（对抑制保守）；回到带内一天即回 `consistent`。
      3. **重学**（`relearning`）：`shifted` 连续满 28 天，第 28 天起按第 1 条重学（不抑制），学完回 `consistent`（新偏移）。
      4. **异常偏移**：学到的偏移在 [−5, +25] bpm 之外 → `unusualOffset`，只在设置里提示查佩戴与来源，不因此抑制。
      5. **可见**：`CrossSourceRHRStatus` 带 `state`（四态，含偏移、带、`shifted` 的起始日与最近 14 天中位）与 `unusualOffset`；设置端口原样给出，`lr-inspect` 第 11 节列偏移、带宽、学习期是否结束、shifted 天数占比。推送层与动作层读 `suppressesRHRAlerts`（仅 `shifted`）。阶段 7 之前落的事件（没有 `state`）按学习中、不抑制读（裁定 R-P7-G11），下一次运行按全部历史重算。
      6. 回放（`docs/replay-results.md` 第 17 节，调参 / 留出种子）：空跑抑制段 0.47 / 0.51 → 0.01 / 0.00 段 / 人年，检出的感染簇里推送全被挡的 7% / 6% → 0；WHOOP 读数 +6 bpm 的阶跃 112 夜内判出 54% / 56% → 68% / 72%，但「21 天内 ≥ 80%」的预注册条件结构上达不到（28 日窗 + 连续 14 天，最早第 36 天），停在阶段 7 收口闸（裁定 R-P7-G13）。
    - **频率**：每次引擎运行都算（比每周更勤，判定不变）；`crossSourceRHR` 事件只在状态翻转、或每个 ISO 周第一次运行时落，作为每周的审计痕迹。
    - **换设备重起**（2026-09-24，阶段 4 收口裁定 R4-C-2；2026-09-25 阶段 7 Task 5 起换设备还是学习的重起点：从那一夜重学个人偏移，裁定 R-P7-G10）：用户登记了 WHOOP 换设备日期（5.7）时，D_d 的 28 日窗不跨换设备那一夜——窗从那一夜重新攒，更早的两源值不进窗；登记过多次各自是一个重起点。新旧两台 WHOOP 常有几 bpm 的系统差，混在一个窗里时窗均值要 28 天才换成新设备的：旧设备已判「设备不一致」（多半正是换设备的原因）而新设备一致时，抑制会在换设备后再拖一到两周；新设备真不一致时同样要等混窗慢慢越界。代价是换设备后约 27 天内（两源各攒 14 个值、再连续 14 天）判不出新的不一致，与冷启动同一口径：证据不全时不抑制。
- 引导用户在 WHOOP app 的 Apple Health 权限里关闭"步数"与"锻炼"写入，避免 HealthKit 里重复计数。首次运行检测 HealthKit 中是否存在 `com.whoop.iphone` 来源的 `stepCount` 样本，存在则在首次启动流程与设置页提示（第 10.7 节）。

### 4.5 平台事实（2026-09-12 核实）

- Apple Watch Series 12 出厂即 watchOS 27，不能运行 watchOS 26，配对 iPhone 需 iOS 27——这是用户手机的系统，不是 app 的最低系统。
  **部署目标定为 iOS 26**（owner 2026-10-08 裁定；原写「iOS 27 / watchOS 27，不保留 iOS 26 路径」）：最低系统只是下限，Series 12 配的 iOS 27 手机照样装；
  iOS 27 才有的（`heartRateVariabilityRMSSD` 运行时探测、有限历史 `earliestAuthorizedSampleDate`、锻炼心率区间 `zoneGroupsByType`）一律按系统版本开关，
  Xcode 27 之前的工具链编不进那几个符号，另套编译器版本门（`#if compiler(>=6.4)`）。
- `heartRateVariabilityRMSSD` 是 iOS 27 新增的正式标识符，但 Apple 未文档化其采样频率、是否自动产生、是否对应"Recovery HRV"。Recovery HRV、overall HRV、Readiness、Health Age 都是应用层功能，HealthKit 无对应类型。第一版不用 Apple HRV 建基线。
- Series 12 后台心率每 5 秒一次，可能每天约 1.7 万条样本；所有日间心率派生量用 `HKStatisticsCollectionQuery` 按 5 分钟桶聚合，不用 `HKSampleQuery` 全量拉取。
- iOS 27 新授权流允许用户只授予"有限历史"或"完整历史"。引导页请求完整历史；检测到有限历史时延长冷启动。
- `hypertensionEvent` 要求 iOS 26.2+，事件型，不含数值。（2026-10-08：按原始标识符 `HKCategoryTypeIdentifierHypertensionEvent` 在运行时探测，与 iOS 27 的 RMSSD 同一做法，编译用的 SDK 有没有这个符号都不影响。Not requested or read since 2 November 2026, AgeEngine 3.7.0: see the source table.）
- `HKStatisticsQuery` 默认按 Apple 私有算法合并多来源重叠样本，且受用户在健康 app 里的数据源排序影响，不能依赖它剔除 WHOOP 的整批写入；本设计一律显式带来源谓词。启动时用 `HKSourceQuery` 逐类型枚举来源并缓存。
- **Apple 设备来源的形态**（2026-09-24，实地核对 1 核实）：iPhone 与 Apple Watch 自己记录的样本，来源 bundle id **都是** `com.apple.health.<设备 UUID>`，单看 bundle id 分不出设备；`com.apple.Health` 是健康 app 本身（用户手动添加）。所以 4.2 来源表的「来源 Apple Watch / iPhone」按两步判：bundle id 前缀 `com.apple.health.` 判「是 Apple 设备自己记录的」（第三方 app 即使在 iPhone 上用 `HKDevice.local()` 写入也过不了这一步），设备取该来源一条样本的 `HKSourceRevision.productType`（`Watch…` / `iPhone…`），其次 `HKDevice.model`；认不出的 Apple 设备与健康 app 的手动数据不进任何量（`SourceAllowlist`）。原先把 `com.apple.Health` 当 iPhone，真机上步速 88 / 88 天为空。
- WHOOP app 写入 Apple Health 的来源 bundle id 为 `com.whoop.iphone`；写入内容：睡眠（asleep/awake 两态）、每日一条 RHR、呼吸率、SpO2、锻炼、仅锻炼与睡眠时段的心率、步数（24 小时整批倾倒）。不写 HRV、Recovery、Strain、皮温。写入发生在 WHOOP 云端打分之后，依赖 WHOOP app 后台运行。

---

## 5. 个体化状态模型（原 D2）

### 5.1 结构

每个特征一个**折扣动态线性模型**（West & Harrison），全部特征共用一个泛型 `DiscountDLM`（状态维 ≤6）：

- 生理特征（ln rMSSD、睡眠 RHR、呼吸率、皮温、SpO2、VO2 max、步速）：**局部水平 + 回归项**，不含周内季节项。夜间 HRV 存在周内周期没有发表证据，6 个季节状态只会稀释后验。
- 行为特征（步数、站立、入睡时刻）：局部水平 + 工作日/非工作日二值项。工作日与第 5.2 节 WEEKEND 同源于居住地的休息日表（含公共假日与调休，2026-09-24 阶段 4 Task 3；US 自阶段 5 起按规则生成，见第 5.2 节 WEEKEND 一行）：夜锚点日 D 是工作日取 1，否则 0。
- 女性用户且 HealthKit 有月经记录：加 2 阶 Fourier 周期项，周期取用户实际中位周期长度（默认 28 天）。无记录则不加，方法页注明该未建模来源。黄体期 RHR +2.7–3.9 bpm、皮温 +0.5 °C，不建模会每月误报一次。
  （阶段 7 T12 的锚定相位新口径与回归形式的周期项见第 7.1 节「月经周期的新口径」：两次预注册都没有可行格，**未采纳**，生产仍是本条的旧口径 `.legacy`；生殖健康三类（T34）只在新口径采纳后才申请与读取。）

折扣因子：δ_level = 0.97（12 周后在 0.95–0.98 网格按一步预测对数似然重选），δ_regression = 0.995，δ_dummy = 0.99，观测方差折扣 0.98。观测方差用共轭 inverse-gamma 在线估计，一步预测分布为 Student-t。**观测更新采用重尾稳健形式**（Student-t，ν ≈ 4，等价于对 |标准化残差| > 2 的观测自动降权），因为饮酒、晚睡、大强度训练造成的单夜偏离与急性阈值同量级，高斯更新会把水平拉偏。缺失日跳过更新、后验等于先验、保留日历索引。标准化残差裁剪在 ±3。

δ_level 重选的实现（2026-09-24，阶段 4 Task 5 裁定，ModelEngine 2.6.0）：网格 {0.95, 0.96, 0.97, 0.98}（步长 0.01）；只对首块是局部水平的
八个特征（ln rMSSD、呼吸率、皮温、SpO2、步数、站立、入睡时刻、睡眠时长）——睡眠 RHR、VO2 max、步速的局部线性趋势块不重选（长期层
误报率是在固定折扣下校的）。每个特征从第 1 天起对另外三个 δ 各跑一个影子滤波器，与主滤波器同输入；ℓ(δ) = 前 14 个贡献夜之后的
一步预测对数密度之和。首个打分日 + 84 天那天判定：之后的贡献夜 ≥ 42、且 argmax ℓ 领先 0.97 ≥ 1 nat（对数贝叶斯因子，
Kass & Raftery「positive」下界）才换，并列取最接近 0.97、再取较大者；换即把选中的影子状态整体换入（等于从第 1 天起就用这个 δ）。
只选一次；连续缺失 > 60 天重新冷启动时清空、再过 12 周重选。

### 5.2 被动上下文标签（不需要用户记录任何东西）

每个 cycle 结算时先打标签，标签由下游各层共用：

| 标签 | 判定（全部来自 API 字段） | 持续 | 对模型的影响 |
|---|---|---|---|
| TRAVEL | `cycle.timezone_offset` 相对前一 cycle 变化 ≥2 小时 | 东向每时区 1 天、西向每时区 0.5 天，上限 7 天；没戴 WHOOP 的占位行不打标签但同样消耗一天（实验分析另判占位行是否在旅行里，第 9.2 节 R4-C-4） | 不更新水平与 β；该夜观测保留但不入滤波 |
| TRAINING | `Strain_{t−1}` ≥ 个人 90 分位 | 当夜与次夜（高强度后副交感恢复 ≥48 h） | 只允许更新 β1，不更新水平 |
| LATE | `sleep.start` 晚于 28 日中位入睡时刻 ≥60 分钟 | 当夜 | 正常更新；供急性层调阈值 |
| WEEKEND | 周五、周六夜及公共假日。可执行形式（2026-09-24，阶段 4 Task 3，ModelEngine 2.4.0）：**次日为休息日**的夜——夜 D（`cycle.start` − 12 h 的当地日）打标签 ⇔ D + 1 是周末或公共假日，按居住地（与寿命表同一解析：设置页 > 设备「地区」> 只判星期）的内置表判，含调休（调休上班的周末日算工作日）。于是假期前夜打、假期最后一夜不打、调休上班日前夜不打；无表或年份不在表内时只判星期，即周五、周六夜。内置表：CN / GB / JP 为逐年静态表（抄自官方年度公告，表更新是发布任务）；**US 自阶段 5 起按规则生成**（2026-09-24，裁定 R-P5-C1）：5 U.S.C. 6103(a) 的十一个联邦假日（Juneteenth 自 2021 年起），OPM observed 规则（周六 → 前一个周五、周日 → 后一个周一，New Year's Day 逢周六 → 前一年 12-31），1986 年起每一年都覆盖，不再有「表外年份」；2024–2027 与原 OPM 静态表逐日相同。假日表变了即全量重放一次（裁定 R4-C-1）：身份 = 区域 + 覆盖年份 + 休息日与调休日的摘要，规则日历另记规则标识与版本（`US-federal-observed.v1`）——静态表的身份不变，US 从静态表换到规则时重放一次，规则升版本再重放一次，新的一年到来不重放 | 当夜 | 正常更新；供急性层调阈值 |
| EXOGENOUS | 第 7.1 节规则 R1 判定的单夜外源扰动 | 当夜 | HRV/RHR 观测视为缺失，不更新 β；睡眠字段照常记录 |
| TRANSIENT_IMMUNE | 第 7.1 节规则 R3 事后改标（疫苗类） | 该簇 | 不进长期层、不更新 β |
| CLOCK_SHIFT（2026-10-02，阶段 7 T15，裁定 R-P7-24，ModelEngine 2.17.0） | `cycle.timezone_offset` 相对前一 cycle 变化**恰为 ±1 小时**（夏令时切换；≥ 2 小时是 TRAVEL，两者互斥） | 变化那一夜起 3 夜 | 轻度 R0：确认层阈值 ×1.25（与其他 R0 标签同夜取最大倍数，例如同夜 LATE 取 1.5）；**不**排出基线与校准，正常更新 |
| FEELING_UNWELL（同上，裁定 R-P7-25） | 用户一键标「身体不适」（开始日、可选结束日；进行中的 14 天自动收），或导入的 WHOOP journal「生病」答是（第 11.7 节） | 标签覆盖的夜；可事后补标，从受影响夜之前的检查点续跑（增量 = 全量） | 排出滞后基线、校准残差与 SWC 带；长期层与 β 更新按缺失（同 TRANSIENT_IMMUNE）；急性规则照常评估（供「有点不对劲」）；推送见第 7.4 节「抑制」 |

ALTITUDE（高原：连续 ≥ 2 夜 SpO₂ 相对滞后基线降 ≥ 3 点且 RHR z ≥ 1）在同一任务里按预注册的 W2 表选格：调参种子选中一格、留出种子不过预算，**未采纳**（回放第 31 节，执行口径 R-P7-H8）；序列器不打它。CLOCK_SHIFT 与 FEELING_UNWELL 是规则、不选格，「只有这两个」（T15₀）在两组种子上都过第 6.2 节的预算后采纳（macOS run #42 与 Linux 预览逐数相同）。Apple 单持时 TRAINING 的 `Strain_{t−1}` 读白天负荷（第 4.2 节 Apple 单持表；个人 P90 按同一负荷算）。

「只更新 β、不更新水平」（TRAINING 夜；第 7.1 节确认层冻结期同样如此）的实现：该夜的一步残差只进回归块 β，水平的均值与方差保持折扣先验，观测方差的估计也不更新。协方差按**增益的非回归分量为 0 的全矩阵 Joseph 形式**更新——C′ = (I − K F̃ᵀ) R (I − K F̃ᵀ)ᵀ + K V Kᵀ，F̃ 只在回归分量上等于观测向量，β 的增益取把水平视为已知的子模型增益——于是 β 的方差与 β 和水平、斜率、周期项之间的协方差一起更新，协方差对任意增益都保持正定。只换 β 的方差、把 β 与水平之间的协方差留在先验值不是连贯的更新，协方差会失去正定性：回放里约 30% 的合成用户睡眠 RHR 模型因此停摆（`docs/replay-results.md` 第 11.3、12 节；控制者裁定 R4-5-2，2026-09-24，ModelEngine 2.8.0）。

### 5.3 协变量（仅 HRV 与睡眠 RHR 模型）

```
ln rMSSD_t = level_t + β1·z(Strain_{t−1}) + β2·z(TST_t) + β3·bedtimeShift_t + ε_t
RHR_sleep_t = level_t + β1'·z(Strain_{t−1}) + β2'·z(TST_t) + β3'·bedtimeShift_t + ε_t
```

- Strain 与 TST 先做 60 日个体 z 化再入模；bedtimeShift 单位为小时（相对 28 日中位入睡时刻，带符号）。
- **Apple 单持的回归块**（阶段 7 车道 I）：WHOOP 档案的布局、先验与协变量逐位不变。
  - 2.14.0（T33a，裁定 R-P7-I20）起 Apple 档案只有两列 z(TST_t)、bedtimeShift_t——当时没有 strain，缺列若按下一条边缘化，β₁ 从不被观测、方差被折扣无界放大，HRV 与睡眠 RHR 实质静音（回放第 23 节 Apple 口径协变量 0%、两通道从不入滤波）。
  - 2.19.0（T33b，执行口径 R-P7-I24）起回到三列 [z(负荷_{t−1}), z(TST_t), bedtimeShift_t]，负荷 = 前一白天手表来源的活动能量（第 4.2 节 Apple 单持表），放在 `aw-` 行的 strain 槽里，与 WHOOP 的 strain 列同一算式；β₁ 先验中心同 WHOOP、SD 加倍。负荷列的 60 日统计量没建立的夜，该列取 0、经验方差 0、β₁ 不折扣（停在先验）——没有负荷数据的人与两列逐位相同。依据回放第 36 节：L1（三列）在两组种子上感染检出不少于 L0（只进 strain 槽、两列）且按性别硬预算全过，判 L1（macOS run #50 与 Linux 预览逐数相同）。
- **缺失**（2026-09-25，阶段 7 Task 14，裁定 R-P7-23，ModelEngine 2.12.0）：三个协变量的历史统计量（Strain、TST 的 60 日窗各 ≥ 14 个有效值且 SD > 0，入睡时刻的 28 日窗 ≥ 14 个）未建立时，HRV 与睡眠 RHR 当夜只累积、不入滤波（第 5.6 节冷启动）；已建立而当夜缺了某一列（前一白天没戴或 Strain 缺、当夜 TST 缺、入睡时刻缺）时**不再整条丢掉观测**，对缺列做高斯边缘化：该列的回归量取经验均值（z 化的两列为 0；bedtimeShift 为近 28 夜入睡时刻相对同一中位的偏移均值），观测方差加 Var(x_j)·(a_j² + R_jj)（a、R 为该步折扣后的先验，Var 在 z 化列为 1、bedtimeShift 为同一批偏移的样本方差），其余照常（West & Harrison 第 17 章缺失回归量的矩匹配；缺列的 β 只经协方差联动）。永不填补数据：缺的回归量不写回任何地方，只在这一步的预测分布里积分掉。
- **不含**皮温（它是急性预警的独立通道，不能同时当解释变量）。
- β 先验（中心取人群报道效应的一半，SD 同量级；低置信，需在线学习）：β1 ≈ N(−0.03, 0.03²)，β2 ≈ N(+0.03, 0.04²)（ln 尺度，z 单位）；β3' 对 RHR 的先验中心 +0.55 bpm/小时（npj Digital Medicine 2020 大学生 255,736 夜：晚睡 1 小时 RHR +1.1 bpm，取一半），β3 对 HRV 先验中心 0。
- 个人 β 只有在 ≥90 个 SCORED 夜且后验 SD < |β̂|/2 时才允许进入动作参数推算，否则用人群值。
- UI 上称"关联"，不称"个人剂量反应"。饮酒是最大的未记录混杂（WHOOP 4.0 五百万人日数据：多 1 杯夜间 HRV −3.3 到 −3.8 ms、RHR +2.4 到 +2.8 bpm），且与晚睡高度共线，β3 会吸收部分酒精效应，方法页明说。可选的事后修正见第 11.7 节 WHOOP 导出导入。

### 5.4 两种偏离量，分别供下游使用

- `e_t`：完整标准化创新残差。**不**用于急性检测（随机游走水平会把缓慢爬升吸收掉）。仅用于模型诊断。
- `d_t = y_t − level_t`：只减去水平（不减协变量）的偏离。供年龄状态项、动作触发、实验远端结果使用，避免动作效应被 β 吸收。
- 急性检测使用第 7 节定义的**滞后稳健基线偏差**，不依赖 DLM。

### 5.5 HRV 决策带（保留运动科学的验证方法）

- SWC = 0.5 × SD(每日 ln rMSSD)，SD 取 4 周基线期每日值（前 28 天），此后 60 日滚动或每 4 周重算。带宽下限 0.06（WHOOP ln RMSSD 对 ECG 的 LoA ±5.9%，带宽不应窄于设备误差）。
  - **裁定 R-F1（2026-09-24，实地核对 1；取代阶段 2 的 R-1-4「每 28 天用最近 60 日窗重算」）**：建立（前 28 天）不变；此后**每天**用最近 28 行 `rows[t−28..<t]`（不含当夜）重算中心与半宽，仍要 ≥ 14 个合格夜（不足保留旧带、次日再试），下限 0.06、标签剔除与硬件更换下界不变（`ModelEngine` 2.10.0）。原则：一眼坡度量的是「今天相对最近 4 周的常态」；比 4 周更长的趋势是长期层与行为层的事，在周报里温和地出现——每个信号走它该走的通道，没有被藏起来的。
  - 依据：第一次真机数据（机主本人，约 90 天）上旧口径的 7 日均值有 56% 的可评估日落在带下（带内 37%、带上 8%），最长连续 11 天，重算当天中心一跳、档位从 Care 直接变 Go 连着 5 天；机主自述急性红色那几夜与他记得的作息对得上（红色报对了），但 8 月起没察觉到什么变化，而坡度有四成以上的日子在「上坡」，他希望一眼坡度跟着体感走。同一份数据上模拟各口径（不计标签剔除）：每日 60 日窗 40% / 57% / 3%（带下 / 带内 / 带上，最长 7 天），每日 42 日窗 29% / 65% / 6%（5 天），**每日 28 日窗 16% / 76% / 8%（2 天）**，每日 60 日窗 + 0.75 SD 16% / 84% / 0%（4 天）。28 日窗是唯一仍有 Go 日、段又短的选项，也合本节的「4 周基线」与 Vesterinen 2016、Javaloyes 2019 的 4 周基线。合成人群的前后对照（档位分布、动作 D 的来源频率、各层误报率）与「ln rMSSD 8 周缓慢下降 −0.12」能否被别的层接住，见 `docs/replay-results.md` 第 13 节（当时没有：长期层与行为层都没有 ln rMSSD 通道；2.11.0 起由长期层接住，裁定 R-F2，第 7.2 节、回放第 14 节）。
- 比较量 = 7 日滚动 ln rMSSD 均值；7 日窗内有效夜 ≥3 才评估（前 8 周 ≥5）。
- **持续带位置（坡度档滞回，2026-09-25，阶段 7 Task 16，裁定 R-P7-26、R-P7-H1…H7；`ModelEngine` 2.13.0）**：档位（第 6.5 节）不直接读当天的带位置，
  而读引擎状态里的**持续带**：7 日均值越过带沿外 m 个半宽才算离开带内（到带上 / 带下），回带内要进到带沿内 m 个半宽；连续 n 个可评估日都如此才换。
  候选按方向累计（从带下经带内到带上时持续带也经过带内，滞回自己不造出「Care 直接变 Go」，R-P7-H1）；不可评估日（带未建立、7 日窗不足）不推进也不清零；
  WHOOP 硬件更换与冷启动重置回到带内。**m = 0.1、n = 1**：由回放预注册网格（m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3}；目标 = 空跑翻档次数最少；
  约束：ln rMSSD −0.12 × 8 周爬坡期 Care 占比的差不少于现行 1 个百分点以上、首次进入 Care 的延迟中位不晚于现行 3 夜、看到的「Care 直接变 Go」
  不多于现行）在调参种子上选定、留出种子上确认：翻档 63.2 → 52.4（调参）、62.9 → 51.8（留出）次每激活人年（下降约 17%），Care 段中位 2 → 3 天，
  爬坡期首次进入 Care 的延迟中位 10 → 12 / 12 → 13 夜（逐个注入的延迟差中位 0、均值 +1.2…+2.0 夜）。n ≥ 2 或 m ≥ 0.2 的点翻档更少，但进入 Care 晚 3.5 夜以上，
  过不了延迟约束（`docs/replay-results.md` 第 22 节 Z 表）。急性黄 / 确认红不经滞回，直接是最低档。逐日带位置照旧输出，动作 D 的「带下」来源读它（第 8.2 节，R-A5 不变）。
- 日级触发保留 Kiviniemi 2007：单夜 ln rMSSD < 10 日均值 − 1 SD，或连续 2 天下降。
- 带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签的夜不参与带的判定；2.17.0 起 FEELING_UNWELL 同样不参与（第 5.2 节）。
- **只写 SDNN 的 Apple Watch**（2026-09-26，阶段 7 车道 I T38，ModelEngine 2.16.0；预注册见车道 I 计划 T38，回放第 29 节 AN 表）：没有 ln rMSSD 的夜，带的建立与重算、7 日均值、逐日与持续带位置读 ln SDNN，带里是 SDNN 时半宽下限 **0.20**（ln SDNN 夜间设备噪声约 0.30，7 夜均值约 0.11）。预注册网格 f ∈ {0.10, 0.15, 0.20} × 样本数门 g ∈ {1, 3}，调参种子选中 f 0.20 · g 1，留出种子三条约束都过：与 WHOOP 同档的覆盖 0% → 52% / 53%。在这之前这类表没有坡度档（画面一直朦胧）。

### 5.6 先验（量纲对齐）

**夜间 ln rMSSD 先验表**（均值 = ln(Natarajan 2020 Fitbit 800 万人 6–7am 时段 RMSSD 中位数)，单位 ln ms；这是目前唯一按 5 岁 × 性别公开、且与 WHOOP/Oura/Fitbit 夜间口径最接近的常模）：

| 年龄 | 女 | 男 | 先验 SD |
|---|---|---|---|
| 20 | 4.03 | 4.19 | 0.60 |
| 25 | 3.87 | 3.99 | 0.60 |
| 30 | 3.81 | 3.89 | 0.60 |
| 35 | 3.71 | 3.76 | 0.60 |
| 40 | 3.61 | 3.64 | 0.60 |
| 45 | 3.50 | 3.53 | 0.55 |
| 50 | 3.43 | 3.43 | 0.55 |
| 55 | 3.37 | 3.37 | 0.55 |
| 60 | 3.33 | 3.30 | 0.55 |
| >60 | 幂律外推 ln(HRV0) + α0·ln(age/30)，女 HRV0 = 43.7、α0 = −0.666；男 HRV0 = 44.8、α0 = −0.804 | | 0.55 |

- 先验 SD 已含 0.15 的设备/人群不确定性；在观测噪声 0.15 下 3 夜后先验权重 <3%，先验中心偏差不会造成冷启动期的持续单向残差。
- 用户自述规律训练者可选 +0.25 ln 上移（WHOOP 会员中位数比一般可穿戴人群高 0.21–0.30 ln）；不要把 WHOOP 会员均值（男 65 / 女 62 ms）直接当一般人群先验。
- 前 14 个 SCORED 夜只累积；第 15 夜起用前 14 夜经验均值替换先验均值。

| 其他特征 | 先验中心 | 先验 SD | 来源 | 实现 |
|---|---|---|---|---|
| 睡眠 RHR | 前 7 夜中位数 | 5 bpm | WHOOP 与 Apple Vitals 都用 7 夜 | 宽先验 60 ± 15 bpm + 门控等价（年龄校准门 21 夜 ≥ 7；前 14 夜协变量缺失不入滤波，门过时已更新 7 次） |
| VO2 max | 前 3 次合格估计的均值 | 5.7 mL/kg/min | Nes 2011 SEE；HUNT 只提供年龄斜率 −0.35/年 | 宽先验 40 ± 12 + 门控等价（年龄校准门 ≥ 3 次；年龄引擎读 60 日样本均值，不读 DLM） |
| 步速 | 前 4 周均值 | 0.25 m/s | Studenski 人群与测量域不匹配，不用作先验 | 宽先验 1.2 ± 0.5 m/s + 门控等价（年龄校准门 ≥ 4 个有样本的周） |
| 呼吸率 | 前 14 夜中位数 | 1.0 rpm | Miller 2020 | 宽先验 15 ± 3 rpm；DLM 呼吸率水平无下游消费方（急性层读滞后稳健基线） |

「实现」列（2026-09-24，阶段 4 Task 2 裁定「接受宽先验」）：这四个窗口中心不实现，冷启动一律用宽先验（`fallbackPrior`）。理由：到窗口结束时宽先验中心在后验水平里的权重已很小——线性近似 w_N = r / (N + r)，r = σ²/s₀²，四项依次 0.25%、0.33%、0.09%、0.79%；生产滤波器（观测方差在线学习 + Student-t 稳健权重）上对噪声平均的系统权重至多约 1.5%，单条序列的差别最坏约为滤波器自己后验水平 SD 的 0.6 倍——再用窗口统计量替换中心等于把同一批观测用两次；「窗口内别用这个水平」由消费方门控做到；残余的趋势斜率先验 SD 差（宽先验下是本表 SD 的 2–3 倍）到长期层第 27 周启用时，后验斜率相对差 < 1%。lnRMSSD 第 15 夜的经验均值替换保留。测试钉住：`WarmupPriorRulingTests`、`CalibrationGateCoversWarmupTests`。

**观测噪声初值**（WHOOP 5.0/MG 尚无同行评审验证，取比 4.0 数据略保守的值，≥30 个 SCORED 夜后用一阶差分方差的一半在线重估）：ln rMSSD 0.15；睡眠 RHR 2.0 bpm；呼吸率 1.0 rpm；皮温 0.3 °C；TST 33 min；VO2 max 1.2；步速 0.08 m/s。慢波睡眠 <30 分钟的夜，该夜 HRV 观测噪声方差 ×4（WHOOP HRV 向最后一段慢波睡眠加权，SWS 极短时算法退化）。这一条**只对 WHOOP**（2.14.0，车道 I T33a）：Apple 的 rMSSD 是主睡眠里的样本中位，不向慢波加权；Apple 夜的 HRV 质量改按当夜样本数判（第 10.6 节，R-P7-I25）。

### 5.7 样本质量

- `score_state == SCORED` 才入模；`updated_at` 变化即回滚并重放该夜（用户编辑睡眠会触发 WHOOP 重算）。
- `user_calibrating == true` 的夜：HRV/RHR 是真实测量，仍入滤波但观测噪声方差 ×4；不进入任何检测器；`recovery_score` 本身在任何地方都不使用。
- 检测到 WHOOP 硬件更换（`body measurement` 或设备型号变化，或 HRV 水平突变）：水平项过程噪声临时 ×10 持续 14 天，让基线快速重估而不丢历史。
  实现（2026-09-24，阶段 4 Task 4 裁定，ModelEngine 2.5.0）：触发 = 用户在设置里登记的更换时刻（标「该时刻之后的第一个周期」），
  自动检测不做——WHOOP v2 `/v2/user/measurement/body` 只有身高、体重、最大心率，没有设备型号；「HRV 水平突变」与真实生理变化
  不可区分。×10 只作用于 WHOOP 测的五个生理特征（ln rMSSD、睡眠 RHR、呼吸率、皮温、SpO2）。另加：更换当天重置急性检测器与
  SWC 带，此后滞后基线（含皮温 60 日趋势）与 SWC 带只取更换后的夜——设备间的系统偏差是阶跃，滞后 21…7 夜的基线会把它读成
  连续多夜的偏离，R2 与 CUSUM 会连报约 3 周。代价：更换后约 17 夜急性层静默（7 夜滞后 + 10 个合格夜），皮温通道约 29 夜，
  SWC 带 14 个合格夜后重建。
  「水平项」按字面（2026-09-24，控制者裁定 R4-4-1，ModelEngine 2.6.0，修订阶段 2 的 R-3-1）：×10 只放大**水平分量**的过程噪声——
  先验协方差只有水平那一格加 9·W_level（W_level 由该块折扣定义），睡眠 RHR 趋势块的斜率方差与跨项不动。2.5.0 按 R-3-1 放大整个首块，
  斜率吸收阶跃，±8 bpm 的设备偏差会被报成「8 周累计变化」，当时靠「更换后 70 天不评估 RHR 长期层」挡住；2.6.0 起不再需要，已撤。
  合成验证：+8 / +12 / −8 bpm 的阶跃在更换后 120 天内不构成长期层发现（真实量级噪声下 −12 bpm 处于 MCID 边缘，偏差 ≥ 14 bpm 仍可能
  在更换后第 38–70 天报一次）；真实的 8 周持续变化照常检出。
- **Apple 单持**（2026-09-26，阶段 7 车道 I）：校准夜 = 该来源（或换来源、换表后）的前 4 个打分夜，与上面 `user_calibrating` 同一处理（R-P7-I15）。硬件更换除了用户登记，还**自动检测**换表：主睡眠区间心率样本的 `productType` 变了就在那一夜标更换（R-P7-I16），×10、急性检测器与 SWC 带重置、跨源学习重起都同上；换夜间来源（WHOOP ↔ Apple）同样按更换处理（R-P7-I10）。手表的更换也进数据产品的硬件更换列表（报告、序列与行为关联读同一份）。
- 连续缺失 >14 天重置检测器统计量；>60 天重新进入冷启动。

---

## 6. 基准年龄与微生命（原 D3、D4）

### 6.1 结构：一层年龄 + 一层微生命

原设计的"今日等效年龄"被删除。理由：把终身习惯暴露的风险比套到单日行为上是方法学越界（Spiegelhalter 2012 原文限制条款）；截面年龄斜率与死亡风险换算给出的年数相差约 7 倍，两个尺子不能相加；行业里唯一日更的年龄指标是投诉最集中的。

- **基准年龄**：慢指标，风险等效年龄框架，每周一更新，UI 冻结到下次更新。
- **微生命**：昨日行为项，日更，是唯一的日更数字。
- **The figure's daily age is a picture, not a number** (adopted 10 November 2026, section 10.2): a level (child, grown-up,
  old-timer) of today against the person's own recent days, with no years, no mortality method and no comparison with anyone
  else; the app never states it as an age. The reasons above against a daily age in years stand.
- **状态项**（今晨 HRV / 睡眠 RHR 偏离）：不进年龄中心值，不进微生命；只影响年龄区间宽度，并给出四档文字状态。

### 6.2 换算框架

等效年龄偏移 = ln(HR) / b。**b = 0.09/年**（成人死亡率每年上升 8–10%，倍增期 7–9 年；Spiegelhalter 与 WHOOP 取 0.10，PhenoAge 取 0.0917，历史 Gompertz 0.08；取中值）。区间敏感性 b ∈ [0.085, 0.10]。方法页写"约 9% 风险 ≈ 1 岁（范围 8.5–10%）"。

```
Δ_base = s(age) × Σ r_i · w_i · ln(HR_i) / b
```

- s(age) 收缩系数（年龄偏移是剩余寿命差的上界，Pang & Hanley 2021）：<45 岁 1.0，45–54 岁 0.9，55–64 岁 0.8，≥65 岁 0.7。
- **r_i 为按指标的保留比**，替代原来统一的 0.7 去重折扣。依据是互相调整的队列：静息心率在加入心肺适能后 ln(HR) 保留 55–100%（Cooper Center、Copenhagen Male Study、Belgian Fitness Study）；自报体力活动在加入心肺适能后被完全吸收（ACLS）；睡眠规律性与睡眠时长、体力活动几乎独立（Windred 2024 调时长后保留 83%，SRI 与时长 r = 0.13）；步速与 VO2peak r ≈ −0.5 且调体力活动后不显著。统一 0.7 的中心值与加权结果（0.71）巧合相近，但会高估步数/步速、低估睡眠规律性的独立贡献。
- 一致性检查（引擎测试，不是运行时路径）：维护 5×5 人群相关矩阵 R（VO2max–RHR 0.30、VO2max–步数 0.35、VO2max–步速 0.50、VO2max–SRI 0.10、RHR–步数 0.20、RHR–步速 0.15、RHR–SRI 0.10、步数–步速 0.30、步数–SRI 0.15、步速–SRI 0.05），β_joint = R⁻¹·β_marg，各保留比钳制在 [0.3, 1.0]；若与经验 r_i 偏差 >0.2，以经验 r_i 为准并记录。纯 R⁻¹ 会让 RHR 符号翻转，与经验证据矛盾，故不作主算法。
- 总偏移硬截断 ±10 岁。
- 参照个体 = **同龄同性别人群中位数**（Δ = 0 表示与典型同龄人相同），设置页写明。不采用 WHOOP 式"健康优化个体"参照，否则典型用户一上来就"比实际老 6 岁"。
- r、R、b、各指标每 SD 的边际 ln HR 全部作为引擎包内的**版本化常量**（含来源 URL 与日期），单元测试固定回归值。

**Since AgeEngine 3.8.0** (25 December 2026, D-UI-25: the [plan of 24 December](../plans/2026-12-24-clear-first-minute.md), section 4, and its
[preregistration](../plans/2026-12-25-age-engine-3-8-preregistration.md)). Adopted with Roger's yes on 25 December 2026. The formula is

```
Δ_base = clamp( Σ r_i · c_i · ln(HR_i) / b , ±10 )
```

- **No s(age) on the total.** Under proportional hazards the shift in effective age is about the same at every age (Spiegelhalter 2016). s turns a
  difference in age into years of life left, which an age is not. It stays, with the same values, in microlives (section 6.6).
- **c_i in the place of w_i:** how well a watch reading stands for the true value. VO2 max 0.8, sleeping heart rate 0.9, SRI 0.8 (w was 0.6,
  0.6 and 0.5). It is our judgement, not a measured quantity, and Methods says so. Walking speed keeps its weight by age (0, 0.3, 0.5).
- **Unchanged:** r with its low and high sets, b with its range, every hazard ratio, the SRI curve, the cap of ±10.
- **Refused:** any offset, multiplier or spread for effect, and a correction for the watch's error, which would be in most people's favour.
- **The number shown** is Δ rounded (halves away from zero), then the integer lag (section 6.4), then raised if needed so that the real age plus
  the number is not below 18. For someone under 18 the floor is their own age.
- Estimates stored by earlier versions keep the numbers they were computed with. `BaselineAgeCalculator.Legacy` still gives them, for comparison only.

### 6.3 基准年龄 HR 表

| 指标 | 每单位 HR | 换算（b = 0.09） | w | r（区间） | 参照点 | 来源与限制 |
|---|---|---|---|---|---|---|
| VO2 max | 每 +1 MET 0.87（CI 0.84–0.90） | −1.5 岁/MET | 0.6 | 0.90（0.85–1.0） | HUNT 同龄同性别常模（Loe 2013） | Kodama 2009。Apple 估计系统低估约 6 mL/kg/min：绝对值定位需用户输入一次实验室或跑步测试值做偏置校准，否则显示 ±2.6 岁偏置区间；主要使用个体内 60 日均值相对首 8 周基线的变化量 |
| 睡眠 RHR | 每 +10 bpm 1.12 | +1.3 岁 | 0.6 | 0.75（0.65–1.0） | 60 bpm（男）/ 64 bpm（女） | Zhang 2016 全因 1.09 与 Johansen 2013 夜间 HR 1.17 的几何中值；方法页注明"夜间 HR 口径" |
| 睡眠规律性 SRI | 分段：Windred 2024 五分位中位 65.1 / 75.6 / 81.0 / 85.2 / 89.8 分 × 全调整 HR 1 / 0.80 / 0.75 / 0.72 / 0.70，节点间 ln HR 线性，Q1 中位以下与 Q5 中位以上平坦 | 70 分 +0.87 岁、88 分 −0.27 岁、≥ 89.8 分 −0.33 岁（r·w 已乘） | 0.5 | 0.85（0.80–0.90） | 81（队列中位） | Windred 2024（Table 1、2）；7 天窗按**睡眠日**（当地正午到次日正午）计算，某睡眠日有主睡眠才算覆盖、只比较两日都覆盖的分钟、可比对 ≥ 4 对（没戴 WHOOP 的夜按缺失，不按清醒；since AgeEngine 3.7.0, after a night that was not recorded, the minutes into which the next night's sleep runs past noon are compared on neither day, because the missing sleep may have filled them: a regular night-shift sleeper with a missed night scores 100, not 96.7 (open decision 11, GGIR's rule)），后 4 周平滑；平滑值截断 [60, 95] 只作展示护栏；区间另含「处理方式」带：节点横坐标整体 ±5 分（Fischer 2021、Cribb 2023）；单队列、62 岁人群（2026-09-25 阶段 7 Task 6，AgeEngine 3.4.0；原为每 +10 分 0.87 的线性、参照 80、≥5 有效日） |
| 步速 | 每 +0.1 m/s 0.88 | −1.4 岁 | <50 岁 0（只展示趋势）；50–64 岁 0.3；≥65 岁 0.5 | 0.55（0.50–0.70） | 1.3 m/s | Studenski 2011，≥65 岁临床步速；样本 ≥4 周；截断 [0.8, 1.6] m/s；由 iPhone 而非手表产生 |

**Blood pressure is not part of body age** (Roger, 2 November 2026; AgeEngine 3.7.0; wellness wording audit F6 and the EU launch
research). Until 3.6.0 the table had two more rows: systolic blood pressure from a cuff (HR about 1.4 per +20 mmHg, inferred from
vascular mortality in Lewington 2002, low confidence; +3.7 years per 20 mmHg; w 0.5, × 0.75 from age 60; r 1.0; reference 120 mmHg;
at least 3 readings in 30 days) and Apple Watch's hypertension notification (no change to the centre; the range's upper end +2
years for 90 days). Both are gone: the app reads neither (section 4.2), so body age has four signals. Stored estimates from 3.6.0
and earlier keep the blood pressure entries they were computed with, and the engine skips them when it reads them.

**Factors and the fitness reference since AgeEngine 3.8.0** (25 December 2026, D-UI-25, section 6.2). The hazard ratios, the retention ratios and
the other references are the table's. What the change does to each signal, at the middle values:

| Signal | Factor | Effect on Δ | Reference |
|---|---|---|---|
| VO2 max | c 0.8 (w 0.6) | −0.318313 years per mL/kg/min, about −1.1 per MET | the FRIEND registry's treadmill medians (Kaminsky 2015, below); HUNT until 3.7.1 |
| Sleeping heart rate | c 0.9 (w 0.6) | +0.084997 years per bpm | unchanged |
| SRI | c 0.8 (w 0.5) | 70 points +1.39 years, 88 points −0.44; from +2.174327 (65.1 and below) to −0.520550 (89.8 and above) | unchanged |
| Walking speed | w by age, unchanged | unchanged but for s: −0.23 years per +0.1 m/s from 50, −0.39 from 65 | unchanged |

- **FRIEND** (Kaminsky 2015, Table 3: treadmill, measured VO2max, 50th percentile, mL/kg/min; checked cell by cell,
  [research note](../research/2026-12-24-fitness-reference-check.md)), linear between the ages and flat outside them. At 25, 35, 45, 55, 65 and 75
  years: men 48.0, 42.4, 37.8, 32.6, 28.2, 24.4; women 37.6, 30.2, 26.7, 23.4, 20.0, 18.3. HUNT's Norwegian adults are 5 to 12 mL/kg/min fitter at
  every age, so the typical wearer in the United States read about two years older than they were.
- **Which reading counts:** the mean of the qualified readings of the last 60 days; when there is none, the latest one of the last 90 days, in full;
  nothing older. (Until 3.7.1 a reading counted 0 years after 28 days and was gone after 60.) The heat rule of section 6.4 holds for both. The lab
  offset is the lab value minus the reading counted at that moment. The weekly outdoor-walk action keeps its own 28 days (section 8).

不进入年龄：血压（上段）、爬楼速度、步行稳定性、站立小时、HRV（第二版候选：60 日 HRV 均值落入人群最低五分位时以 UK Biobank HR 1.16 为上限加入，最多 +1.7 岁）。

### 6.4 显示规则

- **How body age is shown since 25 December 2026** (D-UI-25; [plan of 24 December](../plans/2026-12-24-clear-first-minute.md), section 3.5). It wins over the bullets below where they speak of what is shown; the arithmetic,
  the integer lag, the gates, the stored forms and the exports do not change with it.
  - Every place shows it at once: one whole number and one sentence, nothing to tap first. "By our formula, your body age is", 33, "3 years younger than your real age, 36" (at 0 "The same as your real age"; without
    a birthday the signed difference). The sentence follows the shown difference to the year; the presentation class (呈现类别 below) stays in storage, reports and exports.
  - No range is shown anywhere, and the page's chart is one line beside a dashed line at the real age. The interval is still worked out, stored and exported.
  - While the gates have not passed the number carries "Early" / 初步; the page does not list the gates. Without a number each place says what it takes.
  - The older widget's three-second line reads "Body age −3 yrs" / 身体年龄 −3 岁. The stored form below keeps its range.
  - Settings has one switch, "Show body age". Unticked it hides the number everywhere (`hidesAgeLine`); ticked it clears both stored preferences (`hidesAgeLine`, `bodyAgeOptOut`), which go on hiding it until then.
- 主数字为 Δ（比实际年龄 ±N）；格式"比实际 −3 岁 (35–39)"（英文 "Your age −3 yrs (35–39)"，2026-09-24 阶段 5 copy-en：结算表存中文格式的存储形，显示时解析回结构按语言渲染，第 11.8 节）。这是存储形与组件年龄行的写法。**app 内**（D-UI-8、D-UI-10 第 3、4、7 条，2026-10-09）：首页身体年龄条目出整数年龄（如「37 yrs」，不知道出生年份时出带符号的 Δ）与按呈现类别说的一句（下面「呈现类别」一条），详情页另给「Likely range 35–39 yrs」与实际年龄；区间只写数值，不写「About N yrs either way」（van der Bles 2020 同理）。首页条目默认斜线遮住、点「Tap to show」才显示——每次进入首页的视图状态，不存盘、不改设置；详情页「Hide on Home again」再遮上。
- 区间 = 各 HR 的 95% CI 代入 ⊕ r 的低/高集合（各 r_i 按贡献符号逐项取端（盒子极值），不假设各 r 完全相关）⊕ b ∈ [0.085, 0.10] ⊕ 卡尔曼后验 ±1.96 SD ⊕ 传感器系统偏置的联合范围。Typical half-width (AgeEngine 3.7.0, Roger, 2 November 2026): about ±1–2 years with a VO2 max calibration and about ±4 years without one (the ±2.6 bias term); the regression fixture, about 1 SD better on each of the four signals, gives ±1.6 and ±4.2, and plausible profiles from 30 to 70 years give ±1.0–2.3 and ±3.6–4.9. The earlier "典型 ±2–3 岁" came from a fixture that also carried cuff blood pressure.用数值区间而不是口头模糊（van der Bles 2020：数值区间不损害信任，口头模糊才损害）。方法页把三个主要来源（HR 置信区间、指标重叠、Gompertz 斜率）分别标出。
- 整数滞后：后验均值越过 x.5 边界且连续 2 次周更仍在同侧，或累计变化 > 该指标 MDC95，才改显示整数。
- **冷启动给最可能的预测，不留空白**（D-UI-10 第 10 条，2026-10-09 修订原「冷启动显示校准中徽章而不是宽区间」）：校准门没过时，app 显示 AgeEngine 每周照算的中心值 Δ 与区间（`BaselineAgeEstimate.delta` / `interval`；校准期 `displayedDelta = nil`、整数滞后不推进，都不变），标「Early estimate / 早期估计」（only the two words since 20 November 2026: Roger removed the confidence marks from the UI, D-UI-9 amended）；「身体年龄」详情页列出四道门、满足了几道。四道门（`CalibrationGate`）：打分夜 ≥ 21；SRI ≥ 4 个有效周；VO2 max 近 8 周 ≥ 1 条且累计 ≥ 3 条合格估计；步速近 8 周里 ≥ 4 周有样本。后两门有 8 周豁免：首个打分日起满 8 周、该项近 8 周仍没有样本 → 视为这个来源不可用、不再拦着（贡献标灰）；不满 8 周时没有样本仍算没过。解除是一次性的：已经显示过年龄的人，窗内计数之后跌破门槛也不回到校准中。不给「还要几周」（那是新规则）。画面：体型锁持平（第 10.2 节），组件年龄行仍是「校准中」；小人照常上色（2026-11-09 Roger 裁定，原为「小人仍是线稿」；只有今天什么数据都没有时才画线稿，第 10.6 节）。
- VO2 max 超过 4 周无合格样本时该项贡献标灰。
- 来自 DLM 水平的指标（睡眠 RHR、步速）要有观测才进年龄（2026-09-24，实地核对 1，AgeEngine 3.3.0）：DLM 对从没观测过的特征照样逐日给出水平（就是冷启动先验），不能当成测量——一次观测都没有则该项不出现（标灰，不进中心值与区间）；有过观测但不够则标灰（years = 0、不进区间）：步速按 6.3 的「样本 ≥4 周」（近 8 周里 ≥4 周有样本，与校准中的门同一个数），睡眠 RHR 近 28 天无观测（与 VO2 max 的 4 周同一时长）。
- **When there is a number, since AgeEngine 3.7.1** (25 December 2026, D-UI-25; the plan's 4.3 and the preregistration's section 10). It wins over the
  bullets above:
  - **No number** while cardio fitness or the sleeping heart rate does not count, or with fewer than 7 scored nights, also for someone who has had
    one: without cardio fitness nearly everybody would read as their real age. What was shown last is kept, not advanced. The 8-week waiver of the
    VO2 max gate is gone. The estimate names what is missing (`BaselineAgeEstimate.missing`), cardio fitness first.
  - **"Early"** from there until the gates have passed. The gates are the same, except that walking speed is asked for only from age 50 (and still
    waived after 8 weeks without any).
  - **The first number comes on the day the rule is met.** While there is none, the estimate is worked out again at every written settlement, not once
    a week.
  - **The first weeks' sleeping heart rate** is the plain mean of the last 28 days' nights, from 7 nights on, until the filter's trend has taken in 7
    nights: the filter takes in no night before the 15th.
- **What AgeEngine 3.8.0 changes in this section** (25 December 2026, D-UI-25; sections 6.2 and 6.3):
  - A cardio fitness reading counts for 90 days, so no bullet above greys it after 4 weeks.
  - The range follows the same rule with the new factors and without s. The regression fixture gives ±3.0 with a VO2 max calibration and ±5.6 without one
    (±1.6 and ±4.2 before); typical and less typical people from 30 to 70 give ±1.7–3.4 and ±4.3–6.0. It is stored and not shown.
  - **The first settlement after the update shows the new formula's whole number at once, one time, past the integer lag.** It is recognised by the
    version on the stored lag. The body shape goes on smoothing.
  - The weekly chart and the export's monthly body age begin with the new formula: weeks stored by an older one are left out, never rewritten.
- 不做"今日分解"条形图（第 3 节非目标，2026-09-18）；"与 VO2 max 部分重叠"之类的说明放方法页。
- **Apple 单持**（阶段 7 车道 I T35）：睡眠 RHR 的参照点（60 / 64 bpm）沿用——Apple 的睡眠 RHR 同为睡眠构念（第 4.2 节，R-P7-I13）；SRI 用 Apple 合成的睡眠记录，覆盖规则不变；「HRV / 睡眠 RHR ≥ 21 晚」按打分夜数（R-P7-I15）。AgeEngine 的计算对两种来源相同（版本未动）。**待定**：年龄数据说明（`dataNotes`）标出夜间来源，形状未定，排在 UI 阶段。
- **呈现类别**（2026-09-25，阶段 7 Task 7，AgeEngine 3.5.0）：|显示 Δ| ≤ 4 为「与同龄人持平」，≤ −5 才说更年轻、≥ +5 才说偏老（Oura ±5；Bonner 2022：年龄框架容易带来负面情绪）；数据产品只给类别与数，画面的拄杖与「偏老」同阈（10.2）。
- **可关闭**（同日）：设置里关掉身体年龄 → 年龄行隐藏、app 首页的身体年龄条目与详情页不出现、体型锁持平且不画年龄的线稿、日报 / 周报 / 导出不含身体年龄；年龄照常在后台算，再打开时历史都在。
- **The figure's daily age and body age** (adopted 10 November 2026, the daily-age design note's questions 4 and 7; section 10.2):
  the drawn figure no longer follows body age. The cane leaves body age (it belongs to the older figure's painting, D-UI-13);
  calibration no longer locks the figure (the daily age needs its own 21 days of history, with a fixed cut before). **One
  switch:** turning body age off in Settings also keeps the figure at the middle age (a grown-up's day) every day; there is no
  separate switch for the figure's age. The daily age is still computed and recorded in the background, as body age is, and shows
  again when the switch is turned back on. Phase 2 (11 November 2026) wires these into the picture: with body age off the scene's
  composer draws a grown-up's day whatever the record says (`SceneComposer.figureAge`), and Home's "Today's age" entry, its page
  and the summary line's age are not shown; the record is still written every morning.
- **首页隐藏年龄行**（`hidesAgeLine`，设置里「Hide body age on Home」；D-UI-10 第 3 条）：只拿掉 app 首页的身体年龄条目，组件里点小人也不出年龄行；体型、报告与后台计算不变。
- **VO2 max 样本**（同日，缺陷 16）：锻炼气温 ≥ 30 °C、样本时刻落在该锻炼结束前后 2 小时内的估计**剔除**（不校正，样本值不改，剔除留痕；Arngrímsson 2004 热环境 VO2max −4%，对可穿戴是推断）；单样本 SD 按人估——近 180 天相邻样本差的 1.4826 × MAD / √2，≥ 8 个样本才用，夹 [1.2, 3.0]，否则 1.2——只影响区间。

### 6.5 状态项（只调区间与状态档）

- HRV：z = d_t / 0.15（ln 尺度），裁剪到 ±0.5 ln；斜率 2.5 岁/ln 单位，上限 ±1.25 岁。依据是一般人群、校正 RHR 后的 UK Biobank 结果（15 秒 RMSSD 最低五分位全因死亡 HR 1.16 → 1.5–1.75 岁），不用 Jarczok 2022 的 1.56（混合临床人群、未校正 RHR、长期暴露）。
- 睡眠 RHR：偏离每 +5 bpm +0.55 岁（Zhang/Aune 的一半强度）；与 HRV 偏离正交化，第二项乘 √(1−ρ²)，ρ = 0.5（RHR–rMSSD r 0.39–0.67）。
- 合并后硬截断 ±1.5 岁，再乘卡尔曼增益（噪声大时自动趋 0），权重 0.25，只影响区间与方向提示。
- 带 EXOGENOUS / TRAINING / TRANSIENT_IMMUNE 标签的夜状态项置零；TRAVEL 期间状态项不评估。
- 四档状态文字（参考 Apple Readiness 的 Recover / Pace Yourself / Ready / Go For It）：由 7 日滚动 ln rMSSD 相对 SWC 带的位置与急性层状态决定；急性层 R2 激活时固定为最低档；画面不另作提示（第 7.4 节）。
  2026-09-25 起（阶段 7 Task 16，`AgeEngine` 3.6.0）带位置取第 5.5 节的**持续带位置**（坡度档滞回，只在明确、持续的变化后换档）；旧引擎输出没有它时退回当天的带位置。
- **HRV 与睡眠 RHR 的联合解读（C5，裁定 R-P7-27）默认不改档**：「高负荷期 HRV 带上 + 睡眠 RHR 低于其范围 → Steady」（J1）与「HRV 带内 + 睡眠 RHR 高于其范围连续 ≥ 3 夜 → Care」（J2）
  只在回放实验室里作变体（睡眠 RHR 的范围 = 最近 28 行合格夜的中位 ± max(0.5 × SD, 1 bpm)，≥ 14 个值）。回放第 22 节：J2 在缓慢 RHR 上升（+0.1 bpm/日 × 8 周）爬坡期
  的 Care 占比只比成对空跑多 4.0 / 3.6 个百分点（预注册的「可提请」要 ≥ 5），空跑 Care 却多 3.7 / 3.5 个百分点（要 ≤ 2）：不提请；J1 只改 0.4% 的天，实验室没有「过度训练」
  的真值，只报告。睡眠 RHR 的范围照样进准备度解释的贡献因素（第 4 节数据产品，T20）。
- 单夜 ln rMSSD 变化 < 0.23（单夜 MDC95）不作为任何组件文案的依据。
- 冷启动 6 周后，用用户自身日级残差估计 RHR–HRV 的个体内相关，替换上面的 ρ = 0.5；基准层的人群相关矩阵 R 不用个体数据更新（个体内相关与人群间相关是不同的量）。

### 6.6 微生命

**定义**：1 微生命 = 30 分钟预期寿命（Spiegelhalter 2012）。语义严格为"若长期像今天这样生活，按人群研究折算的日均差额"。组件文案带"折算"限定词，禁用"今天多活/少活了 X 分钟"。

**换算**：

```
微生命/天 = −k(age, sex) × Δ_behavior
Δ_behavior = Σ r_i · w_i · ln(HR_i) / b     （仅行为项，b = 0.09，不再二次打折）
k(age, sex) = 17,532 × s(age) / (RLE_years × 365.25)
```

RLE 取用户所在地寿命表按性别/年龄的剩余寿命期望，随生日自动更新。校验：35 岁男 RLE 45 年 → k ≈ 1.07，与 Spiegelhalter 原文 10.9·ln r 一致；25 岁 ≈ 0.85、45 岁 ≈ 1.2，与原文"基线年龄 ±20%"一致。所以"老 1 岁 ≈ −1 微生命/天"在 35 岁附近成立，其他年龄由 k 自动调整。每日结算把不确定性区间（r 低/高集合 × b 两端）一并存入 SwiftData。

**行为项 HR 表（只进微生命，不进年龄）**

| 项 | 换算（b = 0.09） | w | r | 证据等级 | 来源与限制 |
|---|---|---|---|---|---|
| 步数（<60 岁） | ≤4,000 步 +2.2 岁当量；6,000 步 0；8,000 步 −1.7；≥10,000 步 −2.8 后封顶 | 0.5 | 0.50（0.3–0.6） | A | Paluch 2022 四分位 HR 0.60/0.55/0.47 平滑；≥60 岁平台点下移到 6,000–8,000；r 反映心肺适能对活动通路的吸收（ACLS）与步数–VO2 max r ≈ 0.3–0.47 |
| 睡眠时长 | <6 h：HR 1.27 → +2.7 岁当量 × 0.5 反向因果折扣 = +1.3 岁；6–8.5 h：0；>8.5 h：第一版 0 | 0.4 | 0.85 | B | 设备测量 U 形（UK Biobank 90,398 人）与自报相反，长睡侧孟德尔随机化无因果，故长睡不惩罚；时长与规律性几乎独立 |
| 久坐 | 第一版权重 0 | 0 | — | C | Apple "站立小时"是轻活动代理不是久坐时间（JMIR 2024），无可迁移的 HR；久坐信号由步数项承载；第二版可用逐小时步数 <100 的小时数做久坐代理 |

- **步数项读「活动步数」**（2026-09-25，阶段 7 Task 7）：骑行、游泳、划船、椭圆机、滑雪、手摇车与轮椅锻炼按 MET 折步当量（< 3 MET 不折、3–6 MET 100 步 / 分、≥ 6 MET 130 步 / 分，Tudor-Locke 2018；缺 METs 时按类别缺省），扣去锻炼窗内手表已计的步，只往上加、不低于实测；走跑类不折（步数已计），瑜伽拉伸不折。轮椅使用者（HealthKit `wheelchairUse`）以推动次数（1 次按 1 步）+ 锻炼当量代替步数，标低置信。活动步数只进这里与动作触发 2（同一个数，第 8.1 节），不进基准年龄。换算为模型假设（弱），方法页写明。
- 单日硬截断 ±5 微生命（Spiegelhalter 表中日常行为量级 ±1 到 ±4，吸烟 −10）。
- 显示粒度 0.5 微生命（15 分钟）。
- 状态项对微生命贡献为 0。
- 带标签的日子：EXOGENOUS / TRAINING / TRANSIENT_IMMUNE 日行为项照常结算；TRAVEL 日整体记为"不可评估"，不计入 28 天滚动均值（不记负、不补零）；急性层 R2 激活日行为项照常结算，画面不另作提示（第 7.4 节）。

**聚合**：不做月度求和（Σ f(x_day) ≠ 30·f(mean x)，且"本月少活 10 小时"是用户必然产生的错误读法）。改为 **28 天滚动均值**（微生命/天）及其对偶表述"若每天都像这 28 天，相当于同龄人中 ≈ ±X 岁"，等价于 WHOOP Pace of Aging 的 30 天窗。不做按周求和的柱状图；周通知里若提到 28 天均值，标注"人群终身平均换算，非实际损失或获得的寿命"。冷启动前 6 周不显示滚动均值。

**结算**：按 `cycle_id` 幂等结算，触发源按第 11.4 节四级触发取最早可用者。`PENDING_SCORE` 时行为项照常结算并标"部分"、状态项留空，组件第三行显示"等待 WHOOP 打分"；重试截止（14:00）后转为临时结算（第 11.4 节），SCORED 出现后覆盖。`UNSCORABLE` 只结算行为项并标注。`updated_at` 变化触发重算，重算差值 ≥0.5 微生命时事件日志记"已修正"，画面只更新小人位置（2026-10-08 照此接上：差不到 0.5 的重算记 `rescored`，结算照样覆盖）。

---

## 7. 变化检测与通知（原 D5）

设计原则：**分层、可校准、有全局误报预算**。原设计的"三个独立检测器 + 按条数计预算"被推翻，理由有三：Mishra 2020 的 CUSUM 只对单变量 RHR 且用 1 小时分辨率的 28 天窗（约 670 个点）估零分布，本项目每天只有 1 个夜间点，多变量 CUSUM 的 ARL 表对 h 极敏感且无可穿戴验证；文献里最成熟的可穿戴急性检测器在真实生活中的无意义报警率是每 3–4 个月一次（Mishra 健康期 0.29 次/30 天，Alavi 日级特异度 86.9%），ARL0 = 180 天在真实生活中不可达；BOCPD 假设突变与段内独立，而健康人慢指标的变化是渐进的，它对"变好"几乎永远不触发，对缓慢变坏会产生一串低后验假变点。

### 7.1 急性层（单侧，只看恶化）

**为什么要区分外源扰动**：饮酒 1 杯即 RHR +2.4–2.8 bpm、HRV −3.3–3.8 ms（WHOOP 4.0 五百万人日）；晚睡 1 小时 RHR +1.1 bpm；大强度训练当夜 rMSSD 可降 13–45%；疫苗第 1 夜 RHR/呼吸率/皮温同向升高。这些幅度与感染早期同量级，且 API 只给整夜汇总值，前半夜集中偏离、REM 延迟等夜内特征都不可得。能被动区分的只有三件事：**呼吸率**（饮酒不升、感染必升、健康人夜间 SD 仅 0.51 rpm）、**持续性**（饮酒典型为单夜、次夜回带；感染簇平均 6.2 天，非感染簇 3.5 天）、**时区偏移**（API 里唯一确定性的外源标签）。

**基线**：滞后稳健基线，不用 DLM 残差。取第 t−21 至 t−7 夜共 15 夜（闭区间 t−21…t−7）的中位数与 MAD（Miller 2020 的做法，刻意滞后以免基线被发病早期抬升吸收）：

```
z_t = (x_t − median(x_{t−21..t−7})) / (1.4826 × MAD 同窗)
```

分母有逐通道的绝对下限（2026-09-25，阶段 7 Task 11，ModelEngine 2.15.0——Mac 上做完时标 2.14.0，合入时 2.14.0 已归车道 I T33a，按合入先后改号）：z_t = (x_t − median) / max(1.4826 × MAD, 下限)，呼吸率 0.3 rpm、
男性皮温 0.2 °C（女性 0.3 °C，见本节末）、ln rMSSD 0.05，睡眠 RHR 不设。理由：15 夜 MAD 的高斯效率只有 37%，实测夜间 RR 噪声约 0.17 rpm 时
RR_z ≥ 2 只要 +0.35 rpm（算法审计第 2 项）；下限让它至少要 +0.6 rpm。依据：`docs/replay-results.md` 第 20 节（预注册网格 + 第四轮，调参 / 留出 /
新种子三组；裁定 R-P7-C12、C13）。同一预注册里被评估而**没有**采纳的：t−67…t−7 干净窗的 Qn 刻度、相邻对 φ 向 0.4 收缩、经验方差或块自助法的 ARL0
校准、未确认 R1 夜的补喂、「皮温夜要 RR_z ≥ 1」的门、h 的倍数——它们要么把检出压低 3–16 个百分点，要么在留出种子上超出红色预算（第 20.2、20.4 节）。

四通道：睡眠 RHR↑、呼吸率↑、皮温↑（先做 60 日去趋势）、ln rMSSD↓。最少有效夜 10（2026-09-17 R-1-3：原 14 在 15 个下标里要求 ≥14 有效，按可穿戴常见的 10% 缺失率约 45% 的日子基线不可用；改 10 后不可用率 <0.3%）。个人典型范围 = 中位数 ± 2 × MAD（近似 Alavi 2022 的 +3 bpm）。

**规则集（全部只用 recovery / sleep / cycle 汇总字段）**

- **R0 上下文调阈**：当夜带 TRAVEL / TRAINING / LATE / WEEKEND 标签时，确认层阈值 h × 1.5，且当夜不允许单独触发。2.17.0 起 CLOCK_SHIFT 也是 R0，倍数 ×1.25（同夜多个 R0 标签取最大倍数）；FEELING_UNWELL 不是 R0——它的夜排出基线与校准，急性规则照常判（第 5.2 节）。
- **R1 单夜外源判定**（不通知、不更新 β、状态项置零）：RHR_z ≥ 2 或 rMSSD_z ≤ −2，但 RR_z < 1.5 且 皮温_z < 1.5，且睡眠变差——REM 时长或 SpO₂ 相对各自的 15 夜滞后基线（辅助通道，与四通道同一窗与刻度，不做检测）z ≤ −1.5 之一，或总睡眠比前一夜短 ≥ 30 分钟；若次夜 RHR 回到 < 基线 + 2 bpm，则关闭并打 EXOGENOUS 标签。（2026-09-25，ModelEngine 2.15.0：原「REM 下降 15 分钟、SpO₂ 下降 ≥ 0.5 点」低于噪声——SpO₂ 实测夜间噪声约 2.3 点，约 44% 的夜偶然满足，R1 实际退化成「RHR 升、RR 与皮温没升」；裁定 R-P7-16、R-P7-C13。）
- **R2 疑似疾病候选**（触发层）：RHR ≥ 基线 + 4 bpm（Alavi 2022 阈值）或 RHR_z ≥ 2 **连续 ≥2 夜**，且 RR_z ≥ 2（≈ +1.0 rpm）或 皮温_z ≥ 2 至少 1 夜同向。若 REM 显著减少而呼吸率与皮温均正常，退回 R1。
- **确认层**：单变量单边 CUSUM，主通道 = 睡眠 RHR，k = 0.5（针对约 1 SD ≈ 2.5–3 bpm 的漂移）；iid 理论 h ≈ 3.0 只作起点（Siegmund 近似，k = 0.5、ARL0 = 120 → h ≈ 3.0；原 3.4 对应 ARL0 ≈ 181，是 180 天的旧目标，2026-09-17 R-9-2），最终 h 由设备端 10⁴ 条 AR(1) 模拟校准（φ 用用户自身残差估计，健康人夜间 RHR 残差 φ 常在 0.3–0.6），目标 ARL0 = **120 天**，校准在剔除 R0/R1 标记夜后的残差上做。取 120 而非 180 是诚实地承认每年约 3 次无意义报警。CUSUM 统计量 > 0 期间冻结第 5 节 DLM 的水平更新，**至多 28 天**：本段统计量连续 > 0 的第 1…28 天冻结，第 29 天起水平恢复更新（统计量照常累积，越阈、确认、门与报红都不变），直到统计量回到 0 或被清零（报红、R3 撤销、缺失重置、硬件更换）后下一段重新计；按日历天计，缺失夜照计。上限的理由：冻结是为了不让急性期读数污染基线，急性病簇平均约 6 天；而下文推送规则的次要通道门让「连续越阈、呼吸率与皮温不升」不报红也不清零，缓慢持续的 RHR 上升（例如 +0.1 bpm/日）会让统计量长期 > 0、水平被永久冻住，长期层学不到它。依据：`docs/replay-results.md` 第 11 节回放（L ∈ {10, 14, 21, 28, ∞} 各让引擎整段重跑：红色与感染检出各 L 逐夜相同；+0.1 bpm/日 × 8 周的上升检出 ∞ 的 74% → 82%，成对比较多检出 10 次、少检出 0 次；空跑里统计量 > 0 的段只有 2% 长过 28 天，感染夜只有 1% 因上限解冻）与控制者裁定 R4-5-1（2026-09-24，ModelEngine 2.7.0）。缺失 >14 天重置基线。
- **R3 短暂免疫撤销**：R2 推送后若第 3–4 夜全部通道回到带内（疫苗反应 4 夜内回基线），把该簇改标 TRANSIENT_IMMUNE，不进长期层、不更新 β，通知历史改写为"短暂扰动，已恢复"。代价是真正的轻症感染也会被撤销，方法页写明。（2026-10-08：点开那条急性通知时落点卡片显示改写后的一版——「更新：短暂扰动，已恢复」+ 回到平常范围的一句，之前改写只落了事件、点开仍是原文。）（Roger, 1 November 2026, decision 12, F5: the card says 「更新：短暂的变化，已回稳」 / "Update: a short change, now settled" and no longer infers a cause: "Short changes like this often follow a late night, a hard session, drinks or a recent vaccine." / 「这样的短暂变化常见于晚睡、大强度训练、饮酒或刚打过疫苗之后。」）
- **R4 热夜**：皮温_z ≥ 2 且 RHR↑ / HRV↓ 但 RR_z < 1 时不视为发热（卧室 >24 °C 即可产生同样组合），只记录不通知；该夜的皮温既不算 R2 的次要通道，也不算确认层次要通道门的证据（见下文推送规则）。

**推送规则**：R2 候选当夜为黄（只记录，不进画面）。确认层越阈且次夜仍越阈为**确认成立**；确认成立且**次要通道门**打开——当夜或前 2 夜里呼吸率或皮温的基线 z ≥ 2（与 R2 的次要通道同一阈值）；被 R4 判为热夜的那一夜，皮温 z 不计入门，呼吸率照常计入（与 R2 不计热夜同一口径）——为红（推送）。门不开不报、不清零，统计量照常累积，次夜仍越阈就再确认、再看门；报红后清零（一次事件报一次）。呼吸率或皮温没有基线的通道跳过（R-8-8）；两个通道在这 3 夜里都没有 z 时门关着（与 R2 一样要正向证据），并记一条 `cusum.secondaryGateUnassessable` 降级（热夜的呼吸率必有 z，热夜不会让门变成无从判定）；门挡下的夜在引擎输出里另记一位（`cusumGateWithheld`），可复盘。依据：本节开头的论证（饮酒不升呼吸率、感染必升，呼吸率是唯一能被动区分的通道）与误报率回放（`docs/replay-results.md` 第 5 节第 1 条：红色事件 5.02 → 3.39 / 人年，感染检出 68% → 67%）；控制者 2026-09-24 裁定采纳（ModelEngine 2.2.0）。「R4 热夜的皮温不计入门」的依据：R4 本身（热夜不视为发热）与 `docs/replay-results.md` 第 9.4 节回放（2.2.0 的门让热夜的皮温开门，窗内热夜是富集最高的红色成因 ×2.6；排除后红色事件 3.39 → 3.00 / 人年、感染检出 67% 不变、无意义推送 5.93 → 5.57、上界 6.24 → 5.76）；控制者 2026-09-24 裁定采纳（ModelEngine 2.3.0；生产引擎复核见第 10 节：急性层与预测逐夜相同，无意义推送 5.62、上界 5.80，比预测多 0.05，来自长期层的二阶效应）。**一个红色事件只推一次**（Roger, 1 November 2026, decision 12, F3）：同一事件后来的红夜不再推送，只更新那条推送的落点卡片（第 7.4 节）；原为「红色后同一事件 7 天内最多再报 1 次升级」。

**预期表现（2.15.0）**：阶段 7 实验室人群三组种子各约 300 人年（`docs/replay-results.md` 第 20.4 节，调参 / 留出 / 新种子）：红色事件 2.40 / 2.62 / 2.25 每激活人年
（A3 之前 3.00 / 3.19 / 2.83）；感染簇检出 388 / 574、386 / 579、379 / 581（A3 之前 379、393、378，合计 1,153 对 1,150）；无意义推送 4.90 / 5.17 / 4.58；
长期层 ≤ 0.52；数值失效 0。生产引擎整段重跑见第 20.5 节。下面一段是 2.3.0 时的记录，保留作对照。

**次要通道门的变体都没采纳**（截至 2026-10-02）：白天零步心率作第三个 OR 通道（阶段 7 T13，回放第 33 节，见第 4.2 节白天零步心率一行）；Apple 单持的呼吸率门（车道 I T33d，回放第 26 节：降门阈检出更高，但提醒精度掉到现行以下，被护栏挡掉，选中现行点，引擎不改）。门对两种来源都是上面这一条；Apple 的呼吸率与皮温都结构性缺失时门按 R-8-8 关着（R-P7-I18）。

**终版**（阶段 7 收口，2026-10-02 Linux 预览，非正式，正式以 macOS 为准，回放第 37 节）：WHOOP 口径调参 / 留出种子红色 2.40 / 2.63，感染簇检出 67.9% / 66.7%（第 16 节现行 66.0% / 67.9%），无意义推送 4.91 / 5.20，长期层 0.45 / 0.54，行为层 2.21 / 2.20；Apple 单持按性别全过（男红色 1.79 / 1.98、女 1.67 / 1.51）。

**预期表现（2.3.0 时的记录）**（合成人群回放约 300 人年，采纳后以生产引擎重跑，`docs/replay-results.md` 第 10 节（ModelEngine 2.3.0）；合成人群不是真实数据，开推送前仍按第 13 节用用户自己冷启动 8 周的数据回放）：无意义红色事件 3.00 / 人年（目标 ≤ 3，恰在线上：按用户整群自助的 95% 区间 2.68–3.33；男 3.65、有经期记录的女性 1.38、无记录 4.41）；感染簇检出 67%（95% 区间 63–71%，同窗背景 6%，延迟中位第 3 夜；峰值 RHR < 6.5 bpm 的 63%）；疫苗簇推红 23%。「≤ 3 / 年」与「70–80% 灵敏度」在这套人群上不能同时满足（原先的「约 70–80%」是间接推算）。残余误报主要来自连续多夜饮酒、假期、热夜与未建模的黄体期（红色成因的富集倍数 1.6–2.3；R4 只认 RHR↑ / HRV↓ 且 RR_z < 1 的热夜，其余热夜的皮温仍算门证据）；单夜饮酒由 R1 判外源（EXOGENOUS 夜不喂确认层）并被门挡下，晚睡、周末、训练由 R0 调阈吸收（成因不富集）；出行跨时区虽有 TRAVEL 标签调阈仍略富集（×1.6），只占红色的 5%。R3 对推送量几乎没有作用：疫苗反应显著的只有 1–2 夜，只有 17% 的疫苗簇成 R2 簇，撤销又在推送之后（只改写通知历史）。

**文案**：按 Apple 做法列出良性原因（饮酒、睡得少、旅行、大强度训练、疫苗、月经周期、卧室过热；「睡得少」 / "a short night" since decision 12, F11, 1 November 2026），明示非医疗判断。The push also names the secondary channel the gate saw (decision 12, F4): 「{呼吸率 / 皮温}也高于你平常的范围。」 / "Your {breathing rate / skin temperature} was also above your usual range.", from the engine's own nightly baseline z (no engine output changes). 与 WHOOP Health Monitor 去重：设置里提供"急性预警交给 WHOOP，本 app 只看长期"开关。2.17.0 起当夜带 CLOCK_SHIFT 时最可能的原因说「时钟拨动 / 夏令时」（2026-10-08 接上：排在训练、晚睡、周末之前；T15 只加了文案、没进优先表）；详情层的日常原因只列测到或记下的（TRAVEL、CLOCK_SHIFT、LATE、TRAINING、热夜、晚锻炼、导入的饮酒、有记录的 LUTEAL），都没有才用上面的通用列表（第 4 节数据产品，T20 / T21）。

**女性用户**：若 HealthKit 有月经记录，第 5 节的周期相位项必须启用；皮温通道典型范围下限放宽到 ±0.3 °C。

**月经周期的新口径（2026-09-25，阶段 7 Task 12，裁定 R-P7-17…21、R-P7-M1…M13；部件已合入、两次预注册都未采纳，现行仍是下面括号里的旧口径 `.legacy`）**：
黄体 = 从预测下次开始往回数 13 夜（预测 = 最近一次开始 + 最近 6 个已登记周期的中位），超期 1–7 天仍算黄体，之后、或最近一次开始已过 60 天为「未知」，
不按周期长取模；相位只看不晚于当夜的起点。生殖健康区间（避孕、妊娠、哺乳；第 4.2 节，阶段 7 T34 读取）没读到时（还没请求过读权限，Q2「不同意」分支）宫内节育器规则对所有人——已登记
周期 ≥ 3 个且周期长 CV < 20% 才建周期；读到时激素避孕、妊娠 / 哺乳与其后 12 周不建周期，妊娠三种门控期内睡眠 RHR 与 ln rMSSD 的长期层不评估。
黄体期效应的四种扣法（分层窗 / 扣个人相位偏移 × LUTEAL 在不在 R0）由回放的预注册 V 表选；第 5.1 节的周期项改为锚定相位的回归形式
（F = [cos jφ, sin jφ]、G = I，相位未知的夜不贡献）；经期起点晚登记时引擎从最早受影响夜之前的检查点续跑（增量 = 全量）。
回放第 21 节：没有一种扣法在合成人群上同时满足红色预算与「激素避孕者不被打 LUTEAL」（后者要读避孕记录），所以不采纳
（旧口径：最近一次开始按档案周期长取模、周期后半为黄体，LUTEAL 入 R0，分层基线窗，Fourier 从第 0 行转相位，锚点变化不重放）。
2026-09-26 在 2.15.0 上重跑（裁定 R-P7-M12）：红色约束已解（全人群 2.40 / 2.63），但读不到避孕时激素避孕组的 LUTEAL 精确率必然 0%，仍没有可行格。
第二次预注册（R-P7-M13，回放 21.Q：候选 Q1–Q4 读得到避孕、实验室记录比例 0.5 / 1.0 两档都要过、新种子）**也没有可行格**——Q1 / Q2 全人群检出低于旧口径，
Q3 / Q4 有记录女性的红色高于男性（macOS run #42 与 Linux 预览逐数相同）。所以第二次也不采纳：生产留 `.legacy`，生殖健康三类（第 4.2 节，T34）不申请也不读，
再改就要第三次预注册、新种子（第 16 节第 14 条）。

**「有点不对劲」三级（2026-09-26，阶段 7 Task 21，裁定 R-P7-E45、E46、R-P7-I22；Insights 1.1.0）**：详情层每天给一级——没有 / possible（「有点不对劲」）/ likely。
- **likely** = 未被 R3 撤销的红事件期，与推送逐日一致（回放核对 likely 与红事件期 0 天不一致）；画面显示 Recover。
- **possible** = 不到 likely，且（当夜急性黄；或当夜 ≥ 2 个通道超出；或连着两夜都有通道超出——生产取「任意通道」）。「超出」= 滞后基线 z 越过 θ = 2.75（睡眠 RHR、呼吸率、皮温 z ≥ θ，热夜的皮温不算；ln rMSSD z ≤ −θ），缺 z 的通道既不算超出也不算正常；确认层门扣住的夜不另算（生产设置 θ 2.75 · 任意通道 · 门不算，第二次口径 R-P7-E46）。**永不推送**，只把画面的显示档上限压到 Steady（第 10.1 节），详情层列出测到或记下的日常原因。第一次口径的六格空跑 possible 30–47 / 激活人年，没有可行格；第二次口径按 R-P7-I22 ⑤ 放宽（possible 只影响画面），选中的这一格在两组种子上 possible ≤ 12 / 13 每确认层激活人年。
- 用户当夜标了 FEELING_UNWELL（第 5.2 节）时，详情层照样给出这一项（「你标了身体不适」），级别不因此改变。
- 数字只在详情层；推送、动作的来源与引擎都不读它，画面只经显示档受它影响。Apple 单持在同一设置下复验过（回放第 35 节 (c)，T37 第二部分）。

### 7.2 长期层（双向，第一版不用 BOCPD）

- 对象：各慢指标（VO2 max、步速、睡眠 RHR、SRI；blood pressure is not read, 2 November 2026）的第 5 节 DLM 加**局部线性趋势**状态；夜间 ln rMSSD 由长期层专用的趋势滤波器评估（裁定 R-F2，见本节末）；2.18.0 起加两个心肺通道——步行平均心率、一分钟心率恢复（阶段 7 T18，见本节末）。
- 节奏：**每 4 周结算一次**，检验过去 8 周的累计变化，不做每日滚动检验。
- 判定：累计变化的 90% 可信区间不含 0，且 |Δ| > max(MDC95_week, MCID)。MDC95_week = 2.77 × SEM_single / √n_week（周有效样本 ≥4）。
- MCID：VO2 max 1.0 mL/kg/min；步速 0.05 m/s（Perera 2006 小有意义变化）；夜间 RHR 2 bpm；夜间 ln rMSSD 0.075（裁定 R-F2）；SRI 5 分。
- 双向：好转与恶化都记入"变化收件箱"并进周报；恶化可进周报的显著位置。
- 启用时间：第 27 周起（8 周基线 + 4 个月度窗）。
- BOCPD 留到第二版：≥26 周数据后，λ = 52 周，β0 由用户前 8 周经验方差估计，触发 P(run length ≤ 8 周) > 0.8，且先在回放数据上验证一年内假变点 ≤1。
- **裁定 R-F2（2026-09-24，实地核对 1 的后续；`ModelEngine` 2.11.0）：长期层加夜间 ln rMSSD。**
  - 起因：R-F1（第 5.5 节）让一眼坡度只看「今天相对最近 4 周」，比 4 周更长的趋势要由长期层与行为层在周报里接住；但两层都没有 ln rMSSD 通道——`docs/replay-results.md` 第 13 节 Q 表：−0.12 ln / 8 周的缓慢下降，周报候选的命中（37 / 120）与成对空跑的背景（37 / 120）完全相同。
  - 对象与模型：日常 DLM 不动（局部水平，δ_level 可重选；它的水平与 d_t 供年龄状态项、动作触发与实验，第 5.1、6.5、8、9 节）。长期层另跑一份**专用趋势滤波器**：首块换成局部线性趋势（折扣 0.97，与睡眠 RHR 同、不重选），回归块（第 5.3 节三个协变量）、女性月经 Fourier 块与先验同日常滤波器，斜率先验 N(0, (水平 SD / 56)²)；同一行、同一协变量、同一确认层冻结信号，所以 TRAVEL 不入滤波、EXOGENOUS / TRANSIENT_IMMUNE 视为缺失、TRAINING 只更新 β、硬件更换 ×10 只加在水平那一格（第 5.7 节，斜率不吸收设备阶跃）都与日常滤波器一致；第 15 夜经验均值替换（第 5.6 节）两份各做一次；模型状态损坏兜底（第 12 节）各用各的记录。8 周累计变化 Δ̂ = 56·β̂，判定同上（90% 可信区间、max(MDC95_week, MCID)、56 天 ≥ 32 夜，与睡眠 RHR 同一样本门槛）。
  - 方向：升高为好转（迷走神经介导的 HRV 走低是恶化的方向，与第 7.1 节 ln rMSSD↓ 通道同向）。
  - MDC 与 MCID：MDC95 单次 0.23（第 6.5 节、第 15 节），MDC95_week = 0.23 / √n_week，n_week ≤ 7，所以幅度门至少 0.087（每周 5 夜 0.103、4 夜 0.115）。MCID 0.075 ln = SWC（0.5 × 个体日间 SD；Plews 2013、Buchheit 2014，第 5.5 节的带同一定义）取典型日间 SD 0.15（第 5.6 节观测噪声初值）；高于 WHOOP 对 ECG 的一致性界 ±5.9%（ln 0.057）；约等于第 5.6 节先验表 30–50 岁横断面 4 年的年龄差（每年约 −0.02 ln）；与步速 0.05 m/s（Perera「小有意义变化」）同一档含义。MDC95_week 恒高于 MCID，实际幅度门由 MDC 决定；MCID 只在周报幅度比与 PPV 收紧里单独起作用。
  - 混杂：标签剔除与硬件更换见上；不加季节或月份项（与第 7.3 节去月份项同一理由，8 周内季节漂移 ≤ 0.93 × 振幅，交给幅度门）；不加行为层那样的「急性红色后 14 天屏蔽」——回放里急性注入的 ln rMSSD 恶化 0.10 / 人年与空跑相同（感染簇短、稳健更新降权、确认层冻结期只更新 β），加屏蔽只少检出。
  - 回放（`docs/replay-results.md` 第 14 节，约 300 人年合成人群）：ln rMSSD 空跑误报 0.21 / 激活人年（恶化 0.10、好转 0.10；只有噪声 0.12），长期层合计 0.26 → 0.47（≤ 2），无意义推送 5.29 → 5.42（≤ 6）；红色、感染检出、行为层与其余三个特征的长期发现逐项不变。检出（长期层 ln rMSSD 同方向发现，窗 = 开始后 112 夜）：缓慢下降 −0.12 / 8 周 20%（95% 区间 14–28%，同窗背景 3%），延迟中位 78 夜；较快下降 −0.24 / 8 周 59%（背景 3%），70 夜；回升 +0.12 / 8 周 18%（背景 3%），62 夜；窗内反方向发现 ≤ 1%。−0.12 只比有效幅度门高 5–40%，按规格的保守口径（90% 区间、每 4 周）大多数仍接不住；更早接住要放宽趋势折扣、可信水平或节拍，每一条都抬高空跑误报，待真实数据再议（阶段 4b 计划校准清单第 45 条）。
  - 周报：候选、去重、4 周作废、收紧与优先级都走第 7.4 节的现有规则（幅度比 = |Δ̂| / 0.075）；文案说「走低 / 走高」而不说「变差 / 变好」，走低且同窗没有可指名的步数 / TST 发现时补一句常见日常因素（第 7.4 节）。
- **裁定 R-F3（2026-09-25，R-F2 的调参；`ModelEngine` 仍是 2.11.0）：长期层 ln rMSSD 的四个旋钮保留 R-F2 的值——专用滤波器趋势折扣 0.97、90% 可信区间、每 4 周、|Δ| > max(MDC95_week, MCID)。**
  - 起因：R-F2 的回放里 −0.12 ln / 8 周的缓慢下降只接住 20%（机主真实数据里正是这一类：两个月约 −13% rMSSD）；能多接住的旋钮（折扣、可信水平、节拍、幅度门）都会抬高误报，且合成人群没有月尺度的 HRV 起伏，真实误报可能更高。
  - 做法（`docs/replay-results.md` 第 15 节）：回放实验室加一个「ln rMSSD 月尺度慢波动」空跑——周节点上的平稳 AR(1)，节点 SD 0.03–0.05 ln、周自相关 0.72–0.85（e 折 3–6 周），节点间线性插值；幅度与时间尺度是**假设**（没有找到一般成年人夜间 ln rMSSD 月尺度个体内波动的发表估计；取任务书给的量级，与实验室对 RHR 已有的慢波动同一相对量级），另跑一个正弦版（振幅 0.03–0.05、周期 6–12 周）作敏感性对照。长期层专用滤波器的四个旋钮做成引擎参数（`LongTermTrendSettings`，生产值在 `EngineParameters.LongTerm.trendFilter*`；ln rMSSD 的加评日跟着长期层整体评估的相位，不另存状态），网格 = 折扣 {0.96, 0.97, 0.98, 0.985, 0.99} × 可信水平 {90%, 85%, 80%} × 节拍 {28, 14, 7} 天 × 幅度门 {max(MDC95_week, MCID)、只 MCID}，另在约束边界加密 20 个（折扣 0.975、可信水平 87.5%），共 110 个；每个折扣让引擎整段重跑，另三个旋钮在同一轨迹上离线重评（与引擎同一段代码，逐日比对 366 万天不一致 0 天）。
  - 约束：ln rMSSD 误报 ≤ 0.40 / 激活人年（生产口径空跑）且 ≤ 0.60（慢波动空跑），长期层合计 ≤ 2，无意义推送 ≤ 5.9 / 人年；红色、感染检出、缓慢 RHR 上升在构造上不变（专用滤波器不进别的层，回放逐项核对）。取约束内 −0.12 检出最高者；比 2.11.0 多不到 10 个百分点就保留 2.11.0。
  - 结果：2.11.0 在慢波动空跑上 ln rMSSD 误报 0.33 / 激活人年（正弦 0.21；标准 0.21），在约束内。约束内检出最高的是折扣 0.975 · 80% · 每 4 周 · 规格的幅度门：28%（95% 区间 20–36%）对 20%，+8 个百分点；扣掉同窗背景（6% 对 3%）只 +5，成对多检出 14 次、少检出 5 次（McNemar 精确 p ≈ 0.06）；误报 0.36 / 0.55。若误报按周报去重口径数（同方向 56 天内只算一条），折扣 0.975 · 85% · 每 4 周 · 只 MCID 可到 32%（+12，扣背景 +9，成对 15 / 0），但按条数它在慢波动空跑上是 0.70，过线；约束与 2.11.0 的 0.21 同按条数，以条数为准。折扣再高反而更差（0.98 起斜率估计被长记忆稀释，规格的幅度门下检出 10%，0.985 / 0.99 为 0–5%）；每 2 周、每周或 80% 可信区间在 0.97 上先撞慢波动这条线。根本原因：−0.12 / 8 周只有慢波动 8 周前后差 SD（0.05）的约 2.4 倍，斜率检验分不开「持续下降」与「会回来的起伏」。
  - 决定：不到 +10 个百分点的门槛，保留。真实数据的月尺度波动幅度是这个选择的前提：若实测明显小于假设（例如 4 周均值去趋势后的 SD < 0.03），第 15 节 W 表的前几行（折扣 0.975 · 80% · 每 4 周）可以再议；若更大，2.11.0 的误报也会随之升高（阶段 4b 计划校准清单第 46 条）。
- **推断方法保留现行 C0（2026-10-02，阶段 7 T17，执行口径 R-P7-H9，审计第 8 项、缺陷 13）**：
  - 候选：C0 现行（趋势滤波器的斜率后验）；C1 对 56 天「协变量调整后残差」做 OLS 斜率 + Newey–West 标准误（Bartlett，滞后 min(7, ⌊n/4⌋)）；C2 AR(1) GLS（按日历间隔的 Prais–Winsten）。目标 = 五个慢变化同方向检出的平均，约束按点估计（空跑误报、长期层合计、推送）。
  - 结果（回放第 32 节 AC 表，macOS run #42 与 Linux 预览逐数相同）：C1、C2 四条约束全不过，**保留 C0**。实测 C1 在 56 天趋势回归上标准误偏小（iid 时约为 OLS 的 0.81，AR(1) 0.5 时 90% 区间只覆盖约 0.74）。
  - 同比（满 52 周后近 56 天对去年同期，同一设备才比）只在实验室里有，**不进周报**；`LongTermFinding.method` / `kind` 缺键即现行。
- **心肺通道（2026-10-02，阶段 7 T18，执行口径 R-P7-H11，审计第 12 项；`ModelEngine` 2.18.0）**：
  - 对象：Apple 步行平均心率（低为好；窗内锻炼气温 ≥ 30 °C 的日子剔除）与一分钟心率恢复（高为好；稀疏样本门同 VO2 max），来源见第 4.2 节。局部线性趋势、宽先验（105 ± 15 / 25 ± 10 bpm），判定同上（90% 可信区间、max(MDC95_week, MCID)）。
  - MDC95 单次 6 / 10 bpm、MCID 3 / 3 bpm，观测噪声 = MDC95 / 2.77——都是裁定值、**低置信**，进校准清单，等真实数据。
  - 只进长期层：急性、年龄、动作 D、行为层不读；两键追加在特征表末尾、不进任何共享集合，其余特征的输出与发现逐位不变。
  - 周报：两通道进周日推送的候选（第 7.4 节）。预注册的 AD 表（回放第 34 节，macOS run #47 与 Linux 预览逐数相同）：两通道在两组种子上三条约束都过，周报的排除集保持为空。文案按真实方向说「走高 / 走低」：步行心率变差是走高、心率恢复变差是走低。周动作 W 的来源也加上这两条（第 8.2 节）。

### 7.3 行为层（不推送）

- 用**非重叠的日历周均值**（不用 7 日滚动窗，重叠窗口序列强自相关）。
- 斜率检验窗口 ≥4 个独立周，P(slope < 0) > 0.95，且累计变化同时 > 统计 MDC 与实际意义阈：步数 −1,000 步/日；睡眠中点 SD +30 分钟（替代原"入睡时间方差"，7 点样本方差的相对标准误约 58%，无法支撑任何后验）。
- 回归只有截距与周序斜率。星期效应由周均值本身平均掉（缺天的周保留星期构成偏差，已知近似）；**不含月份效应**：8 周窗必然跨月，月份哑变量吸收的是任何趋势（持续下降被「这个月整体比上个月低」吃掉），8 个点拟 4 个参数还把残差压小、零假设下冒出假斜率；季节漂移（8 周内最多约 0.93 × 振幅）交给实际意义阈与 MDC 门。斜率检验取最近 8 个合格周（R-13-1）。依据：`docs/replay-results.md` 4.4 与第 5 节第 2 条（零假设 3.33 → 1.57 / 人年，大幅度下降检出步数 54% → 82%、睡眠中点 SD 49% → 85%）；控制者 2026-09-24 裁定（ModelEngine 2.2.0）。采纳后（含 4.3 白天窗修正）的回放：零假设 2.09 / 人年（步数 1.53、睡眠中点 SD 0.56），大幅度下降检出步数 91%、睡眠中点 SD 86%（第 9 节）。
- 只供动作引擎与周通知；急性红色后 14 天内屏蔽。启用时间第 9 周起。

### 7.4 全局误报预算与推送通道

- 预算按**误报率**定义而非条数：整个体系"无意义通知 ≤1 次/月"的期望上限，按层分配：急性 ≤3/年、长期 ≤2/年、行为 ≤4/年（行为层不推送，只计入周报）。用冷启动数据回放 + 注入式阶跃测试验证；上线后每条通知自带"有用 / 无关"两个通知动作（`UNNotificationAction`，不需要页面），滚动估计实际 PPV，PPV < 50% 的检测器自动收紧阈值。
- 推送规则：急性红色 ≤1 条/日且豁免周预算；长期与行为事件**不单独推送**，合并为每周一条"周报"通知（固定星期日晚）。因此实际推送 = 急性随时 + 周报 1 条/周。组件永不推送。
- 点开急性或周报通知进 app 时，场景上浮一张一次性的落点卡片（通知原文 + 有用 / 无关 + 关闭，2026-10-07 阶段 6 裁定 R-P6-12）：「有用 / 无关」多一条 app 内路径；卡片不存、不成列表，下一条的「没有界面」不变。
- 变化收件箱是一张只追加的 SwiftData 事件表，**没有界面**（2026-09-18，原第 10.5 节长期页删除）：长期层与行为层的发现只以每周一条通知出现，通知正文就是那一条发现，点开落到 app 屏而不是任何列表。急性层的黄（R2 候选）只记录，红走通知；两者都**不进画面**——坡度按第 6.5 节的状态档变化，画面不出现任何预警文字或符号，第 6.5、6.6、7.1 节里"写组件第三行"的急性文案一律不写。 **Exception for the figure's age only** (Roger, 10 November 2026, the daily-age design note's question 3): an acute yellow night, or a confirmed red night in the last seven (the report's "likely" period), makes the day an old-timer's day (section 10.2). Still no warning text or symbol in the picture, no new push and no change to the slope's rule; the figure's one-line reason (phase 2, notebook layer) says "your nights point to extra strain", the wording Roger approved for the alert.
- 所有本地通知只由主 app 调度；后台拉取把事件写入变化收件箱，主 app 下次运行或后台任务内再调度。app 前台时改为 in-app 横幅。
- 每条通知四要素：变了什么、有多确定（"连续 N 晚"或"8 周累计"）、最可能的原因（协变量或常见外因）、一件事。文案不出现"疾病 / 风险 / 死亡"，不出现 ARL、后验等统计术语。
- 健康框架（2026-09-24 阶段 5 copy-en，裁定 R-P5-A7；FDA 一般健康口径）：通知不点任何病症名、不下判断、不用诊断 / 治疗 / 治愈 / 预防类动词（禁用表见第 8.6 节）。急性通知两种语言一起改：标题「身体出现了负荷信号 / Your body is showing signs of strain」（since Roger, 1 November 2026, decision 12, F12: 「这几晚显示身体负荷偏大 / Your nights point to extra strain」）；正文「睡眠静息心率连续 N 晚高于你平常的范围。/ Your sleeping resting heart rate has been above your usual range for N nights in a row.」+ (decision 12, F4) when the gate saw one, 「{呼吸率 / 皮温}也高于你平常的范围。/ Your {breathing rate / skin temperature} was also above your usual range.」+ 最可能的原因 + 「常见的日常原因 / common everyday reasons」（原「良性原因」，列表不变）+ 一件事「今天放轻松，好好休息。/ Take it easy today and rest well.」（原稿缺第四要素；急性日动作集合只剩 D / E，字幕行不写，第 8.1 节）；删去「这不是医疗判断」（免责只在首启页与方法页，第 10.6 节）。On an event's push only, last (decision 12, F13; FDA's wellness guidance allows one such line, without a condition name): 「如果你觉得不舒服，或这种情况持续，可以找医生或其他健康专业人员聊聊。/ If you feel unwell or this continues, a health professional can help.」; never on a card update. 周报：「{特征} N 周累计变差 / 变好，幅度超过了有意义的门槛。/ Your {feature} has trended worse / better over the past N weeks, by more than a meaningful amount.」（the Chinese ending is 「变化大于日常的起伏」 since decision 12, F10）+「这周的一件事：… / One thing this week: …」；夜间心率变异性改说「走低 / 走高 / trended lower / higher」（HRV 的高低本身不是好坏的判断，裁定 R-F2）；2.18.0 起步行平均心率与一分钟心率恢复同样只说走高 / 走低，方向按真实含义（步行心率变差 = 走高，心率恢复变差 = 走低；第 7.2 节）。
- 实现（2026-09-24，阶段 4 Task 12；`AppCore` 的 `AcutePushPolicy`、`WeeklyDigestPolicy`、`DetectorTightening`、`NotificationCoordinator`，全部是纯函数加一个协调器，时刻由调用方传入）：
  - **急性事件分段**：红夜（引擎逐夜 `cusumIsRed`）与上一个红夜相隔 > 7 天即新事件，否则同一事件（链式）。被抑制或被日上限挡下的红夜照样把事件连起来。事件里第一个**实际送出**的红夜是首推，也是这个事件唯一的一条推送（Roger, 1 November 2026, decision 12, F3）：之后的红夜不推，落一条 `notificationUpdated` 事件（`NotificationUpdate`，同一夜同样的内容只落一条），点开那条推送时落点卡片显示最新一夜的四要素（不带首推的健康专业人员一句；R3 改写与更新哪个在后显示哪个）。抑制的红夜也不更新卡片；更新不占每日上限、不进 `NotificationMonthCounts`。原来是以首推日 p0 为锚，W_j = (p0 + 7(j−1), p0 + 7j]，每窗至多一条升级（`acuteEscalation`），清零后持续病程约每 3–4 天再红一次，实际是每周至多一条跟进；之前落的升级记录照常解码、照样把事件连起来，诊断报告照样计数。id 按周期，同一周期（临时 → 正式、修正）永不重推。
  - **急性时段与通道**：当地 07:00–22:00 内立即，否则顺延到下一个 07:00（裁定值）；≤ 1 条/日按送达日计。立即送达且 app 在前台 → 横幅通道。
  - **抑制**（不推，但仍算进事件）：设备不一致（4.4，急性主通道是睡眠 RHR）；"急性预警交给 WHOOP"；用户标了身体不适（2.17.0，阶段 7 T15，R-P7-25）——当夜带 FEELING_UNWELL 的红夜不推，事件的第一个红夜带它则整件事件不推（用户已经知道；`AcutePushPolicy` 读引擎输出的标签，口径只有一处）；该层 readiness 关（默认三层全开，按第 13 节用户自己的回放不达标时在调试页关；第 13 节已按这一实现同步）。R3 撤销已推送的夜 → 通知历史追加一条改写，不再推送（点开时落点卡片显示改写后的一版，2026-10-08）。
  - **周报**：每周日 20:00 当地（裁定值，跨夏令时按当地钟点）一条，每次结算与进前台重算并覆盖同一 id，没有候选则取消。候选 = 上次周报之后记下的长期层（过 MDC 与 MCID）与行为层发现，发现所在周期早于送达 4 周以上的作废（按周期判龄、不按记录时刻——首次回填的全量重放此刻才记下 90 天历史里的发现，阶段 4 收口）；同一周期同一 (层, 指标) 的发现被细化过时只看最后记录的一版（2026-09-24，裁定 R-P5-C6；周动作 W 的有氧恶化同一口径）；设备不一致丢睡眠 RHR 长期发现；同 (层, 键, 方向) 56 天内送过不再送。优先级：长期恶化 > 长期好转 > 行为下降 > 周动作；同类按幅度比（长期 |Δ| / MCID，行为 |累计变化| / 实际意义阈）降序，并列按特征顺序。原因：同窗有方向相符的步数（或 TST）行为发现则指名，否则空；夜间 HRV 走低且没有可指名者时，渲染补一句常见日常因素「它常随睡眠、压力、饮酒和训练量起伏。/ It often moves with sleep, stress, alcohol and training load.」（裁定 R-F2；记录里的原因字段仍为空）。LATE 标签的频率不作原因：本条只认同窗的步数 / TST 行为发现，且 HRV 模型已按入睡偏移（β3）回归，再点名会重复计。
  - **PPV 收紧**：「有用 / 无关」反馈按层按时间折叠，窗口 = 上次收紧之后最近 10 条；≥ 6 条且有用率 < 0.5 → 收紧一级并清窗；两次收紧至少隔 56 天；最多两级；只收紧不自动放宽。每级：急性统计量 ≥ (1 + 0.25 L) × 当夜阈值；长期 |Δ| ≥ (1 + 0.5 L) × MCID；行为 P(下降) ≥ 0.95 / 0.975 / 0.99。窗口、条数、间隔与级差都是裁定值，上线后按反馈量校准。
- **周报 v2**（2026-09-25，阶段 7 Task 24，裁定 R-P7-30、R-P7-E22…E31）：推送仍是上面那一条（`WeeklyDigestPolicy` 的选题不变）；详情层另有同一周的结构化周报（`weeklyDigest` 事件，下一周第一次结算后组装、与推送同一个周序号），至多五句、按话题排：本周对前四周（HRV、睡眠 RHR、睡眠时长、步数里过门槛且幅度比最大的一项，写清多少与连着几周；都不过说「变化不够判断」）、有意义的趋势（**推送的那条一定是第二句**，另可加一条同窗、同去重的发现）、作息规律性（本周 SRI 对近 8 周中位，|差| ≥ 5 分才说高低）、实验四态与读段数、一条建议（周动作 W > clear 的行为关联 > 照这样保持）。只说走高 / 走低，HRV 的变化说百分比，数字只经占位符；没有数据的新用户只有「数据还不够」一句。周报不推送。给医生 / 教练 / 自己的导出结构（按月中位与四分位、长期趋势与 90% 区间、片段、覆盖率、方法说明与免责句、每日一行的 CSV）只在用户主动导出时生成，只经加密备份同一个 AES-GCM + PBKDF2 函数写出；医生不含身体年龄、教练不含周期信息、用户关闭身体年龄时都不含。
- **「有点不对劲」与推送**（阶段 7 T21，第 7.1 节）：likely 就是急性红事件期，推送照上面的急性规则，两者逐日一致；possible 永不推送，只把画面的显示档压到 Steady。所以详情层与通知不会矛盾：有推送的日子详情一定是 likely，possible 的日子没有推送。
- **行为关联**（2026-09-26，阶段 7 T25，裁定 R-P7-31、R-P7-E32…E34）：详情层的「关联，未证实」——近 120 天每个（行为，结局）对做 OLS（结局 ~ 行为 + 休息日指示 + z(前一白天负荷)，Newey–West 滞后 7），每态 ≥ 5 天，全部对一起做 Benjamini–Hochberg，再过实际意义门。q 取 **0.05**：预注册的 0.10 在 AA 表上掷币行为被报出 10.7% / 11.8%（要 ≤ 10%），唯一备选 0.05 为 5.8% / 6.8%、饮酒检出 62.7% / 61.5%（回放第 28 节，macOS run #41）。不推送，不进周报的推送那一条。

### 7.5 冷启动

| 周 | 急性层 | 长期层 | 行为层 |
|---|---|---|---|
| 1–4 | 静默（"校准中"） | — | — |
| 5–8 | R1/R2 判定，只写组件 | — | — |
| 9+（≥56 夜） | 确认层 CUSUM，可推送 | — | 启用（不推送） |
| 27+ | 同上 | 启用，进周报 | 同上 |

---

## 8. 动作引擎（原 D6）

### 8.1 触发（三选一）

1. 第 7 节任一检测器触发。急性触发日**强制走空动作或"别上强度"分支**，禁止步数与有氧类动作（感染期应降负荷，ESC 运动心脏病学指南）。可执行形式（2026-09-24，阶段 4b Task 14，裁定 R-A4）：急性激活日动作集合只有 {D, E}；D 只由它自己的非急性来源（SWC 下带、单夜骤降、连续高强度）给出，只有急性时为 **E 空行**——急性的"别上强度"由坡度（Recover 档）与 Recover 节奏承载，字幕行不写（第 7.4、10.6 节）。
2. 昨日行为项等效年龄偏移 ≥ +1.5 岁且连续 2 天（只用行为项，不含状态项）。口径（2026-09-24，阶段 4b Task 13，裁定 R-A1）：**表岁当量** Y = 步数当量 + 短睡当量，即第 6.6 节行为项 HR 表「换算（b = 0.09）」列之和，**不乘 r·w**；「昨日」= 周期 N−1 的 Apple 白天步数配周期 N 主睡眠的 TST（与结算的昨日行为项同一配对），≥60 岁步数节点同样平移。2026-09-25 起（阶段 7 Task 7）步数读「活动步数」（第 6.6 节：非步数锻炼的步当量、轮椅的推动次数），与微生命步数项同一个数；动作 A 的步数漂移与典型步数仍读步数本身。理由：按 Δ_behavior = Σ r·w·years 的口径，上界只有 0.5·0.5·2.2 + 0.85·0.4·1.3 = 0.99 岁（r 高端、b 低端的最宽角 1.17），1.5 永远到不了；表口径下 <60 岁睡够时约 ≤4,640 步、短睡时约 ≤5,820 步即达阈值。「连续 2 天」= 今天与上一个计数日（见禁忌）都 ≥1.5。
3. 微生命 7 日滚动均值 < 个人 60 日中位数 − 1.0 微生命（相对个人参照，避免常开）。可执行形式（阶段 4b Task 13）：7 日滚动均值 = [t−13, t] 内最近 7 个计数日的均值（≥5 个），60 日中位数 = [t−59, t] 内全部计数日（≥28 个），窗按周期序号取、缺结算的日子不让窗口往前伸；样本不足为不可评估。

派生触发的健康期触发率目标 ≤1 次/30 天，用用户自身前 60 天数据回放校准。可执行形式（2026-09-24，阶段 4b Task 15，裁定 R-A13）：**只校准一次**——首个打分日 +60 天之后的首次结算（先校准、再做当天的决定），只看 [首个打分日, +59] 这 60 天（之前、之后的数据都不影响结果）；重新冷启动（首个打分日变了）才重校，重校前用规格值。计数日 = 下文禁忌里的计数日且非急性激活日（激活期 A 本来就出不来，不属于健康期），且该触发判得出；率 = 上升沿数 × 30 / 计数日数，非计数日与急性日从序列里跳过（不进分母、不断开一段）。两个触发各自在网格上取满足率 ≤1 的**最小**值（最灵敏）：θ₂ ∈ {1.5, 2.0, 2.5, 3.0, 3.5}（3.5 = 表口径上界，即「≤4,000 步且短睡」），m₃ ∈ {1.0, 1.25, 1.5, 2.0}；全网格都超 → 取最严值并记「顶格」，留待裁定接受更高频率还是改口径；该触发可评估的计数日 <30 → 保持规格值（触发 3 的 60 日中位要 28 个样本，首 60 天里常态约 33 个可评估日）。冷启动第 42 天的开放门不用于校准（要的是这 60 天里触发会有多频繁）。不滚动重校：滚动会让绝对阈值跟着变差的行为上调，正好在最该提醒时变哑。窗内每一天触发输入齐的都算（2026-09-24 收口闸，裁定 R-A25）：首次装机的 90 天回填与没开 app 的日子没有结算，照样按引擎行计——触发 2 的输入（昨日步数、昨夜 TST）本来就在库里，触发 3 的微生命按结算同一纯函数从同一行的输入重建；否则新用户的首 60 天全是回填来的，校准在空窗上跑一次就烧掉。同一首个打分日只落一条作数的校准记录，状态丢了照记录恢复、不重算；旧口径（只数结算日）两个触发都「计数日 <30」的那一次不作数，按新口径重跑一次。

**禁忌**
- 带 EXOGENOUS / TRAVEL / TRAINING / TRANSIENT_IMMUNE 标签的日子不计入触发 2、3 的计数（计数器暂停而非清零）。一次周末聚会加一次大强度训练不应在 3 天内凑齐触发条件。可执行形式（阶段 4b Task 13）：计数日 = 有结算、不带这四个标签、且该触发的输入齐（触发 2 要 Y，触发 3 要可评估的微生命）；非计数日既不推进也不清零——触发 2 的「上一个计数日」跨过它往前找，距今 >14 天视为断链（与第 5.7 节「连续缺失 >14 天重置检测器」同一尺度），中间夹一个 <1.5 的计数日即清零；触发 3 的 7 日窗跳过它往前补。暂停日当天两个派生触发都不成立。LATE / WEEKEND / LUTEAL 不暂停。
- 急性层 R2 激活期间，动作集合限定为 {D, E}，禁用 A 与 W。激活期（裁定 R-A16）：当夜急性黄，或近 7 天（含当夜）内有未被 R3 撤销的确认层红夜。
- TRAVEL 期间：动作 B 的 X 按目的地时区的个人中位入睡时刻计算；不给动作 C（旅行期 β2 不可信）。

### 8.2 动作库（4 条日动作 + 1 条空动作 + 1 条周动作；2026-10-02 起库标签 `actions-v2`，ActionEngine 1.2.0）

| 编号 | 动作 | 候选条件 | 参数 | 采纳信号（被动） |
|---|---|---|---|---|
| A | 今天走 N 分钟 | 步数行为漂移（行为层步数发现当天起 7 天有效，裁定 R-A14）或触发 2/3 | N = clamp(round_up_5(达标缺口 / 100 步·min⁻¹), 15, 45)；达标缺口 = 目标步数 − 近 28 天非 TRAVEL 日的步数中位数（≥14 天），缺口 ≤0 取 15；打分夜 <90（第 14 节「第 90 夜」）或样本不足时 N = 25（裁定 R-A7）；目标步数取 8,000（<60 岁）/ 6,000（≥60 岁） | 当日 12:00–20:00 步数 ≥ 个人近 28 天同时段步数中位（跳过 TRAVEL 行，有数据 ≥ 14 天）+ 0.8 × N × 100（2026-10-02，阶段 7 T27，裁定 R-P7-36，ActionEngine 1.2.0；原「≥ 昨日同时段 + N × 100」拿触发日作对照，触发本身是极端值，均值回归就会判采纳，Barnett 2005）。`actions-v1` 的旧决定仍按旧判据 |
| B | 今晚 X 点前躺下 | 昨夜入睡**晚于** 60 日中位数 >60 分钟（只认晚于：早睡多是生病或补觉，给「X 前躺下」没有意义，裁定 R-A8；中位取环形中位，窗内 ≥14 夜） | X = 60 日睡眠中点中位数 − 个人中位 TST/2 + 30 分钟，粒度 30 分钟；目标是规律性，不是"残差最好的时段"。中点取环形中位、各夜按自己的当地钟点；取最近的 30 分钟格，恰在两格正中取早（裁定 R-A10）；窗内 <14 夜不出 B | WHOOP 入睡时刻早于 X + 15 分钟 |
| C | 今晚提前 M 分钟上床（2026-10-02 起；原「今晚多睡 M 分钟」） | WHOOP `sleep_needed` − 昨夜 TST ≥ 30 分钟；Apple 单持没有 `sleep_needed`，用个人近 28 夜（不含当夜）TST 中位，窗内有 TST 的夜 < 14 不评估（车道 I T35，`PersonalSleepNeed`；图表的睡眠时长带同一口径） | M = clamp(sleep_needed − TST, 30, 90)，先四舍五入到 10 分钟再截断（裁定 R-A10）；直接用 WHOOP 的个体化睡眠需求，不由 β2 反演。另给钟点 = 60 日环形中位入睡 − M（阶段 7 T27，裁定 R-P7-36） | 次夜入睡早于中位入睡 − M/2 + 15 分钟（T27，ActionEngine 1.2.0，`actions-v2`；临时结算也照判，不再等 TST；Tasali 2022：提前上床是可行的多睡办法）。`actions-v1` 的旧决定按旧模板渲染、按旧判据「睡眠时长 ≥ 昨夜 + 0.6 M」判 |
| D | 今天别上强度 | 7 日滚动 ln rMSSD 跌出 SWC 下带，或 Kiviniemi 日级触发**且当夜 d_t(ln rMSSD) ≤ −0.23**（第 6.5 节单夜 MDC95，裁定 R-A5），或前两个白天 WHOOP strain 都 ≥ 个人 P90（与 TRAINING 同一阈值，裁定 R-A6；Apple 单持读白天负荷，2.19.0 起在 strain 槽里，第 4.2 节）；急性黄色以上只把当天的动作集合限定为 {D, E}，本身不给 D（第 8.1 节，裁定 R-A4） | 硬约束（Javaloyes 2019）：连续中高强度日 ≤2，连续完全休息日 ≤2（前者读作左栏「前两个白天 strain ≥ P90」这一来源；后者即 D 最多连续 2 天，与第 8.3 节反习惯化冷却重合） | 当日 Apple 锻炼 `zoneGroupsByType[heartRate]` 中 zone 1–2 时长占比 ≥70% 且 zone 4–5 <5 分钟；无 Apple 锻炼时回退 WHOOP `zone_durations`；无任何锻炼记录视为采纳 |
| E | 这样保持（空动作） | 没有别的动作可出时的默认。好转日（裁定 R-A17）：昨天投放了 X ∈ {A, B, C, D}、X 已判采纳、今天 X 的来源全都判得出且不成立、今天非急性 → 巩固句；其余（含急性日）为空行 | 巩固型措辞，按被巩固的 X 选句，如 C 之后"昨晚睡够了，今天照旧" | — |
| W | 本周补一次户外有氧 | VO2 max 或步速长期变点向下；或 VO2 max 超 4 周无样本；2.18.0 起另加步行平均心率走高、一分钟心率恢复走低的长期发现（阶段 7 T27 / T18；只认进了周报的通道，与周报同一个排除集） | 每周日晚随周通知投放（第 7.4 节），组件不放周动作；要求户外走/跑 ≥20 分钟、含 15–20 分钟高于 Zone 4 的成分（仅 Zone 2 不足以提升 VO2 max） | 7 日内 ≥1 次符合条件的锻炼（同时产生 VO2 max 观测） |

**载体（2026-09-18，与第 10.5 节对齐）**：动作没有自己的页面，投放位置只有三处——专注会话、组件字幕行（第 10.6 节）、周通知（第 7.4 节）。专注会话是主要载体：读书专注的走动段就是"走 N 分钟"这条动作。

| 动作 | 载体 | 说明 |
|---|---|---|
| A 走 N 分钟 | 读书专注的走动段（分期投放）；无会话的日子写字幕行 | N 仍按上表算（15–45 分钟）；每个走动段 5 或 10 分钟（第 10.5 节节奏表，阶段 4 由第 9.2 节随机化），当日走动段累计 ≥ N 即投放完成（字幕行随之清空）。会话内的采纳信号：走动段内步数 ≥ 80 × 段长（分钟）；无会话的日子用上表原信号 |
| B / C 晚间动作 | 20:00 的组件 timeline 条目写字幕行 | 不变。时窗（阶段 4b，裁定 R-A11）：结算早于 12:00 时早窗 [结算, 20:00)，另有晚窗 [max(20:00, 结算), 次日 04:00)，晚窗不受 12:00 门限 |
| D 别上强度 | 坡度本身 + 会话节奏表（Care / Recover 档走动段 10 分钟、读段缩短） | 字幕行只在上表候选条件（它自己的非急性来源）成立时写；急性日不写（裁定 R-A4） |
| E 空动作 | 字幕行（巩固句）或留空 | 巩固句与 A、D 一样只有早窗，20:00 清空。中性观察句是这一位置允许的内容，第一版没有产生方（第 9.2 节，裁定 R-A3） |
| W 周动作 | 周通知（星期日晚，第 7.4 节） | 组件不放周动作 |

**删除**："每小时站起来"（HeartSteps 中抗久坐类泛化建议全程无效，且与系统 Stand Reminders 重复）；"X 取次日 HRV 残差最好的入睡时段"（循环论证）；"M 由 β2 推算"（β2 接近 0 时发散）。

**采纳的判定时点（2026-09-24，阶段 4b Task 16）**：每条已投放的决定在窗口关闭后判一次、至多一条（A 决定当地日 20:00 + 2 h、D 当地日 24:00 + 2 h、B / C 下一夜结算后、W 送出的周报 + 7 天；E 与没投放的决定不判），证据记判据实际比较的量。「读不到」不是「没有」：锻炼读不到时绝不当成无锻炼（否则 D 会被判采纳）。输入暂时取不到（HealthKit 锁屏读失败、次夜仍是临时结算而 C 要的睡眠时长还没打分）时**顺延**到下一次结算再判，名义关闭时刻 + 72 小时仍取不到才记「不可判」并记原因（裁定 R-A19）。已知缺口：WHOOP 锻炼只在当日请求预算有余量时拉取、库里没有拉取水位，「那一天的 WHOOP 锻炼还没拉到」判不出来。

### 8.3 选择规则

- 第一层：按触发源确定性映射（急性 → D 或 E；步数漂移 → A；入睡偏离 → B；睡眠不足 → C；HRV 带外 → D；VO2 max/步速变点、步行心率走高或心率恢复走低（2.18.0 起） → W）。
- 第二层（2026-09-24，阶段 4b Task 14，裁定 R-A2）：同日多条候选按固定优先级 **D > A > B > C** 取第一个没被挡的（冷启动、急性、冷却、参数取不到依次先挡）。D 在前：它是恢复不足或负荷过高时的护栏，说错方向的代价高于少一次走路提示；其余按"日间活动 > 睡眠 > 运动"；B 先于 C：两者常同日（晚睡导致欠觉），B 指向原因且是具体钟点。原文"同一触发源对应多条候选时由第 9 节的随机化决定显示与否"随第 9.2 节改为按读段随机化节奏（没有"不显示"的对照臂）而失去依托。不用人群风险比排序，人群 HR 只在方法页解释。
- 反习惯化：同一动作连续 ≤2 天，14 天内 ≤5 次，每条动作 ≥2 种等价措辞轮换。可执行形式（阶段 4b Task 14）：只数**已投放**（有非空字幕时窗）的决定——12:00 后才结算的 A 没有时窗、不算；窗按周期序号；措辞 = 近 60 天该动作最近一次投放的措辞序号 + 1（E 巩固句按被巩固的动作分别轮换），不随机。周动作 W 连续 ≤2 周、8 周内 ≤3 次，只数实际送出的周报（裁定 R-A12）。
- 可接受性门控：只在结算后至当日 12:00 写入组件第三行；晚间动作（B、C）由组件 timeline 在 20:00 再渲染一次，不推送。时窗（裁定 R-A11，按当地钟点）：结算早于 12:00 → 早窗 [结算, 20:00)；B、C 另有晚窗 [max(20:00, 结算), 次日 04:00)，不受 12:00 门限（晚间动作的时段本来就在 20:00）；A、D、E 巩固句 20:00 清空；A 当日走动段累计 ≥ N 即清空；次日 04:00 保证昨晚的"前躺下"不带进今天。
- 每天最多一条日动作（含 E）；周动作每周最多一条。可执行形式（2026-09-24，阶段 4b Task 16）：决定只在主 app 结算成功（正式、临时、修正）后、场景刷新之前做，落事件、同周期以最后一条为准。**粘性**：同一周期已有决定时，重算的显示内容（动作、参数、措辞、巩固对象；文案是它们的函数，阶段 5 copy-en 起决定不再存文案）相同不再记；不同也保持首条——修正结算与迟到的 Apple 数据不改已显示的动作，画面不来回跳；唯一例外是**安全降级**：重算时急性激活而首条是 A / B / C，追加替代决定（记下被替代的首条时刻），字幕行随之换成 D 或空行。粘性只保护上得了屏的决定（2026-09-24 收口闸，裁定 R-A26）：决定时字幕行被系统状态句占着（临时结算「等待 WHOOP 打分」、需要重新连接 WHOOP）的决定从没显示过，下一次上得了屏的结算的重算替代它（同样记下被替代的时刻），之后照常粘住。一直没被替代的（整天都是临时结算）就是从没投放过（2026-09-24 收口尾项，R-A26 修订）：不进冷却与措辞轮换的计数、不判采纳（与 E 一样没有窗口）；只看决定自己记下的标志，同一份事件表逐位同一结论。字幕在下一次结算之前就已换回（需要重连的标志在两次结算之间被解除）时它可能上过屏，这一情形按没投放算（判不清时偏向「没投放」：少数一次冷却，不给没显示过的动作记采纳）。

### 8.4 冷启动

- 0–6 周：只有 E 与急性分支。
- 6–12 周：开放 A、B、C。
- D：HRV 基线 ≥3 周（约 19 有效夜）后开放。
- W：第 12 周起由"VO2 max 超 4 周无合格样本"触发；第 27 周起可由长期层变化触发。

### 8.5 文案

收益框架、具体可完成、一次性；≤20 汉字；禁用"应该 / 必须 / 风险 / 死亡 / 疾病 / 你的年龄增加了"。示例："今天走 25 分钟""今晚 23:00 前躺下""今晚提前 40 分钟上床"（`actions-v1` 是"今晚多睡 40 分钟"）"今天轻松点""昨晚睡够了，今天照旧"。

**English counterpart（2026-09-24 阶段 5 copy-en）**：benefit framing, concrete and doable, one-off; US English, calm, second person; no exclamation marks, no emoji; sentence case, no trailing period on a caption line; no numbers except action parameters (minutes, clock times). Small-widget lines ≤ 22 characters and no wider than 12 CJK characters at the caption font; medium ≤ 36 (裁定 R-P5-A1，第 10.6 节). Forbidden (tone): "should / must / risk / death / die / mortality / disease / your age increased / your age went up"; plus the wellness and statistics lists in 第 8.6 节. Clock times are US 12-hour: "11 PM", "10:30 PM", "12 AM" (中文 "23:00"). The English line means the same as the Chinese one: same action, same parameters.

| 动作 | 中文 | English |
|---|---|---|
| A | 今天走 25 分钟 / 出门走 25 分钟 | Walk 25 min today / Take a 25-min walk |
| B | 今晚 23:00 前躺下 / 23:00 前上床 | In bed by 11 PM / Get to bed by 11 PM |
| C | 今晚提前 40 分钟上床 / 今晚早 40 分钟躺下（`actions-v2`；`actions-v1` 的旧决定照旧渲染为「今晚多睡 40 分钟 / 今晚补 40 分钟觉」） | To bed 40 min earlier / In bed 40 min sooner（v1：Sleep 40 min more / Add 40 min of sleep） |
| D | 今天轻松点 / 今天别太累 | Take it easy today / Keep it light today |
| E（C 之后） | 昨晚睡够了，今天照旧 / 睡够了，照旧就好 | Slept enough. Carry on / Slept well. Keep it up |
| E（A 之后） | 昨天走够了，今天照旧 / 走得不错，照旧就好 | Good walk. Same today / Walking well. Carry on |
| E（B 之后） | 昨晚睡得早，今天照旧 / 作息稳住了，照旧就好 | Early night. Carry on / Steady rhythm. Keep it |
| E（D 之后） | 缓过来了，今天照旧 / 歇好了，照常就行 | Recovered. Carry on / Rested well. As usual |
| W | 本周补一次户外有氧 / 这周出门快走或跑一次 | Add one outdoor cardio session / Get outside for a brisk walk or run |
| 系统状态句 | 等待 WHOOP 打分 / 等待昨晚的数据 / 今晚戴着表睡 / 需要重新连接 WHOOP | Awaiting WHOOP score / Waiting on sleep data / Wear your watch to bed / Reconnect WHOOP |

The words of A and D are those of 25 December 2026 (D-UI-25), under the same library tag; until then A was "今天走 25 分钟，够了 / 走 25 分钟就好" and "A 25-min walk will do", D "今天别上强度 / 今天轻松点动".

模板仍是占位（UI 阶段定稿），两种语言由 `ActionConstants.Copy` 的 `LocalizedCopy` 成对给出；决定只存语言中立的一行（动作 + 措辞序号 + 参数，或巩固对象），显示时按语言渲染（第 11.8 节）。

### 8.6 禁用表（2026-09-24 阶段 5 copy-en，裁定 R-P5-A7）

FDA 一般健康（general wellness）口径：产品只谈健康的生活方式与身体负荷，不出现疾病或病症名、不出现诊断 / 治疗 / 治愈 / 预防类动词。三张表，英文按整词（含词组）不分大小写匹配，中文按子串；测试逐模板、两种语言、最坏参数扫描（`VitalsCore.ForbiddenList`、`CopyRules`）。

| 表 | 范围 | English | 中文 |
|---|---|---|---|
| wellness | 全部文案，含方法页；唯一例外是免责句（必须说「非医疗器械」） | infection(s), infectious, illness(es), ill, sick, sickness, disease(s), flu, influenza, cold(s), covid, coronavirus, fever, feverish, hypertension, afib, atrial fibrillation, arrhythmia, apnea, diabetes, cancer, depression, insomnia, disorder, syndrome, symptom(s), diagnose(s/d), diagnosis, diagnostic, medical, medicine, medication, clinical, patient, treat(s/ed/ing/ment), cure(s/d), curing, prevent(s/ed/ing/ion), acute | 疾病、生病、病症、感染、流感、感冒、新冠、发烧、发热、高血压、房颤、心律失常、呼吸暂停、糖尿病、癌、抑郁、失眠、症状、诊断、医疗、医学、治疗、治愈、预防、患者 |
| tone（第 8.5 节） | 动作、巩固句、字幕系统状态句、通知、组件与会话句 | should, must, risk(s), risky, death, die(s), dying, mortality, deadly, disease, your age increased, your age went up, you aged | 应该、必须、风险、死亡、疾病、你的年龄增加了 |
| statistics（第 7.4、10.6 节） | 方法页以外的全部 | ARL, posterior, confidence sequence, microlife, microlives | ARL、后验、置信序列、微生命 |

英文里「急性」一律说 short-term（acute 是临床用语，列在 wellness 表里）；中文「急性」是产品内的层名，不禁。方法页引文献时的「全因死亡 / all-cause mortality」「风险比 / hazard ratio」属于 tone 表，方法页不查 tone 表。

---

## 9. 个人随机化实验（原 D7）

### 9.1 为什么保留随机化

第 8 节的触发条件本质是极端值筛选，触发后的"次日好转"完全可由均值回归解释（Barnett 2005）。随机化是唯一能抵消它的手段。但原设计把为 N ≈ 40–200 人设计的 MRT + bandit 搬到 N = 1，统计上不成立：Liao 2016 的信息量 ∝ T·p(1−p)，N = 1、T = 40 时只能检出约 1 SD 的效应。因此降级为**固定概率的单人序列随机化 + 任意时刻有效推断**。

### 9.2 设计

- 合格单位（2026-09-18）：**读书专注里的一个读段**（第 10.5 节），不再是日。合格条件：会话未被 3 小时兜底截断、读段完整（未在开始 10 分钟内被用户结束）、当日不带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签、急性层 R2 未激活。「当日」是读段开始时刻所在的引擎行（2026-09-24，裁定 R4-C-3）：某晚没戴 WHOOP 时那一夜之后的读段落在引擎插的占位行上，而不是拉长的前一周期上；占位行没有观测，标签与急性按无信息处理（不带标签、R2 未激活，照上面的条件判为合格；引擎事后改标到这一行的照用），远端「当夜」取占位的下一行。例外是 TRAVEL（2026-09-24，裁定 R4-C-4）：旅行不需要当夜的观测，占位行在下面任一情形按 TRAVEL 排除——(a) 旅行倒计时在这一行还没走完（与引擎标签序列器同一个倒计时，占位行同样消耗一天）；(b) 空洞之后的下一个真实周期相对空洞之前的最后一个真实周期，`timezone_offset` 的变化足以触发 TRAVEL（第 5.2 节，≥ 2 小时），即旅行发生在没戴的那几天里，不知道哪天出发，空洞里的占位行都按 TRAVEL（下一个真实周期还没落库时只判 (a)）。只在实验分析一侧判，引擎的标签表不变（占位行没有观测，引擎数值与输出不受影响）。上一读段的臂 A_{k−1} 作为协变量入模处理 carryover。上下文标签（WEEKEND、TRAINING、LATE）与今晨坡度档**不会**混淆主效应——臂的分配与它们独立（p 固定、不看任何状态）；坡度档作为协变量入模只为精度。它们作为调节变量是异质性问题，属次要分析：因子 n ≥ 150 才出、固定 n 的 95% 区间、标「探索」、永不驱动回写（2026-09-24，阶段 4 Task 9 裁定）。
- 杠杆：读书专注里**走动段的长短（5 或 10 分钟）× 间隔即读段长度（25 或 50 分钟）**，2 × 2，两个因子各自独立随机化，p = 0.5，固定，前 12 个月不做任何结局自适应；随机化在每个读段开始时进行，覆盖第 10.5 节的节奏表。(Amended 25 December 2026, Roger, D-UI-25 item 7; Experiment 1.3.0, protocol `rhythm-2x2-v2`: the reading length of a session's first stretch is no longer drawn. It is the day's own, the one the focus button names before it is pressed; in the record that stretch is outside the reading-length factor. Every walk and every later stretch are drawn as before, and the analysis is unchanged. Reason, price and simulations: `docs/plans/2026-12-25-focus-first-stretch.md`.) 四个臂都是可接受的节奏，对照是因子间的对比；没有"不显示"的对照臂。第 8 节动作里只有 A 与 D 经会话投放；B / C / W 不随机化：B / C 在字幕行照常写动作，W 走周报（2026-09-24，阶段 4b 裁定 R-A3：原文"对应字幕行位置显示中性观察句"与第 10.6 节允许"23:00 前躺下"上字幕行、第 8.2 节载体表"B / C 不变"冲突，读作旧对照臂的残留）。中性观察句（如"昨晚 HRV 与你的常态一致"，不是天气句，避免自带行为暗示）是字幕行允许的内容，第一版没有产生方。
- 估计单位：两个主效应 + 一个交互（走动段长短、间隔、二者交互），不是 6 条动作。
- 近端主结局：**下一读段结束时的自评（1–5，第 10.5 节，一次点击）**。近端次要结局：下一读段的心率成本（第 10.5 节"高多少"这一量，bpm）。两者都是段级，同日可得多次。
- 结局的收集（2026-09-25，阶段 7 Task 8，裁定 R-P7-9、R-P7-10；审计第 6 项）：只有会话结束那一次自评时，停在哪一段发生在随机化之后、且很可能依赖臂（25 对 50 分钟），只分析有评分的单元等于在碰撞因子上条件化。改为**每个走动段开始**（读段 k 的计划终点，即「起身走走」通知的时刻）按固定、与臂无关的概率 π 提示一键自评（π = 1；提示流与臂流是同一计数器式生成器上不相交的位置，设计上 MCAR；π 可降到 0.5）。入口是走动通知的五个后台自评动作、app 内走动段的自评条、Live Activity 的按钮（阶段 6 裁定 R-P6-11），都经分段自评、首击为准。**主分析集** = 合格 ∩ 被提示（抽中、且会话在走动段开始时仍在进行）∩ 应答（来源为分段自评、在走动段开始后 30 分钟内）；会话结束的自评与窗外的自评只进敏感性分析（只报方向）。后面没有走动段的末段（兜底截断）不提示；自评在设置里关掉时 π 记 0。**有效性门**：每个因子按臂数完成率（读到走动段开始 / 开始的读段）与应答率（窗内应答 / 被提示），任一差的置信序列（同一 m(n)，Bernoulli 方差按 Agresti–Caffo 调整）不含 0 且 |差| > 0.10 → 该因子停在「还在观察」（原因：完成或应答依赖臂）。分析口径标签 `analysis-v2`；口径变化时生命周期的连号清零、已定案的因子保持定案。随机化协议 `rhythm-2x2-v1` 不变。
- 远端次要结局：当夜 d_t（ln rMSSD 减去水平，不减协变量），检验白天多走是否影响夜间恢复。微生命**永不**作为结局（它是采纳行为的确定函数）。
- 曝光：读段是用户自己开始的，曝光恒为 1；不再需要组件深链的曝光代理。
- 逐段入库字段：会话 id、段序号、I_k、实际 p、两个因子的臂、A_{k−1}、自评、心率成本、hrCoverage、远端结局窗口、上下文标签、坡度档；提示决定（走动段开始时刻、π、是否抽中）、是否读到走动段开始、自评是否为窗内应答（2026-09-25，阶段 7 Task 8）。每场会话的提示决定另落一条 `segmentPrompt` 事件。
- 若用户导入了 WHOOP 导出的 journal 标签（第 11.7 节），把 Alcohol = yes 作为事后分层变量重估效应。只用有答案的单元：分析周期配不到饮酒答案的单元（没戴 WHOOP 的占位日、导入时段之外的日）不进这一项的拟合，不按「没喝」计（2026-09-24，阶段 4 收尾）；主效应与其余调节项照常用全部合格单元。
- 效应先验：走动段 10 对 5 分钟在下一段自评上的期望差 ≤ 0.5 分（五点量表一档的一半）；间隔 25 对 50 分钟同量级；对当夜 ln rMSSD 的期望增益 ≤ 0.10 ln（夜间 rMSSD 个体日间 CV 4–13%，单次行为可达的变化在同一量级）。
- 第 9.3 节与第 14 节里的"合格日"与"族"在本设计里分别读作"合格读段"与"因子"，推断方法不变。

### 9.3 推断

- 点估计：中心化回归 Y = g'α + (A − p)β + ε，处理列 [W − p_w, I − p_i, 二者之积]（p 为 0 / 1 / 缺失时该列取 0），g 含截距、首读段指示（k = 0 时走动列为 0）、A_{k−1} 的中心化值、前一日同一近端结局（前一个有结局的日的均值减此前全部结局的均值，只用严格更早的日）、今晨坡度档、**休息日指示**（替代星期几的 6 个哑变量：n = 60 时它们吃掉 10% 自由度，随机化下星期只影响精度）。曝光恒为 1，不需要曝光代理。零方差或与前列线性相关的列按固定列序丢弃并记录（2026-09-24，阶段 4 Task 9）。
- 方差：**按日聚合**的 Newey-West（滞后 7 天）：S_d = Σ_{k∈日 d} x_k e_k，Ω = Σ_d S_d S_d' + Σ_{l=1}^{7} (1 − l/8) Σ_d (S_d S_{d−l}' + S_{d−l} S_d')（d 为日历日，空日计入间隔），V = n/(n − q) · (X'X)⁻¹ Ω (X'X)⁻¹。同日单元的相关因此不虚增有效样本。不用 GEE sandwich（它是对个体数 n 的渐近）；不用 moving-block bootstrap（确定性、省算）。
- 序列监控：anytime-valid 置信序列（Robbins 正态混合边界的渐近形式，Waudby-Smith 等 2024），α = 0.05，任意时刻可看、可停。系数的半宽 = SE · m(n)，m(n) = √[(1 + 1/(nρ²))(2 ln(1/α) + ln(1 + nρ²))]，ρ² = [2 ln(1/α) + ln(2 ln(1/α) + 1)] / n*，n* = 60，n = 该因子处理列非 0 的单元数；m(60) = 3.035、m(150) = 3.080、m(365) = 3.177（固定 n 为 1.96）。
- 显示三态：上界 <0 → "看不出差别或可能反效果"；下界 >0 → "看起来有帮助"；否则 "还在观察 (n/60)"。每族 <60 合格日一律显示"还在观察"；另外回归里有单元的日历日 < 56 时也一律"还在观察"（2026-09-24 零假设模拟：只有 60 一道门槛时，约 20 个日的滞后 7 天 Newey-West 方差估计严重偏窄，误报率 7.5–11%；加 56 天后 3.3–4.3%）。次要结局（段心率、远端 d）只报方向，同两道门槛。不显示数值 CI，不在组件出现。
- **四态**（2026-09-25，阶段 7 Task 9，裁定 R-P7-11、R-P7-B7；缺陷 11：旧三态里"没有差别"只能靠有害证据到达，零效应的因子最长 365 天停在"还在观察"）：门（n ≥ 60、日 ≥ 56、第 9.2 节的有效性门不挡）→ 下界 > 0："看起来有帮助" → 上界 < 0："可能反效果" → 置信序列整个落在 (−0.5, +0.5) 分内（五点量表半档，与第 9.2 节效应先验同一尺度；Lakens 2017）："大概没差别" → 否则"还在观察"。有帮助与"落在 (0, 0.5) 内"同时成立时取有帮助。近 4 周判衰减时只挡两个方向性结论（零效应下近窗反号或不到一半本就是常态，若也挡等价，σ ≈ 1、n = 365 时可达比例从约 87% 降到约 48%）。"还在观察"带原因（日数不够、完成或应答依赖臂、在衰减）。只对近端主结局判等价；次要结局只报方向。
- 非平稳性：每 28 天做一次分窗检验（HeartSteps 效应在 28–29 天衰减到零）：首末单元跨度 ≥ 56 天且最近 28 个日历日有 ≥ 15 个单元时，在近 28 天上重拟同一模型；近窗估计与全程反号或绝对值不到全程一半即判衰减，报告"近 4 周"。
- 定案与回写（2026-09-24，阶段 4 Task 10；裁定 R4-10-1）：每周一次分析，只看近端主结局。某因子的三态为"看起来有帮助"或"看不出差别或可能反效果"、n ≥ 60、近 4 周未判衰减记一票（±1），其余记 0 票并清零（2026-09-25 起四态："大概没差别"也记 −1、不看衰减，与"可能反效果"同号累计——两者都固定少动的水平；分析口径变化时连号清零）；**连续两次同号**才定案——有帮助固定为多动的水平（走动 10 / 读段 25），看不出差别固定为少动的水平，该因子从此不再随机化（置信序列下的可选停止）。**没有新合格单元的那一周不投票**：该因子处理列非 0 的合格单元里最晚的单元起点不晚于上次计票时，那周的分析只是同一批数据再看一遍，连号计数原样保留、不清零。首个随机化单元起满 365 天仍未定案的因子回到第 10.5 节节奏表。定案的赢家成为各档的个人默认节奏；设置页的用户覆盖优先，结论不写进用户覆盖。
- 功效预期（写进方法页）：p = 0.5 时主效应 SE = 2σ/√n；置信序列下 80% 功效可检出 (m(n) + 0.84) · 2σ/√n——60 个合格读段约 1.0 SD，150 个约 0.64 SD，365 个约 0.42 SD。固定样本量时的数字是 0.7 / 0.5 / 0.3 SD；任意时刻可看、可停的代价约 1.5 倍（2026-09-24，阶段 4 Task 9）。预计一年内只能区分"明显有效 vs 无效"。等价（2026-09-25，阶段 7 Task 9，裁定 R-P7-B8）：真效应 0 时以概率 π 达到"大概没差别"需 (m(n) + Φ⁻¹((1 + π)/2)) · 2σ/√n < 0.5——σ = 1 时最早可达约 152 个单元（π → 0），π = 0.8 约 316 个；σ 取本人自评残差 SD（由主效应的 SE 反推，不可得时 1.0），所需日 = 单元 / 每日单元，不少于 56 天。

### 9.4 第二版才做的自适应

若启用 Thompson sampling：仅在某族 ≥150 合格日后；每周更新一次后验；概率裁剪 [0.2, 0.8]；奖励只用近端结局；推断改用分批 BOLS 或自适应加权；效应指数遗忘半衰期 90 天；降权规则 Pr(β<0) > 0.9 且 CI 上界 <0.2 SD → p = 0.2，永不移除；升权上限 0.8。

### 9.5 合规

个人自用不需要伦理审查。若日后分发，需加知情同意页与 App Store 5.1.3(iii) 所需的伦理说明；WHOOP 未审核 app 也只允许 10 名会员。

**分发时的口径（2026-10-07，阶段 6 裁定 R-P6-21）**：不按「人类受试者研究」处理——数据不离开手机、开发者收不到任何东西，是本人的 n = 1 自我实验工具。透明度：引导价值说明第三页一句（2026-10-23 起价值说明只有一页，这一句在那一页的底下）、方法页的实验一节、设置里的开关加脚注；不加知情同意页。若审核提出，翻转成本是引导里加一页同意。

---

## 10. 视觉与交互：山坡上的小人（原 D8，2026-09-18 重写）

**定位**：这是一眼产品，不是数据产品。深挖数据的人去 WHOOP 与健康 app，本 app 不重做趋势图、区间图与分解图（第 3 节非目标）。app 唯一不可替代的是那一个画面、它出现的方式、看到它之后的那一下反应。第 5–9 节的算法全在内部；基准年龄与微生命成为内部货币，画面上不出现"微生命"三个字，也不出现任何度量数字（精确定义见 10.6）。画面只有一个：**一个卡通小人在山坡上**。

风格约束：卡通动画风，看着舒服、有设计感、灵动、颜色对比鲜明、不看腻；深浅两色模式都要；参数化矢量人物，不是一百张手绘图。

### 10.1 画面的三要素与数据映射

画面由三个要素组成，各对应一个内部量，各有自己的更新节奏。三者互不覆盖：坡度不因为走得远而变缓，天气不因为坡陡而变阴。

| 要素 | 含义（用户读法） | 内部量 | 来源节 | 更新节奏 | 取值 |
|---|---|---|---|---|---|
| 坡度 | 身体今天的阻力：a downhill means a body in good shape that can push, flat ground an ordinary day; the steeper, the more to ease off (since 2 December 2026; until then 平地说明状态好可以冲刺，越陡越该放慢) | 今晨状态四档经报告的**显示档**（2026-09-25 起，阶段 7 T19，见下文「显示档」） | 6.5 | 每天早上结算时定一次，当日冻结（上过屏即粘住） | Four kinds of slope (Roger, 2 December 2026, D-UI-24; SceneEngine 3.14.0): Go downhill −6° (descending to the right, the way the figure walks); Steady flat 0°; Care uphill 11°; Recover very steep 18° (屏幕视角，不是物理坡度；初值，置信低). Until then: Go 平地 0°；Steady 缓坡 5°；Care 上坡 11°；Recover 陡坡 18° |
| 小人的位置 | 今天走到哪了 | 当日行为项微生命的日内累积（昨夜睡眠项 + 到此刻的步数项） | 6.6 | 手机端 5–10 分钟（最坏约 1 小时，见 10.4）；app 前台即时 | 路径参数 u ∈ [0, 1]，公式见下 |
| 淡虚线路径 | 照现在的节奏，傍晚能到哪 | 步数外推后的 u | 6.6 | 与位置同步 | û，仅当 û − u > 0.05 时画出 |
| 天气 | 接下来一到三小时的精神预报；不是真实天气，不是明天 | 两过程模型的阻力 R(t) | 10.3 | 转换时刻在结算时一次算出；运动结束后重算 | 晴 / 多云 / 雨 |
| 小人本身 | 三个轴：体型（几个月）、精神头（每天; since LP4 Step C, 10 November 2026: now, the current-energy reading）、姿态（随时）. Since 10 November 2026 (adopted) axis one is the figure's daily age: today against the person's own days | the daily-age level (`FigureAgeLevel`: child / middle / old, Insights' `DailyFigureAge`)、the current-energy reading (`SpiritReading`: an energy answer, else the body's prediction; LP4 Step C)、活动识别 | 10.2、10.4 | the age: once each morning at settlement, then fixed for the day; the spirit: at an answer, at its end and at each predicted change, on time in the widgets too; the posture: any time | 见 10.2 |

**显示档**（2026-09-25，阶段 7 T19，裁定 R-P7-3、R-P7-4、R-P7-5、R-P7-6；Insights 的 `DailyReport` 是画面与详情的唯一来源）：
- 档位 = 持续档（第 5.5、6.5 节）经两道**只朝 Steady 收**的规则：报告置信 low（基线暂定、或 haze 为部分）→ 向 Steady 收一档（Go → Steady、Care → Steady，Recover 不动）；「有点不对劲」possible → 上限 Steady（不给 Go）；likely（红事件期）→ Recover（第 7.1 节）。只动显示档，不动引擎档与动作来源。
- 置信三档：high = 7 日窗有效 HRV 夜 ≥ 5、昨夜 HRV 质量好、累计有效夜 ≥ 21；medium = 7 日窗 3–4 夜，或昨夜 HRV 质量降低（WHOOP：慢波 < 30 分或校准夜；Apple：当夜 RMSSD 样本 < 3，R-P7-I25），或结算为部分；low = 基线暂定（累计有效 HRV 夜 < 21，与「临时结算」分开命名）或 haze 为部分。带未建立或 7 日窗 < 3 夜 → 没有档（haze 全）。 Exception (Roger, 29 October 2026; Insights 1.3.0): on a scored night without TRAVEL whose band alone is unavailable, an acute yellow or confirmed red, or a likely off-signal, shows Recover (spec 6.5: the acute layer forces the lowest tier) with low confidence; the haze drops the band reason and `ReadinessSummary.bandUnavailable` keeps it. Display only: the settlement tier the engines and actions read (`AgeEngine.StatusItem`) and every push are unchanged.
- **粘性与修订**：`DailySettlement.statusTier` 写的就是显示档；同一周期正式结算后首次上屏的显示档粘住（与动作决定的粘性同一判定，第 8.3 节），之后的修正结算、迟到的 Apple 数据与引擎升版只追加修订（原档、新档、原因），不改当天已显示的；引擎升版后的历史报告按新引擎重算、全部标「引擎升版」。不变式测试逐日断言快照档位 = 报告显示档、线稿态 = haze 的映射（第 10.6 节）。

**天空**：平时空的。没有太阳位置（不表示时刻），没有海拔标签，没有云以外的任何装饰。三种天气的画法：晴 = 固定在右上角的太阳（不随时间移动）；多云 = 一朵云从右侧进入并遮住太阳的一半；雨 = 云 + 雨丝，坡面颜色略沉。

**位置公式**（全部沿用第 6.6 节的换算，不另造尺度）：

```
ML(t)  = ML_sleep(TST_昨夜) + ML_steps(steps(t))           微生命，已含 k(age, sex)、r、w
ML_min = ML_sleep(<6 h)       + ML_steps(0)                当日理论最低
ML_max = ML_sleep(6–8.5 h)    + ML_steps(≥10,000)          当日理论最高
u(t)   = (ML(t) − ML_min) / (ML_max − ML_min)              ∈ [0, 1]
```

- 起点由昨夜决定：睡够的人从 u ≈ 0.23 出发（35 岁男，k ≈ 1.07），短睡的人从 u = 0 出发；走到 6,000 步约在 u ≈ 0.63，10,000 步到顶。
- 第 6.6 节的步数当量在 0–4,000 步是常数（Paluch 最低四分位），照搬会让小人整个上午纹丝不动。**画面里** 0–4,000 步段改为从 ML_steps(0 步) 到 ML_steps(4,000 步) 的线性过渡，其中 ML_steps(0 步) 取 4,000 步当量再加一档（+2.2 → +3.0 岁当量；产品判断，只影响画面）；结算、年龄换算与实验仍用原表，一个数字都不改。
- 步数用 `HKStatisticsCollectionQuery(.cumulativeSum)` 带来源谓词按 5 分钟桶取当日累计（第 4.2 节）；白天窗按第 4.3 节从主睡眠 `end` 起算。
- 虚线投影：steps_proj = min(10,000, steps(t) + rate₁₂₀ × 剩余清醒分钟)，rate₁₂₀ = 最近 120 分钟的步数速率（初值，置信低），剩余清醒分钟 = 28 日中位入睡时刻 − 现在（下限 0）；û = u(steps_proj)。
- 起床到结算之间（recovery 未 SCORED）：睡眠项未知，按 ML_sleep(6–8.5 h) 计，坡面画成虚线（10.6 线稿态）；结算后一次性跳到正确起点，允许向后跳（绝不用旧值冒充今日值）。
- TRAVEL 日：位置照常（步数仍在），只是不计入 28 天均值（第 6.6 节）；坡度与天气按 10.6 线稿态处理。

### 10.2 小人的三个轴与参数化人物

小人不是一百张手绘图，是**一套参数化矢量人物**：五套骨架（姿态）× 一组连续参数（体型、精神头）。每个参数是一个可调的 `Double`，五套骨架共享同一组关节命名，所以体型与精神头在任何姿态下都成立。三个轴相乘，不互相覆盖：一个年轻的身板可以今天拖着腿，一个偏老的身板可以精神抖擞。

**Axis one since 10 November 2026: the figure's daily age** (adopted by Roger that day, "可以" to every recommendation of the
[design note](../plans/2026-11-10-figure-daily-age-design.md)'s section 11; it replaces the body-age tiers below in the picture, and
the text after this block is kept as the record of the earlier rule until phase 2 rewrites it):

- **What it is.** Each morning, once last night has settled, the figure is drawn at one of three ages of the person's chosen
  figure family: a child's day, a grown-up's day or an old-timer's day (names in the app: child / grown-up / old-timer, 小孩 / 大人
  / 老人). The age says how today compares with the person's **own** recent days, never their real age, their body age or other
  people. A 25-year-old and a 58-year-old both get child's and old days (rule A).
- **Score** (Insights `DailyFigureAge`, rules version 1.0.0; constants in `InsightsConstants.FigureAge`): 0.45 × last night's heart
  (the lagged robust baseline's z, section 7.1: 0.4 ln RMSSD up − 0.4 sleeping heart rate up − 0.2 breathing above usual; a
  TRAINING night's negative side halved), 0.35 × last night's sleep (0.6 × the TST innovation clipped to [−2.5, +1.5] − 0.4 × a
  later bedtime's onset innovation clipped to [0, 2.5]), 0.20 × yesterday's steps (the steps innovation clipped to [−2.5, +1.5]);
  every z clipped ±3; renormalized over the parts present; no score without a night or sleep part. On a LUTEAL night (people who
  record their cycle) the night part gains the amount by which the person's own luteal nights in the history run below their
  other nights (at least 7 of each; never negative).
- **Level.** Today's score ranked among the person's scored days without an override in the previous 56 days (at least 21):
  below the 25th percentile old, from the 75th child, the middle half grown-up. Before 21 such days a fixed cut: score ≥ +0.25
  child, ≤ −0.50 old (synthetic quartiles, rechecked on real data, field validation item 82).
- **Overrides**, in order, none of their days entering the history: an acute yellow night or a confirmed red night in the last
  seven → old (the exception to sections 7.4 and 10.6, for the figure's age only); FEELING_UNWELL or TRANSIENT_IMMUNE → old;
  TRAVEL → grown-up ("not compared today"). A morning with no score and no override has no level. **Without a level of
  today he stays who he was last** (1 January 2027, SceneEngine 3.16.0, D-UI-35): on such a morning, on a day without the watch,
  from twenty hours after waking until the next night is scored, and in the no-data sketch. Until then he was drawn as the reference
  figure, so that an older man became a child from one moment to the next. Nothing is said of an age that is not today's.
- **When.** Set once each morning at settlement and fixed for the day: nothing moves it during the day in v1 (spirit and the sky
  already follow the day; a nap lift is reconsidered after a month). Recorded once per cycle, from the cycle's first settlement with
  a level, and never changed after the fact (a correction or late data decides nothing new for that cycle, as the shown slope tier
  is pinned).
- **Body age off** (section 6.4): one switch; the figure stays at the middle age. **Women who do not record their cycle** get more
  old days in the second half of their cycle (42% against 22% in the replay lab); accepted for v1, and Methods says that recording
  the cycle in Health makes the figure fair to it.
- **The current figure** is the child level for now (Roger calls it the child; the lab's registry `young`): the resolver maps
  `child` to the first family's current body until a younger child is painted and a fourth level is added.
- **Phases.** Phase 1 (10 November 2026): the rule, its shadow record (`figureAgeShadow`, one per cycle, shown nowhere) and lr-inspect
  section 17 for a real-data check on Roger's own store. Phase 2 (built 11 November 2026, pending the Mac round; Roger asked on 10
  November for "a complete version" now that figures of other ages are painted): the level travels from the cycle's record (never
  recomputed for display) through `SettlementFacts.figureAge` to `SceneParameters.figureAge` and the stored snapshot (SceneEngine
  3.12.0), so the widgets draw it with the app asleep; Home and the widgets resolve `(family, level) → painted body`
  (`SceneFigureBody.resolved(family:level:)`: child → child, middle → middle, old → old on the catalog's scale, the family's nearest
  painted age, else the reference; with only the reference painted every level draws the reference); the family is a stored setting
  (`AppPreferences.figureFamily`, default `first`, no picker yet). The no-data sketch keeps the reference; so do a stale or pending
  picture (no record for the current cycle reaches the facts). Home's summary line leads with the day's age in words; Notes has one
  entry, "Today's age", with the record's one-line reason, opening a page with the three parts in words (better than, about or
  below your usual; no numbers), a strip of the last seven days (a small head of each day's body and a one-letter label, today
  ringed) and one method sentence; VoiceOver names the day's age. The strip's first need records, once, the last seven settled
  cycles that have none (marked `backfilled`; from then on sticky). The Beta and Internal builds add "Figure preview (beta)" in
  Settings, an age drawn instead of today's for the rest of the day, never recorded, absent from the public Release build. Not
  built yet: the child's-day moment (section 8 item 3 of the design note) and a family picker.

**轴一：体型（几个月才变）= 周更基准年龄相对实际年龄的差值 Δ（第 6.4 节）**（the rule before 10 November 2026, replaced above）

五档，**只表达差值，不表达绝对年龄**——一个 70 岁、Δ = −3 的用户与一个 30 岁、Δ = −3 的用户画出同一个身板，避免"老头"式冒犯。

| 档 | 显示整数 Δ（第 6.4 节滞后后） | 脊柱弯曲 κ | 步幅系数 σ | 背包重量 ρ | 拄杖 | 读法 |
|---|---|---|---|---|---|---|
| 年轻二级 | ≤ −4 | 0.00 | 1.15 | 0.3 | 否 | 身板直、步幅大、背包轻 |
| 年轻一级 | −3 … −2 | 0.05 | 1.05 | 0.5 | 否 | |
| 持平 | −1 … +1 | 0.15 | 1.00 | 0.7 | 否 | 参照：同龄同性别中位数（第 6.2 节） |
| 偏老一级 | +2 … +3 | 0.35 | 0.85 | 0.9 | 否 | 略弓背、步子碎 |
| 偏老二级 | ≥ +4 | 0.50 | 0.70 | 1.0 | 平滑 Δ ≥ +5（< +4.5 收起） | 拄杖（2026-09-25 阶段 7 Task 7：原为 ≥ +4 / < +3.5，与「±4 持平」的呈现类别对齐） |

- κ ∈ [0, 1] 是脊柱上三个关节的累计前倾角占 40° 的比例；σ 乘在步行与跑步骨架的步长上；ρ 决定背包的大小与肩带下垂。数值是初值（产品判断，置信低），设计稿定稿后固定为常量。
- **平滑**：参数不按档跳变，按后验均值 Δ 的连续值线性插值（档中心为节点），再做半衰期 4 周的指数平滑；一次周更最多移动一小步，几个月里才看得出体型变了。档名只用于快照测试与文档。半衰期 4 周的指数平滑平均「年龄」(1 − α)/α ≈ 5.3 周，与约 11–12 周（≈ 3 个月）的等权滑动窗同一均龄——「约 3 个月平滑」的要求（阶段 7 R-P7-33）数学上已满足，不改。
- **关闭身体年龄**（第 6.4 节）：体型锁持平、不画年龄的线稿（压过「校准中」的线稿）、年龄行空；app 首页条目与详情页不出现。
- **校准中**（第 6.4 节冷启动条件未解除）：体型锁在持平档，小人照常上色（2026-11-09 Roger 裁定，原为「以线稿态呈现」；线稿只留给今天什么数据都没有的时候，10.6）；app 读数区同时给早期估计（第 6.4 节）。

**轴二：精神头 = the person's energy now (LP4 Step C, SceneEngine 3.11.0, 10 November 2026)**

How much energy the person has right now: the head, the step height and the cadence (and the eye highlight where it is drawn).
Until 10 November 2026 it was this morning's status tier, the slope's (原文：「轴二：精神头（每天）= 今晨状态四档（第 6.5 节）……与坡度来自同一个档位」);
the slope and the spirit are now separate quantities at separate time scales (the week against the month, and the hour), so
"a steep road, and he has a second wind this afternoon" can be drawn. Rules ([LP4 design](../plans/2026-10-22-lp4-scene-axes-design.md)
section 4 and its 30 October addendum; `CurrentEnergyPolicy`, `SceneConstants.Scene.CurrentEnergy`):

- **Source.** The latest explicit answer to the energy question of "How do you feel?" (1–5) while it is valid (LP4-D1). Valid for
  3 hours from the answer, cut by the start of a recorded sleep (a nap) after it and by the 04:00 end of the scene day (LP4-D2,
  LP4-D4); an answer within 5 minutes of a newer one is a correction (LP4-D15).
- **Bands** (LP4-D5): 1 drained, 2 low, 3 steady, 4–5 high, drawn with the four existing vectors below (high = the Go row,
  steady = Steady, low = Care, drained = Recover).
- **No valid answer:** the body's prediction from the same two-process forecast as the sky (section 10.3), in the same bands
  with the sky's threshold and hysteresis, so the figure is low or drained exactly when it rains (LP4-D10 as changed on
  30 October 2026). Text surfaces say "estimated". It exists only when the sky is drawn (a sleep record this morning).
- **Neither:** unknown. The figure draws the Steady vector (never a blank figure, LP4-D6), and text says "not known yet", never
  "steady". Line-art frames (no snapshot, locked) are "not assessed" and read the same way.
- **Strain days** (plan row R3, agreed in principle by Roger on 10 November 2026): on an acute yellow or red day (the night's
  sustained tier is Recover) the spirit still follows the answer or the estimate but is drawn never above steady
  (`SceneConstants.Scene.CurrentEnergy.strainCeiling`); the slope stays steep. The Energy readout says the figure is kept steady.
- The slope's missing states (PENDING, UNSCORABLE, TRAVEL, provisional) no longer touch the spirit: the slope is dashed and
  gentle, the spirit follows energy as above. A missing spirit sets no line-art flag.
- **On time.** Each snapshot carries the reading's inputs (`SceneSnapshot.currentEnergyInputs`); the expansion adds an entry at an
  answer's end, at each predicted change and at the scene day's end (`SceneTimelineBuilder`), so the app and the widgets change
  the spirit with the app asleep. The rollback is one argument of the composition root (`SpiritPolicy.morningTier`).

| 档 | 眼睛亮度 ε | 头部仰角 | 抬脚高度（× 骨架默认） | 步频（仅 app 内动画，×） |
|---|---|---|---|---|
| Go (band high) | 1.0 | +8° | 1.0 | 1.10 |
| Steady (band steady; unknown) | 0.8 | +3° | 0.85 | 1.00 |
| Care (band low) | 0.6 | −3° | 0.6 | 0.90 |
| Recover (band drained) | 0.4 | −8° | 0.4（拖着腿） | 0.80 |

- ε 是眼睛高光的不透明度；仰角作用在颈关节。数值为初值（产品判断，置信低）。
- The rig draws the drained vector softened (Roger, 20 November 2026, decision 2 of `docs/research/2026-11-14-action-pruning.md`:
  tired, not sad): the head no lower than −4° and the foot lift no lower than 0.55 (`RigPoseSource.tiredFloor`, SceneRendering
  3.26.0), on the walk and every pose. The table's values stay SceneEngine's; only Recover is under the floor.

**轴三：姿态（随时）= 你此刻在做什么**

五套骨架：站着看路、走路、坐着读书、戴头巾跑、歇着。由 10.4 的活动识别与 10.5 的专注会话选定；映射表在 10.4。

**骨架与实现**

- **24 October 2026 (D-UI-13, `docs/specs/ui-design-decisions.md`):** the figure is the illustrator's painted one (watercolor, a face, no hat, no backpack), drawn by `WatercolorRenderer` from five pieces. This is the young figure: the body tiers will choose between painted figures by age, and the cane belongs to the older figure's painting (Roger, 24 October 2026). Until those exist every tier draws this figure, κ bends its upper body at the hip, and ρ (backpack), σ (stride) and the cane have no carrier. Axis two acts on the head (turned about the neck). Only the walking pose is painted so far. Where this subsection and D-UI-13 disagree, D-UI-13 holds.

- 每套骨架 12 个关节（头、颈、脊柱中点、髋、肩 ×2、肘 ×2、膝 ×2、踝 ×2），二维正向运动学；每套骨架一组关键帧（走路 8 帧、跑步 6 帧、翻书 4 帧、站与歇各 2 帧呼吸帧）。
- 渲染：SwiftUI `Canvas` + `Path`，描边 2.5 pt 圆头。场景参数是一个 `Sendable` 值类型 `SceneParameters`（第 11.1 节 SceneEngine 的输出），含坡角、u、û、天气、κ、σ、ρ、拄杖、ε、仰角、抬脚、骨架、关键帧相位、线稿态、不透明度、配色方案。同一 `SceneParameters` 在任何家族与任何进程画出同一张画（第 13 节确定性测试）。
- 组件里不做肢体动画：只画一帧姿态快照（关键帧相位固定为 0）。肢体动画只在 app 满屏那一屏（10.6）。
- `Reduce Motion` 开启时 app 内也只画快照。

**点一下小人**（只在组件里；app 内 2026-10-09 起取消，D-UI-10 第 4 条、A4）：出一行精确的年龄差值与区间，格式沿用第 6.4 节"比实际 −3 岁 (35–39)"，三秒收回；校准中显示"校准中"。这是**画上**唯一会出现年龄数字的地方，加 `.privacySensitive()`。app 内的年龄数字在画面之外：首页的身体年龄条目（默认斜线遮住，点「Tap to show」才显示）与「身体年龄」详情页（第 6.4 节）。组件里的点击走 `Button(intent:)`，intent 只翻转一个"显示年龄行"的标志并放两个 timeline 条目（现在显示、3 秒后收回）。

**The figure is never faded** (since 25 December 2026, SceneEngine 3.15.0, D-UI-25: a wide range drew nearly everyone without a lab value as a pale person): its opacity is always 1, and a sketch keeps its own faintness (10.6). Until then 区间宽时小人略虚，窄时实：不透明度 α = clamp(1 − 0.3 × (半宽 − 1.5) / 1.5, 0.7, 1.0)，半宽来自第 6.4 节的区间。

### 10.3 精神预报模型（天气）

**它是什么**：接下来一到三小时里，你的头脑大概率是清醒还是发沉。它是**人群模型经个人睡眠调制**的预测，不是测量（第 16 节第 19 条）。三种天气：晴（好窗口，适合开始一段专注）、多云（低谷快来了）、雨（正在低谷里，去走走）。

**模型**：Borbély 1982 的两过程模型（Process S 稳态睡眠压力、Process C 昼夜节律），时间常数按 Achermann 等 1993，加 Åkerstedt & Folkard 1997 三过程模型里的睡眠惯性项 W，再加一个本项目自己加的运动后回落项 E，2026-09-26 起（阶段 7 T26，SceneEngine 3.5.0）再加慢性睡眠债项 κ·D。全部以"阻力"为正方向（值越大越发沉），无量纲，S 归一到 [0, 1]。

```
R(t) = S(t) + C(t) + W(t) + E(t) + κ·D

S：清醒时  S(t) = 1 − (1 − S₀) · exp(−(t − t_wake) / τ_r)          τ_r = 18.2 h
   睡眠时  S(t) = S_bed · exp(−(t − t_bed) / τ_d)                    τ_d = 4.2 h
   S₀ 由昨夜睡眠欠债定：从 7 个周期前的稳态值 S = 0.09 出发，按 WHOOP sleep 记录（Apple 单持用合成的睡眠记录）的每一段
   清醒 / 睡眠（含小睡，小睡按睡眠段衰减）逐段递推到今晨起床时刻；缺记录的周期按 16 h 醒 / 8 h 睡补齐。
   稳态校验：16 h 醒 / 8 h 睡 → S₀ = 0.09、S_bed = 0.62；昨夜只睡 5 h → S₀ = 0.19；3 h → 0.31。

C：C(t) = A₂₄ · cos(2π (t − φ₂₄) / 24 h) + A₁₂ · cos(2π (t − φ₁₂) / 12 h)
   φ₂₄ = 习惯起床时刻 − 2 h（体温最低点在习惯起床前约 2 小时；习惯起床时刻 = 28 日中位主睡眠 end）
   φ₁₂ = φ₂₄ + 9.5 h（午后低谷分量的峰在 14:00–15:00）
   A₂₄ = 0.18，A₁₂ = 0.08
   单日起床早晚不动相位；TRAVEL 期间相位按标签持续天数线性过渡到新时区的习惯起床时刻（第 5.2 节）。
   实现（2026-10-08，SceneEngine 3.6.0，`CircadianTravel`；阶段 5 漏做、审计查到）：习惯起床 / 入睡改按各夜**自己的**当地钟点取中位
   （之前按此刻的日历换算，落地后两周里中位停在出发地、再一下跳过来）；落地后第一次醒来时 φ₂₄ 再加整段偏移变化（折到 ±12 h，东飞为正：
   身体钟的最低点在绝对时刻上更晚），按 TRAVEL 标签天数（东每时区 1 天、西 0.5 天、封顶 7 天）线性收到 0，进度按当天的起床时刻算；
   多段行程把上一段没走完的落后量带进下一段、天数取较大者（同 TRAVEL 倒计时）；不到 2 小时的变化（夏令时）照旧立刻换。

W：睡眠惯性  W(t) = W₀ · exp(−(t − t_wake) / τ_W)                   W₀ = 0.10（裁定，原 0.30），τ_W = 0.5 h
   Implementation note (22–23 October 2026, SceneEngine 3.8.0, LP1, `DaytimeSleep`; numbered 3.7.0 on the lane branch and
   renumbered when integrated after LP2, which took 3.7.0):
   PROPOSED, PENDING ROGER'S ADOPTION, not an owner ruling; adopt or remove before any merge. Preregistration:
   docs/plans/2026-10-22-lp1-nap-aware-preregistration.md (with its section 6 addenda).
   Completed nap records (`isNap`) count when they end after t_wake and both their end and their availability (the time the app read
   them from its store) are at or before the forecast's issue time; later imports never change an earlier issued forecast. They are
   clipped at t_wake and overlapping or touching ones are merged. S follows the same laws through them: during a nap [a_k, b_k],
   S(t) = S(a_k)·exp(−(t − a_k)/τ_d); after b_k, S(t) = 1 − (1 − S(b_k))·exp(−(t − b_k)/τ_r).
   W(t) = max(W₀·exp(−(t − t_wake)/τ_W), W₀·exp(−(t − b_last)/τ_W)), b_last = end of the latest completed nap; no new inertia starts
   during a nap. Reusing the main-wake W₀ and τ_W for naps is a declared, uncalibrated assumption (length and stage do not change it),
   so a nap can make the next 30–60 minutes heavier. C, E and D are unchanged. With no qualifying nap, R and the weather timeline are
   bitwise the 3.7.0 ones (the same forecast as 3.6.0); with one, R is unchanged up to its start and the timeline up to its
   start − 90 min (the clear window looks ahead). Forecast labels cut daytime sleep at their reference time.

E：运动后回落  E(t) = E₀ · exp(−(t − t_end) / τ_E)，t ≥ t_end      τ_E = 90 min（裁定，原 60 min）
   t_end = 最近一次运动状态（10.4）的结束时刻；无运动则 E = 0。
   E₀ 按这次运动的类别（阶段 7 T26，裁定 R-P7-32、R-P7-F3）：长（≥ 60 分钟）或高强度（zone 4–5 ≥ 10 分钟）→ 固定 +0.20；
   其余（一般锻炼、时长不可知的识别到的运动）→ E₀_general，初值 0，可校准到 [−0.2, 0.4]（一次中等运动提升精力，Loy 2013 Δ 0.47；
   负值 = 运动后更晴）。类别：当天 Apple 与 WHOOP 锻炼按第 4.2 节合成，[开始, 结束 + 30 分钟] 盖住 t_end 的那一次；
   区间先看 Apple、不可用时回退 WHOOP `zone_durations`（同动作 D）。原「一切运动后 +0.20」与文献和「下雨就去走走」相反（审计第 9 项、缺陷 15）。

D：慢性睡眠债  D = 近 14 天每个完整清醒段超出 16 h 的部分，按 7 天时间常数指数漏积（起床时刻求值，当天不变）    κ = 0.006
   最近一段清醒（昨夜入睡前那一段）不算——S₀ 已经带着它（裁定 R-P7-F2），所以只晚睡一晚 D = 0，连续两晚以上才开始记；
   小睡切开清醒段；空档 > 36 h 是缺记录、不记债；没有睡眠记录时 D = 0。临界清醒 16 h（裁定 R-P7-F1；Van Dongen 2003 估计 15.84 h，
   差 0.22 个标准误，16 h 正是 S 的稳态醒段，稳态 16 / 8 下 D = 0、算例不变）。连续 15 夜每晚 6 h → κ·D ≈ 0.064。
```

**三档阈值**（θ = 0.33，滞回 ±0.02；预报窗 3 小时；晴的最短窗 90 分钟）：

| 天气 | 判定 | 读法 |
|---|---|---|
| 雨 | R(now) ≥ θ + 0.02 进入；R(now) < θ − 0.02 才退出 | 正在低谷里，去走走 |
| 晴 | 不是雨，且 [now, now + 90 min] 上 max R < θ − 0.02 | 好窗口，适合开始一段专注 |
| 多云 | 其余（不是雨，但 3 小时内会碰到 θ，或落在滞回带里） | 低谷快来了 |

**算例**（35 岁，习惯起床 07:00，昨夜睡 8 h，无运动；阶段 3 Task 6 按公式与滞回精算）：10:00 R ≈ 0.22（晴）→ 11:25 转多云（90 分钟内 R 将过 θ − 0.02）→ 12:00 0.28（多云）→ 14:30 0.34（多云）→ 16:30 0.32（多云）→ 20:00 0.35（转雨）→ 22:00 0.50（雨）。**典型 8 h 日午后不入雨，欠觉日才入**：午后峰值 R ≈ 0.337 过 θ 但不过 θ + 0.02，雨留给欠觉的日子（与急性层「稀有才有意义」同一原则）。昨夜只睡 5 h（02:00–07:00）：14:30 R ≈ 0.41，11:20 即入雨；7 h：13:50 入雨。习惯起床 09:00：整条曲线右移 2 小时。这三条性质写进第 13 节测试。

**参数表与校准状态**

| 参数 | 初值 | 来源 | 置信 | 状态 |
|---|---|---|---|---|
| τ_r / τ_d | 18.2 h / 4.2 h | Achermann, Dijk, Brunner, Borbély 1993（脑电慢波活动拟合） | 人群高、个人低 | 固定，不由自评校准（自评识别不出时间常数） |
| 稳态起点 | S = 0.09（16 / 8 h 周期的解析解） | 由 τ 推出 | 高 | 固定 |
| A₂₄ | 0.18 | Åkerstedt & Folkard 1997：C 幅 2.5 对 S 量程约 12，比值约 0.2 | 中 | 待校准 |
| A₁₂ | 0.08 | Monk 2005 午后低谷综述：约为 24 h 分量的三分之一 | 低 | 待校准 |
| φ₂₄ | 习惯起床 − 2 h | Duffy & Wright 2005；Kräuchi 2002（体温最低点与起床的间距） | 中 | 固定 |
| φ₁₂ | φ₂₄ + 9.5 h | Monk 2005 | 低 | 待校准 |
| W₀ / τ_W | 0.10（裁定，原 0.30）/ 0.5 h | Jewett 1999（睡眠惯性 30 分钟内消退）；Åkerstedt & Folkard 1997。幅度是产品裁定：0.30 会让每天起床先雨 30 分钟；0.10 使睡满 7 h 的典型日起床时最多多云。Proposed in 3.8.0 (LP1, pending adoption, 10.3 note): also reused for post-nap inertia, an uncalibrated assumption | 低 | 固定 |
| E₀ / τ_E | 长或高强度 +0.20（固定）、一般锻炼 0（待校准，网格 [−0.2, 0.4] 步 0.05）/ 90 min（裁定，原 60 min）（阶段 7 T26 起分两类，R-P7-32） | 长或高强度运动后 1–2 小时心率与自主神经未回落（Stanley 2013）；一次中等运动提升精力（Loy 2013）。60 min 只能保证约 50 分钟不给晴，90 min 撑到 ≥ 75 分钟（长或高强度） | 低 | 一般锻炼待校准；长或高强度固定 |
| κ（慢性睡眠债） | 0.006；临界清醒 16 h、时间常数 7 天、窗 14 天（阶段 7 T26，R-P7-32、F1、F2） | Van Dongen 2003（慢性限睡的累积缺口）；McCauley 2009 | 低 | 待校准，网格 {0, 0.003, 0.006, 0.012} |
| θ / 滞回 | 0.33 / 0.02 | 由算例反推：典型 8 h 日晴→多云→雨（午后只到多云），欠觉日午后入雨 | 低 | 待校准 |
| 晴的最短窗 / 预报窗 | 90 min / 3 h | 一个读段 + 走动段的长度 | 中 | 固定 |

**校准**：标签 = 10.5 的会话自评（1–5）∪ 感觉打卡的精力（2026-09-26 起，阶段 7 T26，R-P7-32；同一当地日同一时段只留记录最晚的一条，R-P7-F5）。≥ 30 条标签后（阶段 4 是 ≥ 40 条会话自评；打卡并入后攒得更快），在 θ ∈ [0.25, 0.45]、A₁₂ ∈ [0.04, 0.16]、一般锻炼的 E₀ ∈ [−0.2, 0.4]、κ ∈ {0, 0.003, 0.006, 0.012} 四维网格上取与标签 Spearman 相关最高的组合，每 4 周重跑一次，参数每次最多移动网格一步（≤ 3⁴ = 81 个候选）；< 30 条时用初值。τ、φ₂₄、W 与长或高强度的 E₀ 不参与校准。3.4.0 之前存的个人参数里一切运动共用的 E₀ 不读（在旧模型下拟合），只有运动项回到初值（R-P7-F4）。

相关的对象是**参考时刻的天气档**（晴 0 / 多云 1 / 雨 2），目标是 ρ(自评, −天气档)——雨越多自评越低时最大；不是连续的 R：R 与 θ 无关，拿 R 算相关时 θ 识别不出来。天气档按候选参数从起床跑时刻表、取参考时刻生效的那一档（滞回照算）；Spearman 的并列取中位秩（阶段 4 Task 11，2026-09-24）。细则：标签 = 本人结束的读书会话的自评（参考时刻 = 会话结束；以后的分段自评参考时刻 = 该读段结束），带当时场景用的预报输入，没有预报输入（无主睡眠且无心率）不记；运动会话与 3 小时兜底收尾的自评不作标签。只用最近 26 周的标签。「一步」= 每个参数各取当前 ±1 格与当前的组合（三维时 ≤ 27 个、四维时 ≤ 81 个候选），比当前严格更高才移动，并列保持当前。校准结果是个人参数（存 App Group），上表的初值不变；标签不够时与初值逐位相同。

**Label outcomes (22 October 2026, research handoff LP2, SceneEngine 3.7.0; supersedes the label sources above where they differ):** every stored label declares which question it answers — `energy` (the check-in's energy question), `feeling` (the check-in's feel question), `sessionRating` (focus-session and reading-stretch self-ratings, the personal-experiment outcome), `legacyUnknown` (a pre-3.7.0 payload whose meaning could not be recovered), or `unrecognized` (an outcome value written by a newer build; never recovered or treated as energy). Calibration and the scorecard use only `energy` labels; there is no "energy, else feel" fallback, and session ratings are kept but not used as future energy. A check-in writes an energy label when energy was answered plus a feeling label; the same-slot overwrite stays per check-in (R-P7-F5, R-P7-40): the slot's latest check-in supplies its labels, so a later check-in that skipped energy leaves the slot without an energy label. This changes R-P7-32's label set (session ratings no longer calibrate or score the forecast) and is pending Roger's approval at merge. Personal parameters calibrated before 3.7.0 (from session ratings and the energy-else-feel fallback) are kept, as θ/A₁₂ were under R-P7-F4; later steps start from them and use energy answers only. This affects only installs that ran 3.6.0 calibration (prelaunch test devices and backups restored from them), at most a few grid steps; keeping them rather than resetting to the initial values is an open owner decision. Scorecards written before 3.7.0 stay in the store but are not shown and do not block an energy-only card at the same cutoff; lr-inspect lists them with their SceneEngine version and reads its latest card by the same rule. Labels stored before 3.7.0 are recovered where certain (session events → session rating; check-in events → energy or feeling by matching the retained check-in at the same instant) and otherwise stay `legacyUnknown`, never energy.

**记分卡**（阶段 7 T26，R-P7-32、R-P7-F6；用户需求「显示过去预报的命中率」）：近 26 周每条标签参考时刻的天气档对标签三分档（1–2 低 ↔ 雨、3 中 ↔ 多云、4–5 高 ↔ 晴）的命中率，与两个基线（恒报多云、照抄前一条标签的档）在同一批标签上并列，都带 Wilson 95% 区间。**样本外**：每条标签按它参考时刻当时生效的个人参数重算天气档，第一次校准之前用初值。< 20 条可评分的标签不出记分卡，只说「攒够 N 条后给预报打分」。只在详情层。

**输入缺失**：起床时刻缺失（没有主睡眠记录；Apple 单持读合成的主睡眠，车道 I T35）时用当天第一个 Apple Watch 心率样本的时刻，S₀ 取稳态值、D 取 0；连这个也没有时天空空白（10.6 线稿态）。

**时刻表**：S、C、W 在结算时就完全确定，当天的天气转换时刻一次算出，作为组件 timeline 条目（不消耗 reload）；E 在运动结束时（HealthKit `workoutType` `.immediate` 后台交付或 10.4 的运动状态结束）重算并 reload 一次。

### 10.4 活动识别（姿态）

**输入**（手机端，全部按 5 分钟桶，沿用第 4.2 节的来源谓词）：Apple Watch 心率桶均值、步数桶求和、HealthKit 进行中 / 刚结束的锻炼。**白天基线** HR_base = 过去 14 天白天窗内、步数 = 0 的桶的心率中位数（不用 HealthKit `restingHeartRate`，它会被 Apple 事后替换，第 4.2 节）；不足 14 天用 7 天；不足 7 天用睡眠 RHR + 8 bpm（WHOOP 或 Apple 合成的夜，来源无关，车道 I T35，`HeartRateBaselineResolver`）。+8 原取自阶段 4 跨源一致性带 [0, +10] 的中点偏上；那条固定带 2026-09-25 已由个人偏移取代（第 4.4 节），+8 留作产品初值（置信低）。

**判定表**（每桶算一次；进入要求连续桶数，退出有宽限）：

| 识别状态 | 步数速率 | 心率相对 HR_base | 进入 | 退出宽限 | 备注 |
|---|---|---|---|---|---|
| 静坐 | < 20 步/5 min | ≤ +10 bpm | 连续 2 桶（10 min） | — | 读书、开会、开车都算 |
| 走路 | ≥ 100 步/5 min（≥ 20 步/分） | ≤ +25 bpm | 1 桶 | 1 桶 | 高尔夫看起来像走路，也对 |
| 运动 | ≥ 650 步/5 min（≥ 130 步/分）**或** 心率 ≥ HR_base + 30 bpm 持续 ≥ 2 桶（骑车、划船无步数） | — | 2 桶 | 通用 5 min；断续活动 20 min | 断续 = HealthKit 锻炼类型为 golf / tennis / 球类，或运动 20 分钟内出现 ≥ 2 段 ≥ 3 分钟的静止 |
| 未知 | 最近 15 分钟无心率样本 | — | — | — | 手表没戴、没同步、未授权 |

- 三态互斥，优先级 运动 > 走路 > 静坐；都不满足（例如慢走 20–100 步/5 min）保持上一状态。
- 运动结束的判定（供 10.5 运动会话收尾）：心率 < HR_base + 15 bpm 且步数 < 100 步/5 min，持续满宽限时长。
- 阈值全部为初值（置信低）：HR_base + 30 取自步行与慢跑的典型心率差（Stanley 2013 的强度分档）；130 步/分取自步行与跑步的步频分界（步行上限约 120–130 步/分）。上线后用用户自身 HealthKit 锻炼记录核对一次：锻炼时段内"运动"的召回 ≥ 90%，非锻炼时段的误判 ≤ 1 次/日。

**识别状态 → 姿态**

| 识别状态 | 附加条件 | 姿态 |
|---|---|---|
| 未知，或静止 < 10 分钟 | — | 站着看路 |
| 静坐 | 默认 | 坐着读书 |
| 静坐 | 运动后回落窗内（E(t) > 0.1）**或** 今晨 Recover 档 **或** 已过 28 日中位入睡时刻 − 30 分钟 | 歇着 |
| 走路 | — | 走路 |
| 运动 | — | 戴头巾跑 |
| 专注会话进行中 | 读段 / 走动段 / 运动会话 | 坐着读书 / 走路 / 戴头巾跑（会话覆盖识别，10.5） |

**延迟的诚实说明**

| 端 | 跟上的延迟 | 依据 |
|---|---|---|
| app 打开那一屏 | 即时：打开时查询最近 15 分钟的心率与步数 | HealthKit 查询 |
| 手机后台 → 组件 | 目标 5–10 分钟；最坏约 1 小时 | Watch → iPhone 同步不是实时（第 11.5 节）；`heartRate` / `stepCount` 的后台交付最小频率是每小时（Apple `enableBackgroundDelivery` 文档）；组件 reload 需要主 app 有后台运行机会。实测见第 18 节 |
| 手表端（阶段 4） | 每秒一条心率、每分钟一条步数，经 WCSession 送达手机 ≤ 数秒 | `WCSession.sendMessage`，手机在附近且 app 可后台运行 |

手表端到位前，组件里的姿态是"几分钟到一小时前的你"，方法页明说；app 打开那一屏是即时的。

### 10.5 专注会话

专注会话是第 8 节动作的主要载体：读书专注的走动段就是动作 A"走 N 分钟"的分期投放，会话节奏由坡度（动作 D 的档位）定。两种会话：读书、运动。

**开始**

| 入口 | 手势 | 开始的会话 |
|---|---|---|
| 组件按钮（`Button(intent:)`，一个按钮） | 单击 | 当前识别为运动 → 运动会话；否则读书会话 |
| app 首页「Start focus」按钮（D-UI-10 第 1、2 条，A1） | 单击 | 与组件按钮同一选型（`FocusSessionService.start(kind: nil)`），按下即开始、不留取消窗；会话中按钮原地变「End focus」。单击画面开读书、双击开运动 2026-10-09 取消。Since 25 December 2026 (D-UI-25 item 7) it names the first stretch: "Focus 40 min", with a timer for its mark (`FocusSessionService.focusMinutes()`, handed back by the press: `start(saidMinutes:)`); "Start focus" stands while a workout is recognised, and on the widget |
| 快捷指令 / Siri / 操作按钮 | App Shortcut | "开始读书专注""开始运动专注""结束专注"三条（英文 "Start Reading Focus" "Start Exercise Focus" "End Focus"；短语 "Start reading focus in Longroad" 等，中文短语沿用「用 Longroad 开始读书专注」，第 11.8 节）；用户可在快捷指令里把它与系统专注模式串成自动化 |

选型只看活动识别（10.4）：原写的「HealthKit 有进行中锻炼」读不到——别的 app（手表的「体能训练」、WHOOP）正在进行的锻炼不对第三方开放，HealthKit 只在结束后给锻炼记录（D-UI-10 第 24 条）。所以刚在手表上开始锻炼、识别还没认出运动时按开始，开的是读书会话；运动专注要明确开时用快捷指令那一行。

开始 intent 是 `LiveActivityIntent`，在主 app 进程执行：写 `FocusSession` 行、请求 Live Activity、按节奏表一次算出整段会话的组件 timeline 条目（读段 / 走动段交替，直到 3 小时兜底）、按转换时刻预约本地通知（"起身走走"，时间敏感级别；一次会话 ≤ 8 条，远低于 64 条待发上限）、reload 组件。

**读书专注 = "岩台加走动"**

- 坐着时小人在岩台上翻书，倒计时连续走：用 `ProgressView(timerInterval:countsDown:)` 自定义样式画在岩台旁（书页翻过的比例），**不显示数字**。
- **app 内的计时是形状与词，不出数字**（D-UI-10 第 2 条，A2，2026-10-09）：会话是首页的一条记录——读段是一页横线随时间填满（正着填，不是倒计时缩短），走动段把「今天的路」上的标记挪向书，运动是一条没有终点记号的小径；进度只用三档词 Just started / Halfway through / Almost done（刚开始 / 过半 / 快结束了，`ProgressBucket`，印在屏上、旁白同词）。「· then walk 5 min」是计划不是计时、结束弹层的事实行是读数，这两处可以有数（第 23 条）。(Amended 28 November 2026, Roger, the UI text audit's L13: the three words are no longer printed on the session card; they are the timer shape's VoiceOver value, and the plan reads "Then walk 5 min" on its own line. The Live Activity is unchanged.)
- 到点起身沿路走几分钟：走动段内小人沿路径前进，位移由系统计时进度驱动（`ProgressView(timerInterval:)` 的进度映射到 u → u + Δu_walk，Δu_walk = 走动段分钟数 × 80 步/分 对应的 u 增量），不等步数同步；走完 reload，小人停在按真实步数算出的新高度（可能比计时位移略前或略后）。
- 走动段结束自动进入下一读段，循环，直到本人点一下结束（组件按钮在会话中变为"结束"；app 内首页的「Start focus」原地变「End focus」）；**超过 3 小时自动收尾**兜底。
- Live Activity：内容状态一次带上读段与走动段的两个时间区间；`staleDate` = 读段结束时刻，视图在 `isStale` 时改画走动姿态与走动段进度，不需要 app 醒来更新；锁屏与灵动岛显示同一姿态快照（D-UI-9 起画成页边里的姿势小人）。Live Activity 与灵动岛的进度条一律正计时、随时间填满，不出数字（A2）。The last segment going stale at its end is the session's timeout (Roger, 1 November 2026, decision 14): the activity then draws the end state ("Focus ended", the standing figure) without rating figures, instead of the last segment, until the app ends it. A content that went stale earlier cannot redraw then (one stale date per content); the app's reconciliation at its next launch ends it.
- 走动节奏表（由今晨坡度定，可在设置页改；阶段 4 实验期间由第 9.2 节的随机化覆盖; since 25 December 2026 not the first stretch of a session, which always has the length the focus button named: this table's, the person's own, or what a settled comparison found）：

| 坡度 | 读段 | 走动段 |
|---|---|---|
| Go (downhill since 2 December 2026; 平地 before) | 50 min | 5 min |
| Steady (flat since 2 December 2026; 缓坡 before) | 40 min | 5 min |
| Care 上坡 | 30 min | 10 min |
| Recover (very steep; 陡坡) | 25 min | 10 min |

Go 50 / 5 与 Recover 25 / 10 是本轮讨论定的两个锚点（then named 平地 and 陡坡），中间两档为线性插值（置信低）。The rhythm follows the tier, so
D-UI-24's new drawing (Go downhill, Steady flat) changes no rhythm.

**运动专注**

- 第一版：我们只起计时；用户在手表或 WHOOP 上照常开始跑，跑完从 HealthKit 读回锻炼记录（第 4.2 节的锻炼去重已能处理）。小人换戴头巾骨架，位置不连续动，会话结束 reload 到新高度。
- 收尾：按 10.4 的运动结束判定（心率回落、步数停）自动收尾，小人摘头巾变回走路；断续活动（高尔夫）宽限 20 分钟；HealthKit 锻炼 `.immediate` 后台交付到达也触发收尾；4 小时兜底。手表端（阶段 4）到位前，手机端收尾有 10.4 的延迟。
- 专注中的连续心率靠手表端（阶段 4，第 11.1 节）；阶段 3 用 Apple Watch 后台心率。

**结束时的一句话：这段花了身体多少（专注成本，不打专注分）**

心率测不出注意力，打专注分就是编精度。给的是四个量，合成一句 ≤ 20 字的话，一次性出现，不留在画面上：

| 量 | 定义 | 分档 |
|---|---|---|
| 高多少 | 会话内心率桶均值 − HR_base | ≤ +5 "跟平时一样"；+6 … +15 "略高"；> +15 "高不少" |
| 是否一路往上 | 会话内心率桶对时间的最小二乘斜率 | > +2 bpm / 10 min "一路往上"；否则不说 |
| 走动后回落快不快 | 走动段结束后心率首次回到 HR_base + 5 以内所需分钟 | ≤ 5 "落得快"；6–10 "一般"；> 10 "落得慢" |
| 坐了多久 | 读段累计分钟 | 直接说 |

示例："坐了 95 分钟，心率略高，起身后落得快"（英文 "Sat 95 min, HR a bit high, fast drop after walks"；英文上限 40 个字母与数字，全部分档组合两种语言都说全三段，裁定 R-P5-A1）。心率样本覆盖 < 60% 的桶时只说坐了多久（手表数据尚未同步是常态，第 18 节实测）。

(Amended 28 November 2026, Roger, the UI text audit's L14: the app's session-end sheet no longer shows this sentence, nor the caption "What this session cost your body. It isn't a score."; it shows the facts row, which gives the same amounts (seated minutes and stretches, heart rate against the usual, the drop after walks), then the self-rating. The sentence is still computed by `FocusCostCalculator` and still ends the Live Activity.)

(Amended 25 December 2026, D-UI-28, `docs/plans/2026-12-25-coast-and-pages.md` section 4.8; FocusSession 3.3.0: the sentence says only how long the session was, "You focused for 1h 35m" / "专注了 1 小时 35 分" or "You worked out for 45 min" / "运动了 45 分钟", and under one minute there is none. It is the same on the end sheet, which shows it again, on the Live Activity and in the Shortcuts reply; it says nothing about the heart, so the Lock Screen and the Dynamic Island no longer redact it. The four measures above are computed and stored as before; the sheet shows all but the second behind its closed row "See the numbers". 成本句 anywhere in this document means this sentence.)

**分段自评（2026-10-07，阶段 6 裁定 R-P6-11）**：除了结束时那一次，每个走动段都能评刚读完的那一段，三处入口、首击为准：app 内首页会话记录里走动段的五个评分小人（一次点击即收起）、走动提醒通知的五个动作（类别 `notification.walk`）、Live Activity 走动段的五个评分小人（`RateSegmentIntent`）。读段号只经 `SegmentRatingTarget` 解析（通知 id 原样往返、Live Activity 按读段终点 ±1 s），解析不出就丢弃；自评开关关掉时三处都不出。消除的是「只评最后一段」的选择偏倚入口，偏倚是否消失看实机第 19、20 项之后的数据。

**自评**：结束时一到五的自评，**一次点击**，默认开、可在设置关。五个评分小人——同一个人物从拖着腿到精神抖擞（Dragging / A bit tired / Okay / Good / Full of energy），结束自评、分段自评、打卡、Live Activity 四处同一套（`RatingFigureStrip`，D-UI-10 第 3 条，A3；先用样稿脚本生成的小人，画师人设出来后只换资产）——点一个；Live Activity 的收尾状态（保留 15 分钟）与 app 内的结束弹层都能点。它是第 9 节实验唯一可靠的结果指标，也是 10.3 的唯一校准标签。 (Superseded 22 October 2026, research handoff LP2, SceneEngine 3.7.0: session and reading-stretch self-ratings remain the section 9 experiment outcome and are stored as `sessionRating` forecast labels, but they no longer calibrate or score the 10.3 forecast; only check-in `energy` answers do — see the label-outcomes note in 10.3.)

**记录**：`FocusSession`（kind、start、end、endReason ∈ {user, auto, timeout}、slopeTier、rhythm、segments[]、cost 四量、selfRating?、experimentArm?、hrCoverage）。会话不进微生命、不进年龄（它们是行为的确定函数，第 9.2 节）。

### 10.6 组件与 app 屏

**无数字原则**：针对的是**度量**——年龄、微生命、步数、心率、分数、百分比，描述身体的数字一个不出现，"微生命"三个字也不出现。
（2026-09-25 阶段 7 裁定 R-P7-1：数字只在详情层的数据产品里——`DailyReport`、序列、周报、导出；场景快照与组件只取其中的类别字段
（显示档、haze、身体年龄的呈现类别），`scene.*` 与 `widget.*` 文案仍不含度量数字。）动作里的参数（走 25 分钟、23:00 前躺下）不是度量，允许出现在字幕行。例外只有两处一次性出现的度量：点小人的年龄行（10.2，3 秒收回）、会话结束的成本句（10.5）。进度一律用形状（进度条、翻页比例），不用数字。
**适用范围（D-UI-8，2026-10-09 修订）**：这条原则管的是组件与 app 屏上的**画**；app 屏**画面之外**的读数区与详情页出数字（数据只取 `DailyReport` 等详情层契约，键前缀 `home.` 与 `detail.`，数字只经占位符进来，第 11.8 节）。进度在 app 里同样只用形状，配三档词（D-UI-10 第 2 条）。旁白同一口径：画的旁白不读度量数字，读数区与详情页看得见的数照读（阶段 6 R-P6-4 的修订）。

**字幕行**：场景底部一行 ≤ 12 字（中号 ≤ 20 字；英文 ≤ 22 / 36 字符且字幕字体下不宽于 12 个汉字，裁定 R-P5-A1），多数日子为空。内容只能是第 8 节的动作、第 9.2 节的中性观察句，或系统状态句（"等待 WHOOP 打分""需要重新连接 WHOOP"）。结算的是 Apple 单持的夜（`aw-` 周期）时，等待打分那一句改说「等待昨晚的数据 / Waiting on sleep data」，不点名设备（2026-10-02 规格同步时查到的缺口，同日改；与报告 haze 句不点名设备同一口径）。Before the first settled night (25 December 2026, D-UI-25) the line is 「等待昨晚的数据 / Waiting on sleep data」 until 14:00 and 「今晚戴着表睡 / Wear your watch to bed」 from then on, unless this morning's sleep is on record; it names WHOOP only to somebody whose nights come from it. While a focus session runs (the same day), the widgets' line is the session's own, over a walk or anything else: 「专注到 10:22 / Focus until 10:22 AM」, 「走到 10:32 / Walk until 10:32 AM」, without a known end 「专注中 / Focusing」, in a workout 「在运动 / Exercising」.「需要重新连接 WHOOP」仍按 WHOOP 令牌判，Apple 单持一般不会出现。第 6、8、11、12 节里的"组件第三行"指的就是这一行。急性层的任何状态都不写字幕行（第 7.4 节）：急性激活日动作行留空，D 只由它自己的非急性来源给出（裁定 R-A4）。动作的时窗见第 8.3 节"可接受性门控"（早窗 [结算, 20:00)、B / C 晚窗到次日 04:00）。

**家族**

| 家族 | 内容 | 交互 |
|---|---|---|
| systemSmall | 整个场景（坡、小人、天空、虚线）+ 字幕行 + 一个按钮（开始 / 结束专注） | 按钮 `Button(intent:)`；点小人出年龄行；其余区域 `widgetURL` 深链到 app 屏 |
| systemMedium | 同一场景横向拉宽：路径更长、虚线投影完整、岩台可见；没有任何数据布局 | 同上 |
| accessoryRectangular（锁屏） | 坡 + 小人姿态快照 + 天气符号，单色 vibrant | 深链 |
| accessoryCircular | 小人头像（精神头可读; since LP4 Step C it shows the energy now, not the morning tier）+ 天气符号 | 深链 |
| accessoryInline | 天气 SF Symbol + 坡度词（since 2 December 2026, D-UI-24: 下坡 / 平地 / 上坡 / 很陡的坡, "Downhill / Flat / Uphill / Very steep"; until then 平地 / 缓坡 / 上坡 / 陡坡） | 深链 |
| StandBy | 沿用 systemSmall；容器背景被系统移除，天空必须画在场景内而不是当容器背景 | 同 systemSmall |
| Live Activity / 灵动岛 | 仅会话中：姿态快照 + 会话进度；收尾状态放成本句与五个评分小人（A3） | `LiveActivityIntent` |

- 组件里人物**不做肢体动画**，只变位置与换姿态快照；组件里唯一能秒级连续动的是系统计时进度（专注倒计时、走动段的位移），两者都是 `ProgressView(timerInterval:)`。自定义样式的 `ProgressView(timerInterval:)` 在组件里是否真的连续动，第 18 节实测；不动则退回系统样式。
- 着色模式（iOS 18+ accented）与锁屏单色：坡度靠形状、天气靠符号、精神头靠姿态，**不靠颜色**读出任何信息；小人用 `.widgetAccentable()` 与坡分离。
- `.privacySensitive()`：组件的年龄行与字幕行；app 首页的今天一行（字幕行）、身体年龄条目显出时的量值行与身体年龄详情页的读数与事实行。
- 权益锁定（2026-10-07，阶段 6 Task 11，R-P5-B6）：各家族画线稿 + 锁定句「Unlock in Longroad / 在 Longroad 里解锁」（主屏与锁屏矩形、圆形句前带一把锁，锁屏一行只有字），没有专注按钮、不能点小人，点哪里都进 app 落锁定叠层；组件与 Live Activity 的语言与 app 同一规则（`WidgetLocale`）。
- 原中号组件分解项到各指标的深链删除；深挖数据的入口在 app 详情页的「数据来源」一节（Open WHOOP / Open Health，只戴 Apple Watch 时没有 WHOOP 那一行），跳 WHOOP / 健康 app。表盘复杂功能：v1.1（第 17 节）。

**刷新**（替代原 10.4）

- `Timeline` 条目预先算好：结算时放入当天所有天气转换时刻（10.3）与 20:00 晚间动作条目；会话开始时放入整段会话的读 / 走交替条目；年龄行的 3 秒收回条目。这些不消耗 reload 预算。20:00 条目按当地钟面取（跨夏令时不是「零点 + 20 小时」）；它起的字幕行由快照另记的晚间行给出（2026-09-24，阶段 4b Task 16，SceneEngine 3.3.0）：B / C 换成晚间动作、A / D / E 清空；此刻有系统状态句（等待打分、需要重连）时系统状态句优先，20:00 沿用它。旧快照没有晚间行，展开与之前逐位相同。
- 显式 `reloadTimelines`：结算（1–3 次/日）、姿态或位置变化（≥ 10 分钟一次，≤ 24 次/日）、会话开始 / 结束、运动结束重算 E、a check-in with an energy answer (≤ 3 a day, LP4-D16, since LP4 Step C; over the cap the snapshot is still written and the next permitted reload carries it)。合计 ≤ 33 次/日（≤ 30 before Step C），在 WidgetKit 40–70 次/日预算内；`Button(intent:)` 触发的 reload 不计预算。The spirit's own changes (an answer's end, the predicted changes) are timeline entries and cost no reload.
- Implementation note (30 October 2026, [update latency](../research/2026-10-30-update-latency.md); the budgets above are
  unchanged): a posture or position reload is sent only when the widget would draw a different picture from the last reload's
  (a move of the figure or the dashed path counts from 0.02 of the road); reloads while the app is in the foreground, which
  WidgetKit does not count, do not spend the daily caps. While the app is open the picture is recomposed after every 5-minute
  bucket, and the last hour of buckets is re-read on every refresh so that late Watch syncs correct the posture (10.4). A sleep
  write without a new settlement (a nap, a wake before its score) and a check-in refresh the scene at once. SceneEngine 3.9.0:
  the snapshot also carries the pose's own changes while the user sits (10.4: reading after 10 minutes, resting from bedtime − 30
  minutes or while E(t) > 0.1) as timeline entries, so they cost no reload.
- 写 SwiftData 后必须 `modelContext.save()` 再 reload。
- 全组件只放一个 `widgetURL`，目标是 app 屏；不再有指向各指标的深链。

**线稿态**（数据不全或校准中，画面画成没描完的样子；小人只在今天什么数据都没有时画成线稿，2026-11-09；绝不用旧值冒充今日值）

| 情况 | 画面 | haze（详情层，阶段 7 T19） |
|---|---|---|
| recovery PENDING / UNSCORABLE / 临时结算，或 TRAVEL 期间状态项不评估（Apple 单持的 PENDING 同样，第 4.4 节） | 坡面画成虚线，坡角取 Steady，天空照常（预报只需要睡眠记录）; the spirit follows current energy as everywhere (section 10.2; until LP4 Step C it was Steady here) | 全：等待打分 / 无法评分 / 出行不评估 |
| 7 日窗有效 HRV 夜 < 3，或 SWC 带未建立 | 同上一行（没有档位）; except an acute yellow or red, or a likely off-signal: Recover (Insights 1.3.0, section 10.1) | 全：7 日窗不足 / 带未建立 (that exception: clear, the reason kept in `ReadinessSummary.bandUnavailable`) |
| 昨夜没有主睡眠记录（WHOOP 或 Apple） | 坡面虚线 + 天空空白 + 小人从起点出发（睡眠项按睡够计） | 全：没有睡眠记录 |
| 快照超过 36 h | 坡面虚线 | 全：陈旧 |
| Apple Watch 昨日佩戴不足 / HealthKit 读不到 / 无手表来源 | 画面不变：小人照常上色，位置按今天的步数走；今天还没有任何步数样本时停在起点、不画投影（2026-11-09 Roger 裁定，SceneEngine 3.10.0；原为「小人线稿，位置停在起点」） | 部分：佩戴不足 / Apple 数据读不到 |
| 基准年龄校准中（第 6.4 节） | (Since 10 November 2026 the figure's age follows the daily age, not body age: since phase 2, 11 November 2026, the figure is drawn at the day's recorded age while body age calibrates; the lock stays only on the build κ.) 体型锁持平，小人照常上色（2026-11-09 Roger 裁定：「只要有当天的数据，小人就用彩色画」，「校准中」只在身体年龄那一条上标；原为「小人线稿」）；组件里点小人显示"校准中"；app 首页条目给早期估计（第 6.4 节） | 部分：年龄校准中 |
| 还没有任何结算（新装第一天、只戴 Apple Watch 还没打过分、WHOOP 未连接；2026-09-26，车道 I T36） | 照画：位置与姿态来自 Apple 白天数据（位置用参照阶梯，第一份结算后换成本人的）；坡面虚线、体型锁、没有档位与年龄行，天空看库里有没有今晨主睡眠；有今晨主睡眠或今天的步数时小人照常上色，两样都没有时是下一行的小人线稿（2026-11-09） | — |
| 今天什么数据都没有：没有今晨主睡眠、今天没有任何步数样本、也没有打过分的结算（新装第一天还没有数据；app 里还没有快照、权益锁定或未判定时画同一张全线稿） | 小人线稿（灰色：只有描边、无填色、描完一半），停在起点（2026-11-09 Roger 裁定：灰色线稿只留给完全没有数据的时候；校准中、佩戴不足都不再画线稿） | — |
| 年龄区间半宽 > 3 岁 | Nothing (since SceneEngine 3.15.0; until then the figure was faded to 0.7, 10.2) | — |
| 活动识别未知 | 站着看路（10.4） | — |
| 急性层黄 / 红 | **画面无任何变化**（坡度按显示档自然变陡，红事件期为 Recover）；红走通知（第 7.4 节）. Exception since 10 November 2026, for the figure's age only (Roger; section 10.2): an acute yellow night or a red night in the last seven makes the day an old-timer's day; nothing else in the picture changes | — |
| The figure's daily age (adopted 10 November 2026, section 10.2) | No level (no night or sleep reading and no override): the no-data sketch, at the middle age; TRAVEL: a grown-up's day ("not compared today"); before 21 days of the person's own history: the fixed cut; body age turned off: the middle age every day. Calibration of body age no longer locks the figure | — |

线稿态由报告的 haze 映射（阶段 7 T19，裁定 R-P7-3）：haze「全」→ 坡面虚线、档位不评估；「部分」→ 坡度照常，只有年龄校准中锁体型，佩戴不足 / Apple 数据读不到只写在详情层、画面不变。小人线稿不由 haze 单独定（2026-11-09 Roger 裁定，SceneEngine 3.10.0）：只在今天什么数据都没有时画——没有睡眠记录、没打过分（haze 含没有睡眠记录或陈旧，且含等待打分、无法评分或陈旧），今天也没有任何步数样本。场景与详情读同一份 `DailyReport`，不变式测试逐日断言 `SketchFlags` = haze（加上今天有没有步数）的映射。haze 的原因句不点名设备（「昨晚的数据还没到，今天的判断先等一等」，车道 I T35）。**HRV 质量**（报告置信的一项，第 10.1 节）：WHOOP 的夜看慢波 < 30 分与校准夜；Apple 的夜看当夜 RMSSD 样本数，< 3 为降低（裁定 R-P7-I25，Insights 1.2.0；样本数读不到不降），慢波一条只对 WHOOP。

**深浅色与配色**（2026-10-09 改写：原「卡通动画风」色板表由 D-UI-1 作废，第 10.8 节）：画面的色板与深浅两版归画师（D-UI-1…3），占位渲染器的取值在 `SceneTheme`；配色不承载任何信息（信息全在形状与姿态里），换色不改语义。对比要求照旧：小人对坡 ≥ 3:1，描边对相邻填色 ≥ 4.5:1，深浅两版各自验证。
app 外框（画面之外）是 Field Notebook 的一套令牌（D-UI-9）：冷调的纸、石墨墨色（夜里是粉笔）、钢笔蓝（只标能点的、或 app 替你标的）、杏色双页边线、数据色块取自画面（晴 = 杏、多云 = 淡紫、雨 = 灰蓝）；**锈红 #9A3A2A 只用于「删除全部数据」**（A5），深色另配同色相、过 4.5:1 的 #D29389（D-UI-10 第 20 条）；深色的「Start focus」用描边（A12）。唯一来源 `tools/notebook-icons/tokens.json`（生成浅深两版 colorset 与 `AccentColor`，`NotebookColorTests` 核对：正文 ≥ 4.5:1、非文字 ≥ 3:1，「增强对比度」把最淡的一档墨抬一档）。

**app 屏**（Field Notebook，D-UI-8、D-UI-9；2026-10-10 起）：首页 = 胶带贴在页首的画 + 今天一行 + 四条读数（坡度、天气、身体年龄、今天的路）+ 页脚的「Start focus」（会话中原地变「End focus」）与「How do you feel?」；四个详情页（同一个弹层）；打卡页；设置与方法页。每条读数是一条带记录时刻的记录（标签、一句白话、量值行与微缩图、箭头），点开详情页；首跑、身体年龄校准中、只戴 Apple Watch、锁定四种状态各有画法（还没有的读数写「Not yet」，绝不拿昨天的数冒充今天）。

**Home hierarchy (23 October 2026, D-UI-12; built on `claude/ui-refresh`, pending Roger's review of the screenshots):** the picture and the "Today" sentence under it are the first read (the sentence is the largest on the page); slope and weather are one compact line each (icon, sentence, number, chevron; the label, record time, micro mark, usual range and hit rate are on their detail pages only; the confidence marks were removed from the UI on 20 November 2026); then today's road (full entry) and body age last (full entry, still veiled by default with "Tap to show"). The order is `HomeLayout`'s: slope, weather, today's road, body age.

- 画（胶带贴在首页页首，不再满屏），同一 `SceneParameters`，只是这里有肢体动画：站着看路与歇着有呼吸帧，走路 / 跑步循环，翻书四帧。**动画时钟归渲染层**（2026-10-07，阶段 6 裁定 R-P6-6）：屏幕只按 `SceneSchedule`（快照的转换时刻 ∪ 每分钟）取语义参数（`keyframePhase` 恒 0），渲染器自己驱动相位与走动段位移（占位渲染器用 `LimbClock`）；换渲染器只改 `SceneRendererRegistry`，屏幕不改。最终画面由画师手绘、代码只定交互（UI 设计决定 D-UI-2、D-UI-3，分支 `claude/ui-design-discussion`）。
- **叠层行**（裁定 R-P6-22，纯函数 `SceneChrome.resolve`；Field Notebook 起就是首页的「今天一行」）：权益未判定（不提示、按访问缓存预判画面）> 锁定（线稿 + 锁定卡，独占）> 临时提示 > 需要本人处理（重连 / 连接 WHOOP 只在夜间来源是 WHOOP 时，去健康 app 填生日性别）> 试用最后 24 小时一句 > 首跑（回填中：一句定性话 + 一条随回填进度填满的细横线，不出数字，A11；等明早第一张；不点名设备）> 字幕行 > 空。原「待开始读书」一档随 1.5 秒取消窗删了（D-UI-10 第 2 条）。锁定时首页只画线稿：整幅画是一个按钮开付费墙（「What's included in Longroad」），下面一张锁定卡，卡上「解锁」也先开付费墙（R-P6-8 单一购买路径，A6），没有读数与 Start focus；进行中的会话照样显示会话记录、能结束、自评（R-P6-9）。
- **落点卡片**（裁定 R-P6-12）：点开急性或周报通知进 app 时首页上放一张索引卡（日子只写通知 id 推得出的部分，D-UI-10 第 15 条）：通知原文 + 有用 / 无关（记反馈后收起）+ 关闭；不存、不成列表；锁定时不显示。R3 改写过的急性通知显示改写后的一版（2026-10-08）。Since Roger, 1 November 2026, decision 12: an acute card whose event had later red nights shows the latest of them (F3), and an acute card carries Home's 「感觉怎样？ / How do you feel?」 link to the check-in under its buttons (F14).
- **我的感觉**（2026-10-08；Field Notebook 起入口是首页页脚的「How do you feel? / 感觉怎样？」）：打开一页（整页的详情页弹层）：感觉怎样（五张脸，与会话自评同一套记号，A3；since 25 December 2026 with words of its own, "Bad" to "Great", D-UI-25）、精力（五个印刷小方框，可选，each with its word, "Very low" to "Very high"）、记下即收起（裁定 R-P7-40：`FeelCheckInService`，入口记 `app`）；「身体不适」从今天起标 / 好些了（结束在今天）/ 删掉（标错了）（裁定 R-P7-25：`UserStateTagService`；改了经代际闸让引擎从检查点续跑，当天已显示的判定不改，R-P7-3）。锁定时不显示。组件、通知、Live Activity 的打卡入口随 UI 定稿。打卡累计 ≥ 60 条后每 4 周落一份一致率（`FeelAgreementJob`，`feelAgreement` 事件；只记录、不改阈值，R-P7-40），详情层与 lr-inspect（第 12 节，带校准清单第 57 条的门：同一方向分歧 > 40% 且 Wilson 下界 > 30% 时点名方向，交 owner 裁）读。
- 手势：无（2026-10-09 取消，D-UI-10 第 1、4 条，A1、A4）。开始与结束专注只经「Start focus / End focus」按钮（结束后弹成本句与自评）；身体年龄经首页条目的「Tap to show」；读数点开详情页。
- 打开即触发第 11.4 节的触发 2（前台）与活动识别的即时查询（10.4）。
- 深挖出口（2026-10-09 起在详情页的「数据来源」一节，原首页底部两个小入口）："Open WHOOP / 去 WHOOP 看"（universal link `https://app.whoop.com`，未装则落网页）、"Open Health / 去健康看"（`x-apple-health://`）。只戴 Apple Watch 时没有 WHOOP 那一行（阶段 6 裁定 R-P6-36）；来自 WHOOP 的读数在详情页标一行「Data by WHOOP」（WHOOP 品牌规范，D-UI-10 第 9 条，A7）。

**设置页**（静态）：隐藏年龄行（2026-10-09 起 = 首页不显示身体年龄条目）；急性预警交给 WHOOP（第 7.1 节）；自评开关；走动节奏表；导入 WHOOP 数据导出（第 11.7 节）；加密 JSON 导出（唯一备份路径，第 11.1 节）；WHOOP 凭据（第 11.3 节）；跨源不一致与 WHOOP 步数写入的提示也在这里。

**设置页（2026-10-07，阶段 6 第 3.4 节与附录 C 落地）**：从场景左上进入，`NavigationStack` 分页，锁定时整页照常可用（R-P6-9）。外观按 D-UI-9（2026-10-10 起）：笔记本的索引页——页边图标加横线行、印出来的开关与步进器，不用系统灰色分组列表；仍是弹层（D-UI-10 第 13 条）。
购买（试用中 / 已解锁 / 锁定 → 解锁、恢复购买）；连接——**夜间数据来源**（WHOOP / Apple Watch 二选一，换之前确认：换来源 = 换设备，从下一夜起按新来源、基线重建、之前的数据保留不混，R-P6-35 / R-P7-I10）、跨源不一致提示（只在 shifted 时，R-P6-14）、WHOOP ▸（状态、连接、断开两种：保留历史 / 同时删除 WHOOP 数据）、Apple 健康（请求状态、WHOOP 步数写入提示）；
档案 ▸（性别与出生年份只读、规律训练、地区 = 寿命表与公共假日、VO2 max 校准、睡眠 RHR 参照点、WHOOP 换设备日期，R-P6-15 / R-P6-16）；画面与专注（身体年龄开关 R-P7-33、首页不显示身体年龄（`hidesAgeLine`）、专注结束时自评、走动节奏表 ▸、个人实验开关加脚注）；
通知（系统权限、负荷提醒开关 = `!defersAcuteAlertsToWhoop`、Alert layers (advanced) ▸ 三层 readiness，R-P6-10）；数据 ▸（加密导出、导入备份、导入 WHOOP journal、运行报告先预览后分享、删除全部数据）；关于（方法与免责 ▸、语言、app 内隐私政策页、版本号）。

**Settings in the public build (2026-10-23, [public release scope](../plans/2026-10-22-public-release-apple-watch-only.md))**: the App Store build (Release) has no WHOOP. Connections is Apple Health alone, with a footnote that the nights come from Apple Watch (`settings.connections.footer.public`): no night-source switch, no cross-source row, no WHOOP page. You has no WHOOP device changes. Apple Health has no WHOOP step-writes note. Data has no WHOOP Journal import; its subtitle and the diagnostics line name no WHOOP (`settings.data.row.detail.public`, `settings.data.diagnostics.detail.public`), and the diagnostics report has no WHOOP section. The delete-all lists drop their WHOOP lines (three entries each). The alert-layers footnote has no WHOOP sentence (the night source is Apple Watch). The methods page uses `MethodsContent.publicSections` (the WHOOP paragraphs rewritten for Apple Watch nights or dropped). The paywall's "What's included" was already source-neutral. The Internal build keeps everything above.

**Settings in the purchase-free builds (2026-10-27, [public release scope](../plans/2026-10-22-public-release-apple-watch-only.md) §9)**: the Beta build (Release + `LONGROAD_FREE`, for TestFlight) and the Internal build have no "Longroad Unlock" section (no purchase status, paywall link or Restore purchases; `SettingsSection.sections(for:purchasesAvailable:)`). The data page has no note about unlocking, and the delete-all sheet's "Not affected" list has no App Store purchase line. The App Store build (Release) keeps all of it.

**方法页与免责**（静态，原 10.5 保留下来的部分）：每个系数的文献、b、收缩 s(age)、保留比 r 与指标重叠说明、参照人群、RLE、Spiegelhalter 六条限制的通俗版、急性层的良性原因清单、R3 撤销的代价、饮酒未记录、精神预报是人群模型经个人睡眠调制、活动识别在手机端有分钟级延迟、"换机需手动导入"、实验的功效预期（第 9.3 节）与四态显示（2026-09-25 起，第 9.3 节）。免责：仅供健康参考，非医疗器械，医疗决定请咨询医生（首启页与方法页底部各一次）。ARL、后验概率、置信序列等统计术语只在这一页出现。页头一句题记（2026-09-25，裁定 R-P6-33；产品名的来处）：「路漫漫其修远兮，吾将上下而求索」（屈原《离骚》），英文意译 "The road ahead is long and winding; I will keep searching, high and low."，不带数字（`MethodsContent.epigraph`）。

### 10.8 美术方向（2026-09-18 定调，样张见设计记录）

- **调子**：日本插画海报的克制加一点手绘。薄而稳的铅笔感线稿，粗细略有变化，不描边到底；平涂带水彩湿边，无硬渐变、无立体高光；天空是一整片从杏色到淡紫的光，是画面最亮处；远山三到四层，越远越淡越蓝，雾把它们接起来。
- **色板**（浅色）：纸 #F7F4EE、杏 #F2D6BE、淡紫 #C9CFE6、雾 #DDE3EC、灰蓝 #6F7FA6、沙 #D9B98A、赭 #B98A4E、珊瑚 #E8735C、墨线 #3F4756。对比靠明度拉开；珊瑚红全画面只出现一处，永远在人身上或人手里（头巾、书）。深色版重画天空（深灰蓝到暗金），不是调暗。
- **人物**：不是动漫角色。往日本旅行海报与杂志插画的方向：比例接近真人但概括成几笔，不画脸，靠剪影与体态说话；成人气质，无大头、无发型细节。全 app 只有一个人物。
- **动势**：每一帧都是动态瞬间，不画静止的站与坐——走路是一只脚刚离地，跑步是身体前倾、头巾拉成一条线，读书是风掀起书页。坡本身是画面的主对角线（左下到右上; on a Go day, since 2 December 2026, a downhill from the upper left to the lower right, D-UI-24），人在线上。天空有方向：云拉成流线、雾往一边飘、草往一边倒。不加画框、不加纸边。
- **资产形式**：这种风格不能用几何图形拼出来。资产是分层手绘：天空与远山（4 坡度 × 3 天气 × 浅深）、近景路与岩台（4 坡度）、人物身体（5 姿态 × 5 体型）、神态覆盖层（4）、线稿态（25）。体型的"几个月慢慢变"靠相邻两档交叉淡入。 (Since 10 November 2026, adopted: the figure's bodies are figure families × ages × postures, each age the illustrator's painting (D-UI-2, D-UI-13); the daily age picks the age each morning, so there is no slow cross-fade between body tiers.)人物沿路径的位置与姿态切换由引擎算出，是数据驱动的动态；肢体动画与风、云的环境动画只在 app 满屏那一屏。
- **24 October 2026 (D-UI-13):** the style reference is the illustrator's painting (watercolor fill, a thin broken dark contour), not Old Man's Journey; her figure as painted (with a face, no hat, no backpack); the sun, sky, hill, cloud and rain in the same manner, generated procedurally (`tools/watercolor-art/`) until she paints them. The colour tokens of `SceneTheme` stay the palette of the washes. This bullet supersedes the reference, the figure and the asset form in the bullets of this section.
- **9 November 2026 (D-UI-17):** the picture's light follows the local time of day in both appearances, not the appearance: the light palette's painting by day, the "dark version" above as the night's painting (with a moon in the sun's place), a dusk and a dawn between them on fixed civil hours; the appearance colours only the page and the cards. A full sketch and the monochrome pictures keep the appearance's paper and ink. So the asset form's "× light and dark" reads "× day and night".
- **2026-10-07 更新（UI 设计决定 D-UI-1…3，记录在分支 `claude/ui-design-discussion` 的 `docs/specs/ui-design-decisions.md`）**：参照作品 Old Man's Journey（只借风格、不复制资产）；最终画面由画师手绘（同学主笔），代码只定交互与动效节奏；资产压缩为一套分层背景 + 约 14 块人物切件，坡度、天气、体型、精神头由程序转动与裁切表达。本节「资产形式」的张数估计与 10.6 的卡通色板以那份记录为准。
- **样张**：三张定调样张（冲刺日平路、放慢日陡坡、岩台读书）存于设计记录；Roger 的修正意见为"人物过于动漫、画面偏静"，本节的人物与动势两条即为修正后的方向。

### 10.7 首次启动

**Public build (2026-10-23, [public release scope](../plans/2026-10-22-public-release-apple-watch-only.md))**: the App Store build (Release) has one night-data path. The night-data page shows only the Apple Watch explanation (wear the watch to bed, Sleep Focus, nights without it count as missing) and Continue, which writes `nightSource = .appleWatch`: no credentials form, no Connect or Sign in with WHOOP, no "Use WHOOP instead" and no footnote about switching. The duplicate-steps page (WHOOP writing steps) never appears. The night source is Apple Watch everywhere (`NightSourceResolution`). The Internal build keeps the eight steps below.

**Purchase-free builds (2026-10-27, [public release scope](../plans/2026-10-22-public-release-apple-watch-only.md) §9)**: the Beta and Internal builds have no trial page (`OnboardingModel.purchasesAvailable`): notifications go on to the first weeks, and the app is unlocked from the start. The App Store build keeps the trial page.

**2026-10-07 起（阶段 6 裁定 R-P6-20、R-P6-7、R-P6-34）八步**：价值说明（三页示例场景，角标「Example」）→ 夜间数据从哪来（Connect WHOOP，按连接方式两种画法；或 Use Apple Watch instead：说明要戴表睡觉、建议开睡眠专注，写 `nightSource = .appleWatch`）→ 健康授权 → 档案（性别与出生年份读自健康，地区）→ WHOOP 步数写入提示（只在检测到时）→ 通知 → 试用（付费墙的引导版：试用时长、到期停什么、之后一次性价格、不需要付款信息不自动扣费；已放行跳过）→ 收尾（冷启动时间线 + 免责）。「Not now」之后都能在设置里补做；没开始试用的人进场景看到锁定叠层。**Field Notebook（2026-10-10，D-UI-9、D-UI-10 第 17 条）**：每一步是笔记本的一页，页眉只写「Page N」与走过的刻痕、不带总数（A8：重复步数那一步是条件页）；价值说明三页：坡度 = 今天的阻力（resistance，A9）、天空 = 接下来几个小时、第三页「Start focus, then take a walk」（A1）；「Sign in with WHOOP」用墨色按钮、不放 WHOOP 标志（A7），已连上写「Connected」、不带时刻；试用一步的按钮在条款下面的正文里（第 12 条）；收尾页说身体年龄先给早期估计、数据攒够后慢慢定下来，不再说「点小人看年龄行」（A4、A10）。**2026-11-21（UI plan U-2、U-10，Roger「按建议」「按你建议」；待 Mac round）**：价值说明一页两排（坡度、天空），专注那一排与实验小字移到专注第一次用时的会话条目里；收尾页按手表里已有的夜记录分两种形式（没有记录：照旧；有记录：第一张画今天就到、坡度何时按本人常态画，[车道记录](../reviews/2026-11-21-ui-plan-first-day.md)），历史在引导中不经引擎先读、「Get started」时整段重放一次。下面一段是阶段 3 的原文。

**Five to seven pages (23 October 2026, D-UI-12; built on `claude/ui-refresh`, pending Roger's review):** the picture (one page: one example picture and three rows, slope, sky, Start focus then a walk; the three pages' bodies are gone) → night data (unchanged) → Apple Health with "About you" under the request (sex and birth year say "Not read yet" until access was requested; the region can be chosen there) → duplicate steps (only when detected) → notifications → trial (only until entitled) → the first weeks. Six pages in the usual public flow. `OnboardingStep.profile` keeps its raw value but is no longer a step of the flow (`OnboardingFlow.page(of:)`).

顺序固定，五步：WHOOP 授权（`ASWebAuthenticationSession`，第 11.3 节）→ HealthKit 授权（列出的读取类型，请求完整历史，第 11.5 节）→ 设置生日、性别、所在地（寿命表）、可选实验室 VO2 max 校准值 → 引导关闭 WHOOP 对 Apple Health 的步数与锻炼写入（检测到 `com.whoop.iphone` 来源的 `stepCount` 时在此提示，第 4.4 节）→ 通知权限（急性红色与周通知，时间敏感级别）。最后一屏说明冷启动时间线（第 14 节）与免责，并预告"前几周坡是线稿"（2026-11-09 起小人有当天的数据就上色，第 10.6 节；原为「前几周小人是线稿」）。

---

## 11. 架构（原 D9）

### 11.1 Targets 与 Packages

```
Longroad.xcworkspace
├── Longroad (iOS app)                   — app 屏、拉取、引擎运行、结算、活动识别、专注会话、Live Activity、通知调度、OAuth
├── LongroadWidget (WidgetKit ext)       — 只读 SceneSnapshot 最新一行与进行中的 FocusSession；不跑引擎、不调 WHOOP API；Button(intent:) 的 intent 在主 app 进程执行
├── [阶段 4] LongroadWatch (watchOS app)   — 专注中的连续心率（每秒一条）与步数经 WCSession 送手机；运动会话的收尾判定在表上做；表侧无界面
├── [v1.1] LongroadWatchWidget           — 表盘复杂功能
└── Packages/
    ├── VitalsCore        — 领域模型、DTO、日历/周期工具，全部 Sendable
    ├── WhoopClient       — OAuth、token actor、v2 端点、分页、429 处理、fixtures
    ├── HealthKitSource   — 类型清单、来源过滤、去重、后台交付、observer；日内 5 分钟桶查询（心率、步数）
    ├── ModelEngine       — DiscountDLM、滞后稳健基线、单变量 CUSUM、趋势检验、SWC 带；[v2] BOCPD
    ├── AgeEngine         — HR 表、Δ_base、区间传播、滞后、微生命换算、寿命表
    ├── SceneEngine       — 坡度 / 位置 / 精神头 / 预报 / 姿态 → SceneParameters；两过程模型与天气时刻表、活动识别判定、体型平滑、线稿态；纯值语义、确定性
    │                       (since 10 November 2026 Insights computes the figure's daily age, `DailyFigureAge`, and SceneEngine maps
    │                       its level into the picture since phase 2, 11 November 2026, `SceneParameters.figureAge`; the level
    │                       type `FigureAgeLevel` lives in VitalsCore)
    ├── FocusSession      — 会话状态机（读 / 走 / 运动，开始与结束规则，节奏表，兜底）、专注成本四量、自评；纯值语义，不依赖 ActivityKit
    ├── ActionEngine      — 触发、动作库、选择、反习惯化、文案轮换；载体映射（第 8.2 节）
    ├── Experiment        — 按读段随机化两个因子、日志、中心化回归、Newey-West、置信序列
    ├── [阶段 7] Insights — 数据产品：每天一份 DailyReport（画面与详情的唯一来源）、每夜覆盖、置信三档、haze、图表序列与统一样式契约、周报 v2 与导出、行为关联、感觉打卡；纯值语义、确定性，依赖 {VitalsCore, ModelEngine, AgeEngine}，widget 不链接
    └── Storage           — SwiftData VersionedSchema、@ModelActor、App Group 容器、迁移、导出；SceneSnapshot 与 FocusSession 表
```

- **watchOS target 从 v1.1 提前到阶段 4**（2026-09-18）。原因：专注中的连续心率。手机端的心率只能以 Watch → iPhone 同步的节奏到达（最坏约 1 小时，第 10.4 节），专注成本里的"是否一路往上""走动后回落快不快"与运动会话的自动收尾都要每秒一条的心率，只有表上的 `HKWorkoutSession` / `WKExtendedRuntimeSession` 给得出。表盘复杂功能仍留 v1.1。
- 计算引擎包**不依赖** SwiftData 与 HealthKit，全部公开类型 Sendable、纯值语义、确定性；输入输出都是值类型。引擎接口必须支持"从原始观测重放到任意日期"，这是检测器校准与实验事后分析的前提。SceneEngine 同样如此：给定结算行、日内桶、会话状态与时刻，输出的 `SceneParameters` 逐位相同（第 13 节）。
- 引擎只在主 app 进程运行。widget 进程内存硬上限 30 MB，目标 <15 MB，只读一张表。
- 状态维度 ≤6 的矩阵运算用 vDSP 或纯 Swift 写 Joseph-form 更新，不引入 Accelerate 新 LAPACK 接口。
- **存储分三层**：
  1. `rawObservation`：WHOOP / HealthKit 原样字段 + 拉取时间 + 来源 + `updated_at`。
  2. `engineState`：每特征的 (m, C, n, S) 以 `[Double]` 存，带 `engineVersion`（语义化版本）。
  3. `eventLog`（追加写、不可变）：每日 I_t、p_t、A_t、显示的动作与措辞、通知、检测器统计量摘要、曝光代理。
  另有 `DailySettlement` 表（cycle_id、sleep_id、recovery.updated_at、结算时间、微生命及其区间、年龄区间、四档状态、上下文标签、显示文案、数据质量、是否临时结算），SceneEngine 从它取坡度档、睡眠项与年龄区间；`SceneSnapshot` 表（cycle_id、坡度档、u、û、天气时刻表、体型参数、精神头档、姿态、线稿态、字幕行、生成时间），主 app 每次场景变化写一行，widget 只读其最新一行；`FocusSession` 表（第 10.5 节字段）；以及可选的 `JournalTag` 表（cycleStart、cycleEnd、question、answeredYes、notes，来自 WHOOP 数据导出）。
- SwiftData 从第一版就用 `ModelConfiguration(schema:, groupContainer: .identifier(...), cloudKitDatabase: .none)`，避免后期加 App Group 静默换存储路径导致数据"消失"。`VersionedSchema` + `SchemaMigrationPlan`，只允许 app 进程执行迁移。
- 严格并发：`ModelContainer` 与 `PersistentIdentifier` 跨隔离域传递；app 侧单一 `@ModelActor` 写；widget 只读。
- 备份：存储文件 `isExcludedFromBackup = true`（不让个人健康信息经 iCloud Backup 上云，规避 5.1.3(ii) 的模糊地带），加密 JSON 导出为唯一备份路径。加密导出**只在用户于设置页主动点「加密导出备份」时生成**，没有定时、后台或任何自动导出；文件是 AES-GCM 密文（PBKDF2-HMAC-SHA256 60 万次从口令派生密钥，文件头进 AAD）。内容（`ExportEnvelope`，阶段 4 收口核定）：
  - **库里七张表**：原始观测、结算（15 个字段，含当时展示的文案）、事件、journal 标签、最近 48 行场景快照、专注会话、实验单元。引擎的派生状态（`EngineStateRecord`：快照、检查点、校准备忘、年龄账本等）不导，导入后整段重放重建。
  - **App Group 里重放不出来的状态**（`appState` 段）：引擎种子（CUSUM 的 AR(1) 校准用，换了种子重放出的阈值就不同）；档案项全部字段（训练者、寿命表 / 假日地区、VO2 max 校准值与一次算定的偏置、睡眠 RHR 参照、WHOOP 换设备时刻）；实验生命周期（已定案的因子、连续计数、计票截点、一年期起点）；精神预报个人参数；可推送的检测器通知层；设置页偏好中与本机安装无关的五项（走动节奏覆盖、实验开关、自评开关、隐藏年龄行、急性预警交给 WHOOP）。
  - **不导**：设备本地或时效性的状态——引导是否走完与通知授权的选择（系统授权按安装计）、WHOOP 请求预算与急性通知日计数、本机预约着的周报、周任务调度记号、组件刷新预算与当日缓存；可从导出的事件重建的状态——派生触发的校准状态（照导出的校准事件恢复，第 8.1 节）与本周周动作缓存；WHOOP 凭据与令牌在 Keychain（仅本机），绝不进备份；一次性购买的权益（阶段 5）以 App Store 的交易为唯一真相，App Group 里的访问缓存、本机见过的最晚时刻与锁定起点都能重算或只在本机有意义，不进备份（换机后「恢复购买」即可）。
- **删除**（阶段 5 数据权利，`docs/plans/2026-09-24-phase5-purchase-rights.md` R-P5-B9…B13）：设置页「断开 WHOOP」撤销 WHOOP 授权并删 Keychain 凭据，可选同时删 WHOOP 来源的记录与由它算出的一切（会话与实验单元保留）；「删除全部数据」清库、App Group（只写回安装标记，R-P5-B13）、Keychain、导出文件、诊断存档、通知、Live Activity 与 BG 请求，回到首启。两者先写墓碑、经代际闸停流水线，被杀后下次启动续做。
  - **导入**：表按键合并、不覆盖更新的行；`appState` 按备份写回（缺项与解不开的项不动本地；同一场实验而本地推进得更远时保留本地的实验生命周期），随后按写回的种子与设置重建引擎并整段重放。没有 `appState` 段的旧备份照样能导（只导表）。

### 11.2 数据流

```
WHOOP API v2 ──┐
               ├─► Ingest (幂等，按 cycle_id / sleep_id / workout_id 键控，记录 updated_at)
HealthKit ─────┘         │
   │                     ▼
   │           Feature Store (SwiftData: 每日特征行 + 模型状态 (m, C, n, S) 以 [Double] 存)
   │                     │
   │    ┌────────────────┼──────────────────┐
   │    ▼                ▼                  ▼
   │ ModelEngine       AgeEngine         Experiment
   │ (DLM/检测器)     (年龄/微生命)      (按读段随机化/记录)
   │    │                │                  │
   │    └────────► Settlement (按 cycle 幂等) ◄┘
   │                     │
   │                     ▼
   │ 锻炼/VO2 max/步数 ► ActionEngine (结算成功后、场景刷新前：校准 → 采纳 → 今天的日动作；
   │                     │            决定与采纳只落事件表，粘性 + 安全降级)
   │                     ├───────────────────────────────┐
   │ 日内心率/步数桶      ▼ 字幕行（此刻 + 20:00 起）        ▼ 周动作 W（周报的「一件事」）
   └──────────────► SceneEngine ◄──────── FocusSession (会话状态机；A 的投放进度只读它)
                   (坡度/位置/精神头/预报/姿态 → SceneParameters)
                         │
              ┌──────────┼──────────────────┐
              ▼          ▼                  ▼
         WidgetKit    app 屏 /         通知 (急性红、周通知 + W；
      (SceneSnapshot)  Live Activity    变化收件箱只是事件表，主 app 调度)
                                        WCSession ⇄ Watch [阶段 4]
```

动作引擎一段（2026-09-24，阶段 4b Task 16）：结算成功后先到期校准（首个打分日 +60 天一次）、再判窗口已关的采纳、再做今天的决定，都落事件表（`actionTriggerCalibration`、`actionAdoption`、`actionDecision`）；场景服务每次写快照时读最新结算周期的决定，写进字幕行与 20:00 起的晚间行；周报重算时向它要周动作 W。日动作永不推送（第 7.4、8.3 节）。

### 11.3 WHOOP OAuth

事实（2026-09-12 逐页核实并实测）：
- WHOOP 令牌端点（授权码交换与 refresh）都要求 `client_secret`；官方原话 secret "should only be used server side and should never be exposed in a client, web, or mobile application"；文档与 changelog 全文无 PKCE。检索中出现的"WHOOP 支持 PKCE"实为 Whop（电商平台）文档混入。
- WHOOP 的 OAuth 服务是 ORY Hydra。`GET /oauth/.well-known/openid-configuration` 显示 `token_endpoint_auth_methods_supported` 含 `none`，即服务器层能承载公共客户端，但是否对某个 client 启用取决于 WHOOP 注册时的设置。无凭证探测无 secret 的交换与 refresh 均返回 401 `invalid_client`，该错误把"未知客户端"与"不支持的认证方式"混在一起，必须用真实 client_id 重测才能裁定。
- 公开仓库中无人成功用纯 PKCE；一位 iOS 开发者在 2026-02 改为纯 PKCE 后 51 分钟内回滚并注明"WHOOP requires client_secret for refresh"。

**第一版方案：secret 不进二进制，PKCE 并行。** 用户（即开发者）在设置页粘贴一次 `client_id` / `client_secret`，存 Keychain（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`，App Group access group）；代码库与 IPA 不含 secret。交换与 refresh 都带 secret，同时附 S256 `code_verifier`（无害）。并行动作：在 WHOOP Developer Dashboard 提交 Open Request 请求把 client 改为 `token_endpoint_auth_method = none`；一旦实机测试（第 18 节）证明无 secret 交换返回 200，secret 字段改为可选并移除粘贴 UI。这在 n = 1 的个人使用下可接受，本文档记录它与 WHOOP 文档的冲突。

- 授权：`ASWebAuthenticationSession` + `Callback.customScheme`（如 `longroad://whoop/callback`，WHOOP 接受自定义 scheme）+ 8 字符随机 `state` + `prefersEphemeralWebBrowserSession`。
- Scopes：`read:recovery read:cycles read:sleep read:workout read:profile read:body_measurement offline`。
- Token：`expires_in` ≈ 3600 s；只在拉取前按需刷新，剩余 <10 分钟时主动刷新；不做定时刷新（app 不常驻）。刷新时旧 access / refresh token 立即失效且并发刷新只有第一个成功，因此**只有主 app 进程内的单一 actor 可调用令牌端点**，串行化、单飞；widget 永不刷新 token、永不调用 WHOOP API。刷新失败 1 次即进入 `needsReauth`（轮换后旧 refresh token 已失效，重试无意义），组件第三行显示"WHOOP 需要重新授权"。
- 速率：100 次/分、10,000 次/天；每日请求预算 ≤12 次（cycle limit=2、recovery、sleep、workout 各 1 次 + PENDING 重试 ≤4 次 × 2）。首次启动回填 90 天（limit=25/页，至多 20 次请求：睡眠含小睡 8 页，周期、recovery、锻炼各 4 页；锻炼 2026-09-24 阶段 4 收口加入，动作 D 的采纳判定用，落为原始观测、按 `updated_at` 幂等）。日常路径的 workout 只用当日预算的余量（周期、睡眠、recovery 不受阻）。日常每次触发拉 `start` = 结算对象周期（清晨的进行中周期，见 4.3）的 `start` − 48 小时（覆盖编辑重算与 nap）。
- 限额是**整个 app 共用**的（2026-09-24，阶段 5 C 线，裁定 R-P5-C4 / C5）：每个触发都拉（前台、解锁一天几十次）会让一个普通用户一天上百次请求，10,000 次 / 天只够几十个用户。所以日常结算按「此刻处在哪一段」节制：最新结算已定稿、距它的主睡眠结束不到 16 h 时至多每 4 h 一次更正检查（且当日还剩 ≥ 8 次），16–23 h 不拉，23 h 起每 45 min 一个只拉周期那一页的探针（有新周期才走完整路径），等打分每 5 min、临时结算后每 60 min，睡眠观察者触发隔 5 min 完整地拉；当日预算用尽后任何一段每 60 min 至多一次（涓流，不会整天结算不出来）；锻炼至多 6 h 拉一次。打到了 WHOOP 的失败请求（429、5xx、被拒）与成功的一样计预算。主路径 5xx 在当日预算还有余量时原地重试一次（等 1–1.5 s），追赶、锻炼、回填不原地重试。每日约 8–12 次（每 10 分钟一个触发的压力测试下两天各 ≤ 12）。

**架构约束：分发即需代理。** 一旦超出 WHOOP 未审核 app 的 10 名会员上限或上架，必须切换为无状态令牌交换代理（Cloudflare Worker，几十行，不落任何健康数据），同时接 WHOOP webhook → APNs 静默推送（`apns-priority` 5，每日 1 条），届时"打分那一刻"才真正可观测。第一版不建后端。

### 11.4 拉取触发（幂等，按 cycle_id / sleep_id 去重）

放弃"每天早上一次"的时间语义，改为"当日首个 SCORED 出现即结算"。BGAppRefreshTask 不保证执行时间（Apple DTS："an app that the user runs infrequently is likely to receive no app refresh time"），不能作主路径。触发源按优先级取最早可用者，重复触发无副作用：

1. HealthKit `sleepAnalysis` 后台交付（`.immediate`）+ `HKObserverQuery`，且样本 `sourceRevision.source.bundleIdentifier == "com.whoop.iphone"` 且 `endDate` 在最近 12 小时内：WHOOP app 把睡眠写入 Apple Health 发生在其云端打分之后，是"已 SCORED"的强信号。前提是 iPhone 已解锁（锁定时 HealthKit 加密不可读，后台交付不会在解锁前启动 app）且 WHOOP app 有后台运行机会，实践上等于"用户早晨解锁后不久"。
2. 用户前台打开 app（`scenePhase == .active`）或点击组件深链。
3. `protectedDataDidBecomeAvailable`：解锁后重跑一次（锁定时被唤醒可能读不到 HealthKit）。
4. BGAppRefreshTask 兜底：`earliestBeginDate` = 近 14 天主睡眠结束时刻中位数 + 20 分钟；任务内网络超时 20 秒；执行末尾必须重新 submit。

请求路径：`GET /v2/cycle?limit=2`（按 `start` 取最大的一条，不依赖排列顺序）→ `GET /v2/cycle/{id}/recovery`（404 = 该周期尚无 recovery）。

`PENDING_SCORE` / 404 重试（实证前的默认值，写成可配置常量，上线后用自身 2 周轮询数据校准）：从睡眠结束起，前 60 分钟每 5 分钟（实际是每次被唤醒都试），60–240 分钟每 15 分钟，之后每 60 分钟，截止本地时间 14:00。截止仍未 SCORED → 标记当日为**临时结算**：用最近一次 SCORED 的状态项 + 昨日行为项结算并在组件标"部分"，下一次 SCORED 出现时覆盖。任何时候发现同一 `sleep_id` 的 `recovery.updated_at` 变化 → 幂等重结算，允许追溯 48 小时。请求预算每天 <100 次。

原设计的"widget timeline 自拉 WHOOP"被删除：widget 进程 30 MB 内存上限、token 轮换竞态、secret 进 extension，三个风险都不值得。组件 timeline 只在预测起床时间 − 10 分钟放一个"等待结算"占位条目。

### 11.5 HealthKit 后台交付

- 开启：`sleepAnalysis` `.immediate`（官方未文档化最小频率，需实机验证）、`vo2Max` `.immediate`、`stepCount` `.hourly`（iOS 上限）、`restingHeartRate` `.hourly`、`walkingSpeed` `.daily`、`workoutType` `.immediate`。
  （2026-10-08 改：`vo2Max`、`restingHeartRate`、`walkingSpeed` 不再开——三者都只在结算（日间 RHR 随日聚合定稿后一次性查，4.4）或年龄周更时现读，
  交付到了没有可做的事，只是把 app 叫醒（静息心率一天最多 24 次）；已装机的人注册时显式关掉。现开四个：`sleepAnalysis`、`workoutType` 立即，
  `stepCount`、白天 `heartRate` 每小时（后者是阶段 3 Task 12 为姿态刷新加的）。）
- 所有 observer 分支都调用 `completionHandler`，否则退避 3 次后永久停止交付。用户强杀 app 后系统不再后台唤醒，直到用户手动打开。
- 后台被唤醒时读取失败（设备锁定）静默退出，不重试。
- Watch 到 iPhone 的同步不是实时（最长约 1 小时），日结算读"昨日"即可，不依赖当天上午的 Watch 数据。
- 日间 RHR 用 `HKAnchoredObjectQuery` 订阅并处理 `deletedObjects`，只在次日 04:00 后把前一天最后一条 Apple Watch 样本入库。（2026-09-24 实现改为随 Apple 日聚合在定稿后一次性查询，不订阅，见 4.4。）
- 授权时请求"完整历史"；若用户只给"有限历史"，冷启动期按可得历史长度延长并在组件标"校准中"。
- 启动时用 `HKSourceQuery` 逐类型枚举来源，把 Apple Watch（`com.apple.health.<uuid>`）、iPhone（`com.apple.Health`）、WHOOP（`com.whoop.iphone`）三类来源缓存，所有统计查询强制携带来源谓词。

### 11.6 Widget extension 约束

- `TimelineProvider.getTimeline` 非主线程，读取在 `@ModelActor` 内，只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession` 行。
- extension 内不能调度 `UNUserNotification`，不跑引擎，不调用网络。
- 内存目标 <15 MB（硬上限 30 MB，超限被 Jetsam 杀死并卡在占位视图）。

### 11.7 可选：导入 WHOOP 数据导出（事后标签）

WHOOP API v2 没有 journal / behaviors / annotations 端点，也没有对应 scope，changelog 无此计划；Apple Health 也不会收到 Journal。但 WHOOP app 内的 Data Export（每 24 小时一次，邮件链接 7 天有效）包含 `journal_entries.csv`，含用户全部 Journal 原始条目（饮酒、咖啡因、旅行、生病、疫苗等 yes/no）。

- 设置页提供可选入口：用户通过文件分享面板把 zip 中的 `journal_entries.csv` 交给 app，解析后存为 `JournalTag`，按 cycle 起止时间与 API 的 `cycle.id` 对齐。
- 只映射少数问题：Alcohol、Caffeine late、Travel、Sick/Ill、Vaccine。
- 用途：回溯重估第 5 节的 β 与第 7 节的误报率；生成个人化的 R1 阈值；第 9 节的事后分层。阶段 7 起：Sick/Ill = yes 的周期打 FEELING_UNWELL（第 5.2 节，T15）；饮酒与晚间咖啡因进准备度解释与「有点不对劲」的日常原因、行为关联（T20、T21、T25，对齐只有一个函数）。Apple 单持没有 WHOOP journal，这些项按缺失。
- 纯设备端、可选、事后性，不改变每日被动流程。CSV 列头（社区常见为 Cycle start time / Cycle end time / Cycle timezone / Question text / Answered yes / Notes）需在实现前用真实导出样本核实。

---

### 11.8 本地化（2026-09-24 阶段 5 copy-en）

美国 App Store 首发：英文为主（开发语言 en），简体中文是完整的第二语言。计划与裁定见 `docs/plans/2026-09-24-phase5-copy-en.md`。

- **机制（裁定 R-P5-A2）**：后端产生的每句话是 Swift 源码里的双语目录——`VitalsCore.LocalizedCopy(en:zhHans:)`，放在各自的所有者包里（动作模板 ActionEngine、年龄行 AgeEngine、成本句 FocusSession、场景词汇 SceneRendering、组件句 WidgetCore、通知 / 字幕系统状态句 / 方法页 / 快捷指令回话 AppCore），渲染函数显式收语言。不用包资源里的 `.xcstrings`：实测 `swift build` / `swift test` 不编它（原样拷进资源包、没有 `.lproj`），`.lproj/*.strings` 的目录名又被 SwiftPM 命令行小写成 `zh-hans.lproj`，测试与 app 会走两条路；`String(localized:locale:)` 的 locale 不决定查哪种语言。只有系统自己读的字符串走 Xcode 目录：`App/InfoPlist.xcstrings`（HealthKit 用途说明）、`App/AppShortcuts.xcstrings`（Siri 短语）、`Shared/Localizable.xcstrings`（App Intents 标题、描述、参数名、快捷指令短标题，app 与 widget 两个 target 都编进），测试直接解析这三份 JSON 核对两种语言齐全。
- **语言的决定（裁定 R-P5-A3）**：`CopyLanguage`（`en`、`zh-Hans`）。每个进程在边界上读一次 `Bundle.main.preferredLocalizations`（app 的 `AppLanguage`、widget 的 `WidgetLanguage`；两个 Info.plist 都声明 `CFBundleLocalizations = [en, zh-Hans]`），认不出按英文；之后作为参数传给服务（场景、通知、会话、字幕读取器，构造时必传）与纯函数。纯包从不读 `Locale.current` 与 bundle 首选项。SwiftUI 侧经 `EnvironmentValues.copyLanguage` 注入根视图（场景旁白）。快照里存的是 app 渲染好的字（字幕、晚间行、年龄行），widget 照着显示；换语言时系统结束 app 进程，下一次场景刷新重写快照。
- **语言中立的决定（裁定 R-P5-A4）**：动作决定与时窗不存文字（ActionEngine 1.1.0）；旧事件（1.0.0，存着中文）照常解码，库标签相同 → 重新渲染（中文逐字等于当时存的字），不同 → 显示存的旧文字。周报的一件事记 `actionVariant`，旧记录按文字对回模板（裁定 R-P5-A5）。年龄行在结算表里存冻结的中文存储形，显示时解析回结构按语言渲染（裁定 R-P5-A6）。
- **钟点（裁定 R-P5-A8）**：动作参数是当地钟面分钟，渲染不需要时区；英文美式 12 小时制（"11 PM"、"10:30 PM"），中文 24 小时两位（"23:00"）。手写，不用 ICU 格式器（ICU 72 起 AM/PM 前是 U+202F，逐字节随系统版本变）。Live Activity 上「几点转雨」的钟点由系统按设备区域设置排版，词序按语言（「15:30 转雨」/「Rain at 3:30 PM」）。
- **文案标准与禁用表**：第 8.5 节英文部分、第 8.6 节。长度：第 10.6 节（字幕）、第 10.5 节（成本句）；实机核对见 `docs/field-validation.md` 第 18 项。
- **数据产品的句子**（2026-09-25 阶段 7 Task 3）：`Insights.ReportCopy`，同一套 `LocalizedCopy` 机制，数据产品的类型里只放枚举、数与键，`ReportRenderer` 按语言渲染；
  键前缀 `report.`、`readiness.`、`offsignal.`、`contributor.`、`digest.`、`series.`、`association.`、`export.`、`feel.`；每句过三张禁用表，数字只来自占位符；
  「不适」一律 feeling unwell / 身体不适，「良性原因」一律 common everyday reasons / 常见的日常原因。
- **视图字**（2026-10-07，阶段 6 裁定 R-P6-2、R-P6-3、R-P6-27）：按钮、标题、说明走 String Catalog（`Shared/Localizable.xcstrings`，app 与 widget 同一张表），语义键带车道前缀（`common.` `paywall.` `locked.` `onboarding.` `settings.` `scene.` `focus.` `landing.` `widget.` `methods.`，Field Notebook 的读数区与详情页 `home.` `detail.`），en 显式给值；只经 `tools/strings.py` 改，`UIStringCatalogTests` 守门（键齐、无死键、无中日韩字面量、过禁用表、场景类前缀无数字）。读数区与详情页（`home.` `detail.`，D-UI-8、D-UI-10 第 18 条）不在无数字区：数字只经占位符进来，常数（如「近 7 晚」「8 周」）取引擎常量作占位符，不写死；来源中立，只有详情页的数据来源行 `detail.source.*` 可以点名 WHOOP（`ReadoutCatalogTests`）。英文一律 sentence case（只有句首与专有名词大写，D-UI-10 第 18 条；英文值以小写字母开头的只许单位、以占位符开头的值与 iPhone，`UIStringCatalogTests` 与 `tools/strings.py` 同规则守门）；App Intents 的英文句子键、Siri 短语与组件库里的组件名照 Apple 的标题式大写。根视图注入 `\.locale` = `CopyLanguage.displayLocale(preservingPreferencesOf: .current)`：语言与后端句子一致，地区与本人的格式偏好（24 小时制等）保留。

## 12. 错误处理与降级

| 情况 | 处理 |
|---|---|
| WHOOP 401 / refresh 失败 | 标记需重新授权；组件第三行"需要重新连接 WHOOP"；不清空历史 |
| WHOOP 5xx | 日常主路径当日预算还有余量时原地重试一次（1–1.5 s），仍失败按上一行同样的退避关闸（没有服务端等待）；回填不计入连续被拒（2026-09-24 阶段 5 C 线） |
| WHOOP 429 | 等待 = max(`Retry-After`（秒数或 HTTP-date，按响应的 `Date` 头换算），`X-RateLimit-Reset`)，夹在 [1 s, 24 h]；在此之上指数退避（60 s·2^(n−1)，封顶 1 h）并加按安装的确定性抖动（≤ 50 %、≤ 15 min，由引擎种子派生）后关闸，闸内结算、追赶、锻炼、回填一个请求都不发（结算返回「限流」，场景按陈旧处理）；成功响应里 `X-RateLimit-Remaining` = 0 时提前闭闸到 Reset。日窗口用尽时 Reset 是小时级，等同当日不再重试（2026-09-24 阶段 5 C 线修订） |
| WHOOP PENDING_SCORE 超时（14:00） | 临时结算：最近一次 SCORED 的状态项 + 昨日行为项，标"部分"；SCORED 出现后覆盖 |
| WHOOP UNSCORABLE | 同上，并记录为缺失夜 |
| 用户编辑睡眠（`updated_at` 变化） | 回滚该夜，重放模型更新，重算微生命，事件日志记"已修正" |
| HealthKit 授权被撤销 | 日间维度缺失；组件年龄行显示"校准中"；引导重新授权 |
| 设备锁定时后台唤醒 | 静默退出 |
| 连续缺失 >14 天 | 重置检测器统计量；28 天滚动均值重新累积 |
| 连续缺失 >60 天 | 重新进入冷启动 |
| 跨源偏移变化（学完个人偏移后连续 14 天在带外，4.4） | 抑制 RHR 相关通知，设置页显示状态（学习中 / 一致 / 偏移变化 / 重学中、偏移与带）；异常偏移只提示不抑制 |
| 模型状态损坏（NaN、协方差非正定） | 该特征回退到上一周快照；若无快照则重新初始化并标"校准中"。实现（2026-09-24，阶段 4 收口，ModelEngine 2.9.0；`FeatureStateGuard`）：一步的采纳条件 = 结果全部有限（R-2-2）且更新后协方差正定（Cholesky），否则回退到步前、当天该特征无输出；每个特征每 7 天（行下标为 7 的倍数、当天一步被采纳）记一份 DLM 状态进引擎快照、留最近两份；**连续 3 天**一步被拒 → 回退到最近一份至少 7 天前的状态，中间的天按缺失推进（后验 = 折扣先验），落 `<特征>.restored` 降级；没有这样一份 → 重新初始化为先验（与冷启动同一份），落 `<特征>.reinitialized`，此后 56 天（长期层 8 周窗）输出里标"校准中"（`recalibratingFeatures`）、长期层不评估它。只换数值状态，打分夜数、连续缺失、硬件更换倒计时不倒退。3 天：孤立的一两天坏步 R-2-2 已能挡住、次日自愈，连续被拒说明步前状态本身坏了（2.7.0 回放里坏了的睡眠 RHR 从不自愈，2.8.0 全人群零天被拒）。判定只依赖行与快照，全量重放与逐日推进逐位相同。「校准中」不另挡年龄（2026-09-24，裁定 R4-C-5）：重新初始化只可能发生在滤波器的第一周（其后总有一份至少 7 天前的状态可回退），那时睡眠 RHR 与 ln rMSSD 还没进过一个观测，等于冷启动的先验晚几天起步；年龄最早第 28 天才解除「校准中」（第 6.4 节），从那天到第 60 天重新起步的滤波器与没坏的在年龄的分辨率上分不开（中心与区间差 < 0.01 岁），于是年龄输入照用它的水平与可信区间。δ_level 重选的影子滤波器不另设周回退（裁定 R4-C-6）：影子一步的采纳规则与主滤波器相同，坏掉的影子此后每步被拒、贡献步数停住，选定日它所在的键按「步数不足」保持 0.97、不换入，主滤波器与其余键不受影响 |
| 时区变化 | 用 cycle 的 `timezone_offset`；跨时区日的行为项按 cycle 归属 |

---

## 13. 测试策略

- 框架：Swift Testing（`@Test / @Suite`），Domain 层目标 100%，整体 ≥75%。
- **回放测试**：用合成序列与注入式偏移（synthetic shift）验证急性层 CUSUM 在 AR(1) 残差下的 ARL0 与检出延迟、长期层 8 周累计变化检验的假阳性率、行为层斜率检验的假阳性率；用户自身冷启动 8 周数据上线前回放、核对误报率——推送的开关按 7.4 的实现走「默认三层全开、不达标再关」，不是「达标才开」（2026-09-24，阶段 4 收口按实现同步）：各层 readiness 默认全开，用户自己的回放（`lr-inspect` 引擎全量重放一节）不达标时在调试页关掉该层（校准清单第 5 条）。依据：(i) 合成人群回放已达标——`docs/replay-results.md` 第 12 节（约 300 人年，生产引擎 2.8.0）急性红色 3.00 / 激活人年（≤ 3）、无意义推送 5.29 / 人年（≤ 6）；(ii) 急性确认层的阈值 h 本来就在用户自己的残差上按 ARL0 120 天校准（7.1），与人群无关；(iii) 上线后按 7.4 的「有用 / 无关」反馈滚动估计 PPV，< 50% 自动收紧（阶段 4 Task 12），对个人超预算有在线兜底。反过来「达标才开」要等 8 周数据攒齐再人工核对，冷启动期（第 9 周起确认层可推送，7.5）会白白沉默。合成人群的误报率回放实验室（`EngineReplayLab` / `EngineReplayCLI`，约 300 人年，含饮酒、训练、晚睡、出行、月经周期、季节、热夜、缺失与 WHOOP 周期延长）量三层的年发生率与感染、疫苗、慢变化的检出；参数改动先在同一轨迹上离线评估（实验室变体），采纳进引擎后用生产引擎重跑复核，并由常驻测试钉住生产引擎与所采纳的实验室变体逐夜 / 逐周一致（2026-09-24：确认层次要通道门、行为层去月份项，结果见 `docs/replay-results.md` 第 9 节；同日 R4 热夜的皮温不计入门，结果见第 10 节）。
- **预注册与留出种子**（2026-09-25，阶段 7 计划第 6.2 节）：凡由回放实验室决定取值的改动，先在任务正文里写死目标、约束、候选网格与平局规则再跑；
  在调参种子（20260923–25，`--preset full`）上选，在留出种子（20260926–28，`--preset holdout`，人群构成与完整版相同）上确认，留出种子的点估计不过预算
  就不采纳、停在风险名单审查，不许换网格重跑到过为止。「现行」一律指 V₀ 引擎在阶段 7 实验室人群上的值（`docs/replay-results.md` 第 16 节；
  第 8–15 节的人群已换，不再作比较基准，`--preset rf3` 逐位复现第 15 节）。
- **DLM 性质测试**：缺失日不改变后验；折扣因子 1.0 退化为静态回归；Student-t 残差在无变化时近似标准分布；CUSUM > 0 期间水平冻结生效（至多 28 天，第 29 天起恢复更新）；只更新 β 的部分更新（TRAINING 夜、冻结期）在任意正定先验上连续数百步后协方差仍正定（Cholesky 成功），一步结果与独立的全矩阵 Joseph 计算对拍到 1e-12（R4-5-2）。
- **重放确定性测试**：同一原始观测序列两次重放得到逐位相同的引擎状态与结算结果。
- **换算金标准测试**：HR 表 → 年数 → 微生命的每一步与 Spiegelhalter 2012 表值、Pang & Hanley 2021 示例对拍（如 b = 0.10 时 HR 1.3 → 2.62 岁；35 岁男 k ≈ 1.07）。
- **版本化常量回归测试**：r、R、b、各指标每 SD 边际 ln HR 固定夹具；给定全部指标处于有利 1 SD 时基准偏移落在预先计算的区间内；R⁻¹ 一致性检查与经验 r 偏差 ≤0.2。
- **上下文标签测试**：时区偏移、Strain P90、晚睡、周末的判定与持续期；R1–R4 在合成的饮酒夜、疫苗簇、感染簇、热夜序列上的分类结果。
- **幂等结算测试**：同一 cycle 重复拉取不重复结算；`updated_at` 变化触发且仅触发一次重算。
- **来源过滤测试**：HealthKit fixtures 含 WHOOP 来源样本时被正确排除；锻炼重叠去重规则。
- **随机化日志测试**：p_t、I_t、A_t 每日恰好一条；置信序列在零效应合成数据上 α 控制。
- **精神预报性质测试**（第 10.3 节）：睡眠越少低谷越早越深——TST 8 → 5 → 3 h 时首次入雨时刻单调提前、午后 R 峰值单调升高；起床越晚低谷越晚——习惯起床 07:00 → 09:00 时全部天气转换时刻整体后移 2 h；16 / 8 h 稳态递推收敛到 S₀ = 0.09（±0.005）；无运动时 E ≡ 0；滞回下同一输入不产生 5 分钟内的来回切换；睡满 7 h 以上的典型日起床后 30 分钟内不入雨；长或高强度运动结束后 ≥ 75 分钟不给晴（阶段 7 T26 起；一般锻炼的 E₀ 初值 0，不影响天气）；稳态 16 / 8 睡眠下 D = 0、与 3.4.0 逐位相同，只晚睡一晚 D = 0；连续多夜 6 h 时 D 单调累积；算例三条曲线的黄金值。
- **活动识别合成序列测试**（第 10.4 节）：读书（0 步、HR_base ± 5、60 分钟 → 静坐，第 2 桶进入）、走路（110 步/分、+15 bpm → 走路，第 1 桶进入）、跑步（170 步/分、+50 bpm，结束后回落 → 运动，按 5 分钟宽限收尾）、高尔夫（3 分钟走 / 2 分钟停交替 2 小时、+15 bpm → 全程走路不抖动；标记为 golf 时收尾宽限 20 分钟）；每条序列断言状态序列与转换时刻。
- **场景参数确定性测试**（第 10.2 节）：同一输入（结算行、日内桶、会话状态、时刻）两次得到逐位相同的 `SceneParameters`；体型平滑在固定 Δ 序列上的黄金值；位置公式在 0 / 4,000 / 6,000 / 10,000 步与三档睡眠上的黄金 u。
- **场景快照测试**：坡度四档 × 精神头四档 × 天气三种 × 线稿态两种（96 张，持平体型、站着看路），加体型五档 × 姿态五种（25 张，Go / 晴: flat until 2 December 2026, a downhill since, D-UI-24），每张在 systemSmall / systemMedium / accessoryRectangular / app 屏四个画布与深浅两色下渲染，对比黄金图；另加 PENDING、睡眠缺失、今天什么数据都没有（小人线稿）、校准中（体型锁，小人上色）四种各一张（2026-11-09 起佩戴不足不改画面）。
- **The figure's daily age** (adopted 10 November 2026): unit tests of the rule with its constants pinned and the look-back proved
  exact (`DailyFigureAgeTests`), the shadow record's canonical bytes (`FigureAgeShadowTests`), the settlement's record from stored
  outputs (`FigureAgeShadowAssemblerTests`, `FigureAgeShadowLogTests`: one per cycle, in backups), lr-inspect section 17
  (`FigureAgeSectionTests`) and the replay lab's section 43, which calls the same function. Phase 2 (11 November 2026): the
  composition with and without a level (nil bitwise 3.11.0, `FigureAgeSceneTests`), the additive snapshot encoding, the backfill
  (`FigureAgeShadowAssemblerTests`, `FigureAgeShadowLogTests`), the readout and page models (`FigureAgeReadoutTests`), the body
  mapping and the preview's override (`FigureAgeBodyTests`), the widgets' planner and the family seam (`SceneWidgetPlannerTests`,
  `FigureFamilySeamTests`), and a UI-test scenario on an old-timer's day (`homeOldTimer`, the screenshot tour's `home-oldTimer`
  and `detail-figureAge`). Figure family × age × posture snapshots wait for painted ages.
- **WHOOP client 测试**：录制的 v2 JSON fixtures（含三种 score_state）；token 刷新并发只成功一次。

---

## 14. 冷启动时间线（汇总）

| 时间 | 可见 | 不可见 |
|---|---|---|
| 第 1–4 周 | The figure's daily age (adopted 10 November 2026): the fixed cut on the score until 21 scored days of the person's own history exist (an Apple Watch owner with Health history gets the 90-day backfill on day one, so this is rare), then the rank; no body lock. Until phase 2: 体型锁持平（校准中；2026-11-09 起小人有当天的数据就上色，原为「小人线稿」）；app 的身体年龄条目从第一次周更起给「Early estimate」（第 6.4 节; since AgeEngine 3.7.1, 25 December 2026, from 7 scored nights with a cardio fitness reading）；位置从第 1 天起随步数走 | 状态项、检测、动作、滚动均值、任何推送 |
| 第 4 周（WHOOP 校准期已过） | SWC 带初版 | — |
| 第 5–8 周 | 急性 R1/R2 判定（只记录，不进画面，R2 需呼吸率或皮温同向） | 推送 |
| 第 6 周 | 微生命 28 天滚动均值；动作 A/B/C；派生触发 | — |
| 第 9 周（≥56 夜） | 急性确认层 CUSUM 可推送；行为层启用 | — |
| 打分夜 ≥ 21、SRI ≥ 4 个有效周、VO2 max 近 8 周有且累计 ≥ 3 次、步速近 8 周 ≥ 4 周有样本（后两门 8 周豁免，第 6.4 节; since AgeEngine 3.7.1, 25 December 2026, no waiver for VO2 max, and walking speed from age 50 only） | 基准年龄解除"校准中"：读数去掉「Early estimate」、按整数滞后显示，体型开始推进（小人 2026-11-09 起校准期间已照常上色），组件年龄行不再是「校准中」；详情层的「基线暂定」也在累计有效 HRV 夜 ≥ 21 时解除（阶段 7 T19，R-P7-4；暂定期间报告置信为 low，画面显示档向 Steady 收一档，第 10.1 节） | — |
| 第 12 周 | 折扣因子重选；周动作 W 候选 | — |
| 第 90 夜 | 个人 β 可进入动作参数（阶段 4b：动作 A 的 N 从恒 25 改按个人近 28 天步数缺口算，裁定 R-A7） | — |
| 第 27 周 | 长期层启用，进周报（含 2.18.0 的两个心肺通道） | — |
| 每族 ≥60 合格日 | 实验四态显示（2026-09-25 起；另须回归里有单元的日 ≥ 56） | — |
| 第 12 个月 | 可评估是否启用自适应随机化；可评估 BOCPD | — |

---

## 15. 参数总表

| 参数 | 值 | 依据 | 置信 |
|---|---|---|---|
| Gompertz b | 0.09/年，敏感性 [0.085, 0.10] | 死亡率年增 8–10%；Spiegelhalter/WHOOP 0.10，PhenoAge 0.0917 | 高 |
| 收缩 s(age) | <45: 1.0；45–54: 0.9；55–64: 0.8；≥65: 0.7 (microlives only since AgeEngine 3.8.0, 25 December 2026, section 6.2) | Pang & Hanley 2021 | 高 |
| 保留比 r | VO2 max 0.90；RHR 0.75；步数 0.50；SRI 0.85；步速 0.55（低/高集合见 6.3） | Cooper Center；Copenhagen Male；ACLS；Windred/Cribb；Maturitas 2019 | 中 |
| 相关矩阵 R | 见 6.2，只作引擎一致性检查 | 文献相关系数拼接 | 低 |
| 总偏移截断 | ±10 岁 | 产品判断 | 中 |
| VO2 max HR | 0.87/MET，w 0.6，r 0.90 (c 0.8 in the place of w since AgeEngine 3.8.0) | Kodama 2009 | 高 |
| Fitness reference (AgeEngine 3.8.0) | FRIEND treadmill medians by age and sex (section 6.3); HUNT means until 3.7.1 | Kaminsky 2015, Table 3 | high |
| How long a fitness reading counts (AgeEngine 3.8.0) | the mean of 60 days, else the latest of 90 days; 28 and 60 days until 3.7.1 | product judgement: a winter without outdoor walks must not pull people back to their real age | medium |
| 睡眠 RHR HR | 1.12/10 bpm，w 0.6，r 0.75 (c 0.9 since AgeEngine 3.8.0) | Zhang 2016 × Johansen 2013 几何中值 | 中 |
| SRI 剂量 | Windred 五分位分段对数线性（两端平坦），w 0.5 (c 0.8 since AgeEngine 3.8.0)，r 0.85，参照 81（队列中位）；区间含节点 ±5 分的处理方式带（阶段 7 Task 6） | Windred 2024；Fischer 2021；Cribb 2023 | 中 |
| 步速 HR | 0.88/0.1 m/s；w：<50 岁 0、50–64 岁 0.3、≥65 岁 0.5；r 0.55 | Studenski 2011 | 中 |
| 步数当量 | ≤4k +2.2；6k 0；8k −1.7；≥10k −2.8；r 0.50 | Paluch 2022 | 高 |
| 短睡当量 | <6 h +1.3（HR 1.27 × 0.5 折扣），r 0.85 | UK Biobank 设备测量 | 中 |
| 长睡当量 | 0 | 孟德尔随机化无因果 | 中 |
| 久坐 | 权重 0 | Apple stand hour 非久坐 | 高 |
| 微生命 k | 17,532 × s(age) / (RLE × 365.25) | Spiegelhalter 2012 | 高 |
| 微生命单日截断 | ±5，粒度 0.5 | Spiegelhalter 表量级 | 中 |
| 微生命聚合 | 28 天滚动均值；TRAVEL 日不计入 | WHOOP Pace 30 天窗；Jensen 不等式 | 中 |
| 状态项 | HRV 斜率 2.5 岁/ln，裁剪 ±0.5 ln；RHR +0.55 岁/5 bpm，正交化 ρ 0.5；合并截断 ±1.5 岁；权重 0.25；仅区间 | UK Biobank HR 1.16；de Geus 2019 | 中 |
| 夜间 ln rMSSD 先验 | Natarajan 2020 6–7am 表（见 5.6），SD 0.60/0.55；训练者可选 +0.25 | Natarajan 2020；WHOOP 会员分布 | 中 |
| δ_level / δ_reg / δ_dummy / 方差折扣 | 0.97 / 0.995 / 0.99 / 0.98 | West & Harrison；pydlm 默认区间 | 中 |
| 观测更新 | Student-t ν≈4 稳健更新 | 饮酒/训练单夜偏离与阈值同量级 | 中 |
| 上下文标签 | TRAVEL ≥2 h（东 1 天/时区、西 0.5，上限 7）；TRAINING Strain ≥ P90（2 夜）；LATE ≥60 min；WEEKEND 次日为休息日（周末或居住地公共假日，含调休；无表时周五六）；CLOCK_SHIFT 偏移恰变 ±1 h、3 夜、R0 ×1.25、不排出基线；FEELING_UNWELL 用户标记或导入 journal「生病」、排出基线 / 校准 / SWC 带、长期层与 β 按缺失、标签期不推（2.17.0）；ALTITUDE 未采纳 | 旅行综述；Stanley 2013；npj 2020；CLOCK_SHIFT：Harrison 2013（弱）；回放第 31 节（T15₀） | 中（CLOCK_SHIFT 低） |
| 白天窗（Apple 聚合） | [起床, min(下一次入睡, 起床 + 18 h))，一行只含一个清醒日；占位行不承接被截掉的白天（4.3） | 清醒 = 24 h − 睡眠；社会时差 2–4 h；`docs/replay-results.md` 4.4、控制者裁定 2026-09-24 | 中 |
| Apple 单持的夜（4.2、4.3） | 主睡眠：asleep* 间隙 ≤ 90 分并段、夜锚点日里最长且睡着 ≥ 3 h，其余 ≥ 1 h 为小睡；睡眠 RHR：主睡眠内 5 分钟桶最低 10% 的均值（≥ 12 桶）；ln rMSSD：样本中位；SCORED = 主睡眠 ≥ 3 h 且有睡眠 RHR；前 4 个打分夜为校准夜；`productType` 变了 = 换表 | 裁定 R-P7-I11、I13、I15、I16 | 低 |
| Apple 单持的协变量（5.3） | 三列 [z(白天负荷_{t−1}), z(TST_t), bedtimeShift_t]，负荷 = 手表活动能量（千卡）；负荷列未建立时取 0、β 不折扣；β₁ 先验 SD 加倍（2.19.0） | 回放第 36 节（L∅ / L0 / L1，两组种子判 L1）；R-P7-I24 | 中 |
| Apple 夜的 HRV 质量（10.6） | 当夜 RMSSD 样本 < 3 → 降低（只用在显示与置信）；慢波 < 30 分 ×4 只对 WHOOP | 裁定 R-P7-I25；车道 I 计划 T33 维度 4 同一门槛 | 低 |
| 「有点不对劲」（7.1） | likely = 未撤销的红事件期；possible = 黄、或 ≥ 2 通道、或连续两夜任意通道越过 θ 2.75（门扣住不算）；possible 不推送、显示档上限 Steady | 回放第 30 节第二次口径（R-P7-E46）、第 35 节 Apple 复验 | 低 |
| SWC | 0.5 × SD(每日 ln rMSSD, 4 周基线)，下限 0.06；建立后每天以最近 28 行重算（R-F1，5.5）；只写 SDNN 的 Apple Watch 读 ln SDNN、下限 0.20（2.16.0，车道 I T38） | Vesterinen 2016；Javaloyes 2019；Bellenger 2021；实地核对 1；SDNN 下限：回放第 29 节 AN 表 | 高（SDNN 下限 低） |
| 坡度档滞回（持续带位置） | 越过带沿外 0.1 个半宽才离开带内、进到带沿内 0.1 个半宽才回，n = 1 个可评估日（R-P7-26、R-P7-H7；5.5） | 回放第 22 节预注册网格（翻档 −17%，进入 Care 平均晚 1–2 夜） | 中 |
| 7 日窗有效夜 | ≥3（前 8 周 ≥5） | Plews 2014 | 高 |
| 观测噪声初值 | ln rMSSD 0.15；RHR 2.0；RR 1.0；皮温 0.3；TST 33 min；VO2 1.2；步速 0.08；≥30 夜后在线重估 | Dial 2025（4.0）保守上调；5.0/MG 无验证；实地核对 1（n = 1）：SpO2 差分噪声约为初值的 2.3 倍、呼吸率约 0.17 倍——观测方差在线学习（δ_v 0.98、初值自由度 1），初值 14 个观测夜后权重约 6%、28 夜后约 3%，不改初值（校准清单第 42 条） | 中 |
| 急性基线窗 | t−21 至 t−7 夜，median/MAD；典型范围 ±2 MAD；z 分母下限：呼吸率 0.3 rpm、男性皮温 0.2 °C（女性 0.3 °C）、ln rMSSD 0.05，睡眠 RHR 不设（2.15.0） | Miller 2020；Alavi 2022；下限：算法审计第 2 项、`docs/replay-results.md` 第 20 节、裁定 R-P7-C13 | 高（窗）/ 中（下限） |
| 急性 R1（外源单夜） | RHR_z ≥2 或 rMSSD_z ≤−2，RR_z <1.5 且皮温_z <1.5，且睡眠变差（REM 或 SpO₂ 的 15 夜滞后基线 z ≤ −1.5 之一，或 TST 比前夜短 ≥ 30 分；2.15.0）；次夜回 < 基线 +2 bpm | WHOOP 2026 饮酒；SLEEP 2021；z 基判据：算法审计第 7 项、裁定 R-P7-16 / C13 | 中 |
| 急性 R2（候选） | RHR ≥ 基线 +4 bpm 或 RHR_z ≥2 连续 ≥2 夜，且 RR_z ≥2 或皮温_z ≥2 | Alavi 2022；Miller 2020；Smarr 2020 | 高 |
| 急性确认层 CUSUM | 睡眠 RHR 单边，k 0.5，h 由 AR(1) 模拟校准到 ARL0 120 天；R0 标签下 h ×1.5；连续 2 夜越阈为确认，确认且当夜或前 2 夜 RR_z 或皮温_z ≥ 2（次要通道门；R4 热夜的皮温不计入，呼吸率照计）才报红，门不开不清零 | Siegmund 1985；Mishra 健康期 0.29 次/30 天；误报率回放（`docs/replay-results.md` 第 5、9 节）、控制者裁定 2026-09-24；R4 热夜不计入：第 9.4 节回放 + 控制者裁定 2026-09-24（生产复核第 10 节） | 中 |
| 确认层冻结上限 | 统计量连续 > 0 的第 1…28 天冻结 DLM 水平，第 29 天起恢复更新（统计量与报红规则不变；按日历天；清零后重新计） | `docs/replay-results.md` 第 11 节回放 + 控制者裁定 R4-5-1（2026-09-24） | 中 |
| 急性 R3 / R4 | 第 3–4 夜回带内 → TRANSIENT_IMMUNE；皮温↑ 而 RR_z <1 → 热夜（该夜皮温不进 R2、不算确认层门的证据） | Hajduczok 2021；BMC Med 2025；门：第 9.4 节回放 + 控制者裁定 2026-09-24 | 中 |
| 长期层 | 每 4 周检验 8 周累计变化，90% CrI 不含 0 且 > max(MDC95_week, MCID)；推断方法保留 C0（HAC / GLS 未采纳，T17）；同比不进周报 | West & Harrison 趋势 DLM；回放第 32 节 | 中 |
| MDC95 单次 | VO2 3.3；步速 0.22 m/s；RHR 4.7 bpm；ln rMSSD 0.23；RR 1.4 rpm；TST 91 min；步行平均心率 6 bpm、一分钟心率恢复 10 bpm（2.18.0，T18） | 2.77 × SEM；心肺两项为裁定值 | 中（心肺两项 低） |
| MCID | VO2 1.0；步速 0.05 m/s；RHR 2 bpm；ln rMSSD 0.075（R-F2，= 0.5 × 典型日间 SD 0.15）；SRI 5；步行平均心率 3 bpm、一分钟心率恢复 3 bpm（2.18.0，T18） | Perera 2006；Kodama；Alavi；Plews 2013、Buchheit 2014（SWC）；心肺两项为裁定值、进校准清单 | 中（心肺两项 低） |
| 行为层 | 非重叠日历周均值，最近 8 个合格周（≥4），回归 = 截距 + 周序斜率（无月份项），P(朝坏方向) > 0.95，累计变化 > max(MDC, 步数 −1,000/日或睡眠中点 SD +30 min)；急性红色后 14 天屏蔽 | 抽样分布；误报率回放（`docs/replay-results.md` 第 5、9 节）、控制者裁定 2026-09-24 | 中 |
| 误报预算 | 无意义通知 ≤1/月：急性 ≤3/年、长期 ≤2/年、行为 ≤4/年 | Mishra；Alavi；alert fatigue 综述 | 中 |
| 推送通道 | 急性 ≤1/日豁免周预算，每个红色事件 1 条（decision 12, F3, 1 November 2026）；其余合并周日晚周报 1 条/周 | Bidargaddi 2018；Morrison 2017 | 中 |
| 动作 N / M / X | [15, 45] 分钟 / [30, 90] 分钟 / 30 分钟粒度；N 的缺口基准 = 近 28 天非 TRAVEL 步数中位（≥14 天），打分夜 <90 取 25；M 四舍五入到 10 分钟；X 取最近的格、并列取早 | Paluch；Miller 2020 TST 误差；裁定 R-A7、R-A10 | 中 |
| 派生触发（8.1） | 触发 2：表岁当量 Y ≥ 1.5 岁（不乘 r·w），今天与上一个计数日（≤14 天内）都成立；触发 3：最近 7 个计数日均值（[t−13, t]，≥5）< 60 日计数日中位（≥28）− 1.0；暂停标签跳过不清零 | R-A1 上界推导（加权口径 ≤0.99 岁）；首 60 天回放校准 | 低 |
| 派生触发校准（8.1） | 首个打分日 +60 天一次，只看首 60 天；率 = 上升沿 × 30 / 可评估计数日（暂停日与急性激活日跳过）≤1；θ₂ 网格 {1.5, 2.0, 2.5, 3.0, 3.5}、m₃ 网格 {1.0, 1.25, 1.5, 2.0}，各取满足目标的最小值，全超取最严值，计数日 <30 保持规格值 | 规格 8.1；裁定 R-A13 | 低 |
| D 的来源（8.2） | SWC 下带；Kiviniemi 且当夜 d_t ≤ −0.23（单夜 MDC95）；前两个白天 strain 都 ≥ 个人 P90（Apple 单持读白天负荷） | 规格 6.5；Javaloyes 2019；裁定 R-A5、R-A6、R-P7-I24 | 中 |
| 动作采纳（8.2，`actions-v2`） | A：12:00–20:00 步数 ≥ 近 28 天同时段中位（非 TRAVEL、≥ 14 天）+ 0.8 × N × 100；C：「提前 M 分钟上床」，钟点 = 60 日环形中位入睡 − M，采纳 = 次夜入睡早于中位 − M/2 + 15 min；Apple 单持 C 的需求 = 近 28 夜 TST 中位（≥ 14 夜）；W 加步行心率走高、心率恢复走低 | 裁定 R-P7-36（Barnett 2005；Tasali 2022）；车道 I T35 | 低 |
| B 与 A 的来源、急性激活（8.1、8.2） | B：入睡晚于 60 日环形中位 >60 min（≥14 夜）；A：行为层步数发现后 7 天；急性激活 = 当夜黄或近 7 天内未被 R3 撤销的红 | 裁定 R-A8、R-A14、R-A16 | 低 |
| 动作冷启动（8.4） | A/B/C 首个打分日起 ≥42 天；D 有 ln rMSSD 观测的夜 ≥19；W：VO2 过期来源 ≥84 天、长期层来源随长期层（第 27 周） | 规格 8.4、14 | 中 |
| 反习惯化 | 连续 ≤2 天，14 天 ≤5 次，≥2 措辞；只数已投放（有字幕时窗）；措辞按近 60 天最近一次投放轮换 | Klasnja 2019 | 中 |
| 动作优先级（8.3） | D > A > B > C；急性日只留 D（仅非急性来源）/ E 空行 | 裁定 R-A2、R-A4 | 低 |
| 字幕时窗（8.3、10.6） | 结算 <12:00 → 早窗 [结算, 20:00)；B / C 晚窗 [max(20:00, 结算), 次日 04:00)；A 走动段累计 ≥N 即清空 | 裁定 R-A11 | 低 |
| 周动作冷却（8.3） | W 连续 ≤2 周、8 周 ≤3 次（与日冷却同比例 5/14 ≈ 3/8），只数实际送出的周报；措辞按近 8 周轮换 | 裁定 R-A12 | 低 |
| 采纳顺延（8.2） | 窗口已关但输入暂时取不到（HealthKit 读失败、次夜未打分）→ 下次结算再判；名义关闭时刻 +72 h 仍取不到记「不可判」 | 裁定 R-A19 | 低 |
| 随机化 p | 0.5 固定 | Qian 2022；Liao 2016 | 高 |
| 实验最少合格日 | 60（四态显示；另须回归里有单元的日 ≥ 56）；150（调节分析；可考虑自适应） | Liao 2016 n=1 推算；56 天：阶段 4 Task 9 零假设模拟（2026-09-24） | 中 |
| 自适应裁剪（v2） | [0.2, 0.8]，周更 | Greenewald 2017；Oralytics | 高 |
| 组件刷新 | timeline 条目预先算好（天气转换、会话读 / 走交替、20:00、年龄行收回）；显式 reload ≤33 次/日（结算 1–3、姿态 / 位置 ≤24 且 ≥10 分钟一次、会话与运动结束、check-in with an energy answer ≤3） | WidgetKit 文档 40–70 次/日预算 | 中 |
| 组件文本 | 字幕行 ≤12 汉字（中号 ≤20），多数日子为空；画面无度量数字；描边 2.5 pt，线稿 1.5 pt | HIG；第 10.6 节 | 中 |
| 坡角 | Go −6° (downhill) / Steady 0° (flat) / Care 11° (uphill) / Recover 18° (very steep)；状态缺失取 Steady + 坡面虚线 (Roger, 2 December 2026, D-UI-24; until then Go 0° / Steady 5°) | 产品判断 | 低 |
| 体型五档 | 显示 Δ ≤ −4 / −3…−2 / −1…+1 / +2…+3 / ≥ +4；κ 0 / 0.05 / 0.15 / 0.35 / 0.5；σ 1.15 … 0.70；半衰期 4 周平滑（replaced in the picture by the figure's daily age, 10 November 2026; kept for decoding until phase 2） | 产品判断；6.4 整数滞后 | 低 |
| The figure's daily age (rule A, adopted 10 November 2026; `InsightsConstants.FigureAge`, `DailyFigureAge` 1.0.0) | weights night 0.45 / sleep 0.35 / steps 0.20, renormalized; night 0.4 ln RMSSD z − 0.4 sleeping HR z − 0.2 max(0, breathing z), negative side × 0.5 on TRAINING; sleep 0.6 TST innovation clipped [−2.5, +1.5] − 0.4 onset innovation clipped [0, 2.5]; steps innovation clipped [−2.5, +1.5]; every z ±3; level by percentile among the previous 56 days' scored days without an override (≥ 21): < 25% old, ≥ 75% child; fixed cut before: ≥ +0.25 child, ≤ −0.50 old; LUTEAL adjustment ≥ 7 luteal and 7 other days; overrides: acute yellow or red in the last 7 nights old, FEELING_UNWELL / TRANSIENT_IMMUNE old, TRAVEL middle | Product judgements of the design note, simulated in the replay lab (section 43); the fixed cut from the lab's pooled quartiles; rechecked on Roger's own store (field validation item 82) | Low |
| 精神头四档 | ε 1.0 / 0.8 / 0.6 / 0.4；仰角 +8° … −8°；抬脚 1.0 … 0.4 | 产品判断 | 低 |
| Spirit: an energy answer's validity; strain-day ceiling (LP4 Step C) | 3 h, cut by a recorded sleep and the 04:00 scene day; never above steady on an acute yellow or red day | LP4-D2–D4 (provisional); plan row R3 (product judgement) | 低 |
| 小人不透明度 | Always 1 since SceneEngine 3.15.0 (until then 半宽 ≤1.5 岁 1.0；≥3 岁 0.7，线性) | 产品判断 (D-UI-25) | — |
| 位置映射 | u = (ML − ML_min) / (ML_max − ML_min)；0–4k 步段画面线性过渡（0 步取 +3.0 岁当量）；虚线用 120 分钟步速率外推到中位入睡时刻 | 6.6 换算；产品判断 | 低 |
| 精神预报 S | τ_r 18.2 h、τ_d 4.2 h、稳态 S₀ 0.09、7 周期递推 | Achermann 1993 | 人群高、个人低 |
| 精神预报 C | A₂₄ 0.18、A₁₂ 0.08、φ₂₄ = 习惯起床 −2 h、φ₁₂ = φ₂₄ + 9.5 h | Åkerstedt & Folkard 1997；Monk 2005；Duffy & Wright 2005 | 低 |
| 精神预报 W / E / D | W₀ 0.10（裁定）、τ_W 0.5 h；E₀ 长或高强度 +0.20（固定）、一般锻炼 0（校准 [−0.2, 0.4]），τ_E 90 min（裁定）；κ 0.006、临界清醒 16 h、漏积 7 天、窗 14 天（阶段 7 T26） | Jewett 1999；Stanley 2013；Loy 2013；Van Dongen 2003；幅度与 τ_E 为阶段 3 Task 6 裁定；R-P7-32、F1、F2 | 低 |
| 天气阈值 | θ 0.33，滞回 0.02，晴最短窗 90 min，预报窗 3 h；≥ 30 条标签（会话自评 ∪ 感觉打卡；since 3.7.0, LP2: ≥ 30 check-in energy labels）后每 4 周网格校准 θ / A₁₂ / 一般锻炼 E₀ / κ；记分卡 ≥ 20 条、近 26 周、两个基线 | 算例反推；R-P7-32、F5、F6 | 低 |
| 活动识别 | 静坐 <20 步/5 min 且 ≤ HR_base +10，2 桶；走路 ≥100 步/5 min 且 ≤ +25，1 桶；运动 ≥130 步/分 或 ≥ +30 bpm 持续 2 桶；退出宽限 5 / 断续 20 min；HR_base = 14 天静止桶中位数 | 步频分界；Stanley 2013 | 低 |
| 活动识别延迟 | app 前台即时；手机后台目标 5–10 min、最坏约 1 h；手表端 ≤ 数秒 | Apple 后台交付最小频率；第 18 节实测 | 中 |
| 专注节奏 | Go 50 / 5、Steady 40 / 5、Care 30 / 10、Recover 25 / 10 min；读书 3 h 兜底；运动 4 h 兜底；走动段位移按 80 步/分计时驱动 | 本轮讨论两个锚点 + 插值 | 低 |
| 专注成本分档 | 高多少 ≤5 / 6–15 / >15 bpm；一路往上 >2 bpm / 10 min；回落 ≤5 / 6–10 / >10 min；心率覆盖 <60% 只报坐了多久 | 产品判断 | 低 |
| 实验因子 | 走动段 5 / 10 min × 间隔 25 / 50 min，各 p 0.5，按读段随机化；主结局下一段自评 | 本轮讨论；Qian 2022 | 高 |
| 冷启动解除 | HRV ≥21 夜；VO2 ≥3 次；SRI ≥4 周；步速 ≥4 周 | Garmin/Plews；Windred | 中 |
| WHOOP 请求预算 | ≤12 次/日；回填 90 天约 16 次 | WHOOP 速率限制文档 | 高 |
| Token 刷新 | 剩余 <10 分钟按需刷新；单 actor；失败即重授权 | WHOOP OAuth 文档 | 高 |
| PENDING 重试 | 前 60 分钟每 5 分钟、60–240 分钟每 15 分钟、之后每小时，截止 14:00；超时临时结算 | 无官方 SLA；第三方"通常几分钟内打分" | 低 |
| BGAppRefresh | earliestBeginDate = 14 天中位主睡眠结束 + 20 分钟 | Apple 文档 | 中 |
| OAuth | 设置页粘贴 secret 存 Keychain；并行发 S256 PKCE；提交 Open Request 改公共客户端 | WHOOP OAuth 文档；Hydra discovery | 高 |
| widget 内存 | 目标 <15 MB（上限 30 MB） | Apple 论坛案例 | 高 |

---

## 16. 证据薄弱或无法核实的点，以及产品里的诚实处理

1. **保留比 r 是跨队列拼接的推断**。没有任何已发表队列同时纳入设备测步数、心肺适能、睡眠规律性、静息心率、步速并互相调整；UK Biobank 有 CRF 与加速度计子集的交集但未见相应死亡分析。方法页公开；折扣区间（约 ±15%）与 b 的取值差（18%）同量级，两者一起传播。
1b. **b = 0.09** 是 0.085–0.10 区间的中值，不同性别、出生队列、国家的 Gompertz 斜率有显著差异。
2. **血压项** 只有血管死亡 HR 的推断，且 Series 12 不给数值。Removed on 2 November 2026 (AgeEngine 3.7.0, section 6.3): blood pressure stays out of body age for 1.0.
3. **步速** 的 HR 来自 ≥65 岁临床步速，<50 岁用户只展示趋势。
4. **睡眠 RHR 的参照点**（60/64 bpm）来自 WHOOP 的 healthspan 阈值，不是人群中位数；设置页可调。
5. **Apple VO2 max 的系统偏置** 方向因人而异（高体能人群低估约 6，宽体能样本偏置仅 1.4）；无校准值时显示 ±2.6 岁偏置区间。 (Since D-UI-25, 25 December 2026, no range is shown. For a very fit
   person the watch reads low, so body age reads older than it should until a lab value is entered; Methods says so. The error is not corrected for
   anyone, because a correction would be in most people's favour.)
5b. **Body age's factors c (0.8, 0.9, 0.8) are a judgement**, not a measured quantity (AgeEngine 3.8.0, section 6.2), and the formula is not
   validated against any outcome. FRIEND is not a random sample of the United States: it pools treadmill tests from laboratories, and 2015's medians are not
   today's (the registry's 2022 update is 1.5 to 4.6 lower; it was refused, because it would flatter everyone). Handling: body age is told as a comparison
   with typical people, never as a forecast of life ("It doesn't predict how long you will live").
6. **单日微生命** 是"若每天如此"的折算，不是当日因果；Spiegelhalter 原文明确不适用于单次暴露。文案与方法页都写明。
7. **饮酒** 未记录，是最大的未观测混杂；模型的 β 称"关联"。
8. **WHOOP 5.0/MG** 尚无独立同行评审验证，现有精度数据来自 4.0。
9. **单人随机化的功效** 低；一年内只能区分"明显有效 vs 无效"，四态显示（第 9.3 节）只在方法页与详情层出现。
10. **WHOOP recovery 从起床到 SCORED 的延迟** 无官方数据，需用自己账号记录 1–2 周校准重试间隔。
11. **WHOOP 是否接受 PKCE** 需实测。
12. **`sleepAnalysis` 后台交付的最小频率** 官方未文档化，需实机验证 `.immediate`。
13. **Natarajan 2020 的 6–7am 时段**只是睡眠尾段，整夜或慢波睡眠加权均值可能再高 0–0.10 ln（cosinor 峰值在 23:36–02:24）；先验 SD 已放宽覆盖。
14. **月经周期项** 仅在有 HealthKit 记录时建模。不记经期的女性没有相位可言：她们黄体期的生理抬升在合成回放里是误报最多的一格（回放第 21 节，约 6.7–8.8 次红色事件 / 人年），登记与否之外的办法（皮温升温再锚定排卵）要先有真实数据对照再议（阶段 7 计划附录 B）。锚定相位的新口径（第 7.1 节）两次预注册都没有可行格（第 21、21.Q 节，裁定 R-P7-M12、M13），生产仍是旧口径；再改要第三次预注册、新种子。
15. **疫苗与感染在前 2 夜的汇总字段上不可区分**；R3 的"第 3–4 夜回落则撤销"会把真正的轻症感染也撤销，漏报代价没有数据。
16. **TRAVEL 标签的持续天数**（东向 1 天/时区、西向 0.5 天/时区）是经验法则；文献中旅行后 RHR/HRV 偏离持续时间差异极大（4 到 12 天）。
17. **饮酒对夜间呼吸率与皮温的方向**来自机制推断与清醒实验室数据，没有在 WHOOP 汇总字段上直接测过；需要用导入的 journal 标签做本地验证。
18. **没有任何以夜间可穿戴 HRV 为暴露的死亡率队列**；所有 HRV 风险比来自静息短时或 Holter 心电图，套用到 WHOOP 夜间值属于外推。
19. **精神预报是人群模型经个人睡眠调制，不是测量。** 两过程模型的时间常数来自实验室脑电拟合，昼夜相位用习惯起床时刻近似体温最低点，午后低谷分量的幅度只有综述级证据；个人输入只有昨夜睡眠与运动时段（Proposed in SceneEngine 3.8.0, LP1, pending adoption with the 10.3 draft note: plus completed naps known at issue time; the Methods page says so since SceneEngine 3.8.0, awaiting Roger's copy sign-off）。自评只能校准阈值与午后分量，识别不出时间常数。天气说错的时候会说得很自信，方法页写明"它是预报，不是你现在的状态"。
21. **SRI 的剂量只有一个队列，且绝对刻度依赖处理方式**（2026-09-25，阶段 7 Task 6）。Windred 2024（UK Biobank 加速度计、62 岁）的五分位是唯一的剂量来源；同一队列换一种处理，中位从 81 变成 60（Cribb 2023），入睡后清醒的处理可让 SRI 偏移达量程的 16%（Fischer 2021）。WHOOP 只给整段在床区间，我们的 SRI 会略偏高。处理：剂量在 Q5 中位以上平坦（不外推「越规律越年轻」），区间加节点 ±5 分的处理方式带；漏戴的夜按缺失，不按清醒（否则戴没戴表会冒充作息规律性）。校准清单第 47 条：用户周 SRI 的中位明显高于 81 时改用个人内变化或百分位映射。
20. **活动识别在手机端有分钟级延迟。** 手表到手机的心率同步不是实时，后台交付最小频率是每小时；手表端到位前，组件里的姿态可能是几分钟到一小时前的你。app 打开那一屏是即时的，方法页写明两者的差别。
22. **只戴 Apple Watch 的夜间测量没有对照验证**（2026-09-26 起，阶段 7 车道 I）。睡眠 RHR 是我们从心率桶算的（最低 10% 桶），Apple 的呼吸率没有 PSG 验证，SDNN 与 rMSSD 不是同一构念（只写 SDNN 的表只给坡度），腕温与 WHOOP 皮温测量部位不同；回放实验室的 Apple 测量层参数多是 [L] / [M] 级的假设。处理：每个量单独建先验与基线、不混设备，缺传感器只关那个通道，按性别的硬预算在 Apple 队列上单独复验（回放第 23–27、35–37 节）；实机清单第 36–42 项核对。
23. **两个心肺通道的 MDC95 与 MCID 是裁定值**（阶段 7 T18）。步行平均心率 6 / 3 bpm、一分钟心率恢复 10 / 3 bpm 没有可穿戴的重测数据；标低置信，进校准清单，等用户自己的数据。
24. **CLOCK_SHIFT 的证据弱**（阶段 7 T15）：夏令时切换后睡眠与 RHR 的偏离只有 Harrison 2013 等弱证据；3 夜 ×1.25 是裁定值，校准清单第 59 条给了翻转条件（夏令时周前后红色富集 > ×2 → 夜数改 5）。
25. **The figure's daily age is a picture of the person's own days, not a measurement** (adopted 10 November 2026, section 10.2).
    Its weights, clips and fixed cut are product judgements simulated only on the replay lab's synthetic people (section 43: the
    shares by construction are about 25 / 50 / 25; what the lab shows is how the levels spread over time and what each kind of
    night does); drinking, late nights, trips and the cycle move the lab's readings by the lab's assumptions. The ranking
    guarantees everyone child's and old days whatever their real age, so it says nothing about how healthy anyone is against
    others. Women who do not record their cycle get more old days late in their cycle (accepted for v1, said in Methods); SDNN-only
    Watches have no HRV in the night part. Handling: no years, no mortality method, no comparison with anyone, no blame in the line;
    a real-data check on Roger's own store before any UI (field validation item 82).

---

## 17. 分阶段路线图

每个阶段对应一个独立的实现计划。

**阶段 1：数据底座（2–3 周）**
WhoopClient（设置页粘贴 secret、Keychain、单 actor 刷新、fixtures）、HealthKitSource（来源过滤、去重、后台交付）、Storage（App Group SwiftData 三层表、VersionedSchema、幂等 ingest、updated_at 重放、加密导出）、四级触发、实机验证清单。产出：每日特征行稳定落库，可导出自检。

**阶段 2：模型与检测（2–3 周）**
DiscountDLM、滞后稳健基线、急性触发层与确认层 CUSUM、趋势 DLM 与 8 周累计变化检验、行为层斜率检验、SWC 带、回放与重放测试框架、AR(1) 模拟校准工具。产出：各特征的水平与区间可导出自检；变化收件箱（事件表）；周报。已完成，34 个任务零作废；长期层与行为层两个任务的用途缩小为每周一条通知（2026-09-18）。

**阶段 3：年龄引擎 + 场景引擎 + 组件与 app 屏 + 读书专注（3–4 周）**
AgeEngine（HR 表、Δ_base、区间传播、整数滞后、寿命表、微生命换算、幂等结算、`DailySettlement`）；SceneEngine（坡度 / 位置映射、体型五档与平滑、精神头四档、两过程精神预报与天气时刻表、手机端活动识别、`SceneParameters`、线稿态）；参数化矢量人物（五套骨架、关键帧、深浅两套 `SceneTheme`）；组件四家族 + StandBy、timeline 预排与 reload 预算；app 屏（肢体动画、手势、年龄行）；读书专注（`FocusSession` 状态机、节奏表、`LiveActivityIntent`、`staleDate` 切换、本地通知、成本句、自评、App Shortcut）；设置页与方法页 / 免责静态页；阶段 3 承接清单第一节十条。产出：完整的一眼体验——早上一眼、白天镜像、读书专注可用；阶段 1、2 代码零作废。

**阶段 4：实验 + 运动专注 + 手表端（3 周）**
Experiment（按读段随机化两个因子、逐段入库、中心化回归、Newey-West、置信序列、三态显示只在方法页）；ActionEngine（触发、动作库、选择、反习惯化、文案轮换、第 8.2 节载体映射）；运动专注（手表端收尾判定、断续宽限、HealthKit 锻炼读回）；watchOS target（`HKWorkoutSession` 连续心率、步数、WCSession 送手机；表侧无界面）；精神预报的自评校准；长期层与行为层的周通知接线。产出：偏离日出现动作，实验按读段累积，运动会话自动收尾，专注成本用上连续心率，周通知开始发。

**阶段 5：打磨、通知调度、首次启动（1–2 周）**
急性红色与周通知的调度、in-app 横幅、通知的"有用 / 无关"动作与 PPV 估计、TRAVEL 期间的天气相位过渡、Reduce Motion、着色与单色模式核对、首次启动流程（第 10.7 节）、实机清单收尾。产出：可日常使用的完整版。

**阶段 6、7**（2026-09-24 起）：阶段 6 灰盒 UI（`docs/plans/2026-09-24-phase6-graybox-ui.md`）；阶段 7 算法与数据产品（`docs/plans/2026-09-25-phase7-algorithms-and-data.md`，Task 1–28）与车道 I「只戴 Apple Watch」（`docs/plans/2026-09-26-phase7-lane-i-apple-only.md`，Task 29–38）。凡由回放决定取值的改动都先预注册、在调参种子上选、留出种子上确认（第 13 节）；各任务的结论已同步进本规格的对应节（阶段 7 计划与车道 I 计划的附录 A），进度见 `docs/progress.md`。

**v1.1**：表盘复杂功能（`accessoryCircular` 小人头像 + 天气、`accessoryCorner`）、`transferCurrentComplicationUserInfo` 预算、redacted 占位。

**第二版候选**：Cloudflare Worker 令牌代理 + webhook 推送；BOCPD；Apple 日间 HRV 协变量；久坐代理；自适应随机化；个人去重折扣估计。

---

## 18. 实机验证清单（实现阶段第一周完成）

- [ ] **核实 WHOOP 周期模型**（`docs/field-validation.md` 第 0 项，最该先验）：起床后 10 分钟内跑 `whoop_probe.py raw "/v2/cycle?limit=2"`、两条周期各自的 `/recovery`、`/v2/activity/sleep?limit=3`；核对进行中周期的 `start` 是否等于昨夜主睡眠的 `start`、进行中周期的 recovery 是否已 SCORED、已闭合周期 recovery 的 `sleep_id` 指向前夜还是昨夜。结论决定第 4.3 节与 `CycleSelection.latest` / `DayBoundary.mainSleep` / `DayBoundary.daytimeWindow` 是否要反向改
- [ ] 用真实 client_id 跑调研产出的探测脚本 `whoop_probe.py pkce-test`（在会话 scratchpad 中，需随项目保存）：无 secret 的交换与 refresh 是否返回 200；同一 refresh_token 连续用两次验证是否立即失效
- [ ] 向 WHOOP Developer Dashboard 提交 Open Request，请求 `token_endpoint_auth_method = none`，记录回复时限
- [ ] `whoop_probe.py poll 5` 连续 ≥10 天：主睡眠 end → recovery 首次出现 → 首次 SCORED 的延迟中位数与 p90；其中 2–3 天手动编辑睡眠边界观察 `updated_at`
- [ ] 用户自身夜间 RHR 残差的 AR(1) φ 估计，用于 CUSUM h 校准
- [ ] **用户编辑睡眠触发重算时，`score_state` 是否会短暂回退到 `PENDING_SCORE`**。结算编排器的修正分支假定重算是 SCORED → SCORED 变值；若实际会先回退到 PENDING 并带一个更新的 `updated_at`，该分支会把未打分的中间态错标成正式结算。轮询脚本在手动编辑睡眠的那两三天里要记录 `score_state` 的完整变化序列
- [ ] 真机读 `heartRateVariabilityRMSSD` 与 SDNN 各 7 天，对照心率 app，确认采样时段与含义
- [ ] 带 background-delivery entitlement 的测试 app ≥7 天：WHOOP 写入 Health 睡眠的时刻、观察者唤醒时刻、锁定状态下能否读到
- [ ] 一份真实 WHOOP 数据导出，核实 `journal_entries.csv` 列头
- [ ] WHOOP `skin_temp_celsius` 的夜间个体内 SD 与对卧室温度的敏感度（冷启动期估计）
- [ ] `sleepAnalysis` `enableBackgroundDelivery(.immediate)` 是否生效
- [ ] **手表心率与步数到手机的实际延迟**：app 在后台时，Apple Watch 心率样本出现在 iPhone HealthKit 的延迟分布（中位数与 p90），连续 3 天、每天 6 个时段；同时记录 `heartRate` 后台交付的实际唤醒间隔。结论决定第 10.4 节"目标 5–10 分钟"是否成立，以及手表端是否必须提到阶段 3
- [ ] **桌面组件刷新到位的实际延迟**：`reloadTimelines` 后组件真正重绘的延迟，以及一天 30 次 reload 是否被 WidgetKit 限流（第 10.6 节预算）
- [ ] **自定义样式的 `ProgressView(timerInterval:)` 在组件里是否连续动**：systemSmall / accessoryRectangular / StandBy 各测一次；不动则第 10.5 节的倒计时与走动段位移退回系统样式
- [ ] **Live Activity 的更新预算**：本地 `update` 的实际频率限制、`staleDate` 触发 `isStale` 重绘的时延、收尾状态保留 15 分钟是否生效、`LiveActivityIntent` 从组件按钮启动 Live Activity 是否允许
- [ ] `transferCurrentComplicationUserInfo` 的当日预算（v1.1 前）
- [ ] 阶段 7 与车道 I 新增的实机项见 `docs/field-validation.md` 第 25–42 项（生殖健康区间、白天零步心率、心肺通道、标签夜占比、Apple 夜的主睡眠 / 心率桶 / HRV 样本数 / 腕温 / 换表检测、有限历史等）
- [ ] **HealthKit 来源的设备形态**（2026-09-24 实地核对 1 已改分类，`docs/field-validation.md` 第 5b 项）：手表与 iPhone 来源的 `productType` / `HKDevice.model` 实际取值、步速是否进来、有没有认不出的 Apple 设备；日间 RHR 的样本时刻与「手表有没有记心率」（第 5c 项）

---

## 19. 参考文献（按出现顺序）

- WHOOP Healthspan White Paper (2025); Doherty C. Medium 2025-09-30.
- Apple Newsroom 2026-09-09: Apple Watch Series 12 / Readiness / Health Age.
- Gonzales TI et al. Fenland Study. PLoS One 2023.
- Johansen CD et al. Eur Heart J 2013;34:1732.
- Dial D et al. Physiol Rep 2025;13:e70527（WHOOP 4.0 夜间 RHR/HRV 验证）.
- Bellenger CR et al. Sensors 2021;21:3571; Miller DJ et al. Sensors 2022;22:6317.
- Apple, Using Apple Watch to Estimate Cardio Fitness with VO2 max (2021); PLoS One 2025 validation; Series 10 validation (2026).
- Nunan D et al. PACE 2010;33:1407; Natarajan A et al. Lancet Digit Health 2020;2:e650; Tegegne BS et al. Eur J Prev Cardiol 2020.
- Loe H et al. PLoS One 2013;8:e64319 (body age's fitness reference until AgeEngine 3.7.1); Nes BM et al. MSSE 2011.
- Kaminsky LA, Arena R, Myers J. Mayo Clin Proc 2015;90:1515 (the FRIEND registry; body age's fitness reference since AgeEngine 3.8.0).
- West M, Harrison J. Bayesian Forecasting and Dynamic Models, 2nd ed. 1997; pydlm 用户指南.
- Plews DJ et al. Sports Med 2013; IJSPP 2014;9:783; Buchheit M. Front Physiol 2014;5:73.
- Kiviniemi AM et al. Eur J Appl Physiol 2007; Vesterinen V et al. MSSE 2016; Javaloyes A et al. IJSPP 2019; Düking P et al. J Sci Med Sport 2021.
- PLOS Digital Health 2026 (WHOOP 4.0 饮酒队列); Sports Med 2025 月经周期 HRV 活体综述.
- Spiegelhalter D. BMJ 2012;345:e8223; BMC Med Inform Decis Mak 2016;16:104.
- Pang M, Hanley JA. Am J Epidemiol 2021;190:2664; Discacciati A et al. Int J Epidemiol 2016;45:278; Brenner H et al. Epidemiology 1993;4:229; D'Agostino RB et al. Circulation 2008;117:743.
- Kodama S et al. JAMA 2009;301:2024; Mandsager K et al. JAMA Netw Open 2018; Laukkanen JA et al. Mayo Clin Proc 2016.
- Studenski S et al. JAMA 2011;305:50; Perera S et al. J Am Geriatr Soc 2006;54:743.
- Zhang D et al. CMAJ 2016;188:E53; Aune D et al. NMCD 2017;27:504.
- Lewington S et al. Lancet 2002;360:1903. (Body age's blood pressure row until AgeEngine 3.6.0.)
- Windred DP et al. Sleep 2024;47:zsad253; Phillips AJK et al. Sci Rep 2017;7:3216.
- Paluch AE et al. Lancet Public Health 2022;7:e219; Jayedi A et al. Sports Med 2022; Del Pozo Cruz B et al. JAMA Intern Med 2022.
- J Gerontol A 2023;78:1717（UK Biobank 设备测量睡眠时长）; 睡眠性状孟德尔随机化 2025.
- JMIR Form Res 2024;8:e53806（Apple stand hour 阈值）.
- Jarczok MN et al. Neurosci Biobehav Rev 2022;143:104907; Hillebrand S et al. Europace 2013.
- Mishra T et al. Nat Biomed Eng 2020;4:1208; Miller DJ et al. PLoS One 2020;15:e0243693; Quer G et al. Nat Med 2021; Mason AE et al. Sci Rep 2022; Alavi A et al. Nat Med 2022;28:175; Smarr BL et al. Sci Rep 2020;10:21640; Natarajan A, Su HW, Heneghan C. npj Digit Med 2020;3:156; Shapiro A et al. Patterns 2021;2:100188.
- 外源扰动：npj Digit Med 2020;3:39（晚睡与 RHR）; Hynynen E et al. Int J Sports Med 2010; Hajduczok AG et al. J Appl Physiol 2021;131:1738（疫苗）; PMC10062187（Oura 疫苗与突破感染）; BMC Med 2025（卧室温度与 HRV）; PMC12576017（长途旅行综述）; SLEEP 2021;44:zsaa135（饮酒剂量反应）; Ebrahim IO et al. Alcohol Clin Exp Res 2013; Sleep Med Rev 2024 饮酒荟萃; Withings 饮酒队列 PMC12073130; Oura 会员饮酒数据 2025/2026.
- 去重与相关：Cooper Center Longitudinal Study PMC8172441; Jensen MT et al. Heart 2013;99:882（Copenhagen Male）; Belgian Physical Fitness Study PLoS One 2015; Lee DC et al. 2010（ACLS）; Saint-Maurice PF et al. JAMA 2020;323:1151; Cribb L et al. eLife 2023;12:RP88359; Khaw KT et al. PLoS Med 2008;5:e12; Li Y et al. Circulation 2018;138:345; Gonzales TI et al. PLoS One 2023（Fenland）; Nauman J et al.（HUNT RHR–VO2peak）; de Geus EJC et al. Psychophysiology 2019;56:e13287; Maturitas 2019 步速–PA 中介.
- HRV 常模与风险：Natarajan A et al. Lancet Digit Health 2020;2:e650 及 bioRxiv 772285 Table S2; Sci Rep 2023;13:18966（UK Biobank 超短时 RMSSD）; PLoS One 2016 ARIC 2 分钟 HRV 与猝死; J Clin Sleep Med 2023 昼夜 HRV 差异; Sci Rep 2025;15:33677 cosinor; Sports Med Open 2024 夜间 vs 晨间 HRV; Herzig D et al. Front Physiol 2017;8:1100.
- WHOOP OAuth：ORY Hydra 公共客户端文档 https://www.ory.sh/docs/hydra/guides/oauth2-public-spa-mobile ; RFC 8252; Kxd395/DoseTap 提交记录（2026-02-16）.
- 精神预报与活动识别：Borbély AA. Hum Neurobiol 1982;1:195; Daan S, Beersma DGM, Borbély AA. Am J Physiol 1984;246:R161; Achermann P, Dijk DJ, Brunner DP, Borbély AA. Brain Res Bull 1993;31:97; Åkerstedt T, Folkard S. Chronobiol Int 1997;14:115; Monk TH. Clin Sports Med 2005;24:e15; Jewett ME et al. J Sleep Res 1999;8:1; Duffy JF, Wright KP. J Biol Rhythms 2005;20:326; Kräuchi K. Clin Auton Res 2002;12:147; Apple Developer Docs: enableBackgroundDelivery 最小频率, ActivityKit staleDate / LiveActivityIntent, Button(intent:), ProgressView(timerInterval:).
- Adams RP, MacKay DJC. arXiv:0710.3742; hildensia/bayesian_changepoint_detection.
- Ngai HM, Zhang J. Statistica Sinica 2001;11:747; Pignatiello & Runger 1990; Crosier 1988; Siegmund 1985; Hawkins & Olwell 1998.
- Barnett AG et al. Int J Epidemiol 2005;34:215.
- Nahum-Shani I et al. Ann Behav Med 2018;52:446; Annu Rev Psychol 2025.
- Klasnja P et al. Ann Behav Med 2019;53:573; Health Psychol 2015; Liao P et al. Stat Med 2016;35:1944; Proc ACM IMWUT 2020; Boruvka A et al. JASA 2018;113:1112; Qian T et al. Psychol Methods 2022; Greenewald K et al. NeurIPS 2017; Yao J et al. MLHC 2021; Zhang, Janson, Murphy NeurIPS 2020; Hadad V et al. PNAS 2021; Trella AL et al. Oralytics 2024/2025; Malenica I et al. ML4H 2023; Daza EJ. Methods Inf Med 2018; Piccininni M et al. arXiv:2406.10360.
- Bidargaddi N et al. JMIR mHealth uHealth 2018;6:e10123; Morrison LG et al. PLoS One 2017.
- Bonner C et al. JMIR Cardio 2021;5:e31056; Van Der Pol-Harney E et al. Patient Educ Couns 2021; van der Bles AM et al. PNAS 2020;117:7672; Zahrt OH et al. J Med Internet Res 2023;25:e40529; Baron KG et al. J Clin Sleep Med 2017; Ryan J et al. BMC Psychol 2019; Doherty C et al. Transl Exerc Biomed 2025.
- Gallagher KM, Updegraff JA. Ann Behav Med 2012;43:101.
- Stanley J et al. Sports Med 2013;43:1259; 2020 ESC Sports Cardiology Guidelines.
- WHOOP Developer Docs: OAuth, Rate limiting, Recovery, Sleep, Cycle, Webhooks, App approval, v1→v2 migration.
- Apple Developer Docs: HKQuantityTypeIdentifier, hypertensionEvent, enableBackgroundDelivery, Protecting user privacy, WidgetKit keeping a widget up to date, Making network requests in a widget extension, BGTaskScheduler, ASWebAuthenticationSession, WCSession.transferCurrentComplicationUserInfo; WWDC22 10050; WWDC26 207.
- App Store Review Guidelines 1.4.1, 5.1.3; FDA General Wellness Policy (2019).
- Apple HIG: Widgets, Complications.
