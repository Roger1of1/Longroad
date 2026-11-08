import Foundation
import ModelEngine
import os
import Storage
import VitalsCore

/// 驱动 `ModelEngine` 的服务：从存储建行 → 决定重放还是推进 → 落事件 → 存快照（规格 11.2 的 Feature Store → ModelEngine 一段）。
///
/// # 行与下标（Task 14 风险闸的调用约定，逐字遵守）
///
/// 每次运行都从库里**第一个**周期建到目标周期，缺失周期用占位行补齐，`advance` 的 `t` 是绝对下标。快照里
/// `lastDayIndex` / `firstScoredDay` / `relabels` 的键 / `lastCalibrationDay` / `lastRedDay` / `alarmDay` /
/// `swc.lastRecomputeDay` 全是绝对周期序号——任何窗口式切片（「最近 60 行 + 新增」）都会让行为层永久屏蔽、
/// 红色永不确认、改标失效。代价可忽略：行是内存值，一年 365 行，读库四次范围 / 批量查询。
///
/// # 增量还是重放
///
/// 增量路径要**同时**满足四个前置条件，任一不满足就全量重放（`EngineReplayReason` 记下是哪一条）：
/// (i) `rows[snapshot.lastDayIndex].cycleID == snapshot.lastCycleID`（回填插入了更早周期就错位）；
/// (ii) 目标下标 > `lastDayIndex`（同日重跑：临时→正式、修正、I1）；
/// (iii) `rows[0...lastDayIndex]` 内容与上次一致——由调用方在目标之前的周期的记录 `.replaced`
///       （上一周期闭合、回看窗内别的睡眠被编辑）或 Apple 日聚合有新内容时传 `forceReplay`（承接清单 I1）；
///       目标自己的记录变了不必 `forceReplay`：目标没处理过就是增量，处理过由 (ii) 兜住。Since 30 October 2026 the service
///       also checks it itself, so a lost signal no longer lets the increment advance over changed rows (see "The snapshot's
///       digest of the processed rows" below);
/// (iv) app 当前 `UserProfile` 与 `snapshot.profile` 相等（R-14-2：周期长度 28 → 30 改变状态布局，别处没有任何降级信号）；
/// (iv′) 服务的 `seed` 与 `snapshot.seed` 相等（阶段 4 收口：导入备份会把装机种子换回原装机的，导入前就在跑的旧引擎可能事后写回旧种子的
///       快照；`advance` 从快照里取种子，不比对就一直按旧种子推进）；
/// (v) 已处理过的行上的硬件更换标记与 `snapshot.hardwareChangeDays` 相同（阶段 4 Task 4，见「硬件更换」）；
/// (vi) 这次的假日表与上次运行用的相同（阶段 4 收口 R4-C-1，见「公共假日」）。
/// 另外 `engineVersion != ModelEngine.version`、没有快照、快照解不开也重放。多天推进：`for t in (lastDayIndex+1)...target`。
///
/// # 事件（R-17-2、契约修订第 7 条；阶段 4 收口修订）
///
/// - `engineRun`：detail = `DailyEngineOutput` 的 JSON。重放时只为 dayIndex ≥ 上次 `lastDayIndex` 的天写，
///   **加上目标周期那一天**（同日重跑要留下当时的统计量）；正常日更两者集合相同，不多写。
///   **语义性全量重放例外**（`EngineReplayReason.rewritesAllEngineRuns`：引擎版本、档案、种子、换设备日期、假日表变了）：为**全部天**
///   重写 engineRun。口径变了，更早的天按新口径的输出也变了；只写新天会让它们「最新的 engineRun」停在旧口径——实验周分析
///  （`ExperimentAnalysisJob`）与急性事件分段（`NotificationCoordinator`）都按周期取 recordedAt 最新的一条。只重写 engineRun：
///   finding 与 degraded 仍按下面的 R-17-2 集合写（旧天的发现不重写、不重推；降级是当时的事实），唯一例外是补登过去的换设备日期
///   让旧天新得的 `engine.hardwareChange`（去重后补落，见「硬件更换」）。事件量 = 行数（三年约 1,100 条），
///   与其余事件同一次 `appendEvents`（一次 save）。
/// - `finding`：每条 `LongTermFinding` / `BehaviorFinding` 一条（`EngineFindingEvent`，带发现所在周期的开始时刻 `cycleStart`）。
///   按 (周期, 层, 特征键, 内容) 去重（阶段 5 C 线，裁定 R-P5-C3，`EngineFindingSlot`）：R-17-2 集合里已经记过的行（上次的最后一行、
///   同日重跑的目标）重算出**内容相同**的发现不再落——原先每次重放都重记一条，副本以新的 recordedAt 把旧发现带进下一周的周报候选窗。
///   内容变了（上次最后一行的白天字段今天才齐，长期层 walkingSpeed / vo2Max 的精化）照落：不照搬降级的「留第一条」，那会丢掉只有
///   第二版才过 MDC / MCID 门的发现。行下标不进比较（回填插入更早周期后整体平移）。读已记的发现失败只记日志、照落（多一条无害）。
/// - `degraded`：`DailyEngineOutput.degradations` 逐条，以及同一集合的行里 recovery.sleepID ≠ 主睡眠 sleepID 的周期（R-17-4）。
///   按 (周期, key) 去重（阶段 4b 收口尾项）：这个周期已有同 key 的 degraded 就不再落。R-17-2 的集合里有已经记过的行——重放时上次的
///   最后一行（它的白天字段今天才齐，要重算）、同日重跑的目标——原先它们的降级每次重记一遍，Mac 报告的降级直方图、调试页的最近事件
///   与「事件」一栏的 degraded 计数都按条数算，同一件事记成两三条。降级是当时的事实：重算后多出来的新 key 照落，重算后不再出现的 key
///   旧的那条留着。与「硬件更换」的补落同一种去重。这几个周期记过的读库失败只记日志、照落（多一条诊断无害，漏一条事实不行）。
/// - `engineReplay`：每次全量重放（或从检查点续跑）一条摘要（`EngineReplayEvent`），记在目标周期名下。
/// - `discountReselection`（ModelEngine 2.6.0）：δ_level 第 12 周重选的结果（detail = `DiscountReselection`），记在选定日的周期名下。
///   这次算过的天里有选定日、且库里没有内容相同的一条才落（见「δ_level 重选」）。
/// - `bandUncertainty` (RD-1, 2 November 2026; shadow only): for the target day, when it has a band position, the band decision's
///   uncertainty (`ModelEngine.SWCBandUncertainty.Shadow`: the statistics of its two windows and P(below / within / above), with
///   and without the tier's hysteresis), computed from this run's rows, the overrides `SWCBand.step` was given and the `SWCState`
///   before and after the day (the snapshot before the target's `advance`; on a full replay, the captured snapshot of the day
///   before). Written with the target's `engineRun`, so the two share their `recordedAt`, and only when that `engineRun` is
///   written. Nothing that draws reads it: the issued-readiness record (EV-1) copies the one of the run behind its engine facts,
///   and lr-inspect scores it. It is not a `DailyEngineOutput` field, so no engine output, version or fingerprint changes.
/// 同一次运行的全部事件共用一个 `recordedAt`（注入的时钟），一次 `appendEvents`；先写事件再存快照——
/// 快照没存成会在下次重放里把事件再写一遍（可去重），事件没写成而快照存了就永远丢了那几天。
///
/// **导入去重（阶段 3 Task 11，承接清单第一节第 2 条）**：换机恢复备份后库里有全部历史事件但没有快照，首次运行走
/// `noSnapshot` 全量重放；若照 R-17-2 为每一天都写 engineRun / finding / degraded，变化收件箱里每条 finding 就出现两次。
/// 所以 `noSnapshot` 时先取 `store.cycleIDs(withEventKind: "engineRun")`，这些周期的三种每日事件不再写（含目标周期——
/// 它的事件也在备份里），`engineReplay` 摘要照写并带 `skippedEventCycles`。其它重放理由不去重：快照在，finding / degraded 按 R-17-2
/// 只写新天；语义性重放多写的只是 engineRun，消费方按周期取最新一条，不会重复。
/// 引擎的降级逐条原样落事件：`.missing` 的收窄（只对打分夜的夜间五键发，未打分或占位夜发一条 `night.unscored`）在引擎里一处完成。
///
/// # 从检查点续跑（审查第三步 S1 第 1 条）
///
/// WHOOP 模型下每天早上 N−1 闭合（`.replaced`）与它的 Apple 日聚合首次落库都会让编排器 `forceReplay`，原来每天都从第 0 行
/// 全量重放（三年数据 release 约 1.4 s，随天数平方增长；续跑后约 0.13 s，其中约 0.125 s 是读库建行，引擎只占几毫秒）。
/// 而 `advance(t)` 按构造只读 `rows[0...t]`：最早变化的行 c 之前的状态必与上次相同。所以 `forceReplay` 或「目标已处理」时，若调用方给了 `earliestChange`（这次触发里最早变化的时刻），就找一份检查点
/// （`EngineCheckpoint`，`"_checkpoint.<下标>"` 行，保留哪些下标见 `EngineCheckpointPolicy`）从它的下一行逐日推进到目标：
/// - c = 当前行里最后一个 `cycleStart ≤ earliestChange` 的下标（变化所在的行；早于第 0 行时 c = −1）；
/// - 候选 = 下标 ≤ min(c − 1, 目标 − 1, 上次 `lastDayIndex` − 1) 的检查点，从最晚的起逐个核对：行的 `engineVersion` 与快照的
///   `engineVersion` 都 = 当前版本，快照的档案、种子、锚点、校准预算与本次全量重放会用的相同，`rows[k].cycleID == lastCycleID`
///   （与增量前置条件 (i) 同一套），且 `rows[0...k]` 的 `FeatureRowDigest` 与检查点记下的相同——摘要让「检查点还能不能用」
///   不依赖 `earliestChange` 算得准不准（它只决定从哪份起试）；
/// - 第一份全对上的就是起点；一份都没有、或 `earliestChange` 为 nil（导入、完全拿不准），走原来的全量重放。
/// 上界取 `lastDayIndex − 1` 是为了事件：续跑要算出 R-17-2 事件集合 {≥ 上次 lastDayIndex} ∪ {目标} 的每一天，与全量重放写出的
/// 事件逐条相同。档案、版本变了或快照解不开时根本走不到这里（那几条判定在 `forceReplay` 之前）；锚点变了检查点的锚点对不上。
/// 续跑的结果（快照、逐日输出、事件）与全量重放逐位相同，`engineReplay` 摘要照写，`resumedFromCheckpoint` = 检查点的下标。
///
/// 检查点只在**纯**的运行里顺路记下（全量重放、续跑；增量路径不记，理由见 `EngineCheckpoint`），记在循环经过的保留下标上、
/// 不额外计算；运行结束后这一组行整体换成：起点及更早的旧检查点（仍在保留集里的）+ 本次记下的。`updatedAt` = 该行的周期开始时刻。
/// 检查点落盘失败只记日志（丢了只是下次多算）。
///
/// # 校准备忘（审查第三步 S1 第 2 条）
///
/// `CalibrationMemo` 存在 `"_calibrationMemo"` 一行（`CalibrationMemoStore`，`updatedAt = .distantPast`，条目上限 256）。每次运行前读、
/// 以 `memo: &memo` 传给引擎、运行后内容变了才写回；结果与不带备忘逐位相同，全量重放里历史不变的旧校准全部直接命中。
///
/// # Inputs between runs (30 October 2026)
///
/// A run used to read and decode every cycle, sleep, recovery and Apple daily (about 0.125 s of a 0.13 s run on three years,
/// "从检查点续跑" above). The service now keeps the decoded records of its last read with the store's `observationRevision`
/// (`VitalsStore`: it moves on every write that can change those four reads, the import and both deletions included) and reads
/// again only when the revision has moved (`loadInputs`), so a run with nothing new decodes nothing. The records are values and the
/// rows are built from them as before, so the results are the same; the instance keeps them while it lives (it is rebuilt with
/// the profile).
///
/// # 串行（首次启动回填接入时加）
///
/// 引擎有两个调用方：结算编排器（它自己的在飞合并保证结算之间不交错）与首次启动回填完成时的全量重放（`BackfillService`）。
/// 一次运行在 actor 内有多处挂起点（读库、落事件、存快照），两次运行交错会让后到的一次读到先到的一次存之前的快照、
/// 按旧快照推进或重放，最后晚存的旧状态覆盖新的——所以 `run` 按到达顺序排队，前一次跑完（或抛错）再开始下一次。
/// 排队只改变时序，不改变任何一次运行的结果；抛错照样交回调用方，不影响队里后面的运行。
///
/// # 快照
///
/// `_snapshot` 一行，`payload` = `EngineSnapshot` 的 JSON（`.sortedKeys`），`at` = 目标周期的开始时刻。
/// Since 30 October 2026 the payload is a `StoredEngineSnapshot`: the same JSON plus the key `_observationsDigest` (below).
///
/// # The snapshot's digest of the processed rows (30 October 2026)
///
/// Precondition (iii) rested on the caller's one-shot signal (`SettlementCoordinator`'s `IngestChanges`), which lives only between
/// the ingest and the run: a process that dies in between, or a settlement that throws after the cycle page was saved (a WHOOP
/// transient error on the sleeps call), leaves the next trigger with `.unchanged` records, and the increment advanced over rows
/// whose observations had changed, so it no longer equalled a full replay. Now every run stores, with its snapshot, the
/// `FeatureRowDigest` of the **unlabeled** rows `rows[0...target]` (`observationsDigest`: the observations, before
/// `ContextLabelSequencer`), and before advancing compares it with the digest of the current unlabeled rows up to the
/// snapshot's `lastDayIndex`. A difference is treated like a reported change of unknown place: resume from the latest checkpoint
/// whose own digest (`EngineCheckpoint.rowsDigest`, labels included) still matches the current rows, or replay in full when none
/// does (reason `processedRowsChanged`, events as for `forced`). The result equals a full replay without the signal.
///
/// Labels stay out of this digest on purpose: what moves them without moving an observation has its own check above it (unwell
/// tags, the anchored cycle model, the holiday table, hardware changes) or, for the legacy menstrual anchor, a documented choice to
/// advance only (defect 10, "月经周期" below); a labelled digest would turn every new period start into a full replay. A snapshot
/// without a digest (written before 30 October 2026) is checked the same way once, from the checkpoints, rather than trusted: a
/// digest written after an unchecked advance would vouch for a state it never checked. That first run resumes from the newest
/// checkpoint (a few days back on the daily path), and from then on every snapshot carries a digest.
///
/// # 月经周期（阶段 3 Task 2；阶段 7 Task 12 改为周期模型与锚点续跑，裁定 R-P7-21、R-P7-M6）
///
/// 每次运行在建行前调 `cycleProvider`（组合根给女性且有经期记录的档案注入：HealthKit 全部历史的经期起点 + 档案周期长 + 生殖健康区间的读数，
/// `CycleModel`；旧的 `anchorProvider` 给的 `MenstrualAnchor` 按 `CycleModel(legacy:)` 收进来）。周期模型按引擎外壳的相位规则
///（`engine.menstrual.phaseRule`）进标签序列器（LUTEAL）与快照：旧规则写 `snapshot.anchor`（`legacyAnchor`），锚定规则写 `snapshot.cycleModel`。
///
/// **锚点变化从检查点续跑**（锚定相位规则，`engine.menstrual.phaseRule == .anchoredCycle`；缺陷 10：之前是「写进快照、只推进新行」，
/// 晚登记月经的女性增量 ≠ 全量——旧规则（T12 未采纳时的生产）仍是这样，检查点照旧要求锚点相等）：模型与快照里的不同时，
/// 最早受影响的夜 d = 两者最早不同的输入日（`CycleModel.earliestDifference`：只在一边出现的最早起点或区间开始；档案周期长或读没读到区间不同则从头）
/// 所在的第一行（`earliestAffectedDay`）。相位只看不晚于当夜的起点与区间（as-of，R-P7-M1），所以 d 之前的每一夜两边的输入逐位相同。
/// - d 落在已处理过的行里（≤ 上次的 `lastDayIndex`）→ 与观测变化的最早行（`earliestChange` 所在的行）取小，按「从检查点续跑」一节选
///   ≤ 它的最近检查点续跑，没有就全量重放；理由记 `menstrualAnchorChanged`，为重算过的每一天重写 engineRun（旧天的 LUTEAL 与数值变了）；
/// - d 在未处理的新行上（当天登记、按时开始）或没有 d → 新模型写进快照、照常增量推进（与全量重放逐位相同）。
/// 检查点的核对里「锚点相等」改为「检查点的模型与新模型在它处理过的夜上没有不同的输入」（`earliestAffectedDay(…) == nil`）。
/// 这个机制对任何「会改动已处理过的夜的输入」通用（阶段 7 Task 15 的用户标签复用）：算出最早受影响的行，并进 `changeRow` 取小，
/// 检查点按「不晚于它」挑、按输入是否一致核对。
///
/// 读取失败（锁屏时 HealthKit 读不到最常见）只记日志、**沿用快照里上次运行用的模型**，不让引擎停摆；没有快照、快照解不开或档案已变时才按无模型运行
///（不打 LUTEAL）。「读不到」不是「没有模型」（跨组核验第 3 条）：按无模型跑会让快照与检查点全部对不上而整段重放，解锁后读到又对不上，再重放一次。
///
/// # 时钟拨动与身体不适（阶段 7 Task 15，裁定 R-P7-24、R-P7-25；执行口径 R-P7-H8）
///
/// 标签序列器按 `labels`（缺省 `LabelSettings.production`）打 CLOCK_SHIFT（只看周期的时区偏移，与 TRAVEL 同一类输入）与 FEELING_UNWELL。
/// 身体不适的标签每次运行建行前读一次（`UserStateTagSources.all`：用户标的 + 导入 journal 里「生病」答「是」的周期），进行中的标签按
/// 本次运行的时刻收（`today` = `now()`；已处理过的夜都不晚于上次运行，收口只会延到新行上）。ALTITUDE 没有采纳（留出不过），这里不打。
/// **标签改了（补标过去、改结束日、删掉）**：上次运行用的标签存在 `"_userStateTags"` 一行（`updatedAt = .distantPast`）；这次读到的不同时，
/// 用旧标签再贴一遍，第一行标签不同的行就是最早受影响的行，照「月经周期」一节并进 `changeRow`、从不晚于它的检查点续跑（理由
/// `userStateTagsChanged`，为重算过的每一天重写 engineRun）；只影响未处理新行的改动照常增量推进。行摘要覆盖标签，检查点的核对照旧兜着。
/// 读标签失败沿用上次用的（只记日志）；那一行写失败只记日志——下次运行按旧标签比，最坏多续跑一次。
///
/// # 跨源静息心率一致性（阶段 4 Task 6；阶段 7 Task 5 改为个人偏移，裁定 R-P7-22）
///
/// 每次运行在引擎算完之后、落事件之前，用到目标为止的全部行与库里的 Apple 日聚合算一次 `CrossSourceRHRCheck.status`
/// （换设备行是重起点：D_d 的窗不跨它、从它起重学，裁定 R4-C-2 与 R-P7-22；无状态纯函数，从全部 D_d 算，几十到上千天的数据
/// 微秒级；不进引擎、不影响快照与检查点），`latestCrossSourceStatus()` 读它
/// （本实例还没跑过时回退到库里最近一条事件的状态——进程重启后到下一次运行之间抑制状态不丢）。
/// `crossSourceRHR` 事件（`detail` = `CrossSourceRHRStatus`，记在目标周期名下、与其余事件同一个 `recordedAt`、同一批写入）
/// 只在两种时候落：状态翻转（`state.kind` 或 `unusualOffset` 与库里最近一条这种事件不同），或本次运行时刻所在的 ISO 周（`WeekIndex`，按目标周期的
/// 时区）与那条事件的不同（规格 4.4「每周」的审计痕迹）；库里还没有这种事件也落。上一条从事件表读，不存内存——进程重启、
/// 换一个服务实例都按同一份历史判定。读不到或解不开上一条按「没有」处理（多落一条审计，不因它让引擎运行失败）。
///
/// # 公共假日（阶段 4 Task 3）
///
/// 每次运行建行前调 `holidays`（组合根注入 `HolidayRegion.calendar(settings:locale:)`：居住地的假日表，CN / GB / JP 内置静态表、
/// US 按规则生成；默认只判星期）。
/// 同一张表进建行（`FeatureRow.isWorkday`，规格 5.1 工作日二值项）与标签序列器（WEEKEND ⇔ 夜锚点日的次日休息，规格 5.2）。
/// **换表即全量重放**（裁定 R4-C-1，与换设备日期同口径）：每次运行后把用的表的身份（`HolidayTableIdentity`：区域 + 覆盖年份 +
/// 休息日与调休日的摘要）存进 `"_holidayTable"` 一行（`updatedAt = .distantPast`），下一次运行
/// 比对，不同（设置页改了居住地、发版更新了 `Holidays.json`）→ 直接全量重放（`holidayTableChanged`），不试检查点、整组检查点
/// 随之换掉——原先增量路径只让新行用新表，已处理过的行的 WEEKEND 与工作日二值项停在旧表上。没有这一行（这一版之前的库）按「不同」
/// 处理，重放一次；解不开同样。身份行写在快照之后、写失败只记日志（下次运行再重放一次，不会错）。行里的 `isWorkday` 与标签也进
/// `FeatureRowDigest`：检查点的核对照旧兜着。
/// 表不覆盖本次写了事件的行的年份（或 12 月起不覆盖次年）时落 `holiday.yearNotCovered`（reason `"<区域>:<年>"`），
/// 每个 (区域, 年) 一条：先比 `latestDegradationReason`，不同再整查这个 key 记过的 reason（一次运行落多条时它们共用 recordedAt，
/// 「最近一条」不唯一）。这笔账读库失败只记日志，不挡引擎。
///
/// # 硬件更换（阶段 4 Task 4）
///
/// 每次运行建行前调 `hardwareChanges`（组合根注入 `ProfileSettings.whoopHardwareChanges`：用户登记的 WHOOP 更换时刻；默认空），
/// 并上库里 Apple 夜合成出来的换表时刻（车道 I，`AppleNightAssembler.deviceChanges`；没有 Apple 夜时为空），
/// `FeatureRowBuilder` 把每个时刻之后的第一行标为 `hardwareChanged`，引擎据此放宽过程噪声、重置检测器（规格 5.7，ModelEngine 2.5.0）。
/// 换设备日期是**档案级**输入，与 `UserProfile` 同等对待：已处理过的行 `rows[0...lastDayIndex]` 上的标记与快照记下的
/// `hardwareChangeDays` 不同（设置页改了日期、删了一条、补登一条过去的）→ 直接全量重放（`hardwareChangesChanged`），不试检查点，
/// 整组检查点随之换掉；标记落在未处理的新行上（登记的是今天或将来）不算变化，增量照常推进。检查点的核对同样比这一项
/// （行摘要 v3 也覆盖 `hardwareChanged`）。时刻是输入、不读时钟：同一组时刻与同一份库，全量重放与逐日推进逐位相同。
/// 补登的是**过去**的日期时，更换行是已处理过的旧天：语义性全量重放为它重写了 engineRun（输出带 `engine.hardwareChange`），
/// 而 degraded 只按 R-17-2 的新天集合写——于是这一天的降级事件额外补落一条（阶段 4 收口遗留项）：只看旧天输出里的这一个 key，
/// 库里这个周期已有同 key 的 degraded 就不落（去重同「公共假日」）。删掉或改掉一条登记时，旧的那条降级留着（降级是当时的事实）。
///
/// # δ_level 重选（阶段 4 Task 5）
///
/// 引擎在首个打分日 + 84 天那天把 `DailyEngineOutput.discountReselection` 置上（一次；冷启动重置后再一次）。它是诊断事件，
/// 不按 R-17-2 的「新天」集合写，而按内容去重：这次逐日算过的输出里每个非 nil 的结果，与库里已记的 `discountReselection`
/// 逐条比，都不同才落。于是日常增量走到选定日落一条；强制重放、续跑、导入后的 `noSnapshot` 重放重算出同一结果不再落；
/// 引擎版本或档案变了、重放选出不同结果时补落一条——包括升级到 2.6.0 时已过第 12 周的用户（升级那次全量重放落第一条）。
/// 读已记事件失败只记日志、照落（重复一条无害，消费方取最新；漏掉则要等下次全量重放）。
public actor EngineService: EngineRunning {

    public static let engineRunEventKind = "engineRun"
    public static let findingEventKind = "finding"
    public static let replayEventKind = "engineReplay"
    public static let discountReselectionEventKind = "discountReselection"
    /// RD-1's band shadow of the target day (type doc, "事件"); detail = `SWCBandUncertainty.Shadow` JSON (`.sortedKeys`).
    public static let bandUncertaintyEventKind = "bandUncertainty"
    /// 上次运行用的假日表身份（`HolidayTableIdentity` 的 JSON，`.sortedKeys`）所在的状态行（类型注释「公共假日」）。
    /// 下划线开头，不与 `FeatureKey.rawValue` 撞名；`updatedAt = .distantPast`，不是周期状态。
    public static let holidayTableFeatureKey = "_holidayTable"
    /// 身份行布局的版本（写进行的 `engineVersion`）。不等按「没有这一行」处理（全量重放一次）。
    static let holidayTableLayoutVersion = "holiday-table-1"
    /// 上次运行用的身体不适标签（`[UserStateTag]` 的 JSON，`.sortedKeys`，按 (开始日, id) 升序）所在的状态行（类型注释「时钟拨动与身体不适」）。
    public static let userStateTagsFeatureKey = "_userStateTags"
    /// 这一行布局的版本。不等或没有这一行按「上次没有标签」处理。
    static let userStateTagsLayoutVersion = "user-state-tags-1"

    /// 读取月经锚点的闭包（阶段 3 Task 2 的旧接口，按 `CycleModel(legacy:)` 收进来）；nil = 该档案没有锚点（男性、或无经期记录）。
    public typealias AnchorProvider = @Sendable () async throws -> MenstrualAnchor?
    /// 读取月经周期模型的闭包（阶段 7 Task 12）；nil = 该档案没有经期记录（男性、或无记录）。
    public typealias CycleProvider = @Sendable () async throws -> CycleModel?

    private let store: VitalsStore
    private let profile: UserProfile
    private let seed: UInt64
    private let now: @Sendable () -> Date
    private let engine: any EngineDriving
    private let cycleProvider: CycleProvider?
    private let holidays: @Sendable () -> HolidayCalendar
    private let hardwareChanges: @Sendable () -> [Date]
    private let labelSettings: LabelSettings
    private let logger = Logger(subsystem: "com.longroad.app", category: "engine")
    /// 串行队列的队尾：最后到达的那次运行（跑完或抛错都算结束）。下一次运行先等它。
    private var runQueueTail: Task<Void, Never>?
    /// 最近一次运行（本实例、成功落库的）算出的跨源一致性状态；还没跑过为 nil（类型注释「跨源静息心率一致性」）。
    private var crossSourceStatus: CrossSourceRHRStatus?
    /// 最近一次运行（本实例、成功落库的）快照里的改标；还没跑过为 nil（`currentRelabels()` 回退读库）。
    private var relabels: [Int: ContextLabel]?
    /// 最近一次运行（本实例、成功落库的）快照里的首个打分日；与 `relabels` 同时写，`relabels != nil` 即本实例跑过
    ///（`firstScoredDayIndex()` 据此决定用它还是回退读库）。
    private var runFirstScoredDay: Int?
    /// The store's raw observations as last read, with the store's `observationRevision` at that read (type doc, "Inputs between
    /// runs"); nil until the first run.
    private var inputsCache: (revision: UInt64, inputs: Inputs)?
    /// How many times `loadInputs` read the store (tests: a run with nothing new reads nothing).
    private(set) var inputsReads = 0

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    /// - `profile`：app 当前档案；与快照里的不等即全量重放（前置条件 iv）。
    /// - `seed`：引擎内一切随机性的种子（AR(1) 校准）；`replay` 用它，`advance` 从快照里取（R-10-2）。与快照里的不等即全量重放（前置条件 iv′）。
    /// - `now`：事件 `recordedAt` 的时钟；库代码不读系统时钟。
    /// - `engine`：生产用默认的 `EngineRunnerDriver()`，测试注入假引擎。
    /// - `anchorProvider` / `cycleProvider`：月经周期来源（见类型注释「月经周期」）；两个都给时用 `cycleProvider`；默认都 nil。
    /// - `holidays`：居住地假日表（见类型注释「公共假日」）；默认只判星期（`.weekdayOnly`，与 ModelEngine 2.3.0 同口径）。
    /// - `hardwareChanges`：用户登记的 WHOOP 硬件更换时刻（见类型注释「硬件更换」）；默认空（没有更换行，与 ModelEngine 2.4.0 同口径）。
    /// - `labels`：阶段 7 Task 15 的标签打不打（见类型注释「时钟拨动与身体不适」）；默认生产。ALTITUDE 不在这里打（没有采纳）。
    public init(
        store: VitalsStore, profile: UserProfile, seed: UInt64,
        now: @escaping @Sendable () -> Date,
        engine: any EngineDriving = EngineRunnerDriver(),
        anchorProvider: AnchorProvider? = nil,
        cycleProvider: CycleProvider? = nil,
        holidays: @escaping @Sendable () -> HolidayCalendar = { .weekdayOnly },
        hardwareChanges: @escaping @Sendable () -> [Date] = { [] },
        labels: LabelSettings = .production
    ) {
        self.store = store
        self.profile = profile
        self.seed = seed
        self.now = now
        self.engine = engine
        self.cycleProvider = cycleProvider ?? anchorProvider.map { provider in
            { @Sendable in try await provider().map(CycleModel.init(legacy:)) }
        }
        self.holidays = holidays
        self.hardwareChanges = hardwareChanges
        self.labelSettings = labels
    }

    /// 增量或全量：见类型注释。返回目标周期当天的输出；目标周期不在库里返回 nil（不调引擎、不写任何东西）。
    /// 不带 `earliestChange`：`forceReplay` 与「目标已处理」一律全量重放（导入之后的约定调用就是这一个）。
    public func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? {
        try await run(upTo: cycleID, forceReplay: forceReplay, earliestChange: nil)
    }

    /// 同上；`earliestChange` 非 nil 时 `forceReplay` / 「目标已处理」先试从检查点续跑（类型注释「从检查点续跑」）。
    /// 运行按到达顺序串行（类型注释「串行」）。
    public func run(upTo cycleID: CycleID, forceReplay: Bool, earliestChange: Date?) async throws -> DailyEngineOutput? {
        let previous = runQueueTail
        let task = Task<DailyEngineOutput?, any Error> {
            await previous?.value
            return try await self.runSerially(upTo: cycleID, forceReplay: forceReplay, earliestChange: earliestChange)
        }
        runQueueTail = Task { _ = try? await task.value }
        return try await task.value
    }

    /// 一次运行的本体；只经 `run` 排队进来。Signposts (research BG-1, `IngestionSignposts.engine`): `engineRun` around the whole
    /// run, `engineInputs` around the store read, one of `engineReplay` / `engineResume` / `engineAdvance` around the computation
    /// (with the rows or days it computed) and `engineWrite` around the writes; never inside the per-day loop.
    private func runSerially(upTo cycleID: CycleID, forceReplay: Bool, earliestChange: Date?) async throws -> DailyEngineOutput? {
        let signposter = IngestionSignposts.engine
        let runInterval = signposter.beginInterval("engineRun", id: signposter.makeSignpostID())
        defer { signposter.endInterval("engineRun", runInterval) }
        let timestamp = now()
        let cycle = await loadCycle()
        let rule = engine.menstrual.phaseRule
        // 旧相位规则：序列器与快照用旧锚点（同一组输入）；锚定规则：用周期模型（类型注释「月经周期」）。
        let anchor = rule == .legacyModulo ? cycle?.legacyAnchor : nil
        let engineCycle = rule == .anchoredCycle ? cycle : nil
        let holidays = self.holidays()
        let holidayTable = HolidayTableIdentity(holidays)
        let lastHolidayTable = try await loadHolidayTable()
        // 设置里登记的 WHOOP 更换 ∪ 只戴 Apple Watch 时合成出来的换表时刻（车道 I T32 的缺口 ③，裁定 R-P7-I16）：两种都是「新设备的第一夜」，
        // 引擎同样处理（过程噪声放大、SWC 带重建）。换表是从库里的 Apple 夜现算的，补读到更早的换表同样改变已处理行 → 全量重放。
        let hardwareChanges = try await HardwareChanges.all(registered: self.hardwareChanges(), store: store)
        let inputs: Inputs
        do {
            let inputsInterval = signposter.beginInterval("engineInputs", id: signposter.makeSignpostID())
            defer { signposter.endInterval("engineInputs", inputsInterval) }
            inputs = try await loadInputs()
        }

        // 主睡眠配对索引建一次，建行、标签序列器、配对不一致检查三处共用（与逐周期 `DayBoundary.mainSleep` 逐项相等）。
        let mainSleeps = MainSleepIndex(sleeps: inputs.sleeps)
        // 建一遍无标签的行给序列器算统计量，再把标签贴上去喂引擎。`FeatureRow.init(cycle:…)` 对 `labels` 只是原样存储，
        // 所以贴标签（空集 ∪ labels）与带标签重建逐字段相同；占位行在 `labels` 里没有键，仍是空集——
        // 占位行号是 `missing-yyyy-MM-dd`，与 WHOOP 的数字周期号不会撞。
        let unlabeled = FeatureRowBuilder.rows(
            cycles: inputs.cycles, mainSleeps: mainSleeps, recoveries: inputs.recoveries,
            appleDailies: inputs.appleDailies, labels: [:], holidays: holidays, hardwareChanges: hardwareChanges
        )
        // 阶段 7 Task 15：CLOCK_SHIFT 与 FEELING_UNWELL（类型注释「时钟拨动与身体不适」）。标签变了时用上次的再贴一遍，找最早受影响的行。
        let lastUnwellTags = labelSettings.feelingUnwell ? await loadLastUserStateTags() : []
        let unwellTags = labelSettings.feelingUnwell ? await loadUserStateTags(cycles: inputs.cycles, fallback: lastUnwellTags) : []
        func sequencedLabels(_ tags: [UserStateTag]) -> [CycleID: Set<ContextLabel>] {
            ContextLabelSequencer.labels(
                cycles: inputs.cycles, mainSleeps: mainSleeps, recoveries: inputs.recoveries, rows: unlabeled, anchor: anchor,
                cycle: engineCycle, holidays: holidays, clockShift: labelSettings.clockShift, unwellTags: tags, today: timestamp
            )
        }
        let labels = sequencedLabels(unwellTags)
        let labelChangeRow: Int?
        if unwellTags == lastUnwellTags {
            labelChangeRow = nil
        } else {
            let previous = sequencedLabels(lastUnwellTags)
            labelChangeRow = unlabeled.firstIndex { (labels[$0.cycleID] ?? []) != (previous[$0.cycleID] ?? []) }
        }
        let allRows = unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
        guard let targetIndex = allRows.firstIndex(where: { $0.cycleID == cycleID }) else {
            logger.notice("周期 \(cycleID.rawValue, privacy: .private(mask: .hash)) 不在库里，引擎本次不运行")
            return nil
        }
        // 目标之后的周期（回填乱序时可能有）不参与本次运行；目标就是最后一行。前面的行一行不少。
        let rows = Array(allRows[...targetIndex])

        let mode = try await resolveMode(
            history: allRows, observations: unlabeled, rows: rows, targetIndex: targetIndex, forceReplay: forceReplay,
            earliestChange: earliestChange, cycle: cycle, holidayTableUnchanged: lastHolidayTable == holidayTable,
            labelChangeRow: labelChangeRow
        )
        let storedMemo = await loadCalibrationMemo()
        var memo = storedMemo.store
        let memoConfiguration = memo.memo.configuration

        var snapshot: EngineSnapshot
        /// 这次逐日算出的输出，第 i 个是下标 `computedFrom + i` 那天的。
        var computed: [DailyEngineOutput]
        let computedFrom: Int
        /// 事件集合 = {下标 ≥ firstNewIndex} ∪ {目标}。
        ///
        /// 重放路径的 firstNewIndex 取**上次的最后一行本身**而不是它的下一行：WHOOP 模型下
        /// 行 N 的白天字段（strain、steps、walkingSpeed、vo2Max、standHours）要到 N+1 清晨
        /// 才有，N+1 清晨的重放才第一次算出 N 的完整输出——不重写 N 的 engineRun，
        /// 行为项的偏离量就永远没有落点（收口闸 Important 1）。因此同一 cycleID 会有多条
        /// engineRun，消费方取 recordedAt 最新的一条。续跑的事件集合与全量重放相同（它的起点早于上次的最后一行）。
        let firstNewIndex: Int
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        /// 运行结束后检查点这一组怎么换：nil = 不动（增量路径）。
        var checkpointUpdate: CheckpointUpdate?
        /// RD-1: the SWC state before the target day's step (nil when the run cannot give it: a target at row 0, or a full replay
        /// whose engine captured no snapshot of the day before).
        var swcBeforeTarget: SWCState?

        /// 导入去重：已有 engineRun 事件的周期（只在 noSnapshot 重放时非空）。
        var alreadyLogged: Set<String> = []
        /// 语义性全量重放：为全部天重写 engineRun（类型注释「事件」）。
        var rewritesAllEngineRuns = false

        switch mode {
        case .replay(let reason, let previousLastDayIndex):
            let computeInterval = signposter.beginInterval(
                "engineReplay", id: signposter.makeSignpostID(), "\(rows.count, privacy: .public) rows"
            )
            // RD-1 also needs the state before the target's step: the day before is captured with the checkpoints (a snapshot copy;
            // the checkpoints persisted are still only the retained ones, `persistCheckpoints`).
            var capture = EngineCheckpointPolicy.replayCaptureIndices(target: targetIndex)
            if targetIndex > 0 { capture.insert(targetIndex - 1) }
            let result = engine.replay(
                rows: rows, profile: profile, seed: seed, anchor: anchor, cycle: engineCycle, memo: &memo.memo,
                capturingAt: capture
            )
            signposter.endInterval("engineReplay", computeInterval)
            swcBeforeTarget = targetIndex > 0 ? result.checkpoints[targetIndex - 1]?.swc : nil
            snapshot = result.snapshot
            computed = result.outputs
            computedFrom = 0
            firstNewIndex = previousLastDayIndex ?? 0
            rewritesAllEngineRuns = reason.rewritesAllEngineRuns
            checkpointUpdate = CheckpointUpdate(keepThrough: -1, captured: result.checkpoints)
            if reason == .noSnapshot {
                alreadyLogged = try await store.cycleIDs(withEventKind: Self.engineRunEventKind)
            }
            let skipped = computed.indices.filter {
                Self.isLogged($0, firstNewIndex: firstNewIndex, targetIndex: targetIndex)
                    && alreadyLogged.contains(computed[$0].cycleID.rawValue)
            }.count
            if skipped > 0 {
                logger.notice("导入去重：\(skipped, privacy: .public) 个周期已有 engineRun 事件，本次不重写")
            }
            let summary = EngineReplayEvent(
                engineVersion: ModelEngine.version, reason: reason,
                rows: rows.count, from: 0, to: targetIndex,
                previousLastDayIndex: previousLastDayIndex, skippedEventCycles: skipped
            )
            entries.append((
                cycleID: cycleID.rawValue, kind: Self.replayEventKind,
                detail: try Self.encoder.encode(summary), at: timestamp
            ))
            logger.notice(
                "引擎全量重放 \(rows.count, privacy: .public) 行到周期 \(cycleID.rawValue, privacy: .private(mask: .hash))，原因 \(reason.rawValue, privacy: .public)\(reason.rewritesAllEngineRuns ? "，全部天重写 engineRun" : "", privacy: .public)"
            )

        case .resume(let checkpoint, let reason, let previousLastDayIndex):
            snapshot = checkpoint.snapshot
            // 检查点的模型与新模型在它处理过的夜上输入相同（核对过）；之后的夜按新模型算（类型注释「月经周期」）。
            snapshot.anchor = anchor
            snapshot.cycleModel = engineCycle
            rewritesAllEngineRuns = reason.rewritesAllEngineRuns
            let start = checkpoint.snapshot.lastDayIndex + 1
            let capture = EngineCheckpointPolicy.retainedIndices(target: targetIndex).filter { $0 >= start && $0 < targetIndex }
            var captured: [Int: EngineSnapshot] = [:]
            computed = []
            computed.reserveCapacity(targetIndex - start + 1)
            let computeInterval = signposter.beginInterval(
                "engineResume", id: signposter.makeSignpostID(), "\(targetIndex - start + 1, privacy: .public) days"
            )
            for t in start...targetIndex {
                if t == targetIndex { swcBeforeTarget = snapshot.swc }
                computed.append(engine.advance(&snapshot, rows: rows, at: t, memo: &memo.memo))
                if capture.contains(t) { captured[t] = snapshot }
            }
            signposter.endInterval("engineResume", computeInterval)
            computedFrom = start
            firstNewIndex = previousLastDayIndex
            checkpointUpdate = CheckpointUpdate(keepThrough: start - 1, captured: captured)
            let summary = EngineReplayEvent(
                engineVersion: ModelEngine.version, reason: reason,
                rows: rows.count, from: start, to: targetIndex,
                previousLastDayIndex: previousLastDayIndex, resumedFromCheckpoint: start - 1
            )
            entries.append((
                cycleID: cycleID.rawValue, kind: Self.replayEventKind,
                detail: try Self.encoder.encode(summary), at: timestamp
            ))
            logger.notice(
                "引擎从检查点 \(start - 1, privacy: .public) 续跑 \(targetIndex - start + 1, privacy: .public) 天到周期 \(cycleID.rawValue, privacy: .private(mask: .hash))，原因 \(reason.rawValue, privacy: .public)"
            )

        case .advance(let stored):
            snapshot = stored
            // 模型的变化只影响未处理的新行（或没有变化）：写进快照再推进，与全量重放逐位相同（类型注释「月经周期」）。
            snapshot.anchor = anchor
            snapshot.cycleModel = engineCycle
            firstNewIndex = stored.lastDayIndex + 1
            computedFrom = firstNewIndex
            computed = []
            let computeInterval = signposter.beginInterval(
                "engineAdvance", id: signposter.makeSignpostID(), "\(targetIndex - firstNewIndex + 1, privacy: .public) days"
            )
            for t in firstNewIndex...targetIndex {
                if t == targetIndex { swcBeforeTarget = snapshot.swc }
                computed.append(engine.advance(&snapshot, rows: rows, at: t, memo: &memo.memo))
            }
            signposter.endInterval("engineAdvance", computeInterval)
        }
        // 各路径都算到目标这一天为止（全量从 0、续跑从检查点下一行、增量从 lastDayIndex + 1，起点都 ≤ 目标），最后一个就是目标。
        guard let targetOutput = computed.last, computedFrom + computed.count - 1 == targetIndex else {
            preconditionFailure("引擎必须恰好算到目标这一天")
        }

        // R-17-2 的集合里本次写每日事件的行（新处理的行 ∪ 目标，去掉导入去重的）：finding / degraded 与 R-17-4 都只对它们记。
        let loggedCycleIDs = Set(rows.indices
            .filter { Self.isLogged($0, firstNewIndex: firstNewIndex, targetIndex: targetIndex) }
            .map { rows[$0].cycleID }
            .filter { !alreadyLogged.contains($0.rawValue) })
        // 降级按 (周期, key) 去重、发现按 (周期, 层, 特征键, 内容) 去重（类型注释「事件」）：这些周期已记过的。
        let recordedDegradations = await recordedDegradations(in: Set(loggedCycleIDs.map(\.rawValue)))
        let recordedFindings = await recordedFindings(in: Set(loggedCycleIDs.map(\.rawValue)))

        // 每日事件：engineRun → finding → degraded，按天序。语义性全量重放为全部天重写 engineRun，finding / degraded 仍只写 R-17-2 集合
        //（类型注释「事件」）；唯一例外是旧天新得的 `engine.hardwareChange`（补登了过去的换设备日期，类型注释「硬件更换」），去重后补落。
        var lateHardwareChangeCycles: [String] = []
        for offset in computed.indices where !alreadyLogged.contains(computed[offset].cycleID.rawValue) {
            let isNewDay = Self.isLogged(computedFrom + offset, firstNewIndex: firstNewIndex, targetIndex: targetIndex)
            guard isNewDay || rewritesAllEngineRuns else { continue }
            let output = computed[offset]
            let cycleRaw = output.cycleID.rawValue
            let cycleStart = rows[computedFrom + offset].cycleStart
            entries.append((
                cycleID: cycleRaw, kind: Self.engineRunEventKind,
                detail: try Self.encoder.encode(output), at: timestamp
            ))
            guard isNewDay else {
                if output.degradations.contains(where: { $0.key == Degradation.hardwareChange.key }) {
                    lateHardwareChangeCycles.append(cycleRaw)
                }
                continue
            }
            let findings = output.longTermFindings.map {
                EngineFindingEvent(dayIndex: output.dayIndex, layer: .longTerm, longTerm: $0, behavior: nil, cycleStart: cycleStart)
            } + output.behaviorFindings.map {
                EngineFindingEvent(dayIndex: output.dayIndex, layer: .behavior, longTerm: nil, behavior: $0, cycleStart: cycleStart)
            }
            for event in findings {
                if let slot = EngineFindingSlot(cycleID: cycleRaw, event: event), recordedFindings.contains(slot) { continue }
                entries.append((cycleID: cycleRaw, kind: Self.findingEventKind, detail: try Self.encoder.encode(event), at: timestamp))
            }
            for degradation in output.degradations
            where !recordedDegradations.contains(DegradationSlot(cycleID: cycleRaw, key: degradation.key)) {
                let detail = DegradationDetail(key: degradation.key, reason: degradation.reason)
                entries.append((cycleID: cycleRaw, kind: EventLogEntry.degradedKind, detail: try Self.encoder.encode(detail), at: timestamp))
            }
        }

        // RD-1 (type doc, "事件"): the target day's band shadow, beside its engineRun (written above unless import dedupe skipped it).
        if !alreadyLogged.contains(targetOutput.cycleID.rawValue), let before = swcBeforeTarget,
           targetOutput.activeLayers.swcBand, targetOutput.band != .unavailable {
            if let shadow = Self.bandShadow(rows: rows, at: targetIndex, snapshot: snapshot, before: before, output: targetOutput) {
                // E6 (8 November 2026): a shadow never moves production. Its encoding (the encoder throws on a non-finite value)
                // could fail the whole run, and with it the morning's engineRun, snapshot and checkpoints: on an error the shadow
                // event is left out and logged; everything else is written as before.
                do {
                    entries.append((
                        cycleID: targetOutput.cycleID.rawValue, kind: Self.bandUncertaintyEventKind,
                        detail: try Self.encoder.encode(shadow), at: timestamp
                    ))
                } catch {
                    logger.error("RD-1: the band shadow could not be encoded, left out: \(String(describing: error), privacy: .public)")
                }
            } else {
                logger.error("RD-1: the band decision of day \(targetIndex, privacy: .public) did not reproduce; no band shadow")
            }
        }

        // 补登的换设备日期落在旧天（类型注释「硬件更换」）：库里这个周期还没有这条降级才落。
        entries += await lateHardwareChangeEntries(lateHardwareChangeCycles, at: timestamp)

        // δ_level 重选（类型注释「δ_level 重选」）：这次算过的天里的选定结果，按内容去重。
        entries += await discountReselectionEntries(computed, at: timestamp)

        // R-17-4：recovery 与主睡眠配对不一致，只对本次写了事件的行记（新处理的行 ∪ 目标），同样按 (周期, key) 去重。
        let mismatches = FeatureRowBuilder.pairingMismatches(
            cycles: inputs.cycles, mainSleeps: mainSleeps, recoveries: inputs.recoveries
        )
        for mismatch in mismatches where loggedCycleIDs.contains(mismatch.cycleID)
            && !recordedDegradations.contains(
                DegradationSlot(cycleID: mismatch.cycleID.rawValue, key: SettlementDegradation.recoverySleepMismatch)
            ) {
            let detail = DegradationDetail(
                key: SettlementDegradation.recoverySleepMismatch,
                reason: "周期 \(mismatch.cycleID.rawValue) 的 recovery 指向睡眠 \(mismatch.recoverySleepID.rawValue)，"
                    + "配到的主睡眠是 \(mismatch.mainSleepID.rawValue)；该行的六个睡眠字段按缺失处理"
            )
            entries.append((
                cycleID: mismatch.cycleID.rawValue, kind: EventLogEntry.degradedKind,
                detail: try Self.encoder.encode(detail), at: timestamp
            ))
        }
        // 阶段 4 Task 3：假日表不覆盖的年份，与 R-17-4 同一集合的行里查，每个 (区域, 年) 一条（类型注释「公共假日」）。
        entries += await holidayCoverageEntries(
            rows: rows.filter { loggedCycleIDs.contains($0.cycleID) }, holidays: holidays, at: timestamp
        )

        // 跨源静息心率一致性（类型注释同名一节）：到目标为止的行，翻转或本周第一次运行才落事件。
        let crossSource = CrossSourceRHRCheck.status(
            days: CrossSourceRHRCheck.days(rows: rows, appleDailies: inputs.appleDailies),
            restarts: CrossSourceRHRCheck.restartDays(rows: rows)
        )
        if await shouldLogCrossSource(crossSource, timezoneOffset: rows[targetIndex].timezoneOffset, at: timestamp) {
            entries.append((
                cycleID: cycleID.rawValue, kind: CrossSourceRHRCheck.eventKind,
                detail: try Self.encoder.encode(crossSource), at: timestamp
            ))
        }

        let writeInterval = signposter.beginInterval(
            "engineWrite", id: signposter.makeSignpostID(), "\(entries.count, privacy: .public) events"
        )
        defer { signposter.endInterval("engineWrite", writeInterval) }
        try await store.appendEvents(entries)
        let stored = StoredEngineSnapshot(snapshot: snapshot, observationsDigest: Self.observationsDigest(of: unlabeled, through: targetIndex))
        try await store.saveEngineSnapshot(
            try Self.encoder.encode(stored),
            engineVersion: ModelEngine.version,
            at: rows[targetIndex].cycleStart
        )
        if let checkpointUpdate {
            await persistCheckpoints(checkpointUpdate, rows: rows, targetIndex: targetIndex)
        }
        if lastHolidayTable != holidayTable {
            await persistHolidayTable(holidayTable)
        }
        if unwellTags != lastUnwellTags {
            await persistUserStateTags(unwellTags)
        }
        memo.absorbRun(previousConfiguration: memoConfiguration)
        await persistCalibrationMemo(memo, stored: storedMemo.payload)
        crossSourceStatus = crossSource
        runFirstScoredDay = snapshot.firstScoredDay
        relabels = snapshot.relabels
        return targetOutput
    }

    /// RD-1: day t's band shadow from this run (type doc, "事件"). The overrides are the ones `EngineRunner` gave `SWCBand.step` at t:
    /// the snapshot's relabels after the day (the day merges its relabels before the band step and changes none after it) plus t's
    /// provisional EXOGENOUS on an R1 night. nil when the day has no band position or the rebuilt decision does not reproduce the
    /// engine's (`SWCBandUncertainty.shadow`; the latter would be a bug, and the run logs it).
    static func bandShadow(
        rows: [FeatureRow], at t: Int, snapshot: EngineSnapshot, before: SWCState, output: DailyEngineOutput
    ) -> SWCBandUncertainty.Shadow? {
        var overrides = snapshot.relabels
        if output.acute == .exogenousSingleNight { overrides[t] = .exogenous }
        return SWCBandUncertainty.shadow(
            rows: rows, at: t, labelOverrides: overrides, before: before, after: snapshot.swc, output: output
        )
    }

    /// 当前快照里的累积改标（`EngineSnapshot.relabels`：R1 次夜确认的 EXOGENOUS、R3 事后撤销的 TRANSIENT_IMMUNE），键是绝对行下标
    /// ——与 `DailyEngineOutput.dayIndex` 同一套。阶段 4 Task 12：推送层据它发现已推送的夜后来被改标 TRANSIENT_IMMUNE
    ///（规格 7.1 R3「通知历史改写为短暂扰动，已恢复」）。
    ///
    /// 本实例跑过就是那次运行存下的快照；还没跑过（进程重启后、下一次运行之前）回退读库里的 `_snapshot` 行——改标是历史事实，
    /// 快照版本旧了也照用（下一次运行会全量重放、重新得出同样的改标）。库里没有、读不到或解不开时为空（没有改标可据，不改写历史）。
    /// 比简报签名多了 `async`：回退要读库，与 Task 6 核验把 `latestCrossSourceStatus()` 改成 async 同一理由。
    public func currentRelabels() async -> [Int: ContextLabel] {
        if let relabels { return relabels }
        let stored: [Int: ContextLabel]
        do {
            if let row = try await store.loadEngineSnapshot() {
                stored = try Self.decoder.decode(EngineSnapshot.self, from: row.data).relabels
            } else {
                stored = [:]
            }
        } catch {
            logger.error("读取引擎快照的改标失败，按没有改标处理：\(String(describing: error), privacy: .public)")
            stored = [:]
        }
        // 等库的那一下若有一次运行落完了，以它为准（actor 重入）。
        return relabels ?? stored
    }

    /// 当前快照里的首个打分日（`EngineSnapshot.firstScoredDay`，绝对行下标，与 `DailyEngineOutput.dayIndex` 同一套；阶段 4b Task 16）：
    /// 动作引擎的冷启动开放（规格 8.4）与派生触发的一次性校准（规格 8.1，裁定 R-A13）都按它数天，与 `ActiveLayers` 同一个钟。
    /// 只读，不改任何数值、不升引擎版本。
    ///
    /// 与 `currentRelabels()` 同一取舍：本实例跑过就是那次运行存下的快照的值；还没跑过（进程重启后、下一次运行之前）回退读库里的
    /// `_snapshot` 行（快照版本旧了也照用——首个打分日是历史事实，下一次运行若全量重放会重新得出同一天）。库里没有、读不到或解不开
    /// 为 nil（还没有打分日可据：动作引擎按冷启动未开放处理，安全方向）。
    public func firstScoredDayIndex() async -> Int? {
        if relabels != nil { return runFirstScoredDay }
        let stored: Int?
        do {
            if let row = try await store.loadEngineSnapshot() {
                stored = try Self.decoder.decode(EngineSnapshot.self, from: row.data).firstScoredDay
            } else {
                stored = nil
            }
        } catch {
            logger.error("读取引擎快照的首个打分日失败，按没有处理：\(String(describing: error), privacy: .public)")
            stored = nil
        }
        // 等库的那一下若有一次运行落完了，以它为准（actor 重入）。
        return relabels != nil ? runFirstScoredDay : stored
    }

    /// 最近一次运行算出的跨源静息心率状态（阶段 4 Task 6；阶段 7 Task 5 起推送层与动作层据 `suppressesRHRAlerts` 抑制 RHR 相关通知，
    /// 设置端口原样给出）。
    ///
    /// 本实例还没成功跑过一次（进程重启后、下一次运行之前——例如 app 进前台重算周报）时，回退到库里最近一条 `crossSourceRHR`
    /// 事件的状态：每次翻转都落事件，所以它的 `state.kind` 就是最近一次成功运行的判定；`latestDate`、`recentDifferences` 与
    /// `learning` 的天数可能旧到一周（同一周内没翻转的运行不落事件）。阶段 7 之前的事件没有 `state`，解成 `.learning`、不抑制
    /// （裁定 R-P7-G11）。库里也没有、读不到或解不开时 nil（证据不全不抑制，与判定的保守方向一致）。
    public func latestCrossSourceStatus() async -> CrossSourceRHRStatus? {
        if let crossSourceStatus { return crossSourceStatus }
        let logged: CrossSourceRHRStatus?
        do {
            logged = try await lastLoggedCrossSource()?.status
        } catch {
            logger.error("读取最近一条跨源一致性事件失败，状态按没有处理：\(String(describing: error), privacy: .public)")
            logged = nil
        }
        // 等库的那一下若有一次运行落完了，以它为准（actor 重入）。
        return crossSourceStatus ?? logged
    }

    // MARK: - 私有

    struct Inputs: Equatable {
        let cycles: [CycleRecord]
        let sleeps: [SleepRecord]
        let recoveries: [CycleID: RecoveryRecord]
        let appleDailies: [CycleID: AppleDailyRecord]
    }

    /// 这次的跨源状态要不要落事件：库里没有上一条、状态翻转（`state.kind` 或 `unusualOffset` 变了）、或 `timestamp` 与上一条的 `recordedAt` 不在同一 ISO 周
    ///（`WeekIndex`，两者都按 `Calendar.deterministic(offset: timezoneOffset)`——目标周期的时区）。上一条读不到或解不开按没有。
    private func shouldLogCrossSource(
        _ status: CrossSourceRHRStatus, timezoneOffset: TimeInterval, at timestamp: Date
    ) async -> Bool {
        let previous: (status: CrossSourceRHRStatus, recordedAt: Date)
        do {
            guard let last = try await lastLoggedCrossSource() else { return true }
            previous = last
        } catch {
            logger.error("读取上一条跨源一致性事件失败，本次照落：\(String(describing: error), privacy: .public)")
            return true
        }
        if previous.status.state.kind != status.state.kind || previous.status.unusualOffset != status.unusualOffset {
            logger.notice(
                "跨源静息心率状态翻转：\(previous.status.state.kind.rawValue, privacy: .public) → \(status.state.kind.rawValue, privacy: .public)，异常偏移 \(status.unusualOffset, privacy: .public)（最新日 \(status.latestDate ?? "无", privacy: .public)）"
            )
            return true
        }
        let calendar = Calendar.deterministic(offset: timezoneOffset)
        return WeekIndex.index(of: previous.recordedAt, calendar: calendar) != WeekIndex.index(of: timestamp, calendar: calendar)
    }

    /// 库里最近一条 `crossSourceRHR` 事件（`recordedAt` 最晚）的状态与记录时刻；没有这种事件时 nil。读库或解码失败照抛。
    /// The whole kind is read (a flip or one row a week, a few dozen a year): of two checks logged at the same instant, the
    /// ascending read's last is the one written last, which a newest-first single-row fetch does not promise (it returned the
    /// earlier one on the Mac round of 29 October 2026, and the service logged a flip that was not one).
    private func lastLoggedCrossSource() async throws -> (status: CrossSourceRHRStatus, recordedAt: Date)? {
        guard let last = try await store.events(kind: CrossSourceRHRCheck.eventKind).last else { return nil }
        return (try Self.decoder.decode(CrossSourceRHRStatus.self, from: last.detail), last.recordedAt)
    }

    /// 一条已记过的降级：周期号 + key（类型注释「事件」的去重单位）。
    private struct DegradationSlot: Hashable {
        let cycleID: String
        let key: String
    }

    /// `cycleIDs` 这些周期已记过的降级（类型注释「事件」）。读库失败只记日志、按「都没记过」处理：照落，多一条诊断无害。
    private func recordedDegradations(in cycleIDs: Set<String>) async -> Set<DegradationSlot> {
        guard !cycleIDs.isEmpty else { return [] }
        do {
            let events = try await store.events(kind: EventLogEntry.degradedKind, cycleIDs: cycleIDs)
            return Set(events.compactMap { event -> DegradationSlot? in
                guard let detail = try? Self.decoder.decode(DegradationDetail.self, from: event.detail) else { return nil }
                return DegradationSlot(cycleID: event.cycleID, key: detail.key)
            })
        } catch {
            logger.error("读已记的降级失败，这次不去重：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// `cycleIDs` 这些周期已记过的发现（类型注释「事件」，裁定 R-P5-C3）。读库失败只记日志、按「都没记过」处理：照落，多一条无害；
    /// 解不开的事件跳过（不拿它去重）。
    private func recordedFindings(in cycleIDs: Set<String>) async -> Set<EngineFindingSlot> {
        guard !cycleIDs.isEmpty else { return [] }
        do {
            let events = try await store.events(kind: Self.findingEventKind, cycleIDs: cycleIDs)
            return Set(events.compactMap { event -> EngineFindingSlot? in
                guard let finding = try? Self.decoder.decode(EngineFindingEvent.self, from: event.detail) else { return nil }
                return EngineFindingSlot(cycleID: event.cycleID, event: finding)
            })
        } catch {
            logger.error("读已记的发现失败，这次不去重：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// 事件集合的成员判定：{下标 ≥ firstNewIndex} ∪ {目标行}（契约修订第 7 条；firstNewIndex 语义见 run 内注释）。
    private static func isLogged(_ index: Int, firstNewIndex: Int, targetIndex: Int) -> Bool {
        index >= firstNewIndex || index == targetIndex
    }

    /// 类型注释「公共假日」：`rows` 里表外年份的 degraded 条目（按年升序）。常态（与最近一条相同）只读一次记忆；
    /// 不同再整查这个 key 记过的全部 reason。读库失败只记日志、这次不落（下次运行再查），不挡引擎。
    private func holidayCoverageEntries(
        rows: [FeatureRow], holidays: HolidayCalendar, at timestamp: Date
    ) async -> [(cycleID: String, kind: String, detail: Data, at: Date)] {
        let gaps = HolidayRegion.uncoveredYears(rows: rows, holidays: holidays)
        guard !gaps.isEmpty else { return [] }
        let key = SettlementDegradation.holidayYearNotCovered
        do {
            let latest = try await store.latestDegradationReason(key: key)
            var pending = gaps.filter { $0.reason != latest }
            if !pending.isEmpty {
                let recorded = Set(try await recordedDegradations(key: key).map { $0.reason })
                pending = pending.filter { !recorded.contains($0.reason) }
            }
            for gap in pending {
                logger.notice("假日表不覆盖 \(gap.reason, privacy: .public)：这些夜的 WEEKEND 与工作日二值项只判星期")
            }
            return try pending.map { gap in
                (
                    cycleID: gap.cycleID.rawValue, kind: EventLogEntry.degradedKind,
                    detail: try Self.encoder.encode(DegradationDetail(key: key, reason: gap.reason)), at: timestamp
                )
            }
        } catch {
            logger.error("假日表覆盖检查失败，这次不落 degraded：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// 类型注释「硬件更换」：语义性全量重放里旧天（不在 R-17-2 集合）的 `engine.hardwareChange`，库里这个周期还没有同 key 的
    /// degraded 才落（同一份登记再做语义性重放、或又补登一条时不重复）。与「公共假日」那笔账同一种去重：常态（这个 key 从没记过）
    /// 只读一次记忆，记过再查这几个周期是否落过（只读它们的 degraded 事件）。读库失败只记日志、这次不落（下一次语义性重放再补），不挡引擎。
    private func lateHardwareChangeEntries(
        _ cycleIDs: [String], at timestamp: Date
    ) async -> [(cycleID: String, kind: String, detail: Data, at: Date)] {
        guard !cycleIDs.isEmpty else { return [] }
        let degradation = Degradation.hardwareChange
        do {
            var pending = cycleIDs
            if try await store.latestDegradationReason(key: degradation.key) != nil {
                let recorded = Set(try await recordedDegradations(key: degradation.key, in: Set(cycleIDs)).map { $0.cycleID })
                pending = pending.filter { !recorded.contains($0) }
            }
            guard !pending.isEmpty else { return [] }
            let detail = try Self.encoder.encode(DegradationDetail(key: degradation.key, reason: degradation.reason))
            logger.notice(
                "补登的换设备日期落在已处理过的周期 \(pending.joined(separator: ", "), privacy: .private(mask: .hash))：补落 engine.hardwareChange"
            )
            return pending.map { (cycleID: $0, kind: EventLogEntry.degradedKind, detail: detail, at: timestamp) }
        } catch {
            logger.error("换设备降级的补落检查失败，这次不落：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// 库里 `key` 的全部 degraded 事件（周期号与 reason，按记录时刻升序）；解不开的跳过。「公共假日」与「硬件更换」两笔账的去重共用。
    /// `cycleIDs` reads and decodes only those cycles' events: the hardware change asks about the cycles it would write to.
    /// nil reads the whole kind: a holiday year's entry sits on whichever row was the year's first when it was written.
    private func recordedDegradations(key: String, in cycleIDs: Set<String>? = nil) async throws -> [(cycleID: String, reason: String)] {
        let events: [EventLogSnapshot]
        if let cycleIDs {
            events = try await store.events(kind: EventLogEntry.degradedKind, cycleIDs: cycleIDs)
        } else {
            events = try await store.events(kind: EventLogEntry.degradedKind)
        }
        return events.compactMap { event -> (cycleID: String, reason: String)? in
            guard let detail = try? Self.decoder.decode(DegradationDetail.self, from: event.detail),
                  detail.key == key else { return nil }
            return (cycleID: event.cycleID, reason: detail.reason)
        }
    }

    /// 类型注释「δ_level 重选」：`outputs` 里每个非 nil 的 `discountReselection`，库里（含本次已排的）没有内容相同的一条才落。
    private func discountReselectionEntries(
        _ outputs: [DailyEngineOutput], at timestamp: Date
    ) async -> [(cycleID: String, kind: String, detail: Data, at: Date)] {
        let found = outputs.compactMap { output in output.discountReselection.map { (cycleID: output.cycleID, reselection: $0) } }
        guard !found.isEmpty else { return [] }
        var recorded: [DiscountReselection] = []
        do {
            recorded = try await store.events(kind: Self.discountReselectionEventKind).compactMap {
                try? Self.decoder.decode(DiscountReselection.self, from: $0.detail)
            }
        } catch {
            logger.error("读取 discountReselection 事件失败，本次照落：\(String(describing: error), privacy: .public)")
        }
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        for item in found where !recorded.contains(item.reselection) {
            guard let detail = try? Self.encoder.encode(item.reselection) else { continue }
            entries.append((cycleID: item.cycleID.rawValue, kind: Self.discountReselectionEventKind, detail: detail, at: timestamp))
            recorded.append(item.reselection)
            logger.notice(
                "δ_level 重选（第 \(item.reselection.dayIndex, privacy: .public) 天）：\(Self.describe(item.reselection), privacy: .public)"
            )
        }
        return entries
    }

    /// 日志用的一句话：各键「键=选定 δ（理由）」，按 `FeatureKey.allCases` 的顺序。
    private static func describe(_ reselection: DiscountReselection) -> String {
        FeatureKey.allCases.compactMap { key in
            reselection.choices[key].map { "\(key.rawValue)=\($0.chosen)（\($0.reason.rawValue)）" }
        }.joined(separator: "，")
    }

    /// 上次运行用的假日表身份（类型注释「公共假日」）。没有这一行、布局版本不认识、解不开 → nil（按「不同」处理，重放一次）；
    /// 读库失败照抛（与读快照同一处理：这次运行失败，下次触发重试）。
    private func loadHolidayTable() async throws -> HolidayTableIdentity? {
        guard let stored = try await store.loadState(featureKey: Self.holidayTableFeatureKey),
              stored.engineVersion == Self.holidayTableLayoutVersion else { return nil }
        do {
            return try Self.decoder.decode(HolidayTableIdentity.self, from: stored.data)
        } catch {
            logger.error("假日表身份行解不开，按没有记录处理：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 写在快照之后；失败只记日志——下次运行读到旧身份会再全量重放一次，结果不会错。
    private func persistHolidayTable(_ identity: HolidayTableIdentity) async {
        do {
            try await store.saveState(
                featureKey: Self.holidayTableFeatureKey, payload: try Self.encoder.encode(identity),
                engineVersion: Self.holidayTableLayoutVersion, at: .distantPast
            )
        } catch {
            logger.error("假日表身份写库失败，下次运行会再全量重放一次：\(String(describing: error), privacy: .public)")
        }
    }

    /// 上次运行用的身体不适标签；没有这一行、布局版本不同、读不到或解不开都按「没有」（下次运行按空集比，最坏多续跑一次）。
    private func loadLastUserStateTags() async -> [UserStateTag] {
        do {
            guard let stored = try await store.loadState(featureKey: Self.userStateTagsFeatureKey),
                  stored.engineVersion == Self.userStateTagsLayoutVersion else { return [] }
            return UserStateTagLedger.sorted(try Self.decoder.decode([UserStateTag].self, from: stored.data))
        } catch {
            logger.error("上次用的身体不适标签读不到或解不开，按没有处理：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// 这次的身体不适标签（`UserStateTagSources.all`）；读库失败沿用上次用的（`fallback`），只记日志。
    private func loadUserStateTags(cycles: [CycleRecord], fallback: [UserStateTag]) async -> [UserStateTag] {
        do {
            return try await UserStateTagSources.all(store: store, cycles: cycles)
        } catch {
            logger.notice("读身体不适标签失败，本次沿用上次用的：\(String(describing: error), privacy: .public)")
            return fallback
        }
    }

    /// 写在快照之后；失败只记日志——下次运行按旧标签比，最坏多续跑一次。
    private func persistUserStateTags(_ tags: [UserStateTag]) async {
        do {
            try await store.saveState(
                featureKey: Self.userStateTagsFeatureKey, payload: try Self.encoder.encode(tags),
                engineVersion: Self.userStateTagsLayoutVersion, at: .distantPast
            )
        } catch {
            logger.error("身体不适标签写库失败，下次运行会按旧标签比：\(String(describing: error), privacy: .public)")
        }
    }

    /// 月经周期模型：没有来源是 nil；读取失败沿用快照里上次运行用的模型（类型注释「月经周期」），失败只记日志，引擎照常运行。
    private func loadCycle() async -> CycleModel? {
        guard let cycleProvider else { return nil }
        do {
            return try await cycleProvider()
        } catch {
            let last = await lastRunCycle()
            logger.notice(
                "读取月经周期失败，本次\(last == nil ? "按无周期运行" : "沿用快照里上次的周期", privacy: .public)：\(String(describing: error), privacy: .public)"
            )
            return last
        }
    }

    /// 快照里上次运行用的周期模型（锚定规则的 `cycleModel`，旧规则的 `anchor` 按 `CycleModel(legacy:)`）。没有快照、读库失败、解不开，
    /// 或快照的档案与当前不同（周期长度等变了，旧模型不再对应这份档案）时 nil。
    private func lastRunCycle() async -> CycleModel? {
        guard let stored = try? await store.loadEngineSnapshot(),
              let snapshot = try? Self.decoder.decode(EngineSnapshot.self, from: stored.data),
              snapshot.profile == profile else { return nil }
        return Self.storedCycle(snapshot)
    }

    /// 快照（或检查点）记下的周期模型。
    static func storedCycle(_ snapshot: EngineSnapshot) -> CycleModel? {
        snapshot.cycleModel ?? snapshot.anchor.map(CycleModel.init(legacy:))
    }

    /// 两个周期模型在 `rows[0...last]` 里最早会让引擎输入不同的那一行（阶段 7 Task 12，裁定 R-P7-21）。实现在纯文件里
    ///（`CycleModelResume.earliestAffectedDay`，回放实验室同用、Linux 自查也编），这里原样转发。
    public static func earliestAffectedDay(old: CycleModel?, new: CycleModel?, rows: [FeatureRow], through last: Int) -> Int? {
        CycleModelResume.earliestAffectedDay(old: old, new: new, rows: rows, through: last)
    }

    /// 观测变化的最早行（类型注释「从检查点续跑」）：最后一个 `cycleStart ≤ earliestChange` 的行；早于第 0 行时 −1；`earliestChange` 为 nil 时 nil
    ///（拿不准从哪变，不能续跑）。
    private static func observationChangeRow(_ earliestChange: Date?, rows: [FeatureRow]) -> Int? {
        guard let earliestChange else { return nil }
        return rows.lastIndex { $0.cycleStart <= earliestChange } ?? -1
    }

    /// The inputs of a run (type doc, "Inputs between runs"): the ones kept from the last read while the store's
    /// `observationRevision` has not moved, otherwise `readInputs()` again. The revision is read first: a write that lands while
    /// the tables are read moves it past the one kept, so the next run reads again.
    func loadInputs() async throws -> Inputs {
        let revision = await store.observationRevision
        if let cached = inputsCache, cached.revision == revision { return cached.inputs }
        let inputs = try await readInputs()
        inputsReads += 1
        inputsCache = (revision, inputs)
        return inputs
    }

    /// 库里的全部原始观测。四次查询；睡眠与 Apple 日聚合不设下限，配对按 `DayBoundary.mainSleep` 的规则按周期做
    ///（`MainSleepIndex`）。
    func readInputs() async throws -> Inputs {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let dailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        let appleDailies = Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer })
        return Inputs(cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: appleDailies)
    }

    /// 重放、续跑还是推进。判定顺序：没快照 → 版本 → 解码 → 档案 → 硬件更换标记 → 假日表 → forceReplay → 历史错位 → 月经周期或身体不适
    /// 标签的变化 → 目标已处理 → 推进。`forceReplay`、输入变化与「目标已处理」三处先试从检查点续跑（`resumableCheckpoint`），不成再全量重放；
    /// 周期或标签的变化影响到已处理过的夜时与观测变化的最早行取小（类型注释「月经周期」「时钟拨动与身体不适」）。
    /// `labelChangeRow`：身体不适标签变了时第一行标签不同的行（在整段历史里；晚于上次的最后一行不算变化）。
    /// `history` 是库里的**全部**行（含目标之后的），快照的 `lastCycleID` 要在整段历史里找——重跑更早的一天时
    /// 目标之前的切片里根本没有它，那是「目标已处理」而不是「历史错位」。`rows` 是到目标为止的那一段。
    /// `observations` is `history` before labelling (type doc, "The snapshot's digest of the processed rows").
    private func resolveMode(
        history: [FeatureRow], observations: [FeatureRow], rows: [FeatureRow], targetIndex: Int, forceReplay: Bool,
        earliestChange: Date?, cycle: CycleModel?, holidayTableUnchanged: Bool, labelChangeRow: Int?
    ) async throws -> EngineRunMode {
        guard let stored = try await store.loadEngineSnapshot() else {
            return .replay(reason: .noSnapshot, previousLastDayIndex: nil)
        }
        guard stored.engineVersion == ModelEngine.version else {
            // 旧版本的快照能解开就用它的 lastDayIndex 决定事件范围（R-17-2），解不开也无妨——反正要重放。
            let previous = try? Self.decoder.decode(EngineSnapshot.self, from: stored.data).lastDayIndex
            logger.notice(
                "引擎版本 \(stored.engineVersion, privacy: .public) → \(ModelEngine.version, privacy: .public)，全量重放"
            )
            return .replay(reason: .versionChanged, previousLastDayIndex: previous)
        }
        let payload: StoredEngineSnapshot
        do {
            payload = try Self.decoder.decode(StoredEngineSnapshot.self, from: stored.data)
        } catch {
            logger.error("引擎快照解码失败，全量重放：\(String(describing: error), privacy: .public)")
            return .replay(reason: .undecodableSnapshot, previousLastDayIndex: nil)
        }
        let snapshot = payload.snapshot
        // 前置条件 (iv)：档案变了（例如月经周期长度 28 → 30）状态布局就变了，增量会静默错算，只有这里能抓住。
        guard snapshot.profile == profile else {
            logger.notice("用户档案与快照不一致，全量重放")
            return .replay(reason: .profileChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 前置条件 (iv′)：种子与档案同级。`advance` 从快照里取种子（R-10-2），不比对就会带着旧种子一直推进；检查点的核对本就比种子，
        // 但走到那里只会记成 forced、不重写旧天的 engineRun，所以在这里直接判成语义性重放。
        guard snapshot.seed == seed else {
            logger.notice("引擎种子与快照不一致（导入备份换回了原装机的种子），全量重放")
            return .replay(reason: .seedChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 前置条件 (v)（阶段 4 Task 4）：换设备日期与档案同级。已处理过的行上的更换标记变了，增量只推进新行，会带着按旧日期
        // 算出的状态静默错下去；续跑有行摘要兜着不会错，但与档案变化一样直接全量重放、整组换掉检查点。
        guard Self.hardwareChangeDays(in: history, through: snapshot.lastDayIndex) == (snapshot.hardwareChangeDays ?? []) else {
            logger.notice("WHOOP 换设备日期与快照不一致，全量重放")
            return .replay(reason: .hardwareChangesChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 前置条件 (vi)（R4-C-1）：假日表换了（或没有记录）。与硬件更换同理，直接全量重放、整组换掉检查点。
        guard holidayTableUnchanged else {
            logger.notice("假日表与上次运行用的不同（或没有记录），全量重放")
            return .replay(reason: .holidayTableChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 月经周期（阶段 7 Task 12，R-P7-21）：新模型与快照里的在已处理过的夜上最早从哪一行起给出不同的输入。只在锚定相位规则下续跑：
        // 旧规则（T12 未采纳时的生产）保持 2.12.0 的行为——锚点变化写进快照、只推进新行（记录在案的例外，缺陷 10）。
        let resumesOnCycleChange = engine.menstrual.phaseRule == .anchoredCycle
        let cycleChangeRow = resumesOnCycleChange
            ? Self.earliestAffectedDay(old: Self.storedCycle(snapshot), new: cycle, rows: history, through: snapshot.lastDayIndex)
            : nil
        // 身体不适标签（阶段 7 Task 15）：只有落在已处理过的行上的变化才算。
        let tagChangeRow = labelChangeRow.flatMap { $0 <= snapshot.lastDayIndex ? $0 : nil }
        let inputChangeRow = [cycleChangeRow, tagChangeRow].compactMap { $0 }.min()
        let inputReason: EngineReplayReason = cycleChangeRow != nil ? .menstrualAnchorChanged : .userStateTagsChanged
        let observationRow = Self.observationChangeRow(earliestChange, rows: rows)
        // 前置条件 (iii)：调用方发现历史观测变了。观测的最早行拿不准（nil）就不能续跑；周期或标签的变化只会让起点更早。
        if forceReplay {
            return await replayOrResume(
                reason: inputChangeRow == nil ? .forced : inputReason, previousLastDayIndex: snapshot.lastDayIndex,
                rows: rows, targetIndex: targetIndex, changeRow: observationRow.map { min($0, inputChangeRow ?? $0) }, cycle: cycle
            )
        }
        // 前置条件 (i)：快照的最后一行仍在同一个下标上。
        guard let lastCycleID = snapshot.lastCycleID,
              let lastIndex = history.firstIndex(where: { $0.cycleID == lastCycleID }),
              lastIndex == snapshot.lastDayIndex else {
            return .replay(reason: .historyChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 月经周期的变化影响到已处理过的夜（晚登记、改了过去的起点、区间变了）或身体不适标签改到了已处理过的夜（补标、改结束日、删掉）：
        // 从它之前的检查点续跑（缺陷 10；阶段 7 Task 15 复用）。
        if let inputChangeRow {
            let changeRow = targetIndex > lastIndex ? inputChangeRow : observationRow.map { min($0, inputChangeRow) }
            return await replayOrResume(
                reason: inputReason, previousLastDayIndex: snapshot.lastDayIndex,
                rows: rows, targetIndex: targetIndex, changeRow: changeRow, cycle: cycle
            )
        }
        // 前置条件 (ii)：目标在快照之后。
        guard targetIndex > lastIndex else {
            return await replayOrResume(
                reason: .targetAlreadyProcessed, previousLastDayIndex: snapshot.lastDayIndex,
                rows: rows, targetIndex: targetIndex, changeRow: observationRow, cycle: cycle
            )
        }
        // Precondition (iii) without the caller's word (type doc, "The snapshot's digest of the processed rows"): the processed
        // rows' observations are the ones the snapshot was computed from. Where they differ is unknown, so every checkpoint before
        // the last processed row is a candidate; each one's own digest decides.
        let current = Self.observationsDigest(of: observations, through: lastIndex)
        guard let recorded = payload.observationsDigest, recorded == current else {
            let why = payload.observationsDigest == nil
                ? "The snapshot has no digest of its rows (written before 30 October 2026)"
                : "The processed rows' observations differ from the snapshot's digest (a change was not reported)"
            logger.notice("\(why, privacy: .public): resuming from a checkpoint, or replaying in full")
            return await replayOrResume(
                reason: .processedRowsChanged, previousLastDayIndex: snapshot.lastDayIndex,
                rows: rows, targetIndex: targetIndex, changeRow: lastIndex, cycle: cycle
            )
        }
        return .advance(from: snapshot)
    }

    /// The digest a snapshot stores (type doc, "The snapshot's digest of the processed rows"): `FeatureRowDigest` of the unlabeled
    /// rows `rows[0...last]`; nil when `last` is out of range.
    static func observationsDigest(of rows: [FeatureRow], through last: Int) -> String? {
        FeatureRowDigest.prefixDigests(of: rows, at: [last])[last]
    }

    /// `rows[0...last]`（截到行数以内）里 `hardwareChanged` 的下标，升序——与引擎在 `EngineSnapshot.hardwareChangeDays` 里记下的同一口径。
    private static func hardwareChangeDays(in rows: [FeatureRow], through last: Int) -> [Int] {
        guard last >= 0, !rows.isEmpty else { return [] }
        return (0...min(last, rows.count - 1)).filter { rows[$0].hardwareChanged }
    }

    /// 能从检查点续跑就续跑，否则全量重放（同一个理由）。`changeRow`：输入变化的最早行（观测、月经周期取小）；nil = 拿不准，不续跑。
    private func replayOrResume(
        reason: EngineReplayReason, previousLastDayIndex: Int,
        rows: [FeatureRow], targetIndex: Int, changeRow: Int?, cycle: CycleModel?
    ) async -> EngineRunMode {
        guard let checkpoint = await resumableCheckpoint(
            rows: rows, targetIndex: targetIndex, previousLastDayIndex: previousLastDayIndex,
            changeRow: changeRow, cycle: cycle
        ) else {
            return .replay(reason: reason, previousLastDayIndex: previousLastDayIndex)
        }
        return .resume(from: checkpoint, reason: reason, previousLastDayIndex: previousLastDayIndex)
    }

    /// 类型注释「从检查点续跑」的选择与核对。`changeRow` 为 nil、上界 < 0、读不到检查点行、或没有一份核对得上时 nil。
    /// `changeRow`：输入变化的最早行 c（观测变化所在的行——最后一个开始时刻不晚于 `earliestChange` 的行，比第 0 行还早时 −1——与月经周期的
    /// 最早受影响行取小）。
    private func resumableCheckpoint(
        rows: [FeatureRow], targetIndex: Int, previousLastDayIndex: Int, changeRow: Int?, cycle: CycleModel?
    ) async -> EngineCheckpoint? {
        guard let changeRow else { return nil }
        let bound = min(changeRow - 1, targetIndex - 1, previousLastDayIndex - 1)
        guard bound >= 0 else {
            logger.notice("最早变化在第 \(changeRow, privacy: .public) 行，没有更早的检查点可用，全量重放")
            return nil
        }
        let stored: [(featureKey: String, data: Data, engineVersion: String, updatedAt: Date)]
        do {
            stored = try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)
        } catch {
            logger.error("读取引擎检查点失败，全量重放：\(String(describing: error), privacy: .public)")
            return nil
        }
        let candidates = stored
            .compactMap { row -> (index: Int, data: Data)? in
                guard let index = EngineCheckpointPolicy.dayIndex(featureKey: row.featureKey), index <= bound,
                      row.engineVersion == ModelEngine.version else { return nil }
                return (index, row.data)
            }
            .sorted { $0.index > $1.index }
        guard !candidates.isEmpty else { return nil }
        let digests = FeatureRowDigest.prefixDigests(of: rows, at: Set(candidates.map(\.index)))
        for candidate in candidates {
            guard let checkpoint = try? Self.decoder.decode(EngineCheckpoint.self, from: candidate.data) else {
                logger.notice("检查点 \(candidate.index, privacy: .public) 解不开，跳过")
                continue
            }
            let saved = checkpoint.snapshot
            guard saved.lastDayIndex == candidate.index,
                  saved.lastCycleID == rows[candidate.index].cycleID,
                  saved.engineVersion == ModelEngine.version,
                  saved.profile == profile, saved.seed == seed,
                  // 月经周期（R-P7-21）：锚定规则下，检查点处理过的夜上它的模型与新模型没有不同的输入（锚点不必相等）；
                  // 旧规则照旧要求锚点相等。
                  engine.menstrual.phaseRule == .anchoredCycle
                      ? Self.earliestAffectedDay(old: Self.storedCycle(saved), new: cycle, rows: rows, through: candidate.index) == nil
                      : Self.storedCycle(saved) == cycle,
                  saved.calibrationSimulations == engine.calibrationSimulations,
                  (saved.hardwareChangeDays ?? []) == Self.hardwareChangeDays(in: rows, through: candidate.index),
                  checkpoint.rowsDigest == digests[candidate.index] else {
                logger.notice("检查点 \(candidate.index, privacy: .public) 与当前的行或配置对不上，跳过")
                continue
            }
            return checkpoint
        }
        return nil
    }

    /// 运行结束后检查点这一组的换法：下标 ≤ `keepThrough` 的旧检查点（仍在保留集里的）原样留下，再写本次记下的。
    private struct CheckpointUpdate {
        let keepThrough: Int
        let captured: [Int: EngineSnapshot]
    }

    /// 按 `EngineCheckpointPolicy.retainedIndices(target:)` 整组替换检查点行。失败只记日志：检查点丢了只是下次多算，
    /// 多余或过期的检查点在使用前会被核对掉。
    private func persistCheckpoints(_ update: CheckpointUpdate, rows: [FeatureRow], targetIndex: Int) async {
        let retained = EngineCheckpointPolicy.retainedIndices(target: targetIndex)
        let captured = update.captured.filter { retained.contains($0.key) && $0.key < rows.count }
        do {
            let digests = FeatureRowDigest.prefixDigests(of: rows, at: Set(captured.keys))
            var upserts: [(featureKey: String, payload: Data, engineVersion: String, at: Date)] = []
            for (index, snapshot) in captured.sorted(by: { $0.key < $1.key }) {
                guard let digest = digests[index] else { continue }
                upserts.append((
                    featureKey: EngineCheckpointPolicy.featureKey(dayIndex: index),
                    payload: try Self.encoder.encode(EngineCheckpoint(snapshot: snapshot, rowsDigest: digest)),
                    engineVersion: ModelEngine.version,
                    at: rows[index].cycleStart
                ))
            }
            // 要留的旧检查点：保留集里、不晚于起点、本次没有重记的下标（库里没有的键无所谓，整组替换只删不在名单里的）。
            let keep = Set(retained
                .filter { $0 <= update.keepThrough && captured[$0] == nil }
                .map { EngineCheckpointPolicy.featureKey(dayIndex: $0) })
            try await store.replaceStates(
                featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix, keeping: keep, upserting: upserts
            )
        } catch {
            logger.error("引擎检查点落盘失败（下次运行多算几天或全量重放）：\(String(describing: error), privacy: .public)")
        }
    }

    /// 读校准备忘行；没有或解不开是空备忘（`CalibrationMemoStore`）。读库失败同样按空备忘运行、只记日志。
    private func loadCalibrationMemo() async -> (store: CalibrationMemoStore, payload: Data?) {
        do {
            let payload = try await store.loadState(featureKey: CalibrationMemoStore.featureKey)?.data
            return (CalibrationMemoStore(payload: payload), payload)
        } catch {
            logger.error("读取校准备忘失败，本次从空备忘开始：\(String(describing: error), privacy: .public)")
            return (CalibrationMemoStore(payload: nil), nil)
        }
    }

    /// 备忘内容（条目或顺序表）与库里的不同才写回；从没有过、这次也没记下任何条目时不建空行。失败只记日志。
    private func persistCalibrationMemo(_ memo: CalibrationMemoStore, stored: Data?) async {
        do {
            let payload = try memo.payload()
            guard payload != stored, stored != nil || memo.memo.count > 0 else { return }
            try await store.saveState(
                featureKey: CalibrationMemoStore.featureKey, payload: payload,
                engineVersion: ModelEngine.version, at: .distantPast
            )
        } catch {
            logger.error("校准备忘落盘失败（下次全量重放重算）：\(String(describing: error), privacy: .public)")
        }
    }
}

/// 一次运行的模式。伴生于 `EngineService`。
enum EngineRunMode {
    case replay(reason: EngineReplayReason, previousLastDayIndex: Int?)
    /// 从检查点续跑：`reason` 是触发它的理由（`forced` / `targetAlreadyProcessed`），`previousLastDayIndex` 是上次快照的最后一行。
    case resume(from: EngineCheckpoint, reason: EngineReplayReason, previousLastDayIndex: Int)
    case advance(from: EngineSnapshot)
}
