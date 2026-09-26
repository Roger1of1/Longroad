# Task 11 报告：Ingestion——年龄与微生命接进结算、追赶补拉、并发合并、导入去重、观察者过滤

日期 2026-09-19。分支 `main`。测试 1200/1200（原 1137，新增 63；`swift test --no-parallel` 20.9 s）；
`xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` BUILD SUCCEEDED。
提交：`7694be1`（HealthKitSource + Storage 地基）、`a1e6986`（Ingestion 本体）、本报告与 progress 一条。
`Package.swift`：Ingestion 加依赖 `AgeEngine`、`SceneEngine`（后者只为 `BodyShapeState` / `BodyShapeSmoother`）；widget target 不链接 Ingestion，边界不变。

## 做了什么

### 年龄与微生命接进结算（规格 6.4–6.6、10.2）

- **`AgeSettling` / `AgeSettlement` / `AgeService`**（`Sources/Ingestion/`）。`AgeService.settle` 每次做三件事：
  1. 日更：`DailyMicrolifeSettler.settle(steps: 上一周期 Apple 聚合的步数, totalSleepTime: 主睡眠已打分才给 TST, labels: 引擎输出标签)`
     与 `MicrolifeLadderBuilder.ladder`；
  2. 周更：`WeekIndex.index(at)` 大于库里 `_ageWeekly` 快照的 `weekIndex` 时算一次——`AgeInputsBuilder` 建 `AgeInputs` + 校准门五计数，
     `CalibrationGate` 判校准中，`WeeklyAgeUpdater.update(&lag, …)` 推进 `_ageLag`，**非校准中**时 `BodyShapeSmoother.update(&bodyShape, Δ, weekIndex)`
     推进 `_bodyShape`；三份状态各存一行（`VitalsStore.saveState`，`engineVersion = AgeEngine.version`），落一条 `ageWeekly` 事件
     （`AgeWeeklyEvent`：估计 + 五计数 + 体型状态）。同周再结算复用上次估计；引擎失败（`output == nil`）沿用上次、没有上次才现算。
  3. 状态项：`StatusItem.evaluate(output:row:intraCorrelation:)`；ρ 用近 90 天（按 dayIndex 取最近 90 份）输出估，≥42 对才替换 0.5（|r| 钳 [0, 0.9] 在 Task 4 的实现里）。
  年龄行 `AgeLineFormatter.line(actualAgeYears: floor(profile.ageYears), estimate, statusAdjustment: status.years)`。
- **`AgeInputsBuilder`**：sleepRHR / walkingSpeed 取最新一份带该特征的 `DailyEngineOutput.features[key].level`，posteriorSD = 90% 区间半宽 ÷ 1.645
  （复用 `AgeParameters.Status.levelIntervalHalfWidthToSD`），样本数 = 输出里有观测的夜数；vo2Max 取 60 日合格样本（有限、在 clampRange [15, 80] 内）均值，
  posteriorSD = 1.2/√n，`isStale` = 28 日无样本，窗内一条都没有则不出现；SRI 由 35 日睡眠算 5 个周值（最近一窗以昨天为末日、逐窗前推 7 天），
  `smoothed` 取最近 4 个非 nil 周，posteriorSD = 周间样本 SD ÷ √n；SBP nil；`hasRecentHypertensionEvent` false。
  校准门计数按 Task 4 口径：`vo2MaxSamples` / `walkingSpeedWeeks` 都是**近 8 周（56 天）窗内**计数（步速按 `WeekIndex` 去重成周数），
  `scoredNights` 累计，`sriValidWeeks` = 5 窗里非 nil 的周数，`daysSinceFirstScored` = 首个打分周期开始的当地日到今天。
- **输出的来源**：`engineRun` 事件（`store.events(kind:from:to:)` 取近 120 天记录的）逐条解码、每周期取 `recordedAt` 最新的一份（与 R-17-2
  「同一 cycleID 多条 engineRun」约定一致），再用本次的 `output` 覆盖同周期。不从引擎快照读——快照只有状态没有逐日输出。
- **`SettlementCoordinator.writeSettlement`** 展开 28 字段：微生命三值两分量、可评估位；`ladderPayload` = 标准 `JSONEncoder` 的阶梯 JSON；
  `baselineAgeLower/Upper` = **Δ 的区间**（`AgeInterval.lower/upper`，相对实际年龄，不是绝对年龄；`ageHalfWidth` 由 Task 12 取半宽）；
  `ageDelta` / `ageDisplayDelta` / `ageIsCalibrating` / `ageLine` / `ageWeekIndex`；`statusAdjustmentYears`；`statusTier` 缺档时**列保持**（本周期已有结算 →
  最新一行 → 都没有取 `.steady`）；`hasSleepRecord` = 主睡眠已配对（走到写结算必为 true）；`watchWornYesterday` = 心率桶数 ≥ 120；`ageEngineVersion`。
  `headline` 暂与年龄行同文、`advice` 空串（Task 15 的字幕另有来源）。引擎失败时质量上限 `.partial`（承接清单第二节裁定）。
  目标行只为状态项建：`FeatureRow(cycle:mainSleep:recovery:labels: 引擎标签)`——白天字段今天还没有，状态项也不看它们。
- 阶段 2 的 `init(whoop:store:health:engine:now:calendar:)` 保留为 `age = nil` 的便捷版本，走骨架路径（现在也写事实位）；`App/AppEnvironment.swift` 未动。

### 承接清单第一节第 1、2、6、7 条

- **第 1 条 `CatchUpPlanner`**（纯函数）+ 编排器的 `performCatchUp`：这一页落完之后、跑引擎之前。
  - 分页追赶：库里**最后一个已闭合**周期（不算这一页里的；停在 `end == nil` 的陈旧开放周期不算闭合，会被一起拉齐）与页里最早周期的 `start`
    相差 > 36 h（复用 `FeatureRowBuilder.missingCycleGapThreshold`，同一个「中间缺了周期」口径）→ `cycleFetchStart = max(lastClosed.start, now − 90 天)`
    （规格 11.3 回填深度），`whoop.cycles(start:end: nil)` + `whoop.sleeps(start:end: nil)` 逐条 ingest。库里只有这一页（首次运行）→ 不追赶，那是回填的事。
  - 补拉 recovery：近 14 天、不是本次目标的周期，recovery **缺失或 PENDING**，且结算缺失或 `isProvisional` → 按 start 升序逐个 `recovery(forCycle:)`，
    每日 ≤6。补拉计划在分页落库**之后**再算一次（新拉回的周期也可能缺 recovery）。`UNSCORABLE` 视为终态不补拉（裁定，见疑虑 3）。
  - 任何 `.inserted` / `.replaced` → `IngestChanges.catchUpChanged` → `historyChanged` → 引擎 `forceReplay`。追赶出错不抛：记日志、写进事件，主路径照常。
  - `catchUp` 事件（`CatchUpEvent`：起点、拉回的周期/睡眠数、补拉的周期号、打分数、是否改了历史、当日已用请求数、错误）只在有动作时落。
- **请求预算 `WhoopRequestBudget`**（规格 11.3 ≤12 次/日）：当地日计数（`dayKey` 按编排器日历），`requests` 与 `recoveryRefetches` 两个数；
  主路径的三次请求**只计不阻**（结算是主功能），追赶前看 `remainingRequests ≥ 2`（分页要周期 + 睡眠两次）与 `remainingRecoveryRefetches`
  （= min(总剩余, 6 − 已补拉)）。持久化走 `WhoopRequestBudgetStoring`（生产 `UserDefaultsRequestBudgetStore(defaults: App Group)`；
  编排器 `budgetStore` 为 nil 时只在内存计——测试用）。`coordinator.requestBudget(at:)` 可读。
- **第 2 条 `EngineService`**：`reason == .noSnapshot` 时先取 `store.cycleIDs(withEventKind: "engineRun")`，这些周期的 engineRun / finding / degraded
  （含 R-17-4 的配对不一致）不再写，**目标周期也在内**（它的事件也在备份里）；`EngineReplayEvent.skippedEventCycles`（自定义 `init(from:)`，旧事件解码为 0）。
  其它重放理由不去重（快照在，R-17-2 已保证只写新天）。
- **第 6 条**：`settle(trigger:)` 里 `inFlight: Task<SettlementResult, Never>?`，有在飞就 `await inFlight.value`；无则建 `Task { settleUnmerged }`、存、等、清。
  触发源记首个。
- **第 7 条**：`HealthKitSource.hasRecentWhoopSleepWrite(within:now:)`——谓词只带 `com.whoop.iphone`（新 `HealthQuerying.latestSampleEnd(category:allowedSources:)`，
  `HealthCategory.sleepAnalysis`，不走来源缓存、按 bundle id 现查），拿到 `endDate` 后判 `≥ now − within`。Task 12 的 `TriggerHub` 在观察者回调里先问它。
  另加 `vo2MaxSamples(from:to:)`（新 `HealthQuerying.samples`，只查手表来源）与 `workoutsEndedAfter(_:until:)`（只给已结束的锻炼）。

### 其它

- `Degradation.missing` 收窄：`SettlementDegradation.shouldRecord(degradationKey:)` 只让 lnRMSSD / sleepRHR / respiratoryRate / skinTemp / spo2 的 `.missing` 落事件；
  vo2Max / steps / walkingSpeed / standHours / sleepOnsetShift / totalSleepTime 的 `.missing` 是数据不落事件；**非特征键**的 `regressors.missing`（R-6-1，
  协变量缺失 → HRV/RHR 当夜不入滤波）是真信号，照落。
- **Task 10 的 `needsReauth`**：确认复用 degraded 事件机制合适（widget 只能读 Storage；事件表追加写 + 「最近一条同 key」已是既有模式），并把**写入方**接上：
  编排器在 WHOOP 抛 `needsReauthorization` 时落一条 `EventLogEntry.whoopReauthKey` 的 degraded 事件（`cycleID` 空串；**只在翻转时**——上次已是「需要」不再追加，
  靠新的 `VitalsStore.latestDegradationReason(key:)`），`recentCycles` 成功后若上次是「需要」再落一条 `reason == resolved`。每天 4 次触发不会堆 4 条。
- `HealthSummarising` 加 `vo2MaxSamples(from:to:)`，`WhoopReading` 加 `cycles(start:end:)`；适配器与假对象同步。
- `ProfileSettings`：`lifeTableRegion` 改 `String?`（nil = 跟随设备地区），新增 `vo2MaxCalibrationOffset: Double?`；阶段 1 存的 JSON（`"CN"`、无 offset 键）照解。

## 裁定（规格或简报未给）

1. **寿命表区域来源（Task 5 传下）**：`LifeTableRegion.resolve` = 设置页显式选择 > 设备**「地区」**（`Locale.current.region`）> `LifeTable.fallbackRegion`（WORLD）。
   理由：期望寿命反映的是**居住地人群**的死亡率（医疗与环境），与界面语言无关；`zh_US`（在美国用中文，Roger 的情形）的地区是 US → **US 表**，不是 CN。
   设备「地区」（系统设置 → 通用 → 语言与地区 → 地区）正是「我在哪」的既有答案，用户不必另填；换国家长住的人在设置页改。不在内置五区域（如 DE）回退 WORLD——
   没有采纳 Task 5「回退 CN」的建议：中国用户的设备地区本来就是 CN 会命中 CN 表，回退只对五区域之外的人生效，WORLD 比 CN 更中性；代价是 k 高 10–20%（Task 5 报告），
   方法页要写「寿命表按设备地区；可在设置页改；不在列表内的地区用世界表、数值偏严」。**方法页（Task 15）要写这一段。**
2. **VO2 校准偏置「一次算好存 settings」**：`ProfileSettings.vo2MaxCalibrationOffset` 由设置页在用户填校准值时调 `AgeInputsBuilder.vo2MaxCalibrationOffset(calibration:samples:now:)`
   算好写入；没存但有校准值时 `AgeInputsBuilder` 按当前 60 日均值临时算一份（首周过渡）。**Task 15 设置页必须存这个字段**，否则每周按当前均值重算会把 VO2 max 永远钉在实验室值上。
3. **`_ageWeekly` 第三行**：简报只列了 `_ageLag` / `_bodyShape`。「同周复用上次估计」需要整份 `BaselineAgeEstimate`（含 contributions 与区间四来源），结算行里存不全，
   事件表不该当状态读，所以多存一行 `EngineStateRecord.featureKey == "_ageWeekly"`。`AgeEngine.version` 不等时这一行视为过期（本周重算），`_ageLag` / `_bodyShape` 保留（显示连续）。
4. **周更节拍的门用 `_ageWeekly.weekIndex` 而不是 `_ageLag.weekIndex`**：`IntegerLag.update` 校准中不推进，`DisplayLagState.weekIndex` 会一直是 nil，按简报字面会天天周更、天天写 `ageWeekly` 事件。
5. **`statusTier` 缺档的默认**：库里没有任何结算时取 `.steady`（2）而不是 0（Recover）——场景侧本来就靠事实位取 Steady，列值只是「保持」的载体。
6. **补拉不补 `UNSCORABLE`**：WHOOP 数据不足的终态，每天白耗预算直到出 14 天窗。
7. **追赶分页的页数**：简报没给「每次触发最多补 N 页」；按规格 11.3 回填 90 天钳起点，`WhoopAPI.cycles` 25 条/页 → 最多 4 页，预算按 1 次计（`fetchAll` 内部分页）。
8. **主路径不受预算阻断**：预算用尽只阻止追赶。规格 11.3 的 12 次是「cycle + recovery + sleep + workout 各 1 + PENDING 重试 ≤4×2」，正常一天最多 4 次触发 × 3 = 12，
   追赶的 6 次份额是在此之外的裁定（简报 `maxRecoveryRefetchesPerDay = 6`）；两者相加可能到 18——要严格 ≤12 就得让重试也让位于追赶，留给实机数据再定。
9. **体型平滑校准中不推进**：与整数滞后同一规则（解除校准后第一次周更 smoothed = Δ）。

## 测试（+63，逐条对应简报清单）

- `SettlementAgeAndCatchUpTests`（13）：28 字段逐项 + 阶梯可解码 + 年龄引擎收到的参数；真实 `AgeService` 端到端（冷启动「校准中」）；事实位 119 vs 120；
  引擎失败（output/row nil、partial、statusTier 保持）；四档缺失列保持；临时结算也调年龄引擎；追赶缺 3 个周期从最后闭合周期分页（假源记录 `cycles(start:end:)` 与 `sleeps` 参数、
  库里周期与 recovery 齐全、`catchUp` 事件摘要）；临时结算过的周期次日补拉；每日 ≤6（同日第二次不拉、次日拉剩下的）；日预算 ≤12（用尽时不追赶、计数跨实例持久化并按日重置）；
  并发两次 settle 一次拉取一次引擎、结果相同；在飞完成后再次 settle 正常；重新授权标志翻转只落一次。
- `AgeServiceTests`（7）：同周复用 / 跨周新周更 + `ageWeekly` 事件；冷启动校准中但微生命照算；引擎失败沿用上次；TRAVEL 不可评估；缺 Apple 聚合 / 主睡眠未打分的 partial；
  60 天历史解除校准中（五计数、RHR 贡献来自 engineRun 事件的 DLM 水平、体型首次推进 = Δ、VO2 查 60 日窗）；状态行损坏按空处理。
- `AgeInputsBuilderTests`（10）：RHR / 步速来自 DLM 水平与 SD 换算；步速退回更早输出；VO2 60 日均值 / 不合格样本 / 28 日 stale / 缺失不出现；SRI 35 日 5 周 → 95、3 周不出现；
  ρ 41 对 0.5、42 对 0.9；门计数；校准偏置三种情形；参照覆盖透传。
- `CatchUpPlannerTests`（9）、`WeekIndexTests`（4，周一为界、跨年连续、按日历时区）、`WhoopRequestBudgetTests`（4）、`LifeTableRegionTests`（2）。
- `EngineServiceTests` +4：导入后无快照重放不重写已有 engineRun 的周期事件（三种事件计数 + `skippedEventCycles == 4`）；forced 不去重；旧摘要解码；missing 只对夜间五键。
- `WhoopSleepWriteTests`（5）：谓词只带 WHOOP 来源、13 小时前 false / 恰 12 小时 true / 无样本 false、只有手表来源 false、VO2 样本的来源与区间、`workoutsEndedAfter`。
- Storage +3：`saveState` / `loadState` 幂等与互不干扰、`events(kind:from:to:)`、`latestDegradationReason`。`ProfileSettingsTests` +1（阶段 1 布局照解）。
- 既有 5 条编排器测试的事件计数按追赶调整（两夜夹具里 P 的 recovery 库里没有 → 多一条 `catchUp`）；引擎失败那条按新规则改判 partial；另加一条单周期夹具「只有 settlement 一条」守住无追赶时不多写。

## 变异验证（均已改回，1200/1200）

1. 去掉在飞任务判断 → `并发两次 settle…`（拉取 2 次、引擎 2 次、settlement 事件 2 条）与 `在飞完成后…` 红（5 处）。
2. 导入去重集合改成空 → `导入后无快照重放…` 红（7 处：周期 1–4 各多一条 engineRun、总数 10 ≠ 6、degraded 重写、`skippedEventCycles` 0 ≠ 4）。
3. 日预算计数去掉（`countRequest` 不计）→ 两条预算测试红；补拉份额去掉（`remainingRecoveryRefetches` 只看总数）→ `WhoopRequestBudgetTests` 红——
   编排器层的 ≤6 测试没红，因为 `CatchUpPlanner` 自己也按 `refetchesUsedToday` 截断（两层各有一条测试守着）。
4. 观察者过滤去掉：12 小时判定去掉 → `13 小时前…` 红；谓词不带来源 → 两条来源断言红。

## 传下去的口径核对

- Task 4：`vo2MaxSamples` / `walkingSpeedWeeks` 按近 8 周窗计，`daysSinceFirstScored ≥ 56` 的豁免由 `CalibrationGate` 自己判；|r| 钳 [0, 0.9] 在 `StatusItem` 里。
- Task 5：区域来源见裁定 1。`LifeTable.bundled` 抛 `regionNotFound` 时 `LifeTableRegion.table` 回退 WORLD。
- Task 10：`needsReauth` 机制确认合适并接上写入方（见上）。
- 引擎调用约定不变：rows 仍从库里第 0 个周期起下标连续；任何 ingest 变化（含追赶）即 `forceReplay`；`profile` 不等即重放（未动）。

## 疑虑与留给后续的

1. **组合根没接**：`App/AppEnvironment.swift` 仍用阶段 2 的便捷 init（`age = nil`，骨架结算）。接线是 Task 12 的事，需要：`AgeService(store:profile:settings:lifeTable: try LifeTableRegion.table(settings:locale: .current), health: HealthKitSummaryAdapter, calendar:)`、
   `SettlementCoordinator(…, age:, budgetStore: UserDefaultsRequestBudgetStore(defaults: App Group), …)`；`TriggerHub` 的观察者回调先问 `hasRecentWhoopSleepWrite(within: 12 h, now:)`。
   App target 若要直接 `import AgeEngine` 得在 `project.yml` 加产品并重新生成工程。
2. **Task 15 设置页两处必做**：填 VO2 校准值时算好并存 `vo2MaxCalibrationOffset`（裁定 2）；地区选择器写 `lifeTableRegion`（nil = 跟随地区），方法页写裁定 1 的那段。
3. **预算总量可能到 18**（裁定 8）：主路径 12 + 追赶 6。要严格 ≤12 需把 PENDING 重试与追赶合成一个预算，等实机看一天实际触发几次再定。
4. **编辑过的旧夜的 recovery 不会被补拉**：补拉条件要求结算缺失或临时；用户在 WHOOP 里编辑 3 天前的睡眠时，48 小时回看窗拉不到那条睡眠、补拉也不看它，
   库里那夜的 recovery 停在旧的 SCORED（不会丢，只是不刷新）。规格 11.4「允许追溯 48 小时」范围之外，明文接受。
5. **`AgeService.loadContext` 每次结算读全库周期 + 近 120 天 engineRun 事件并逐条解码**（一年 ~700 条、每条几 KB）：macOS 测试里毫秒级，实机看 Task 12 的结算耗时；
   若慢，改成只在周更那次读事件、ρ 存进 `_ageWeekly`。
6. **`latestDegradationReason` / `ReadOnlyVitalsStore.latestNeedsReauthorization` 在 `recordedAt` 相同时先后不定**：生产两次落事件时刻不同，不是问题；测试用了不同时刻。
7. **同一天多次结算的 `ageWeekly` 事件**：追赶把历史改了也不会重算周更（同周复用）；周更用的是那一刻库里的数据，追赶补齐的夜要到下周才进 AgeInputs。可接受（周更本来就是周节拍）。
8. **`WeekIndex` 的日历**：`AgeService` 用注入的 `calendar` 取当地日；Task 12 传 `Calendar.current`（或 `deterministic(offset: 当前时区)`）都行——`WeekIndex` 不看 `firstWeekday`，按 2020-01-06 数天。
   跨时区旅行的那一周可能提前/推后一天换周，无害。

## 提交

- `7694be1` `feat(healthkit,storage): 睡眠观察者两道过滤的读数入口、VO2 max 逐条样本、派生状态行与事件区间查询`
- `a1e6986` `feat(ingestion): 年龄与微生命接进结算（日更 + 周更）、追赶补拉、并发 settle 合并、导入后事件去重、睡眠观察者过滤`
- 本报告 + `progress.md` 一条（docs 提交）
