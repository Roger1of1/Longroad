# Task 4 报告：AgeEngine——区间传播、整数滞后、校准中、状态项与四档、周更器、年龄行

日期 2026-09-19。分支 `main`。测试 926/926（原 869，新增 57）；`xcodebuild build … iPhone 17 Pro` 退出码 0（`-quiet`，无警告无错误）。
`AgeEngine.version` 仍 "3.0.0"（本任务是首次落这些数值路径，不是改动既有结果）。

## 做了什么

`Sources/AgeEngine/` 新增 12 个文件（契约里的 12 个名字，逐一对应），只 import Foundation、VitalsCore、ModelEngine：

- `AgeParameters+Status.swift`（规格 6.5、15）：hrvClipLn 0.5、hrvYearsPerLn 2.5、hrvCapYears 1.25、rhrYearsPer5bpm 0.55（→ 0.11/bpm）、
  ρ 默认 0.5、≥42 对、钳 [0, 0.9]、合并截断 1.5、权重 0.25、σ lnRMSSD 0.15 / sleepRHR 2.0、1.645（90% CrI 半宽 → SD）、
  置零标签 {EXOGENOUS, TRAINING, TRANSIENT_IMMUNE}、不评估标签 {TRAVEL}。
- `AgeParameters+Display.swift`（规格 6.4、15）：posteriorZ 1.96、lagConsecutiveWeeks 2、`mdc95(for:)`（3.3 / 4.7 / 5 裁定 / 0.22 / 5 裁定）、
  `CalibrationExit`（3 / 21 / 4 / 4，窗 56 天）。
- `AgeInterval`：四个来源分离存放，`lower` / `upper` 由 init 派生（单一真相），`halfWidth` 计算属性。
- `AgeIntervalPropagator`：系统项四角 + 与中心取凸包；统计项每指标 hw_HRCI（两侧较大者）与 hw_post（1.96 × SD × |r·w·yearsPerUnit|，
  VO2 max 换到 mL/kg/min）平方和开方再乘 s(age)；偏置 2.6（VO2 max 在算且 `vo2MaxCalibrationOffset == nil`）；高血压只加上界 2。
  分项函数 `statisticalHalfWidth / hrCIHalfWidth / posteriorHalfWidth / biasHalfWidth` 为 internal，测试用 `@testable` 直接钉。
- `DisplayLagState` + `IntegerLag`：滞后带 = 「round(Δ) == 显示整数」的 Δ 区间；带内不跳且不重置累计基准；出带改显示当且仅当
  (a) 首次 / (b) 上次候选相同 / (c) 任一指标累计 |Δlevel| > MDC95。公开 `roundedCandidate`、`isWithinBand` 两个小工具。
- `CalibrationGate`：四门 + 8 周豁免（0 样本且 `daysSinceFirstScored ≥ 56` → 该门不拦；不满 8 周 0 样本仍校准中）。
- `StatusAdjustment`、`StatusItem`：`tier` 全表、`adjustmentYears`（HRV 裁剪 → RHR 正交化 → 合并截断 → × 增益 × 0.25）、`evaluate`、
  `intraIndividualCorrelation`（Pearson，|r| 钳 [0, 0.9]，<42 对或非有限 → nil）。分项 `hrvTermYears / rhrTermYears / combinedYears / gain` 公开。
- `BaselineAgeEstimate`、`WeeklyAgeUpdater`：校准中 `displayedDelta = nil` 且滞后状态原样不动；MDC 比较用字典里每个观测的原值。
- `AgeLineFormatter`：「比实际 −3 岁 (35–39)」/「校准中」；状态项单侧；端点 half away from zero；显示点总在括号区间内。

`Sources/VitalsCore/StatusTier.swift`（Task 5 前置，计划附录 B 第 10 条）：`enum StatusTier: Int { recover 0, care 1, steady 2, go 3 }`，
Sendable + Hashable + Codable + CaseIterable。**只落了这一个**，`MicrolifeLadder` 留给 Task 5（本任务不消费它，不写无测试的占位）。

`Tests/AgeEngineTests/` 新增 7 个文件 + `TestSupport` 扩展（`makeOutput` / `makeRow` 替身、`makeTypicalInputs` 夹具）+ `AgeCodableTests` 追加 3 条；
`Tests/VitalsCoreTests/StatusTierTests.swift` 1 条。简报测试清单 19 条全部有对应测试，名字按清单。

## 金标准值推导

| 项 | 推导 | 值 | 测试 |
|---|---|---|---|
| 单指标四角（40 岁男 RHR 70，偏差 +10） | years = r × 0.6 × ln(1.12)/b；min = 0.65 × 0.6 × 0.113329/0.10；max = 1.0 × 0.6 × 0.113329/0.085；中心 0.75/0.09 | [0.44198, 0.79997]，中心 0.56664 | 1e-9（公式）/ 1e-4（数值） |
| VO2 max 55 的 hw_HRCI（40 岁男，参照 48.15，+6.85 mL = 1.957 MET） | years(0.84) −2.0475、years(0.87) −1.6353、years(0.90) −1.2374 → 两侧差 0.4121 / 0.3979 | 0.41207 | 1e-4 |
| VO2 max 55 的 hw_post（SD 2.0） | 1.96 × 2.0 × \|0.54 × (−1.547356) / 3.5\| | 0.93584 | 1e-4 |
| 平方和合成 | 70 岁男 RHR、SRI 各在参照点（hw_HRCI 0），后验 SD 配成 hw_post 3 与 4 → 0.7 × 5 | 3.5 | 1e-9 |
| **典型夹具**（40 岁男，VO2 55 校准偏置 0 / RHR 52 / SRI 88 / 步速 1.4 / SBP 112；SD 2.0 / 1.5 / 3.0 / 0.05 / 5.0） | 中心 −3.36247；系统 [−3.94541, −2.86220]；统计 1.49711；偏置 0 | [−5.44252, −1.36510]，半宽 **2.03871** | 1e-3 |
| 同夹具未校准 | 半宽 + 2.6 | 4.63871 | 1e-3 |
| HRV 项 d = +0.8 端到端 | 0.25 × 0.99939 × (−1.25) | −0.31231 | 1e-4 |
| RHR 项 d = +5、ρ 0.5 | 0.11 × 5 × √0.75 | 0.47631 | 1e-12（公式）/ 1e-4 |
| 增益：半宽 0.01 / 10 / 0.24675 | P = (hw/1.645)²，g = P/(P + 0.0225) | 0.00164 / 0.99939 / 0.5 | 1e-4 / 1e-6 |
| 个体内相关 | 模式 (1,1),(2,3),(3,2) 重复 14 次 r = 0.5；(1,3),(2,2),(3,1) r = −1 → 0.9；常数 → nil | | 1e-12 / == |
| 年龄行 | 40 岁，[−5.4, −1.4] → 34.6–38.6 → 「比实际 −3 岁 (35–39)」 | | == |

## 裁定（简报没写死、我定的）

1. **系统项与中心取凸包**。五项正负混合时各 r 同时移动、各项系数异号，四角不保证夹住中心（反例：VO2 max 偏年轻 r 0.85–1.0 与 SBP 偏老 r 恒 1.0）。
   单指标时凸包 = 四角，测试仍钉「四角取 min/max」。
2. **VO2 max 偏置条件 = 在算（在字典里且非 stale）且未校准**。stale 的 VO2 max 贡献已是 0，不该再加 2.6。
3. **个体内相关取 |r|** 再钳 [0, 0.9]。正交化只用 ρ²；生理上 RHR↑ 与 HRV↓ 同向，r 本身为负，按符号钳 [0, 0.9] 会把它钳成 0（等于不正交化）。
   不按标签剔除夜——外源夜的同向偏离正是个体耦合的一部分。
4. **增益的 P** = (lnRMSSD `levelInterval` 半宽 / 1.645)²。`levelInterval` 是 Student-t 90% CrI，t 分位略大于 1.645，P 略偏大、增益略偏高；
   lnRMSSD 当日无输出 → years 0（不用 RHR 单独撑）。sleepRHR 的 σ 2.0 保留为文档常量。
5. **校准中计数口径**：`vo2MaxSamples` / `walkingSpeedWeeks` 是近 8 周窗内的计数（不是累计），`daysSinceFirstScored ≥ 56` 才允许 0 样本豁免。
   这样「月 1 有 2 次估计后再无」的用户在窗过后变成不可用（标灰）而不是永远校准中。Task 11 传值时按这个口径。
6. **滞后 (c) 的累计基准**只在显示真正改变时重置；带内周更即使某指标已超 MDC95 也不跳（跳的前提永远是出带）。
7. **年龄行**：零显示「±0」；端点 half away from zero（与 Δ 候选同规则）；显示点 actualAge + displayedDelta 被本周区间挤出时把该端拉到显示点
  （滞后让整数落后于区间是正常现象，但「比实际 −3 岁 (38–41)」用户会当 bug）。
8. **`lagConsecutiveWeeks = 2` 由状态机结构编码**（只存上一次候选）。改成 3 要给 `DisplayLagState` 加计数字段；测试钉住 == 2。
9. **MDC 比较的 levels** 取字典里每个观测的原值（含 stale）。stale 值不变，比较无害；刷新后的大跳正是该立即改显示的变化。
10. `StatusTier` 加了 `Hashable`（ActivityKit 内容状态会带它，计划 Global Constraints）。

## 变异验证

| 变异 | 结果 |
|---|---|
| 连续同侧条件改成「一次即改」（`consecutiveSameSide = true`） | 简报点名的两条红：「单次越过 x.5 不改显示」「连续两次同侧改显示」；另 5 条也红（回带再越过、跳两格、MDC95 边界、新指标不触发、周更器连续周更）。共 11 处断言 |
| 增益改常数 1（`return 1`） | 「噪声大时增益趋零」红（6 处）；「HRV 状态项裁剪 ±0.5 ln 且上限 1.25 岁」的端到端断言也红（1 处） |

每次变异后 `diff` 核对还原，最终 926/926。

## 与简报的偏差

- 依赖：import ModelEngine（`DailyEngineOutput` / `FeatureRow` / `BandPosition` / `UserProfile` 都在那里；计划 Global Constraints 允许
  {Foundation, VitalsCore, ModelEngine}，Task 3 已如此）。任务书正文「只 import Foundation 与 VitalsCore」与契约签名不可兼得，按契约。
- 新增 API（契约签名全部保留）：`IntegerLag.roundedCandidate / isWithinBand`、`StatusItem.hrvTermYears / rhrTermYears / combinedYears / gain`、
  `AgeLineFormatter.calibratingText`、`AgeParameters.Status.rhrYearsPerBPM / levelIntervalHalfWidthToSD / unavailableLabels`、
  `AgeParameters.Display.posteriorZ / hrCIHalfWidthTakesLargerSide / CalibrationExit.sampleWindowDays`。
- 简报常量表的 `hrCIHalfWidthRule` 落成一个 Bool 文档常量 + `hrCIHalfWidth` 实现，不是可切换策略。
- Task 5 前置文件只落了 `StatusTier`，`MicrolifeLadder` 留给 Task 5（见上）。
- SBP 人群 SD 15 mmHg 没提到常量表：区间传播用的是 `MetricObservation.posteriorSD`（30 日样本 SD/√n），不需要人群 SD。仍只在 Task 3 测试里。
- 参数化测试用显式类型的静态用例表（Swift Testing 对 >2 元元组不自动解构）。

## 方法页要说的话（交 Task 15）

- 区间三来源分别可从 `AgeInterval` 取：HR 置信区间（`statisticalHalfWidth` 的一部分）、指标重叠（`systematic` 的 r 角）、Gompertz 斜率（b 角）。
- 睡眠 RHR 的「95% CI」1.09–1.17 是 Zhang 2016 与 Johansen 2013 两篇的点估计区间，不是真 CI，该项贡献的区间偏窄；SBP 1.2–1.6 是拍的宽区间。
- 增益的直觉：水平越确定，单夜偏离越像观测噪声，状态项越小。

## 疑虑与留给后续的

1. **未校准 VO2 max 的用户半宽约 3.5 岁**（典型夹具 2.04 + 2.6），超出规格 6.4「典型 ±2–3」。偏置按简报线性相加；多数用户不会做实验室校准，
   所以「典型」实际是 3.5–4.5。要么方法页把「典型」改成「已校准 VO2 max 时 ±2–3」，要么把偏置改成平方和合成（半宽 ≈ 3.0）——后者改数值，收口闸定。
2. `levelInterval` → SD 用 1.645 正态分位，Student-t 下增益略偏高（n_t 大时可忽略；冷启动早期 n_t 小时偏高更明显，但那时状态项本来就不显示）。
3. `CalibrationGate` 的 8 周豁免让「无 iPhone 步态、无跑步」的用户在第 8 周（56 天）而不是第 4 周解除校准中——比规格晚 4 周，是豁免的代价。
4. `AgeLineFormatter` 产字符串是契约要求；locale 与 SwiftUI `Text(format:)` 不适用于引擎包，若 Task 14/15 想本地化，改成返回结构化值再由视图拼。
