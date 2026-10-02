# 进度与交接

> **每个接手的 agent 先读这里。** 本文件是项目进度的唯一交接点：做完一步（提交、合入、跑完回放、做出裁定、发现阻断）就更新这里的状态表与「下一步」，**与那一步的代码放在同一个提交里**。不要重做状态表里标为「进行中」的任务——先去看它的分支。
>
> 最后更新：2026-10-02（云端会话 https://claude.ai/code/session_01BFfRGAJqe2nfuCJUZmVsJp）。

## 1. 一句话现状

阶段 1–5、4b 全部合入；阶段 6（灰盒 UI）只合入地基 T1–T3；阶段 7（算法与数据，[计划](superpowers/plans/2026-09-25-phase7-algorithms-and-data.md)）28 个任务合入 14 个，
另有 7 个在 Mac 会话里做到一半时中断（2026-09-26 起逐条并进云端工作分支：T11 已合入 main，T12、T26、T24 / T25 在工作分支）（**代码还在 owner 的 Mac 上，未推送**）。2026-09-26 起工作**搬到云端**（owner 的 Mac 端 Claude 没有额度），
并新增「只戴 Apple Watch、没有 WHOOP」的支持（车道 I，见第 3 节）。

`origin/main` = 工作分支的合入提交（2026-10-02，`merge: 阶段 7 车道 C / D / E / I…`，macOS run #40 绿）：**ModelEngine 2.16.0**（T38 第二部分）、**Insights 1.1.0**（T21 第二次口径）、T13 / T17 的部件（生产决定不变）、T34、T12 第二次预注册的实验室代码、T15 第一 / 二段（标签与实验室；生产此刻仍不打）。再之前 = 阶段 7 车道 C T12 部件、车道 E T20 / T24 / T25、车道 F T26 的合入提交（2026-09-26，`merge: 阶段 7 车道 E / F / C…`，哈希见 `git log origin/main`；之前 `2bf5bc0` T11、`1afb242` T33d、`6476169` T33a + T36 + T35 部分）。main 上的引擎版本：**ModelEngine 2.15.0**（T11；2.14.0 = T33a；T12 没有升版，生产仍 `.legacy`）、AgeEngine 3.6.0、**SceneEngine 3.5.0**（T26）、ActionEngine 1.1.0、Experiment 1.2.0、Insights 1.0.0（T20 的解释在补齐里换上、不进报告核心，没有升版）。合入时的验证：run #30（`738355b`，3176 条测试全过、app 与 widget 构建成功）。**工作分支**（`claude/gifted-ride-wodtmy`，未合入、待 macOS，B6）：ModelEngine **2.16.0**（T38 第二部分）、**Insights 1.1.0**（T21 第二次口径的 possible 进生产）、T21、T34、T12 第二次预注册、T15 第一 / 二段、T17 的代码（生产不变）。macOS 起不来期间回放先在 Linux 上预览，结论汇总在 [`docs/replay-previews-linux.md`](replay-previews-linux.md)（非正式，正式数字以 macOS 为准）。

## 2. 阶段 7 任务状态

状态：**已合入**（在 `main`）/ **中断**（Mac 会话做到一半，未推送；推送后在「分支」列填上并盘点）/ **未开始** / **进行中**（云端，写明分支）。

| 任务 | 车道 | 状态 | 分支 / 提交 | 备注 |
|---|---|---|---|---|
| T1–T3 地基 | 0 | 已合入 | `b4f744b` | |
| T4 HealthKit 新读项 | G | 已合入 | `ba91508` | 生殖健康三类当时推迟（R-P7-G1）；**2026-09-26 撤回推迟**，见 R-P7-I4 |
| T5 跨源 RHR | G | 已合入 | `ad0f963` | 预注册「+6 bpm 阶跃 21 天内 ≥ 80%」结构上达不到，停在收口闸（R-P7-G13） |
| T6–T7 SRI、身体年龄 | A | 已合入 | `9242bc8` | |
| T8–T9 实验 | B | 已合入 | `3252a45` | |
| T10 → T11★ 急性刻度（A3） | C | **已合入**（2026-09-26，云端接手 Mac 的第 4 轮成果）：采纳 4-01，ModelEngine 2.15.0；Apple 队列复验（T37 第一部分，第 27 节）按性别预算两组种子全过 | `mac/wt/p7-acute` → main | WHOOP 红色 3.00 → 2.40 / 3.19 → 2.62，**男性回到预算内**（3.60 → 2.66、推送 6.04 → 5.25），提醒精度 32.7% → 37.9%；回放第 20、20.4、20.5、27 节 |
| T12★ 月经周期（A4） | C | **部件已合入 main、仍不采纳**（2026-09-26 在 2.15.0 上重跑，run #31；裁定 R-P7-M12）：红色约束已解（T11 之后全人群红色 2.40 / 2.63），但激素避孕组 LUTEAL 精确率一条在读不到避孕时必然 0%，预注册选择仍没有可行格；生产 `.legacy`、ModelEngine 不升版。审查材料：去掉精确率一条会选 M2（两组种子预算全过）；Q1、Q2（读到避孕）两组种子全过。**第二次预注册已提交、实验室代码已合入 main**（2026-10-02，run #40）（2026-09-26，R-P7-M13，计划 T12「第二次预注册」，先于任何这张网格的回放）：候选 Q1–Q4（读得到避孕）、实验室的记录比例 p = 0.5 / 1.0 两档都要过、选择种子 20261004–06、确认种子 20261007–09；实验室代码已写、待 macOS 测试（`MenstrualVariant.StatusSource.healthRecords(share:)`、种子流 `contraceptionLogging`、预设 `menstrualSelection` / `menstrualConfirmation`、`MenstrualRecordsGrid` / `MenstrualRecordsSelection`、`--menstrual-grid-2` 写 21.Q、`MenstrualRecordsTests`）。**Linux 预览（2026-09-26，非正式，`docs/replay-previews-linux.md`）：没有可行格 → 不采纳**——Q1 / Q2 全人群检出 67.7% / 67.5% 低于 V0 的 68.8%（两档都差），Q3 / Q4 有记录女性红色 2.84 / 2.91 高于男性 2.64；「记了避孕方式」的 LUTEAL 夜四格都是 0（门控生效）。生产留 `.legacy`，T34 的读取不生效。**下一步**：B6 恢复后照清单 ④ 在 macOS 上跑 `--menstrual-grid-2 --preset full --output docs/replay-results.md` 写 21.Q；结论同预览就在 T12 行记「第二次也不采纳」，不改网格（再要改就得第三次预注册、新种子） | main（部件）；工作分支（预注册） | 回放第 21 节（21.G 已换成 2.15.0 的数；21.Q 待 macOS） |
| T13 白天零步心率 | C | **已合入 main**（2026-10-02，macOS run #40 绿：`bcd4221`，3257 条测试全过）；**代码已写（云端，2026-10-02；Linux 自查过，生产的决定不变、ModelEngine 不升版）**：执行口径已预注册（R-P7-H10，先于任何回放）。ModelEngine：`FeatureRow.precedingDaytimeZeroStepHR`（上一行周期的 Apple 日聚合 `zeroStepHeartRate`）、`AuxiliaryChannel.daytimeRestingHeartRate`（辅助基线、分母下限 1.5 bpm；R1 的 z 基判据改为只看 `sleepWorsenedChannels`）、`DailyEngineOutput.baselineAuxiliaryZ`（只输出，没有时缺键）、门变体 `.withDaytimeHeartRate(z: 2)` 与 `AcuteTuning.daytimeHeartRateGateVariant`（门记忆在 `SecondaryGateMemory`，只在变体下写）；Ingestion：建行配对、行摘要只在有值时追加（不升域）；实验室：白天零步心率进 Apple 日聚合、`DayTrace.daytimeHeartZ`、`DaytimeGateGrid` / `DaytimeGateCounts` / `DaytimeGateSelection`、第 33 节 X2–X4、`--daytime-gate`。**X2 表 Linux 预览（2026-10-02，非正式，`docs/replay-previews-linux.md`）：不采纳**——调参种子上变体的感染检出 67.2%、生产 67.6%（要 ≥ +2 个百分点），红色 2.97 / 2.40、推送 5.42 / 4.90；白天 z 在感染簇首夜或前一夜 ≥ 2 只有 19.0%、饮酒次日 20.5%（分不开前驱与宿醉）。调参不过，按预注册不跑留出；门不变，白天辅助 z 只输出（给「有点不对劲」与详情层），ModelEngine 不升版。macOS 正式跑（B6 清单 ⑧ 只跑 `--daytime-gate --preset full`）结论相同就在这里记「正式不采纳」 | `claude/gifted-ride-wodtmy` | 计划 T13 |
| T14 协变量边缘化 | D | 已合入 | `f268d9f` | |
| T15 标签 | D | **进行中（云端）**：执行口径已预注册（2026-09-26，R-P7-H8，先于任何回放；计划 T15「执行口径」：ALTITUDE 的 SpO₂ 降幅、起段 / 续段 / 结束、8 格 W2 表按实时输出数、并列取更严；CLOCK_SHIFT 与 FEELING_UNWELL 不选格、另跑 T15₀ 过预算；回放第 31 节）。**第一段已提交**（Linux 自查过）：`ContextLabel` 加 `altitude` / `clockShift` / `feelingUnwell` 与谓词、`UserStateTag` / `UserStateKind` / `UserStateSource`（VitalsCore）、`ContextLabeler` 的 CLOCK_SHIFT（`activeClockShiftNightsRemaining`，nil = 不判）、`ClockShiftCountdown`（Ingestion，还没接）；ModelEngine：`EngineParameters.Labels` 按标签的 R0 倍数（取最大，CLOCK_SHIFT 1.25）、R0 集合 / 基线 / SWC / 校准剔除集、ALTITUDE 掩码同 TRAVEL、FEELING_UNWELL 让 HRV / RHR 缺失、块自助按当夜倍数缩放；Insights 的准备度解释、日常原因、序列标注接上两个标签；「有点不对劲」的 `userMarkedUnwell` 读 FEELING_UNWELL；推送文案三个标签。**序列器还不打这三个标签，生产输出与 2.15.0 相同、不升版**。**第二段前半已提交**：Ingestion 的 `LabelSettings`（`.legacy` = 生产，`.withoutAltitude` = T15₀，`.full(altitude:)` = W2 一格）、`AltitudeSettings`（八格与严格次序）、`AltitudeDetector`（在贴好其它标签的行上按急性层同一刻度算 SpO₂ 降幅与 RHR z，起段 / 续段 / 回落后再 1 夜）、序列器的 `clockShift:` / `unwellTags:` / `today:`（缺省不打）；`LabelSequencingT15Tests`（Linux 过）。**第二段后半已提交**：实验室 `UserReplay.run(labels:unwellTags:)`（ALTITUDE 按 `AltitudeDetector.events` 的 `knownAt` 逐日贴，事后补标从受影响的夜续跑、已推的不撤回；缺省 `.legacy` 与之前逐位相同）、`LabelVariant` / `LabelVariantTally` / `LabelVariantGrid` / `LabelVariantSelection`、第 31 节 W2 / W3 与 `--labels`（留出用 `--selected A<n>`）、`LabelVariantTests`（Linux 过）。**W2 的 Linux 预览（非正式，调参种子）**：T15₀ 预算全过；ALTITUDE 八格的高原段红色 36.0–36.8 / 100 段、与现行并列，按「并列取更严」选中 **A8（D 4 · K 3 · R 1）**（高原段黄簇 32.5 → 28.9 / 100 段）；**留出预览（非正式）**：T15₀ 预算全过；A8 的高原段红色 44.9 = 现行、不低于现行 → **ALTITUDE 不采纳**、**T15₀ 采纳**（生产 = `LabelSettings.withoutAltitude`：打 CLOCK_SHIFT 与 FEELING_UNWELL）。下一步：生产接线（EngineService 传 `clockShift:` / `unwellTags:` / `today:`，用户标签的存取）后改 `LabelSettings.production`、ModelEngine 升版（macOS 恢复后正式跑 `--labels --preset full` 与 `--labels --preset holdout --selected A8` 确认）→ 按 W3 判定改 `LabelSettings.production`、ModelEngine 升版；EngineService 接 `LabelSettings.production`、身体不适标签与 `AltitudeDetector`；AppCore 的 `UserStateTagService`、journal 映射、推送抑制 | | Mac 会话原排在 T12 之后；T21 的「身体不适」与高原 / 夏令时日常原因等它 |
| T16 坡度档滞回 | D | 已合入 | `9dea04c` | |
| T17 长期层推断 | D | **已合入 main**（2026-10-02，macOS run #40 绿：`bcd4221`，3257 条测试全过）；**执行口径已预注册**（2026-09-26，R-P7-H9，先于任何回放；计划 T17「执行口径」）：C0 现行 / C1 HAC / C2 AR(1) GLS，目标 = 五个慢变化同方向检出的平均，约束按点估计，比 C0 低 5 个百分点以上交 owner；同比另判；回放第 32 节。**代码已写（云端，2026-09-26，Linux 自查过；生产仍 C0、ModelEngine 不升版）**：ModelEngine `LongTermInferenceSettings` / `LongTermInferenceMethod` / `LongTermFindingKind`、`AdjustedResidualSeries`（评估日的 β̂、指示项、周期项扣到窗内每天，只收入滤波的夜）、`HACSlope`、`AR1GLSSlope`（按日历间隔的 Prais–Winsten）、`YearOverYear`、`LongTermFinding.method` / `kind`（缺键 = 现行，旧 JSON 照解）、`LongTermChangeTest.evaluateChange`（拆出、逐位不变）、`EngineRunner` 的 `longTermInference:`；实验室 `LongTermInferenceGrid` / `LongTermInferenceCounts` / `LongTermInferenceSelection`、第 32 节 AC / AC2、`--long-term-inference`（留出 `--selected C1|C2`）。**实测**：照预注册的 C1（L = min(7, ⌊n/4⌋)）在 56 天趋势回归上 Newey–West 偏小——iid 时 HAC / OLS 标准误约 0.81，AR(1) 0.5 时 90% 区间只覆盖约 0.74（计划测试清单写的 ±10%、≥ 0.87 做不到）；C1 不改，由 AC 表的空跑约束判；C2（GLS）在测试里的覆盖 ≥ 0.82（不缺夜）、≥ 0.85（缺约三成）。**AC 表 Linux 预览（非正式）：保留 C0**——C1 / C2 四条约束全不过（空跑长期发现 7.34 / 4.95 每人年，C0 0.45；只有噪声的 ln rMSSD 3.12 / 1.93，预算 0.05；推送 9.24 / 7.84），检出高是多报换来的；C0 自己 (ii) 也不过（0.080），只作对照。生产不变、不跑留出；同比随之不进周报。macOS 恢复后照 B6 清单 ⑦ 正式跑确认 | `claude/gifted-ride-wodtmy` | AC 表（调参选、留出确认）|
| T18 心肺通道 | D | 未开始 | | T17 之后 |
| T19★ T22 T23 数据产品 | E | 已合入 | `3825b19` | |
| T20 准备度解释 | E | **已合入**（2026-09-26，run #30）。Insights：`ReadinessInputs`、`ContributorRanker`、`ReadinessInputsBuilder`（测到的范围复用 `BandCalculator` / `RollingPersonalRange`；`logged(...)` 记下的与标签）、`ReadinessSummary.explained(by:)` / `DailyReport.explained(by:)`、双语句子；裁定 R-P7-E40…E44。AppCore（R-P7-E44）：解释在**结算后的补齐**里换上（`InsightsService+Readiness`：夜序列与图表同一份、打卡感觉 1–2、`offSignal.userMarkedUnwell`、journal 前一行周期的饮酒 / 晚间咖啡因——`ExperimentAnalysisInputsBuilder.journalAnswers`、TRAVEL 标签、之前的显示档），报告核心仍照 T19；`FeelCheckInService(insights:)` 打卡后即时重给；升版重算历史时按日升序重给、最后今天那份也重给。lr-inspect 第 12 节加「准备度解释」表（没有明显原因占比、首因频率）。测试：Insights 16 条、AppCore `enrichmentExplainsReadiness`、升版测试的事件数改 9（今天的档位变化随重算的历史重给）。**缺口**：高原 / 夏令时 / 身体不适没有来源（T15）；生产的组合根还没建 `InsightsService` / `FeelCheckInService`（UI 阶段接） | 工作分支 → main | 计划 T20 |
| T21★ 有点不对劲 | E | **已合入 main**（2026-10-02，macOS run #40 绿：`bcd4221`，3257 条测试全过）；**进行中（云端，2026-09-26 开工）**：执行口径与 Y 表选格规则已预注册（计划 T21「执行口径」、裁定 R-P7-E45，先于任何回放）；T15 的高原 / 夏令时标签与身体不适标记留接缝（之前恒无）。代码已写、待 macOS 测试：Insights `OffSignalGrader` / `OffSignalSettings`（六格与生产「只给 likely」）/ `EverydayReasonFinder` 与双语句子（渲染顺序加「有点不对劲」与记下的日常原因）；Ingestion `OffSignalAssembler`（结算与按库重建同一个纯函数，`ReportHistory` 加 WHOOP 锻炼与 journal）、`JournalAlignment`（journal 对齐从 AppCore 挪下来，T20 / T25 / 实验同用）；`JournalQuestion` 挪进 VitalsCore；实验室 `OffSignalTally`（Y 表，`DayTrace.cusumGateWithheld`）、`--off-signal` 写第 30 节 Y / Y2。**生产此刻只给 likely**（红事件期 → 显示 Recover），possible 等 Y 表选格。**Y 表 Linux 预览（2026-09-26，非正式，`docs/replay-previews-linux.md`）：没有可行格**——六格空跑 possible 30–47 / 激活人年（预算 ≤ 12），其中「确认层门扣住」一个来源每格就 4532 天（门连着扣住多日，天天算 possible）；likely 与红事件期逐日一致。按预注册不采纳，生产只给 likely。possible 只让画面变阴、不推送（R-P7-I22 ②），按 ⑤ 另写**第二次口径**（2026-09-26，裁定 R-P7-E46，计划 T21「第二次口径」，先于这张网格的任何回放提交）：门扣住只算起始夜（`GateRule.onsetOnly`）或不算（`.ignored`）× θ 到 3.0 × 两种连续规则 = 二十格；目标、约束同第一次，并列取更严；留出与 `fresh`（20261001–03）两组都过才采纳。代码已写（`OffSignalSettings.gate` / `secondGrid`、`OffSignalGrader.gateCounts`、`OffSignalTally.allSettings`（每天的输入只建一次）、第 30b 节 Y3 / Y4、`--off-signal-2 --preset full|holdout|fresh`），Linux 自查过。**第二次的 Linux 预览（非正式）：选中 θ 2.75 · 任意通道 · 门不算**（早期命中 70.0%，只给 likely 是 18.5%；空跑 possible 11.2 / 激活人年），留出 12.0、新种子 10.9（≤ 13）、likely 逐日一致 → **已采纳**：`OffSignalSettings.production` 改成这一格（旧的只给 likely 留作 `likelyOnly`，回放表的退路一行），**Insights 1.1.0**。macOS 正式回放若结论不同就退回 `likelyOnly`。**要留意**：Ingestion / AppCore 的 macOS 测试里若有黄夜或两通道 z ≥ 2.75 的夹具，显示档会从 Go 变 Steady（Linux 编不到，B6 恢复后看 `test-and-app`）。下一步：macOS 恢复后照 B6 清单 ③、⑥ 正式跑 | `claude/gifted-ride-wodtmy` | 原计划需 T15；按 R-P7-I22 ②（低把握只让画面变阴）提前，T15 合入后补标签 |
| T24 周报 v2 与导出 | E | **已合入**（2026-09-26，run #30）：Mac 快照 `mac/wt/p7-digest` 2026-09-26 并入工作分支（12 处冲突，全是两边都留：实验室的 `UserOutcome` / `ReplayLab` / `DayTrace` / `UserReplay` 各加一样、`ReplayReport.Section` 加 `p7Associations`、lr-inspect 的数据集与第 12 节、目录、计划裁定表）。周报 v2（`InsightsService+Weekly`、`WeeklyDigestJob`，组合根已登记周任务）、导出（`WellnessExportFile`，备份导入拒收）；裁定 R-P7-E22…E31 | `mac/wt/p7-digest` → `claude/gifted-ride-wodtmy` | |
| T25 行为关联 | E | **已合入**（2026-09-26，run #30；AA 表待在当前引擎上重跑确认）：同上并入（调试探针 `ZZProbeTests.swift` 已删；T25 的 journal 对齐改调 `ExperimentAnalysisInputsBuilder.journalAnswers`，与 T20 同一个函数）。代码里引的 R-P7-E32…E34 照录进计划（E34：Mac 会话跑过 AA 表，q 0.10 掷币 10.5% / 10.6% 不达 ≤ 10%，按预注册唯一备选改 0.05 全部达标、生产采纳——但结果没随快照推上来）。**回放节号**：Mac 上是第 20 节，与 T11 撞，重编为**第 28 节**（标记 `replay-results-p7-25` 不变）。**Linux 预览（非正式）与 E34 一致**：q ≤ 0.10 掷币被报出 10.7% / 11.8%（不达 ≤ 10%），q ≤ 0.05 5.8% / 6.8%，饮酒检出 62.7% / 61.5%。**下一步**：B6 恢复后跑 `--associations --preset full` 与 `--preset holdout --associations` 写第 28 节（与 T38 的回放同一批派） | 同上 | |
| T26 精神 / 精力预报 | F | **已合入**（2026-09-26，run #30；SceneEngine 3.5.0）：Mac 快照（44 个文件、全未提交）2026-09-26 并入工作分支（冲突只在 `AppCoreConstants`：T36 的 `unsettledCycleID` 与 T26 的 `workoutClassMatchGrace` 都留），SceneEngine 3.5.0。代码里引的裁定 R-P7-F1…F6（F1 临界清醒 16 h、F2 最近一段清醒不计债、F3 运动类别的记录匹配与 30 分宽限、F4 旧 JSON 的 `e0` 不读、F5 打卡同时段后写覆盖、F6 记分卡样本外口径与 McNemar）2026-09-26 已照录进阶段 7 计划的裁定表 | `mac/wt/p7-forecast` → `claude/gifted-ride-wodtmy` | 命中率记分卡（R-P7-I22 ③ 优先）；要够样本 + Wilson |
| T27 动作引擎 1.2.0 | H | 未开始 | | W 新来源需 T18 |
| **T29–T38 车道 I：Apple 单持**（新） | I | 进行中：**T38 第二部分（ModelEngine 2.16.0）与 T34 已合入 main**（2026-10-02，run #40）；**T31、T29、T30、T32、T33a 已合入**（T33a = ModelEngine 2.14.0，结构修正；第 24 节调参 + 留出：(i)(ii′)(iii)(iv) 过、原 (ii) 两个种子都差一点——按修订 R-P7-I21 判合入），同一次合入还有 **T36**（没有结算也画场景）、**T35 部分**（报告文案去设备名、Apple 夜的睡眠需求、图表按夜间来源、HRV 质量的慢波一条只对 WHOOP）、**隐私清单**、**T33c 诊断**（第 25 节已写）。**T33d**（Apple 的呼吸率门，第 26 节）：按预注册选中现行点，引擎不改；降门阈检出更高但提醒精度掉到现行以下，被护栏挡掉。开放问题按推荐缺省（R-P7-I19）。**T38**（旧表 SDNN 的坡度）：AN 表的 Linux 预览选中 f 0.20 · g 1、留出全过 → **第二部分已写**（2026-09-26，ModelEngine **2.16.0**，工作分支，Linux 自查过、待 macOS）：只有 SDNN 的表（这台表从没写过 RMSSD）的打分夜 `RecoveryRecord.hrvSDNN` → `FeatureRow.lnSDNN`，只进 SWC 带（下限 0.20，Kiviniemi 不读）；Insights 的 HRV 点与「7 日 HRV」标 `hrvMeasure = .sdnn`、覆盖算 reduced、报告夜数算它；WHOOP 与写 RMSSD 的表逐位不变。macOS 正式回放若结论不同就撤回（计划 T38「第二部分的实现」） | [计划](superpowers/plans/2026-09-26-phase7-lane-i-apple-only.md) | T29（实验室）、T31（纯函数组装）不碰中断车道的文件，可先做；其余在中断车道合入后。T34 = 生殖健康读取（R-P7-I4），在 T12 之后 |
| T34 生殖健康读取（车道 I） | I | **已合入 main**（2026-10-02，macOS run #40 绿：`bcd4221`，3257 条测试全过）；**代码已写、待 macOS 测试**（2026-09-26，CI 被 B6 挡着时做的）：HealthKit 三个读项 `contraceptive` / `pregnancy` / `lactation`（受众 `.femaleProfile`）与同名 `HealthCategory`；`HealthQuerying.reproductiveStatusSamples`（缺省空，替身不用改）→ 纯函数 `HealthKitSource.reproductiveIntervals`（结束不早于此刻或零长 = 进行中、重叠都留、认不出的避孕方式按「没写方式」）→ `HealthKitSource.reproductiveStatus(from:to:)`；app：`HealthAuthorizing` 加 `sex` 与 `additionsRequested(sex:)`，读到女性档案后在 `appBecameActive` 里前台补申请一次（`requestProfileAdditionsOnce`）；`ReproductiveStatusWiring` 请求过才 `.available`，否则 `.unavailable`；用途说明两种语言各加一句。隐私：降级 `menstrual.gatedByStatus` 的 reason 不再写门控种类（事件表随导出走），诊断报告不数这条降级。**只在月经锚定规则下生效**（`ReproductiveStatusWiring.isActive`）：生产仍 `.legacy` 时不申请、不读，引擎输出逐位不变（旧规则用不到区间；读了还会让检查点核对永远对不上）；T12 采纳的那次改动里自动生效。实地核对见 `docs/field-validation.md` 第 20 节（进行中的因素在 HealthKit 里怎么存是按文档推断的）。下一步：测试绿后与 T21 一起合入 main；然后写 T12 的新预注册（Q1–Q4） | `claude/gifted-ride-wodtmy` | 计划车道 I T34；裁定 R-P7-I4 |
| T28 收口 | — | 未开始 | | 回放要含 Apple 单持人群 |

阶段 6 剩余 T4–T14（付费墙、引导、设置、场景屏、专注 UI、组件、方法页、本地化收口）未开始；UI 的排期待 owner 定。

## 3. 2026-09-26 owner 裁定（车道 I 与跨任务）

| # | 问题 | 裁定 |
|---|---|---|
| R-P7-I1 | 上架要支持只戴 Apple Watch、没有 WHOOP 的用户吗？什么时候做？ | **支持**。新开车道 I（Apple 单持）：Apple 夜间数据源、不依赖 WHOOP `cycle_id` 的日边界、strain 替代量、回放实验室的 Apple 单持人群。原本要插在 T10 之前，但 T10–T12 已在 Mac 上开跑，所以改为**排在中断车道合入之后、T28 之前**；T11、T12 等已预注册的任务**不改**，由车道 I 按自己的预注册在 Apple 单持人群上复验，过不了预算的参数按来源分设（owner：「按你计划，选综合最优」） |
| R-P7-I2 | 单持用户夜里不戴表怎么办？ | **要求戴表睡觉**（引导页讲明）；没戴的夜按缺失，与 WHOOP 没戴同口径；白天项（活动、身体年龄）照常 |
| R-P7-I3 | 健康 app 性别没填或选「其他」 | **维持现状**：不建档案，提示去健康 app 设置（`UserProfileBuilder`、`HealthKitProfileReader.sex(from:)`） |
| R-P7-I4 | 妊娠、哺乳、激素避孕怎么识别 | **读 HealthKit 生殖健康三类**（撤回 R-P7-G1 的推迟），按阶段 7 计划开放问题 Q2 的推荐缺省：只在本机、不落库（只进引擎快照）、不进导出与诊断、只对女性档案请求；门控按 R-P7-18。实现接进 T12 的 `ReproductiveStatusInterval` |
| R-P7-I5 | 男女差异的误报预算 | 已预注册的任务（T11 等）**不改预注册**（计划第 6.2 节）；按性别分组的约束只进车道 I 的预注册；其余任务的回放按性别分开报告（T12 已有「有记录女性的红色 ≤ 男性」） |
| R-P7-I6 | 旧款手表缺传感器 | 缺哪个传感器就只关哪个通道，其余照常（缺省，owner 未反对） |
| R-P7-I7 | 云端会话能直接往 `main` 推吗 | **能**。沿用 Mac 会话的做法：验证过的车道用 `merge:` 提交合入 `main`，`docs/progress.md` 随之更新（下一个云端会话从 `main` 开始，只看得到 `main` 上的进度） |
| R-P7-I8 | macOS 才能编的包与回放数字怎么验证 | **GitHub Actions macOS**：`.github/workflows/macos-verify.yml`，只手动触发（`test` / `test-slow` / `replay`），合入前与预注册选参时跑；结果从 job 日志与 artifact 读 |
| R-P7-I20 | T33 的按性别约束碰上 WHOOP 口径自己已超预算（第 23.1 节：男性红色 3.60、推送 6.04） | 代 owner 定（「全帮我做了」）：同一性别的 WHOOP 口径（同一引擎）已超的那一项，对 Apple 的约束改为「不高于同性别 WHOOP 值」；其余照硬预算。WHOOP 的超额另记，交 T37 / T11 复验处理。预注册见车道 I 计划 T33 |
| R-P7-I21 | T33a 验收 (ii) 在调参种子上差 1 个百分点（Series 12 的 ln rMSSD 入滤波 69% < 70%），原因是分母含没戴表的夜 | 代 owner 定：事后修订、如实记录——加 (ii′)「入滤波的夜 ÷ 戴表的夜 ≥ 85%」，(ii) 或 (ii′) 过即可；只动这条健全性检查，预算与留出不动。在跑留出种子之前提交（车道 I 计划 T33） |
| R-P7-I22 | 产品取向与优先级（2026-09-26 对话：UI 不要严密的数字，要趋势预测与大体提醒——年龄、坡度、天气；作为商品要让用户惊叹于预测的准度） | owner「按你的想法根据我的需求优化吧」→ 采纳提议：① **推送精度**（提醒后真的生病的比例）与**检出延迟**是产品指标，进回放报告；凡是触发推送的选参都加精度护栏（不低于现行），T33d 起。② 只推高把握的；低把握的只让画面变阴（天气、坡度），不推送（随 T21「有点不对劲」与推送通道落实）。③ owner 推上 Mac 分支后，T11、T12（风险名单）之外优先接 T26（精神预报 + 命中率记分卡，要让用户看到命中）、T20（准备度解释）、T25 / T24（行为归因、周报）。④ T38（旧表 SDNN：上架时多数 Apple 用户的表没有 RMSSD，影响坡度）提前到 T33d 之后。⑤ **只影响画面、不触发推送**的参数（坡度档与带宽、样式、文案）放宽：可直接取文献值或看一轮调参种子就定，写明依据、留出种子照跑确认，不必事先写网格；触发推送或通知的参数（急性层、确认层、长期层与行为层的周报）照旧先预注册。⑥ T33b（负荷列）、长期层细调排后。 |
| R-P7-I19 | 车道 I 计划的开放问题 Q-I1…Q-I3 | owner「全帮我做了」→ **按推荐缺省**：旧表 SDNN 先在实验室验、过预注册才用（Q-I1 (a)）；一个档案一个来源、不按夜混（Q-I2）；车道 I 合入后描述改为「Apple Watch 即可，WHOOP 可选」、询问信发出前改措辞（Q-I3） |

## 4. 阻断与风险

| # | 项 | 状态 | 处理 |
|---|---|---|---|
| B1 | Mac 上中断的 7 个任务与 SDD 账本（`.superpowers/`，被 `.gitignore` 忽略）未推送 | **等 owner** | 命令见第 6 节。推送后：逐车道盘点（预注册是否已提交、回放是否已跑 / 已看结果、测试是否绿），填第 2 节 |
| B2 | 云端没有 Swift 工具链（网络策略拒绝 `download.swift.org`） | **有替代**（2026-09-26）：`tools/linux-check/setup-swift.sh` 从 mirror.gcr.io 取官方镜像 swift:6.2-noble 的工具链层（按摘要校验），`tools/linux-check/run.sh` 编并跑纯逻辑包的测试（1557 条；按位指纹一类与一条 JSON 逐字节比较是平台差异）。已用它抓到 T21 的一处源码守门失败（`edd921d`）。放行 `download.swift.org` 仍可省掉约 1 GB 的下载 | 环境设置里放行该域名（用于快速迭代，省 macOS 分钟）。放行后也只有纯逻辑包能在 Linux 上编：VitalsCore、ModelEngine、AgeEngine、SceneEngine、ActionEngine、Experiment、Insights、FocusSession、EngineReplayLab / CLI。Storage、Ingestion、AppCore、HealthKitSource、WhoopClient、InspectCore、UI 依赖 SwiftData / HealthKit / CryptoKit / os，只能在 macOS 上编 |
| B3 | 回放数字的平台差异 | 已定（R-P7-I8），**基线已绿** | Linux 与 macOS 的数学库末位可能不同；写进 `replay-results.md` 的数字与合入验证一律用 `macos-verify.yml` 在 macOS 上跑。**2026-09-26 基线**（runner `macos-26`，Xcode 26.x）：首跑 2,910 个测试里只有 `LocalSecondsOfDayTests` 的 1 秒偏移红（runner 的 Foundation 不保留秒级固定偏移），修成按整分钟归一后全绿；整个 job 约 6.5 分钟（测试 262 秒），`.build` 已缓存。回放 full / holdout 在 Mac 上各约 8 分钟（10 核），runner 预计各 20–30 分钟：只在预注册选参与合入前跑 |
| B4 | WHOOP API 条款（2026-10-06 生效）：缓存不得超过 cache header；我们本地长期保存原始 WHOOP 数据 | **未进任何计划** | 上线前改架构或取得书面许可（`docs/market/2026-09-24-us-pricing-research.md` 第 4 节）。车道 I 让 app 在没有 WHOOP 时也能上架，是保底 |
| B5 | WHOOP 应用审批积压（批准前 10 个用户上限） | 未处理 | 同上 |
| B6 | **GitHub Actions 的 macOS 任务起不来**（2026-09-26 08:37 起：run #33、#34、#35 都在 5 秒内失败，没有分到 runner，日志 404；#31 在 08:47 前正常跑完） | **已解除**（2026-10-02：新的月份，run #38 分到了 runner，跑完全部 3248 条测试；两条失败都在测试一侧——T34 之后「没有性别时的授权集合」少了生殖三项、档案编码比较没排键（macOS 26 的 Foundation 键序不稳）——已改，复跑 run #39）。run #39（`e280a02`）：3257 条测试、一条测试的 2 处失败，也在测试一侧——Task 4 的「日聚合的补充字段不进引擎行」在 T13 之后不再成立（零步心率按设计进次日行的 `precedingDaytimeZeroStepHR`），测试改成：其余补充字段仍逐字段相同、摘要不变；零步心率只进次日行、去掉这个字段后逐字段相同、首行摘要不变（Linux 上编不到摘要，其余部分在 Linux 上临时跑过）；复跑 run #40。**run #40（`bcd4221`）绿**：3257 条测试全过 → 合入 main（2026-10-02）；正式回放在 main 上分两批派（同一 ref 只留一个排队的：第一批 ②③⑥ = T38、T25、T21 两次口径，第二批 ④⑤⑦⑧ = T12、T15、T17、T13），两批的 `docs/replay-results.md` 按节标记拼回 | 最可能是本月 Actions 分钟数或花费上限用完（macOS 按 10 倍计，今天跑了约 35 次）。owner 在 GitHub 的 Settings → Billing and plans（账户或组织）看 Actions 用量、调花费上限或等月初重置。恢复后按第 5 节「下一步」先补的：① `test-and-app`（分支上 T21 的代码 `b917cb5` 起、T34、T12 第二次预注册的实验室代码，都未验证）；② `replay`：`--preset apple-slope --output docs/replay-results.md;--preset apple-slope-holdout --output docs/replay-results.md;--associations --preset full --output docs/replay-results.md;--preset holdout --associations --output docs/replay-results.md`（T38 与 T25 的 AA 确认；在 2.16.0 上跑时 AN 表「Apple 生产」一行 = f 0.20 · g 1 那一格，预注册的对照「现行」是 0% 覆盖，见 Linux 预览；选格只比六格变体，不受影响）；③ T21 测试绿后 `--off-signal --preset full --output docs/replay-results.md;--preset holdout --off-signal --output docs/replay-results.md`；④ T12 第二次预注册：`--menstrual-grid-2 --preset full --output docs/replay-results.md`（21.Q）；⑤ T15：`--labels --preset full --output docs/replay-results.md;--labels --preset holdout --selected <调参选中的格> --output docs/replay-results.md`（第 31 节）；⑥ T21 第二次口径：`--off-signal-2 --preset full --output docs/replay-results.md;--off-signal-2 --preset holdout --output docs/replay-results.md;--off-signal-2 --preset fresh --output docs/replay-results.md`（第 30b 节）；⑦ T17：`--long-term-inference --preset full --output docs/replay-results.md`，再按 32.AC2 `--long-term-inference --preset holdout --selected C<n> --output docs/replay-results.md`（第 32 节）；⑧ T13：`--daytime-gate --preset full --output docs/replay-results.md`（第 33 节；Linux 预览调参不过，留出不必跑）。**别在分支上已有排队的 run 时再派**：同一 ref 只留一个排队的，新派的会顶掉旧的 |

## 5. 下一步（按顺序）

1. ~~**owner**：推送 Mac 上的全部分支与 SDD 账本~~（2026-09-26 已推：`mac/wt/{main,p7-acute,p7-menstrual,p7-forecast,p7-digest}`、`mac/br/*`；盘点见第 3 条）；在环境设置里放行 `download.swift.org`。
2. ~~macOS 基线~~（已绿，见 B3）。若放行了 `download.swift.org`：装 Swift 6.2（Linux），试编纯逻辑包，写 SessionStart hook 让之后的云端会话自动装工具链。
3. 逐个盘点中断车道（第 2 节 7 行），每条写明：做到哪一步、预注册与回放的纪律状态、测试是否绿、接下来做什么。然后按车道顺序接着做，C 车道优先（T11、T12 是风险名单，也挡着 T15、T21）。
4. ~~写车道 I 计划~~（已写：[计划](superpowers/plans/2026-09-26-phase7-lane-i-apple-only.md)，裁定 R-P7-I9…I18 由计划提出）。**等 owner 答计划第 11 节开放问题 Q-I1…Q-I3**（不答按推荐缺省）。
5. 车道 I 的顺序：~~T31~~ → ~~T29~~ → ~~T30~~ → ~~T32~~ → ~~T33a~~ → ~~T33c 诊断~~（第 25 节）→ ~~T33d~~（第 26 节：现行点，引擎不改）→ T33b（负荷列，
   第 24、25 节表明它不影响检出，排后）→ T35 其余（等 T33b 的字段）→ T37；~~T36~~（已合入）；T34（生殖健康读取）代码已写、待 macOS 测试（只在月经锚定规则下生效，第 2 节）；T28 收口的回放包含 Apple 单持队列。
   - **第 23 节（2.13.0 现行）**：WHOOP 口径与第 22 节逐位相同；只戴 Apple Watch 时协变量 0%、HRV 与睡眠 RHR 从不进主滤波、长期层 0；感染检出 66% → 42%
     （留出 68% → 46%），SE 29%。**按性别**：WHOOP 口径男性红色 3.60、推送 6.04，都超硬预算（≤ 3.00、≤ 6.0），女性 2.38、4.88（留出同样：男 3.60）。
     按 R-P7-I5 不回溯判现行失败；T33 的约束对这一项取「不劣于同性别 WHOOP」（R-P7-I20），WHOOP 男性的超额交 T37 / T11 复验。
   - **第 24.1 节（T33a，调参种子）**：协变量 96%、睡眠 RHR 入滤波 71%、Series 12 ln rMSSD 入滤波 69%；长期层 0.00 → 0.29；预算按性别全过（男红色 1.92、
     推送 4.24；女 1.68、3.74）；WHOOP 口径逐位不变。**原 (ii) 的 Series 12 一条 69% < 70% 没过**：门槛的分母含没戴表的夜（Series 12 只戴 77% 的夜），
     定错了——修订 R-P7-I21 加 (ii′)「入滤波的夜 ÷ 戴表的夜 ≥ 85%」，在跑留出之前提交，原 (ii) 照判不删。**T33a 没有改变红色与感染检出**（1.80、42%
     逐位不变）：急性层与确认层读滞后稳健基线，不读主滤波。第 23 节里把检出下降归到主滤波的那句已加更正。
   - **第 25 节（T33c 诊断，调参种子）**：四样测量都换成理想，Apple 检出 65%，与 WHOOP 66% 只差 5 簇——差距几乎全在测量层。逐项：**呼吸率噪声 +61 簇（+10.6 点），
     红色只 +0.06**（确认层的次要门被噪声关上）；每夜都戴 +48 簇但红色 +0.88（缺夜同时挡住真假红色，不是引擎该补的，是产品的事）；睡眠 RHR 噪声 +34 簇、
     红色 +0.23；腕温只对 SE 有意义。只有 SDNN 的 Series 8–11 在理想测量下与 WHOOP 同为 72%：感染检出不靠 HRV。粗算红色大约三次里一次后面真的跟着感染
     （Apple 0.88 簇 / 1.80 红色，WHOOP 1.37 / 3.00）。
   - **第 26 节（T33d）**：提醒精度（红色落在感染簇里的比例）WHOOP 32.7%、Apple 34.4%——约三分之一；检出延迟中位 3 夜。「近 2 夜合并 z ≥ 2」两个种子上三项都略好，
     但调参检出只多 0.9 点（平局线 1 点以内），按规则不采纳，记为候选（要新预注册、新种子）。**第 25 节结论 2 已更正**：门只占呼吸率噪声代价的一小部分，
     呼吸率 z 还进 R1 / R4 / R2（要引擎整段重跑才能拆，排在 T38 与 Mac 车道之后）。
   - **Mac 车道盘点（2026-09-26，owner 用 `tools/push-mac-progress.sh` 推上来）**：每条 worktree 的未提交改动打成快照在 `origin/mac/wt/<分支>`，
     已提交历史在 `origin/mac/br/<分支>`；Mac 的 SDD 账本在 `origin/mac/wt/main` 的 `.superpowers/sdd/`（阶段 7 的账本 `2026-09-25-phase7/progress.md` 记着每条车道
     做到哪、每个裁定）。状态见第 2 节表：T11 最完整（已并入工作分支），T12 做了一半，T24 已提交 + T25 在快照，T26 全在快照，T17、T20 没开始。
   - **接 Mac 车道的做法**（照 T11）：在工作分支上 `git merge --no-ff origin/mac/wt/<分支>`（不 rebase、不改 Mac 分支），解冲突时版本号按合入先后顺延、
     回放节号按标记（任务号）不撞；`ReplayReport.Section` 与 `ReplayReportTests` 两边的 case 都留。然后 macOS `test`，需要时复跑回放，绿了再 `merge:` 进 main。
   - **第 27 节（T11 之后的 Apple 复验）**：按性别预算两组种子全过；合入树的 WHOOP 列与 Mac 上的第 20.5 节逐项相同。T11 让 WHOOP 男性回到预算内、WHOOP 提醒精度 32.7% → 37.9%；对 Apple 只小幅变好（精度 34.4% → 35.0%），Apple 的差距仍在测量层。第 23 节记下的「WHOOP 男性超额」已由 T11 解决。
   - **下一步（接手的 agent 从这里开始）**：① ~~合入~~（T33a、T36、T35 部分、隐私清单、T33c）。② ~~**T33d**~~（第 26 节，现行点）。②′ ~~**T11 合入**~~（2026-09-26，ModelEngine 2.15.0；第 27 节 T37 第一部分过：两种来源共用 T11 的值）。③ **T38**（旧表 SDNN，按 R-P7-I22 提前）：**预注册已提交**（2026-09-26，车道 I 计划 T38 节：SDNN 只进坡度、离线变体、f × g 六格、目标「与 WHOOP 同档的覆盖」、三条约束、第 29 节 AN 表），实验室代码已写（`SDNNSlopeVariant` / `SDNNSlopeTally`、`DayTrace.lnSDNN` / `relabelsChanged`、`SWCBand.step` 加实验室用的下限参数（生产缺省不变）、预设 `apple-slope` / `apple-slope-holdout`、第 29 节 AN / AN2、`SDNNSlopeTests`），macOS 测试 run #32 绿（`4e41a41`，T38 实验室代码验证过）；回放 run #33（`e5aa46a`）派了但没分到 runner（B6）；**Linux 预览选中 f 0.20 · g 1、留出全过，第二部分已写（ModelEngine 2.16.0，第 2 节车道 I 行）**；恢复后照 B6 的清单补：`--preset apple-slope --output docs/replay-results.md;--preset apple-slope-holdout --output docs/replay-results.md;--associations --preset full --output docs/replay-results.md;--preset holdout --associations --output docs/replay-results.md` → T37 → T35 其余 / T33b 排后。④ 顺序按 **R-P7-I22**（owner 2026-09-26 采纳）：推送精度与检出延迟是产品指标；
     Mac 分支推上来后 T11、T12 与 T26、T20 优先；只影响画面的参数放宽预注册（推送相关的照旧严格）。
   - **T32 与计划的偏差**（有意）：计划写的是新的 `NightlySource` 协议、改 `SettlementCoordinator`；实际做法是 `AppleNightlyReader` 直接实现 `WhoopReading` / `WhoopBackfillReading`，结算协调器、回填、引擎服务一行不改（WHOOP 路径逐位不变的证据最强）。夜间来源按 R-P7-I10 **现算不落盘**（`AppEnvironment.resolveNightSource`）：选过用选的；否则库里最新周期是 `aw-` → Apple Watch、是 WHOOP 的 → WHOOP；库空时看 WHOOP 令牌。
   - **T32 的已知缺口**（留给后续任务，别当成已做）：① 设置里没有「换夜间来源」的入口；已有 Apple 历史的人再连 WHOOP 不会自动换（R-P7-I10 的有意选择），要等设置入口（随 T35 或单列）。② 明确换来源时库里两种周期并存，引擎、年龄、报告都读全部周期——换来源那一夜的 `hardwareChanged` 与按来源过滤还没做（计划 T32 测试清单「换来源」一条）。③ `AppleNightAssembler` 的 `deviceChanges`（换表）还没接进 `FeatureRowBuilder` 的硬件更换（T33）。④ UI 仍按 WHOOP 写（「WHOOP 未连接」提示等），T35 / 阶段 6 UI 改。⑤ iOS 27 的「有限历史」`earliestAuthorizedSampleDate` 没接（SDK 26.2 没有这个符号）。⑥ 14:00 临时结算、`corrected` 走的是协调器现有逻辑（Apple 记录的 `updatedAt` = 该夜观测的落库时刻，内容变了才变），没有单独的 Apple 测试。
   - 已知坑（写测试时）：`#expect(a == 7 * 3_600)` 这种右边是纯整数字面量算式的，宏把两边分开求值，右边按 `Int` 算、与左边的 `Double` 比较恒为假——写成 `7.0 * 3_600`。
   - 已知坑（写测试时）：Swift Testing 的 `#expect` 里不能用键路径当谓词（`allSatisfy(\.x)`、`contains(where: \.x)`），宏展开会报「call can throw」，改成闭包或先算出结果。
   - **T36 / T35 的已知缺口**：没有结算时字幕沿用「等今晨数据」句（没有专门的「第一晚」文案，阶段 6 UI 定）；`FocusSessionService`、`TriggerHub` 里 catch `noSettlement` 的分支成了死代码（无害，留着）；TRAINING 标签与动作 D 的 strain P90 在 Apple 下没有来源（等 T33b 的 `daytimeLoad`）。T35 其余（2026-09-26 盘点）：Insights 的 HRV 质量慢波一条已只对 WHOOP（`52acf10`）；睡眠时长带、动作 C 的睡眠需求已按个人 28 夜中位；实验的饮酒调节项在没有 journal 时本来就不出（按缺失）；场景的「睡眠 RHR + 8」回退本来就读行里的睡眠 RHR，与来源无关（只改了注释）。**剩下的都要 `FeatureRow` 的新字段**：`daytimeLoad`（TRAINING、动作 D、实验的 TRAINING 调节项）与 `hrvSampleCount`（Insights 的 HRV 质量按样本数），随 T33b 一起加；AgeEngine 的 `dataNotes` 标来源（计划草图里的字段，AgeEngine 现在没有这个输出，随 T35 收尾定形状）。
   - 回放节号：第 20、21 节预留给 T11、T12（R-P7-H6），车道 I 用第 23（T29 现行，`replay-results-p7-29`）、24（T33a，`p7-33`）、25（T33c 诊断，`p7-33c`）、26 节（T33d，`p7-33d`）；中断车道若也占了 23，合入时按合入顺序重排节号（标记按任务号，不会撞）。

## 6. 给 owner：把 Mac 上的进度推到 GitHub

在 Mac 的仓库目录里，终端跑两行（不需要 Claude；owner 的 Mac 端 Claude 没额度也能做）：

```sh
git fetch origin claude/gifted-ride-wodtmy && git show FETCH_HEAD:tools/push-mac-progress.sh > /tmp/push-mac.sh
bash /tmp/push-mac.sh
```

脚本（`tools/push-mac-progress.sh`）不切分支、不改工作目录与本地分支：每个 worktree 的未提交改动连同被忽略的 SDD 账本 `.superpowers/` 用临时索引
打成快照提交，推到 **`mac/wt/<分支名>`**（detached HEAD → `mac/wt/detached-<目录名>`）；全部本地分支原样推到 **`mac/br/<分支名>`**。不推 main、
不 force；不提交真机库的拷贝（`*.store`、`*.sqlite` 及 -wal / -shm）。跑完把「贴回给 Claude」下面的输出贴回云端会话。
**接手的 agent**：中断车道的进度在 `origin/mac/wt/*`（含未提交改动的快照），逐条盘点（第 5 节第 3 条）；已提交的历史在 `origin/mac/br/*`。

## 7. 调研记录（车道 I 的依据）

- 规格 4.2：夜间全部特征（睡眠 RHR、rMSSD、呼吸率、皮温、SpO2、睡眠分期与 TST、strain）唯一来源是 WHOOP；日边界以 WHOOP `cycle_id` 为键（规格 4.3，`FeatureRowBuilder`）；没连 WHOOP 时回填停在 `BackfillIssue.whoopNotConnected`。Apple 腕温、SDNN 当初按「不戴睡」「误差大」删掉。→ 今天只戴 Apple Watch 的用户什么都看不到。
- 性别已分的地方：HRV 先验（`FeatureModelSpecs` 的 ln rMSSD 幂律）、女性皮温刻度下限 0.3 °C（`BaselineOptions`）、黄体分层、周期相位协变量（`CovariateBuilder`）、生命表、HUNT VO2 常模、参考 RHR（`AgeParameters`）。
- **HealthKit 与 app 层**（2026-09-26 调研，行号以 `9dea04c` 为准）：
  - Mac 的工具链是 **Xcode 26.3 + iOS 26.2 SDK**，iOS 27 的符号（`heartRateVariabilityRMSSD`、`zoneGroupsByType`）编不进来（`HealthKitQuerying.swift:466-479` 已有先例）。
  - 夜间 Apple 数据**一项都没读**：`sleepAnalysis` 只用来问「WHOOP 最近 12 小时写过睡眠没有」（`TriggerHub.swift:221-232`），不读分期；呼吸率、腕温、SpO2、HRV 均未读。
  - 结算从 `whoop.recentCycles()` 开始（`SettlementCoordinator.swift:337`），没有周期就停；`SceneService.loadContext` 没有结算就抛 `noSettlement`（`SceneService.swift:293-295`）→ 连只用 Apple 白天数据的位置与姿态也不画。**快速收益**：让场景在没有结算时也能画（审核员没有 WHOOP 时至少看得到东西）。
  - 引导第一步是 WHOOP（`OnboardingFlow.swift:11`），可跳过但跳过后什么都没有；阶段 6 R-P6-20（试用在连好 WHOOP 之后开始）与 Q4（审核备注写明需要 WHOOP + Apple Watch）要随车道 I 重议。
  - `docs/market/whoop-developer-inquiry-draft.md:21` 对 WHOOP 说「只有 Apple Watch 不够用」，与车道 I 矛盾，发信前要改。
  - 生殖健康：`HealthReadItem.swift:12-21` 有四步实施注释；受众机制 `HealthReadAudience.femaleProfile` 与 `additions(for:)` 已在；`Insights` 的「周期建模暂停」标注已预留（`SeriesInputs.reproductivePauses`，现恒空）。**消费方 T12 在 main 上还没有**（`MenstrualAnchor` 仍是旧的取模逻辑），在中断的 T12 分支里。计划里「教练导出不含生殖区间」（第 1944 行）与「不进导出」（第 905、2215 行）措辞冲突，实施时统一为不进导出。
  - ~~没有 `PrivacyInfo.xcprivacy`~~：2026-09-26 已补（app 与 widget 各一份，不追踪、不收集、UserDefaults 理由 CA92.1 / 1C8F.1；`app-build` 检查两个包里都有），在工作分支上待合入。
  - 车道 I 的改动量（大 → 小）：以 Apple 睡眠为键的日边界与行（XL）→ 特征语义与重新验证（XL：SDNN ≠ rMSSD、腕温是相对基线的偏差而 `FeatureRow.skinTemp` 是绝对值、SpO2 稀疏、睡眠 RHR 要从睡眠区间内的心率桶算、没有 strain 与打分态）→ Apple 结算路径（L）→ 无结算也画场景（M–L）→ HealthKit 新读项与来源白名单（M，美版 SpO2 可能由 iPhone 计算，来源要实机核）→ 身体年龄输入（M）→ 组合根的来源模式（M）→ 引导与 UI 文案（S–M）→ plist 与文档（S）。
- **数据层**（2026-09-26 调研）：
  - 夜间 / 日边界 / 行键 / 结算触发全来自 WHOOP；没有任何「夜间来源」抽象，唯一的来源枚举是 `WorkoutSource { whoop, appleWatch }`。`AppleDailyRecord` 也以 WHOOP `cycleID` 为键、窗口来自 WHOOP 睡眠，所以连 Apple 白天数据都不落库。
  - **关键坑**：`CovariateBuilder` 的回归列要 strain（60 天窗 ≥ 14 个值）；strain 恒缺 → 协变量永不建立 → `FeatureFilter` 对 ln rMSSD 与睡眠 RHR 取 `UpdateMask.none`，**这两个特征永远不进滤波**（`FeatureFilter.swift:84-91`）。车道 I 必须给 strain 替代量或让该列结构上可缺。
  - 其他 WHOOP 语义：`isScored` / `isCalibrating` 管着观测、检测器、冷启动与年龄的计夜；没有 SWS 时 `hrvNoiseMultiplier` 恒 ×4；皮温先验 33.5 °C 是 WHOOP 腕部绝对值；R1 用 REM；TRAINING 标签用 strain，TRAVEL 用周期时区；ActionEngine 的睡眠债触发用 WHOOP `sleepNeeded`；`CrossSourceRHRCheck` 在单持时无意义。
  - **改动最少的方案（车道 I 计划的出发点）**：从 HealthKit 合成与 WHOOP 同形的 `CycleRecord` / `SleepRecord` / `RecoveryRecord`（新 `CycleID` 命名空间如 `aw-…`，不能与占位行的 `missing-` 冲突；周期 = 主睡眠入睡到下一次入睡），`FeatureRowBuilder`、`DayBoundary`、`EngineService`、年龄与 `Insights` 基本不动；工作集中在：HealthKit 读睡眠分期与夜间生理、结算协调器换成「夜间来源」协议（就绪 = 手表在主睡眠结束后同步且有生理样本）、回填的 `.whoop` 阶段换成按来源、引擎语义（strain 列、打分态、HRV 噪声、先验与单位）升版并回放复验。存储不必升 schema（`ObservationKind` 是字符串，按 kind 存 JSON）。换来源的那一夜复用 `hardwareChanged` 作阶跃标记。
- **引擎与回放实验室**（2026-09-26 调研）：
  - 除 strain 外的第二个关键坑：**确认层的红色要求呼吸率或皮温在当夜或前两夜 z ≥ 2**（`EngineRunner.swift:245-256, 530-552`）。Apple 的呼吸率 / 腕温缺或稀时，红色会被压住并记「次要门无法评估」。
  - 写死了 WHOOP 特性的常量：SWC 带下限 0.06（WHOOP 对 ECG 的 ±5.9%）、ln rMSSD MCID 0.075、睡眠 RHR 个人范围下限 1 bpm（WHOOP 给整数）、SWS < 30 分 HRV 噪声 ×4、校准夜 ×4 并排出检测、皮温先验 33.5 °C、REM 900 s 与 TST 1800 s、+4 / +2 bpm 与 SpO2 0.5、训练者 HRV 先验 +0.25（来自 WHOOP 会员）。`UserProfile` 没有设备字段 → 车道 I 要给档案或快照加「夜间设备」，按它选参数表（ModelEngine 升版、全量回放）。
  - `lnRMSSD` 键名是存储契约，别改名；Apple 有 RMSSD 就喂 RMSSD，只有 SDNN 则要另一套先验、SWC 下限与 MDC / MCID。
  - 回放实验室没有「设备测量层」（读数 = 潜在生理 + 噪声，唯一的设备效应是睡眠 RHR 取整与 `.whoopStep`）。接入点：新随机流（16 号起，只追加，R-P7-43）分配设备 → 在 `PhysiologyModel` 建 `NightObservation` 处加 Apple 读数层（自己的流，仿 `DaytimeHeartModel`，不进 `NightDraws`）→ Apple 缺失模型（夜里充电、HRV 稀、腕温头几夜没有、SpO2 / 呼吸率稀）→ Apple 版 `RecordAssembler` → 报告加队列维度与预设。最省的成对做法：`DataVariant.appleWatch`，同一个人同一段生活分别用两种设备测。
  - 性别：女性皮温下限 0.3 °C 对**所有**女性生效（含避孕）；引擎分不出激素避孕（撤退性出血照样打 LUTEAL）——T12 与 R-P7-I4 解决。
- **Apple Watch 夜间 HealthKit 数据**（2026-09-26 外部调研；[H] = 读过 Apple 文档，[M] = 二手多源，[L] = 单一来源或推断）：
  - Apple 的 Readiness、Sleep Score、Health Age、Training Load **都不在 HealthKit** [H] → 只能用原始量自己算（本来也是这个设计）。
  - **HRV 是车道 I 的最大问题**：`heartRateVariabilitySDNN` 每夜只有几条，对胸带 MAPE 约 29% [M]；`heartRateVariabilityRMSSD`（「Recovery HRV」）是 iOS / watchOS 27 的类型 [H]，据报只有 **Series 12 与 Ultra 4** 写 [M]，而且要 **Xcode 27 SDK** 才编得进来（Mac 是 26.3）。坡度档（SWC 带）只读 ln rMSSD → 旧表的一眼画面靠不住，要 owner 定支持范围（车道 I 计划的开放问题）。
  - 睡眠：`sleepAnalysis` 分期自 watchOS 9；awake 只在睡眠样本之间；watchOS 11 起不写 inBed；≥ 1 小时的非计划睡眠也记（小睡）；用 `HKMetadataKeyTimeZone`；分期对 PSG 的一致性中等（κ 0.53）[H/M]。
  - 睡眠 RHR：不能用 `restingHeartRate`（白天静坐估计、会被替换）[H]；Series 12 前夜间心率采样间隔未公开（约 5 分钟？[L]），Series 12 每 5 秒 → 取睡眠区间内最低约 10% 心率的均值或后半夜中位。
  - 呼吸率：睡眠中自动写，未找到对 PSG 的验证 [L]。腕温 `appleSleepingWristTemperature`：Series 8+、Ultra、SE 3，**每夜一个绝对值**，要睡眠专注模式、约 4 小时睡眠 [H/M]；排卵回顾估计**不在** HealthKit，周期偏差（不规律等）可读 [H]。
  - SpO2：Series 6+（非 SE）；美国 2025-08 起改由 iPhone 计算，第三方能否读、来源是不是 iPhone **要实机核** [L]。
  - 负荷（strain 替代候选）：`activeEnergyBurned`（误差约 28%）、`appleExerciseTime`、`physicalEffort`（METs，watchOS 10+）、`estimatedWorkoutEffortScore`（iOS 18+，挂锻炼）[H]。
  - watchOS 27 支持 Series 9+、Ultra 2+、SE 3；更旧的留在 watchOS 26 但照样写旧类型 [M]。iOS 27 可只授权「有限历史」：`earliestAuthorizedSampleDate(for:)` 检测，基线要能从少量数据起步 [H]。
  - 生殖健康：`contraceptive` / `pregnancy` / `lactation` 自 iOS 14.3；iOS 27 新增 `menopausalState`、`bleedingAfterMenopause` [H]；没有按类型的用途说明，只要 `NSHealthShareUsageDescription` [H]；只在本机处理不算「收集」[H]。**指南 5.1.3：不得把个人健康信息存进 iCloud** [H] → 上架前核对加密备份 / 导出的去向。
  - 上架：没有条款禁止依赖第三方硬件，但审核要有硬件或演示模式（2.1），app 要能独立工作（4.2.3(i)，车道 I 正好满足），要有 WHOOP 的 API 许可（5.2.2），名称与关键词不能用 WHOOP 商标，画面不能像 Apple 的活动圆环（5.2.5）[H]。
