# 双持机能 app 设计规格（代号 DualVitals）

- 日期：2026-09-12
- 状态：草稿，待用户审阅
- 目标平台：iOS 27 / watchOS 27，Swift 6.2，SwiftUI，SwiftData，纯设备端
- 设备：Apple Watch Series 12（白天佩戴，不戴睡）+ WHOOP 5.0/MG（全天佩戴）

本文档是头脑风暴的产出，经过六个角度的文献与行业调研、九项决策各两个视角的对抗性反驳、以及最终综合。每个参数都标注来源与置信度；证据薄弱的地方在第 16 节明说。

---

## 1. 一句话目标

用两个一眼能懂的数字代表身体机能：**基准年龄**（周更，慢）告诉你"在哪儿"，**微生命**（日更，快）告诉你"今天活得怎么样"。每天早上看 10 秒，只在有意义变化时被通知，只在偏离时得到一条具体动作，所有行为被动采集，不需要手动记录任何东西。

## 2. 目标、约束与成功标准

**用户目标**
- 长期指标往好的方向走：心肺、恢复、睡眠规律、行动力。
- 简单、易理解、有科学依据、显示不确定度。
- 不增加生活负担，不分散注意力。

**硬约束**
- 用户白天戴 Apple Watch，夜间只戴 WHOOP。
- 可接受的杠杆按优先级：日间活动 > 睡眠 > 运动。不做饮酒、饮食、体重记录。
- 每天一次晨间查看，只在有意义变化时通知，建议只在偏离时出现。

**成功标准（12 周后自评）**
- 基准年龄的周更值不出现"无解释的跳动"：任何整数变化都能在长期页看到对应慢指标的变化。
- 健康期误报推送每年不超过 6 条。
- 用户在晨间 10 秒内能回答三个问题：今天状态如何、哪一项拖了后腿、今天要不要做点什么。
- 每类动作累积到足够合格日后，能给出"看起来有帮助 / 看不出差别 / 还在观察"三态之一。

## 3. 非目标（第一版明确不做）

- 不做 LLM 生成建议；所有规则显式可审计。
- 不做后端服务器；WHOOP webhook 与推送唤醒留到第二版。
- 不做 Apple Watch 表盘复杂功能（v1.1）。
- 不做 BOCPD 变点检测（第二版，≥26 周数据后）。
- 不做日内实时更新的任何数字。
- 不做月度累计求和（改为 28 天滚动均值，理由见第 6 节）。
- 不做"老化速度 / ×倍速变老"类语句。
- 不接入 Apple 的 Readiness / Health Age（HealthKit 不开放，且语义重叠）。
- 不做急性预警的"医疗级"声明；本 app 是 wellness 工具。

---

## 4. 数据源与来源策略（原 D1）

### 4.1 原则

每个特征只允许**一个正式来源**，按生理构念而非按设备划分。"两源不平均"保留，但理由修正为：WHOOP 的 RHR 是睡眠期向慢波睡眠加权的读数，Apple 的 RHR 是清醒静止读数，二者是不同的生理量（Fenland 研究同一人坐位 67.6 / 卧位 63.5 / 睡眠 56.9 bpm，相关仅 r 0.65–0.81），不是"同一个量的两个传感器"。

### 4.2 来源表

| 特征 | 唯一来源 | 说明 |
|---|---|---|
| 睡眠 RHR、rMSSD（SWS 加权）、呼吸率、皮温、SpO2 | WHOOP API v2 `recovery` | 仅 `score_state == SCORED`；`user_calibrating == true` 的夜按第 5.7 节降权处理 |
| 睡眠分期、总睡眠时长 TST、入睡/起床时刻、睡眠需求 `sleep_needed`、小睡 | WHOOP API v2 `sleep` | nap 单独标记，不计入 TST |
| Strain、周期边界 | WHOOP API v2 `cycle` | cycle = 主睡眠入睡到下一次主睡眠入睡（见 4.3） |
| 步数、站立小时、爬楼速度 | HealthKit，来源限定 Apple Watch / iPhone | 用 `predicateForObjects(from:)` 白名单；显式排除 `com.whoop.iphone`；步数用 `HKStatisticsCollectionQuery(.cumulativeSum)` 加来源谓词，禁止无谓词求和 |
| 步速、步长、双支撑时间 | HealthKit，来源 **iPhone**（手机放腰部口袋时产生，每天 10–30 条） | 不是手表数据；需在健康档案里设置身高 |
| VO2 max | HealthKit `vo2Max`，来源 Apple Watch，且 `HKMetadataKeyVO2MaxTestType` 非第三方写入 | 稀疏观测：仅户外走/跑/徒步 ≥20 分钟、坡度 <5%、GPS 良好时产生；该类型第三方可写，必须按来源过滤 |
| 日间 RHR（仅急性层旁证） | HealthKit `restingHeartRate`，来源 Apple Watch | Apple 会在当天与前一天内删除并替换早期估计，须用 `HKAnchoredObjectQuery` 处理 `deletedObjects`，次日只取前一天终值 |
| 心率区间 | HealthKit `HKWorkout.zoneGroupsByType`（iOS 27） | 供动作 D 的采纳信号；缺失时回退 WHOOP `workout.score.zone_durations` |
| 锻炼记录 | HealthKit `workoutType`，来源 Apple Watch | 与 WHOOP 记录做重叠去重（重叠 ≥50% 且起始差 ≤10 分钟视为同一次，保留 Apple 记录） |
| 步行稳定性 | HealthKit `appleWalkingSteadiness` | 由 iPhone 计算，约 7 天一个样本，只作展示 |
| 高血压提示事件 | HealthKit `hypertensionEvent` | 二值事件，只加宽年龄区间，不换算 |
| 血压数值 | HealthKit `bloodPressureSystolic/Diastolic` | 仅当用户有袖带且 30 日内 ≥3 次读数 |
| 月经周期（可选） | HealthKit `menstrualFlow` | 仅用于状态模型的周期相位项 |
| 日间 HRV（iOS 27 起 Apple 每 5 分钟采样） | HealthKit `heartRateVariabilityRMSSD`，来源 Apple Watch | 第一版**不入模**，只记录；第二版作为协变量候选 |

**删除的来源**：Apple 腕温（不戴睡永远为空）、Apple SDNN（MAPE 约 29%，LoA ±45 ms，不可作基线）、Apple 日间 RHR（不进入任何基线与年龄换算，仅作急性预警的"只确认不触发"旁证通道）、HealthKit 里 WHOOP 写入的睡眠/RHR/呼吸率/SpO2 副本（一律忽略，从 API 取）。

### 4.3 日边界（2026-09-17 改写为 WHOOP 官方周期模型）

所有"一天"以 WHOOP `cycle_id` 为键。**WHOOP 周期 = 主睡眠入睡 → 下一次主睡眠入睡；recovery 由周期首那一觉算出，属于该周期。** 依据 developer.whoop.com 三处原文（2026-09-17 核对）：Sleep 文档 "the sleep activity that **starts** a Cycle"；Recovery 文档 "The Recovery represents how recovered the user is **for** this physiological cycle"；Sleep 文档 "Naps reduce the amount of sleep needed by a member for the **next** Cycle"。

```
WHOOP 周期 N = [主睡眠 N 入睡 ─────────────────────────── 主睡眠 N+1 入睡)
                ├── 主睡眠 N ──┤├──── 白天 N（strain_N、steps_N 累积）────┤
                recovery_N 由主睡眠 N 算出，起床后 SCORED
```

- **结算对象是清晨的进行中周期**（`end == null`）：它的 recovery 是今早这份、主睡眠是昨夜那觉、strain 今天才开始累积。刚闭合的上一个周期属于前天的 recovery，不是结算对象。`/v2/cycle?limit=2` 按 `start` 取最大的一条，不看开闭（`CycleSelection.latest`）。
- **主睡眠配对**（`DayBoundary.mainSleep`）：优先按 `recovery.sleep_id` 精确配对；没有 recovery 或它指向的睡眠不在回看窗口里时，取非小睡、且 |`sleep.start` − `cycle.start`| ≤ 30 分钟里最接近的一条；都没有则当日不结算。
- **白天窗口**（`DayBoundary.daytimeWindow`，Apple 行为项的聚合区间）= [主睡眠 `end`, `cycle.end`)。周期未闭合时白天尚未结束，不聚合。
- "昨天的行为" = 上一个周期（N−1）的白天。协变量 `Strain_{t−1}` 取上一行的 strain（第 5.3 节）。
- 跨时区用 `timezone_offset`。日历锚点：夜间特征用 `cycle.start`（入睡时刻），白天特征用主睡眠 `end`（起床时刻）。

### 4.4 回退规则

- 夜间来源缺失（WHOOP 未记录、PENDING、UNSCORABLE）：当天不结算状态相关内容，组件显示占位；行为项照常结算并标"部分"。
- 白天来源缺失（上一周期白天窗口 [主睡眠 end, cycle.end) 内有 Apple Watch 心率样本的 5 分钟桶 <120 个，约 <10 小时佩戴；桶聚合见 4.5，阶段 2 计划 R-16-1）：日间维度缺失不插值；步数自动回退 iPhone（HealthKit 已合并）。「读不到」（HealthKit 未授权、没有 Apple Watch 来源、查询失败）与「算不出昨天的白天窗」（没有上一周期、配不到它的主睡眠）与「佩戴不足」分开：前两者当日仍标"部分"并各落一条 `degraded` 事件写明原因（key 不同），后者只是数据、不落事件。
- 每周做一次跨源一致性检查：28 日窗内 Apple 日间 RHR 均值减 WHOOP 睡眠 RHR 均值应落在 [0, +10] bpm；连续 14 天越界则标记"设备不一致"，抑制 RHR 相关通知。
- 引导用户在 WHOOP app 的 Apple Health 权限里关闭"步数"与"锻炼"写入，避免 HealthKit 里重复计数。首次运行检测 HealthKit 中是否存在 `com.whoop.iphone` 来源的 `stepCount` 样本，存在则在长期页提示。

### 4.5 平台事实（2026-09-12 核实）

- Apple Watch Series 12 出厂即 watchOS 27，不能运行 watchOS 26，配对 iPhone 需 iOS 27。部署目标因此为 iOS 27 / watchOS 27，不保留 iOS 26 路径。
- `heartRateVariabilityRMSSD` 是 iOS 27 新增的正式标识符，但 Apple 未文档化其采样频率、是否自动产生、是否对应"Recovery HRV"。Recovery HRV、overall HRV、Readiness、Health Age 都是应用层功能，HealthKit 无对应类型。第一版不用 Apple HRV 建基线。
- Series 12 后台心率每 5 秒一次，可能每天约 1.7 万条样本；所有日间心率派生量用 `HKStatisticsCollectionQuery` 按 5 分钟桶聚合，不用 `HKSampleQuery` 全量拉取。
- iOS 27 新授权流允许用户只授予"有限历史"或"完整历史"。引导页请求完整历史；检测到有限历史时延长冷启动。
- `hypertensionEvent` 要求 iOS 26.2+，事件型，不含数值。
- `HKStatisticsQuery` 默认按 Apple 私有算法合并多来源重叠样本，且受用户在健康 app 里的数据源排序影响，不能依赖它剔除 WHOOP 的整批写入；本设计一律显式带来源谓词。启动时用 `HKSourceQuery` 逐类型枚举来源并缓存。
- WHOOP app 写入 Apple Health 的来源 bundle id 为 `com.whoop.iphone`；写入内容：睡眠（asleep/awake 两态）、每日一条 RHR、呼吸率、SpO2、锻炼、仅锻炼与睡眠时段的心率、步数（24 小时整批倾倒）。不写 HRV、Recovery、Strain、皮温。写入发生在 WHOOP 云端打分之后，依赖 WHOOP app 后台运行。

---

## 5. 个体化状态模型（原 D2）

### 5.1 结构

每个特征一个**折扣动态线性模型**（West & Harrison），全部特征共用一个泛型 `DiscountDLM`（状态维 ≤6）：

- 生理特征（ln rMSSD、睡眠 RHR、呼吸率、皮温、SpO2、VO2 max、步速）：**局部水平 + 回归项**，不含周内季节项。夜间 HRV 存在周内周期没有发表证据，6 个季节状态只会稀释后验。
- 行为特征（步数、站立、入睡时刻）：局部水平 + 工作日/非工作日二值项。
- 女性用户且 HealthKit 有月经记录：加 2 阶 Fourier 周期项，周期取用户实际中位周期长度（默认 28 天）。无记录则不加，方法页注明该未建模来源。黄体期 RHR +2.7–3.9 bpm、皮温 +0.5 °C，不建模会每月误报一次。

折扣因子：δ_level = 0.97（12 周后在 0.95–0.98 网格按一步预测对数似然重选），δ_regression = 0.995，δ_dummy = 0.99，观测方差折扣 0.98。观测方差用共轭 inverse-gamma 在线估计，一步预测分布为 Student-t。**观测更新采用重尾稳健形式**（Student-t，ν ≈ 4，等价于对 |标准化残差| > 2 的观测自动降权），因为饮酒、晚睡、大强度训练造成的单夜偏离与急性阈值同量级，高斯更新会把水平拉偏。缺失日跳过更新、后验等于先验、保留日历索引。标准化残差裁剪在 ±3。

### 5.2 被动上下文标签（不需要用户记录任何东西）

每个 cycle 结算时先打标签，标签由下游各层共用：

| 标签 | 判定（全部来自 API 字段） | 持续 | 对模型的影响 |
|---|---|---|---|
| TRAVEL | `cycle.timezone_offset` 相对前一 cycle 变化 ≥2 小时 | 东向每时区 1 天、西向每时区 0.5 天，上限 7 天 | 不更新水平与 β；该夜观测保留但不入滤波 |
| TRAINING | `Strain_{t−1}` ≥ 个人 90 分位 | 当夜与次夜（高强度后副交感恢复 ≥48 h） | 只允许更新 β1，不更新水平 |
| LATE | `sleep.start` 晚于 28 日中位入睡时刻 ≥60 分钟 | 当夜 | 正常更新；供急性层调阈值 |
| WEEKEND | 周五、周六夜及公共假日 | 当夜 | 正常更新；供急性层调阈值 |
| EXOGENOUS | 第 7.1 节规则 R1 判定的单夜外源扰动 | 当夜 | HRV/RHR 观测视为缺失，不更新 β；睡眠字段照常记录 |
| TRANSIENT_IMMUNE | 第 7.1 节规则 R3 事后改标（疫苗类） | 该簇 | 不进长期层、不更新 β |

### 5.3 协变量（仅 HRV 与睡眠 RHR 模型）

```
ln rMSSD_t = level_t + β1·z(Strain_{t−1}) + β2·z(TST_t) + β3·bedtimeShift_t + ε_t
RHR_sleep_t = level_t + β1'·z(Strain_{t−1}) + β2'·z(TST_t) + β3'·bedtimeShift_t + ε_t
```

- Strain 与 TST 先做 60 日个体 z 化再入模；bedtimeShift 单位为小时（相对 28 日中位入睡时刻，带符号）。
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
- 比较量 = 7 日滚动 ln rMSSD 均值；7 日窗内有效夜 ≥3 才评估（前 8 周 ≥5）。
- 日级触发保留 Kiviniemi 2007：单夜 ln rMSSD < 10 日均值 − 1 SD，或连续 2 天下降。
- 带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签的夜不参与带的判定。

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

| 其他特征 | 先验中心 | 先验 SD | 来源 |
|---|---|---|---|
| 睡眠 RHR | 前 7 夜中位数 | 5 bpm | WHOOP 与 Apple Vitals 都用 7 夜 |
| VO2 max | 前 3 次合格估计的均值 | 5.7 mL/kg/min | Nes 2011 SEE；HUNT 只提供年龄斜率 −0.35/年 |
| 步速 | 前 4 周均值 | 0.25 m/s | Studenski 人群与测量域不匹配，不用作先验 |
| 呼吸率 | 前 14 夜中位数 | 1.0 rpm | Miller 2020 |

**观测噪声初值**（WHOOP 5.0/MG 尚无同行评审验证，取比 4.0 数据略保守的值，≥30 个 SCORED 夜后用一阶差分方差的一半在线重估）：ln rMSSD 0.15；睡眠 RHR 2.0 bpm；呼吸率 1.0 rpm；皮温 0.3 °C；TST 33 min；VO2 max 1.2；步速 0.08 m/s。慢波睡眠 <30 分钟的夜，该夜 HRV 观测噪声方差 ×4（WHOOP HRV 向最后一段慢波睡眠加权，SWS 极短时算法退化）。

### 5.7 样本质量

- `score_state == SCORED` 才入模；`updated_at` 变化即回滚并重放该夜（用户编辑睡眠会触发 WHOOP 重算）。
- `user_calibrating == true` 的夜：HRV/RHR 是真实测量，仍入滤波但观测噪声方差 ×4；不进入任何检测器；`recovery_score` 本身在任何地方都不使用。
- 检测到 WHOOP 硬件更换（`body measurement` 或设备型号变化，或 HRV 水平突变）：水平项过程噪声临时 ×10 持续 14 天，让基线快速重估而不丢历史。
- 连续缺失 >14 天重置检测器统计量；>60 天重新进入冷启动。

---

## 6. 基准年龄与微生命（原 D3、D4）

### 6.1 结构：一层年龄 + 一层微生命

原设计的"今日等效年龄"被删除。理由：把终身习惯暴露的风险比套到单日行为上是方法学越界（Spiegelhalter 2012 原文限制条款）；截面年龄斜率与死亡风险换算给出的年数相差约 7 倍，两个尺子不能相加；行业里唯一日更的年龄指标是投诉最集中的。

- **基准年龄**：慢指标，风险等效年龄框架，每周一更新，UI 冻结到下次更新。
- **微生命**：昨日行为项，日更，是唯一的日更数字。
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

### 6.3 基准年龄 HR 表

| 指标 | 每单位 HR | 换算（b = 0.09） | w | r（区间） | 参照点 | 来源与限制 |
|---|---|---|---|---|---|---|
| VO2 max | 每 +1 MET 0.87（CI 0.84–0.90） | −1.5 岁/MET | 0.6 | 0.90（0.85–1.0） | HUNT 同龄同性别常模（Loe 2013） | Kodama 2009。Apple 估计系统低估约 6 mL/kg/min：绝对值定位需用户输入一次实验室或跑步测试值做偏置校准，否则显示 ±2.6 岁偏置区间；主要使用个体内 60 日均值相对首 8 周基线的变化量 |
| 睡眠 RHR | 每 +10 bpm 1.12 | +1.3 岁 | 0.6 | 0.75（0.65–1.0） | 60 bpm（男）/ 64 bpm（女） | Zhang 2016 全因 1.09 与 Johansen 2013 夜间 HR 1.17 的几何中值；方法页注明"夜间 HR 口径" |
| 睡眠规律性 SRI | 每 +10 分 0.87 | −1.5 岁 | 0.5 | 0.85（0.80–0.90） | 80 | Windred 2024 五分位线性化；按 7 天窗定义计算（≥5 有效日）后 4 周平滑；截断 [60, 95]；单队列、62 岁人群 |
| 步速 | 每 +0.1 m/s 0.88 | −1.4 岁 | <50 岁 0（只展示趋势）；50–64 岁 0.3；≥65 岁 0.5 | 0.55（0.50–0.70） | 1.3 m/s | Studenski 2011，≥65 岁临床步速；样本 ≥4 周；截断 [0.8, 1.6] m/s；由 iPhone 而非手表产生 |
| 血压 | SBP 每 +20 mmHg ≈1.4 | +3.7 岁 | 0.5 | 1.0 | 120 mmHg | 由 Lewington 2002 血管死亡推断，低置信；仅袖带数据；≥60 岁再乘 0.75 |
| 高血压提示事件 | — | 区间上界 +2 岁 | — | — | — | 不改中心值；同时触发一次"建议测血压"提示 |

不进入年龄：爬楼速度、步行稳定性、站立小时、HRV（第二版候选：60 日 HRV 均值落入人群最低五分位时以 UK Biobank HR 1.16 为上限加入，最多 +1.7 岁）。

### 6.4 显示规则

- 主数字为 Δ（比实际年龄 ±N）；格式"比实际 −3 岁 (35–39)"。
- 区间 = 各 HR 的 95% CI 代入 ⊕ r 的低/高集合 ⊕ b ∈ [0.085, 0.10] ⊕ 卡尔曼后验 ±1.96 SD ⊕ 传感器系统偏置的联合范围，典型 ±2–3 岁。用数值区间而不是口头模糊（van der Bles 2020：数值区间不损害信任，口头模糊才损害）。长期页把三个主要来源（HR 置信区间、指标重叠、Gompertz 斜率）分别标出。
- 整数滞后：后验均值越过 x.5 边界且连续 2 次周更仍在同侧，或累计变化 > 该指标 MDC95，才改显示整数。
- 冷启动显示"校准中"徽章而不是宽区间，解除条件：VO2 max ≥3 次合格估计、夜间 RHR/HRV ≥21 晚、SRI ≥4 个有效周、步速 ≥4 周。
- VO2 max 超过 4 周无合格样本时该项贡献标灰。
- "今日分解"条形图按折扣后贡献显示，指标旁小字注明"与 VO2 max 部分重叠"之类的说明。

### 6.5 状态项（只调区间与状态档）

- HRV：z = d_t / 0.15（ln 尺度），裁剪到 ±0.5 ln；斜率 2.5 岁/ln 单位，上限 ±1.25 岁。依据是一般人群、校正 RHR 后的 UK Biobank 结果（15 秒 RMSSD 最低五分位全因死亡 HR 1.16 → 1.5–1.75 岁），不用 Jarczok 2022 的 1.56（混合临床人群、未校正 RHR、长期暴露）。
- 睡眠 RHR：偏离每 +5 bpm +0.55 岁（Zhang/Aune 的一半强度）；与 HRV 偏离正交化，第二项乘 √(1−ρ²)，ρ = 0.5（RHR–rMSSD r 0.39–0.67）。
- 合并后硬截断 ±1.5 岁，再乘卡尔曼增益（噪声大时自动趋 0），权重 0.25，只影响区间与方向提示。
- 带 EXOGENOUS / TRAINING / TRANSIENT_IMMUNE 标签的夜状态项置零；TRAVEL 期间状态项不评估。
- 四档状态文字（参考 Apple Readiness 的 Recover / Pace Yourself / Ready / Go For It）：由 7 日滚动 ln rMSSD 相对 SWC 带的位置与急性层状态决定；急性层 R2 激活时固定为最低档，第三行显示"像是在生病，先休息"。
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

- 单日硬截断 ±5 微生命（Spiegelhalter 表中日常行为量级 ±1 到 ±4，吸烟 −10）。
- 显示粒度 0.5 微生命（15 分钟）。
- 状态项对微生命贡献为 0。
- 带标签的日子：EXOGENOUS / TRAINING / TRANSIENT_IMMUNE 日行为项照常结算；TRAVEL 日整体记为"不可评估"，不计入 28 天滚动均值（不记负、不补零）；急性层 R2 激活日行为项照常结算但组件第三行显示"像是在生病，先休息"。

**聚合**：不做月度求和（Σ f(x_day) ≠ 30·f(mean x)，且"本月少活 10 小时"是用户必然产生的错误读法）。改为 **28 天滚动均值**（微生命/天）及其对偶表述"若每天都像这 28 天，相当于同龄人中 ≈ ±X 岁"，等价于 WHOOP Pace of Aging 的 30 天窗。长期页可显示按周求和的柱状图，但标注"人群终身平均换算，非实际损失或获得的寿命"。冷启动前 6 周不显示滚动均值。

**结算**：按 `cycle_id` 幂等结算，触发源按第 11.4 节四级触发取最早可用者。`PENDING_SCORE` 时行为项照常结算并标"部分"、状态项留空，组件第三行显示"等待 WHOOP 打分"；重试截止（14:00）后转为临时结算（第 11.4 节），SCORED 出现后覆盖。`UNSCORABLE` 只结算行为项并标注。`updated_at` 变化触发重算，重算差值 ≥0.5 微生命时长期页标"已修正"。

---

## 7. 变化检测与通知（原 D5）

设计原则：**分层、可校准、有全局误报预算**。原设计的"三个独立检测器 + 按条数计预算"被推翻，理由有三：Mishra 2020 的 CUSUM 只对单变量 RHR 且用 1 小时分辨率的 28 天窗（约 670 个点）估零分布，本项目每天只有 1 个夜间点，多变量 CUSUM 的 ARL 表对 h 极敏感且无可穿戴验证；文献里最成熟的可穿戴急性检测器在真实生活中的无意义报警率是每 3–4 个月一次（Mishra 健康期 0.29 次/30 天，Alavi 日级特异度 86.9%），ARL0 = 180 天在真实生活中不可达；BOCPD 假设突变与段内独立，而健康人慢指标的变化是渐进的，它对"变好"几乎永远不触发，对缓慢变坏会产生一串低后验假变点。

### 7.1 急性层（单侧，只看恶化）

**为什么要区分外源扰动**：饮酒 1 杯即 RHR +2.4–2.8 bpm、HRV −3.3–3.8 ms（WHOOP 4.0 五百万人日）；晚睡 1 小时 RHR +1.1 bpm；大强度训练当夜 rMSSD 可降 13–45%；疫苗第 1 夜 RHR/呼吸率/皮温同向升高。这些幅度与感染早期同量级，且 API 只给整夜汇总值，前半夜集中偏离、REM 延迟等夜内特征都不可得。能被动区分的只有三件事：**呼吸率**（饮酒不升、感染必升、健康人夜间 SD 仅 0.51 rpm）、**持续性**（饮酒典型为单夜、次夜回带；感染簇平均 6.2 天，非感染簇 3.5 天）、**时区偏移**（API 里唯一确定性的外源标签）。

**基线**：滞后稳健基线，不用 DLM 残差。取第 t−21 至 t−7 夜共 15 夜（闭区间 t−21…t−7）的中位数与 MAD（Miller 2020 的做法，刻意滞后以免基线被发病早期抬升吸收）：

```
z_t = (x_t − median(x_{t−21..t−7})) / (1.4826 × MAD 同窗)
```

四通道：睡眠 RHR↑、呼吸率↑、皮温↑（先做 60 日去趋势）、ln rMSSD↓。最少有效夜 10（2026-09-17 R-1-3：原 14 在 15 个下标里要求 ≥14 有效，按可穿戴常见的 10% 缺失率约 45% 的日子基线不可用；改 10 后不可用率 <0.3%）。个人典型范围 = 中位数 ± 2 × MAD（近似 Alavi 2022 的 +3 bpm）。

**规则集（全部只用 recovery / sleep / cycle 汇总字段）**

- **R0 上下文调阈**：当夜带 TRAVEL / TRAINING / LATE / WEEKEND 标签时，确认层阈值 h × 1.5，且当夜不允许单独触发。
- **R1 单夜外源判定**（不通知、不更新 β、状态项置零）：RHR_z ≥ 2 或 rMSSD_z ≤ −2，但 RR_z < 1.5 且 皮温_z < 1.5，且（REM 时长下降、或总睡眠缩短、或 SpO2 下降 ≥0.5 点）之一成立；若次夜 RHR 回到 < 基线 + 2 bpm，则关闭并打 EXOGENOUS 标签。
- **R2 疑似疾病候选**（触发层）：RHR ≥ 基线 + 4 bpm（Alavi 2022 阈值）或 RHR_z ≥ 2 **连续 ≥2 夜**，且 RR_z ≥ 2（≈ +1.0 rpm）或 皮温_z ≥ 2 至少 1 夜同向。若 REM 显著减少而呼吸率与皮温均正常，退回 R1。
- **确认层**：单变量单边 CUSUM，主通道 = 睡眠 RHR，k = 0.5（针对约 1 SD ≈ 2.5–3 bpm 的漂移）；iid 理论 h ≈ 3.0 只作起点（Siegmund 近似，k = 0.5、ARL0 = 120 → h ≈ 3.0；原 3.4 对应 ARL0 ≈ 181，是 180 天的旧目标，2026-09-17 R-9-2），最终 h 由设备端 10⁴ 条 AR(1) 模拟校准（φ 用用户自身残差估计，健康人夜间 RHR 残差 φ 常在 0.3–0.6），目标 ARL0 = **120 天**，校准在剔除 R0/R1 标记夜后的残差上做。取 120 而非 180 是诚实地承认每年约 3 次无意义报警。CUSUM 统计量 > 0 期间冻结第 5 节 DLM 的水平更新。缺失 >14 天重置基线。
- **R3 短暂免疫撤销**：R2 推送后若第 3–4 夜全部通道回到带内（疫苗反应 4 夜内回基线），把该簇改标 TRANSIENT_IMMUNE，不进长期层、不更新 β，通知历史改写为"短暂扰动，已恢复"。代价是真正的轻症感染也会被撤销，方法页写明。
- **R4 热夜**：皮温_z ≥ 2 且 RHR↑ / HRV↓ 但 RR_z < 1 时不视为发热（卧室 >24 °C 即可产生同样组合），只记录不通知。

**推送规则**：R2 候选当夜为黄（只记录、写组件第三行），确认层越阈且次夜仍越阈为红（推送）。红色后同一事件 7 天内最多再报 1 次升级。预期表现（间接推算，非直接验证）：对感染灵敏度约 70–80%，单夜饮酒/晚睡/训练几乎全部过滤，残余误报主要来自连续多夜饮酒、假期、旅行与疫苗，其中旅行由 TRAVEL 标签剔除、疫苗由 R3 事后撤销。

**文案**：按 Apple 做法列出良性原因（饮酒、旅行、大强度训练、疫苗、月经周期、卧室过热），明示非医疗判断。与 WHOOP Health Monitor 去重：设置里提供"急性预警交给 WHOOP，本 app 只看长期"开关。

**女性用户**：若 HealthKit 有月经记录，第 5 节的周期相位项必须启用；皮温通道典型范围下限放宽到 ±0.3 °C。

### 7.2 长期层（双向，第一版不用 BOCPD）

- 对象：各慢指标（VO2 max、步速、睡眠 RHR、SRI、血压）的第 5 节 DLM 加**局部线性趋势**状态。
- 节奏：**每 4 周结算一次**，检验过去 8 周的累计变化，不做每日滚动检验。
- 判定：累计变化的 90% 可信区间不含 0，且 |Δ| > max(MDC95_week, MCID)。MDC95_week = 2.77 × SEM_single / √n_week（周有效样本 ≥4）。
- MCID：VO2 max 1.0 mL/kg/min；步速 0.05 m/s（Perera 2006 小有意义变化）；夜间 RHR 2 bpm；SRI 5 分；SBP 5 mmHg。
- 双向：好转与恶化都记入"变化收件箱"并进周报；恶化可进周报的显著位置。
- 启用时间：第 27 周起（8 周基线 + 4 个月度窗）。
- BOCPD 留到第二版：≥26 周数据后，λ = 52 周，β0 由用户前 8 周经验方差估计，触发 P(run length ≤ 8 周) > 0.8，且先在回放数据上验证一年内假变点 ≤1。

### 7.3 行为层（不推送）

- 用**非重叠的日历周均值**（不用 7 日滚动窗，重叠窗口序列强自相关）。
- 斜率检验窗口 ≥4 个独立周，P(slope < 0) > 0.95，且累计变化同时 > 统计 MDC 与实际意义阈：步数 −1,000 步/日；睡眠中点 SD +30 分钟（替代原"入睡时间方差"，7 点样本方差的相对标准误约 58%，无法支撑任何后验）。
- 模型含星期与月份效应。
- 只供动作引擎与长期页；急性红色后 14 天内屏蔽。启用时间第 9 周起。

### 7.4 全局误报预算与推送通道

- 预算按**误报率**定义而非条数：整个体系"无意义通知 ≤1 次/月"的期望上限，按层分配：急性 ≤3/年、长期 ≤2/年、行为 ≤4/年（行为层不推送，只计入周报）。用冷启动数据回放 + 注入式阶跃测试验证；上线后长期页允许用户给每条通知标注"有用 / 无关"，滚动估计实际 PPV，PPV < 50% 的检测器自动收紧阈值。
- 推送规则：急性红色 ≤1 条/日且豁免周预算；长期与行为事件**不单独推送**，合并为每周一条"周报"通知（固定星期日晚）。因此实际推送 = 急性随时 + 周报 1 条/周。组件永不推送。
- 所有本地通知只由主 app 调度；后台拉取把事件写入 SwiftData"变化收件箱"，主 app 下次运行或后台任务内再调度。app 前台时改为 in-app 横幅。
- 每条通知四要素：变了什么、有多确定（"连续 N 晚"或"8 周累计"）、最可能的原因（协变量或常见外因）、一件事。文案不出现"疾病 / 风险 / 死亡"，不出现 ARL、后验等统计术语。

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

1. 第 7 节任一检测器触发。急性触发日**强制走空动作或"别上强度"分支**，禁止步数与有氧类动作（感染期应降负荷，ESC 运动心脏病学指南）。
2. 昨日行为项等效年龄偏移 ≥ +1.5 岁且连续 2 天（只用行为项，不含状态项）。
3. 微生命 7 日滚动均值 < 个人 60 日中位数 − 1.0 微生命（相对个人参照，避免常开）。

派生触发的健康期触发率目标 ≤1 次/30 天，用用户自身前 60 天数据回放校准。

**禁忌**
- 带 EXOGENOUS / TRAVEL / TRAINING / TRANSIENT_IMMUNE 标签的日子不计入触发 2、3 的计数（计数器暂停而非清零）。一次周末聚会加一次大强度训练不应在 3 天内凑齐触发条件。
- 急性层 R2 激活期间，动作集合限定为 {D, E}，禁用 A 与 W。
- TRAVEL 期间：动作 B 的 X 按目的地时区的个人中位入睡时刻计算；不给动作 C（旅行期 β2 不可信）。

### 8.2 动作库 v1（4 条日动作 + 1 条空动作 + 1 条周动作）

| 编号 | 动作 | 候选条件 | 参数 | 采纳信号（被动） |
|---|---|---|---|---|
| A | 今天走 N 分钟 | 步数行为漂移或触发 2/3 | N = clamp(round_up_5(达标缺口 / 100 步·min⁻¹), 15, 45)；冷启动无个人 β 时 N = 25；目标步数取 8,000（<60 岁）/ 6,000（≥60 岁） | 当日 12:00–20:00 步数 ≥ 昨日同时段 + N × 100 |
| B | 今晚 X 点前躺下 | 昨夜入睡偏离 60 日中位数 >60 分钟 | X = 60 日睡眠中点中位数 − 个人中位 TST/2 + 30 分钟，粒度 30 分钟；目标是规律性，不是"残差最好的时段" | WHOOP 入睡时刻早于 X + 15 分钟 |
| C | 今晚多睡 M 分钟 | WHOOP `sleep_needed` − 昨夜 TST ≥ 30 分钟 | M = clamp(sleep_needed − TST, 30, 90)；直接用 WHOOP 的个体化睡眠需求，不由 β2 反演 | 睡眠时长 ≥ 昨夜 + 0.6 M |
| D | 今天别上强度 | 7 日滚动 ln rMSSD 跌出 SWC 下带，或 Kiviniemi 日级触发，或急性黄色以上 | 硬约束（Javaloyes 2019）：连续中高强度日 ≤2，连续完全休息日 ≤2 | 当日 Apple 锻炼 `zoneGroupsByType[heartRate]` 中 zone 1–2 时长占比 ≥70% 且 zone 4–5 <5 分钟；无 Apple 锻炼时回退 WHOOP `zone_durations`；无任何锻炼记录视为采纳 |
| E | 这样保持（空动作） | 好转日、急性日默认 | 巩固型措辞，如"昨晚睡够了，今天照旧" | — |
| W | 本周补一次户外有氧 | VO2 max 或步速长期变点向下；或 VO2 max 超 4 周无样本 | 每周一投放到长期页与中号组件的周槽位；要求户外走/跑 ≥20 分钟、含 15–20 分钟高于 Zone 4 的成分（仅 Zone 2 不足以提升 VO2 max） | 7 日内 ≥1 次符合条件的锻炼（同时产生 VO2 max 观测） |

**删除**："每小时站起来"（HeartSteps 中抗久坐类泛化建议全程无效，且与系统 Stand Reminders 重复）；"X 取次日 HRV 残差最好的入睡时段"（循环论证）；"M 由 β2 推算"（β2 接近 0 时发散）。

### 8.3 选择规则

- 第一层：按触发源确定性映射（急性 → D 或 E；步数漂移 → A；入睡偏离 → B；睡眠不足 → C；HRV 带外 → D；VO2 max/步速变点 → W）。
- 第二层：同一触发源对应多条候选时由第 9 节的随机化决定显示与否；不再用人群风险比排序。人群 HR 只作长期页解释。
- 反习惯化：同一动作连续 ≤2 天，14 天内 ≤5 次，每条动作 ≥2 种等价措辞轮换。
- 可接受性门控：只在结算后至当日 12:00 写入组件第三行；晚间动作（B、C）由组件 timeline 在 20:00 再渲染一次，不推送。
- 每天最多一条日动作（含 E）；周动作每周最多一条。

### 8.4 冷启动

- 0–6 周：只有 E 与急性分支。
- 6–12 周：开放 A、B、C。
- D：HRV 基线 ≥3 周（约 19 有效夜）后开放。
- W：第 12 周起由"VO2 max 超 4 周无合格样本"触发；第 27 周起可由长期层变化触发。

### 8.5 文案

收益框架、具体可完成、一次性；≤20 汉字；禁用"应该 / 必须 / 风险 / 死亡 / 疾病 / 你的年龄增加了"。示例："今天走 25 分钟，够了""今晚 23:00 前躺下""今晚多睡 40 分钟""今天别上强度""昨晚睡够了，今天照旧"。

---

## 9. 个人随机化实验（原 D7）

### 9.1 为什么保留随机化

第 8 节的触发条件本质是极端值筛选，触发后的"次日好转"完全可由均值回归解释（Barnett 2005）。随机化是唯一能抵消它的手段。但原设计把为 N ≈ 40–200 人设计的 MRT + bandit 搬到 N = 1，统计上不成立：Liao 2016 的信息量 ∝ T·p(1−p)，N = 1、T = 40 时只能检出约 1 SD 的效应。因此降级为**固定概率的单人序列随机化 + 任意时刻有效推断**。

### 9.2 设计

- 合格日 I_t：由第 8.1 节的状态触发定义，只由当日状态决定，不受昨日是否显示影响；带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签或急性层 R2 激活的日子不合格。昨日显示 A_{t−1} 作为协变量入模处理 carryover。上下文标签（WEEKEND、TRAINING、LATE）作为调节变量而不只是协变量，否则"早点上床"的效应会被周五夜混淆。
- 随机化概率 p = 0.5，固定，前 12 个月不做任何结局自适应。对照臂显示**中性观察句**（如"昨晚 HRV 与你的常态一致"），不是天气句，避免对照臂自带行为暗示。
- 估计单位：3 个杠杆族（活动 = A；睡眠 = B + C；训练 = D + W），不是 6 条动作。
- 近端主结局：被动采纳信号（二值，按动作预定义，见 8.2）。
- 远端次要结局：睡眠类动作用次日 d_t（ln rMSSD 减去水平，不减协变量）；运动类动作用第 2–3 日的 7 日滚动 ln rMSSD 相对 SWC 带的位置（副交感再激活需 24–72 小时，次日 HRV 下降是正常反应）。微生命**永不**作为结局（它是采纳行为的确定函数）。
- 曝光代理：当日 06:00–12:00 内 app 前台或组件深链点击。WidgetKit 无曝光回调，主分析为 ITT，子集分析为"已暴露"。
- 逐日入库字段：I_t、实际 p_t、A_t、动作族、A_{t−1}、近端结局、远端结局窗口、曝光代理、上下文标签。
- 若用户导入了 WHOOP 导出的 journal 标签（第 11.7 节），把 Alcohol = yes 作为事后分层变量重估各族效应。
- 睡眠类动作对次日 ln rMSSD 的期望增益先验 ≤0.10 ln（夜间 rMSSD 个体日间 CV 4–13%，单次行为可达的变化在同一量级）。

### 9.3 推断

- 点估计：中心化回归 Y = g'α + (A − p)β + ε，g 含 A_{t−1}、前一日同一近端结局、星期几、曝光代理。
- 方差：Newey-West（滞后 7）或按周 moving-block bootstrap（B = 1000）。不用 GEE sandwich（它是对个体数 n 的渐近）。
- 序列监控：anytime-valid 置信序列 / e-value（Malenica 2023），α = 0.05，任意时刻可看、可停。
- 显示三态：上界 <0 → "看不出差别或可能反效果"；下界 >0 → "看起来有帮助"；否则 "还在观察 (n/60)"。每族 <60 合格日一律显示"还在观察"。不显示数值 CI，不在组件出现。
- 非平稳性：每 28 天做一次分窗检验（HeartSteps 效应在 28–29 天衰减到零）；若效应随时间衰减则报告"近 4 周"。
- 功效预期（写进方法页）：p = 0.5 时，60 合格日可检出约 0.7 SD，150 日约 0.5 SD，365 日约 0.3 SD；预计一年内只能区分"明显有效 vs 无效"。

### 9.4 第二版才做的自适应

若启用 Thompson sampling：仅在某族 ≥150 合格日后；每周更新一次后验；概率裁剪 [0.2, 0.8]；奖励只用近端结局；推断改用分批 BOLS 或自适应加权；效应指数遗忘半衰期 90 天；降权规则 Pr(β<0) > 0.9 且 CI 上界 <0.2 SD → p = 0.2，永不移除；升权上限 0.8。

### 9.5 合规

个人自用不需要伦理审查。若日后分发，需加知情同意页与 App Store 5.1.3(iii) 所需的伦理说明；WHOOP 未审核 app 也只允许 10 名会员。

---

## 10. 视觉与交互（原 D8）

### 10.1 主组件（systemSmall）

```
┌──────────────────────┐
│ 比实际 −3 岁 (35–39)  │  ← 周更基准年龄，Δ 优先；冷启动显示"校准中"
│                      │
│    ▲ +45 分钟        │  ← 日更微生命，单位写全；符号用 ▲/▼ 不用颜色
│                      │
│ 今天走 25 分钟         │  ← 动作 / 中性观察句 / 巩固句；小组件 ≤12 字
└──────────────────────┘
```

- 单位写"分钟"而不是"分"（中文里"分"在分钟与分数之间歧义）。
- 第二行数字用 `.widgetAccentable`，使 ▲/▼ 与数字在 iOS 18+ 着色主屏（accented 双色）和锁屏（单色 vibrant）下仍可读。字号：大字 34–40pt，第三行 ≥13pt，最小 11pt。
- 第一行与第三行加 `.privacySensitive()`；第二行"+45"无单位可保留。
- 数据质量降级（必须，绝不显示旧值冒充今日值）：WHOOP recovery 未 SCORED 但睡眠记录已在 → 第二行显示行为项微生命并标"部分"，第三行"等待 WHOOP 打分"；WHOOP 睡眠记录本身缺失 → 第二行"—"；Apple Watch 昨日佩戴 <10 小时 → 分解里日间项标灰，微生命标"部分"；年龄 95% 区间半宽 >3 岁 → 只显示区间不显示点值；TRAVEL 日第二行显示"旅行中"。
- 负值不用红色，不用倒计时措辞。

### 10.2 中号组件

三行之外加行为分解"步数 +30 · 睡眠 +15"（与微生命表同粒度，粒度 15 分钟），右上角显示年龄区间与四档状态文字。第三行 ≤20 字。周动作 W 在此显示。三项分解各用 `Link` 深链到对应慢指标。

### 10.3 锁屏与表盘

- 锁屏 `accessoryRectangular`：两行（Δ + 微生命）；`accessoryInline`：只放"+45 分钟"一行（该家族不支持背景）。
- **Apple Watch 表盘复杂功能推迟到 v1.1**。理由：需要独立 watchOS app target + widget extension 和 WatchConnectivity 传输，只为一个一天只变一次的数字；HIG 要求复杂功能"必要且动态"，静态内容不会被留在表盘；且 Series 12 表盘上 Apple 自家日内更新的 Readiness 已占据"动态"定位。
- v1.1 若做：家族 `accessoryCircular`（"+45"）+ `accessoryCorner`（弧线 `widgetLabel` 写 Δ）；数据经 `WCSession.transferCurrentComplicationUserInfo` 在结算后推 `{delta, ageRange, microlives, date, tier, dataQuality}`，≤2 次/日（预算 50/日，用 `remainingComplicationUserInfoTransfers` 检查）；表侧 timeline `.never`；tinted 模式下正负用符号；提供 redacted 占位。

### 10.4 刷新策略

- `Timeline(policy: .never)`，仅由结算、建议变更、20:00 晚间动作显式 `reloadTimelines`，日均 1–3 次（预算 40–70/日）。
- 写 SwiftData 后必须 `modelContext.save()` 再 reload。
- 全组件只放一个 `widgetURL`；中号组件分解若要分别深链用 `Link`。

### 10.5 长期页（深链目标）

- 基准年龄区间与 Δ 的周更曲线；五条慢指标趋势（各自标注来源设备、过去 30 天有效天数、最近更新日期，Bevel 式 Up to date ≥20/30 天 / Calibrating 1–19 / Missing 0 三态）。
- 28 天微生命滚动均值及"相当于 ≈ ±X 岁"对偶表述；按周求和柱状图带标注。
- 今日分解（行为项各自的当量与证据等级 A/B/C，可点开看 HR 与 95% CI）。
- 当前动作与其规则来源。
- 变化收件箱（通知历史、好转事件、已修正的结算）。
- "实验"区块，默认折叠，三态显示。
- "方法"页：每个系数的文献、b、收缩、保留比 r 与指标重叠说明、参照人群、RLE、Spiegelhalter 六条限制的通俗版、急性层的良性原因清单。
- 免责：仅供健康参考，非医疗器械，医疗决定请咨询医生（首启页与长期页底部各一次）。
- 开关：隐藏年龄只看微生命；急性预警交给 WHOOP；隐藏微生命只看趋势。
- 可选入口：导入 WHOOP 数据导出（`journal_entries.csv`），见第 11.7 节。
- 每条通知旁提供"有用 / 无关"标注，用于估计检测器 PPV。
- 页面上不出现 ARL、后验概率、置信序列等统计术语；只在"方法"页出现。
- 所有内容纯本地存储，不开 CloudKit；提供加密 JSON 导出作为唯一备份路径，并在方法页明示"换机需手动导入"。

### 10.6 首次启动

- WHOOP 授权（ASWebAuthenticationSession）。
- HealthKit 授权（列出的读取类型）。
- 设置：生日、性别、所在地（寿命表）、可选实验室 VO2 max 校准值。
- 引导关闭 WHOOP 对 Apple Health 的步数与锻炼写入。
- 说明冷启动时间线（第 14 节）。

---

## 11. 架构（原 D9）

### 11.1 Targets 与 Packages

```
DualVitals.xcworkspace
├── DualVitals (iOS app)                 — UI、拉取、引擎运行、结算、通知调度、OAuth
├── DualVitalsWidget (WidgetKit ext)     — 只读 DailySettlement 最新一行；不跑引擎、不调 WHOOP API
├── [v1.1] DualVitalsWatch (watchOS app) — 接收 WCSession 数据
├── [v1.1] DualVitalsWatchWidget         — 复杂功能
└── Packages/
    ├── VitalsCore        — 领域模型、DTO、日历/周期工具，全部 Sendable
    ├── WhoopClient       — OAuth、token actor、v2 端点、分页、429 处理、fixtures
    ├── HealthKitSource   — 类型清单、来源过滤、去重、后台交付、observer
    ├── ModelEngine       — DiscountDLM、滞后稳健基线、单变量 CUSUM、趋势检验、SWC 带；[v2] BOCPD
    ├── AgeEngine         — HR 表、Δ_base、区间传播、滞后、微生命换算、寿命表
    ├── ActionEngine      — 触发、动作库、选择、反习惯化、文案轮换
    ├── Experiment        — 随机化、日志、中心化回归、Newey-West、置信序列
    └── Storage           — SwiftData VersionedSchema、@ModelActor、App Group 容器、迁移、导出
```

- 计算引擎包**不依赖** SwiftData 与 HealthKit，全部公开类型 Sendable、纯值语义、确定性；输入输出都是值类型。引擎接口必须支持"从原始观测重放到任意日期"，这是检测器校准与实验事后分析的前提。
- 引擎只在主 app 进程运行。widget 进程内存硬上限 30 MB，目标 <15 MB，只读一张表。
- 状态维度 ≤6 的矩阵运算用 vDSP 或纯 Swift 写 Joseph-form 更新，不引入 Accelerate 新 LAPACK 接口。
- **存储分三层**：
  1. `rawObservation`：WHOOP / HealthKit 原样字段 + 拉取时间 + 来源 + `updated_at`。
  2. `engineState`：每特征的 (m, C, n, S) 以 `[Double]` 存，带 `engineVersion`（语义化版本）。
  3. `eventLog`（追加写、不可变）：每日 I_t、p_t、A_t、显示的动作与措辞、通知、检测器统计量摘要、曝光代理。
  另有 `DailySettlement` 表（cycle_id、sleep_id、recovery.updated_at、结算时间、微生命及其区间、年龄区间、四档状态、上下文标签、显示文案、数据质量、是否临时结算），widget 只读其最新一行；以及可选的 `JournalTag` 表（cycleStart、cycleEnd、question、answeredYes、notes，来自 WHOOP 数据导出）。
- SwiftData 从第一版就用 `ModelConfiguration(schema:, groupContainer: .identifier(...), cloudKitDatabase: .none)`，避免后期加 App Group 静默换存储路径导致数据"消失"。`VersionedSchema` + `SchemaMigrationPlan`，只允许 app 进程执行迁移。
- 严格并发：`ModelContainer` 与 `PersistentIdentifier` 跨隔离域传递；app 侧单一 `@ModelActor` 写；widget 只读。
- 备份：存储文件 `isExcludedFromBackup = true`（不让个人健康信息经 iCloud Backup 上云，规避 5.1.3(ii) 的模糊地带），加密 JSON 导出为唯一备份路径。

### 11.2 数据流

```
WHOOP API v2 ──┐
               ├─► Ingest (幂等，按 cycle_id / sleep_id / workout_id 键控，记录 updated_at)
HealthKit ─────┘         │
                         ▼
               Feature Store (SwiftData: 每日特征行 + 模型状态 (m, C, n, S) 以 [Double] 存)
                         │
        ┌────────────────┼──────────────────┐
        ▼                ▼                  ▼
   ModelEngine       AgeEngine         Experiment
   (DLM/检测器)     (年龄/微生命)      (随机化/记录)
        │                │                  │
        └────────► Settlement (按 cycle 幂等) ◄┘
                         │
              ┌──────────┼──────────┐
              ▼          ▼          ▼
         WidgetKit   变化收件箱   WCSession → Watch
                     (主 app 调度通知)
```

### 11.3 WHOOP OAuth

事实（2026-09-12 逐页核实并实测）：
- WHOOP 令牌端点（授权码交换与 refresh）都要求 `client_secret`；官方原话 secret "should only be used server side and should never be exposed in a client, web, or mobile application"；文档与 changelog 全文无 PKCE。检索中出现的"WHOOP 支持 PKCE"实为 Whop（电商平台）文档混入。
- WHOOP 的 OAuth 服务是 ORY Hydra。`GET /oauth/.well-known/openid-configuration` 显示 `token_endpoint_auth_methods_supported` 含 `none`，即服务器层能承载公共客户端，但是否对某个 client 启用取决于 WHOOP 注册时的设置。无凭证探测无 secret 的交换与 refresh 均返回 401 `invalid_client`，该错误把"未知客户端"与"不支持的认证方式"混在一起，必须用真实 client_id 重测才能裁定。
- 公开仓库中无人成功用纯 PKCE；一位 iOS 开发者在 2026-02 改为纯 PKCE 后 51 分钟内回滚并注明"WHOOP requires client_secret for refresh"。

**第一版方案：secret 不进二进制，PKCE 并行。** 用户（即开发者）在设置页粘贴一次 `client_id` / `client_secret`，存 Keychain（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`，App Group access group）；代码库与 IPA 不含 secret。交换与 refresh 都带 secret，同时附 S256 `code_verifier`（无害）。并行动作：在 WHOOP Developer Dashboard 提交 Open Request 请求把 client 改为 `token_endpoint_auth_method = none`；一旦实机测试（第 18 节）证明无 secret 交换返回 200，secret 字段改为可选并移除粘贴 UI。这在 n = 1 的个人使用下可接受，本文档记录它与 WHOOP 文档的冲突。

- 授权：`ASWebAuthenticationSession` + `Callback.customScheme`（如 `dualvitals://whoop/callback`，WHOOP 接受自定义 scheme）+ 8 字符随机 `state` + `prefersEphemeralWebBrowserSession`。
- Scopes：`read:recovery read:cycles read:sleep read:workout read:profile read:body_measurement offline`。
- Token：`expires_in` ≈ 3600 s；只在拉取前按需刷新，剩余 <10 分钟时主动刷新；不做定时刷新（app 不常驻）。刷新时旧 access / refresh token 立即失效且并发刷新只有第一个成功，因此**只有主 app 进程内的单一 actor 可调用令牌端点**，串行化、单飞；widget 永不刷新 token、永不调用 WHOOP API。刷新失败 1 次即进入 `needsReauth`（轮换后旧 refresh token 已失效，重试无意义），组件第三行显示"WHOOP 需要重新授权"。
- 速率：100 次/分、10,000 次/天；每日请求预算 ≤12 次（cycle limit=2、recovery、sleep、workout 各 1 次 + PENDING 重试 ≤4 次 × 2）。首次启动回填 90 天（limit=25/页，约 16 次请求）。日常每次触发拉 `start` = 结算对象周期（清晨的进行中周期，见 4.3）的 `start` − 48 小时（覆盖编辑重算与 nap）。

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
- 所有 observer 分支都调用 `completionHandler`，否则退避 3 次后永久停止交付。用户强杀 app 后系统不再后台唤醒，直到用户手动打开。
- 后台被唤醒时读取失败（设备锁定）静默退出，不重试。
- Watch 到 iPhone 的同步不是实时（最长约 1 小时），日结算读"昨日"即可，不依赖当天上午的 Watch 数据。
- 日间 RHR 用 `HKAnchoredObjectQuery` 订阅并处理 `deletedObjects`，只在次日 04:00 后把前一天最后一条 Apple Watch 样本入库。
- 授权时请求"完整历史"；若用户只给"有限历史"，冷启动期按可得历史长度延长并在组件标"校准中"。
- 启动时用 `HKSourceQuery` 逐类型枚举来源，把 Apple Watch（`com.apple.health.<uuid>`）、iPhone（`com.apple.Health`）、WHOOP（`com.whoop.iphone`）三类来源缓存，所有统计查询强制携带来源谓词。

### 11.6 Widget extension 约束

- `TimelineProvider.getTimeline` 非主线程，读取在 `@ModelActor` 内，只读 `DailySettlement` 最新一行。
- extension 内不能调度 `UNUserNotification`，不跑引擎，不调用网络。
- 内存目标 <15 MB（硬上限 30 MB，超限被 Jetsam 杀死并卡在占位视图）。

### 11.7 可选：导入 WHOOP 数据导出（事后标签）

WHOOP API v2 没有 journal / behaviors / annotations 端点，也没有对应 scope，changelog 无此计划；Apple Health 也不会收到 Journal。但 WHOOP app 内的 Data Export（每 24 小时一次，邮件链接 7 天有效）包含 `journal_entries.csv`，含用户全部 Journal 原始条目（饮酒、咖啡因、旅行、生病、疫苗等 yes/no）。

- 长期页提供可选入口：用户通过文件分享面板把 zip 中的 `journal_entries.csv` 交给 app，解析后存为 `JournalTag`，按 cycle 起止时间与 API 的 `cycle.id` 对齐。
- 只映射少数问题：Alcohol、Caffeine late、Travel、Sick/Ill、Vaccine。
- 用途：回溯重估第 5 节的 β 与第 7 节的误报率；生成个人化的 R1 阈值；第 9 节的事后分层。
- 纯设备端、可选、事后性，不改变每日被动流程。CSV 列头（社区常见为 Cycle start time / Cycle end time / Cycle timezone / Question text / Answered yes / Notes）需在实现前用真实导出样本核实。

---

## 12. 错误处理与降级

| 情况 | 处理 |
|---|---|
| WHOOP 401 / refresh 失败 | 标记需重新授权；组件第三行"需要重新连接 WHOOP"；不清空历史 |
| WHOOP 429 | 按 `X-RateLimit-Reset` 退避；当日不再重试 |
| WHOOP PENDING_SCORE 超时（14:00） | 临时结算：最近一次 SCORED 的状态项 + 昨日行为项，标"部分"；SCORED 出现后覆盖 |
| WHOOP UNSCORABLE | 同上，并记录为缺失夜 |
| 用户编辑睡眠（`updated_at` 变化） | 回滚该夜，重放模型更新，重算微生命，长期页标"已修正" |
| HealthKit 授权被撤销 | 日间维度缺失；组件年龄行显示"校准中"；引导重新授权 |
| 设备锁定时后台唤醒 | 静默退出 |
| 连续缺失 >14 天 | 重置检测器统计量；28 天滚动均值重新累积 |
| 连续缺失 >60 天 | 重新进入冷启动 |
| 跨源不一致 | 抑制 RHR 相关通知，长期页提示 |
| 模型状态损坏（NaN、协方差非正定） | 该特征回退到上一周快照；若无快照则重新初始化并标"校准中" |
| 时区变化 | 用 cycle 的 `timezone_offset`；跨时区日的行为项按 cycle 归属 |

---

## 13. 测试策略

- 框架：Swift Testing（`@Test / @Suite`），Domain 层目标 100%，整体 ≥75%。
- **回放测试**：用合成序列与注入式偏移（synthetic shift）验证急性层 CUSUM 在 AR(1) 残差下的 ARL0 与检出延迟、长期层 8 周累计变化检验的假阳性率、行为层斜率检验的假阳性率；用户自身冷启动 8 周数据上线前回放，确认误报率达标才开推送。
- **DLM 性质测试**：缺失日不改变后验；折扣因子 1.0 退化为静态回归；Student-t 残差在无变化时近似标准分布；CUSUM > 0 期间水平冻结生效。
- **重放确定性测试**：同一原始观测序列两次重放得到逐位相同的引擎状态与结算结果。
- **换算金标准测试**：HR 表 → 年数 → 微生命的每一步与 Spiegelhalter 2012 表值、Pang & Hanley 2021 示例对拍（如 b = 0.10 时 HR 1.3 → 2.62 岁；35 岁男 k ≈ 1.07）。
- **版本化常量回归测试**：r、R、b、各指标每 SD 边际 ln HR 固定夹具；给定全部指标处于有利 1 SD 时基准偏移落在预先计算的区间内；R⁻¹ 一致性检查与经验 r 偏差 ≤0.2。
- **上下文标签测试**：时区偏移、Strain P90、晚睡、周末的判定与持续期；R1–R4 在合成的饮酒夜、疫苗簇、感染簇、热夜序列上的分类结果。
- **幂等结算测试**：同一 cycle 重复拉取不重复结算；`updated_at` 变化触发且仅触发一次重算。
- **来源过滤测试**：HealthKit fixtures 含 WHOOP 来源样本时被正确排除；锻炼重叠去重规则。
- **随机化日志测试**：p_t、I_t、A_t 每日恰好一条；置信序列在零效应合成数据上 α 控制。
- **组件快照测试**：小/中/锁屏/表盘各家族在数据完整、部分、缺失、校准中四种状态下的渲染。
- **WHOOP client 测试**：录制的 v2 JSON fixtures（含三种 score_state）；token 刷新并发只成功一次。

---

## 14. 冷启动时间线（汇总）

| 时间 | 可见 | 不可见 |
|---|---|---|
| 第 1–4 周 | 组件显示"校准中"；行为项微生命从第 1 天起可见 | 状态项、检测、动作、滚动均值、任何推送 |
| 第 4 周（WHOOP 校准期已过） | SWC 带初版 | — |
| 第 5–8 周 | 急性 R1/R2 判定（只写组件第三行，R2 需呼吸率或皮温同向） | 推送 |
| 第 6 周 | 微生命 28 天滚动均值；动作 A/B/C；派生触发 | — |
| 第 9 周（≥56 夜） | 急性确认层 CUSUM 可推送；行为层启用 | — |
| HRV ≥21 夜、VO2 max ≥3 次、SRI ≥4 周、步速 ≥4 周 | 基准年龄解除"校准中" | — |
| 第 12 周 | 折扣因子重选；周动作 W 候选 | — |
| 第 90 夜 | 个人 β 可进入动作参数 | — |
| 第 27 周 | 长期层启用，进周报 | — |
| 每族 ≥60 合格日 | 实验三态显示 | — |
| 第 12 个月 | 可评估是否启用自适应随机化；可评估 BOCPD | — |

---

## 15. 参数总表

| 参数 | 值 | 依据 | 置信 |
|---|---|---|---|
| Gompertz b | 0.09/年，敏感性 [0.085, 0.10] | 死亡率年增 8–10%；Spiegelhalter/WHOOP 0.10，PhenoAge 0.0917 | 高 |
| 收缩 s(age) | <45: 1.0；45–54: 0.9；55–64: 0.8；≥65: 0.7 | Pang & Hanley 2021 | 高 |
| 保留比 r | VO2 max 0.90；RHR 0.75；步数 0.50；SRI 0.85；步速 0.55（低/高集合见 6.3） | Cooper Center；Copenhagen Male；ACLS；Windred/Cribb；Maturitas 2019 | 中 |
| 相关矩阵 R | 见 6.2，只作引擎一致性检查 | 文献相关系数拼接 | 低 |
| 总偏移截断 | ±10 岁 | 产品判断 | 中 |
| VO2 max HR | 0.87/MET，w 0.6，r 0.90 | Kodama 2009 | 高 |
| 睡眠 RHR HR | 1.12/10 bpm，w 0.6，r 0.75 | Zhang 2016 × Johansen 2013 几何中值 | 中 |
| SRI HR | 0.87/10 分，w 0.5，r 0.85，参照 80 | Windred 2024 | 中 |
| 步速 HR | 0.88/0.1 m/s；w：<50 岁 0、50–64 岁 0.3、≥65 岁 0.5；r 0.55 | Studenski 2011 | 中 |
| 血压 HR | 1.4/20 mmHg，w 0.5，仅袖带 | Lewington 2002 推断 | 低 |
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
| 上下文标签 | TRAVEL ≥2 h（东 1 天/时区、西 0.5，上限 7）；TRAINING Strain ≥ P90（2 夜）；LATE ≥60 min；WEEKEND 周五六 | 旅行综述；Stanley 2013；npj 2020 | 中 |
| SWC | 0.5 × SD(每日 ln rMSSD, 4 周基线)，下限 0.06 | Vesterinen 2016；Javaloyes 2019；Bellenger 2021 | 高 |
| 7 日窗有效夜 | ≥3（前 8 周 ≥5） | Plews 2014 | 高 |
| 观测噪声初值 | ln rMSSD 0.15；RHR 2.0；RR 1.0；皮温 0.3；TST 33 min；VO2 1.2；步速 0.08；≥30 夜后在线重估 | Dial 2025（4.0）保守上调；5.0/MG 无验证 | 中 |
| 急性基线窗 | t−21 至 t−7 夜，median/MAD；典型范围 ±2 MAD | Miller 2020；Alavi 2022 | 高 |
| 急性 R1（外源单夜） | RHR_z ≥2 或 rMSSD_z ≤−2，RR_z <1.5 且皮温_z <1.5，且 REM/TST/SpO2 之一下降；次夜回 < 基线 +2 bpm | WHOOP 2026 饮酒；SLEEP 2021 | 中 |
| 急性 R2（候选） | RHR ≥ 基线 +4 bpm 或 RHR_z ≥2 连续 ≥2 夜，且 RR_z ≥2 或皮温_z ≥2 | Alavi 2022；Miller 2020；Smarr 2020 | 高 |
| 急性确认层 CUSUM | 睡眠 RHR 单边，k 0.5，h 由 AR(1) 模拟校准到 ARL0 120 天；R0 标签下 h ×1.5 | Siegmund 1985；Mishra 健康期 0.29 次/30 天 | 中 |
| 急性 R3 / R4 | 第 3–4 夜回带内 → TRANSIENT_IMMUNE；皮温↑ 而 RR_z <1 → 热夜 | Hajduczok 2021；BMC Med 2025 | 中 |
| 长期层 | 每 4 周检验 8 周累计变化，90% CrI 不含 0 且 > max(MDC95_week, MCID) | West & Harrison 趋势 DLM | 中 |
| MDC95 单次 | VO2 3.3；步速 0.22 m/s；RHR 4.7 bpm；ln rMSSD 0.23；RR 1.4 rpm；TST 91 min | 2.77 × SEM | 中 |
| MCID | VO2 1.0；步速 0.05 m/s；RHR 2 bpm；SRI 5；SBP 5 mmHg | Perera 2006；Kodama；Alavi | 中 |
| 行为层 | 非重叠日历周，≥4 周，P(slope<0) > 0.95，步数 −1,000/日或睡眠中点 SD +30 min | 抽样分布 | 中 |
| 误报预算 | 无意义通知 ≤1/月：急性 ≤3/年、长期 ≤2/年、行为 ≤4/年 | Mishra；Alavi；alert fatigue 综述 | 中 |
| 推送通道 | 急性 ≤1/日豁免周预算；其余合并周日晚周报 1 条/周 | Bidargaddi 2018；Morrison 2017 | 中 |
| 动作 N / M / X | [15, 45] 分钟 / [30, 90] 分钟 / 30 分钟粒度 | Paluch；Miller 2020 TST 误差 | 中 |
| 反习惯化 | 连续 ≤2 天，14 天 ≤5 次，≥2 措辞 | Klasnja 2019 | 中 |
| 随机化 p | 0.5 固定 | Qian 2022；Liao 2016 | 高 |
| 实验最少合格日 | 60（三态显示）；150（可考虑自适应） | Liao 2016 n=1 推算 | 中 |
| 自适应裁剪（v2） | [0.2, 0.8]，周更 | Greenewald 2017；Oralytics | 高 |
| 组件刷新 | `.never` + 显式 reload ≤3 次/日 | WidgetKit 文档 | 高 |
| 组件文本 | 小组件第三行 ≤12 汉字；中号 ≤20；大字 34–40pt；最小 11pt | HIG；155pt 宽度推算 | 中 |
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
2. **血压项** 只有血管死亡 HR 的推断，且 Series 12 不给数值。仅袖带用户可见，标低置信。
3. **步速** 的 HR 来自 ≥65 岁临床步速，<50 岁用户只展示趋势。
4. **睡眠 RHR 的参照点**（60/64 bpm）来自 WHOOP 的 healthspan 阈值，不是人群中位数；设置页可调。
5. **Apple VO2 max 的系统偏置** 方向因人而异（高体能人群低估约 6，宽体能样本偏置仅 1.4）；无校准值时显示 ±2.6 岁偏置区间。
6. **单日微生命** 是"若每天如此"的折算，不是当日因果；Spiegelhalter 原文明确不适用于单次暴露。文案与方法页都写明。
7. **饮酒** 未记录，是最大的未观测混杂；模型的 β 称"关联"。
8. **WHOOP 5.0/MG** 尚无独立同行评审验证，现有精度数据来自 4.0。
9. **单人随机化的功效** 低；一年内只能区分"明显有效 vs 无效"，实验区块默认折叠。
10. **WHOOP recovery 从起床到 SCORED 的延迟** 无官方数据，需用自己账号记录 1–2 周校准重试间隔。
11. **WHOOP 是否接受 PKCE** 需实测。
12. **`sleepAnalysis` 后台交付的最小频率** 官方未文档化，需实机验证 `.immediate`。
13. **Natarajan 2020 的 6–7am 时段**只是睡眠尾段，整夜或慢波睡眠加权均值可能再高 0–0.10 ln（cosinor 峰值在 23:36–02:24）；先验 SD 已放宽覆盖。
14. **月经周期项** 仅在有 HealthKit 记录时建模。
15. **疫苗与感染在前 2 夜的汇总字段上不可区分**；R3 的"第 3–4 夜回落则撤销"会把真正的轻症感染也撤销，漏报代价没有数据。
16. **TRAVEL 标签的持续天数**（东向 1 天/时区、西向 0.5 天/时区）是经验法则；文献中旅行后 RHR/HRV 偏离持续时间差异极大（4 到 12 天）。
17. **饮酒对夜间呼吸率与皮温的方向**来自机制推断与清醒实验室数据，没有在 WHOOP 汇总字段上直接测过；需要用导入的 journal 标签做本地验证。
18. **没有任何以夜间可穿戴 HRV 为暴露的死亡率队列**；所有 HRV 风险比来自静息短时或 Holter 心电图，套用到 WHOOP 夜间值属于外推。

---

## 17. 分阶段路线图

每个阶段对应一个独立的实现计划。

**阶段 1：数据底座（2–3 周）**
WhoopClient（设置页粘贴 secret、Keychain、单 actor 刷新、fixtures）、HealthKitSource（来源过滤、去重、后台交付）、Storage（App Group SwiftData 三层表、VersionedSchema、幂等 ingest、updated_at 重放、加密导出）、四级触发、实机验证清单。产出：每日特征行稳定落库，可导出自检。

**阶段 2：模型与检测（2–3 周）**
DiscountDLM、滞后稳健基线、急性触发层与确认层 CUSUM、趋势 DLM 与 8 周累计变化检验、行为层斜率检验、SWC 带、回放与重放测试框架、AR(1) 模拟校准工具。产出：长期页能看到各特征水平与区间；变化收件箱；周报。

**阶段 3：年龄与微生命（1–2 周）**
AgeEngine、寿命表、区间传播、整数滞后、幂等结算、`DailySettlement`、组件（小/中/锁屏）、降级态、长期页方法页与免责。产出：完整晨间体验。

**阶段 4：动作与实验（2 周）**
ActionEngine、文案轮换、随机化日志、中心化回归、Newey-West、置信序列、实验区块。产出：偏离日出现动作，实验记录开始累积。

**阶段 5：打磨（1 周）**
通知调度、in-app 横幅、通知标注、设置页开关、首次启动流程。

**v1.1**：watchOS target、WCSession、复杂功能、redacted 占位。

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
- [ ] `transferCurrentComplicationUserInfo` 的当日预算（v1.1 前）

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
- Loe H et al. PLoS One 2013;8:e64319; Nes BM et al. MSSE 2011.
- West M, Harrison J. Bayesian Forecasting and Dynamic Models, 2nd ed. 1997; pydlm 用户指南.
- Plews DJ et al. Sports Med 2013; IJSPP 2014;9:783; Buchheit M. Front Physiol 2014;5:73.
- Kiviniemi AM et al. Eur J Appl Physiol 2007; Vesterinen V et al. MSSE 2016; Javaloyes A et al. IJSPP 2019; Düking P et al. J Sci Med Sport 2021.
- PLOS Digital Health 2026 (WHOOP 4.0 饮酒队列); Sports Med 2025 月经周期 HRV 活体综述.
- Spiegelhalter D. BMJ 2012;345:e8223; BMC Med Inform Decis Mak 2016;16:104.
- Pang M, Hanley JA. Am J Epidemiol 2021;190:2664; Discacciati A et al. Int J Epidemiol 2016;45:278; Brenner H et al. Epidemiology 1993;4:229; D'Agostino RB et al. Circulation 2008;117:743.
- Kodama S et al. JAMA 2009;301:2024; Mandsager K et al. JAMA Netw Open 2018; Laukkanen JA et al. Mayo Clin Proc 2016.
- Studenski S et al. JAMA 2011;305:50; Perera S et al. J Am Geriatr Soc 2006;54:743.
- Zhang D et al. CMAJ 2016;188:E53; Aune D et al. NMCD 2017;27:504.
- Lewington S et al. Lancet 2002;360:1903.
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
