# SDD ledger — plan: docs/superpowers/plans/2026-09-24-phase4-algorithms.md

BASE = 124be50（main，ModelEngine 2.3.0，1708/1708）。Roger 2026-09-24：「把后端算法全做好，只剩连接和 UI 问题再跟我说」。
三条线并行（各自工作树，逐任务接力）：引擎线 T2→3→4→5；实验线 T7→8→9→10→11；信号线 T6。合并后 T12，再一次收口审查。
Task 1 已由回放实验室完成（EngineReplayLab、docs/replay-results.md 第 8–10 节）。ModelEngine 起点 2.3.0，T3/4/5 → 2.4.0/2.5.0/2.6.0。
Task 7: complete (branch phase4-experiment, 124be50..4e65282, 1731/1731; 两条变异验证通过)
Task 7: 裁定 R4-7-1: 会话被 3 小时兜底截断 → 整场所有读段不合格（规格 9.2 字面；兜底多半是忘了结束，段内是否真在读书不可信）。由 Task 8 实现者落地
Task 7: 传递给 Task 8: project.yml 的 DualVitalsKit-Package scheme 测试列表补 ExperimentTests；ExperimentFactor 已 CodingKeyRepresentable
Task 6: complete (branch phase4-signal, 124be50..0461788, 1729/1729)
Task 6: 传递给 Task 12: latestCrossSourceStatus() 只存内存，进程重启后要读 crossSourceRHR 事件或先跑一次引擎
Task 6: 收口时做: 回填加一次口径修订——日聚合缺日间 RHR 的重拉（已装机的库历史记录 RHR 为 nil）
信号线: 线末核验已派
Task 2: complete (branch phase4-engine, 124be50..007ee4d, 1715/1715; 先验中心系统权重实测 0.2–1.5%，单条尾部 4–7%，计划的 <1% 更正为「至多约 1.5%」；测试改为 200 种子统计口径)
信号线: 核验完成并合入 main（69866fd，1730/1730）。核验修：重启后 latestCrossSourceStatus 回退读库里最近一条 crossSourceRHR 事件（签名改 async）
信号线 遗留: D 与 04:00 定稿用 app 当前日历（跨时区可能错一天）；结算早于 D+1 04:00 时当天 Apple RHR 为空不补拉
Task 3: complete (branch phase4-engine-3, 007ee4d..66f90c3, 1745/1745; ModelEngine 2.4.0; Holidays.json CN 2024–2026、GB/JP/US 2024–2027)
Task 3 收口做: dv-inspect / 回放实验室的假日区域读库里 ProfileSettings（现在默认 .weekdayOnly，与手机 US 表每年约 11 夜不同）；规格 5.2 补「次日休息 → WEEKEND」规则文字；phase3/phase4 承接清单记「CN 2027 调休安排发布后发版更新 Holidays.json（2026-12-01 起落 degraded CN:2027）」
Task 8: complete (branch phase4-experiment-8, 4e65282..b5620fe, 1755/1755; Storage V4；R4-7-1 落地；FocusSession 3.2.0)
Task 8: 修真缺陷: importEnvelope 失败后 SwiftData rollback() 不撤未保存的 RawObservation → 改用独立 ModelContext 失败即丢
Task 8 收口做: App 组合根接线——ExperimentUnitService 的 planner、迟到补填回调、isRestDay 闭包接 HolidayCalendar（Task 3）、HR_base 闭包接 SceneService.heartRateBaseline()
Task 4: complete (branch phase4-engine-4, 66f90c3..7610d5b, 1765/1765; ModelEngine 2.5.0；基线/皮温趋势/SWC 带都加更换下界；快照可选字段 hardwareChangeDays)
Task 4: 裁定 R4-4-1: 硬件更换的过程噪声倍数只作用于水平分量（规格 5.7 原文「水平项」），不再作用于整个趋势块；由 Task 5 一并落地（2.6.0）。验证 ±8/±12 bpm 设备阶跃不产生长期层发现后，撤掉 Task 4 临时的「70 天不评估睡眠 RHR」补丁
Task 4 收口做: 设置页「换设备日期」入口（存当地当天 12:00）；dv-inspect/回放实验室读这项设置
Task 9: complete (branch phase4-experiment-9, b5620fe..649c1d9, 1788/1788；Python 独立实现 tools/experiment_analysis_reference.py 对拍；完整 MC 1000 条通过)
Task 9: 裁定 R4-9-1: 采纳实现者加的 minimumClaimDays = 56（回归至少 56 个有数据的日才下结论），保留规格「滞后 7」。零效应误报 11.1%/7.5% → 3.3%/4.3%，n=365 时 0.5 SD 效应检出 92%。备选「HAC 滞后 0」理论上对随机化设计也成立但违背规格字面，不采纳。56 加进计划的待校准参数表（Task 10 实现者顺手加）
Task 5: complete (branch phase4-engine-5, 7610d5b..2242d25, 1786/1786；ModelEngine 2.6.0；R4-4-1 验证通过（+8/+12/−8 bpm 阶跃 120 天内无长期层发现，真实 8 周上升照常检出），70 天补丁已撤)
Task 5: 裁定 R4-5-1: CUSUM>0 冻结 DLM 水平设上限天数（候选 10–28，回放实验室比较后选定）；缘由：2.2.0 起门挡下的确认不清零，缓慢 RHR 上升会让统计量长期 >0、水平永久冻结、长期层学不到。ModelEngine 2.7.0
Task 10: complete (branch phase4-experiment-10, 649c1d9..5acb1fc, 1811/1811；RhythmOverrides 移到 FocusSession；计划校准清单加 18 minimumClaimDays=56、19 requiredStreak=2)
Task 10: 裁定 R4-10-1: 没有新合格单元的那一周不投票（连号计数不变），避免同一批数据被看两次当成两票。由实验线线末核验者落地
Task 10 收口做: 组合根构造 ExperimentUnitService 后补 lifecycle: { ExperimentLifecycleState.load(from: defaults).modes }；alcoholCycles 需 Storage 按周期查 journal 的接口（目前 nil，调节分析缺 alcohol 项）
Task 11: complete (branch phase4-experiment-11, 5acb1fc..9abab36, 1839/1839；只算自己结束的读书会话的自评作标注；合成用户三种子收敛方向正确)
Task 11 收口做: segmentRated 的 forecastInputs 闭包需组合根接线（随 ExperimentUnitService 一起）；.slow 标签的两条收敛测试 38 s
实验线: 7–11 完成，线末核验已派（含 R4-10-1 修复）
实验线: 核验完成并合入 main（da6bb14，合并后 1863/1863，套件 210 s）。核验落地 R4-10-1（votedThrough 截止严格晚于上次才计票）
收口做: .slow 测试（MC、回放冒烟、校准收敛）改为环境变量开启，默认套件回到 1 分钟内；全量在合并前跑
R4-5-1: complete (branch phase4-engine-6, 2242d25..4f27b38, 1807/1807；L=28；ModelEngine 2.7.0；回放第 11 节：缓慢上升检出 74%→82%，+10/−0，p=0.002；红色与感染检出不变)
严重缺陷（2.6.0 起即存在，阶段 2 遗留）: 睡眠 RHR DLM 在 36/120 合成用户上数值崩坏且不恢复——regressionOnly 部分更新只收缩回归块协方差、跨块协方差留在先验值，矩阵失去正定性（TRAINING 夜与 CUSUM 冻结都走它）
裁定 R4-5-2: regressionOnly 改为对整个协方差矩阵做 Joseph 形式更新、增益里非回归分量强制为 0（Joseph 对任意增益保 PSD）；水平均值与方差不动（冻结语义不变），跨块协方差随之正确缩放。ModelEngine 2.8.0；回放验证崩坏用户 36→0
Task 12: 已派（基于 main a37dc53，分支 phase4-notify）；与引擎线 R4-5-2 并行
Task 12: complete 并合入 main（0981271，1902/1902）；currentRelabels 改 async 回退读库；周报由协调器按结算/前台重算，不挂 WeeklyJobRunner；readiness 切换 UI 未做
R4-5-2: complete (branch phase4-engine-7, 4f27b38..6c0ebb3, 1815/1815；ModelEngine 2.8.0；崩坏用户 35/120 → 0/120；长期层零假设 0.49 → 0.01/人年；缓慢上升检出 82% → 87%；推送 5.57 → 5.29；回放第 12 节；numpy 对拍 tools/regression_only_joseph.py；EngineReplayCLI 加 --null-only 一分钟健康检查)
引擎线: Task 2–5 + R4-4-1 + R4-5-1 + R4-5-2 全部完成，线末核验已派
引擎线: 核验完成（57bcdd8，补规格 5.2 WEEKEND 文字；版本链逐版指纹核对；numpy 独立对拍 8.9e-15）并合入 main；合并后 2009/2009，套件 323 s
收口加一条 R4-C-1: 居住地区（假日表）变化触发全量重放，与换设备日期同口径（现在只对新行生效）
收口: 两路已派（后端接线 phase4-closing-backend；工具/测试/文档 phase4-closing-tooling），基于 a33911a
收口 后端: complete (branch phase4-closing-backend, a33911a..904ce24, 2024/2024)。实验接进组合根（ExperimentWiring，五个输入每次现取）；回填 RHR 修订；R4-C-1 假日表身份行 _holidayTable（区域+覆盖年+SHA-256）变化 → holidayTableChanged 全量重放；journalTags(from:to:) 与饮酒调节项（最近周期 1 h 容差，裁定值）；carryover 第五节
收口 后端 裁定: 周作业只在结算成功后按周幂等运行，保持；仅 RHR 变化也重放一次，接受
收口 工具: complete (branch phase4-closing-tooling, a33911a..3e334b6)；默认套件 331 s → 65 s（门控 + ModelEngine macOS debug 用 -O，指纹逐位不变，接受）；全量 DV_SLOW_TESTS=1 145 s
两路收口合入 main（eba944b）：默认 2036/2036 67 s；全量 2036/2036 147 s；xcodebuild 零 warning
收口审查: 已派

=== 阶段 4 收口审查（eba944b）===
必修 2: (M1) 实验单元 cycleID 取最新已结算周期 → 结算前开的会话挂到昨天，合格判定与远端结局错一天；(M2) 周分析日标签只读 output.labels，看不到 R1b/R3 事后改标（TRANSIENT_IMMUNE 永不出现；未确认的临时 EXOGENOUS 永久排除）
控制者裁定: 「带着走」里凡后端的现在修——语义重放重写全部天 engineRun（不写 finding）；周报判龄按发现所在周期时刻；阶段 4 App Group 状态进加密备份；进程被杀单元补 recordSessionEnd；nextCycle 要求相邻 ≤36 h；单元记时区偏移；R4-C-2 换设备日期重起跨源 28 日窗；精神预报标签按单元去重；规格 12 模型状态损坏兜底（回退上周检查点/重新初始化并标校准中）；规格 13 与 7.4 文字按实现同步；动作引擎（规格 8）补计划并实现
UI 清单（报告给 Roger）: 实验三态显示（方法页读最近 experimentAnalysis）、跨源不一致设置页提示、换设备日期入口、通知 readiness 切换、分段自评 UI、美术

=== 动作引擎（规格 8）计划 d13e839：docs/superpowers/plans/2026-09-24-phase4b-action-engine.md，Task 13–16，约 78 测试 ===
控制者裁定: R-A1（触发 2 按规格原文不可达 → 用 6.6 表不加权等价量 + 头 60 天校准）采纳；R-A2（优先级 D > A > B > C）采纳；R-A3（B/C 在字幕显示动作原文，v1 不做中性观察句；规格 10.6 允许）采纳；R-A4（急性日字幕留空）采纳
加任务: WHOOP 锻炼拉取与落库（D 动作遵守判定需要；scope read:workout 已有），待 p4fix-engine 合入后派
p4fix-backup: complete 并合入 main（54f0787，2051/2051）；新黄金向量 GoldenVectorAppState；导入后重放快照与源设备逐字节相同
待补（Ingestion）: EngineService.resolveMode 比对 snapshot.seed == seed；EngineSeed 注释补「导入备份会换回原装机种子」
p4fix-experiment: complete 并合入 main（15746da，2049 on its base）；12 变异全抓
裁定 R4-C-3: 没戴 WHOOP 的夜之后那天的会话，按引擎行对齐到占位行（不挂到拉长的前一周期）；待 p4fix-engine 合入后做
p4fix-engine: complete 并合入 main（84878de）；ModelEngine 2.9.0；每特征每 7 天状态存快照 stateGuards、连续 3 天被拒回退、否则重新初始化并标 recalibratingFeatures 56 天；--null-only 崩坏 0、数字与 2.8.0 相同
遗留（小）: 年龄输入未读 recalibratingFeatures（后验 SD 已宽）；影子滤波器无周回退；追补换设备日期不补落旧天 engine.hardwareChange 降级事件
收尾三件（R4-C-3 占位对齐、种子比对、WHOOP 锻炼）已派，分支 p4fix-followups
p4fix-followups: complete 并合入 main（09f62ef，2102）；FeatureRowLocator 与建行同口径；占位日单元判合格；seedChanged；WHOOP 锻炼（kind whoopWorkout、回填额度 16→20、日常 remainingRequests>0 才拉）；MergedWorkoutReader 待组合根接线（交给动作引擎 Task 16）
承接（小）: 旅行途中没戴 WHOOP 的占位日不带 TRAVEL → 该日实验单元不按 TRAVEL 排除；占位日饮酒按「没喝」计
p4-residuals: complete (branch p4-residuals, f09aa2e..fa0cde0, 2162 → 2175；DV_SLOW_TESTS=1 2175/2175；EngineReplayCLI --null-only 与 f09aa2e 逐字相同、失效 0；ModelEngine 仍 2.9.0，未升版)。处理上面「遗留（小）」三条与「承接（小）」两条，未合入
p4-residuals 1 修: 占位日饮酒不再按「没喝」计——AnalysisInputs.alcoholCycles → alcoholAnswers（周期 → 是/否），没答案的单元（占位日、导入时段之外）不进 alcohol 拟合，因子门槛按实际拟合行判；主效应与其余调节项逐位不变（ExperimentAnalyzerTests.alcoholModeratorSkipsUnansweredUnits、ExperimentAlcoholModeratorTests.placeholderAndOutOfRangeUnitsHaveNoAnswer）
p4-residuals 2 修，裁定 R4-C-4: 占位日 TRAVEL——倒计时在这一行未走完，或空洞两端偏移变化 ≥ 2 h（旅行在空洞里）→ 该日单元按 TRAVEL 排除。只在分析侧判（Ingestion.PlaceholderTravel；与序列器共用抽出的 TravelCountdown，序列器纯重构），引擎标签表不变；规格 9.2、5.2 改文（PlaceholderTravelTests 对拍序列器 171 个占位、ExperimentAnalysisInputsTests.placeholderDuringTravelIsExcluded）
p4-residuals 3 修: 补登过去的换设备日期——语义性重放为旧天补落 engine.hardwareChange 降级，按（周期, key）去重（memo → 整查，同假日表那笔账）；非语义重放不补，删登记旧的留着（EngineServiceHardwareChangeTests.lateHardwareChangeBackfillsDegradedEvent；去掉去重的变异会被抓）
p4-residuals 4 裁定 R4-C-5（不改）: 年龄输入不读 recalibratingFeatures。原先的前提「后验 SD 已宽、只宽不窄」实测不成立：头两周没有观测时重新起步的 SD 窄约 10%，之后两边互有高低 ±1–4%。真正成立的是：重新初始化只可能在滤波器第一周（此后总有 ≥7 天前的检查点，第 5 天及以后坏了都走 restore），年龄最早第 28 天才解除校准中；第 28–60 天重新起步的滤波器与没坏的年龄中心、区间差都 < 0.01 岁，状态项差 < 0.02 岁。改成「校准中不进年龄」会让 RHR 贡献标灰 8 周、中心平移，反而更差（AgeRecalibrationRulingTests，3 个种子）；规格 12 改文
p4-residuals 5 裁定 R4-C-6（不改、不升版）: 影子不加周回退。坏影子（NaN / 协方差不定）之后每步都被拒、贡献步数停住，选定日该键按 insufficient 保持 0.97、不换入；主滤波器逐日输出与其余键的选定结果逐位不变；非有限 ℓ 或状态进不了落盘快照（默认 JSONEncoder 会抛错）。唯一代价是该键这次不重选，等于默认值（ShadowCorruptionTests）；规格 12 改文
