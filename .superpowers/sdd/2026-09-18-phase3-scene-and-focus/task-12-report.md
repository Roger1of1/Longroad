# Task 12 报告：AppCore——场景服务与 reload 预算、触发中枢与后台任务、专注会话服务与通知

日期 2026-09-19。分支 `main`。测试 1249/1249（原 1200，新增 49：AppCoreTests 44、HealthKitSourceTests 5；`swift test --no-parallel` 21.7 s）；
`xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` BUILD SUCCEEDED（app + widget）。
提交：`89de8ed`（HealthKitSource / SceneEngine / FocusSession 地基）、`76ef705`（AppCore 本体 + 测试）、`29da21b`（app 适配器 + 组合根）。本报告与 `progress.md` 在 `.superpowers/`（gitignore 内，只在磁盘上）。
`Package.swift`：HealthKitSource 加依赖 `SceneEngine`（`intradayBuckets` 返回 `ActivityBucket`；SceneEngine 只依赖 VitalsCore，widget 不链接 HealthKitSource，边界不变）。
`project.yml`：app target 加产品 AgeEngine / SceneEngine / FocusSession；新增 `Shared/` 源目录**同时编进 app 与 widget**（Live Activity 的 `ActivityAttributes`）。

## 做了什么

### 地基（`89de8ed`）

- **`HealthQuerying.bucketStatistics(quantity:from:to:bucketLength:allowedSources:)`**：`HKStatisticsCollectionQuery` 一条路径，累计量（步数、站立）`.cumulativeSum`、
  离散量（心率、步速、VO2）`.discreteAverage`，按量分派（累计量求均值会抛 NSException）；空桶不出现；`errorNoData` 归空字典。
- **`HealthKitSource.intradayBuckets(from:to:bucketLength: = 5 min)`**：步数（手表 + 手机来源）+ 心率（只手表）铺成**完整栅格**，没样本的桶 `steps` / `heartRate` 为 nil
  ——识别器靠「最近 15 分钟无心率」判未知，空桶必须在序列里。某量没来源整列 nil、不抛；缓存未就绪照抛。`assembleBuckets` 纯函数按栅格取整归桶（防亚秒抖动）。
- `BackgroundDeliveryPlan` 加 **`heartRate` hourly**（裁定，见下）；`HKWorkoutActivityType.name` 加高尔夫、网球与球类 17 项，与 `SceneConstants.Activity.intermittentSports` 逐名对照
  （原映射把它们全映成 "other"，`isIntermittentWorkout` 永远认不出）。
- **`SceneEngine.SceneSnapshotCodec`** / **`FocusSession.FocusSessionCodec`**：`SceneSnapshotRecord.payload`、`FocusSessionRecord.segmentsPayload` / `costPayload` 的唯一编码约定
  （`.sortedKeys` + 日期 `.secondsSince1970`）。主 app 写、widget 读同一处；Task 10 只定了 `Data` 列没定编码，放这两个包是因为 widget 不链接 AppCore。

### AppCore（`76ef705`，`Sources/AppCore/` 27 个文件）

- **`AppCoreConstants`**：`Reload`（姿态 ≥ 600 s 且 ≤ 24/日；**结算 ≤ 3/日**；合计目标 30；defaults 键）、`Background`（`taskIdentifier`、`earliestBeginLeadTime = 20 min`、
  `medianWindowDays = 14`、`networkTimeout = 20 s`、无历史回退 8 h）、`Intraday`（桶长 300、近 15 min、rate₁₂₀ 窗 7200、HR_base 14 / 7 天窗与当日缓存键、断续锻炼回看 20 min、
  `workoutType` 交付只认 1 h 内结束的锻炼）、`Subtitle`、`Scene`（35 日睡眠、28 日中位、陈旧阈 36 h、无起床回退 06:00、入睡 12:00 圆周）、`Notification`、`Events`。每条带章节号，裁定值带理由。
- **`ReloadBudget`**（actor）：`permit(_:)` / `countsToday()` / `totalToday()`；状态 `ReloadBudgetState` JSON 持久化到 App Group defaults，当地日键切换即重置；姿态 10 分钟锚点一起清零。
  `SceneService.reload` 放行后落 `sceneReload` 事件（`SceneReloadEvent`：原因、时刻、当日各原因计数），超预算跳过并落 `degraded`（key `sceneReload.budgetExceeded`）——快照照写，
  下一次放行的姿态刷新自然带上新画面。
- **`SceneInputsBuilder`**：`facts(settlement:freshness:)`（`isScored = !isProvisional`、`isTravel` = 标签含 TRAVEL、`ageHalfWidth` = Δ 区间半宽）、
  `freshness(settlement:latestCycle:sleeps:now:)`（见裁定 2）、`ladder(settlement:)`、`forecastInputs(...)`（契约签名）、`habitualWakeSecondsOfDay` / `habitualBedtimeSecondsOfDay`
  （28 日中位；入睡 12:00 之前按次日 +24 h 再取中位，23:30 与 00:30 的中位是 00:00 不是中午）、`eveningEntry`（当地 20:00）、`stepsNow`（Σ 桶步数，无样本 nil）、`stepRatePerMinute120`。
- **`SceneService`**（actor）：五个入口（`refreshAfterSettlement` / `refreshPosition(reason:)` / `refreshForSession(_:)` / `exerciseEnded(at:)` / `showAgeLine(until:)`）都走同一条 `loadContext → writeSnapshot`：
  最新结算 + 35 日睡眠 + 最近周期 → 新鲜度与事实位 → 主睡眠（结算那一觉；待打分 / 陈旧时取最新非小睡）→ `intradayBuckets(from: 主睡眠 end 或当地零点, to: now)`（读不到 → 空桶 + degraded，
  小人线稿，不中断）→ HR_base（当日缓存，三级回退）→ **只推进新的完整桶**（`start + 5 min ≤ now` 且 `start > lastProcessedBucketStart`）经 `ActivityRecognitionPhase`，存回 `ActivityRecognitionStore`
  （App Group defaults：识别状态 + 最后处理桶起点 + HR_base 缓存）→ 预报输入（`wakeTime` = 主睡眠 end，缺失用首个心率桶起点并 `usesSteadyStateStart`；`lastWorkoutEnd` = 识别到的与
  HealthKit 已结束 Apple 锻炼取较晚）→ `WeatherForecaster.timeline` 从起床到 28 日中位入睡（5 min 栅格）→ `_bodyShape` 状态行 → `needsReauth`（最近一条 `whoopReauthKey` 事件）→ 进行中会话 →
  `SceneComposer.compose` → `SceneSnapshot`（基参数、天气时刻表、姿态时刻表、当地 20:00、`ageLineUntil`）→ `SceneSnapshotCodec` → `saveSceneSnapshot(reason:)`。每一行快照都是完整的（widget 只读最新一行）。
  会话姿态时刻表：读段 / 走动段 / 运动段 → `PostureInterval`，走动段 Δu = `FocusSessionMachine.walkPositionDelta(80 步/分 × 分钟, 阶梯, 逐段累积的起点步数)`。
  E(now) 由两过程模型算（含识别到的运动结束）。断续活动：最近 20 分钟内有类型属 `intermittentSports` 的 Apple 锻炼 → 退出宽限 4 桶。
  另有 `reload(_:)`（会话服务用）、`recognitionState()`、`heartRateBaseline()`；`refreshPosition` 返回 `PositionRefreshOutcome`（本轮是否判定运动结束）。
- **`HeartRateBaselineResolver`**（纯函数）：14 天窗（有心率的当地日 ≥ 14 且静止桶 ≥ 24）→ 7 天窗（≥ 7 日且 ≥ 24 桶）→ 睡眠 RHR + 8 → nil（落 `degraded`，识别本轮不推进）。白天窗 = 不在任何睡眠记录（含小睡）区间内。
- **`SubtitleComposer`**：需重授权 > 等待打分 > 空。
- **`BackgroundRefreshPolicy.earliestBeginDate`**：14 天内主睡眠 end 的当地钟点中位 + 20 min 的下一次（今天未到取今天，否则明天）；无历史 now + 8 h。
- **`BackgroundTaskScheduling`** 协议 + **`BackgroundRefreshRunner`**（actor）：`register()` 注册处理器、`submitNext()` 按库里 14 天非小睡 `end` 算时刻提交（失败只记日志——模拟器总拒绝）、
  `run()` = `hub.backgroundRefresh(timeout:)` 然后**无论成败 `submitNext()`**。
- **`TriggerHub`**（actor）：`appBecameActive`（触发 2 + 姿态刷新 + 会话兜底）、`protectedDataAvailable`（触发 3）、`healthObserverFired(identifier:)`
  （`sleepAnalysis` → 先 `hasRecentWhoopSleepWrite(within: 12 h)`，false 或抛错都不结算；`workoutType` → 最近 1 h 内结束的 Apple 锻炼取最晚 → `scene.exerciseEnded` + `focus.exerciseEnded`；
  `stepCount` / `heartRate` / `restingHeartRate` → 姿态刷新；`vo2Max` / `walkingSpeed` 不动）、`backgroundRefresh(timeout: = 20 s)`（`withTimeout` 两任务竞争，超时返回 false）。
  结算结果 `settled` / `provisional` / `corrected` / `needsReauthorization` 才 `refreshAfterSettlement`（最后一个是为了字幕换成「需要重新连接」），其余只刷位置。
  `coordinator` 参数类型是新协议 `SettlementPerforming`（`SettlementCoordinator` 遵循），测试注入慢 / 假编排器。
- **`FocusSessionService`**（actor）：执行 `FocusSessionMachine.reduce` 的 effects。`start(kind:rhythm:)`（kind nil → 识别为运动则运动会话；rhythm nil → 今晨状态档的默认表，档缺 / 临时 / TRAVEL 按 Steady）
  → 写记录（`FocusSessionRecordMapper`，13 列是状态的完整投影）→ `scene.refreshForSession` → `activity.start`（失败只记日志，会话照常）→ `notifications.schedule(NotificationPlan)` → `scene.reload(.sessionStart)`；
  `end(reason:)`（`.user` → `.userEnd`、`.auto` → `.exerciseEnded`、`.timeout` → `.tick`）→ 取消通知 → `ended` 事件 → **先 `update` 已结束无句的内容** → 记下 `dismissAfter` → reload(.sessionEnd) →
  最后 `computeCost`：`intradayBuckets` → `HeartRateBucket`（拉桶失败 / HR_base 不可得都回喂空桶）→ `reduce(.costComputed)` → **带句内容真 `end`**，`retention` = 到 `dismissAfter` 的剩余（15 min）；
  `rate(_:)`：事件 `selfRating` + 记录列副本，首击为准，Live Activity 已 end 不再 update；`checkTimeout()`：运动会话先看识别状态 `lastExerciseEnd > start` → `.auto` 收尾，否则 `.tick`
  （到兜底收尾；未到只刷 Live Activity 内容，按 `==` 去重）；`exerciseEnded(at:)`（只对运动会话）；重启后从库里载入进行中的会话，或最近 4 h + 15 min 内结束的那场（保留期内可自评）。
- **`NotificationPlan.requests(for:)`**：走动段起点 ≤ 8 条，`id = focus.walk.<会话号>.<序号>`，时间敏感；`ids(for:)` 供取消。文案是占位常量（Task 15 定）。
- **`AcuteNotificationGate`**（actor）：急性红色 ≤ 1/日，当地日计数持久化（规格 7.4；阶段 4 接触发与文案）。
- 协议：`WidgetReloading`、`LiveActivityPresenting`、`NotificationScheduling`（+ `NotificationRequestSpec`）、`BackgroundTaskScheduling`、`SettlementPerforming`；`SharedDefaults`（见裁定 6）。

### App target（`29da21b`）

- `App/Adapters/`：`WidgetCenterReloader`（`reloadAllTimelines`）、`BackgroundTaskAdapter`（`BGTaskScheduler.register` / `submit`；处理器在 `Task` 里跑，expiration handler 取消并以失败结束，
  `setTaskCompleted` 只调一次）、`ActivityKitPresenter`（无状态 struct，按 `sessionID` 从 `Activity.activities` 找；`end(dismissalPolicy: .after(now + retention))`）、
  `UserNotificationScheduler`（`UNCalendarNotificationTrigger` + `.timeSensitive`；entitlement `com.apple.developer.usernotifications.time-sensitive` 已加）、
  `HealthObserverAdapter`（申请 8 种读权限、`HealthKitBackgroundDelivery.enable` + 持有观察者、回调 → `hub.healthObserverFired`）。
- `Shared/FocusActivityAttributes.swift`：`ActivityAttributes`，`ContentState = LiveActivityContent`，同一份源文件编进 app 与 widget（ActivityKit 按类型名匹配）。
- **`AppEnvironment`**：接 `AgeService(lifeTable: LifeTableRegion.table(settings:locale: .current))`、`SettlementCoordinator(age:budgetStore: UserDefaultsRequestBudgetStore)`；
  `ReloadBudget` + `SceneService` 在 `init` 建，`FocusSessionService` / `TriggerHub(focus:)` / `BackgroundRefreshRunner` 随档案建；`bootstrap()` 之后 `startServices()`：HealthKit 读权限 → 来源缓存 →
  观察者 → 通知权限 → 提交下一次 BG 刷新 → 监听 `protectedDataDidBecomeAvailableNotification`（触发 3）。`static shared()`：前台 `.task` 与 BGTask 处理器共用一个实例（BG 唤醒时 UI 场景可能不存在）；
  `runBackgroundRefresh()` 在引擎未就绪时也提交下一次（链不能断）。Task 1 留下的 `TODO(Task 10)` 已落地：容器建好后写 schema 标记。
- `DualVitalsApp`：`init` 里注册 BGTask（启动完成前）；`scenePhase == .active` → `appBecameActive()`（触发 2）；首屏建好后立刻走一次触发 2。

## 裁定（规格或简报未给、或两处冲突）

1. **结算 reload 做成硬上限 3/日**：简报契约写「其余总放行但计数」，控制者的硬约束写「每日 ≤3 次显式 reload…超预算跳过并记 degraded」，规格 15 写「结算 1–3 次/日」。
   取交集：`postureOrPosition` 按简报（10 分钟 + 24 次），`settlement` 按规格的 3 次做硬预算，会话 / 运动结束 / 年龄行总放行但计数（会话的 reload 丢了组件就停在旧姿态）。
   超预算只跳过 reload、快照照写，最多晚一次姿态刷新（≤ 10 分钟）。合计目标 30 只记日志。
2. **结算新鲜度**（规格 10.6「绝不用旧值冒充今日值」，简报未提）：库里出现比结算更新的周期（今晨已拉回、recovery 待打分）→ 按未 SCORED 画虚线 + Steady，天空按今晨主睡眠照常；
   结算距今 > 36 h（WHOOP 断连 / 需重授权）→ 未 SCORED + 无睡眠记录（天空空白、小人从起点出发）。`facts(settlement:needsReauth:)` 的 `needsReauth` 参数改成 `freshness`：
   `SettlementFacts` 没有 needsReauth 字段，那个参数在事实位上无处落，需重授权只影响字幕。
3. **HR_base 的「不足 14 天」按有心率的当地日数计**（14 日 → 7 日 → RHR + 8），再叠加 Task 7 的静止桶 ≥ 24 判据。若只按桶数，7 天窗 ⊂ 14 天窗，第二级永远不可达（先按桶数实现时测试钉出了这一点）。
4. **`heartRate` 加进后台交付清单（hourly）**：规格 11.5 的六项没有它，但 10.4「延迟的诚实说明」按它的每小时交付估「手机后台 → 组件」延迟，简报也写 `stepCount/heartRate → refreshPosition`。
   `BackgroundDeliveryPlanTests` 的集合断言改成七项。
5. **Live Activity 收尾顺序**：`update(已结束、无句)` → 拉桶 → `end(带句, retention 到 dismissAfter)`——成本句一到就 `end`，不等 15 分钟或自评（app 被挂起时定时 `end` 不可靠）。
   代价：自评后 Live Activity 不能再改画（ActivityKit 限制），`awaitingRating` 在锁屏上停留到撤下；app 内弹层照常。Task 14 的视图把五个自评按钮当一次性控件。
6. **`SharedDefaults`**：`UserDefaults` 未标注 Sendable，Swift 6 不允许传进 actor 的同步初始化器（"sending risks causing data races"），契约 `init(defaults: UserDefaults…)` 改成
   `init(defaults: SharedDefaults…)`（`@unchecked Sendable` 包装，与 Task 11 `UserDefaultsRequestBudgetStore` 同一理由）。
7. **`workoutType` 交付只认最近 1 h 内结束的 Apple Watch 锻炼**（WHOOP 整批写入、恢复备份不触发收尾）；断续判定看最近 20 分钟内的 Apple 锻炼类型。
8. **`TriggerHub` 多一个 `focus: FocusSessionService? = nil`**：位置刷新判定运动结束与 `workoutType` 交付都要交给会话服务；契约的 init 没有会话服务的位置。
9. **`kind == nil` 的自动选择只看识别状态**（`current == .exercising`）：HealthKit 没有「进行中锻炼」的查询（`HKWorkout` 在结束后才写入），规格 10.5「或 HealthKit 有进行中锻炼」阶段 3 做不到。
10. **`postureTimeline` 的 Δu 逐段累积起点步数**（第一段从 stepsNow 起，之后每段 + 80 × 分钟）——阶梯分段线性，累积比各段都从 stepsNow 起更接近真实位移。
11. **HR_base 当日缓存**：14 天 × 288 桶的统计查询每个当地日只跑一次（`ActivityRecognitionStore.loadBaseline`）。
12. **`intradayStart`**：主睡眠 end；主睡眠缺失或起床 > 36 h 用当地零点；起床时刻缺失时 `wakeTime` 用首个心率桶起点，连心率也没有用当地 06:00（`fallbackWakeHour`）。

## 测试（+49，逐条对应简报清单）

- `ReloadBudgetTests`（4）：9 分钟拒绝 / 10 分钟放行 / 第 25 次拒绝；结算与会话原因计数、结算第 4 次拒绝；跨当地日重置（含 10 分钟锚点）；跨实例持久化。
- `SceneServiceTests`（13）：结算后快照含天气时刻表（首条 = 起床瞬间）与 20:00 条目、reason、reload 一次、`sceneReload` 事件；**只推进新桶**（历史桶改写成运动量级也不重放：`stateSince` /
  `lastExerciseEnd` 不变）且状态持久化；预算跳过 + degraded + 快照照写；HR_base 三级回退（14 日 / 8 日退 7 天窗 / 睡眠区间剔除 → RHR + 8 / nil）；字幕；临时结算与重授权字幕；
  新鲜度两种改写；HealthKit 读不到 → 线稿 + degraded；无结算抛错；会话快照的姿态时刻表与 Δu 递增、结束清空；运动结束 → 歇着、reason、计数；年龄行快照与时间线展开；断续宽限。
- `TriggerHubTests`（7）：sleepAnalysis 无写入 / 13 h 前不结算且谓词只带 WHOOP；12 h 内结算并刷新；workoutType 无锻炼忽略 / 有则 exerciseEnded 且不结算；前台 = foreground + 姿态刷新、
  解锁 = protectedDataAvailable + 临时结算刷新场景；stepCount / heartRate 刷位置、vo2Max 不动；`withTimeout` 语义 + 快编排器成功；慢编排器超时返回 false 且不刷新场景。
- `BackgroundRefreshTests`（4）：中位起床 + 20 min 的下一次（今天 / 明天 / 15 天前不计 / 无历史 + 8 h）+ 三常量；register / submit 经协议且小睡不进中位；处理器末尾重新提交（提交失败不影响返回值）；
  超时仍重新提交。
- `FocusSessionServiceTests`（11）：开始（记录 13 列往返、LA start 内容、≤ 8 条时间敏感通知的时刻与 id、reload、事件、姿态时刻表、进行中再开拒绝）；Recover 25/10 与 kind nil；
  结束（`update` 无句 → `end` 带句「坐了 45 分钟，心率略高，起身后落得快」保留 15 min、取消通知、reload、事件、成本列、姿态时刻表清空、再 end 为 nil）；拉桶失败回喂空桶；
  自评事件 + 列 + 首击为准 + LA 不再 update；无会话 / 进行中不能评；3 h 兜底（未到点只刷 LA 且去重）；识别 `lastExerciseEnd` 收尾运动会话（开始前的旧结束不算）；
  `workoutType` 只收运动会话；LA 请求失败不中断；重启后载入。
- `NotificationTests`（5）：走动通知计划封顶 8 与运动会话为空；急性红色 ≤ 1/日；两个编码器往返与逐字节稳定；记录映射往返与损坏段表；入睡中位跨午夜。
- `IntradayBucketTests`（5，HealthKitSourceTests）：步数 / 心率来源谓词各自过滤 WHOOP；完整栅格 nil 语义；无手表来源心率整列 nil 且不查；缓存未就绪抛错；亚秒抖动归桶。

## 变异验证（均已改回，1249/1249）

1. 预算 10 分钟改 0 → `ReloadBudgetTests` + `positionReloadRespectsBudget` 红（6 处）。
2. `permit` 去掉计数 → 同两组红（11 处：第 25 次不再拒绝、结算第 4 次不再拒绝、计数为空）。
3. `BackgroundRefreshRunner.run` 末尾去掉 `submitNext()` → `BackgroundRefreshTests` 红（4 处）。
4. Live Activity 在 `dismissLiveActivity` 效果处就 `end`（成本句到达前）→ `FocusSessionServiceTests` 红（2 处：`end` 的内容无句、拉桶失败那条的句子为 nil）。
5. `TriggerHub` 去掉 `hasRecentWhoopSleepWrite` 判断 → `TriggerHubTests` 红（3 处）。
6. 只推进新桶的过滤去掉 → `positionRefreshAdvancesOnlyNewBuckets` 红（3 处：`stateSince` 挪到 10:00、`lastExerciseEnd` 非 nil、姿态变歇着）。

## 传下去的口径（Task 14 / 15）

- **Task 14**：`SceneSnapshotRecord.payload` 用 `SceneEngine.SceneSnapshotCodec.decode`；`FocusSessionRecord.segmentsPayload` / `costPayload` 用 `FocusSession.FocusSessionCodec`；
  `FocusActivityAttributes`（`Shared/`）已在 widget target 里，Live Activity 视图按 `LiveActivityContent` 画；`eveningEntryAt` 总是当天 20:00（已过也放，展开时被裁掉），`.atEnd` 锚点自补（Task 8 传下）；
  会话中的姿态时刻表已含 Δu，`ProgressView(timerInterval:)` 以段起点 / 终点条目的 `position` 为两端；`Button(intent:)` 的 reload 不经预算，但 intent 里的会话开始 / 结束经 `FocusSessionService`（它自己会 reload 并计数）。
- **Task 15**：`AppEnvironment.focus` / `scene.showAgeLine(until:)` / `hub.appBecameActive()`；设置页的节奏覆盖走 `start(kind:rhythm:)`；自评弹层调 `focus.rate(_:)`（LA 已 end，弹层是自评的第二入口）；
  「起身走走」两条文案在 `AppCoreConstants.Notification`。

## 疑虑与留给后续的

1. **结算 reload ≤ 3/日是裁定 1 的取舍**：一天里 `settled` → `corrected`（用户编辑睡眠）→ 再 `corrected` 之后第 4 次只写快照不 reload，组件最多晚 10 分钟。若收口闸要严格按简报「结算总放行」，改 `dailySettlementCap` 即可（测试 `settlementAndSessionReasons` 同步改）。
2. **BGTask 处理器与 UI 的竞争**：BG 唤醒时 `AppEnvironment.shared()` 建组合根并 `bootstrap()`（含权限申请——后台申请只会读已授权状态）；若用户从未打开过 app，`needsProfile` 为 true，
   处理器返回 false 但仍提交下一次。实机看 BG 唤醒时 `bootstrap` 的耗时是否挤占 20 秒窗（`docs/field-validation.md` 可加一项）。
3. **Live Activity 自评后画面不变**（裁定 5）：若实机觉得别扭，改成「先 `update` 带句、自评或 15 分钟后 `end`」，但 app 挂起时 `end` 得靠下一次 `checkTimeout`。
4. **`refreshPosition` 每次都写一行快照**（≤ 24 次/日 + 前台若干），`keepSceneSnapshots = 48` 裁剪着；实机看 SwiftData 写入耗时。
5. **`SceneService.loadContext` 每次读 35 日睡眠、3 日周期、体型行、活跃会话、降级事件**（`latestDegradationReason` 整表按 kind 取）：macOS 测试毫秒级；事件表变大后（一年 ~ 千条 degraded）实机看。
6. **`hasRecentWhoopSleepWrite` 抛错时不结算**（读不到即静默退出，规格 11.5「后台被唤醒时读取失败静默退出」）；前台触发不受影响。
7. **`ActivityKitPresenter.update` 找不到活动即跳过**：用户关了 Live Activity 时会话照常，只是锁屏没画面；`start` 抛 `disabled` 只记日志。
8. **HR_base 的三级回退按有心率的当地日数计**（裁定 3）：新用户前 7 天只能用 RHR + 8；第 7–13 天用 7 天窗。规格「不足 14 天用 7 天」的字面就是这个意思，但若收口闸认为「不足」指桶数，第二级又会变成死档。
9. **`intermittentSports` 的对照依赖 `HKWorkoutActivityType.name`**：Apple Watch 上的「其它」类型球类仍映成 "other"，宽限按通用 5 分钟。
10. `AppEnvironment.shared` 是进程内单例（静态变量）：Task 15 的 SwiftUI 视图应经它拿组合根，不要再 `production()` 一份。

## 提交

- `89de8ed` `feat(healthkit,scene,focus): 日内 5 分钟桶（步数和 + 心率均值、来源谓词）、白天心率后台交付、断续运动类型名、SceneSnapshot 与会话段表的跨进程编码约定`
- `76ef705` `feat(app-core): 场景服务与 reload 预算、四级触发中枢与 BG 任务常量、专注会话服务（Live Activity、通知、自评事件）`
- `29da21b` `feat(app): 五个框架适配器、组合根接年龄服务 / 触发中枢 / 会话服务 / BG 刷新、Live Activity 属性共享源文件`（提交信息里写的「Task 12 报告与 progress」实际不在 git 里：`.superpowers/` 被 gitignore）
