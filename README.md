# Longroad

Longroad (codename during development: DualVitals)

Apple Watch Series 12 + WHOOP 5.0/MG 双持的个人身体机能 app。纯设备端，iOS 26 起可装（iOS 27 才有的功能按系统版本开关），Swift 6.2 + SwiftUI + SwiftData。

## 它是什么

一眼产品，不是数据产品：打开 app 或看一眼组件，只有一个卡通小人在山坡上——坡度是身体今天的阻力，小人走到哪是今天走到哪，天空是接下来一到三小时的精神预报，点一下他才给你一行精确的年龄差值。底下跑的是基准年龄、微生命、急性变化检测、两过程精神预报与活动识别，全部在设备端、全部规则可审计，但画面上不出现任何度量数字；要深挖数据，去 WHOOP 与健康 app。

## 项目状态

**改名**（2026-09-25，[阶段 6 计划](docs/superpowers/plans/2026-09-24-phase6-graybox-ui.md)裁定 R-P6-33）：产品名 Longroad（App Store 名「Longroad: Daily Readiness」），标识符前缀 `com.longroad.app`（App Group `group.com.longroad.app`，URL scheme `longroad://`，WHOOP 回调 `longroad://whoop/callback`，内购 `com.longroad.app.unlock` / `.trial14`），包 `LongroadKit`，Mac 工具 `lr-inspect`；同时加入应用图标（`App/Assets.xcassets`）。新 bundle id 是另一个 app：改名前装在手机上的那个的数据要经加密导出 / 导入迁移。

阶段 1–3 已合入；阶段 4 的后端算法全部完成（2026-09-24）：个人随机化实验（按读段抽臂、中心化回归 + 滞后 7 天 Newey–West、置信序列与三态）、
精神预报自评校准、公共假日（CN / GB / JP 静态表，US 按 OPM 规则生成、不过期）、WHOOP 换设备、δ_level 第 12 周重选、跨源 RHR 一致性检查、通知决策，以及
确认层冻结上限 28 天（R4-5-1）、`.regressionOnly` 的全矩阵 Joseph 更新（R4-5-2）与规格 12 的模型状态损坏兜底（坏了的特征回退到上一周的
状态或重新初始化并标「校准中」）；实地核对 1 之后 SWC 带建立后每天以最近 28 行重算（R-F1），长期层加夜间 ln rMSSD（R-F2：专用趋势滤波器、MCID 0.075，比 4 周更长的 HRV 趋势进周报）——`ModelEngine` 2.11.0；它的四个旋钮（趋势折扣、可信水平、节拍、幅度门）在 ln rMSSD 月尺度慢波动空跑与 110 个设定的网格上回放后保留 R-F2 的值（R-F3：约束内最好只多检出 8 个百分点，版本不变）。阶段 4b 动作引擎（规格第 8 节，`ActionEngine` 1.0.0）已合入：结算后的日动作
决定（粘性 + 安全降级）、采纳判定、派生触发的一次性校准、字幕行与 20:00 晚间条目（`SceneEngine` 3.3.0）、周报的「一件事」W；收口闸补了
回填窗上的校准（R-A25）、上不了屏的决定可被替代（R-A26）与档案重建时新旧服务实例的重复落事件。阶段 5 C 线（运维加固）：US 联邦假日按规则生成（R-P5-C1）、`finding` 事件去重（R-P5-C3）、WHOOP 限流与轮询节制（`Retry-After`、确定性抖动的退避闸、每台装机每天约 8–12 次请求，R-P5-C4 / C5）、设备端脱敏诊断包（MetricKit 存档 + 用户主动分享的报告，R-P5-C2）。Swift 包 `LongroadKit`：
16 个库（进 app / widget；阶段 6 起多一个只进 app 的呈现层 `AppPresentation`，阶段 7 起再多一个只进 app 的数据产品包 `Insights`），加 Mac 端的 `InspectCore` / `lr-inspect`（真实数据核对）与 `EngineReplayLab` / `EngineReplayCLI`（回放实验室），
测试共 3,300 个（macOS run #52，2026-10-02；默认快速套件，完整规模的慢测试在全量模式里跑，见「测试」），另有 21 条 XCUITest（`LongroadUITests`：冒烟、关键流程、截图巡览、无障碍审计）。
**阶段 7 地基**（算法与数据，[计划](docs/superpowers/plans/2026-09-25-phase7-algorithms-and-data.md) Task 1–3，分支 `p7-foundation`）：回放实验室换成阶段 7 人群
（Bull 2019 水平的周期变异、激素避孕与宫内节育器、晚登记与漏登的逐日锚点、夏令时、晚间咖啡因与晚锻炼、白天零步心率；新场景高原行与 WHOOP 读数阶跃），
V₀ 引擎（2.11.0，未改）在它上面的「现行」与新表（SRI 漏戴、按相位分表、高原与夏令时、白天心率与跨源、急性诊断、行为与心肺真值）在回放报告第 16 节，
调参种子与留出种子各一份；新包 `Insights` 冻结数据产品契约（`DailyReport`、每夜覆盖、置信三档、与线稿态同源的 haze、统一样式目录、周报 v2 与导出、关联、打卡）。
**阶段 7 车道 G · Task 5**（跨源 RHR，分支 `p7-crosssource`，裁定 R-P7-22、R-P7-G10…G14）：`CrossSourceRHRCheck` 的固定带 [0, 10] 换成个人偏移——
重起点（第一天、WHOOP 换设备）起满 56 天且 ≥ 28 个 D_d 学完（中位 ± max(5, 3 × 1.4826 × MAD)），学完前不抑制；最近 14 天全在带外才 `shifted`
（抑制 RHR 推送），持续 28 天重学；偏移在 [−5, +25] 之外只提示。`CrossSourceRHRStatus` 带四态 `state` 与 `unusualOffset`，设置端口与 `lr-inspect`
第 11 节可见，推送层与动作层读 `suppressesRHRAlerts`（语义同旧 `isInconsistent`；旧事件按学习中读）。回放第 17 节（引擎未改）：空跑抑制段
0.47 → 0.01 段 / 人年、检出的感染簇里推送全被挡 7% → 0；预注册的「WHOOP +6 bpm 阶跃 21 天内判出 ≥ 80%」结构上达不到（28 日窗 + 连续 14 天，
最早第 36 天），主设定与备选都不达标，生产保留主设定、停在收口闸（R-P7-G13）。
**阶段 7 车道 A**（身体年龄，计划 Task 6–7，分支 `p7-age`）：SRI 漏戴按缺失——周值改以睡眠日（当地正午到次日正午）为栅格、只比较两日都覆盖的分钟
（规律者漏 1 晚不再 100 → 81），剂量改为 Windred 2024 五分位的分段对数线性、中位以上平坦、参照队列中位 81（`AgeEngine` 3.4.0）；
回放 `--sri-only` 上平滑 SRI 的漏戴偏差从 −2.0 / −4.1 / −7.4 分降到 0.0（调参与留出种子，预注册判据全过），身体年龄 SRI 项平均年轻 0.17 岁。
Task 7（`AgeEngine` 3.5.0、`SceneEngine` 3.4.0）：微生命步数项与动作触发 2 读「活动步数」（骑行、游泳等非步数锻炼按 MET 折步当量、扣去锻炼窗内已计的步；
轮椅使用者以推动次数代替），身体年龄 |显示 Δ| ≤ 4 呈现为「与同龄人持平」、拐杖 ≥ 5 才出现，可在偏好里关闭（数据面已做，设置页开关随 UI 阶段），
VO2 max 高温锻炼后的估计剔除并留痕、单样本 SD 按人估。
**阶段 7 车道 D · Task 14**（协变量缺失的高斯边缘化，分支 `p7-longterm`，裁定 R-P7-23、R-P7-D1…D8，缺陷 9；`ModelEngine` 2.11.0 → **2.12.0**）：
第 5.3 节三个协变量（前一白天 strain、当夜 TST、入睡偏移）的历史统计量已建立而当夜缺了某一列时，ln rMSSD 与睡眠 RHR 的观测不再整条丢掉——
缺列的回归量取经验均值、观测方差加 Var(x_j)·(a_j² + R_jj) 后照常入滤波（冷启动约 14 夜照旧只累积）；降级 `regressors.marginalized`，
`lr-inspect` 第 3 节列边缘化夜占比。回放第 19 节（新表 AF）：入滤波的 HRV / RHR 夜 +8.4%（调参）/ +8.6%（留出）；红、黄、行为层与感染检出
与 2.11.0 逐夜相同（4,080 条轨迹核对），长期层 +0.04 / +0.02 每激活人年，DLM 失效 0。
**阶段 7 车道 C · Task 12**（月经周期，分支 `p7-menstrual`，裁定 R-P7-17…21、R-P7-M1…M11；审计第 3 项，缺陷 6、10、12；**未采纳**，`ModelEngine` 仍 2.12.0）：
新周期模型 `CycleModel`——黄体 = 从预测下次往回数 13 夜、超期 1–7 天仍黄体、之后与锚点过期 60 天为未知，不取模，只看不晚于当夜的起点（as-of）；
生殖区间没读到时（`ReproductiveStatusCoverage.unavailable`）宫内节育器规则对所有人，已登记周期 ≥ 3 且 CV < 20% 才建周期（HealthKit 的读取见车道 I T34：
`App/ReproductiveStatusWiring.swift`，只在锚定规则下读）；四种黄体期处理（分层 / 扣个人相位偏移 × LUTEAL 在不在 R0，`MenstrualTuning`）；锚定的回归 Fourier
（`StateBlock.anchoredFourier`，相位未知的夜 F = 0）；锚点变化从最早受影响夜之前的检查点续跑（`EngineService.earliestAffectedDay`，锚定规则下，T15 复用）。
回放第 21 节的预注册 V 表网格没有可行格——全人群红色 3.000 → 3.14–3.31、激素避孕组仍被打 LUTEAL（Q2 未获批时必然）——所以
`MenstrualTuning.production` 维持旧规则，生产与 main 逐位相同；有记录女性的感染检出 57.7% → 最高 69.3%、「未记录·黄体期」一格（6.69）结构上不变，
等风险名单审查。`lr-inspect` 加第 10 节「周期相位与门控」（只列比例）。
**阶段 7 车道 E**（数据产品，分支 `p7-insights`，Task 19）：每个结算周期一份 `DailyReport`（覆盖、基线深度与「暂定」、haze、置信、持续档与显示档），
在结算里与 `statusTier` 同一步建好并落 `dailyReport` 事件——画面、会话节奏与实验协变量都按这份报告的显示档与 haze 画（`SceneInputsBuilder`），
两边不会矛盾；显示档 = 持续档经「基线暂定时向 Steady 收一档」「可能不对劲时不给 Go」「很可能不对劲时 Recover」，只动画面；
已上过屏的当日档粘住，WHOOP 事后重算、回填、引擎升版只追加修订（`dailyReportShown` 记上屏、指明画的是哪一份，`InsightsService` 补齐动作行、数据说明与身体年龄——Task 7 的呈现类别，关闭身体年龄时没有——、
升版后重算历史并标注，查过的版本记在 App Group 里）；结算行与报告在库里一步写、一次存（结算时刻截到整毫秒，报告与结算按 1 ms 容差对应）；
报告没建成时上过屏的周期保持上屏的档，否则退回持续档，画面按结算画（`insights.reportFailed`）；数据说明带上 Task 5 的跨源状态（学习 / 重学、偏了、偏移不寻常）与 28 天内换 WHOOP。
`lr-inspect` 加第 12 节「数据产品分布」。
Task 22：一键感觉打卡的数据层（`FeelCheckInService`：`feelCheckIn` 事件全留、早中晚时段、同时段后写覆盖前写；与今晨显示档相邻即一致、
两头相反才算分歧；近 60 条早上打卡的一致率与 Wilson 区间，< 20 条不出；精力作精神预报标签，只落、不改校准），报告带上当天的感觉摘要
（打卡按主睡眠醒来的当地日挂到报告上，夜班也对）。
Task 23：图表序列（`InsightsService.series`：16 个指标一张样式表，每天一个点、缺的天就是空、不插值；7 日线、个人带——SWC 带与滞后典型范围用引擎同一个
公开函数重算、与引擎当日判定逐夜对拍——离群只标不删、来源设备与代次、不确定度、标注；摘要「最近一周对前四周」过门槛与噪声才说高低，
换了设备只比更换之后的点），`lr-inspect` 第 12 节加各指标近 12 个月的覆盖率与判定。
**阶段 7 车道 D · Task 16**（坡度档滞回，分支 `p7-hysteresis`，裁定 R-P7-26、R-P7-27、R-P7-H1…H7；`ModelEngine` 2.12.0 → **2.13.0**、
`AgeEngine` 3.5.0 → **3.6.0**）：SWC 状态加「持续带位置」（`SustainedBandState`，随快照持久化，检查点续跑 = 全量）——7 日均值越过带沿外
m 个半宽、连续 n 个可评估日才换档，回带内同理；候选按方向累计（滞回不造出上坡直接变平地），不可评估日不推进也不清零，换设备与冷启动回到带内。
档位（`StatusItem.tier(output:isScored:)`、结算的 `statusTier`）读持续带，急性 Recover 不经滞回，动作 D 仍读逐日带。回放第 22 节新表 Z：
预注册网格在调参种子上选中 **(m, n) = (0.1, 1)**、留出种子确认——翻档 63.2 → 52.4 / 62.9 → 51.8 次每激活人年（−17%），Care 段中位 2 → 3 天，
爬坡期首次进入 Care 的延迟中位 +1–2 夜；n ≥ 2 或 m ≥ 0.2 翻档更少但进入 Care 晚 3.5 夜以上，过不了预注册的延迟约束。红、黄、推送、长期层、
行为层与第 19 节逐字节相同（只有 P、Q、V 表的档位占比与新 Z 表变了）。C5 联合解读（J1 / J2）只在实验室，J2 未达「可提请」条件。
`lr-inspect` 第 3 节加「持续带」列与翻档次数；`RollingPersonalRange`（睡眠 RHR 的个人范围）供 T20 共用。
**阶段 7 车道 C · Task 10–11**（急性刻度 A3，分支 `p7-acute`，裁定 R-P7-C1…C14；`ModelEngine` 2.14.0）：A3 的七个部件做成 `ModelEngine.AcuteTuning`
的注入口（Qn 干净窗刻度、逐通道分母下限、相邻对 φ 向 0.4 收缩、经验方差 / 块自助校准、未确认 R1 补喂、SpO₂ 与 REM 的 z 基 R1 判据、皮温门，
第四轮加确认层阈值倍数），回放实验室按预注册让引擎逐格整段重跑（`--acute-grid`、`--acute-round4`）。三阶段网格选出的 3-03 在留出种子上检出
386 < 现行 393，不采纳；控制者裁定不放宽，改跑预注册的第四轮（3 个底格 × 6 档阈值倍数，只在调参种子上选，留出 + 从没跑过的新种子 20261001–03 确认）：
调参赢家 4-15 在留出种子上红 3.33 > 3.15，按判定 (ii) 采纳 **4-01 = 3-03**（呼吸率分母下限 0.3 rpm + 男性皮温 0.2 °C + ln rMSSD 0.05 + R1 的 z 基
「睡眠变差」判据）：红色事件 3.00 → 2.40 / 3.19 → 2.62 / 2.83 → 2.25 每激活人年（调参 / 留出 / 新种子），感染检出 379 → 388、393 → 386、378 → 379 簇，
无意义推送 ≤ 5.17，数值失效 0（回放第 20 节；生产引擎整段重跑在 20.5）。`lr-inspect` 新增第 9 节「急性刻度诊断」（生产与 A3 之前的逐通道
干净夜 z 的 SD、Qn 与下限生效的夜占比、相邻对与拼接 φ̂、红色夜数之比）。
Task 24：周报 v2（`InsightsService.weeklyDigest(weekIndex:)`；周任务 `WeeklyDigestJob` 在下一周第一次结算后组装上一周、落 `weeklyDigest` 事件，
与周日推送同一个周序号）——至多五句、按话题排：本周对前四周（HRV、睡眠 RHR、睡眠时长、步数里过门槛且幅度比最大的一项，写清多少、
连着几周；都不过就说「变化不够判断」）、有意义的趋势（推送的那条**一定**是第二句，另可加一条同窗的）、作息规律性（对近 8 周中位，差 ≥ 5 分才说）、
实验四态与读段数、一条建议（周动作 W > 站得住的行为关联 > 照这样保持）；只说走高 / 走低、不说变好变差，HRV 的变化说百分比，没数据的新用户
只有「数据还不够」一句；周报不推送。导出（`wellnessExport` / `encryptedExport`，只在用户主动导出时）：给医生 / 教练 / 自己按受众裁剪
（医生不含身体年龄，教练不含周期信息，关闭身体年龄时都不含）的按月中位与四分位、长期趋势（90% 区间）、片段、覆盖率、方法说明（免责句）
与每日一行的 CSV（缺的就空）；文件只经加密备份同一个 AES-GCM + PBKDF2 函数写出，不能当备份导入。`lr-inspect` 第 12 节加周报各句的出现率。
Task 25：行为关联（`BehaviorAssociationRunner`：近 120 天、结局 ~ 行为 + 休息日 + z(前日负荷) 的 OLS、Newey–West 滞后 7、全部对一起 Benjamini–Hochberg，
q = 0.05（计划的 0.10 在回放 AA 表上掷币报出超 10%，按预注册唯一备选采纳，R-P7-E34）、实际意义门、标「关联，未证实」，clear 的附自我实验提议；
周任务 `BehaviorAssociationJob` 落 `behaviorAssociations` 事件；回放第 28 节 AA 表，`--associations`）。
Task 20：准备度解释（`ContributorRanker`：按偏离排的至多三个测到或记下的因素、只收与显示档同方向的、记下的至多一条且排在后面、Steady 只给「值得注意」、
允许「没有明显原因」；个人范围复用 `BandCalculator` / `RollingPersonalRange`；解释在结算后的补齐里按上屏的档换上，打卡后即时重给，裁定 R-P7-E40…E44）。
**阶段 7 车道 F · Task 26**（精神 / 精力预报，Mac 快照 `p7-forecast`，裁定 R-P7-32、R-P7-F1…F6；`SceneEngine` 3.4.0 → **3.5.0**）：运动后的阻力按锻炼类别
（长或高强度固定 +0.20，一般的可校准、缺省 0）、慢性睡眠债项（临界清醒 16 h、近 14 天按 7 天时间常数漏积、最近一段清醒不计）、会话自评与感觉打卡都进校准标签、
样本外命中率记分卡（Wilson 区间，与「恒报多云」「照抄前一条」两个基线配对比较）。
**阶段 7 车道 I**（只戴 Apple Watch、没有 WHOOP，[计划](docs/superpowers/plans/2026-09-26-phase7-lane-i-apple-only.md)，裁定 R-P7-I1…I22）：HealthKit 的
Apple 夜间读项与合成周期（`AppleNightAssembler`、`AppleNightlyReader` 按 WHOOP 的形状回答，结算与引擎服务不改）、夜间来源（`AppEnvironment.resolveNightSource`）、
没有结算也画场景（线稿态）、按夜间设备的引擎结构修正（`ModelEngine` 2.14.0：回归块两列、Apple 的睡眠 RHR 与 HRV 进主滤波）；回放第 23–27 节
（成对 Apple 队列、T33a 调参与留出、测量层消融、Apple 档案的呼吸率门、T11 在 Apple 队列上复验），第 29 节是只有 SDNN 的表的坡度变体（T38，`--preset apple-slope`）。
T34 读 HealthKit 生殖健康三类（避孕、妊娠、哺乳，R-P7-I4）：只对女性档案、读到性别后前台二次授权，区间只进引擎的周期模型（不落库、不进导出与诊断），
只在月经锚定规则下申请与读取（`ReproductiveStatusWiring.isActive`；生产仍 `.legacy` 时不读）。
**阶段 7 收口**（2026-10-07；逐任务的进度、裁定与下一步在 [docs/progress.md](docs/progress.md)）：算法与数据任务全部合入——
`ModelEngine` **2.19.0**（T15 时钟拨动与身体不适标签、T18 步行平均心率与一分钟心率恢复进长期层与周报、T33b 只戴 Apple Watch 时的白天负荷 L1）、
`ActionEngine` 1.2.0（T27：A 对照个人 28 天基线、C 提前上床、W 加心肺通道）、`Insights` 1.2.0（T21 第二次口径、Apple 夜 HRV 质量按样本数）。
每一项采纳都先提交预注册、再跑回放：Linux 预览（[docs/replay-previews-linux.md](docs/replay-previews-linux.md)）与 macOS 正式回放（回放报告第 28–36 节）至今逐数相同。
T37 第二部分（第 35 节）确认只戴 Apple Watch 的人群与 WHOOP 共用全部采纳值；T28 的终版全量回放（`--final`，第 37 节）两组种子硬预算全过，
macOS 正式回放（owner 的 Mac，`tools/mac-close-out.sh`；GitHub 的 macOS runner 自 2026-10-02 起不来，阻断 B6）与 Linux 预览逐行相同，3302 条测试全过。
**阶段 6 灰盒 UI**（2026-10-07 云端在做，计划附录 C 按「可以只戴 Apple Watch」调整）：付费墙与锁定、引导（可选 Apple Watch）、设置（夜间数据来源、档案、通知、
画面与专注、数据、关于与 app 内隐私政策）、场景屏（叠层与首跑、落点卡片、动画时钟归渲染层）、专注与分段自评、组件锁定、方法页与实验四态；
画面仍是占位渲染器，最终画面由画师手绘（UI 设计决定 D-UI-1…3）。全部「待 Mac 测试」，验证与合入见 [docs/progress.md](docs/progress.md)。
上架材料草稿：[docs/app-store-submission.md](docs/app-store-submission.md)；隐私政策（给 owner 托管）：[docs/privacy-policy.md](docs/privacy-policy.md)。
**实地核对 1**（第一次真机数据，2026-09-24，分支 `field-fixes-1`）：iPhone 与 Apple Watch 的 HealthKit 来源改按样本上的设备分
（真机上两者都是 `com.apple.health.<UUID>`，原先步速恒缺；`SourceAllowlist`），已装机的库由回填的「来源分类重读」按原窗口重读一次；
年龄只收观测过的 DLM 水平（从没观测、或步速不足 4 周 / 睡眠 RHR 近 28 天无观测的标灰，`AgeEngine` 3.3.0）；SWC 带每日 28 日滚动（R-F1）；
诊断报告与 DEBUG 日志列出每个量的来源分类与近 7 天有样本的天数。日间 RHR 稀少核对下来是手表那些天没记白天心率，不是取值规则的问题
（[docs/field-validation.md](docs/field-validation.md) 第 5b、5c 项）。
阶段 5 A 线（英文文案与本地化，[计划](docs/superpowers/plans/2026-09-24-phase5-copy-en.md)）：后端产生的每句话英文为主、简体中文为第二语言
（Swift 源码里的双语目录 `LocalizedCopy`，语言在 app / widget 边界上决定一次），动作决定改为语言中立（`ActionEngine` 1.1.0），
通知与方法页按 FDA 一般健康口径改写，Info.plist、Siri 短语与 App Intents 走 Xcode 目录（规格 8.5 英文部分、8.6、11.8）。阶段 5 B 线（[计划](docs/superpowers/plans/2026-09-24-phase5-purchase-rights.md)）：
8.99 美元一次性买断 + 0 元 14 天试用的权益状态机（StoreKit 2，只认验签交易、防时钟回拨），锁定时整条流水线暂停、解锁后补齐（≤ 93 天，
与从未中断逐字节相同），断开 WHOOP（服务端撤销 + 可选删除 WHOOP 数据）与删除全部数据（崩溃安全）。回放报告第 14 节
（约 300 人年合成人群，生产引擎 2.11.0；除长期层与周报的计数外与第 13 节的 2.10.0 逐项相同、数值失效 0）：急性红色事件 3.00 / 激活人年（目标 ≤ 3）、感染簇检出 67%（95% 区间 63–71%，仍低于规格预期的
70–80%）、无意义推送 5.42 / 人年（≤ 6）、长期层 0.47 / 激活人年（ln rMSSD 0.21，≤ 2；「只有噪声」零假设上 0.13，其中另三个特征 0.01）；
ln rMSSD 8 周缓慢下降 −0.12 的长期层检出 20%（同窗背景 3%）、−0.24 为 59%；第 15 节（R-F3）：月尺度慢波动空跑上 ln rMSSD 误报 0.33 / 激活人年，
约束内检出最高的设定也只有 28%（+8 个百分点，未达 +10 的门槛，保留）。后端算法与组合根接线已全部完成；剩下的是连接 WHOOP 后的真实数据核对
（[docs/field-validation.md](docs/field-validation.md)，实机各项尚未填写）、UI 与美术，以及上架美国 App Store 的准备
（定价 8.99 美元一次性买断；市场调研与 WHOOP 条款要点见 [docs/market/](docs/market/)）。阶段 5 B 线的后端已完成：StoreKit 2 的一次性
解锁与 0 元 14 天试用（锁定时 WHOOP 拉取与引擎暂停、解锁后按回填补齐缺口）、断开 WHOOP（撤销授权 + 删凭据，可选删 WHOOP 数据）与删除全部数据
（墓碑续做），裁定与 App Store Connect 待配项见 [docs/superpowers/plans/2026-09-24-phase5-purchase-rights.md](docs/superpowers/plans/2026-09-24-phase5-purchase-rights.md)。

## 目录

| 路径 | 内容 |
|---|---|
| [docs/superpowers/specs/](docs/superpowers/specs/) | 设计规格。唯一的真相来源。 |
| [research/](research/) | 支撑规格的调研原始材料：六角度文献与行业调研、18 份对抗验证裁定、完整性批评、5 份补漏调研。每条结论带来源 URL。 |
| [project.yml](project.yml) / [tools/generate-project.sh](tools/generate-project.sh) | Xcode 工程声明（xcodegen）：app、widget extension 与 UI 测试（`LongroadUITests`）三个 target。`Longroad.xcodeproj` 是生成物、不进仓库；改工程只改 `project.yml` 再跑脚本。 |
| [tools/whoop_probe.py](tools/whoop_probe.py) | WHOOP API v2 运行时行为实测脚本（PKCE 裁定、SCORED 延迟分布）。实现前第一周跑。 |
| [tools/pull-device-store.sh](tools/pull-device-store.sh) / `lr-inspect` | Mac 端真实数据核对：把手机上的库拷到本机，在全部历史上跑引擎、出 Markdown 核对报告。用法见下文「真实数据核对」。 |
| [docs/field-validation.md](docs/field-validation.md) | 实机验证记录表，第 0–19 项（含 0b–0d、3b、5b、5c、14b）。第 0 项决定结算取哪个周期，第 5b 项决定步速通道是否存在；第 12–15 项在阶段 3 工程建成后第一周做。 |
| [docs/phase2-carryover.md](docs/phase2-carryover.md) | 阶段 1 审查里裁定留到阶段 2 的发现，按后果排序。含三条结构性隐患。 |
| [docs/phase3-carryover.md](docs/phase3-carryover.md) | 阶段 2 三个审查闸口裁定留到阶段 3 的发现。第一节十条不做就会错。 |
| [docs/replay-results.md](docs/replay-results.md) | 规格 13 的误报率回放：合成人群上各层误报率、注入效应的检出率与延迟、对照规格目标的结论与建议参数；第 9 节是 2026-09-24 采纳推荐组合后以生产引擎（ModelEngine 2.2.0）重跑的结果与预测对照，第 10 节是同日采纳「R4 热夜的皮温不计入门」后（ModelEngine 2.3.0）的重跑与第 9.4 节预测的对照，第 11 节是确认层冻结上限（控制者裁定 R4-5-1，ModelEngine 2.7.0）的各 L 引擎重跑与采纳后的生产引擎，第 12 节是 `.regressionOnly` 部分更新改为限制增益的全矩阵 Joseph 形式（控制者裁定 R4-5-2，ModelEngine 2.8.0）后的重跑与数值完好计数，第 13 节是 SWC 带每日 28 日滚动（实地核对 1，裁定 R-F1，ModelEngine 2.10.0）的前后对照、坡度档分布与 ln rMSSD 缓慢下降注入，第 14 节是长期层加 ln rMSSD（裁定 R-F2，ModelEngine 2.11.0）的检出、误报、急性交互与 MCID 反事实，第 15 节是长期层 ln rMSSD 四个旋钮的调参（裁定 R-F3：ln rMSSD 月尺度慢波动空跑、110 个设定的网格与约束内的前沿，保留 2.11.0 的值），第 16 节是阶段 7 实验室人群上的现行基线（计划 Task 1、Task 2：调参种子与留出种子两份，新表 U–X、AA、AB、AD），第 17 节是跨源 RHR 个人偏移（计划 Task 5：X 表的跨源行三列对照，`--cross-source`，各约 2 分钟），第 18 节是 SRI 覆盖感知与剂量曲线（计划 Task 6：`--sri-only`，只跑 SRI 通道），第 19 节是协变量缺失的高斯边缘化（计划 Task 14，ModelEngine 2.12.0：入滤波夜的 AF 表与对第 16 节的成对比较），第 20 节是 A3 的预注册网格、第四轮与采纳（计划 Task 10–11：AE 表全部候选行、留出种子同一批格、诊断与按相位的亚组，`--acute-grid --preset full` 约 60 分钟；第四轮 `--acute-round4` 三组种子约 35 分钟，采纳 4-01；20.5 是采纳后的生产引擎重跑（Mac 分支上标 2.14.0，合入 main 时顺延为 ModelEngine 2.15.0），`--preset full` / `holdout` 此后写 20.5，第 16、22 节冻结），第 22 节是坡度档滞回（计划 Task 16，ModelEngine 2.13.0：Z 表的滞回网格、滞后代价与 C5 变体；第 20、21 节留给车道 C 的 T11、T12）。`swift run -c release EngineReplayCLI --preset full --output docs/replay-results.md` 重新生成 22.1、`--preset holdout` 生成 22.2（各约 12–15 分钟，10 核；第 16、19 节冻结）；`--preset rf3` 逐位复现第 15 节（第 8–15 节是冻结记录；`Sources/EngineReplayLab`，不进 app）。 第 21 节是月经周期的预注册 V 表网格（计划 Task 12：现行、四种处理与 Q2 假设，`--menstrual-grid`，约 23 分钟；2.12.0 上未采纳，按 R-P7-M10 在 T11 之后重跑）；21.Q 是第二次预注册（读得到健康 app 记录的 Q1–Q4 × 两档记录比例，`--menstrual-grid-2`，从没跑过的选择与确认种子，R-P7-M13）。 第 23–27 节是车道 I（只戴 Apple Watch：`--preset apple` / `apple-holdout` / `apple-ablation` / `apple-gate` / `apple-t37` 及其留出），第 28 节是行为关联的 AA 表（Task 25，`--associations`），第 29 节是只有 SDNN 的表的坡度变体（车道 I T38，`--preset apple-slope` / `apple-slope-holdout`）。 |

## 从哪读起

1. 规格第 1–3 节：目标与非目标。
2. 第 15 节参数总表：所有数值及其来源与置信度。
3. 第 16 节：证据薄弱处的诚实清单（20 条）。
4. 第 17 节：五阶段路线图。
5. 第 18 节：实机验证清单，实现第一周必须完成。

## 设计原则

- 规则显式可审计，第一版不用 LLM 生成任何建议。
- 显示不确定度。数值区间而非口头模糊。
- 数据质量差时显式降级，绝不用旧值冒充今日值。
- wellness 工具，不是医疗器械。

## 引擎事件口径（R-17-2）

引擎每次运行把逐日输出写成事件表里的 `engineRun`（发现写 `finding`、降级写 `degraded`），同一周期可以有多条，消费方（周报、急性推送、
实验周分析、年龄）一律按周期取记录时刻最新的一条。平日与观测变化触发的重放只写新处理的天（上次的最后一行 ∪ 目标）；**口径**变化触发的
全量重放——引擎版本、档案、WHOOP 换设备日期、假日表——为全部天重写 `engineRun`，让更早的天也换成新口径（阶段 4 收口），`finding` 与
`degraded` 仍只写新天，不重复推送；新天里重算的「上次最后一行」与同日重跑的目标不重记已记过的：`degraded` 按 (周期, key)（R-A28），`finding` 按 (周期, 层, 特征键, 内容；忽略行下标)——内容变了的精化照落（R-P5-C3）。`finding` 带发现所在周期的开始时刻，周报的「4 周作废」按它判龄。

## 真实数据核对（Mac 端 `lr-inspect`）

把手机上 app 的库拷到这台 Mac，在真实历史上跑一遍引擎，出一份核对报告。**数据只在本机处理**：拷贝落在本地临时目录，
`lr-inspect` 先把它再拷一份临时副本才打开（原始拷贝一个字节不动），报告写标准输出。

```sh
# 1. 手机连上这台 Mac、解锁；先把 Longroad 从后台划掉（拷到的 -wal 与主文件才是同一时刻的快照）。
tools/pull-device-store.sh                 # 自动选第一台可用 iPhone，拷到 mktemp 目录；-d <设备> 指定设备，-o <目录> 指定目标（新的或空的目录）
# 2. 出报告（release 构建：生产校准预算 10⁴ 条 AR(1) 路径，debug 构建慢十几倍）
swift run -c release lr-inspect <上一步打印的目录> > report.md
# 3. 用完删掉（里面是健康数据）
rm -rf <那个目录> report.md
```

- 拷的是 App Group `group.com.longroad.app` 下的 `VitalsStore/`（`default.store` 与 `-wal` / `-shm` / `schema-version`），
  用 `xcrun devicectl device copy from --domain-type appGroupDataContainer`。拷不到 `-wal` 也能读，只是最后一次 checkpoint 之后的写入会丢，报告头里提示。
- 用户设置（假日区域、WHOOP 换设备日期、VO2 max 校准）存在 App Group 的 UserDefaults 里、不在库里：脚本把
  `Library/Preferences/group.com.longroad.app.plist` 一并拷到 `default.store` 旁边，`lr-inspect` 自动读（`--settings <plist>` 可指定），
  建行用与手机相同的 `HolidayRegion.calendar(settings:locale:)` 与换设备时刻；报告头列出用到的区域与日期，没有 plist 时按默认并警示。
  设置页没选区域时手机跟随 iPhone 的「地区」，Mac 读不到：默认取这台 Mac 的地区，不同时加 `--region <XX>`。
- 档案（性别、年龄）与种子默认取库里的引擎快照——与手机上的重放同一口径；手机上还没跑过引擎时用 `--sex male|female --age <年>` 给。
  `lr-inspect --help` 列出全部选项（`--simulations` 调小校准预算只为快速试跑，报告里会标「非生产值」；`--no-sweep` 跳过最慢的预报常量扫描）。
- 报告各节：数据覆盖（条数、时间范围、逐日缺失图）；第 0 项 WHOOP 周期模型方向（`docs/field-validation.md` 第 0 项，逐周期核对 + 反例清单）；
  引擎全量重放（逐日坡度档、急性判定、CUSUM、SWC、降级，红 / 黄年化对照规格「每年约三次」）；各特征的真实分布对照冷启动先验；
  按周重算的基准年龄与各指标贡献；精神预报逐日时刻表与 θ / h / A₁₂ / W₀ / τ 的敏感度（活动识别缺日内桶，报告里写明要什么数据、怎么采）；降级事件直方图；
  第 11 节跨源偏移（阶段 7 Task 5：学到的偏移与带宽、学习期是否结束、shifted 天数占比）；第 12 节数据产品分布（阶段 7 Task 19：haze、置信、
  显示档与持续档不同的天数、修订次数、感觉打卡与显示档的一致率，只列比例）；第 13 节 Apple 夜间来源（车道 I：有主睡眠的夜占比、各通道有值占比、RMSSD 样本数、
  已同步占比、手表型号与换表，只列比例与样本数）；第 8–10 节由阶段 7 的其余任务补。
- 报告逻辑在 `Sources/InspectCore`（有测试），`Sources/lr-inspect` 只做参数解析与打印；两者都不进 app / widget 的链接集合。

## 本地化

英文为主、简体中文第二语言（阶段 5 A 线、阶段 6 第 4 节）。两套字，一种语言：

- **后端句子**（动作、通知、会话句、方法页正文、场景词汇、组件句）是 Swift 源码里的双语目录 `VitalsCore.LocalizedCopy`，由服务按
  `AppLanguage.current` 渲染。
- **视图字**（按钮、标题、说明、提示）走 String Catalog `Shared/Localizable.xcstrings`（app 与 widget 共用一张表），一律用**语义键**
  （`settings.whoop.disconnect.title`，前缀按车道分区：`common.` `root.` `onboarding.` `paywall.` `locked.` `settings.` `scene.` `focus.`
  `landing.` `widget.` `methods.`），英文在目录里显式给值；插值写成 `Text("paywall.price \(price)")`，目录键是 `paywall.price %@`。
  App Intents 的英文句子键（阶段 5）照旧。根视图注入 `\.locale`（语言取 `CopyLanguage`、地区取设备地区），两套字同一种语言。
- 目录只经 `tools/strings.py` 改：`add <键> --en … --zh …`、`remove`、`format`（Xcode 的写法，幂等）、`check`（与测试同规则的快速版）、
  `selftest`。守门测试在 `VitalsCoreTests`（`UIStringCatalogTests`、`XcodeCatalogTests`）：两种语言齐全、占位符成对、没有死键、禁用词、
  无数字区域、源码里的本地化字面量都是语义键、界面字面量无中文（调试页、注释、`#Preview`、日志除外）。
  阶段 6 期间的棘轮清单 `tools/ui-strings-legacy.txt` 在收口时已清空删除，此后源码守门没有豁免（`UIStringCatalogTests.legacyListRemoved`）。
- 并行车道合并目录走合并驱动（`.gitattributes` 已声明），每个克隆配置一次（worktree 共用仓库配置）：

```sh
git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"
```

## 测试

```sh
swift test --no-parallel                      # 日常：快速套件（约 2 分钟）
DV_SLOW_TESTS=1 swift test --no-parallel      # 合并前：全量（约 4.5 分钟）
```

- **慢测试门控**（`Tests/TestSupport`，各测试 target 共用一处）：规模本身就是目的的测试——实验分析的置信序列蒙特卡洛、精神预报校准的多种子收敛、
  回放实验室的冒烟与确定性、`UserReplay` 的多用户夹具、400 天图表序列的构建耗时——默认跑缩小版（同一断言，更少序列 / 种子 / 人 / 天），完整版带 `.slowGate`、
  只在 `DV_SLOW_TESTS=1` 时跑。默认套件里它们显示为 skipped。新加的慢测试照此办理：写一个缩小版，完整版加 `.slowGate`。
- 实验分析的零效应蒙特卡洛在全量模式里是 120 条序列；再加 `DV_EXPERIMENT_MC_FULL=1` 跑简报的 1,000 条（debug 构建约 5 分钟）。
- macOS 上的 debug 构建以 `-O` 编 `ModelEngine`（`Package.swift` 里有缘由），引擎的长序列性质测试因此不必门控；iOS 上的 app 构建不受影响。
- 必须 `--no-parallel`：建 `ModelContainer` 的 suite 串行才稳定。Xcode 里 `LongroadKit-Package` scheme 的 test 段列着全部 18 个测试 target。
- **UI 测试**（阶段 6，`UITests/`，XCUITest：3 条冒烟 + 付费墙与恢复、引导两条路、专注与自评、删除全部回到引导等关键流程 + 截图巡览 `ScreenshotTourTests`（28 站 × en / zh-Hans；
  `TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1` 加伪语言、深色、AX3）+ 无障碍审计 `AccessibilityAuditTests`（八个屏，英文全部审计类型 + 伪语言查截断））：app 以 `-DVUITest <场景>`（`fresh` / `lockedExpired` / `unlocked` /
  `unlockedWithHistory`）启动 DEBUG 专用组合——临时库、易失的 defaults 域、内存凭据、脚本化购买、桩 WHOOP / HealthKit / 通知授权，
  不碰 App Group 真数据与真钥匙串；只按 `AccessibilityID` 定位。发布构建里不许有这套工装：`tools/check-release-harness.sh`。

```sh
tools/generate-project.sh
xcodebuild test -project Longroad.xcodeproj -scheme Longroad \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LongroadUITests
tools/check-release-harness.sh                # Release 构建里找不到 DVUITest / UITestComposition / ScriptedPurchaseStore
```

- **在 owner 的 Mac 上一次跑完**（GitHub 的 macOS runner 起不来时的替代，`docs/progress.md` B6）：`caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests`
  ——`swift test`、编 app 与 widget（警告条数）、模拟器跑 `LongroadUITests`，结果写进推回工作分支的提交信息（失败行、编译错误、警告各取前若干条）；
  巡览的截图导到 `/tmp/longroad-close-out/screenshots`（`tools/name-screenshots.py` 按 `<屏>_<语言>_<深浅>_<字号>` 改名，只留在本机）；
  要回放时去掉 `--skip-replay`。
