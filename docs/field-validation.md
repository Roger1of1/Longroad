# 实机验证记录

规格第 18 节的清单。每项做完后把结果写在这里 —— 这些数字会回头改动规格里的
参数（重试间隔、CUSUM 的 AR(1) 系数、后台交付频率），所以必须留痕。

> **2026-09-25 改名 Longroad（阶段 6 计划裁定 R-P6-33）**：下文的 app 名、bundle id、App Group、URL scheme 与 Mac 端工具
> 已按新名写（`com.longroad.app`、`group.com.longroad.app`、`longroad://whoop/callback`、`lr-inspect`）；已填的记录是改名前在
> 旧 app 上做的，结论不受影响。新 bundle id 是另一个 app：手机上改名前装的那个的数据不会自动过来，要么从头连 WHOOP 回填，要么在旧 app
> 里「加密导出备份」、在新 app 里导入（导入不看文件后缀）。WHOOP Developer Dashboard 要先登记新的 Redirect URI。

## 0. 核实 WHOOP 周期模型：周期 = 入睡 → 下次入睡，recovery 属周期首

**最该先验的一项。这项的结果直接决定 `CycleSelection.latest`、`DayBoundary.mainSleep`、
`DayBoundary.daytimeWindow` 三处逻辑的方向对不对；0d 核「没戴 WHOOP 的夜让前一周期延长」这条假设（白天窗 18 h 上限与占位行的前提）。**

前提（2026-09-17 按 developer.whoop.com 三处原文核对，见阶段 2 计划 R-1-1 与规格 4.3）：
按 WHOOP 官方文档，周期 = 主睡眠入睡 → 下一次主睡眠入睡，recovery 由周期**首**那一觉算出、
属于该周期。因此清晨结算的对象是**进行中**周期（`end` 为 null）：它的 recovery 是今早这份、
主睡眠是昨夜那觉。当前实现取 `limit=2`，按 `start` 最大挑一条（不看开闭）；主睡眠优先按
`recovery.sleep_id` 配对，否则取入睡时刻与 `cycle.start` 相差 ≤ 30 分钟的非小睡；白天窗口 =
[主睡眠 `end`, min(`cycle.end`, 主睡眠 `end` + 18 h))（18 h 上限 2026-09-24 起，见 0d）。

命令（起床后 10 分钟内、且在触发结算之前跑；`raw` 复用 `WHOOP_TOKEN_JSON` 里的令牌，必要时自动刷新）：

    python3 tools/whoop_probe.py raw "/v2/cycle?limit=2"
    python3 tools/whoop_probe.py raw "/v2/cycle/<进行中周期 id>/recovery"
    python3 tools/whoop_probe.py raw "/v2/cycle/<已闭合周期 id>/recovery"
    python3 tools/whoop_probe.py raw "/v2/activity/sleep?limit=3"

- 日期与本地时刻：
- `/v2/cycle?limit=2` 返回条数：___；排列顺序：□ 按 start 降序（新的在前）　□ 按 start 升序　□ 其它 ___
- 进行中周期（`end` 为 null）：`id` ___　`start` ___
- 已闭合周期：`id` ___　`start` ___　`end` ___
- 昨夜主睡眠（`nap == false`，最近一条）：`id` ___　`start` ___　`end` ___
- 进行中周期的 `start` 是否等于昨夜主睡眠的 `start`（允许 ≤ 30 分钟偏差，实际差值 ___ 分钟）：□ 是　□ 否
- 已闭合周期的 `end` 是否等于昨夜主睡眠的 `start`：□ 是　□ 否
- 进行中周期的 `/recovery`：□ 200 且 `score_state == SCORED`　□ 200 但 `PENDING_SCORE`　□ 404
- 进行中周期 recovery 的 `sleep_id` 是否等于昨夜主睡眠的 `id`：□ 是　□ 否（实际指向 ___）
- 进行中周期本身（`/v2/cycle` 条目）的 `score_state` 与 `score.strain` 形态（R-1-13：`FeatureRow` 的
  `strain` 已加 `!cycle.isOpen` 守卫，开放周期恒 nil；这里要核实守卫是否多余或不够）：
  □ `score_state == PENDING_SCORE`，无 `score` 对象（文档写法，守卫是多余的安全网）
  □ `score_state == SCORED` 且 `score.strain` 存在——是否随时间递增（半天累积值）：□ 是，实测数值 ___→___→___　□ 否，一次性给出且不再变
  □ 其它 ___
- 已闭合周期 recovery 的 `sleep_id` 指向哪一夜：□ 前夜（该周期首那一觉）　□ 昨夜（该周期末那一觉）　□ 404
- **开放周期的 `updated_at` 是否随 strain 累积变化**（承接清单第二节并入；阶段 3 Task 1）：同一个进行中周期
  在一天里隔几小时各拉一次 `/v2/cycle?limit=2`，记录它的 `updated_at`：___ → ___ → ___。
  □ 不变（只在闭合时变一次）　□ 变（每次拉都不同）。
  若变：编排器每次触发都会走 `targetChanged → forceReplay`，一天 4 次全量重放——Task 11 让开放周期的
  「目标自己变了」只看 `timezoneOffset`，不看 `updated_at`；若不变，现有逻辑保留
- 连续观察 ≥3 个清晨，以上关系是否稳定：□ 稳定　□ 不稳定
- 结论（二选一）：
  - □ **文档模型成立**（进行中周期的 `start` = 昨夜主睡眠 `start`；进行中周期的 recovery 已 SCORED；已闭合周期的 recovery 指向前夜）：现有实现正确，无需改动
  - □ **相反**（周期 = 醒来 → 下次醒来，recovery 属周期末）：只改三处 —— ① `ModelEngine` 的 `FeatureRow` 顶部注释与周期图；② `FeatureRow.precedingDaytimeStrain` 的偏移（`rows[t−1].strain` → `rows[t].strain`）；③ Task 0 的三个函数：`CycleSelection.latest` 改回只取已闭合周期、`DayBoundary.mainSleep` 改为取 `cycle.start` 之后第一条非小睡、`DayBoundary.daytimeWindow` 改为 [`cycle.start`, 主睡眠 `start`)

### 0b. 用 app 的调试页每天早上核对（DEBUG 构建，阶段 3 Task 15）

`whoop_probe.py` 看的是 API 原样返回；调试页看的是 **app 入库之后** `CycleSelection` / `DayBoundary` 实际用到的那几条记录，
两边对上才算第 0 项做完。装 Debug 构建到真机（`DEVELOPMENT_TEAM=… ./tools/generate-project.sh` 后 Xcode 选真机运行）。

1. 首启引导里连上 WHOOP（设置页「WHOOP」一节：粘贴 Client ID / Secret →「保存并连接 WHOOP」→ 登录授权；Developer Dashboard 的
   Redirect URI 登记 `longroad://whoop/callback`），并允许读取健康数据。
2. 起床后 10 分钟内、打开 app **之前**先跑上面的 `whoop_probe.py raw` 几条（打开 app 会触发结算）。
3. 打开 app → 左上角齿轮 → 设置页最下面「调试（仅开发构建）」。先点「手动结算一次并刷新场景」，记下它回的那句
   （`settled` / `pending` / `provisional` / `noData` / `needsReauthorization`）。
4. 看「周期模型核对（第 0 项）」一节，逐条抄进上面的表：
   - 「最新周期」的 start / end：end 为 null 即进行中周期；「最新周期是否进行中」绿勾 = 文档模型。
   - 「最新周期 start − 主睡眠 start」：分钟差，≤ 30 分钟绿勾（`DayBoundary.onsetTolerance`）。红叉且差值约为一整夜的时长 → 相反模型的迹象。
   - 「上一周期 end − 主睡眠 start」：同上。
   - 「最新周期 recovery 的 sleep_id == 昨夜主睡眠」：绿勾 = recovery 属周期首。
   - 「上一周期 recovery 指向」：前夜（文档模型）/ 昨夜（相反模型）。
   - 「最新周期的 score_state / strain / updated_at」：隔几小时各开一次调试页（每次先点手动结算），记下 `updated_at` 是否在变
     （本项「开放周期的 `updated_at` 是否随 strain 累积变化」）。
5. 再看「最新结算」（周期号、主睡眠、状态档、是否临时结算）与「最新场景快照」（坡度、位置 u / 投影 û、天气、体型、精神头、姿态、线稿态）：
   结算的周期号与主睡眠应与第 4 步的「最新周期」「昨夜主睡眠」一致；坡度应与状态档对应（go 平地、steady 缓坡、care 上坡、recover 陡坡），
   临时结算或状态档缺失时是缓坡 + 坡面虚线。
6. 「最近 20 条事件」里橙色的是 `degraded`：`whoop.needsReauthorization`、`heartSampleCount.unavailable`、`sceneReload.budgetExceeded`
   等的原因原样在摘要里，连续三个清晨都没有意外的 `degraded` 才算稳定。「今天的 reload 计数」核对第 13 项的预算。
7. 连续 ≥3 个清晨重复 2–6，结论填上面的二选一。

### 0c. 在 Mac 上对全部入库历史逐周期核对（`lr-inspect`）

调试页只看最新两个周期；`lr-inspect` 把手机上的库拷到 Mac，在**全部**入库周期上逐条核三件事——`cycle.start` 与最近一次非小睡入睡相差
是否 ≤ 30 分钟、recovery 的 `sleep_id` 指向周期首还是周期末那一觉、strain 是否属于 [主睡眠结束, 下一周期开始) 的白天——给出
「方向对 / 方向反 / 混合 / 无法判定」与反例清单（报告第 2 节）。用法见 tools/README.md「真实数据核对」：

    tools/pull-device-store.sh
    swift run -c release lr-inspect <脚本打印的目录> > report.md

它只核入库之后的关系，`/v2/cycle` 的排列顺序与开放周期 `updated_at` 是否在变仍按 0 / 0b 看。连续 ≥ 3 个清晨都是「方向对」且反例清单为空，
与 0b 的结论一致，才在上面的二选一里勾「文档模型成立」。

拷库脚本同时拷 App Group 的用户设置（`Library/Preferences/group.com.longroad.app.plist`：假日区域、换设备日期、VO2 max 校准），
`lr-inspect` 按它建行（阶段 4 收口）。报告头的「用户设置 / 假日区域 / WHOOP 换设备日期」三行要与手机设置页一致；设置页没选区域时手机跟随
iPhone 的「地区」，Mac 读不到，报告默认取这台 Mac 的地区——两者不同就加 `--region <XX>` 重出报告。头里出现「⚠ 用户设置：没有」说明 plist 没拷到
（刚改过设置的话先把 app 从后台划掉再拷）。

### 0d. 没戴 WHOOP 的夜是否让前一周期延长（2026-09-24 追加）

**假设**（回放实验室与 2026-09-24 的白天窗修正都建立在它上面，至今未验证）：WHOOP 没记录到主睡眠的那一夜**不**开新周期，
前一周期一直延到下一次记录到的入睡，跨两三个白天；它的 strain 也跨这几个白天累积。据此：
- `FeatureRowBuilder` 在相邻周期开始相差 > 36 h 时插占位行（`missing-yyyy-MM-dd`，字段全空）；
- `DayBoundary.daytimeWindow` 把白天窗截到起床后 18 h（`maximumDaytimeLength`），一行的 Apple 步数、站立只代表起床那一天，
  被截掉的白天不归任何行（占位行不承接）。修正前窗到 `cycle.end`，那一行的步数会翻倍（`docs/replay-results.md` 4.4）。

做法：挑一个晚上**不戴** WHOOP 睡觉（其余照常，Apple Watch 白天照戴），第二天晚上照常戴。第三天起床后：

    python3 tools/whoop_probe.py raw "/v2/cycle?limit=5"
    python3 tools/whoop_probe.py raw "/v2/activity/sleep?limit=5"

- 没戴的那一夜（日期 ___）：`/v2/activity/sleep` 里 □ 没有这一夜的非小睡记录　□ 有（WHOOP 事后自动识别了，`start` ___、`end` ___）
- 那一夜前后的周期：□ 前一周期的 `end` = 再下一夜的入睡（跨约 48 h，实际 ___ h）——**假设成立**
  □ 另有一个覆盖没戴那一夜的周期（`id` ___、`start` ___、`end` ___）——假设不成立　□ 其它 ___
- 延长周期的 `score.strain`：___（与前后几天的单日 strain 比：□ 明显更高，跨天累积　□ 与单日相当）
- app 入库之后（`lr-inspect` 第 1 节缺失图、第 3 节逐日表）：延长周期那一格 □ `CSRA·`/`CSRAJ`，没戴的那一夜 □ `·····`（整夜没有周期），
  第 3 节该处 □ 一行「占位」；
  它的 Apple 日聚合窗长 ___ h（应 ≤ 18 h；> 18 h 说明是修正前落的旧口径记录，第 1 节会标「旧口径多日窗」，
  回填服务的白天窗口径修订会按现行窗重拉）。
- 结论：
  - □ **假设成立**：现有实现（占位行 + 18 h 白天窗）无需改动。
  - □ **不成立**（WHOOP 为没戴的夜另开周期）：占位行不会出现，18 h 上限对正常周期基本不起作用（清醒 > 18 h 才截），保留无害；
    回放实验室 `RecordAssembler`「没戴的夜不开周期」的模型要改成实测的样子，重跑 `EngineReplayCLI` 复核第 12 节（现行引擎）的数字。
  - □ **WHOOP 事后自动识别了那一夜的睡眠**：记下它把周期怎样重新切分（是否改写前一周期的 `end`、`updated_at` 是否变），
    这决定追赶补拉能不能把占位行换成真实周期（`CatchUpPlanner` 的回看深度）。

## 1. WHOOP 令牌端点是否接受纯 PKCE

命令：

    export WHOOP_CLIENT_ID=...
    export WHOOP_REDIRECT_URI="longroad://whoop/callback"
    python3 tools/whoop_probe.py pkce-test

- 日期：
- (a) 无 secret 的授权码交换：状态码 ___，响应体 ___
- (b) 无 secret 的 refresh：状态码 ___，响应体 ___
- (c) 同一 refresh_token 连用两次：第二次状态码 ___
- 结论：□ 可以去掉 secret　□ 必须保留 secret

## 2. Developer Dashboard 的公共客户端申请

- 提交日期：
- 回复日期：
- 结果：

## 3. 起床到 SCORED 的延迟分布

命令：

    python3 tools/whoop_probe.py poll 5    # 连续 ≥10 天
    python3 tools/whoop_probe.py summarize

- 观察天数：
- 中位延迟：___ 分钟
- p90 延迟：___ 分钟
- 是否观察到 PENDING_SCORE 阶段：□ 是　□ 否（直接从 404 跳到 SCORED）
- 手动编辑睡眠的那 2 到 3 天，`updated_at` 变化延迟：___
- 据此修订 `RetrySchedule` 的三档间隔：

## 3b. 编辑睡眠时 `score_state` 是否回退到 PENDING_SCORE

规格第 18 节。修正分支现在已经**先行**加了 `scoreState.hasScore` 检查：重算后若
`score_state` 回退到 `PENDING_SCORE`，编排器不作废派生状态、也不写正式结算，而是
落到「尚未打分」分支等重试。这项实机验证仍要做 —— 它决定这个分支平时是不是死路，
也决定重试间隔是否够用。第 3 项手动编辑睡眠的那两三天里，记录 `score_state` 的完整变化序列。

- 编辑发生时刻：
- 编辑后第一次轮询读到的 `score_state`：
- 完整变化序列（时刻 → state → updated_at）：
- 是否观察到回退到 `PENDING_SCORE`：□ 是　□ 否
- 若是，回退到重新 SCORED 花了多久：___（用来核对 `RetrySchedule` 的间隔够不够）
- 若否，修正分支的 `hasScore` 检查是纯保险，保留即可

## 4. 夜间静息心率残差的 AR(1) 系数

- 样本夜数：
- 估计的 φ：
- 用于阶段 2 的 CUSUM 阈值模拟校准。

## 5. Apple HRV 类型的采样时段与含义

真机读 `heartRateVariabilityRMSSD` 与 `heartRateVariabilitySDNN` 各 7 天。

- RMSSD 样本数/天：
- 样本时间分布（日间/夜间）：
- 与心率 app 显示值的对照：
- 结论：RMSSD 是否等于 Recovery HRV：

## 5b. Apple Watch 与 iPhone 的 `HKSource.bundleIdentifier` 实际形态

**实地核对 1（2026-09-24）已判：需要修改，已改（分支 `field-fixes-1`）。** 第一次真机数据（91 个 WHOOP 周期、88 条 Apple 日聚合）里
步数 88 / 88 天有值、步速 0 / 88——手机一直带着、也在走路，步速却一条没进来：iPhone 自己记录的步速来源**不是** `com.apple.Health`，
与手表一样是 `com.apple.health.<设备 UUID>`（本项原先的预判），被判成手表、被只收 iPhone 的白名单挡掉，谓词恒假、没有任何错误。
年龄引擎的步速项因此对所有用户恒缺。`com.apple.Health` 是健康 app 本身（用户手动添加的数据）。

改法（`SourceAllowlist` 的类型注释「分类」）：
- bundle id 只判「是不是 Apple 设备自己记录的」：`com.apple.health.` 前缀。健康 app 的手动数据（`com.apple.Health`）、第三方 app
  （即使它在 iPhone 上用 `HKDevice.local()` 写入、样本的设备看起来就是这台 iPhone）、WHOOP 一律不进任何量。
- 设备从该来源最近的一条样本上读（`HealthKitQuerying.sources(forQuantity:)` 探一条、按 bundle id 缓存）：`HKSourceRevision.productType`
  前缀 `Watch` / `iPhone` 优先，其次 `HKDevice.model`（`Watch` / `iPhone`）；都认不出（iPad、耳机、探不到样本）→ `otherAppleDevice`，
  不进任何量，并记一条 notice（不再无声消失）。
- 各量按规格 4.2：步数 = 手表 + iPhone；站立、VO2 max、日间 RHR、白天心率桶、锻炼 = 手表；步速 = iPhone。
- 已装机的库：回填的「来源分类重读」把库里全部日聚合按原窗口整条重读一次（`BackfillPlanner.appleSourceRevision`，只读本机 HealthKit、
  不发 WHOOP 请求，锁屏打断后从断点接着读），有变化就全量重放。

下次实机要确认（DEBUG 构建启动时 `healthkit` 类别的 debug 日志「来源：…」逐量逐来源一行；用户分享的诊断报告「HealthKit sources」一节
同样有、另带近 7 天有样本的天数。都不含健康数值与设备 UUID，第三方 app 只写成 `(third-party app)`）：

- 手表来源的 `productType` 形态（预期 `Watch<n>,<m>`）与 `model`（预期 `Watch`）：___
- iPhone 来源的 `productType`（预期 `iPhone<n>,<m>`）与 `model`（预期 `iPhone`）：___
- `walkingSpeed` 的来源是否判为 iPhone、近 7 天有样本的天数：___
- 有没有被判为 `otherAppleDevice` 的来源（日志另有一条 notice）：□ 没有　□ 有，是 ___（耳机测的心率？）
- `restingHeartRate`、`vo2Max` 这类派生量的样本是否带 `productType`（不带又没有 `device` 会判不出设备而被挡掉）：□ 带　□ 不带
- WHOOP 写入的来源标识形态（规格假设 `com.whoop.iphone`）：___
- 升级后第一次回填触发的来源分类重读：日志「来源分类重读：… 条日聚合待重拉，读到 … 条、有变化 … 条」；之后 `lr-inspect` 第 1 节步速有值的天数 ___ / ___

## 5c. Apple 日间静息心率的样本时刻与「手表有没有记心率」

实地核对 1 里日间 RHR 只有 10 / 88 天有值。**核对下来不是取值规则的问题**：这 10 天正是白天窗里手表心率桶数 > 0 的 10 天（10 / 10），
其余 78 天心率桶数都是 0（字段非空、值为 0——`lr-inspect` 旧的「心率桶数 88」数的是字段非空，已改成分开写「> 0 的天数」「≥ 120 桶的天数」
「日间 RHR 天数」）；同期站立时长 79 / 88 天有值。也就是说那 78 天手表没有记下白天心率（没戴、只戴了很短时间，或省电模式 / 关了心率测量——
省电模式下手表不做后台心率，站立照记），Apple 当天也就算不出 RHR。跨源 RHR 一致性检查（两源各需 28 日窗内 ≥ 14 个值）因此一直判不出；
这要等手表真的每天记心率，改不了取值规则。

取值规则的假设（`AppleDailyRestingHeartRateTests.appleShapedTimestamps` 按它造的假样本）：Apple 每天一条 RHR，`startDate` 在当地日 D 里
（戴着睡觉约 00:00，只白天戴则是戴上那一刻），`endDate` 是 D 里最后一条心率；当天的早期估计被删掉、换成更好的。查询取当地日
[D 00:00, D+1 00:00) 的重叠样本，终值只认 `startDate` 落在 D 的、次日 04:00 之后取。实机要确认：

- 连戴三天的手表，三条 RHR 的 `startDate` / `endDate` / 写入时刻（`creationDate`）的当地钟点：___（`startDate` 若落在 D−1，取值会错一天）
- 同一天有没有两条（早期估计没删）：□ 没有　□ 有（有的话终值取 `startDate` 最晚的一条，可能取到早期估计）
- 来源诊断里 `heartRate` 与 `restingHeartRate` 的手表来源近 7 天有样本的天数：___ / ___（与戴表天数对照；差得多时看手表是否开着省电模式或关了心率）
- 手表省电模式下白天的心率桶数：___（若为 0，佩戴时长代理 `heartSampleCount` 会把「戴了但省电」读成「没戴」，数据质量记「部分」）

## 5d. 阶段 7 新读项：来源、授权页、锻炼元数据与零步心率桶（阶段 7 Task 4，裁定 R-P7-G1…G9）

T4 加了四个读项（轮椅使用、推动次数、步行平均心率、一分钟心率恢复）、锻炼元数据（活动类别、平均 METs、气温、活动能量）与白天零步心率
日聚合，**只落库、引擎不读**（T7、T13、T18 才用）。生殖健康三类（避孕、妊娠、哺乳）当时按 owner 推迟，本项不核（2026-09-26 撤回推迟，裁定 R-P7-I4，核对见第 20 节）。
单测只有假查询层，下面几条只有真机能答（不记健康数值，只记有无、天数与比例）：

- 升级后第一次打开：系统授权页只为新读项弹出（轮椅使用、推动次数、步行心率、心率恢复），英文与简体中文的用途说明都带上这几项：□ 是　□ 否
- 授权页弹出之前（升级后先被后台交付唤醒）的那次结算照常是完整质量：没有新增 `heartSampleCount.unavailable` 降级（R-P7-G3，新读项出错不拖累原有读取）：□ 是　□ 否
- 诊断报告「HealthKit sources」一节：`walkingHeartRateAverage`、`heartRateRecoveryOneMinute` 的来源判为 `appleWatch`、近 7 天有样本的天数 ___ / ___；
  用了轮椅模式时 `pushCount` 同样判为手表：□ 是　□ 没用轮椅模式（不核）
- 步行平均心率：Apple 每天写几条、样本的起止时刻落在当地日的哪一段 ___（按白天窗 [起床, 入睡) 求均值；若 Apple 把它写在次日凌晨，会落到下一个周期的窗里）
- 心率恢复：哪些锻炼之后才有（户外走跑？全部？）、一周几条 ___
- 升级后回填的补充字段重读：日志「补充字段重读：… 条日聚合待重拉，读到 … 条、有变化 … 条」；之后 `lr-inspect` 第 1 节「Apple 日聚合」一行的
  「补充字段（只落库）」：零步心率 ___ 天（零步桶读到 ___ 天）、步行心率 ___、心率恢复 ___、推动 ___（总天数 ___）
- 零步桶（R-P7-G2）：戴表静坐的时段里，健康 app「步数 → 显示所有数据」有没有 0 步的样本：□ 没有（静坐的桶只能按「没有步数样本」认，R-P7-G2 成立）
  □ 有（记下来源 ___）。「零步桶读到」的天数远多于「零步心率有值」时（零步桶常不足 24 个），看是不是手表开了省电模式（省电模式下后台心率稀疏）。
  同一问题也决定活动识别的白天基线（`ActivityRecognizer.baseline` 只认 `steps == 0`）会不会总是退回 WHOOP 睡眠 RHR + 8：若静坐时段没有 0 步样本，
  那边要另立一项修
- 锻炼元数据（DEBUG 构建 `healthkit` 类别的 debug 日志「锻炼元数据：…」，只写有 / 无）：户外步行 / 跑步 / 骑行各一次，METs □ 有　□ 无；
  气温 □ 有　□ 无（室内锻炼预期没有）；活动能量 □ 有　□ 无（R-P7-G9：没申请 `activeEnergyBurned` 读权限，若恒为「无」，T7 不依赖它，只记下）
- 轮椅使用：健康 app「健康详细信息 → 轮椅」设为「是」再打开 app，推动次数的来源出现（戴表推轮椅之后）：□ 是　□ 否　□ 不适用

## 6. HealthKit 后台交付

带 background-delivery entitlement 的测试 app 跑 ≥7 天。

- WHOOP 写入 Health 睡眠的时刻（相对起床）：
- 观察者被唤醒的时刻：
- 锁定状态下能否读到：□ 能　□ 不能
- `sleepAnalysis` 的 `.immediate` 是否生效：□ 是　□ 否（实际频率 ___）

## 7. WHOOP 数据导出的 CSV 列头

- `journal_entries.csv` 实际列头：
- 与规格假设（Cycle start time / Cycle end time / Cycle timezone / Question text / Answered yes / Notes）是否一致：
- 设置页「导入 WHOOP journal」按社区列头解析（`AppCore.JournalEntriesCSV`，阶段 3 Task 15）：列头对不上会直接报缺哪几列；
  导入后记下「跳过五问以外 N 行、坏行 M 行」。核实后需要改的只有 `JournalEntriesCSV.Column`、时间格式与
  `JournalQuestion.classify` 的关键词，并把 `JournalEntriesCSVTests` 的 fixture 换成真实样本（去掉个人内容）。
- 五问的实际问题原文（饮酒 / 晚间咖啡因 / 旅行 / 生病 / 疫苗）：

## 8. 皮温的夜间个体内标准差

- 观察夜数：
- 个体内 SD：___ °C
- 对卧室温度的敏感度（若可观察）：

## 9. `transferCurrentComplicationUserInfo` 的当日预算

v1.1 的 Watch 复杂功能之前要摸清。

- 实测当日可用次数：
- 用尽后的降级行为：
- 对"每天早上一次推送"的够用性结论：

## 10. Keychain 原语的真机行为

单测环境没有 Keychain 权限，状态映射虽已抽成纯函数锁住，但真机路径从未跑过。

- 首次写入（`SecItemAdd`）：状态码 ___
- 覆盖写入（`SecItemUpdate` 路径）：状态码 ___
- 设备锁定状态下读取（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）：能否读到 ___
- 重装 app 后是否仍能读到：□ 能　□ 不能
- 后台刷新任务里读取是否遇到 `errSecInteractionNotAllowed`：□ 是　□ 否

## 11. 白天心率 5 分钟桶计数的实机行为

阶段 2 计划 R-16-1：佩戴时长代理 = 白天窗口内有 Apple Watch 心率样本的 5 分钟桶数
（`HealthKitQuerying.bucketStatistics(.heartRate)` 结果的条数，`HKStatisticsCollectionQuery(.discreteAverage)`
只回 `averageQuantity() != nil` 的桶——`HKStatisticsOptions` 没有「计数」选项，已对照 iOS 26.2 SDK
头文件；第二波 D 组起不再有单独的 `occupiedBucketCount`），阈值 ≥120 桶 = 10 小时。单测只有假查询层，下面几条只有真机能答。
用一个佩戴 ≥14 小时的白天（白天窗口 = 昨夜起床到今晚入睡）跑一次。

- 整天佩戴时白天窗口内的桶数：___（预期接近窗口长度 ÷ 5 分钟，例如 16 小时 ≈ 192；
  若明显低于 150，说明手表后台心率有长时间空档，阈值 120 要重新校准）
- 摘下手表 2 小时后同一窗口的桶数是否恰好少约 24 个：□ 是　□ 否（实际差 ___）
- 只带来源谓词 `predicateForObjects(from: [Apple Watch 的 HKSource])` 时，WHOOP 写入的
  锻炼 / 睡眠时段心率是否被排除：□ 是　□ 否（对照 `HKSourceQuery` 的来源列表）
- `HKSource` 缓存（第二波 D 组，`HealthKitQuerying.liveSources`）：同一进程内连续结算两次，第二次的数据查询前
  不再有 `HKSourceQuery`、五个字段与第一次逐位相同：□ 是　□ 否；不重启 app 改手表名（Watch app → 通用 → 关于本机 → 名称）
  后再结算一次，心率桶数没有掉成 0（缓存里旧名字的 `HKSource` 仍被谓词认出）：□ 是　□ 否
- 区间内没有任何匹配样本时（例如把来源谓词换成 iPhone），`initialResultsHandler` 给的是
  `HKError.errorNoData`（code 11）还是空 collection：□ errorNoData　□ 空 collection
  （`bucketStatistics` 两种都按 0 个桶处理，但要确认没有第三种）
- 步速 `HKStatisticsQuery(.discreteAverage)` 在无样本区间是否同样回调 `errorNoData`：□ 是　□ 否
- 步数 / 站立的窗口总和 `HKStatisticsQuery(.cumulativeSum)`（`HealthKitQuerying.sum`，第二波 D 组起取代按日分桶再合计）
  在无样本区间（例如没戴表那天的站立时长）回调的是：□ `errorNoData`　□ `sumQuantity() == nil`
  （两种都归 nil、只让该字段缺失；改之前 `errorNoData` 会让整条 `AppleDailyRecord` 抛错、五个量一起丢。单测只钉住了回调分流的纯函数）
- VO2 max 当日最新样本 `HKSampleQuery(limit: 1)`（`HealthKitQuerying.latestSample`）在当天没有估计时回调的是：
  □ `errorNoData`　□ 空数组（两种都归 nil，同上一条）
- 锻炼 `HKSampleQuery`（`HealthKitQuerying.workouts`）在区间内没有锻炼时是否回调 `errorNoData`：□ 是　□ 否
  （目前仍按错误照抛：`SceneService` 用 `try?` 当作「没有锻炼」，`TriggerHub` 记一条错误日志后忽略，结果上无害；
  若为「是」，在查询层像 `latestSample` 一样归空，免得错误日志里全是假警报）
- 一条步数 / 站立样本跨越白天窗口的起点（起床）或终点（入睡）时，`HKStatisticsQuery(.cumulativeSum)` 是按窗口边界分摊还是整条计入：
  □ 分摊　□ 整条（改之前按当地日历日分桶，日桶把这条样本整个包住；新旧结果不同只会出在这一情形，首次遇到会触发一次重放，之后稳定）
- `appleStandTime` 的单位在 `HKStatisticsQuery(.cumulativeSum)` 里是否为分钟
  （`HKUnit.minute()`），一天 12 个站立小时是否读出约 60–120 分钟（Apple 每小时只记 ≥1 分钟的站立）：
  实际值 ___（决定 R-16-2 的 ÷60 是否要改成「按小时计数」）

## 12. 手表心率与步数到手机的实际延迟

规格 10.4 / 第 18 节；阶段 3 Task 1 建完工程后**第一周**做。场景引擎的活动识别与小人位置在手机后台靠
HealthKit 里的 Apple Watch 心率 / 步数样本，目标延迟 5–10 分钟、最坏约 1 小时。用本工程的 app（带 HealthKit
后台交付 entitlement）跑，app 在后台。连续 3 天、每天 6 个时段（起床后、上午、午后、傍晚、晚饭后、睡前），
每个时段记一次：手表上最近一条心率样本的 `startDate` vs. iPhone `HKAnchoredObjectQuery` 第一次读到它的时刻。

- 观察天数：___　时段数：___
- 心率样本到达 iPhone 的延迟：中位数 ___ 分钟　p90 ___ 分钟　最大 ___ 分钟
- 步数样本到达 iPhone 的延迟：中位数 ___ 分钟　p90 ___ 分钟
- `heartRate` 后台交付（`.hourly`）的实际唤醒间隔：___（是否恰好每小时一次：□ 是　□ 更稀　□ 更密）
- 手机与手表都锁屏 / 手表在充电时延迟是否明显变长：□ 是（___）　□ 否
- 结论：□ 「目标 5–10 分钟」成立　□ 不成立，实际 ___ 分钟——改 `AppCoreConstants` 的活动识别窗口与
  「未知」阈值（规格 10.4 最近 15 分钟无心率样本 → 未知），并决定手表端（阶段 4）是否要提前

## 13. 桌面组件刷新到位的实际延迟与 reload 限流

规格 10.6：显式 `reloadTimelines` ≤ 30 次/日（结算 1–3、姿态 / 位置 ≤ 24 且 ≥ 10 分钟一次、会话与运动结束），
WidgetKit 文档给的预算是 40–70 次/日。用占位组件加一个带时间戳的条目实测。

- `reloadTimelines` 调用时刻 → 组件真正重绘的延迟：中位数 ___ 秒　p90 ___ 秒（各家族分别记：
  systemSmall ___　systemMedium ___　accessoryRectangular ___）
- app 在前台 / 后台调用有无差别：前台 ___　后台 ___
- 一天里以 ≥ 10 分钟间隔调 30 次 reload，是否有被吞掉的（重绘未发生）：□ 无　□ 有，从第 ___ 次起
- 一天里故意调 60 次，限流从第 ___ 次开始出现；限流后多久恢复：___
- `Button(intent:)` 触发的 reload 是否计入预算（连点 20 次后正常 reload 是否仍到位）：□ 不计　□ 计
- 结论：`AppCoreConstants.Reload` 的日预算 ___ 次、最小间隔 ___ 分钟（默认 30 / 10）

## 14. 自定义样式的 `ProgressView(timerInterval:)` 在组件里是否连续动

规格 10.5：读书专注的倒计时（岩台旁书页翻过的比例）与走动段的小人位移都靠系统计时进度驱动，
用 `ProgressView(timerInterval:countsDown:)` + 自定义 `ProgressViewStyle`，**不显示数字**。组件里能秒级连续动的
只有它——若自定义样式不动，10.5 的两处退回系统样式。三个家族各测一次，每次观察 ≥ 2 分钟。

- systemSmall：□ 连续动　□ 只在 timeline 条目切换时跳变　□ 不动
- accessoryRectangular（锁屏）：□ 连续动　□ 跳变　□ 不动
- StandBy（横放充电）：□ 连续动　□ 跳变　□ 不动
- 自定义样式里读 `configuration.fractionCompleted` 是否随时间变化：□ 是　□ 恒为初值
- 系统默认样式（对照）在同一位置是否连续动：□ 是　□ 否
- 结论：□ 保留自定义样式　□ 退回系统样式（家族：___）——只改 `FocusConstants` 与 Task 14 的样式选择，
  不动状态机
- 模拟器预检（2026-09-23，阶段 3 Task 13）：iOS 26.2 模拟器上，`ProgressView(timerInterval:)` 交给自定义
  `ProgressViewStyle` 时 `configuration.fractionCompleted` 恒为 nil、`makeBody` 两秒内不重算——**app 里也一样**，
  不止组件。所以自定义样式画不出随时间走的东西；占位渲染器的计时细线已用系统线性样式（`PlaceholderTimerTrack`），
  app 满屏里小人的走动段连续位移改由 `TimelineView` 驱动（`SceneFocusTimer.Travel.position(at:)`）。
  真机只需再确认两件事：系统线性样式在 systemSmall / accessoryRectangular / StandBy 是否连续动；真机上自定义样式的
  `fractionCompleted` 是否同样恒为 nil。

## 15. Live Activity 的更新预算、`staleDate`、收尾保留与组件按钮启动

规格 10.5：会话开始时内容状态一次带上读段与走动段的时间区间，`staleDate` = 读段结束时刻，视图在
`isStale` 时自行改画走动姿态，**不需要 app 醒来 `update`**；收尾状态（自评）保留 15 分钟；开始 intent
是 `LiveActivityIntent`，从组件的 `Button(intent:)` 触发、在主 app 进程执行。

- 本地 `Activity.update` 的实际频率限制：连续每 ___ 秒 update 一次，从第 ___ 次起被合并或丢弃
- `staleDate` 到点后 `isStale` 重绘的时延：锁屏 ___ 秒　灵动岛 ___ 秒（各测 3 次取中位）
- 收尾状态 `activity.end(…, dismissalPolicy: .after(15 分钟))`：实际保留 ___ 分钟；锁屏与灵动岛是否一致：□ 是　□ 否
- `LiveActivityIntent` 从组件按钮启动：□ 允许，Live Activity 出现延迟 ___ 秒　□ 被拒（错误 ___）
  □ 只有 app 在前台时允许
- 用户在设置里关掉本 app 的 Live Activity 后，`Activity.request` 的错误码：___（Task 12 按它退回通知路径）
- 结论：`FocusConstants` 的 update 最小间隔 ___ 秒、收尾保留 ___ 分钟；`LiveActivityIntent` 不可用时的退路：
  □ 组件按钮只写 `FocusSession` 行并 reload，Live Activity 改在 app 前台时请求　□ 其它 ___
- 阶段 3 Task 14 落地后要一并核对的四件事（括号里是实现的假设，以及不成立时改哪里）：
  - 组件「开始专注」按下后，`ToggleFocusIntent.perform` 是否在**主 app 进程**执行（app 被杀时是否在后台拉起）：□ 是　□ 否，在 widget 进程
    （假设是：它是 `LiveActivityIntent`。不是则 widget 里的 `perform()` 是空的、按钮无效——退路同上一行）
  - app 进程执行完这个 intent 后，系统是否**自动**重排组件时间线：□ 是　□ 否（实现不依赖它：`SceneService.reloadForWidgetButton`
    显式 reload 一次、不计 `ReloadBudget`；若第 13 项查出按钮路径里的显式 reload 也计入系统预算、而系统又会自动重排，就删掉这次显式 reload）
  - 点小人：`ShowAgeLineIntent` 在 widget 进程写 App Group 标志后，年龄行出现的延迟 ___ 秒；3 秒后是否按时收回：□ 是　□ 否（晚 ___ 秒）
    (The painted Home Screen widget: in no build since 28 December 2026, D-UI-34. A touch on the person who lives there now is item 84's.)
  - Live Activity 收尾（`end` 之后）点自评：`RateFocusIntent` 是否执行、`selfRating` 事件是否落库：□ 是　□ 否；
    再点另一个是否被忽略（首击为准）：□ 是　□ 否

## 14b. iOS 上备份排除是否覆盖 SQLite 重建的 -wal/-shm

阶段 2 假设「对目录设 `isExcludedFromBackup` 后，之后新建的文件继承排除」；阶段 3 Task 1 在 iOS 模拟器实测**不继承**（macOS 继承）。现在的保护是开库后对主库与 `-wal`/`-shm` 逐文件排除，但 SQLite checkpoint 后重建的 WAL 在下次开库前没有标志。

- 真机开库、写入、干净关闭、再开库后，`default.store-wal` 的 `isExcludedFromBackup` 读回值：
- 触发一次 iCloud 备份后，用 iMazing 或备份体积变化核对 `-wal` 是否被备份：
- 若被备份：改为每次 `save()` 后重新打标志，或改用 `journal_mode=DELETE`（性能代价待评）：□ 需要　□ 不需要

## 16. 首次启动回填 90 天（规格 11.3，`BackfillService`）

实现的假设：`/v2/recovery` 集合接口按 `start`/`end` 过滤、每页 25 条、降序；三类集合接口的 `nextToken` 跨进程、跨小时仍有效
（游标持久化在 `_backfill` 状态行，限流或 BG 到期后接着拉）；90 天窗内睡眠（含小睡）不超过 8 页。调试页顶部有「首次回填」一行与「接着回填一次」按钮。

- 升级到带回填的版本后第一次打开 app：调试页回填行走到「已完成」的用时 ___ 秒（进行中时 WHOOP 段与日聚合段各记一次读数）
- 摘要事件（事件表 `backfill`）：周期 ___　睡眠 ___（小睡 ___）　recovery ___　锻炼 ___　日聚合 ___（不可用 ___，失败 ___）　请求 ___/20
- `/v2/recovery?start=…&end=…` 返回的条数与周期条数是否一致：□ 一致　□ 少 ___ 条（少的是窗口哪一端：□ 最早　□ 最新）
- 睡眠是否被 8 页上限截断（摘要 `truncatedResources` 含 sleeps）：□ 否　□ 是（小睡多，考虑把睡眠上限调到 ___ 页）
- 回填完成后当天的结算被重写（结算事件 `backfill → rebuilt`），年龄行从「校准中」变成：___；回填之后 `engineReplay` 事件只有一条 `from = 0`：□ 是　□ 否
- 锁屏时后台触发整个静默退出（不结算、也不回填，`TriggerHub.backgroundRefresh` 的锁屏闸）：□ 是　□ 否；日聚合段跑到一半锁屏时停在「锁屏读不到 HealthKit」、解锁后接着完成：□ 是　□ 否
- 回填 WHOOP 段中途离线（飞行模式下解锁几次）：回填行显示「没得到答复」、连续失败计数不涨、游标不丢；恢复网络后从原游标接着拉、不截断：□ 是　□ 否

## 17. WHOOP 锻炼端点 `/v2/activity/workout`（阶段 4 收口，动作 D 的采纳判定）

实现按官方文档（developer.whoop.com/api，Workout v2，2026-09-24 读）的样例形状解码（`WorkoutDTO` → `WhoopWorkoutRecord`），
落为原始观测 `whoopWorkout`（`externalID` = workout id，版本戳 = `updated_at`）。日常结算每次触发拉周期起点 − 48 h 之后的锻炼
（只用当日预算余量），首次回填在周期之后拉 90 天（至多 4 页）；加锻炼之前就完成回填的库在下一次触发单独补拉一次（调试页回填行
显示「锻炼 N（补拉中）」直到拉完）。下面几项文档没写清、或是从周期 / 睡眠的惯例推的，要用真实回包核对（调试页或抓包）：

- 授权里确有 `read:workout`（令牌的 `scope`）：□ 是　□ 否；缺 scope 时端点回 ___（401 / 403 / 其它），编排器当「被拒」只记日志、结算照常：□ 是　□ 否
- `id` 是 UUID 字符串：□ 是　□ 否（形如 ___）；回包里另有 `v1_id`（整数）：□ 有　□ 无
- 顶层字段齐全（`created_at`、`updated_at`、`start`、`end`、`timezone_offset`、`sport_name`、`score_state`）：□ 是　□ 缺 ___；
  `sport_id` 还在：□ 在　□ 已去掉
- 还没打分的锻炼（刚结束几分钟内）：`score_state` = ___；`score` 对象 □ 不出现　□ 出现但各量为 null　□ 其它 ___
- `score` 各量：`strain`、`average_heart_rate`、`max_heart_rate`、`kilojoule`、`percent_recorded`、`zone_durations` 齐全：□ 是　□ 缺 ___；
  无 GPS 的运动（力量、室内骑行）`distance_meter` / `altitude_gain_meter` / `altitude_change_meter`：□ 不出现　□ 为 null　□ 为 0
- `zone_durations` 六个区间都是毫秒整数、之和 ≈ `end − start`：□ 是　□ 否（差 ___ 秒；区间 0 是否含暂停：___）
- 事后在 WHOOP app 里改运动类型或起止：`updated_at` 变了：□ 是　□ 否；改完后第一次拉到的 `score_state`：___
- 分页：`limit=25` 生效、`next_token` 与周期 / 睡眠同名同义：□ 是　□ 否；排列方向 □ 按 `start` 降序　□ 升序　□ 其它；
  `start` 过滤按锻炼的开始时刻（而不是结束或 `updated_at`）：□ 是　□ 否
- 同一次训练 WHOOP 与 Apple Watch 各记一条时（手表上开了体能训练）：两条的起始差 ___ 分钟、重叠比例 ___，`WorkoutDeduplicator`
  （起始差 ≤ 10 分钟且重叠 ≥ 50%）合并成一条：□ 是　□ 否
- 日常请求计数（调试页）：一天正常打开 3–5 次时当日计数 ___（主路径每次 3 次，锻炼只用余量、至多到 12）；锻炼因预算用尽没拉的日子，
  次日清晨的 48 h 回看窗补上了前一天的锻炼：□ 是　□ 否
- `sport_name` 的词表（阶段 4b Task 16，周动作 W 的采纳）：W 只认种类为 walking / running / hiking 的锻炼（`ActionConstants.Adoption.weeklySports`，
  与 HealthKit 的 `HKWorkoutActivityType` 名同名，比较前转小写）。只有 WHOOP 记录、没有同一次 Apple 记录的训练用 WHOOP 的 `sport_name`。
  夹具与文档样例只见过 "running"、"walking"（另有连字符写法 "functional-fitness"）。真实回包里：户外走 = ___　跑步 = ___　徒步 = ___
  （是否形如 "hiking/rucking"、"hiking-rucking"，大小写 ___）；与 walking / running / hiking 逐字相同：□ 是　□ 否（不同则在读库转通用记录处
  统一归一，加一条测试钉住，不改判据）

## 18. 英文字幕宽度与按 app 设语言（阶段 5 copy-en，裁定 R-P5-A1 / R-P5-A3）

英文字幕预算是按宽度换算的：12 个汉字在 SF Pro Bold 11 pt（`caption2` + `.bold()`，默认动态字号）下宽 131.2 pt（macOS CoreText 实测），
英文字幕小号 ≤ 22 字符、中号 ≤ 36，且每个模板（最坏参数）量出来不宽于 12 个汉字（`ActionCopyTests.subtitleWidth`）；最宽的是
「Get to bed by 10:30 AM」130.6 pt、「Good walk. Same today」130.4 pt、「Awaiting WHOOP score」130.0 pt。设备上核对：

- iPhone SE（第 3 代，小号组件最窄的一档）与 iPhone 17 Pro 各放一个小号组件，系统语言英文、默认字号：
  「Get to bed by 10:30 PM」「Good walk. Same today」「Awaiting WHOOP score」各显示一次（改 `ActionConstants.Copy` 临时出这一行）：
  一行显示全、没有省略号：□ 是　□ 否（被截成 ___）；缩放程度（与同宽的中文「今天走 45 分钟，够了」比）：□ 同　□ 更小 ___
- 同上换成中号：□ 显示全　□ 截断 ___
- 辅助功能里把字号调到最大一档（组件的动态字号上限），英文字幕：□ 仍一行（缩小）　□ 截断 ___；与中文一样处理：□ 是　□ 否
- (No build has this widget since 28 December 2026, D-UI-34.) The age line on the small painted widget, in English "Body age −3 yrs", at its longest "Body age +10 yrs" (no range since
  25 December 2026, D-UI-25): □ whole on one line　□ shrunk to ___　□ cut off
- Live Activity 锁屏收尾的那一句（最长「You worked out for 3h 59m」；since 25 December 2026, D-UI-28）：□ 一行显示全　□ 折成两行　□ 截断

按 app 设语言（`AppLanguage` / `WidgetLanguage` 都读各自 bundle 的 `preferredLocalizations`）：

- 系统语言英文、「设置 → Longroad → 语言」改简体中文：app 重启后字幕、通知、方法页是中文：□ 是　□ 否；
  桌面组件自己的字（坡度词、占位「打开 Longroad」、专注按钮、组件库里的名字）也是中文：□ 是　□ 否（否 = 扩展没跟随 app 的语言设置，
  改为快照里记渲染语言、widget 照它出字）
- 系统语言中文、app 改英文：同上反向：□ 一致　□ 不一致 ___
- 改语言后、app 还没重新打开之前，组件字幕仍是旧语言：□ 是（预期）　□ 否；打开 app 一次后换成新语言：□ 是　□ 否
- Siri / 快捷指令：英文 "Start reading focus in Longroad"、中文「用 Longroad 开始读书专注」都能唤起：□ 是　□ 否；
  快捷指令 app 里三条短标题跟随语言：□ 是　□ 否
- HealthKit 授权页的用途说明跟随语言（`InfoPlist.xcstrings`）：□ 是　□ 否

## 19. 一眼坡度与体感（实地核对 1，裁定 R-F1：SWC 带每日 28 日滚动）

R-F1 之后（`ModelEngine` 2.10.0），同一份真机数据上 7 日均值落在带下的可评估日从六成降到一成多、最长带下段从 10 天降到 3 天
（`docs/replay-results.md` 13.3）。再攒四周以后用 `lr-inspect` 第 3 节核对：

- 可评估日的带下 / 带内 / 带上：___ / ___ / ___；最长带下段 ___ 天
- 坡度档 平地 / 缓坡 / 上坡 / 陡坡 / 缺档：___ / ___ / ___ / ___ / ___
- 上坡（Care）的日子与自己的体感对得上吗（熬夜、饮酒、训练后、生病前后）：□ 大多对得上　□ 常常对不上（记几天：___）
- 缺档的比例高（第一次核对时约三分之一）时，看是 TRAVEL、未打分还是 7 日窗有效夜不足

## 20. 生殖健康三类的读取（阶段 7 Task 34，裁定 R-P7-I4）

T34 读健康 app「周期跟踪 → 因素」里记的避孕、妊娠、哺乳（HealthKit `contraceptive` / `pregnancy` / `lactation`），只对女性档案、读到性别后在前台
二次授权，区间只进引擎的周期模型（不落库、不进导出与诊断）。**只在月经新口径（T12 的锚定相位）采纳后才申请与读取**（`ReproductiveStatusWiring.isActive`）：
生产仍是旧口径时下面几条都核不了，T12 采纳的那一版再核。区间的口径（`HealthKitSource.reproductiveIntervals`）是按文档推断的，只有真机能答：

- 女性档案升级后第一次打开：先是（若有）首启那张授权页，读到性别后再弹一张，只列避孕、妊娠、哺乳三项；英文与简体中文的用途说明都带上这三项：□ 是　□ 否。
  男性与没填性别的档案不弹这张：□ 是　□ 否
- 这张授权页只在前台弹：被后台交付唤醒的那次运行里没有弹页、结算照常：□ 是　□ 否
- **进行中的因素怎么存**（决定 `end == nil` 的判定）：在健康 app 里加一个只有开始日的避孕因素，看它在 HealthKit 里的 `endDate`：
  □ 远在将来（`distantFuture` 一类）——「结束不早于此刻即进行中」成立　□ 等于 `startDate`（零长）——「零长即进行中」成立
  □ 别的 ___（记下来，改 `reproductiveIntervals`）。给它填上结束日之后，`endDate` 变成那一天：□ 是　□ 否
- 避孕方式：口服、宫内节育器各记一次，引擎的周期模型（lr-inspect「月经周期」一节「生殖健康区间：读到了（n 段）」）段数对得上：□ 是　□ 否 ___
- 在健康 app 里关掉这三类的读权限：lr-inspect 那一节仍是「读到了（0 段）」（HealthKit 不告诉拒绝，读出来是空的，按自然周期——R-P7-I4 接受的口径）：□ 是　□ 否
- 导出文件（设置 → 数据 → 导出）与诊断报告里搜「contracept」「pregnan」「lactat」「避孕」「妊娠」「哺乳」都搜不到：□ 是　□ 否

## 25–35. 阶段 7 的算法与数据产品（阶段 7 计划第 10 节，T28 写入；只记比例与是 / 否）

阶段 7 的采纳都是在合成人群上按预注册选的，下面这些只有用户自己的数据能答。**至少攒 8 周**（长期层第 27 周起、记分卡 ≥ 20 条）再填；
没写来源的量都在 `lr-inspect` 的对应节。没采纳的东西（ALTITUDE、白天零步心率进门、长期层的 HAC / GLS 与同比、月经新口径）不核，
只在第 30、29、31、27 项里记一笔「生产不用它」的旁证。

### 25. SRI 与漏戴（T6；`lr-inspect` 第 8 节）

- 漏戴夜占比 ___；新口径与旧口径的周 SRI 差：中位 ___、P90 ___；身体年龄 SRI 项的年数变化 ___ 岁
- 漏戴的周与没漏戴的周，SRI 看不出系统差：□ 是　□ 否（轮班、跨时区的周单列：___）

### 26. 急性刻度（T10、T11，ModelEngine 2.15.0；`lr-inspect` 第 9 节）

- 干净夜的逐通道 z-SD：睡眠 RHR ___、呼吸率 ___、皮温 ___、ln rMSSD ___（都在 0.9–1.25：□ 是　□ 否）
- z ≥ 2 的夜占比 ___；呼吸率 z ≥ 2 实际要升多少 rpm（中位）___（接近 +0.6–1.0：□ 是　□ 否 → 校准清单第 52 条）
- 升到 2.15.0 前后的红色夜之比 ___

### 27. 月经周期（T12；`lr-inspect` 第 10 节，有女性用户的数据时）

生产仍是旧口径（两次预注册都没采纳，规格 7.1）。只记旧口径的相位占比与「晚登记后增量 = 全量」：

- 黄体 / 卵泡 / 未知的夜占比 ___ / ___ / ___；晚登记过经期：□ 是（`lr-inspect` 第 3 节全量重放对拍一致：□ 是　□ 否）　□ 否

### 28. 生殖健康三类（T34）

见第 20 项。生产仍是旧口径，读取不生效，T12 采纳的那一版再核。

### 29. 跨源偏移与白天零步心率（T5、T13；`lr-inspect` 第 11 节，双持用户）

- 学到的偏移 ___ bpm（在 [−5, +25]：□ 是　□ 否）、带宽 ___、学习期结束于第 ___ 天、`shifted` 天数占比 ___
- 零步心率有值的天占比 ___（≥ 50%：□ 是　□ 否 → 校准清单第 58、75 条）；省电模式的日子零步桶数 ___
- 零步心率的门变体没有采纳（回放第 33 节）：白天辅助 z ≥ 2 的那几天，自己记得的是 □ 前一晚喝了酒　□ 快要生病　□ 都不是（记几天 ___）

### 30. 标签与坡度（T15、T16；`lr-inspect` 第 3 节）

- 标签夜占比：CLOCK_SHIFT ___、FEELING_UNWELL ___（ALTITUDE 生产不打，应为 0：□ 是）
- 夏令时那一周前后的红色：有 ___ 次（富集 > ×2 → 校准清单第 59 条，夜数改 5）
- 坡度：翻档次数 / 月 ___（≤ 4：□ 是　□ 否 → 第 61 条）、最长 Care 段 ___ 天；上坡的日子大多对得上体感：□ 是　□ 常常对不上（记几天 ___）
- 身体不适：标过的那几天没收到急性推送：□ 是　□ 否；补标之后画面与报告的档位没有被悄悄改掉（只追加修订）：□ 是　□ 否

### 31. 长期层（T17、T18；`lr-inspect` 第 3 节长期层发现列；生产只跑 C0、不出同比，构造上如此、不核）

- 长期层发现 / 人年 ___（≤ 1：□ 是　□ 否）；其中心肺两通道 ___；推送里点「有用」的比例 ___（≥ 50%：□ 是　□ 否 → 第 63、64 条）

### 32. 实验、预报、动作（T8、T26、T27）

- 实验（`lr-inspect` 第 12 节「个人实验」表，2026-10-07 补上）：走动段开始的提示应答率，按臂 ___ / ___；读段完成率按臂 ___ / ___；门挡定案 □ 是　□ 否（≥ 50%：□ 是　□ 否 → 第 50 条）
- 预报（`lr-inspect` 第 6 节「记分卡」）：可评分标签 ___ 条；命中率 预报 ___、恒报多云 ___、照抄前一条 ___（预报不低于恒报多云：□ 是　□ 否 → 第 73 条）；
  当前个人参数 θ ___、A₁₂ ___、一般锻炼 E₀ ___、κ ___
- 动作（调试页 `actionAdoption`）：A 的采纳率 新口径 ___（`actions-v2`）/ 旧口径 ___；C「提前上床」的采纳率 ___（→ 第 74 条）

### 33. 心肺与活动（T7、T18；`lr-inspect` 第 4、5 节）

- VO2 max 高温剔除占比 ___（< 30%：□ 是　□ 否）、个体 SD ___
- 步行平均心率有值的周占比 ___、心率恢复有值的周占比 ___；两者差分噪声对 MDC95 / 2.77 的倍数 ___ / ___（只记倍数 → 第 64–66 条）
- 非步数当量的天占比 ___

### 34. 数据产品分布（T19–T25；`lr-inspect` 第 12 节）

- haze 全 / 部分 / 无 ___ / ___ / ___；置信 high / medium / low ___ / ___ / ___
- 显示档 ≠ 持续档的天占比 ___（≤ 15%：□ 是　□ 否 → 第 49 条）；修订只出现在修正结算与升版日：□ 是　□ 否
- 准备度解释「没有明显原因」占比 ___、首因频率前三 ___；打卡条数 ___、一致率 ___；序列 12 个月覆盖率 ___；周报各句出现率 ___；行为关联报出 ___ 条（→ 第 48、57、69–72 条）

### 35. 「有点不对劲」（T21；`lr-inspect` 第 12 节「有点不对劲」表，2026-10-02 补上）


- possible ___ 天 / 月（≤ 2：□ 是　□ 否 → 第 68 条，阈值升一格）、likely ___ 天；likely 只出现在收到急性推送的那几天：□ 是　□ 否
- possible 的首要原因（黄 / 两个通道 / 连续两夜）___；那几天自己觉得 □ 确实有点不对　□ 没感觉（记几天 ___）

## 36–42. 只戴 Apple Watch（车道 I 计划第 10 节；owner 需戴表睡觉至少 14 夜）

**先知道**：只戴 Apple Watch 时，Apple 夜按 WHOOP 的形状（`aw-` 周期、睡眠、恢复）经结算与回填进了库里的同几张表，所以 `lr-inspect`
第 1 节的覆盖网格与第 3 节的全量重放都含它们；2026-10-02 起重放用的档案带上夜间来源与负荷用法、建行带上自动检测的换表（之前按 WHOOP 的布局重放、
换表不标；报告头多一行「Apple 换表」）。**第 13 节「Apple 夜间来源」**（2026-10-07）专看这几项：首尾夜之间有主睡眠的夜占比、
各通道有值的夜占比、RMSSD 样本数（中位、最少、< 3 的夜）、心率桶数中位、起床后已同步的占比、手表型号与自动检测的换表；
第 13 节末尾一行是有限历史的状态（2026-10-08 接上，要 iOS 27 的手机 + Xcode 27 编的版本，第 41 项）。时刻类（第 39、40 项）看调试页与诊断报告。

### 36. RMSSD 的原始标识符

- iOS 27 上 `HKQuantityTypeIdentifierHeartRateVariabilityRMSSD` 探测得到：□ 是　□ 否（否 → 等 Xcode 27 的符号，Series 12 先按只写 SDNN 的表走，坡度读 SDNN）
- Series 12 每夜写几条 RMSSD（第 13 节）：中位 ___、最少 ___（每夜 ≥ 3 条：□ 是　□ 否；< 3 的夜报告 HRV 质量会降低，R-P7-I25）

### 37. 睡眠分期、夜间心率桶、呼吸率、腕温每夜有无

- 戴表的夜里有主睡眠的占比 ___（第 13 节「有主睡眠的夜占」；≥ 90%：□ 是　□ 否 → 校准清单第 77 条，查并段规则：间隙 ≤ 90 分、≥ 3 h）
- 主睡眠内心率桶数中位 ___（睡眠 RHR 要 ≥ 12 个桶）；呼吸率有值的夜 ___；腕温第几夜起有 ___（没开睡眠专注时没有：□ 已开）

### 38. SpO2 的来源

- 读得到：□ 是（来源 □ Apple Watch　□ iPhone）　□ 否（→ SpO2 在 Apple 来源下结构性缺失，只关这个通道，R-P7-I18）

### 39. 就绪：起床后多久结算

- 起床到正式结算（不再是 PENDING）的时间中位 ___、P90 ___（中位 < 1 小时：□ 是　□ 否 → 第 80 条）；14:00 临时结算的天数 ___
- 临时结算那几天字幕写的是「等待昨晚的数据」（不是「等待 WHOOP 打分」，规格 10.6）：□ 是　□ 否

### 40. 同一夜两种来源对照（owner 双持的夜）

- 入睡 / 起床时刻差的中位 ___ / ___ 分（< 20 分：□ 是　□ 否 → 查并段规则）；睡眠 RHR 差的中位 ___ bpm（只记差，Apple 取最低 10% 桶的均值）

### 41. 有限历史授权

要 iOS 27 的手机、**Xcode 27 编的版本**（Xcode 26 编的版本查不到界，一切按完整历史，2026-10-08 起的实现见 `BackfillService` 类型注释「有限历史」）。
先删掉 app 重装（或在 设置 › 健康 › 数据访问与设备 › Longroad 里改授权范围），授权页上选「有限历史」：

- `lr-inspect` 第 13 节末尾「有限历史：只授权了 ____ 起的健康历史」与授权页上选的起点一致：□ 是　□ 否；诊断报告回填一节有
  「Health history: limited, readable from ____」：□ 是
- 回填（WHOOP 档案）：周期照拉近 90 天，日聚合只有界之后的（调试页回填一行「日聚合 N（早于授权起点 M）」，N + M ≈ 89）：□ 是；
  Apple Watch 档案：界之前没有 `aw-` 周期，第一夜在界后：□ 是；冷启动照常从第一夜数：□ 是
- 落了一条 `apple.limitedHistory` 降级（`lr-inspect` 降级一节）：□ 是
- 再把授权改回「完整历史」，回到 app：多落一条 reason 为 `full` 的同 key 事件，回填补读界之前的日聚合（Apple Watch 档案从头再来），
  之后日聚合满 89 条：□ 是　□ 否

### 42. 换夜间来源

- WHOOP → Apple → WHOOP 各换一次：每次都全量重放一次、基线从换的那一夜重建（换来源按硬件更换处理）：□ 是　□ 否
  （`lr-inspect` 报告头的「换夜间来源」一行列出每次的生效时刻与标 `hardwareChanged` 的行；第 1 节的周期只有当时来源的：换之前没有 `aw-`、
  之后只有 `aw-`；Apple 的前 4 个打分夜在校准。2026-10-07 起设置 › 连接最上面一行「Night data」可换，换之前有确认。）
- 换手表（不同型号）一次：那一夜自动标了硬件更换（R-P7-I16）：□ 是　□ 否　□ 没换（不核）

## 43–49. 阶段 6 灰盒 UI（阶段 6 计划第 12 节，原编号 19–24 已被占用，顺延；T13 写入）

要 TestFlight 或真机；模拟器上的 UI 测试（`tools/mac-close-out.sh --ui-tests`）已经跑过的不重复。

### 43. Live Activity 走动段的五个自评按钮（R-P6-11）

- 锁屏不解锁就能点：□ 是　□ 否；点后调试页最近事件里有该读段的 `segmentPrompt` 自评，读段号对（第 k 个走动段 → 读段 k）：□ 是　□ 否
- 不通过的退路：只留 app 内自评条与通知两个入口

### 44. 走动提醒通知的五个动作

- iOS 26 展开态五个动作全部显示：□ 是　□ 否；点一个之后不再有第二次记录（首击为准）：□ 是
- 不通过的退路：通知改为点开进 app 的分段自评条

### 45. StoreKit：试用 → 到期 → 解锁 → 恢复（与阶段 5 第 6 节合并勾）

- 本地配置与 TestFlight 沙盒里：开始试用（付费墙先看到四项披露）→ 加速时钟到期 → 场景变锁定叠层、组件变「Unlock in Longroad」、快捷指令说「打开 Longroad 解锁之后才能开始专注」→ 解锁 → 恢复（换一台设备或删 app 重装）：□ 全过
- Ask to Buy：待批时付费墙显示「正在等待批准」，批准后自动放行：□ 是

### 46. VoiceOver 与 AX5 字号全程

- 只用 VoiceOver 能走完引导（两条路：Connect WHOOP 与 Use Apple Watch instead）并按首页的「Focus 40 min」(the day's own minutes, 25 to 50) 开一次专注、结束、自评：□ 是
- 画的旁白读出坡度、天气、位置、精神头、姿态，不读度量数字（专注结束那一句的时长例外）；首页读数条目与详情页读出看得见的数；身体年龄直接读出数和那一句（R-P6-4 修订；2026-12-25 起不再遮，D-UI-25）：□ 是
- AX5 字号下首页（读数条目与今天一行折行，不截断）、详情页、引导、付费墙、设置、方法页无截断（滚动可达）：□ 是

### 47. Field Notebook 外框在深浅色、「增强对比度」与 AX5 下可读（2026-10-15 改写；原「Liquid Glass 控件叠在场景上可读」随 R-P6-5 作废）

- 首页、一个详情页、结束弹层、设置的数据页与删除确认在深浅两种外观下：墨色主按钮、深色下描边的「Focus 40 min」、钢笔蓝的链接与勾、锈红只在「删除全部数据」，都读得出：□ 是　□ 否（否 → 记下哪一屏哪个令牌，改 `tools/notebook-icons/tokens.json` 的值再生成）
- 「增强对比度」打开时最淡的那档字（时间戳、页码、箭头）变深一档：□ 是

### 48. 按 app 设语言（设置 → Longroad → 语言）

- 切到简体中文（设备语言保持英文）后，app 屏、设置、组件、Live Activity、通知、快捷指令回话同一种语言：□ 是（与第 18 项合并勾）
- 系统里开了 24 小时制：app 与 Live Activity 的钟点按 24 小时制显示（英文界面也是）：□ 是

### 49. 换夜间来源与身体年龄开关（附录 C、R-P7-33）

- 设置 › 连接 › Night data 从 WHOOP 换到 Apple Watch：先弹确认；确认后第二天起场景按 Apple 的夜，`lr-inspect` 报告头有「换夜间来源」一行（与第 42 项合并）：□ 是
- Body age (rewritten on 25 December 2026, D-UI-25: one switch instead of two, and nothing is veiled any more):
  - The number is there at once wherever body age is shown (the card on the Details sheet, its
    page), also after the app was in the background; nothing says "Tap to show" or "Hidden": □ yes　□ no ___
  - Scene & focus › Show body age, off: the number is gone from Home, Details and the painted widget's age line. The person in the
    picture still changes with the nights: □ yes　□ no ___; whether the Sunday summary still mentions it: ___
  - On again: the number and its history are back: □ yes　□ no
  - Someone who had switched off "Body age" or "Hide body age on Home" in an older build finds the one switch off after the update, and
    turning it on brings the number back: □ yes　□ no such phone


## 50. MetricKit 耗电量（阶段 6 收口，owner 2026-10-08「崩溃和耗电」）

系统每天至多交来一份指标载荷，只在真机（TestFlight 或 Xcode 装的版本）上有；装上后正常用一两天再看。

- 设置 › 数据 › 运行报告里，MetricKit 一节有「Energy (from metric payloads)」表：每天一行 CPU、GPU、前后台时长、峰值内存、写盘：□ 是
- 「Work intervals」表里有本 app 的重活计时（`foregroundSettle`、`backgroundRefresh`、`healthObserver`、`backfill`）的次数与 CPU 时间：□ 是
- 量级记一笔（只记数，不记健康数据）：一天 CPU ____、后台时长 ____、峰值内存 ____；哪段重活 CPU 最多 ____
- 与 Instruments 的 Power Profiler（手机上 设置 › 开发者 › Performance Trace，不插线录一段）对一次：结论一致：□ 是

## 51. 锻炼的心率区间（iOS 27 的 `zoneGroupsByType`，2026-10-08 接上）

要 iOS 27 的手机、Xcode 27 编的版本（之前的版本 Apple 锻炼没有区间，动作 D 只看 WHOOP 的 `zone_durations`）。Apple 的区间 1–5 进
`WorkoutRecord.zoneDurations` 的下标 1–5，下标 0 记 0（规格 8.2 D 说的就是 Apple 的区间号）；不是恰好 5 个区间的组按没有区间处理。

- 收到动作 D（今天别上强度）的那天用 Apple Watch 记一次锻炼（WHOOP 那次没记、或只戴 Apple Watch）：调试页事件列表里那条 `actionAdoption`
  的证据有 `zonedSessions` ≥ 1 与 `lowZoneFraction`（之前的版本这里是 0、判不了）：□ 是　□ 这几天没碰上 D（不核）
- 那次锻炼在健康 app 里的「心率区间」五段时长之和 ≈ 锻炼时长（Apple 自己算的，本 app 原样取）：□ 是

## 52. Blood pressure is not read (2 November 2026, AgeEngine 3.7.0; replaces the check of 2026-10-08)

From 2026-10-08 to AgeEngine 3.6.0 the app asked for systolic blood pressure readings and Apple Watch's hypertension notifications,
for body age only (spec 4.2, 6.3); the old check was that asking for the iOS 26.2 notification type did not crash the authorization
sheet. Since 3.7.0 (Roger, 2 November 2026) it asks for neither type and reads neither, so that risk is gone. Check:

- Fresh install, on iOS 26.2 or later: the Health authorization sheet lists neither Blood Pressure nor the hypertension
  notifications: □ yes
- Upgrade from a build that asked for them: no new authorization sheet appears because of this change; switches an earlier build
  asked for may still be listed in Settings › Privacy & Security › Health › Longroad, and Longroad reads none of them: □ yes
- The purpose text there, in English and in Chinese, mentions no blood pressure: □ yes
- Body age's "What moves it" lists four signals and no blood pressure, its data sources have no Health app row, and Methods and the
  privacy policy mention no blood pressure: □ yes
- Someone with cuff readings or a watch notification before the upgrade (skip if none): the first settlement after it recomputes
  the week's estimate without them (the cuff readings no longer count; the stored interval, which no screen shows since 25 December
  2026, loses the notification's 2 years at its upper end), and the displayed number changes only by the usual rules from the next weekly update on (two weeks on the same
  side, or a large change): □ as described　□ no such person

## 53. 跨时区之后的精神预报（TRAVEL 相位过渡，2026-10-08 接上，规格 10.3）

出一趟跨 ≥ 2 个时区的门（没有就不核）。

- 落地后头几天，天气时刻表的「雨」比在家时更偏向出发地的深夜那几个钟点（东飞：当地下午；西飞：当地清晨），之后一天天挪回平常：□ 是　□ 没出门
- 回家后同样过渡回来（多段行程把没调过来的部分带进下一段）：□ 是　□ 没出门
- 夏令时那一周没有过渡、当天就按新钟点：□ 是　□ 没碰上

## 54. 我的感觉：打卡与身体不适（2026-10-08，灰盒入口）

- 首页页脚的「How do you feel?」点开能选感觉（五张脸）、可选精力（五个小方框，每个下面有词）、记下即收起；再打开，「今天早些时候」显示刚记的那一档：□ 是
  (Since D-UI-25, 25 December 2026, five faces stand where the five hikers stood.)
- 「我身体不适」→ 显示「从某日起标着」与「好些了」「删掉」；第二天结算后，调试页事件里有 `userStateTag`，那一夜的 engineRun 标签带
  FEELING_UNWELL，那夜若红也不推：□ 是
- 「好些了」之后进行中的标消失；误标「删掉」后引擎从检查点续跑（调试页 engineReplay 的理由 `userStateTagsChanged`）：□ 是
- 打卡满 60 条后（几个月），每 4 周调试页多一条 `feelAgreement`（一致率，只记录）；`lr-inspect` 第 12 节「感觉打卡：与显示档的一致率」
  列出一致与两个方向的分歧（Wilson 区间），过了校准清单第 57 条的门（同一方向 > 40%、下界 > 30%）会点名方向：□ 是　□ 还没到

## 55. Field Notebook 首页与专注（2026-10-15，Field Notebook 实施计划第 6 步写入；D-UI-9、D-UI-10）

- 首页专注按钮的选型：手表上已在跑步、Live Activity 或识别显示在运动时，按钮写「Start focus」，开的是运动会话；坐着时写「Focus 40 min」(the day's own minutes)，开的是读书会话。
  刚在手表上开锻炼、识别还没认出运动时按，开的是读书（别的 app 的进行中锻炼读不到，规格 10.5）：□ 是　□ 否
- 随包字体：首页、详情页、设置、引导与 Live Activity 的字是 Alegreya Sans / Reddit Mono / 手写体，不是系统字；AX5 下跟着放大、不截断：□ 是
- 首跑回填：新装后首页「Getting your history」下面一条细线随回填往前走，回填完换成等明早数据的那一句、线消失：□ 是　□ 没赶上（回填太快）
- Body age's first number (rewritten on 25 December 2026, D-UI-25): it comes with 7 scored nights and one cardio fitness reading, with "Early"
  beside it until there is enough data (21 nights, 3 fitness readings, 4 weeks of sleep regularity). Without a recent fitness reading
  (the last 28 days with AgeEngine 3.7.1, the last 90 with 3.8.0) there is no number; the page says that body age
  needs a recent cardio fitness reading and where the watch gets one. No list of checks and no range:
  □ yes　□ not there yet
- 计时只有形状与词：读段一页横线随时间填满、走动段「今天的路」上的标记往前挪、运动没有终点记号，进度只说 Just started / Halfway through / Almost done，任何地方没有计时数字：□ 是
  (Since D-UI-25, 25 December 2026, the scene Home says when the stretch began and about when it ends, as clock times. There is still no running count.)

## 56. Same-day naps reach the spirit forecast (LP1, SceneEngine 3.8.0; pending Roger's adoption of the spec 10.3 note)

Code limits behind these checks: LP1 preregistration addendum A4 (`docs/plans/2026-10-22-lp1-nap-aware-preregistration.md`).

- Apple Watch: after a nap of at least 1 h asleep, starting more than 90 minutes after waking, copy the store the same day and run
  `lr-inspect` (section 0c): the section 1 「睡眠」 row's nap count (「小睡 N」) is one higher than before the nap. On the debug page, the
  「最新场景快照 › 天气转换」 row (the whole day from wake) read after the nap is stored differs from the reading taken before the nap:
  □ yes　□ no nap that long
- WHOOP: no screen lists individual nap records or the path a record came in by (HealthKit sleep observer or correction poll). Note
  the debug page 「天气转换」 row before the nap, then when it first changes after the nap (reopen the page after foreground or unlock);
  confirm with `lr-inspect` that 「小睡 N」 went up by one: changed at ____　□ same day　□ only with the next morning's cycle.
  (To check the arrival path, a nap row in `CycleModelCheck` or a sleep-ingestion event has to be added first.)
- After the nap appears, the sky changes at the next foreground or unlock without waiting for a new settlement: □ yes　□ no

## 57–69. The takeover fixes and launch preparation (31 October 2026)

Device checks for the work merged on 31 October 2026 (`main` at `8373f6f`) and the launch-preparation branch after it
(`docs/progress.md`, "Takeover audit and fixes"). Install the **Longroad Beta** scheme from the branch being checked on Roger's
iPhone (Xcode → Product → Run, or a TestFlight build). No build's Home has Notes (the Beta's since 1 December 2026, the App Store build's since the 28th, D-UI-34): where a
check opens Notes, open Details. Wear the Apple Watch to sleep, and copy the store with `lr-inspect` where a check says so. Each line has a pass condition.

### 57. The walk on Home (D-UI-16)
- Home open for one minute in light and in dark: the figure walks smoothly, no stutter (Xcode → Debug Navigator → FPS steady near 30,
  or Instruments → Core Animation): □ yes　□ stutters
- Ten minutes on Home with the walk running, then Settings → Battery: Longroad's share is not out of line with other open apps:
  □ yes　□ high (note the %)
- At push-off the shoe has no see-through slot; while walking the pupil shows (not covered by the white): □ yes　□ no

### 58. The walk pauses when it cannot be seen
- Open Notes so the figure scrolls off, wait 30 s, scroll back: the figure walks on from where the clock is (no frozen pose, no fast
  catch-up): □ yes　□ no
- Open Settings (full-height sheet), wait, close it: the figure resumes walking: □ yes　□ no
- With Instruments → Energy Log, the CPU while Notes are scrolled down or Settings is open is clearly lower than with the walk on
  screen: □ yes　□ no change

### 59. The stretch after a focus session
- Start and end a short focus session on Home (walking afterwards): the figure stands, stretches, takes a step and walks on, without a
  jump at the hand-over: □ yes　□ jumps　□ no stretch (after a desk session the recognizer usually gives sitting; then none is expected)

### 60. Posture changes do not slide the figure
- Start a reading session from Home (walking → reading) and end it: the feet stay on their spot on the ground (the body changes pose;
  it does not slide along the hill): □ yes　□ slides

### 61. The picture follows the body quickly (update latency)
- With the app open, walk for 10 minutes: the figure's position moves within about 5 minutes of the first steps: □ yes　□ later
- Sit for 15 minutes with the app open: the figure switches to reading about 10 minutes into sitting: □ yes　□ no
- Leave the Home Screen widget on screen: after the walk, returning to the Home Screen shows the new position within a few minutes,
  and on a day with no change the widget does not churn (debug page: `sceneReload` events only for visible changes): □ yes　□ no

### 62. Apple Watch nights close and the load reaches the model
- After three mornings, `lr-inspect` section 1: every Apple cycle but the newest has an end, and the daily rows carry the daytime load
  in the strain slot (L1): □ yes　□ open cycles remain
- The settlement each morning does not re-read every night since the first backfill (the debug log's catch-up lines are short):
  □ yes　□ no

### 63. A night deleted in Health leaves Longroad
- In the Health app, delete last night's sleep (or a nap added by hand for the test), then open Longroad: at the next settlement the
  night is gone from `lr-inspect` and an `engineReplay` event follows: □ yes　□ no
- With sleep access turned off in Settings → Health → Longroad, opening the app removes nothing: □ yes　□ removed
- The night is removed only while Health keeps the Watch's heart rate from it (31 October 2026): deleting the sleep leaves the heart
  rate in Health → Heart Rate → Show All Data for those hours: □ yes　□ deleted with it

### 64. A second Watch and a time-zone change
- Pair a second Apple Watch (or change the paired one) with Longroad suspended: at the next foreground, the debug page's source report
  lists it, and that night has heart rate, HRV, SpO₂, respiratory rate and wrist temperature: □ yes　□ missing
- Change the time zone by hand (Settings → General → Date & Time) with Longroad in the background, return: the weather timeline and the
  20:00 evening line follow the new zone; the log shows "Time zone changed: calendar swapped": □ yes　□ no
- In Health → Sleep → Show All Data, open one of the Watch's sleep samples: its details list a time zone (without one, a time-zone
  change can move a near-noon sleep to another anchor day and re-create that night under a new cycle ID): □ yes　□ none

### 65. Background work stays within its time
- In Xcode, simulate the background refresh (`e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"<task id>"]`
  with the identifier in `AppCoreConstants.Background.taskIdentifier`): it finishes within about 25 s, without the expiration handler:
  □ yes　□ expired
- Over several nights the HealthKit sleep delivery keeps arriving (the debug page's last observer time is each morning): □ yes　□ stops

### 66. Backups and deleting everything
- Export a backup on the phone (an 8-character passphrase or longer; a shorter one is refused with "Use at least 8 characters."),
  restore it on a second device or after deleting the app: Home draws today's picture (no frozen sketch), body age and its history
  are there, a focus session that had ended stays ended: □ yes　□ no
- Restored on a device whose Health holds none of the backup's last nights (Health not synced from iCloud): after the next settlement
  those nights and their days are still in `lr-inspect` section 1: □ yes　□ removed
- Delete All Data, quit, relaunch: the app opens normally; the store file in the container (Xcode → Devices → Download Container) is
  small and contains no earlier health values: □ yes　□ no

### 67. The Live Activity
- Lock the phone during an exercise session that crosses a forecast weather change: the Lock Screen stops showing that change as
  upcoming once it has passed: □ yes　□ no
- An exercise session that crosses two forecast changes, the app not opened: after the first change the card names no change, and
  never the second after it has passed; opening the app between the two brings the second back until it passes: □ yes　□ no
- End a session, start and end another within 15 minutes: only the newest card is on the Lock Screen, and tapping a rating figure rates
  that session: □ yes　□ no
- With Settings open, end a session from the widget, rate it on the Lock Screen, and close Settings within the minute: no rating
  sheet opens for it (an unrated one does open): □ yes　□ opens
- With the phone locked, the ended session's card says the whole sentence, "You focused for 1h 35m" (nothing about the heart, so not redacted since 25 December 2026, D-UI-28): □ yes　□ hidden

### 68. See an example (App Review 2.1)
- No build a person gets has this link since 28 December 2026 (D-UI-34): each opens on the sample day itself (item 84). What follows is the classic Home's.
- Fresh install, no Apple Watch data: onboarding's night-data page and the first-run Home both show "See an example". It opens a full Home on sample data, marked as
  a sample on every page, with Notes and its detail pages; the button for another sample day works, and the other button returns. Afterwards the store is
  unchanged (`lr-inspect` row counts) and no notification or widget change happened: □ yes　□ no

### 69. Store compaction timing
- Note the launch time after Delete All Data on a store with months of history (the first launch runs the compaction, bounded at
  0.5 s): the launch does not feel slower than usual: □ yes　□ slower

## 70–75. Apple Watch data the research could not settle (HK-5, 1 November 2026)

Six questions from the [backend and prediction research](research/2026-11-01-backend-and-prediction-research.md) (HK-5) that no
public source answers. Each one decides a later change, named in its item; none changes the app by itself. Use a DEBUG build or the
**Longroad Beta** scheme from the branch being checked. Where to read things:
- the DEBUG build's `healthkit` debug log and the diagnostics report's "HealthKit sources" section list, per quantity, each source's
  bundle form, `productType` and `HKDevice.model`, and how `SourceAllowlist` classified it (item 5b);
- `lr-inspect` section 13 counts, over the Apple nights in the store, the nights with a value in each channel, the RMSSD samples per
  night (median, fewest), the nights per Watch model, the detected Watch changes and (since HK-4) the watchOS versions and
  heart-rate coverage;
- in Health, Show All Data → one sample shows its source and device.

For every item, record the dates, the Watch model, the watchOS and iOS versions and the country the Watch was bought in.

### 70. Which source the US iPhone-calculated SpO₂ carries
Since August 2025, US Series 9, Series 10 and Ultra 2 units that lacked Blood Oxygen measure on the Watch and calculate on the
paired iPhone (iOS 18.6.1 and watchOS 11.6.1; [Apple Newsroom, August 2025](https://www.apple.com/newsroom/2025/08/an-update-on-blood-oxygen-for-apple-watch-in-the-us/)).
Units with the original feature, and units bought outside the US, are unchanged. `SourceAllowlist` takes `oxygenSaturation` from
the Watch only. If these samples carry the iPhone as their source, such users have no SpO₂ in Longroad at all. Item 38 asked only
"readable, and from which source"; this item records the fields the allowlist reads. It decides HK-6 (allow that one source for
this one type) or "SpO₂ stays missing for them".

Setup: a US Series 9, Series 10 or Ultra 2 with the redesigned Blood Oxygen, and Blood Oxygen on with background measurements. A
non-US unit, or one with the original feature, is the control if one is at hand. Wear the Watch for two nights, then record:
- Health → Respiratory → Blood Oxygen → Show All Data, one sample from each night: source ___, device (name, model, hardware,
  software) ___
- the DEBUG log line for `oxygenSaturation`: bundle form ___, `productType` ___, `HKDevice.model` ___, classified as
  □ Apple Watch　□ iPhone　□ other Apple device　□ no source listed
- `lr-inspect` section 13: nights with SpO₂ ___ of ___ (□ Health shows samples and the log lists an iPhone source, but Longroad has
  none: the allowlist drops them　□ Health shows samples and the log lists no source: a third-party app cannot read them)
- the control unit's samples come from the Watch: □ yes　□ no control

### 71. Wrist temperature before Apple's baseline exists
Apple sets a wrist-temperature baseline after about five nights ([Apple Support 102674](https://support.apple.com/en-us/102674)); a
secondary source says each of those nights needs at least about 4 hours of Sleep Focus. Apple does not say whether HealthKit
receives `appleSleepingWristTemperature` before the baseline exists. If it does not, a new user or a new Watch has no temperature
for about five nights, and the engine's own lagged baseline (days 21–7 before the night) starts later still. Skin-temperature
confirmation would then be missing for roughly the first three weeks per Watch (research report, "Apple Watch signals are sparse and
shifting"). Item 37 asked from which night temperature appears; this item ties that night to Apple's baseline.

Setup: a Watch with no temperature baseline yet, with Sleep Focus and Track Sleep on: a new Watch, or one set up again as new (note
which; restoring from a backup may carry the baseline over). For nights 1 to 8, record:
- hours in Sleep Focus: ___ / ___ / ___ / ___ / ___ / ___ / ___ / ___
- Health → Body Measurements → Wrist Temperature → Show All Data has a sample for the night: □ □ □ □ □ □ □ □
- the first night with a sample in Health ___; after night 8, `lr-inspect` section 13's nights with wrist temperature ___ of ___
  (the same count as in Health: □ yes　□ no)
- a night with under 4 h of Sleep Focus has a sample: □ yes　□ no　□ no night that short
- result: □ samples from night 1 (no warm-up in HealthKit)　□ samples only from night ___ (expect no temperature confirmation for
  that many nights plus the lagged baseline after every new Watch; say so in Methods and in lr-inspect)

### 72. Series 12 and Ultra 4: product type and the five-minute HRV
Series 12 and Ultra 4 check HRV every five minutes and heart rate every five seconds
([Apple Newsroom, September 2026](https://www.apple.com/newsroom/2026/09/introducing-apple-watch-series-12-with-the-all-new-health-sensing-system/)).
One developer counted about 88 RMSSD samples in a night of sleep ([airlift PR #28](https://github.com/santekotturi/airlift/pull/28)).
Apple documents neither the window nor the cadence of `heartRateVariabilityRMSSD`
([Apple docs](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilityrmssd)). Longroad marks
a Watch change when a night's `productType` differs from the last one (`AppleNightAssembler`, R-P7-I16). A Watch that ever wrote
RMSSD gives the slope ln RMSSD, never SDNN (lane I T38). Denser heart rate should lift the lowest-10 % sleeping RHR a little; the
`hardwareChanged` step absorbs that only if the change is detected. This item checks item 36 on the new hardware and gives DQ-1 its
inputs (RMSSD as the median over asleep stages, low weight under 12 samples).

Setup: a Series 12 or Ultra 4 on watchOS 27, the iPhone on iOS 27, and a build from Xcode 27 (item 36); ideally the nights before
were worn with an older Watch. After 7 nights, record:
- `productType` and `HKDevice.model` of the new Watch (DEBUG log; Health sample details) ___; of the older Watch ___
- the first night on the new Watch is listed under 「Apple 换表」 in the `lr-inspect` report header, and the first four scored nights
  from it calibrate: □ yes　□ no
- one night in Health → Heart → Heart Rate Variability → Show All Data: SDNN samples ___, RMSSD samples ___; one sample's duration
  (start to end) ___ s; spacing between samples ___ min; samples that fall in awake stages (Health → Sleep, the same night) ___
- both types are written: □ SDNN and RMSSD　□ RMSSD only　□ SDNN only; `lr-inspect` section 13 RMSSD per night: median ___,
  fewest ___; the slope reads ln RMSSD: □ yes　□ no
- heart rate: samples in one hour of sleep (Health → Heart Rate → Show All Data) ___ (every 5 s would be 720; whether HealthKit keeps
  every reading is unverified)
- sleeping RHR, the mean of the first 7 nights on the new Watch minus the last 7 on the older one: ___ bpm (record only the
  difference)

### 73. Can a third-party app read `HKHeartbeatSeriesSample`?
For a background HRV reading the Watch can save the beat times as a heartbeat series
([`HKHeartbeatSeriesSample`](https://developer.apple.com/documentation/healthkit/hkheartbeatseriessample)). RMSSD from those beats
would give every Watch, not only Series 12, the same construct as WHOOP. One developer could not read a series back
([Apple Developer Forums 746218](https://developer.apple.com/forums/thread/746218)). This item decides whether HK-7 (a lane (c)
change, Roger's decision) is possible at all.

Setup: this needs a probe that is not in the repository today: a DEBUG-only read authorization for `HKSeriesType.heartbeat()` and an
`HKHeartbeatSeriesQuery`. Keep it out of the Beta, Internal and Release builds: the public build must not ask for this read type,
which App Review would see. Use a Series 9, 10 or 11 for 7 nights (the report's HK-7 trial), and one Series 12 night if at hand.
Record:
- the authorization sheet lists the heartbeat series type, and access was granted: □ yes　□ no
- Health → Heart → Heart Rate Variability → Show All Data → one night-time sample lists beat-to-beat measurements: □ yes　□ no
- per night: series in the main sleep ___; beats per series ___; beats preceded by a gap ___ %; seconds between each series' start
  and the nearest SDNN sample's start ___
- the probe's read: □ series and beats returned　□ series but no beats　□ nothing, while Health shows the beats
- the iOS and watchOS versions where this holds ___

### 74. How long after waking the night's samples are readable
Watch-to-iPhone sync is opportunistic, and no API forces it. Apple publishes no figure for the delay; the spec's "up to about an
hour" is an internal assumption (spec 11.5; [update-latency note](research/2026-10-30-update-latency.md)). Longroad leans on it three
times: a night is scored only once Watch heart rate after the wake has arrived (`isSyncedAfterWake`, R-P7-I15), nights are re-read for
72 hours (`AppleNightlyReader.recentWindow`), and a provisional settlement comes at 14:00. The types may not arrive together. Item 39
measures wake to settlement; this item measures when each type arrives.

Setup: 5 mornings. The Watch stays on the wrist after waking, and Longroad stays closed until the first look. Each morning, note
whether the iPhone was unlocked and near the Watch, whether either was in Low Power Mode, and whether the Watch went on the charger.
Record:
- the wake time (Health → Sleep, the night's end) ___
- look at +10, +30, +60 and +120 minutes. Each time, open Longroad's debug page first: 「最新结算」 is scored (not PENDING) from
  +___ min; the sleep observer's first delivery after waking (the debug page's observer time) ___. Then, in Health → Show All Data,
  the first look at which last night's samples are there: sleep stages ___, heart rate during sleep ___, HRV ___, respiratory rate
  ___, SpO₂ ___, wrist temperature ___ (opening Health may itself start a fetch, so Longroad comes first)
- every type had arrived within 60 minutes of waking on every morning: □ yes　□ no, worst ___ min (→ revisit the 60-minute
  assumption and `AppCoreConstants.Intraday.recognitionRereadWindow`); provisional 14:00 settlements in the 5 mornings ___

### 75. Two Watches worn on alternate nights
Nothing public says whether each night's samples carry the right `productType` when one iPhone has two Watches worn on different
nights, or whether HealthKit de-duplicates them (research report, HK-5). It matters for the engine. Longroad marks a Watch change
whenever a night's `productType` differs from the night before (`AppleNightAssembler.deviceChanges`, R-P7-I16). Each change resets
the acute detectors and the SWC band, and the lagged baseline and the band then use only nights from that change on
(`EngineSnapshot.applyHardwareChange`, spec 5.7); the Apple night's four calibrating nights restart too
(`AppleNightScoring.calibratingNights`). With two models on alternate nights every night is a change, so the band and the detectors
would never settle. With two Watches of the same model nothing is marked, and any offset between them goes into the baseline unseen.
Item 64 checked one switch to a second Watch; this item checks alternation.

Setup: two Watches paired with the same iPhone, ideally two models; 6 nights in the order A, B, A, B, A, B. Wear the night's Watch
until after waking; the other stays off the wrist (on the charger is fine). Record:
- each night's Watch in Health (a sleep sample's details) ___ (each night shows the Watch actually worn: □ yes　□ no);
  `lr-inspect` section 13's nights per Watch model ___ (3 and 3 expected for two models)
- samples written that night by the Watch that was not worn: □ none　□ some (types ___)
- 「Apple 换表」 in the `lr-inspect` report header: ___ changes in 6 nights (5 expected for two models, 0 for one model); nights
  calibrating ___; the slope's tier on night 6 ___
- the morning after a switch, the night's samples from the Watch worn that night arrive while the other Watch is the active one:
  □ yes, within ___ min　□ only once it is active again
- same model only: mean sleeping RHR on A nights minus B nights ___ bpm (record only the difference)
- result: □ every switch is a Watch change (a design question for Roger, since any fix changes engine output, for example a
  baseline per known Watch)　□ no change marked

## 76. HealthKit observers on a background launch (HK-2, 1 November 2026)

Apple says to execute observer queries as soon as the app launches: when background delivery wakes the app, HealthKit calls the
matching handlers once their queries run ([enableBackgroundDelivery](https://developer.apple.com/documentation/healthkit/hkhealthstore/enablebackgrounddelivery(for:frequency:withcompletion:))).
Since D1 (8 November 2026) Longroad does: the app delegate executes them in `application(_:didFinishLaunchingWithOptions:)`
(`HealthObserverAdapter.executeAtLaunch`), before the store is opened or the Health profile read, without a UI scene, once
onboarding is completed. Each delivery then builds the composition root and reads the profile if it can; on a locked phone it
returns at once and the handler is still answered (the unlock trigger settles the night). Background delivery is re-registered
only later, once the trigger hub exists (`AppEnvironment.startObserversIfNeeded`, `HealthObserverAdapter.start`). Before D1 the
queries waited for the hub, so a background launch, which has no UI scene and on a locked phone no profile, answered nothing.
This item measures the delay and checks that no delivery is lost, unlocked and locked. Use a DEBUG build or the **Longroad Beta**
scheme, the iPhone on a cable to the Mac, Console filtered to subsystem `com.longroad.app` with Action → Include Info Messages on.

Setup: do not force-quit the app, which stops background launches until it is opened again (Apple DTS, thread 803365).
Open the app once, leave it with the Home button or gesture, lock the phone and wait at least 10 minutes, so the system suspends
and then ends the process (Console shows no more `com.longroad.app` lines). Then trigger a delivery: on the iPhone add a sample
in Health (Sleep → Add Data, a 10-minute sleep), or finish a short workout on the Watch. Record:
- the time of the first `com.longroad.app` line of the new process ___; of 「已执行 N 个 HealthKit 观察者」 (category
  `hk-observer`) ___; the delay between them ___ s
- the day's count for that type (sleep or workout) in the diagnostics report's "HealthKit observer deliveries" section goes up
  by one: □ yes　□ no delivery recorded
- repeat twice more; the delays ___ s, ___ s (D1: under a second expected, the queries no longer wait for the store and the
  profile)
- **Locked.** The next morning, leave the phone locked while the Watch syncs the night (do not unlock it for 15 minutes after
  waking). Console shows a new process with 「已执行 N 个 HealthKit 观察者」, then "HealthKit delivery sleepAnalysis with no
  trigger hub (locked, …): answered, nothing run" (category `app-environment`), and no settlement: □ yes　□ no new process
  □ a settlement ran while locked.
  After the unlock the night settles (category `pipeline`) and the observer-deliveries count for sleep grew while locked:
  □ yes　□ no
- the next days' deliveries keep arriving (HealthKit backs off an app that leaves three unanswered): □ yes　□ they stop ___
- result: □ every delivery reached the app　□ a delivery was lost ___

## 77. Import and export keep running in the background (BG-2, 1 November 2026)

Since BG-2 "Import backup" and "Export encrypted backup" ask iOS 26 for a continued-processing task when the person taps them
(`DataJobBackgroundAdapter`, identifiers `com.longroad.app.datajob.<import|export>-<UUID>` under the `Info.plist` wildcard), with
UIKit's background-task assertion as the bridge until the task starts and as the fallback when the system refuses it. The work
is unchanged; the task only keeps it running and shows its progress stage by stage. When the time is gone the job stops at its
next safe point (`DataJobRun`): before the import writes anything, before the import's replay (left to the next engine run),
between the export's stages. Use the **Longroad Beta** scheme, a backup of several months, the iPhone on a cable, Console
filtered to subsystem `com.longroad.app` (category `backup` has the job's last line, `bg-task` the system's side).

Before each item open the app and stay in Settings › Your data until the job has started.
- **Import, leave the app.** Choose the backup, enter its passphrase, tap Import, go to the Home Screen at once. The system shows
  the job (Lock Screen, Dynamic Island or the notification area) titled "Importing backup" (「正在导入备份」 in Chinese), its
  subtitle moving from "Opening the encrypted file" to "Adding your records" to "Updating your history", the bar moving with
  it: □ yes　□ nothing shown　□ shown, the bar never moves
- Wait until the system's display finishes, then return: Settings shows "Backup imported. Added: …", and Console has
  `Data job import ended: succeeded, time continued processing, expired no, … s (decrypt … s, importRecords … s, replay … s)`:
  □ yes　□ no. The three durations ___ s, ___ s, ___ s (they set the bar's shares, `DataJobStage.units`: 20, 45, 35)
- **Export, leave the app.** Export with a passphrase, go to the Home Screen at once: "Exporting backup", then "Gathering your
  data", "Encrypting your data", "Saving the file". Return: "Your encrypted backup is ready", the share button works, the file
  imports on another device: □ yes　□ no. Durations ___ s, ___ s, ___ s (shares 45, 45, 10)
- **Export, phone locked.** Start an export of the largest store at hand and lock the phone at once. The file is written with
  Data Protection class A (PR-1), which cannot be created once the phone has been locked for about 10 seconds: □ "Your encrypted
  backup is ready" on return　□ "The backup couldn't be created, and no file was saved" (then class B for the export file, or
  waiting for the unlock before the write, is Roger's decision)
- **Stopped in the system's display.** Start an import, leave the app, stop the job with the display's stop control. Return:
  either "The backup couldn't be imported. Nothing was changed. Try again." with the store's row counts unchanged
  (`lr-inspect` section 1), or, when the records were already in, "Backup imported" and Console's "the replay is left to the
  next engine run", after which the next run is a full replay (Console, category `engine`: 「引擎全量重放 … 原因 noSnapshot」):
  □ yes　□ another result ___
- The same for an export: "The backup couldn't be created, and no file was saved", and no `Longroad-*.lrbackup` left in the
  app's temporary folder (Xcode → Devices → Download Container): □ yes　□ no
- **Swiped away.** Start an import, leave the app and swipe it away in the app switcher (the system then cancels the task
  without telling the app). Relaunch: the app opens normally; the import happened either completely or not at all (record
  counts in `lr-inspect` section 1 before ___, after ___); importing the same backup again reports the merged rows as
  "Already here": □ yes　□ no
- **Which time.** Over these runs Console's job line says `time continued processing`. A run that says `background assertion`
  was refused by the system: note the `continued processing not submitted (…)` line before it ___. No run ends the app at the
  tap (a submission whose identifier has no launch handler would): □ none　□ the app ended ___
- **Pipeline passes in the background (D9, 8 November 2026).** Since D9 every pipeline pass (a settlement, a replay, a backfill
  page, a report rebuild) holds UIKit's background-task assertion from its admission to its release, so the store in the App
  Group container is not written after the app's time ends unannounced (`PipelineBackgroundAssertions`). Three runs, the iPhone
  on a cable, Console filtered to `com.longroad.app` (category `bg-task`): (1) open the app on a morning with an unsettled night
  and go to the Home Screen within a second; (2) start a full replay (Settings, change the night source or import a backup) and
  leave the app at once; (3) let a HealthKit delivery settle in the background (item 76). Each time the pass finishes (Console,
  category `pipeline`, the settlement's or replay's last line) and the app is suspended only afterwards; Xcode → Devices → View
  Device Logs shows no `0xdead10cc` report for Longroad: □ yes　□ a `0xdead10cc` report ___. If the time ran out, Console shows
  "The background time ran out while a pipeline pass was in flight" and the next launch opens normally: □ not seen　□ seen ___

## 78. Schema 5.0.0 over an existing store (decision 10, 1 November 2026)

The first build with schema 5.0.0 migrates the store on the phone from 4.0.0: the three array columns become `Data`
(`VitalsSchema.V4_1`, `docs/progress.md`, "Decision 10 (ST-1) done with option B"). Xcode Cloud checked the migration on
macOS with Xcode 26.3 and 27.1; this item checks it on an iPhone. **The step is one way:** once a phone's store is at 5.0.0,
an older build (4.0.0) cannot open it or import its backups, so after this item never install an older TestFlight build on
that phone.

Setup: the phone has the current TestFlight build (schema 4.0.0) with at least a week of nights. Export a backup first (Settings,
Your data, Export all data) and keep the file. Then install the 5.0.0 build over it, without deleting the app. Record:
- first launch after the update: □ opens normally　□ hangs or shows an error (then the backup is the way back: reinstall the
  older build only after deleting the app, and import the file)
- Home shows the same picture, slope and age line as before the update: □ yes　□ no; the history (nights, the week's slope,
  the check-ins) is all there: □ yes　□ no
- a travel day before the update still counts as one (the scene's travel flag comes from the migrated column): □ yes　□ not
  checked (no travel day)
- the widget redraws after the first launch: □ yes　□ stays blank until ___
- the next morning settles as usual: □ yes　□ no
- Console (subsystem `com.longroad.app`, category `store`): the line "Store migration to 5.0.0: array columns copied into Data
  for N settlements and M engine-state rows": N = ___, M = ___

## 79. DQ-1's quality gates on real nights (shadow, 2 November 2026)

DQ-1 computes, in shadow only, what each Apple night would feed the engine under three quality rules
([design note](plans/2026-11-02-dq1-apple-night-quality-shadow.md)): no sleeping RHR when Watch heart rate covers less than 50%
of the main sleep or misses one half, and doubled variance under 80%; no SDNN under 2 samples, otherwise variance ×(1 + 1/n)
under 12 samples; RMSSD as the median of the samples whose midpoints lie in asleep stages. The thresholds are judgments from the
research, and c = 1 is a design choice. This item gives them real distributions before any preregistration; nothing in the app
changes. Use a build from the branch being checked, then copy the store to the Mac (`tools/pull-device-store.sh`) and read
`lr-inspect` sections 13 and 14. Record counts and differences only, never a heart-rate or HRV value.

Setup: 7 ordinary nights on the Watch, worn as usual, the first of them read by this build (older nights have no coverage or
asleep-stage RMSSD until a backfill reads them again). If possible add one night with the band loose, or with the Watch below
10% charge at bedtime so that it dies before morning, as the partial night the gate is meant for. Note the Watch model and
whether AFib History is on. Record:
- section 13, night quality: heart-rate coverage of the main sleep, median ___; nights under 50% or with a half without heart
  rate ___ of ___. On the ordinary nights coverage is at least 80%: □ every night　□ not on ___ nights (then the 80% line
  raises noise on ordinary nights: tell Roger before the preregistration)
- the loose or low-battery night: its coverage ___; it fails the gate: □ yes　□ no　□ not tried
- section 14's table: rule 1 dropped ___, variance raised ___; rule 2 nights with SDNN ___, dropped (1 sample) ___; rule 3
  nights with RMSSD ___, judged ___, replaced ___, dropped ___, raised (under 12 asleep samples) ___
- section 14's differences: rule 1, dropped nights against the kept median ___ bpm; rule 3, shadow minus production, median
  ___ and range ___ … ___ (ln ms)
- SDNN samples per night (Health → Heart → Heart Rate Variability → Show All Data, one night): with AFib History off ___, on
  ___ (rule 2's gate drops a night with one sample; AFib History on should leave almost none under 2)
- RMSSD (Series 12 or Ultra 4 on watchOS 27 only, with item 72): one sample's duration (start to end) ___ s (rule 3 places a
  sample by its midpoint; a duration of 0 means it counts at its start); on one night, RMSSD samples ___, of which in awake or
  in-bed stages (Health → Sleep, the same night) ___; nights with an awake sample are what rule 3 replaces: over the week,
  section 14 shows ___ replaced of ___ judged
- section 14's counterfactual tier, all three rules: ___ of ___ days change tier; the pairs ___

## 80. CY-1's temperature shift on real cycles (shadow, 2 November 2026)

CY-1 computes, in shadow only, a retrospective wrist-temperature shift for each completed cycle beside the calendar's LUTEAL
labels ([design note](plans/2026-11-02-cy1-temperature-ovulation-shadow.md)): a step of at least 0.2 °C held over three nights
inside cycle days 8–25 (scaled to the expected length), rejected when the sleeping RHR around it rises more than 2.73 bpm (the
person's amplitude when larger, at most 4 bpm); and the person's cycle RHR amplitude. Its thresholds come from the research and
from design choices, and the replay lab's temperature noise is a guess. This item gives them real nights before any
preregistration; nothing in the app changes. It needs a naturally cycling tester (no hormonal contraception) who logs periods in
Health and sleeps with an Apple Watch that has wrist temperature (Series 8 or later, Ultra; not SE), for at least three cycles.
Copy the store to the Mac (`tools/pull-device-store.sh`) and read `lr-inspect` sections 10, 13 and 15. Record counts, nights and
differences only, never a temperature or heart-rate value.

- Watch model ___; cycles logged in Health ___; section 13's nights with wrist temperature ___ of ___ (a new Watch gives none for
  its first nights, item 71)
- section 15: completed cycles ___; shift found ___, no shift ___, not judged ___ (reasons ___)
- Health's retrospective ovulation estimate (Cycle Tracking, with wrist temperature on), per cycle, against section 15's shift
  night minus one: same night ___, within 2 nights ___, further ___, Health shows none ___
- section 15's disagreement with production's first LUTEAL night: median ___, cycles 3 nights or more apart ___ of ___; LUTEAL
  that would be lost ___ and gained ___
- the fever guard fired in ___ cycles; around each, the tester was □ ill ___　□ drinking ___　□ neither ___ (neither means the
  bound is too tight for her: tell Roger before the preregistration)
- the amplitude: ___ bpm over ___ cycles; state ___ (expect "an offset would apply" for a naturally cycling tester); the curve's
  lowest bin ___ and highest bin ___
- the counterfactual: ___ rows relabelled; ___ of ___ days change tier; red days ___ → ___

## 81. The store's indexes and the first prune over an existing store (9 November 2026)

The first launch of the build with the index step makes four indexes on the store's file before the store opens
(`VitalsStoreIndexes`, the data review's D5; Roger, 9 November 2026: "清理旧记录加索引"): two on the event log, two on the raw
observations. Nothing migrates and no value changes; the schema stays 5.0.0. (This item first described a schema 6.0.0 migration,
which was replaced before any build shipped it.) The first settlement after it then prunes the superseded `engineRun` and
`dailyReport` rows (`SupersededEventPruneJob`, D3). The Mac checks both on committed stores; this item checks them on a real store
that has been through replays and upgrades. Going back stays possible: an older build opens the indexed store as before (it neither
uses nor removes the indexes) and imports this build's backups (`schemaVersion` 5).

Setup: the phone has the last 5.0.0 TestFlight build with at least two weeks of nights, ideally after one engine or Insights
update (so there are superseded rows). Export a backup first (Settings, Your data, Export all data) and keep the file; note the
diagnostics report's "Events by kind" (Settings, Your data, the diagnostics report): `engineRun` ___, `dailyReport` ___.
Install the new build over it, without deleting the app, the iPhone on a cable, Console filtered to `com.longroad.app`
(category `store`). Record:
- first launch after the update, from the tap to Home: ___ s; □ opens normally　□ hangs or shows an error (then the backup is
  the way back: delete the app, reinstall, import the file)
- Console at that launch: □ "Store indexes created: LR_EVENT_KIND_RECORDEDAT, LR_EVENT_KIND_CYCLEID,
  LR_OBSERVATION_KIND_EXTERNALID, LR_OBSERVATION_KIND_OBSERVEDAT in ___ ms"　□ "Store indexes: created …, missing … ; the next
  launch retries" (copy the line, and note whether the next launch logs "created" for the rest)
- the next launch logs no "Store indexes" line (once the four exist, nothing is written or logged): □ yes　□ no ___
- Home, the slope, the age line and the history (nights, the week's slope, the check-ins, the reports) as before: □ yes　□ no ___
- the widget keeps drawing through the update (no migration, so no placeholder): □ yes　□ shows its placeholder until ___
- after the first settlement on the new build (the next morning, or opening the app with an unsettled night), Console: "Superseded
  rows pruned: ___ engineRun, ___ dailyReport" (no line when nothing was superseded); the diagnostics report's counts afterwards:
  `engineRun` ___ (about one per night, plus the last week's extra copies), `dailyReport` ___
- yesterday's report and an older one (a day's detail in Notes) read as before the update, tier and wording: □ yes　□ no ___
- optional: export a backup again and import it after deleting the app: □ imports, with the same history　□ ___

## 82. The figure's daily age on Roger's own store (shadow, 10 November 2026)

Roger adopted the figure's daily age on 10 November 2026 (rule A of the
[design note](plans/2026-11-10-figure-daily-age-design.md): last night's heart and sleep and yesterday's steps, each against his
own normal; the best quarter of his own recent days a child's day, the hardest quarter an old-timer's day) and asked for a
real-data check on his own store before any UI. Nothing in the app shows it: from a build with the shadow on, each morning's
settlement records the level once (`figureAgeShadow` events), and `lr-inspect` section 17 replays the whole store through the same
rule (`Insights.DailyFigureAge`). This item is that check. Record levels, counts, dates and agreement only, never a heart-rate, HRV
or sleep value; the copied store and the report stay on the Mac and are deleted afterwards.

Steps (the store copy is item 0c's and `tools/README.md`'s "真实数据核对"):
1. Install a build of the branch being checked on the iPhone and sleep with the Watch as usual. The phone's own records start with
   the next morning's settlement; the replay covers every earlier night too. Two weeks of mornings is the note's first look
   (question 2: "revisit after two weeks on Roger's phone").
2. The iPhone on a cable to the Mac, unlocked, Developer Mode on; swipe Longroad out of the app switcher, so the copied `-wal` and
   the main file are one snapshot.
3. On the Mac, in the repository:

       tools/pull-device-store.sh
       swift run -c release lr-inspect <the directory it printed> > report.md
       sed -n '/^## 17\. /,$p' report.md

   Add `--sex male|female --age <years>` to the second line only if the report's header says the engine never ran on the phone.
4. Afterwards: `rm -rf <the directory it printed> report.md` (both hold health data).

Record:
- section 17's strip covers ___ days (to ___); levels: child ___, grown-up ___, old-timer ___, no level ___ (the lab: about
  24 / 48 / 28 in every age band)
- change rate ___% (the lab: about half the mornings); straight child ↔ old-timer jumps ___; longest run ___ days (___)
- how the levels were decided: ranked ___, fixed cut ___, overrides ___ (strain ___, feeling unwell ___, travel ___)
- the phone's records: ___ in the window; the replay differs on ___; each difference is a morning whose data changed later (late
  Watch data, a correction, an update): □ yes　□ no ___
- five mornings Roger remembers (after a night out, a short or late night, a lazy day, a good-sleep streak, a hard session): the
  level section 17 gives each ___, the part its table names (heart, sleep length, bedtime, steps) ___, and whether it feels right:
  □ yes　□ no ___
- if the cycle is recorded in Health: old-timer days on luteal days ___ of ___, on the other days ___ of ___
- Roger's call after two weeks: □ keep rule A　□ calmer (hysteresis, or 20 / 60 / 20; the note's question 2)　□ other ___

## 83. The figure's daily age on the phone: the picture, Notes and the preview (phase 2, 11 November 2026)

Phase 2 draws the morning's recorded level on Home and the widgets and says it under the reading "You today" (design note
`docs/plans/2026-11-10-figure-daily-age-design.md`; spec §10.2). Rewritten on 25 December 2026 with the names of D-UI-25: "Like a kid", "Your usual self", "Looking
old"; until then the screens said a child's, a grown-up's or an old-timer's day. Record levels and words only, never a heart-rate, HRV or sleep value.

Steps (a Beta or Internal build of the branch, on Roger's iPhone, after a morning's settlement):
1. Home: tap the person. The page "You today" opens, and its headline tells the same story as the drawing (why, and how you look: a kid, your usual self, or old).
2. On that page: the hours asleep beside the usual where sleep is the reason, the last seven days, and the numbers behind the fold. Days settled before this build show
   a level too once the page has been opened (written once, then fixed).
3. The Home Screen widget draws the same person (there a tap makes him move and says nothing: item 84). VoiceOver on the picture names the look.
4. Internal builds only: Settings → Scene & focus → "How you look (beta)": tap through the three. Home's figure and the widgets (after a moment) change; the
   readings keep the recorded level. Leave it on the last one overnight: the next morning it reads "Today" and the figure is the day's own again.
5. Turn "Show body age" off: the person still changes with the nights, and the reading "You today" stays. Turn it on again.
6. Before last night is in (at four in the morning, or right after waking, before the watch has synced) and on a day without the watch: Home and the Home Screen draw yesterday's
   person, and the page "You today" says nothing of an age (SceneEngine 3.16.0; until then a child stood there).
7. lr-inspect section 17 (item 82): the days the page backfilled show as b in the phone's line and are not compared.

Record:
- the picture, the page and Details' card agree: □ yes　□ no ___
- the reason reads true for the night Roger remembers: □ yes　□ no ___
- the week strip: ___ days with a level, ___ without; weekday letters under the heads: □ yes　□ no
- (Internal) the preview changes Home ___ and the widgets ___ (□ at once　□ within a minute　□ not), and is back to Today the next day: □ yes　□ no
- body age off: the person still follows the nights: □ yes　□ no ___
- before last night is in, the person is yesterday's: Home □ yes　□ no; the Home Screen □ yes　□ no; seen at ___

## 84. The picture alone and the living widget on the phone (D-UI-25 to D-UI-33, 26 to 28 December 2026)

What a stranger meets in the Beta build, and what has to be known before the videos are filmed (12 to 14 January 2027). Where they disagree, the
[plan of 26 December](plans/2026-12-26-picture-alone-and-living-widget.md) wins over [the coast's and the pages'](plans/2026-12-25-coast-and-pages.md), and that one over
[the clear first minute's](plans/2026-12-24-clear-first-minute.md). Do it once on a phone without Longroad (or after deleting it, with a backup exported first) and once on Roger's own
phone, updated over the build before. What each lane wants looked at in its own part stands in its note (`docs/handoffs/quiet-home.md`, `living-widget.md`, `soft-sky.md`, `coast-*.md`;
`docs/reviews/2026-12-25-clear-*.md`). Record words, dates and builds only, never a reading.

Build ___ (___.2)　iPhone ___　iOS ___　date ___

First launch:
- It opens on the sample: "One picture of how your body is doing", the stamp "Sample day", one day (a kid, a road downhill, sun), over the foot card "Tap the road, the sky
  or the person", and two buttons; nothing to choose, no Details, no Settings, no grabber: □ yes　□ no ___
- That line is read without help: □ yes　□ missed. It lies whole on the grass, beside the road and off the person: □ yes　□ no ___
- A tap on the road, the sky or the person opens that page with "Sample day" at its head; closed, the first screen is back, without the line: □ yes　□ no ___
- "Look around first": the same picture with the sample's own sentence ("Take a 25-min walk"), the mark of Details at the upper right, the grabber, and "Use my data" across the whole
  card. No permission sheet appears, not now and not at the next launch: □ yes　□ asked for ___
- "Use my data": one page, then Apple's Health sheet, and no other question. Home then says when the own picture comes, over the sample's picture and without a card; a tap on the
  picture opens the sample's pages, stamped: □ yes　□ no ___
- The first own picture takes the sample's place by itself, "Sample day" gives way to the date, and the words go: after ___ minutes　□ the next morning　□ no ___

Home on an ordinary day (D-UI-30):
- On it stand the date, the mark of Details at the upper right, the picture, the grabber and a pencil at the lower right; no headline, no button, no card: □ yes　□ also ___
- The date, the two marks and the grabber are found at once in the sun, at dusk (6 to 7 PM) and at night: □ yes　□ hard to see: ___
- Over the grabber "Tap the road, the sky or the person", for one day at most and until the picture has been touched once, and never again: □ yes　□ no ___
- One tap on the road opens Recovery, on the sun, the cloud or the rain Energy, on the person "You today"; a tap on the empty sky does nothing:
  □ yes　□ opens the wrong one: ___　□ slow　□ no ___
- On a morning without last night's sleep, a tap where the sun or the cloud would stand opens Energy, with "How do you feel?" on it: □ yes　□ not seen　□ no ___
- Details opens from its mark, from a tap on the grabber and from a pull up that begins on the road or on the grabber, and no page opens with it; the phone's own swipe at the lower edge
  does not get in the way: □ yes　□ no ___
- The pencil opens "How do you feel?": five faces and "Not feeling well today", nothing cut off at any text size. One touch on a face: its ring is seen, then the slip goes; opened again
  the same day, that face is ringed: □ yes　□ no ___
- At the largest text size (Settings > Accessibility > Display & Text Size), where Home has words (the sample, a focus session): they scroll under a finger, and a tap beside them on the
  sun or the cloud still opens Energy: □ yes　□ no ___
- VoiceOver: the picture is one element with three actions, "Recovery", "Energy" and "You today" (swipe up or down on it, then double-tap); each opens its page, and closing
  it comes back to the picture: □ yes　□ no ___
- The hill is one straight line from the left edge to the right edge of the picture: □ yes　□ no

Details:
- Its first line is the day's one sentence ("Take a 25-min walk"). On a day that asks for nothing (most days of somebody's first six weeks; later some days, and an evening after 8 PM
  without a bedtime) it is the headline of "You today": □ yes　□ no words at all　□ no ___
- The settings mark beside the close button opens Settings over it, and closing leads back to Details: □ yes　□ no ___
- "Focus timer" is the last row. While a session runs that row is gone, and every card is there as before it: □ yes　□ no ___
- The card "Put the picture on your Home Screen": its four steps are right on this iOS, word for word: □ yes　□ not seen　□ no, step ___
- A dashed road says why in Details and on the page: waiting until last night's sleep has come in, learning in the first weeks, and on a day that gets no reading what is
  missing (a trip, too few nights in the week, a night the watch hardly caught). The Lock Screen's one line says "Hill not set yet": □ yes　□ not seen: ___　□ no ___
- On a day that says "Take a 25-min walk", the Steps page says the same with the steps it adds, 100 for each minute ("That adds about 2,500 steps."), or that it
  reaches the goal: □ yes　□ not seen　□ no ___
- On a day drawn old for hard nights, "You today" says that a hard night can show for up to a week, and not that tomorrow starts fresh: □ yes　□ not seen　□ no ___
- "And your energy?" answered from the Energy page before last night's sleep has come in: Energy says the word of the answer in Details and on its page, and there when it was given:
  □ yes　□ not seen　□ no ___
- The words in Details, on the pages and on the Lock Screen are the same for the same reading: □ yes　□ differ: ___

The sky (D-UI-32; every build):
- Clear, cloudy and rainy are told apart at a glance, on Home and on the small widget: by day □ yes　□ no; between 6 and 7 PM □ yes　□ no; at night □ yes　□ no ___
- The sun's light comes and goes so slowly that one does not see it start, the clouds drift, and the rain falls without a flicker where one veil hands over to the next:
  □ yes　□ no ___
- At the head of the Energy page every piece stands over its own words, and on Details' cards it is clear on light and on dark paper: □ yes　□ no ___
- In one ink (a tinted Home Screen, the Lock Screen) it still reads as sun, cloud or rain: □ yes　□ no ___

The coast on Home and at the head of the pages (D-UI-27; every build since 28 December 2026):
- Behind the person lie a sea with a lighthouse, dunes and a path in the grass, the same art on Home and at the head of Recovery, Energy, "You today" and Steps:
  □ yes　□ no ___
- The ground goes back under the person as they walk: a planted foot keeps its place on the path. The kid: □ yes　□ slides; the grown-up: □ yes　□ slides; the old
  person: □ yes　□ slides ___
- They set off, stop or sit down, and the ground starts and stops with them (15 drawings a second there, 30 in the walk): □ yes　□ jerks when ___
- The nearer, the faster: the path with the step, the dunes slower, the sea hardly at all, and its horizon level on every road: □ yes　□ no ___
- Home left open for five minutes: no gap, no seam and no jump where a layer begins again: □ yes　□ no ___
- The line over the grabber, and Home's words where it has any, are read at once by day, half an hour after sunset and at night: □ yes　□ no, at ___
- Opening the app, and the first tap on the sun after it: the picture is there at once: □ yes　□ after ___ s
- A day without a recovery reading: the road pale, level and dashed; without an energy reading: the sea and its sky pale: □ yes　□ not seen　□ no ___
- Reduce Motion: the person, the ground and the sky all stand still: □ yes　□ no ___
- Home left open for ten minutes: the phone is no warmer than with another app: □ yes　□ no ___

The pages behind a touch (D-UI-28):
- Each opens with the part that was touched, close up, one sentence, at most one short line and a blue box with what to do today. No ms, no bpm, no per cent and no range
  before "See the numbers": □ yes　□ also ___
- "See the numbers" is closed every time a page opens; behind it the numbers, the ranges and the charts are all there: □ yes　□ no ___
- The blue box never asks for more than the first line of Details does on the same day: □ yes　□ no ___
- Somebody who has never seen the page says in their own words what the sentence means and what they would do today: □ yes　□ stumbled over ___
- Over the sky of the Energy page every stretch of the day has its words whole and beside its own part of the sky: □ yes　□ cut off or on each other: ___

Body age:
- One number, open at once, with the years younger or older than the real age beside it, on the card in Details and on its page; on the page one quiet line says that it
  moves over months and the picture shows last night: □ yes　□ no ___
- Without a recent cardio fitness reading (28 days with AgeEngine 3.7.1, 90 with 3.8.0), or with fewer than 7 scored nights: no number, and the line says what is
  missing: □ yes　□ not seen

The widget "Hillside Walker" (D-UI-31; small and medium, added from the gallery). Look at it first: nobody has seen it on a phone, and the first video hangs on it:
- No word, no number and no button on it, by day, at night and after a touch: □ yes　□ also ___
- He walks, stops and sets off smoothly: no flicker, no black, no box, no second person: □ yes　□ no ___
- On a road that climbs, and best on the steepest, he is there and moves, his face is straight, also when he sits, and his soles lie on the road: □ yes　□ no ___. If not: Internal, Settings >
  "Widget clip (beta)" > "Slanted on a hill, as before": □ now he is there, slanted　□ no change ___
- A touch on him as he walks: three pencil strokes stand over his head in the same moment, and he walks on: □ yes　□ after ___ s　□ he is gone for a moment　□ the app opens　□ no ___
- A second or two later he turns his head, looks at you and does something. Ten touches, a minute apart: the soonest after ___ s, the latest after ___ s, not at all ___ times (Internal: Settings > "Widget start times (beta)" has the
  latest tap)
- Four touches in a row as he walks are all answered, each with something else: he waves, laughs, does his trick (the kid jumps for joy, the grown-up dances, the old person bows), and
  the last says enough. After a minute of peace he greets you with another one than the time before (a wave, a laugh, a wave, his trick, and round again): □ yes　□ no ___
- A touch beside him, on the hill or in the sky, opens plain Home: □ yes　□ no ___
- The person, the road and the sky are Home's: □ yes　□ differ: ___
- By day he walks also when the phone's owner sits, and now and then he does something by himself: □ yes　□ no ___
- At 8 PM he sits down, at night he sleeps with shut eyes, and in the morning he is up again: □ yes　□ no ___
- Small and medium on one page at the same time: both keep moving: □ yes　□ no ___
- On a tinted and on a clear Home Screen he can be made out, and he moves: □ yes　□ no ___
- Reduce Motion, the Always-On display, or "Moving widget" off in Settings: a still picture; with the first and the last a tap on him opens the app. Low Power Mode and StandBy: he
  keeps moving (Roger's decision W-3): □ yes　□ no ___
- Before the first own picture he sits by a pale, level road, and a tap on him opens the app: □ yes　□ not seen　□ no ___
- VoiceOver: one element, which says the day in words: □ yes　□ no ___
- Over ___ days never black and never empty: □ yes　□ no ___. Settings → Battery after three days: Longroad ___ %

A focus session (plan of 24 December, 3.10 (i) and (j), 3.12 (g)):
- One tap on "Focus timer" closes Details and starts it. VoiceOver says the minutes with the row: □ yes　□ no ___
- The headline on Home names the end ("Focus until about 10:20 AM") and what comes then ("Then walk 10 min"); the page fills in the foot card, over "End focus"; nothing stands over the
  person: □ yes　□ no ___
- That end is 50, 40, 30 or 25 minutes away from the best kind of day to the hardest (or the time set in Settings, or what the personal experiment has settled), to the nearest five
  minutes, every time, also with "Personal experiment" on; the stretches after the first walk may be longer or shorter: □ yes　□ no ___
- On a walk the line under it is "Then back to it"; on the last walk before three hours, where the session ends (with 40 and 5 minutes: from 2 h 55 min on), there is none:
  □ yes　□ not seen　□ no ___
- The first session offers a reminder, and only a touch on it brings the notification sheet: □ yes　□ asked by itself　□ no ___
- With notifications off for Longroad in the system settings and Longroad new again (Delete All Data; the system keeps the refusal): "Remind me then" opens Longroad's page
  there. Turned on, and back in the app, the line is gone and the walk is announced; not turned on, the line is still there: □ yes　□ not tried　□ no ___
- After the end the words and the card go, and the picture stands alone again: □ yes　□ no ___
- "How do you feel?", the ratings and the Live Activity show five faces, not the hikers with a pack: □ yes　□ no ___

Ten seconds with someone who has never seen it (the plan of 24 December, 1.2): people asked ___, passed ___ on the first screen, ___ on Home; touched him on the widget without being told
___; the words they used: ___
