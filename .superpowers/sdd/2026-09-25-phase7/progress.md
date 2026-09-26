阶段 7（算法与数据，2026-09-25，基于 main 564812c）：计划 docs/superpowers/plans/2026-09-25-phase7-algorithms-and-data.md（28 任务 / 8 车道 / 40 裁定）
控制者裁定：★R-P7-1/2/3/9/12/28 按计划执行（Roger 授权我综合决策；UI 暂停，数据层做全）；★R-P7-18 生殖健康读取待 Roger 答复（Q2），T4 先不读这三类；Q1：hrv-tuning 已合入且维持 2.11.0（R-F3），T17 以 2.11.0 规则为基线。
UI 暂停 → 车道 B / G 的「阶段 6 Tn 之后合入」条件作废：后端接口完成即可合入，视图以后接。
先派：车道 0（T1→T2、T3）、车道 B（T8→T9）、车道 G（T4，不含生殖健康）。车道 D（T14 起）在 0 线跑的同时可起；C 线等地基闸。

车道 G · T4（HealthKit 新读项，不含生殖健康）：分支 p7-ingest，提交 41aa177，未合入。测试 2,534 → 2,569（+35，全过）；xcodebuild（iOS 模拟器）0 warning。
- 新读项（只落库，引擎不读，FeatureRowDigest 不变）：walkingHeartRateAverage、heartRateRecoveryOneMinute、pushCount（来源只收手表）；wheelchairUse（进 HealthProfileFacts，不进 UserProfile）；锻炼元数据（活动类别查表、METs、气温 °C、活动能量，锻炼仍现查不落库）；白天零步心率日聚合（复用心率桶表，≥24 桶）。
- 授权页读项表 HealthReadItem 取代两处清单；NSHealthShareUsageDescription 中英补句，测试逼新读项必有说明。
- 存储：不加 kind、不升 schema，补充字段随 appleDaily 载荷；回填 appleFieldsRevision=1 重读全部日聚合、只写补充字段、不重放。
- 裁定 R-P7-G1（生殖三类推迟，批准后一次独立改动；T12 先按 Q2「不同意」分支）、G2 零步桶含无步数样本、G3 新读项出错不拖累原有读取、G4 存储、G5 回填、G6 lr-inspect 放第 1 节、G7 实机第 5d 项、G8 活动类别表多收三项、G9 活动能量不另申请权限。
- 实机：field-validation 第 5d 项（授权页、来源、步行心率时刻、零步桶 nil/0、锻炼元数据有无、轮椅）。
- 留意：SceneEngine ActivityRecognizer.baseline 只认 steps == 0，真机上可能总退回 RHR+8（5d 项一并核）。
合并：车道 G T4 → main（2569 全绿）；worktree 清理。

车道 B · T8 + T9（个人实验，Experiment 1.0.0 → 1.2.0）：分支 p7-experiment（基于 564812c），提交 394105b（T8）、98f15d0（T9），未合入。测试 2,534 → 2,556（T8 +22）→ 2,576（T9 +20；默认 2,569，慢 7）；默认、DV_SLOW_TESTS=1、1,000 条蒙特卡洛全过；xcodebuild（iOS 模拟器）0 warning。
- T8：走动段开始（读段计划终点 = 走动通知时刻）按 π = 1 提示，提示流 = ArmRandomizer 最高位计数器（与臂流不相交）；ExperimentUnit 加 promptDecision / readingCompleted / promptAnswered；主分析集 = 合格 ∩ 被提示 ∩ 窗内（30 分）`.segmentPrompt` 应答；`.ratingSensitivity` 收任何自评、只报方向；AttritionDiagnostics（按臂完成率 / 应答率，Agresti–Caffo × m(n)，差 > 0.10 且 CS 不含 0 → 挡）；analysis-v2，口径变化清零连号、定案保留。AppCore：segmentPrompt 事件（同会话幂等）、promptPlan、NotificationPlan 只给抽中的读段挂 `notification.walk`、SegmentRatingTarget（阶段 6 T10 契约）、app 适配器注册五个后台自评动作 → segmentRated。
- T9：四态（probablyNoDifference：CS ⊂ (−0.5, 0.5)；observing 带 reason attrition / decaying / notEnoughDays）；投票 −1；ExperimentForecast（等价带功效：σ = 1 最早可达 152、π 0.8 为 316；检出与规格 9.3 一致）；Package.swift 给 Experiment 加 macOS debug `-O`（与 ModelEngine 同）。
- 零假设模拟（N = 1,000，一年、每周看，界 0.071）：有门假结论全部 ≤ 4.5%；停止依赖臂 × 状态时无门的间隔因子 7.0 / 12.3 / 17.9 / 8.9%（h = 0.005 / 0.01 / 0.02 / 0.03），有门 ≤ 0.8%；只依赖臂时无门也只有 1.9–2.8%；应答依赖状态 4.3 / 3.5%、门不挡；真效应 0.6 被判等价 0.7 / 0.5%；σ ≈ 1、n = 365 等价可达 87.8 / 86.9%（衰减也挡时 48%）。结果在 docs/replay-results.md「实验：臂依赖停止的零假设模拟」（replay-results-p7-9 标记）。
- 变异：提示改读臂 → 「与臂无关」红；去掉门 → 默认套件的「门接进四态」红、120 条完整版假结论 16.7% > 11.0% 红；等价界 ±1.0 → 模拟 4 红。
- 裁定 R-P7-B1…B11（计划第 3 节表尾）：B1 只有后面有发通知的走动段的读段才有提示决定；B2 自评关掉 → π 记 0；B3 完成严格 > 走动段开始、应答窗两端含、结束弹层一击不算应答；B4 门的计数对象与 Agresti–Caffo；B5 口径清零放 ExperimentLifecycle.advance；B6 只做通知入口的后端（UI 暂停）；B7 衰减只挡方向性结论；B8 所需单元带功效；B9 模拟的状态定义、h 网格与最坏点；B10 Experiment 的 `-O`；B11 ExperimentDisplay 四态映射（等阶段 6 T12）与 ExperimentStatusFact（等 T3 Insights）不做。
- 规格 9.2 / 9.3 同步（结局的收集与有效性门、四态、投票、等价的所需单元）；README 测试数与状态。
- 冲突面：Package.swift（Experiment 一处 swiftSettings）、README、docs/replay-results.md 末尾、计划裁定表尾；App/Adapters/NotificationResponseAdapter.swift（阶段 6 T10 以后接视图时在其上加）。
合并：车道 0 地基 T1–T3 → main（b4f744b，2639 全绿，xcodebuild 0 warning）；车道 B T8–T9 → main（2681 全绿）。
地基闸（控制者）：契约按 T3 冻结（第 4.1–4.6 节 + R-P7-59 的最小形状）；实验室基线第 16 节确认。注意：V₀ 在留出种子上红色 3.19 > 3.15 容差——这是起点，T11（A3）的采纳门槛按「调参 ≤ 3.0 且留出 ≤ 3.15」执行，A3 预期降低红色（审计估 2.58）。预注册网格随 T1–T3 冻结。

车道 G · T5（跨源 RHR 个人偏移）：分支 p7-crosssource（基于 main 3252a45），提交 04e6b7e，未合入。测试 2,681 → 2,693（+12；默认 2,686，慢 7）；默认与 DV_SLOW_TESTS=1 全过；xcodebuild（iOS 模拟器）0 warning。
- Ingestion：CrossSourceRHRCheck.status(days:restarts:) 纯函数状态机（learning → consistent / shifted → relearning；学完前不抑制；最近 14 天全在带外才 shifted；满 28 天重学；偏移 ∉ [−5, 25] 只提示）；timeline / differences / restartDays；新 CrossSourceRHRState、CrossSourceRHRTuning（production + preregisteredFallback，后者只给实验室）；CrossSourceRHRStatus 加 state、unusualOffset，suppressesRHRAlerts（仅 shifted），isInconsistent 为别名；days() 不再截断，换设备是重起点（D_d 窗不跨它、从它起重学）。
- 消费方：NotificationCoordinator、ActionSources 读 suppressesRHRAlerts（字段名 NotificationGuards.deviceInconsistent 未改）；EngineService 翻转判据 = state.kind 或 unusualOffset 变。
- 实验室：CrossSourceTally（X 表跨源行三列：旧固定带对照 / 生产 / 预注册备选），DaytimeHeartTally 的跨源部分搬走；EngineReplayCLI --cross-source 写回放第 17 节（标记 replay-results-p7-5 / -holdout）；lr-inspect 第 11 节。
- X 表（调参 / 留出）：旧固定带 → 生产：空跑被抑制的天 7% / 6% → 0%；抑制段 0.47 / 0.51 → 0.01 / 0.00 段 / 人年（预注册 ≤ 0.5 达标）；挡掉的空跑红色 52 / 58 → 0；检出的感染簇里推送全被挡 27/379、22/393 → 0；阶跃 21 天内 20/120、19/120 → 1/120、0/120（预注册 ≥ 80% 不达标，备选 0/0 也不达标）；112 夜内判出 65 / 67 → 82 / 86 人，延迟中位 30 / 29 → 36 / 36 天；阶跃后被挡红色 48/174、35/163 → 16/174、17/163。学到的偏移 4.86 ± 3.48 / 4.80 ± 3.35 bpm（90 / 92 人学完，其余手表不记白天心率），对长程真值误差中位 0.54 / 0.60，半宽几乎都取下限 5，异常偏移 1 / 0 人。旧固定带列逐位复现第 16 节 X 表。
- 裁定 R-P7-G10（日期用当地日历日串、days 不截断、重起点语义）、G11（旧事件解成学习中不抑制）、G12（状态机细节）、G13（阶跃 21 天条件结构上达不到——最早第 36 天；不采纳备选、保留主设定，停在收口闸，列了 (a)–(d) 未试跑的改法）、G14（回放第 17 节与 lr-inspect 第 11 节的位置）。
- 变异：学习期按固定带抑制 → 「学习期不抑制」等 5 条红；重学阈值 +1 → 重学测试红；推送 / 动作层改读 state.kind != consistent → 两个消费方测试红。
- 规格 4.4 与抑制表同步；README。冲突面：README、计划裁定表尾（G10–G14 插在 G9 之后）、docs/replay-results.md 末尾第 17 节（节号按合入先后，撞号改前缀）、InspectReport.sectionTitles（第 11 节在第 7 节后）、ReplayReport.Section 两个新 case。
- 留意：SceneEngine 的 RHR + 8 回退的注释仍引「跨源带 [0, +10] 的中点」（只是理由，不在本车道改）。

车道 G 合入：ad0f963（--no-ff，main 未动，合入树与已测 04e6b7e 逐字相同，免复测），已推 origin。
- 控制者对 G13：接受生产设定。21 天条件由计划自身的 28 天 D_d 窗决定、结构上不可达（最早第 36 天），属判据写错，不是规则失效；主要收益（空跑误抑制 0.47 → 0.01、被挡感染簇 27 → 0）确定。收口闸（T28）前可选：(d) 14 天窗 + 7 天连续，先在调参种子上预注册、再留出确认；不达标就维持。
- 收口待办：SceneEngine「RHR + 8」回退注释仍引旧带 [0, +10] 中点，T28 顺手改。


车道 D · T14（协变量缺失的高斯边缘化，A6，缺陷 9；ModelEngine 2.11.0 → 2.13.0，按版本线把 2.12.0 留给 T11）：分支 p7-longterm（基于 3252a45），**未提交、未合入**——采纳规则不满足：留出种子红色 3.19 > 3.15（V₀ 原样继承，本任务急性层逐夜不变）；另按宽读法 T14 预注册的「ln rMSSD 下降检出 ≥ 现行 − 2 个百分点」在调参种子的较快下降（−0.24）一格为 −2.5 个百分点（77 → 74 / 120；留出 81 → 80 过）。按「不满足就停在审查」停下，改动全部留在 worktree。测试 2,681 → 2,698（+17；默认与 DV_SLOW_TESTS=1 全过）；swift build --build-tests 0 warning；generate-project + xcodebuild（iOS 模拟器）0 warning。
- 引擎：Regressors 逐列给值与经验矩（isEstablished、columnMeans / columnVariances，旧形状 init 保留）；CovariateBuilder 三列各自判「已建立」、已建立而缺的列为 nil（入睡列的矩 = 28 日窗对当夜中位的偏移均值 / 样本方差）；FeatureFilter 缺列 F 取均值、DLMObservation.regressorVariances → DiscountDLM 观测方差加 Σ σ_j²(a_j² + R_jj)，Student-t 与方差学习照常用 V′；未建立照旧 .none。长期趋势滤波器与 δ 重选影子共用同一步。降级 regressors.missing 收窄为「未建立」，新增 regressors.marginalized。快照布局不变。
- 回放第 17 节（标记 p7-14 / p7-14-holdout，新表 AF；第 16 节冻结、命令行改写第 17 节）：入滤波夜 +8.4%（调参 79,881 → 86,571）/ +8.6%（留出 81,047 → 87,984）；一次性核对工具逐夜散列：4,080 条轨迹（2 预设 × 17 场景 × 120 人）的急性、黄、确认层统计量与 h、红、标签、SWC、行为、另两特征长期发现、SpO₂、校准、RHR z、终态改标与 2.11.0 全部相同。红 3.00 / 3.19 不变、感染检出 66% / 68% 不变、推送 5.44 → 5.47 / 5.68 → 5.68、长期层 0.46 → 0.50 / 0.50 → 0.52（T14 容差 +0.05 内）、行为 2.13 / 2.14 不变、DLM 失效 0；缓慢 RHR 上升 83 → 82% / 73 → 75%，−0.12 下降 19 → 21% / 19 → 22%，−0.24 下降 64 → 62% / 68 → 67%。
- 常驻测试：CovariateMarginalizationTests 14 条（含 2.11.0 源码算出的「去掉两个协变量 DLM 后」指纹三条序列不变、新指纹钉住）；EngineVersionFingerprintTests 的 mixed 常量与其不收带指纹按文档程序改为 2.13.0 值（旧值留注释）；CovariateTallyTests 2 条；lr-inspect 第 3 节加边缘化夜占比 1 条。变异全红：V′ 不加方差项、缺列改回整条不入滤波、入睡列均值改 0。
- 裁定 R-P7-D1…D7（计划第 3 节表尾）：D1 入睡列经验矩口径；D2 整体「已建立」、降级键；D3 V′ 进 Student-t 与方差学习；D4 缺列 β 的增益按 F̄（入睡列有 μ·R_jj 项）；D5 非有限值按缺列；D6 版本 2.13.0 / 第 17 节 / AF 表（合入时按顺序重编）；D7 逐夜核对用前后两次运行而不加引擎开关。规格 5.3 同步一条。
- 未做：README 未改、未提交（等裁定）。T11 合入后在合并结果上 rebase、重跑 full + holdout，过了再按计划提交信息提交；或 Roger 裁定「留出红色是 V₀ 继承、T14 可先合」。
- 冲突面：EngineRunner 第 2 步（两行降级）、ReplayReport.Section 与 CLI 默认节、DayTrace / UserOutcome / ReplayLab 尾部字段、replay-results 末尾、计划裁定表尾、ModelEngine.version 与 EngineParametersTests。

车道 E · T19★ + T22 + T23（Insights 数据产品）：分支 p7-insights（基于 3252a45），提交 55c1977（T19★）、7c6708e（T22）、95216fb（T23），未合入。测试 2,681 → 2,773（默认 2,765，慢 8）；每步默认套件全过；xcodebuild 0 warning。
- 不变式：10.6 全部 haze × 四档快照档 = 报告显示档（结算列故意反写）；40 天随机经 SceneService 逐日一致；两份库 15 天报告逐字节相同。变异：场景读结算列 51 红、粘性忽略上屏 6 红、相邻不算一致 / 7 日线门槛 / 缺失插值 各自红。
- 裁定 R-P7-E1…E14。控制者同意 E4（置信只看关系到 HRV 读数的 partial 原因；照 R-P7-5 字面会让年龄校准期每个 Care / Go 显示成 Steady，违背「画面跟体感走」与冻结契约）。
- 风险名单审查（T19★）已派出，按固定哈希只读审；车道同时 rebase 到 main 并把 T5 的 state / unusualOffset 映射进 dataNotes。
- 待别的车道：Z 表显示档改变占比（T16）、bodyAge（T7）、贡献因素（T20）、offSignal（T21）、步当量 / 高温 / 不适 / 高原 / 夏令时 / 周期暂停 / 实验定案日序列输入；FeelCheckInService 未接组合根（入口是 UI）；400 天序列 release < 200 ms 未量。

T19★ 风险名单审查（按 55c1977 只读）：结论「修后合入」。
- 必修：(1) HIGH 已证实——generatedAt 经 CanonicalJSON 1970 秒往返丢末位，约 25% 的结算里场景找不到自己的报告、不写 dailyReportShown，同日后补重结算会改掉已上屏的档（测试时钟都是整秒所以没抓到）；(2) 结算行与报告事件两次保存、非原子；核心失败时列退回持续档会翻已上屏的档；(3) SceneService 已上屏缓存不随删除清。
- 同批修：(4) 最后一条按写方自选的 recordedAt 排序，并发 enrich 能盖掉新报告；(5) 用 reportGeneratedAt 认上屏报告、在存储步内判粘性；(6) 升版修订原因对照上屏报告；(7) 升版检查每次启动全量重读；T22 午后入睡者起床日错挂；T23 bandsMatchEngine 跳过无带夜。
- 干净：规则与并发、5 s 时限、编码确定性、升版重放、显示档构造性质。R-P7-E4 经审稳妥（三个 partial 原因不入 HRV 带与急性层），控制者按授权批准；下游文案不得假设「partial = 低置信」。
- 已把全部九条作为一批发回车道 E，修完一次过全量验证与变异，不再二轮审。

车道 A · T6 + T7（身体年龄，AgeEngine 3.3.0 → 3.5.0、SceneEngine 3.3.0 → 3.4.0）：分支 p7-age，已 rebase 到 main ad0f963（含车道 G T5），提交 aa5a2ca（T6）、1d5713a（T7），未合入。测试 2,693（main）→ 2,717（T6 +24）→ 2,749（T7 +32；默认 2,742，慢 7）；默认与 DV_SLOW_TESTS=1 全过；xcodebuild（iOS 模拟器）0 warning。
- T6：SleepRegularityIndex.weekly 改睡眠日栅格（当地正午到次日正午）、覆盖 = 有主睡眠（按记录自己的时区判夜锚点日）、只比两日都覆盖的相邻对、可比对 ≥ 4；规律者漏 1 晚 100（旧 81）。剂量 SleepRegularityDose：Windred 2024 Table 1 五分位中位 65.10 / 75.62 / 80.99 / 85.22 / 89.80（p. 5）× Table 2 全调整 HR 1 / 0.80 / 0.75 / 0.72 / 0.70（p. 6），分段对数线性、两端平坦，参照队列中位 81.0（p. 4），数字从期刊 PDF 逐项抄录、两次核对；MetricHazardSpec.Dose（SRI 行没有「每单位 HR」）；区间加节点 ±5 平移、Table 2 CI 曲线、有限差分后验项。3.3.0 口径留作对照函数（legacyCalendarDayWeekly、legacyLinearYears）。lr-inspect 第 8 节「SRI 与漏戴」。
- T6 回放（--sri-only，不跑引擎，约 3 秒；replay-results 第 18 节，标记 p7-6）：预注册七条判据在调参与留出种子上全过。平滑 SRI 偏差（0–5% / 5–10% / > 10% 箱）−2.0 / −4.1 / −7.4 → −0.0 / 0.0 / 0.0（留出 0.0 / 0.0 / 0.1）；SRI 项年数偏差 +0.13 / +0.27 / +0.49 → 0.00；作息不规律响应 86% / 87% → 100% / 100%（留出 99% / 99%）。代价：周值可评估 98% → 91%（留出 92%）。身体年龄 SRI 项 3.4.0 − 3.3.0：均值 −0.17 岁（留出 −0.16），P10 / 中位 / P90 −0.54 / −0.13 / +0.13；剂量 +0.09、覆盖修正 −0.26；全戴 +0.12，漏戴 > 10% −0.34。
- T7：ActivityEquivalents（非步数与轮椅锻炼按 MET 折 100 / 130 步每分，扣窗内已计的步，只往上加；轮椅以推动 + 当量代替步数、低置信）；微生命步数项与触发 2 读同一 total（结算落 activityEquivalents 事件，ActionDay.yesterdayActivity；ActionEngine 不升版）；BodyAgePresentation.classify（±4 持平）；拐杖 ≥ 5 / < 4.5；4 周半衰期均龄 5.3 周 ≈ 3 个月等权窗（钉住不改）；AppPreferences.bodyAgeOptOut（备份、组件、场景 lockedBody 不带线稿、年龄行空）；VO2 高温剔除（≥ 30 °C、结束 ± 2 h，留痕进 ageWeekly、不改样本、不动校准门）与个体 SD（180 天相邻差 1.4826 × MAD / √2，≥ 8 个，夹 [1.2, 3.0]）。Apple 锻炼经新协议 DaytimeActivityReading（生产 HealthKitSummaryAdapter + HealthKitSource.total）；轮椅使用经 AgeService(usesWheelchair:)。lr-inspect 第 5 节加 VO2 剔除比例、个体 SD、非步数当量天数占比。实验室不模拟年龄，按计划以单元测试为准。
- 变异：T6 覆盖判据改回日历日 + 相交 → 7 条红（含漏 1 / 2 晚、轮班、跨时区）；只把覆盖改回相交 → 轮班、跨时区红；剂量 Q5 以上外推 → 平坦、有限差分后验红。T7 当量不扣窗内的步 → 「不重复」等 4 条红；拐杖留 4 / 3.5 → 常量表与「4.4 收起」红。
- 裁定 R-P7-A1…A12（计划第 3 节表尾）：A1 周窗 = 睡眠日 E−7…E、覆盖按记录时区；A2 计划年数式多一个负号，按本意实现；A3 分段剂量的区间三项；A4 「逐位相同」按改动触及不到的输入读；A5 --sri-only 与第 18 节、V₀ 旧口径留作对照函数；A6 一致性检查用端到端斜率；A7 锻炼读取接缝；A8 当量细节（缺省 MET 5.0 / 4.0、裁窗、总量扣减）；A9 activityEquivalents 事件让微生命与触发 2 同数；A10 VO2 剔除口径；A11 关闭身体年龄的落点；A12 SceneEngine 升版的逐位相同。
- 规格 6.3、6.4、6.6、8.1、10.2、15、16（新第 21 条）同步；README 测试数与状态。
- 没做：设置页「关闭身体年龄」开关（UI 暂停）；DailyReport.bodyAge = nil、周报与导出不含身体年龄（T19 / T24 组装时读 AppPreferences.bodyAgeOptOut，本分支没有组装器）；实机清单第 25、33 项的文字（T28 写）。
- 冲突面：README、docs/replay-results.md 末尾、计划裁定表尾、EngineReplayCLI main.swift 与 ReplayReport.Section（车道 C / D / E 若也加节）、InspectReport 节表（第 8 节）；App/AppEnvironment.swift（年龄服务装配两处）。

车道 C · T10 + T11★：分支 p7-acute（已 rebase 到 ad0f963），fff65e0（T10 注入点 + 三阶段预注册格，生产逐位不变）、e75945e（AE 表、回放第 19 节、R-P7-C1…C11、README），未合入。测试 2,693 → 2,731；全过；0 warning。
- 预注册选出 3-03（MAD、RR 下限 0.3、男皮温 0.2、ln 0.05、z 基 R1 判据）：红 3.00 → 2.40 / 3.19 → 2.62；检出 379 → 388 / 393 → 386（留出 −7 簇、−1.2 pp）；推送 5.44 → 4.90 / 5.68 → 5.17；长期 0.46 → 0.44 / 0.50 → 0.52；失效 0。按控制者派发时的「两组检出 ≥ 现行」不采纳（计划原 −2 pp 容差本会过）。合并两组检出 767 → 774。
- 亚组：女·未记录·黄体仍最高（6.69 → 6.38 / 8.81 → 8.43），留给 T12。
- 控制者决定（不看完留出再放宽规则）：第 4 轮预注册，先提交规则再跑——基底 3-03 / 3-06 / 3-08 × 红阈倍数 {1.00…1.25} 共 18 格，只在调参种子上选（红 ≤ 3.0、推送 ≤ 6、长期 ≤ 2、无失效，取检出最大）；另取 3 个从未跑过的新种子做干净确认。(i) 赢家在留出与新种子上都红 ≤ 3.15 且检出 ≥ 同种子现行 → 采纳；(ii) 否则 3-03 若在新种子上严格达标 → 采纳；(iii) 否则维持生产，T10 仍作基础设施合入。采纳则等 T14（2.12.0）合入后 rebase、升 2.13.0。

车道 A 合入：9242bc8（--no-ff，合入树与已测 1d5713a 相同，免复测；2,749 测试），已推 origin。回放节号重排：A = 第 18 节，D（T14）→ 第 19 节，C（AE / 第 4 轮）→ 第 20 节。
- 待车道 E 接：T7 的 BodyAgePresentation.classify 与 AppPreferences.bodyAgeOptOut 进 DailyReport.bodyAge（关闭 → nil）；周报 / 导出不含身体年龄（T24）。

车道 D · T14 收尾（控制者裁定采纳，R-P7-D8）：rebase 到 main 9242bc8（T5、T6–T7 已合入），版本改 **ModelEngine 2.12.0**（按合入先后，T11 取下一个号），回放节改**第 19 节**（第 17 节 T5 跨源、第 18 节 T6 SRI；表 AF 不变）。提交 98b5059（p7-longterm，一个提交，计划的提交信息、「ModelEngine +1」→「2.12.0」），**未合入**。
- 在 rebase 后的树上重跑 full + holdout：数字与 rebase 前逐项相同（其余车道没有动 ModelEngine）。AF：入滤波夜 79,881 → 86,571（+8.4%，调参）、81,047 → 87,984（+8.6%，留出）；红 3.00 / 3.19、感染检出 66% / 68%、行为 2.13 / 2.14 不变；推送 5.44 → 5.47 / 5.68；长期层 0.46 → 0.50 / 0.50 → 0.52；DLM 失效 0。
- 测试 2,749 → 2,766（+17）；默认、DV_SLOW_TESTS=1 全过；swift build --build-tests 与 xcodebuild（iOS 模拟器）0 warning。
- 解决的冲突：README（测试数、T5 / 车道 A / T14 段并存、第 17–19 节说明）；计划裁定表（R-P7-G10…G14、A1…A12 与 D1…D8 都留）；EngineReplayCLI（--cross-source、--sri-only 与默认第 19 节并存，改按 preset 判，smoke 照旧可用）；ReplayReport.Section 与 ReplayReportTests（第 17、18、19 节六个 case）；replay-results 末尾（第 17、18 节原样，T14 节改号第 19）；版本测试 2.12.0。裁定 R-P7-D6 按新号改写、R-P7-D8 新增。

车道 D T14 合入：f268d9f（--no-ff，合入树与已测 98b5059 相同；2,766 测试），已推 origin。ModelEngine 2.12.0；回放第 19 节（AF 表）。
- 派出：T12★（p7-menstrual；Q2 未答 → 走「未批准」路径、门控机制在、HealthKit 源留一处接缝；R-P7-21 续跑做成通用「最早受影响夜 → ≤ 它的检查点」，给 T15 复用；回放预计第 21 节）、T16（p7-hysteresis；Z 表预注册 m × n；急性逐夜不变；回放预计第 22 节）。版本按合入先后；T15 等 T12 合入后开（复用续跑机制），T17 / T18 随后。

车道 E 合入：3825b19（--no-ff，合入树与已测 6bd4ce9 相同；2,877 测试，默认 2,869 + 慢 8），已推 origin。提交 1c48970 T19、ea090a1 T22、b0749d5 T23、9690be0 T5 数据说明（E15）、b45fc74 风险审查九项修复（E16…E20，E4 经控制方批准）、6bd4ce9 bodyAge（E21）。变异：撤修复 1 / 2 → 新端到端测试红。
- 行为变化：找不到上屏报告且新结果无档时，保持上屏的档、haze 清、置信 low；图上的 7 日线在前 28 夜就出、只扣带。
- 未做：序列的步当量与高温 VO2 剔除来源（T7 已在 main，可接）。
- 派出：T24→T25（p7-digest；导出只在用户主动操作、仍加密；身体年龄关闭时周报与导出都不含；T17 留接缝）、T26（p7-forecast；命中率要够样本 + Wilson，不凭少量标签造校准）。T27 等 T18（W 新来源），其余部分可先做。

T16 合入：9dea04c（--no-ff，合入树与已测 4dd2f26 相同；2,910 测试），已推 origin。ModelEngine 2.13.0、AgeEngine 3.6.0；回放第 22 节（Z 表）。预注册选 (m, n) = (0.1, 1)：翻档 63.2 → 52.4 / 62.9 → 51.8 次每激活人年；首次入 Care 延迟中位 +1–2 夜（配对中位 0）；红黄逐夜不变。C5 不提请。
- 收口待办：每月约 4.4 次翻档仍高于 ≤ 4 目标（实机第 30 项、校准清单第 61 条）；Z 表「显示档规则改变天数占比」归 T19 补（T28 前）。
- 版本线更新：T11 若采纳 → 2.14.0（第 20 节）；T12 → 下一个空号（第 21 节）；T17 → 下一个空号（第 23 节）。
- 派出：T20（p7-explain；T15 的身体不适标签留空接缝；裁定号 E40 起）、T17（p7-longterm-inference；AC 表预注册，调参选、留出确认）。
