# Task 3 报告：AgeEngine 核——常量表、HR 表换算、收缩、保留比、截断、R⁻¹ 一致性检查

日期 2026-09-19。分支 `main`。测试 869/869（原 827，新增 42）；`xcodebuild build … iPhone 17 Pro` BUILD SUCCEEDED。
`AgeEngine.version = "3.0.0"`（Task 1 已立）。

## 做了什么

`Sources/AgeEngine/`（11 个文件，只 import Foundation、VitalsCore、ModelEngine）：

- `AgeParameters`（规格 6.2、15）：`Gompertz.b` 0.09 / `bRange` 0.085…0.10；`Shrinkage.byAge` 四段；`Clamp.totalDeltaYears` ±10；
  `Hypertension.upperExtensionYears` 2、`recentWindowDays` 90。
- `AgeParameters+Metrics.swift`（规格 6.3）：五个指标各自的命名空间（HR、CI、单位、w、r 三集合、参照、截断）+ `spec(for:)` 统一取
  `MetricHazardSpec`。每条带章节、来源、日期；规格没给的标 `裁定值，规格未给`。
- `AgeParameters+Norms.swift`：`Norms.hunt`（Loe 2013 表 2，**已对照原文核对**，见下）与 `Norms.vo2Max(sex:ageYears:)` 锚点线性插值；
  `Correlation`（5×5 矩阵、人群 SD、β_marg、经验 r、容差、钳制区间、`Axis` 顺序枚举）。
- `AgeMetric`（`CodingKeyRepresentable`，字典键控编码）、`RetentionSet` + 伴生 `RetentionTriple`、`MetricHazardSpec`、
  `MetricObservation`、`AgeInputs`、`MetricContribution`：全部 `Sendable + Equatable`，持久化的加 `Codable`。
- `BaselineAgeCalculator`：`equivalentYears(hazardRatio:b:)`（ln HR / b，Spiegelhalter 对拍入口）、`yearsPerUnit`、`reference`（两个重载，
  第二个吃 `AgeInputs` 的 RHR 覆盖）、`weight`、`retention`、`shrinkage`、`clampedValue`、`contributions`（固定 `allCases` 顺序）、
  `center` = clamp(s(age) × Σ years, ±10)。
- `RetentionConsistencyCheck`：`jointRetention`（部分主元高斯消元，纯 Swift）、`flaggedAxes`（偏差 > 0.2 的轴）。只供测试。

`Tests/AgeEngineTests/`（6 个文件、42 个新测试）：常量逐条回归、HUNT 常模、换算与中心值、R⁻¹ 夹具、Codable 往返。

## 核对结果（简报标「裁定 / 回忆值」的常量）

| 常量 | 简报 | 核对 | 结论 |
|---|---|---|---|
| HUNT 常模（Loe 2013 表 2） | 男 54.4/49.3/46.5/42.4/37.4/32.7；女 43.0/40.0/37.8/34.0/30.6/27.4 | 2026-09-19 用 `pdftotext` 抽取 PLoS ONE 可打印版 PDF 逐格对照 | **12 格里 10 格不符，已改**：男 54.4/49.1/47.2/42.6/39.2/35.3；女 43.0/40.0/38.4/34.4/31.1/28.3（表 2「VO2max mL·kg⁻¹·min⁻¹」行，n 与 SD 记在常量注释）。摘要「20–29 岁 54.4±8.4 / 43.0±7.7」与正文「女 30s 40.0、40s 38.4、50s 34.4」与表一致。2013-11 的 Correction 只是 PDF 列位错放，不改数值 |
| VO2 max HR CI 0.84–0.90 | Kodama 2009 | 与记忆一致（JAMA 301:2024，每 +1 MET RR 0.87，95% CI 0.84–0.90） | 高置信，未再上网核 |
| 步速 HR CI 0.87–0.90 | Studenski 2011 | 与记忆一致（JAMA 305:50，汇总 HR 0.88/0.1 m/s） | 高置信，未再上网核 |
| RHR HR CI 1.09–1.17 | 裁定 | 两端是 Zhang 2016（1.09）与 Johansen 2013（1.17）的点估计，不是 CI | 按简报实现；注释写明是裁定区间 |
| SRI HR CI 0.83–0.91、SBP CI 1.2–1.6 | 裁定 | 无文献 CI 可对 | 按简报实现，注释标裁定 |
| VO2 截断 [15, 80] | 裁定 | HUNT 表 1 实测范围 18.6–76.5，两端留余量 | 采纳，注释写依据 |
| 人群 SD（7.0 / 8 / 3,500 / 0.2 / 12） | 裁定 | HUNT 各段 VO2 SD 5.1–8.4，7.0 合理；其余无对照 | 按简报实现 |
| 步数的 ln HR/单位 | 简报未给 | 用规格 6.6 阶梯线性化：(−2.8 − 2.2) 岁 / 6,000 步 × 0.09 = −0.075 ln HR / 1,000 步 | **新裁定**，常量 `Correlation.stepsLnHRPer1000Steps` |
| HUNT 段内插值 | 「段内线性插值」 | 规格未定锚点 | **裁定**：锚点取十年段中点 25…75，两端外不外推（70+ 组覆盖 70–90，n 76/53） |

## 金标准值推导（b = 0.09 除非注明）

| 项 | 推导 | 值 | 测试 |
|---|---|---|---|
| VO2 max 岁/MET | ln(0.87)/0.09 = −0.139262/0.09 | −1.547356 | 黄金值 1e-3 |
| RHR 岁/bpm | ln(1.12)/0.09/10 = 0.113329/0.9 | +0.125921（+1.26/10 bpm，规格写 +1.3） | 同上 |
| SRI 岁/分 | ln(0.87)/0.09/10 | −0.154736 | 同上 |
| 步速 岁/(m/s) | ln(0.88)/0.09/0.1 = −0.127833/0.009 | −14.203708（−1.42/0.1 m/s，规格 −1.4） | 同上 |
| SBP 岁/mmHg | ln(1.4)/0.09/20 = 0.336472/1.8 | +0.186929（+3.74/20 mmHg，规格 +3.7） | 同上 |
| Spiegelhalter 2012 | ln(1.3)/0.10 = 0.262364/0.10 | 2.6236 ≈ 2.62 | 容差 0.005；同 HR 在 b 0.09 下 2.9152 也钉住 |
| Pang & Hanley 上界 | 只给 RHR 70 bpm 男：years = 0.75×0.6×0.125921×10 = 0.566643；s(40) 1.0、s(70) 0.7 | at70 = 0.7 × at40 | 1e-12 |
| 全部有利 1 SD，40 岁男 | VO2 −1.671145 + RHR −0.453315 + SRI −0.789152 + 步速 0（w 0）+ SBP −1.401968 | Σ −4.315579 × 1.0 | 区间 [−4.35, −4.28] + 1e-5 |
| 全部有利 1 SD，70 岁男 | 上四项 + 步速 −0.781204 + SBP ×0.75 → −1.051476 | Σ −4.746291 × 0.7 = −3.322404 | 区间 [−3.35, −3.30] + 1e-5 |
| ±10 截断 | 70 岁男全不利极端 Σ +15.887917 × 0.7 = 11.12 → 10；全有利 −15.600404 × 0.7 → −10；40 岁男 Σ 18.406 → 10 | | == 10 / −10 |
| 收缩→截断顺序 | 70 岁 VO2 15 + SBP 200 + RHR 90：Σ 12.619654 × 0.7 = 8.833758（先截断再收缩会得 7.0） | 8.8338 | 1e-5 |
| 35 岁男 k ≈ 1.07 | 微生命 k 属 Task 5，本任务不做 | — | — |

SBP 的「1 SD」用测试内夹具 15 mmHg（Correlation 表不含血压），注释写明。

## R⁻¹ 一致性检查（规格 6.2）——与简报测试名不同，如实记录

**方向约定**：五个轴按有利方向对齐（RHR 取 −SD），β_marg 全负，R 是对齐后的相关矩阵。只有这样 R⁻¹ 才出现规格说的
「RHR 符号翻转」；按原始符号解，RHR 会被放大而不是翻转。已写进 `Correlation` 注释。

β_marg = [−0.278524, −0.090663, −0.2625, −0.255667, −0.167114]
β_joint = R⁻¹β_marg = [−0.152490, +0.017938, −0.155337, −0.129317, −0.123893]
r_joint（钳制 [0.3, 1.0]）= [0.5475, **0.3**, 0.5918, 0.5058, 0.7414]
偏差 vs 经验 [0.90, 0.75, 0.50, 0.55, 0.85] = [**−0.35**, **−0.45**, +0.09, −0.04, −0.11]

- RHR 符号翻转 → 钳到 0.3，与规格 6.2 预言一致。
- **VO2 max 也偏差 > 0.2**（0.55 vs 0.90）。敏感性：步数 β 从 0 到 −0.36，VO2 联合保留比 0.80 → 0.45；只有把步数 β 设为 0
  才勉强到 0.80（偏差 0.10），没有可辩护的取值能满足简报的「除 sleepRHR 外 ≤ 0.2」。原因是 R⁻¹ 是对称去重，VO2 与步速 0.50、
  步数 0.35 相关最强，必然被吸收；而经验证据是 VO2 max 吸收别人（ACLS），不是被吸收。规格 6.2 本来就规定「偏差 >0.2 以经验 r 为准并记录」，
  所以夹具记录两个被标记轴 [vo2Max, sleepRHR]，其余三轴 ≤ 0.2。测试名改为如实描述；没有为了让测试绿而调常量。

## 变异验证

| 变异 | 结果 |
|---|---|
| `yearsPerUnit` 的 b 写死 0.10 | 黄金值对拍红（5 处）+ 5 个下游测试红；`Spiegelhalter` 单跑仍绿（显式传 0.10）——两条互补 |
| 保留比统一 0.7 | 「保留比三集合逐值回归」红（14 处）+ 8 个下游红 |
| 去掉 ±10 截断 | 「总偏移截断 ±10」红（3 处），其余绿 |
| 收缩挪到单项、总和不收缩 | 只有「Pang & Hanley 上界性质」红（它断言两个年龄的 `contributions.years` 相同）。**数学上 s×Σ ≡ Σ(s×)，简报预期的「截断 / 全部有利 1 SD 至少一条红」不可能发生**，靠 `years` 未收缩的断言兜住 |
| 截断挪到单项、总和不截断 | 「总偏移截断 ±10」红（3 处） |

每次变异后还原并重跑，最终 869/869。

## 与简报的偏差

- `Package.swift` 早在 Task 1 已含 `AgeEngine` 库与测试 target，未改。
- 依赖：`UserProfile`/`Sex` 在 ModelEngine，故 import ModelEngine（计划 Global Constraints 允许 {Foundation, VitalsCore, ModelEngine}）。
- 新增文件 `MetricHazardSpec.swift`（HR 表行的结构化类型，按「不同类型不同文件」单独放）。
- 新增 API：`equivalentYears(hazardRatio:b:)`、`reference(for:inputs:)`、`flaggedAxes`、`Correlation.Axis`、`Hypertension.recentWindowDays`；
  契约里的签名全部保留。
- `MetricContribution.deviation`：stale 项仍给出偏差（信息用），缺失项 0；`years` 两者都 0。
- `Correlation` 顺序按规格 6.2（vo2Max, sleepRHR, steps, walkingSpeed, sleepRegularity），不是简报注释写的「allCases 前四 + 步数」；
  用 `Axis` 枚举钉死，测试按名字索引。

## 疑虑与留给后续的

1. R⁻¹ 检查标记了两个轴而非一个（见上）；规格 16.1 已承认 r 是跨队列拼接的推断，这里只是把它量化了。收口闸看一眼是否要在方法页提。
2. RHR 的「CI」1.09–1.17 是两篇文献的点估计区间，Task 4 传播时会比真 CI 窄；SBP 1.2–1.6 是拍的宽区间。
3. HUNT 常模 >75 岁不外推：85 岁用户被拿去和 70+ 组均值（约 75 岁）比，偏严；用户群目前不涉及。
4. SBP 人群 SD 只在测试里（15 mmHg），Task 4 区间传播若需要要提到常量表。
