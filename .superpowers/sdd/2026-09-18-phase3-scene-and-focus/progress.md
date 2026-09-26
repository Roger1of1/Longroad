# SDD ledger — plan: docs/superpowers/plans/2026-09-18-phase3-scene-and-focus.md

分支 main（Roger 2026-09-18 选择直接在 main 上做；阶段 1/2 已合入）。
审查节奏：只有一次收口闸（Task 15 之后）。其余任务实现者自测 + 控制者看 diff。
Task 13–15 等美术方向与人物定稿（Roger 自己在 Gemini 里迭代），先做 Task 1–12。
Task 1: complete (commits 1b6f66f..4c0c149 + a4e5555, 789/789; app+widget 工程编译成功)
Task 1: ⚠️ 事实: iOS 上目录级 isExcludedFromBackup 不向新建文件传播（macOS 传播）。阶段 2「目录排除覆盖 WAL 重建」的推理只在 macOS 验过。补救：开库后逐文件排除；测试限定 macOS；实机清单第 14 项。收口闸复核是否要每次 save() 后重打标志
Task 1: 裁定: DualVitalsKit-Package scheme 由工程接管、不再编译包测试 target——包测试仍走 swift test --no-parallel，可接受
Task 2: complete (commits a4e5555..cdc6a63, 827/827; ModelEngine 2.1.0; 三条 2.0.0 指纹测试证明无关路径逐位相同)
Task 2: 裁定: LUTEAL 作为上下文标签、R0 式调阈（黄体期夜 R2 不单独置黄、CUSUM ×1.5、校准剔除）——采纳；相位仍只透传（阶段 3 推迟项）；经期合并 ≤7 天、相位用 nightAnchorDate——采纳
Task 3: complete (commit 32fb2e5, 869/869; xcodebuild BUILD SUCCEEDED; 四组变异均捕获)
Task 3: ⚠️ 事实: HUNT 常模简报回忆值 12 格错 10 格，已按 Loe 2013 表 2 原文（pdftotext 逐格）改正
Task 3: ⚠️ 事实: R⁻¹ 一致性检查标记两个轴——RHR 符号翻转（钳 0.3）与 VO2 max 0.55（偏差 −0.35）；对称去重下 VO2 必被步速/步数吸收，无可辩护的步数 β 能满足「除 RHR 外 ≤ 0.2」；按规格 6.2「以经验 r 为准并记录」处理，未调常量
Task 3: 裁定: 相关轴按有利方向对齐（RHR 取 −SD）；步数 ln HR −0.075/1000 步由 6.6 阶梯线性化；HUNT 锚点取十年段中点、两端不外推；SBP 1 SD 15 mmHg 只在测试
Task 3: complete (commits cdc6a63..32fb2e5, 869/869; 四组变异捕获)
Task 3: 事实: 简报的 HUNT 常模回忆值 12 格错 10 格，实现者从 Loe 2013 原文表 2 逐格核对改正
Task 3: 收口闸看: R⁻¹ 一致性检查标了两个轴（RHR 翻转钳到 0.3 与规格一致；VO2max 联合保留比 0.55 偏差 −0.35，对称去重下不可调和）——按规格 6.2「以经验 r 为准并记录」写进回归夹具；是否写进方法页
Task 3: 传递给 Task 4: RHR 的 1.09–1.17 是两篇点估计区间非真 CI，传播会偏窄；SBP 1 SD = 15 mmHg 只在测试里
Task 4: complete (926/926; xcodebuild 退出码 0; 两组变异均捕获)
Task 4: 裁定: 系统项与中心取凸包；VO2 偏置条件 = 在算且未校准；个体内相关取 |r| 再钳 [0, 0.9]；校准中的 VO2/步速计数为近 8 周窗内、满 56 天才豁免；年龄行显示点总在括号区间内；StatusTier 先落 VitalsCore（MicrolifeLadder 留 Task 5）
Task 4: ⚠️ 事实: 未校准 VO2 max 的用户区间半宽约 3.5 岁（典型夹具 2.04 + 偏置 2.6 线性相加），超出规格 6.4「典型 ±2–3」；多数用户不校准。收口闸定：方法页改措辞，或偏置改平方和合成（改数值）
Task 4: 收口闸看: 8 周豁免让无步态数据用户第 8 周才解除校准中（比规格晚 4 周）；levelInterval→SD 用 1.645 正态分位，Student-t 下增益略偏高
Task 4: complete (commits 32fb2e5..8b73536, 926/926; 变异 7 红 + 2 红)
Task 4: 收口闸看: 未校准 VO2max 用户的年龄区间半宽约 3.5 岁，超规格「典型 ±2–3」——方法页改措辞或偏置改平方和合成
Task 4: 传递给 Task 11: vo2MaxSamples/walkingSpeedWeeks 是近 8 周窗内计数，daysSinceFirstScored ≥ 56 才允许 0 样本豁免；个体内相关取 |r| 钳 [0, 0.9]
Task 5: complete (commit f0f3ff0, 968/968; xcodebuild BUILD SUCCEEDED; 四组变异均捕获)
Task 5: ⚠️ 事实: 简报「WORLD/CN 男 35 岁 RLE ≈ 45」不成立——WHO GHE 2021 实值 WORLD 38.5 / CN 41.4，≈45 是英国男（44.3，Spiegelhalter 口径）；k 对拍改用 GB 表，WORLD/CN 真实值另钉
Task 5: 事实: 寿命表非回忆值，五区域全部取自 WHO GHE 2021 API（LIFE_0000000035），URL 与年份在 JSON source 字段；网格 0,5,…,85（WHO 上限），>85 取端值
Task 5: 裁定: b 区间进行为项 = years × 0.09/b（表按 b 0.09 换算）；四角矩形极值在角上、中心必在内；SRI 有效日 = 有非小睡记录与当地日相交，小睡只改状态；rollingMean28 多于 28 条取最近 28 条；阶梯非有限步数按 0 步（widget 不崩）
Task 5: 收口闸看: 区域回退 WORLD 的 k（35 男 1.245）比规格举例 1.07 高 16%，首批中国用户回退 CN 是否更合适——Task 11 定区域来源时决定
Task 5: 传递给 Task 8/11: u 与 k 无关已由测试钉住；LifeTable.bundled 抛 regionNotFound 时回退 LifeTable.fallbackRegion；DailyMicrolives.isPartial 日仍可评估、进 28 天均值
Task 5: complete (commits 8b73536..f0f3ff0, 968/968; WHO GHE 2021 五区域寿命表真值；四组变异 8/2/5/5 红)
Task 5: 事实: 规格举例 k≈1.07 是英国表口径；WORLD 回退的 k = 1.245 高 16%。传递给 Task 11: 区域来源按设备 locale 定，Roger 在美国用中文，默认区域要想清楚（US 还是 CN），并在方法页写明
Task 6: complete (996/996; xcodebuild BUILD SUCCEEDED; 六组变异均捕获)
Task 6: ⚠️ 事实: 规格 10.3 算例六档与滞回规则不相容——8 h 典型日午后 R 峰 0.337 < θ+h 0.35，滞回下午后不入雨（晴→多云 11:25→雨 20:00）；规格序列只在「雨 = R ≥ θ 无滞回、晴看 θ−h」下复现。规则与常量按规格不动，测试钉真实序列。收口闸三选一：接受午后多云 / 雨档去滞回加驻留 / 交阶段 4 校准 A₁₂·θ
Task 6: 裁定: 缺口补齐余数进离记录最远的首段醒（单夜记录也得稳态 S₀）；退出雨先落多云一格（档位相邻）；previous nil 只按 θ+h 判雨；t<wake 钳 Δt=0；无 episode 取 0.09
Task 6: 收口闸看: E₀ 0.20/τ_E 60 min 下运动后只能保证约 50 min 不给晴（规格说 1–2 h）；每天起床先雨 30 min（W₀ 0.30）
Task 6: 传递给 Task 8/12: 时刻表首条总是起床瞬间的雨；forecastWindow 3 h 只供 Live Activity 携带条目；timeline step 必须 ≤ 90 min 才保证档位相邻；调用方只传已结束的 lastWorkoutEnd
Task 6: complete (commits f0f3ff0..a05230f, 996/996; 六组变异全捕获)
Task 6: 裁定: 规格 10.3 算例与公式不相容（8 h 典型日午后 R 峰 0.337 < θ+h 0.35）——接受「典型日午后只到多云，雨留给欠觉日」，算例按真实序列改；W₀ 起床惯性封顶到多云；τ_E 60→90 min
Task 6: fix (997/997; xcodebuild BUILD SUCCEEDED): 三处裁定落地——午后不入雨接受、规格 10.3 算例改真实序列（晴→11:25 多云→20:00 雨）并加「典型 8 h 日午后不入雨，欠觉日才入」；W₀ 0.30→0.10（裁定，起床时最多多云，6.3 h 以下才起床入雨）；τ_E 60→90 min（不给晴 ≥ 75 min）；规格 10.3/13/15 同步。两组变异（W₀ 改回、τ_E 改回）均红
Task 6: 收口闸看: 「欠觉才入雨」分界在 7–8 h 之间（7 h 13:50 入雨）；比习惯早起 ≥1 h 撞昼夜谷仍先雨约 30 min（φ₂₄ 的物理含义，非 W₀）；W₀ 与 τ 无校准入口
Task 6: fix (commit 087699a, 997/997; W₀ 0.30→0.10、τ_E 60→90；早起 ≥1h 撞昼夜谷仍先雨 30 分钟是 φ₂₄ 的物理含义，写进方法页；7h/8h 的入雨分界敏感，阶段 4 校准 θ/A₁₂)
Task 7: complete (commit 3f05136, 1016/1016; xcodebuild BUILD SUCCEEDED; 四组变异均捕获——静坐/运动 enterBuckets、优先级检查顺序、断续退出宽限)
Task 7: 裁定: 运动的退出触发用「结束」量级（HR<base+15 且 steps<100）而非入场条件的反面，使 intermittentExitGraceBuckets 真正参与状态机计数（否则是死代码）；副作用是「运动→走路」回落分支在当前数值下不可达（结束条件 steps<100 与走路入场 steps≥100 互斥），已保留检查为未来调常量留口子
Task 7: 优先级「运动>走路>静坐」的真正落点是 highestSatisfiedState 的 if 检查顺序，不是 ActivityState.priority 整数；规格给的跑步/骑车/高尔夫夹具数值对检查顺序不敏感，另加专项测试（步数 700、+20 bpm）验证
Task 7: 传递给 Task 9/11/12: hasExerciseEnded 需在本桶更新前的 state 快照上调用（先 hasExerciseEnded 后 step），否则拿到的永远是 false；intermittentSports/IntermittentDetection 只是文档常量，断续判断逻辑本包未实现
Task 7: complete (commits 087699a..3f05136, 1016/1016; 四组变异捕获)
Task 7: 收口闸看: 运动退出按结束量级判（HR<base+15 且 steps<100），「运动→走路」回落分支当前常量下不可达；hasExerciseEnded 需在本桶更新前调用，顺序坑无类型保护——Task 8 接线时用枚举状态机封装调用顺序
Task 8: complete (1050/1050; xcodebuild BUILD SUCCEEDED; 五组变异均捕获——不透明度系数 0.2、α 0.5、坡度 Recover↔Go、线稿态条件去掉（缺档 / 校准中）、时间线去重去掉)
Task 8: 裁定: 有效状态档 = 非临时、已 SCORED、非 TRAVEL 时的 statusTier，坡度/精神头/姿态三处同源；睡眠缺失时天气置 nil 且时间线不接受天气转换；拄杖滞回按平滑后 Δ；走动段 Δu 段内线性累积、投影只收回不前移；figureSketch 不累积 Δu；去重 = 参数与 showsAgeLine 都同；maxEntries 48（裁定）；乱序周更忽略；不透明度系数 0.3 规格 10.2/15 已同步
Task 8: hasExerciseEnded 顺序坑已封装为 ActivityRecognitionPhase（enum .awaiting → advance → .advanced(state, exerciseEnded)），Task 12 用它不直接调两个静态函数
Task 8: 收口闸看: watchWornYesterday=false 按简报钉 u=0 而规格 10.6 说「停在起点」（睡够用户差 0.23）；20:00 晚间条目阶段 3 字幕为空时被去重掉，Task 14 若要 .atEnd 锚点需自补或给 SceneSnapshot 加字幕字段
Task 8: 传递给 Task 12/13/14: SceneTimelineBuilder.parameters(at:snapshot:) 可单点求值；段内 ProgressView(timerInterval:) 连续位移应以段起点/终点条目的 position 为两端，不再叠加本包比例值；SceneInputs.ladder.sleepMicrolives 与 facts.hasSleepRecord 不一致时以后者为准
Task 8: complete (commits 3f05136..9474d37, 1050/1050; 五组变异捕获; hasExerciseEnded 顺序封装为 ActivityRecognitionPhase)
Task 8: 收口闸看: watchWornYesterday=false 时 u=0（简报）vs 规格 10.6「停在起点」——差 0.23；Timeline.maxEntries=48 裁定值实机看预算
Task 8: 传递给 Task 13/14: 走动段 Δu 段内线性累积，ProgressView(timerInterval:) 以段起点/终点条目的 position 为两端不再叠加；20:00 晚间条目在字幕为空时被去重，.atEnd 锚点 Task 14 自补
Task 9: complete (1109/1109; xcodebuild BUILD SUCCEEDED; 六组变异均捕获——预排不截断、回落 +10、兜底去掉（phase / end 两种）、一路往上改反、节奏陡坡平地对调)
Task 9: 裁定: FocusSessionState 加 cost；「字」= 字母与数字（标点空格不算，四量全组合 ≤ 20）；回落措辞字面「起身后一般」；回落分钟 = 首个达标桶起点 − 走动段终点，不回落但观察 > 10 min 取下界；斜率 ≥ 3 桶；end 到点钳兜底并强制 timeout；合格读段按实际终点、逐段判不整场作废
Task 9: 契约外新增 reduce(state, event) → (state, effects)（FocusEvent 六种 / FocusEffect 七种 / FocusTransition / FocusLogEntry）与 plannedSegments(rhythms:) 逐对注入点（规格 9.2）
Task 9: 传递给 Task 12/14: ActivityKit end 后不能 update——收尾先 presentLiveActivity(isEnded 无句) 再 costComputed 带句，presenter 到 dismissLiveActivity(after:) 或自评后才 end；computeCost 拉桶失败也要回喂空桶；LA 内容只带 current+next，走动段过期后靠 tick 刷新
Task 9: 收口闸看: 「起身后一般」措辞与 20 字口径；运动会话是否展示成本句；逐段实验臂 state.rhythm 只记一个、阶段 4 另落表
Task 9: complete (commits 9474d37..0bf2089, 1109/1109; 六组变异全红)
Task 9: 传递给 Task 12: ActivityKit end 后不能 update，成本句要等心率桶——presenter 在 dismissLiveActivity(after:) 或自评后才真 end；拉桶失败回喂空桶
Task 9: 收口闸看: 「起身后一般」句式略拗口；阶段 4 逐段随机化臂需另落表（state.rhythm 只记整场一个）
Task 10: complete (1137/1137; xcodebuild BUILD SUCCEEDED; 两组简报变异 + 一组顶层追加变异均按预期表现)
Task 10: 裁定: needsReauth 未落库来源没有上游任务钉死，复用既有 degraded 事件机制（新增 EventLogEntry.whoopReauthKey/whoopReauthResolvedReason），不新开表/不加 App Group UserDefaults 标志
Task 10: 事实: MigrationPlan.schemas 一旦是三段式（[V1,V2,V3]），中间漏一段 stages 不会像两段式那样静默自动迁移，而是 ModelContainer 直接抛 loadIssueModelContainer（"Cannot use staged migration with an unknown coordinator model version"）——已写进 VitalsSchema.MigrationPlan.stages 注释
Task 10: 收口闸看: needsReauth 的持久化设计（复用 degraded 事件 vs 专门标志）是否合适；readOnlyContainer 未经 widget 进程实机验证，留给 Task 14
Task 10: 传递给 Task 11/12: DailySettlementSnapshot 28 字段（新 13 个默认值防止旧调用点破编译）；settlements(from:to:)/cycleIDs(withEventKind:) 供 28 天均值与导入去重；ReadOnlyVitalsStore.latestSettlementFacts() 的 needsReauth 靠 recordDegradation(key: whoopReauthKey) 写入/清空
Task 10: complete (commits 0bf2089..7f4a672, 1137/1137; 只读容器先比版本；MigrationPlan 漏段时建容器直接失败而非静默)
Task 10: 传递给 Task 11/12: needsReauth 落库复用 degraded 事件机制（whoopReauthKey）——确认是否合适；readOnlyContainer 未经 widget 进程实机验证（Task 14）
Task 11: complete (commits 7694be1..a1e6986, 1200/1200; xcodebuild BUILD SUCCEEDED; 四组变异均捕获——在飞判断、去重集合、日预算计数（含补拉份额）、观察者两道过滤)
Task 11: 裁定: 寿命表区域 = 设置页显式 > 设备「地区」（Locale.region，不是语言；zh_US → US 表）> WORLD；VO2 校准偏置由设置页一次算好存 ProfileSettings.vo2MaxCalibrationOffset；多存一行 _ageWeekly（同周复用要整份估计）；周更节拍的门用 _ageWeekly.weekIndex（校准中 _ageLag.weekIndex 恒 nil）；statusTier 缺档无上次时取 steady；补拉不补 UNSCORABLE；追赶起点钳 90 天（≤4 页按 1 次计）；主路径请求只计不阻、预算只阻追赶；体型平滑校准中不推进
Task 11: 事实: needsReauth 复用 degraded 事件机制确认合适，写入方已接（只在翻转时落一条、恢复落 resolved）；regressors.missing 不是特征键，missing 收窄只对特征键生效
Task 11: 传递给 Task 12: 组合根接 AgeService(lifeTable: LifeTableRegion.table(settings:locale:)) 与 SettlementCoordinator(age:, budgetStore: UserDefaultsRequestBudgetStore(App Group))；TriggerHub 观察者回调先问 hasRecentWhoopSleepWrite(within: 12h)；App 若直接 import AgeEngine 要在 project.yml 加产品
Task 11: 传递给 Task 15: 设置页填 VO2 校准值时调 AgeInputsBuilder.vo2MaxCalibrationOffset 存下（否则每周重算会把 VO2 钉在实验室值）；地区选择器写 lifeTableRegion（nil = 跟随地区）；方法页写「寿命表按设备地区、可改、列表外用世界表偏严」
Task 11: 收口闸看: 预算总量可到 18（主路径 12 + 追赶 6）——严格 ≤12 要把 PENDING 重试与追赶合成一个预算，等实机数据；编辑 3 天前睡眠不会补拉那夜的 recovery（48 h 之外，明文接受）；AgeService 每次结算解码近 120 天 engineRun 事件，实机看耗时
Task 11: complete (commits 7f4a672..a1e6986 两个, 1200/1200; 四组变异捕获; 承接 1/2/6/7 落地)
Task 11: 裁定: 寿命表区域 = 设置页 > 设备地区 > WORLD（Roger zh_US → US 表）；needsReauth 只在翻转时落 degraded 事件
Task 11: 传递给 Task 12: 组合根接 AgeService/LifeTableRegion.table/UserDefaultsRequestBudgetStore/TriggerHub（先问 hasRecentWhoopSleepWrite）
Task 11: 传递给 Task 15: 设置页填 VO2 校准值时必须调 AgeInputsBuilder.vo2MaxCalibrationOffset 存 ProfileSettings.vo2MaxCalibrationOffset
Task 11: 收口闸看: 预算总量可到 18（主路径 12 只计不阻 + 追赶 6），严格 ≤12 要与 PENDING 重试合并预算——留实机数据
Task 12: complete (commits 89de8ed..29da21b, 1249/1249; xcodebuild BUILD SUCCEEDED（app + widget）; 六组变异均捕获——10 分钟改 0、预算计数去掉、BG 末尾不重提交、Live Activity 成本句前 end、去掉 hasRecentWhoopSleepWrite、只推进新桶去掉)
Task 12: 裁定: 结算 reload 做成硬上限 3/日（简报「总放行」与硬约束「≤3」取交集；超预算只跳过 reload、快照照写）；结算新鲜度（更新周期待打分 → 未 SCORED 虚线；> 36 h → 无睡眠记录线稿）；HR_base「不足 14 天」按有心率的当地日数计（只按桶数时 7 天级是死档）；heartRate 加进后台交付（hourly）；Live Activity 成本句一到就 end（retention 15 min），自评后不再改画；UserDefaults 经 SharedDefaults 包装进 actor；workoutType 只认 1 h 内结束的 Apple 锻炼；kind nil 只看识别状态（HealthKit 无进行中锻炼查询）
Task 12: 传递给 Task 14: SceneSnapshotCodec / FocusSessionCodec 是 payload 的唯一编码；FocusActivityAttributes 在 Shared/ 已编进 widget；eveningEntryAt 总放当天 20:00；LA 自评按钮是一次性控件（end 后不能 update）
Task 12: 传递给 Task 15: AppEnvironment.shared() 单例、focus / scene.showAgeLine / hub.appBecameActive；节奏覆盖走 start(kind:rhythm:)；「起身走走」文案在 AppCoreConstants.Notification；自评弹层是第二入口
Task 12: 收口闸看: 结算 reload ≤3/日的取舍；LA 自评后画面不变；BG 唤醒时 bootstrap 耗时是否挤占 20 秒；refreshPosition 每次写一行快照的实机耗时
Task 12: complete (commits a1e6986..29da21b 三个, 1249/1249; 六组变异全红; 组合根接齐)
Task 12: 裁定: 结算 reload 硬上限 3/日、超预算只跳 reload 不跳快照；姿态刷新 10 min + 24 次
Task 12: 传递给 Task 14: 自评按钮是一次性控件（自评后 Live Activity 不能再 update）
Task 12: 收口闸看: 六处契约签名偏离已列报告；实机: BG 唤醒时 bootstrap 是否挤占 20 秒窗、refreshPosition 每次写快照的 SwiftData 耗时
=== Task 1–12 完成。Task 13–15 等美术方向与人物定稿 ===
