# Task 2 报告：ModelEngine 补丁——校准夜不进检测器；女性用户急性层与月经锚点（ModelEngine 2.1.0）

日期 2026-09-18。分支 `main`。测试 827/827（原 789，新增 38）；`xcodebuild build … iPhone 17 Pro` BUILD SUCCEEDED。

## 做了什么

### 1. 校准夜不进检测器（规格 5.7，承接第 3 条）

- `FeatureRow.isDetectorEligible = isScored && !isCalibrating`；`FeatureRow.detectorRow`：校准夜四个清晨字段
  （lnRMSSD / sleepRHR / spo2 / skinTemp）置 nil 的副本，合格夜返回自身。
- `RobustBaseline`：窗内成员只计 `isDetectorEligible`（含皮温 60 日趋势窗）；**第 t 行自己是校准夜时 `z` 为空**、
  `median` / `mad` 照常——z 是检测器残差，规格说校准夜不进任何检测器。这一条让 CUSUM 残差、R1–R4 的 z 判定、
  校准残差三处一起归零，`EngineRunner` 里再显式写一遍让规则成文。
- `EngineRunner`：第 4 步给 `AcuteRuleEngine` 传 `row.detectorRow` 与 `rows[t−1].detectorRow`（前一夜也掩，R1 的
  睡眠结构比较不拿校准夜 SpO2 当证据）；第 5 步 `!isDetectorEligible` → `residual: nil`；`calibrationResiduals` 剔除校准夜。
- `SWCBand.eligibleValue` 改看 `isDetectorEligible`：建立窗、60 日重算窗、7 日均值、Kiviniemi 都不看校准夜。
- DLM 路径不动：`FeatureFilter.observationValue` 仍看 `isScored`，噪声 ×4 照旧；冷启动门控的打分夜计数仍看 `isScored`。

### 2. 女性用户急性层（规格 5.1、7.1，承接第 4 条）

- `ContextLabel.luteal = "LUTEAL"`（VitalsCore）：`suppressesLevelUpdate` / `pausesActionTriggerCounting` 都 false。
- `BaselineOptions`（新）：`skinTempScaleFloor`、`stratifyByLuteal`、`channels`；`forProfile`：女性下限 0.3、女性且
  `menstrualCycleLengthDays != nil` 才分层；男性 == `.standard`。`restricted(to:)` 给校准重算只算 `[.sleepRHR]`。
- `RobustBaseline.assess(rows:at:labelOverrides:options:)`：
  - 黄体期分层：第 t 夜有效标签含 LUTEAL 且分层开启 → 窗 = `rows[max(0, t−49)...t−7]` 里同为 LUTEAL 的合格夜，
    ≥10 用，否则退回标准窗。**分层窗起点截到 0**（裁定，理由写在常量注释：门槛是绝对夜数，不截会让第 2 个黄体期前半全退回标准窗）。
    皮温 60 日趋势不分层（趋势是背景漂移）。
  - 皮温下限：`z = (x − median) / max(1.4826 × MAD, 0.3)`，`mad` 字典仍报原始 MAD。
  - 通道子集：不在 `channels` 里的通道不做任何计算。
  - 无 `options` 的旧入口 = `.standard`，2.0.0 行为。
- `AcuteRules.contextLabels` 追加 `.luteal`（声明在 `EngineParameters+Detection.swift`，静态常量不能在 extension 重声明；
  注释标明裁定）；`Runner.calibrationExcludedLabels` 由它派生，随之含 LUTEAL。
- 常量（`EngineParameters+Baseline.swift`）：`femaleSkinTempScaleFloor = 0.3`（规格 7.1）、`lutealWindowStartDays = 49`（裁定值）、
  `lutealMinimumValidNights = 10`（= R-1-3 的 `minimumValidNights`）。
- `MenstrualAnchor`（新，Codable）：升序经期起点 + 周期长度；`phase(at:)` 以最近一次不晚于 date 的起点算 [0, 2π)，无锚点 nil；
  `isLuteal` = 相位 ∈ [π, 2π)。只做秒数算术（86 400 s/天），引擎包不碰 Calendar。
- `CovariateBuilder.regressors(rows:at:profile:anchor:)`：anchor 非 nil 时相位 = `anchor.phase(at: row.nightAnchorDate)`
  ——按 R-1-13 规则 4 用夜的日历锚点（cycleStart − 12 h 的当地日），**不是简报写的 `rows[t].cycleStart`**（R-1-13 明令
  「月经相位是夜间特征，不许各自再算」）；锚点没覆盖到的夜 nil，不退回占位。三参数旧入口 = anchor nil。
- `EngineSnapshot.anchor: MenstrualAnchor?`：可选字段，nil 时不写键，2.0.0 JSON 解出 nil（测试钉住）。
  `EngineRunner.replay(… anchor:)`、`EngineSnapshot.initial(… anchor:)`。
- `ModelEngine.version = "2.1.0"`。

### 3. Ingestion / HealthKitSource / App

- `ContextLabelSequencer.labels(cycles:sleeps:recoveries:rows:anchor:)`：`anchor.isLuteal(at: row.nightAnchorDate)` → `.luteal`。
  简报写的 `labels(rows:at:anchor:calendar:)` 是「原参数 + anchor」的示意，现有 API 是批量入口，按批量入口加参数。
- `HealthQuerying.menstrualFlowDays(from:to:)`（新要求）；`HealthKitQuerying` 实现：`HKCategoryType(.menstrualFlow)` 样本，
  值 ≠ `HKCategoryValueVaginalBleeding.none`（`HKCategoryValueMenstrualFlow` 已废弃，原始值同），按 `[start, end]` 逐日展开归当地日。
- `HealthKitSource.menstrualPeriodStarts(from:to:)`：记录日相隔 ≤ `periodMergeGap`（7 天，裁定值）合并为一次经期取首日。
  简报写「连续日合并」，7 天是它的超集：漏记一两天不至于把一次经期拆成两个起点、让相位在经期中途归零；
  `UserProfileBuilder.menstrualCycleLengthRange` 下限 20 天保证 7 天内不会有两次真实经期。不走来源缓存。
- `EngineService`：`anchorProvider: (() async throws -> MenstrualAnchor?)?`（默认 nil）。每次运行建行前读锚点 → 序列器 + `replay(anchor:)`；
  **增量路径直接 `snapshot.anchor = anchor` 再推进，锚点变化不触发重放**；读取失败记日志按无锚点运行。
  `EngineDriving.replay` 签名加 `anchor:`（测试假引擎同步）。
- `AppEnvironment.anchorProvider(for:)`：女性且有周期长度才注入——`HealthKitSource.menstrualPeriodStarts` 最近 180 天 + 档案周期长度。
- `FeatureRowBuilder.swift` 在简报 Files 里但无需改动（标签经序列器进入，行构建器不判定标签）。

## 期望值改变（按规则正确改变，含推导）

| 测试 | 原期望 | 新期望 | 推导 |
|---|---|---|---|
| `EngineParametersTests` 引擎版本 | `"2.0.0"` | `"2.1.0"` | 计划「命名与版本」表 |
| `EngineParametersTests.AcuteRules.contextLabels` | 4 标签 | + `.luteal` | 简报 Produces |
| `EngineRunnerTests.runnerConstants` `calibrationExcludedLabels` | 6 标签 | 7（+ LUTEAL） | 由 `contextLabels ∪ {EXOGENOUS, TRANSIENT_IMMUNE}` 派生 |

`EngineRunnerTests` 的重放确定性、增量 = 全量、四剧本（饮酒夜、疫苗簇、R3 撤销、缺失重置）**期望值全部未变**。
另加 `EngineVersionFingerprintTests`：三条 2.0.0 序列（平静 120 天；WEEKEND + 感染簇 80 天；饮酒 + 疫苗簇 + 缺失 120 天）
的逐日输出与快照状态 FNV-1a 指纹，在 commit a4e5555 的 2.0.0 代码上跑两次一致后钉住，2.1.0 逐位相同。

## 测试清单落点（简报 15 条 → 实际）

| 简报 | 测试 |
|---|---|
| 校准夜不进基线窗的有效夜计数 | `RobustBaselineTests.calibratingNightsLeaveWindow`（6 夜 → nil；5 夜 → 10 建立）+ `calibratingTodayHasNoZ` |
| 校准夜 CUSUM 收到 nil 残差且统计量不变 | `EngineRunnerTests.calibratingNightsFeedNilToCUSUM`（+1.42 bpm，z ≈ 1.6：统计量恒等、缺失计数 7、baselineZ 空；对照递增） |
| 校准夜 R2 连续夜计数不累积 | `EngineRunnerTests.calibratingNightBreaksCandidateStreak`（70/71 校准/72：不置黄，streak 0 → 1；对照 71 候选） |
| 校准夜不进 SWC 的 7 日均值 | `SWCBandTests.calibratingNightsLeaveRollingWindow` + `calibratingNightsLeaveEstablishmentWindow` |
| 校准夜仍照常更新 DLM | `EngineRunnerTests.calibratingNightStillUpdatesDLM`（第 41 夜：水平变化非零、标准化新息更小、上移更少） |
| LUTEAL ≥10 夜不触发 R2 | `EngineRunnerTests.lutealNightsUseSamePhaseBaseline`（120 天全程 none/无黄/无红；男性档案对照有红） |
| 同相位夜不足 10 退回并 ×1.5 | `RobustBaselineTests.lutealFallsBackToStandardWindowWhenFewerThanTen`（1 夜退回、14 夜分层、恰 10 用、9 退回）+ `AcuteRuleEngineTests.lutealNightFallsBackToContextThreshold`（thresholdMultiplier == 1.5） |
| 女性皮温 z 分母不低于 0.3 | `RobustBaselineTests.femaleSkinTempScaleFloor`（σ ≈ 0.006 的序列，z = (x − median)/0.3，mad 字典不变） |
| 男性档案 options 不分层不设下限 | `BaselineOptionsTests.maleProfileIsStandard` |
| 锚点相位 0 / π / 取最近一次 | `MenstrualAnchorTests.phaseIsAnchoredToLatestPeriodStart` |
| 锚点存在时相位来自锚点 | `CovariateBuilderTests.anchoredPhaseComesFromAnchorNotDayIndex` + `EngineRunnerTests.anchorIsPinnedInSnapshot` |
| channels 只含 sleepRHR 省算 | `RobustBaselineTests.channelSubsetSkipsSkinTempDetrending`（键集合 + RHR 逐位相同 + 计时 ≥3×，实测 ≈60×） |
| 快照 JSON 无 anchor 仍可解码 | `EngineRunnerTests.snapshotWithoutAnchorKeyDecodes` |
| 2.1.0 与 2.0.0 逐位相同 | `EngineVersionFingerprintTests`（三条） |
| 重放确定性（含 LUTEAL 与校准夜） | `EngineRunnerTests.replayIsDeterministicWithLutealAndCalibratingNights`（两次 ==、Codable ==、增量 = 全量） |

另：`ContextLabelSequencerTests.lutealFollowsAnchor`（含 R-1-13 凌晨入睡反例）、`EngineServiceTests` 三条（锚点进快照且不重放、
读取失败退回、无来源）、`MenstrualPeriodStartsTests`（合并、区间透传、`flowDays` 展开）、`ContextLabelerTests.lutealIsAPassiveDetectorLabel`、
`FeatureRowTests.detectorEligibilityAndDetectorRow`。

## 变异验证

1. `isDetectorEligible` → `isScored`：简报前四条 **4/4 红**（另 3 条相关测试也红，共 7 条 36 处）。已还原。
2. `lutealWindowStartDays` 49 → 21：`lutealNightsUseSamePhaseBaseline` 红（第 107 夜确认红、黄体期后段 z 2.0–4.1）。已还原。

## 命令

- `swift test --no-parallel`：827 tests in 71 suites passed。
- `xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`：BUILD SUCCEEDED。

## 疑虑与需控制者裁定

1. **LUTEAL 入 `contextLabels` 的副作用**：黄体期（约半个周期）R2 永不单独置黄、CUSUM 阈值恒 ×1.5、校准残差剔除黄体期夜
   （首次校准照常，重校准的「新增 ≥30」要更久）。简报明写「LUTEAL 已入 contextLabels」，按它做；若只想在**退回标准窗时**才调阈，
   需要 `BaselineAssessment` 带「是否分层」标记、`EngineRunner` 据此剥掉 LUTEAL 再喂状态机，超出简报接口，未做。
2. **相位仍是透传**：`DLMObservation.phase` 不参与 F 的构造（Fourier 块是旋转形式，见 `StateBlock.fourier` 注释）。锚点相位
   目前对数值结果零影响——这正是「锚点变化不触发重放」成立的原因，也意味着锚点的相位还没真正进模型。改回归形式的 F
   会改变所有女性序列的数值，留待裁定（会再升 minor）。
3. **EngineService / AppEnvironment 的接线**不在简报 Files 里，但简报核心规则明写「EngineService 在建行前查 HealthKit…」，
   已按最小改动接上（`anchorProvider` 闭包注入，默认 nil）。计划「接口契约总览」把 `MenstrualAnchor` 列为 Task 11 消费项，
   若控制者想让 Task 11 认领，这部分可整体撤回，引擎侧不受影响。
4. 两处偏离简报字面：相位与 LUTEAL 用 `nightAnchorDate` 而不是 `cycleStart`（R-1-13 硬约束）；经期合并用 ≤7 天而不是严格连续日（理由见上）。
5. `channels` 省算的证明是计时测试（阈 3×，实测 60×）——简报允许「计时或调用计数替身」；纯函数没有可注入的替身，选了计时。机器极端负载下可能翻红，与逻辑无关。
6. 分层窗起点截到 0（t < 49 时）是我的裁定，与 R-7-2「标准窗不截断」不同，理由写在常量注释；若控制者要求与 R-7-2 一致，改一行 `guard start >= 0`。
