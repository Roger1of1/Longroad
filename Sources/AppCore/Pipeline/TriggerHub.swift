import Foundation
import HealthKitSource
import Ingestion
import os
import VitalsCore

/// 四级触发的中枢（规格 11.4「拉取触发」、11.5「HealthKit 后台交付」；承接清单第一节第 7、8 条）。
///
/// | 触发 | 入口 | 做什么 |
/// |---|---|---|
/// | 1 HealthKit `sleepAnalysis` 观察者 | `healthObserverFired("sleepAnalysis")` | 先问 `hasRecentSleepWrite(nightSource:, 12 h)`（夜间来源最近写过睡眠），true 才 `settle(.healthKitSleepObserver)`，有新结算才刷场景 |
/// | 2 前台 | `appBecameActive()` | `settle(.foreground)` + 一次场景刷新（app 打开那一屏即时，规格 10.4）+ 会话兜底检查 |
/// | 3 解锁 | `protectedDataAvailable()` | `settle(.protectedDataAvailable)` + 一次场景刷新（补上锁屏期间静默跳过的刷新） |
/// | 4 BGAppRefreshTask | `backgroundRefresh()` | 设备锁定 → 静默退出（不结算、不刷新，返回 false）；否则 `withTimeout(20 s)` 包住 `settle(.backgroundRefresh)` + 一次场景刷新，再在 8 秒内接着做未完成的首次回填；`BackgroundRefreshRunner` 在处理器开头就重新提交。All within one deadline ("Background time budget") |
///
/// **首次启动回填**（规格 11.3，`continueBackfill()`）：组合根在 WHOOP 连接成功后、每次触发 2 / 3 之后（不挡首屏，另起任务）调它，
/// 触发 4 在结算之后调它。回填未完成就接着做；这一次做完且改变了历史 → 按 `.backfill` 重结算一次（当天已结算也重写）并按结算刷新场景，
/// 今天的年龄与状态项立刻用上回填后的历史。
///
/// 其它观察者：`workoutType` → 最近 1 小时内结束的 Apple 锻炼 → `scene.exerciseEnded` + 会话自动收尾；`stepCount` / `heartRate`
/// → 位置 / 姿态刷新。A `sleepAnalysis` delivery that brings no new settlement refreshes the position too (30 October 2026): a nap,
/// or a wake whose night still waits for its score, was just stored by the settlement's re-read and changes the day's start and
/// the sky. `restingHeartRate`、`vo2Max`、`walkingSpeed` 2026-10-08 起不再开后台交付（`BackgroundDeliveryPlan.retiredIdentifiers`：
/// 都只在结算或年龄周更时现读，交付到了这里也没事可做）；万一还有交付到达，照旧不动。
/// 观察者回调里的 `completionHandler` 由适配器层保证每条路径都调（`HealthKitBackgroundDelivery.observers`）: once, when the delivery's
/// pipeline here returns or after `ObserverCompletion.limit` seconds, whichever comes first; the pipeline runs on in its pass.
///
/// **场景刷新合并**：每个触发只刷一次场景——带来新结算（`settled` / `provisional` / `corrected` / `needsReauthorization`）按结算刷新
///（写快照、扣结算 reload 预算），否则按位置 / 姿态刷新；结算刷新本身就推进识别、写完整快照，不再紧跟一次位置刷新。在飞的刷新被复用：
/// 并发进来的触发（解锁即回前台、手表一次同步同时交付步数与心率）等它，不再各跑一遍（每次约 8 个 HealthKit 查询、7 次存储读、一行快照）；
/// 只有「这次带来新结算」才在在飞的刷新之后再按结算刷一次——在飞的无论是位置刷新还是按上一个结算结果的刷新，都可能在这次的新结算
/// 落库前就读完了上下文。同一个结算结果再次出现（并发触发拿到编排器合并后的同一个 `.settled`、连续的 `.needsReauthorization`）
/// 降为位置刷新，不重复扣结算预算。
/// 运动会话的自动收尾只走会话兜底检查（它读识别状态的 `lastExerciseEnd`，带「晚于会话开始」守卫），与每次场景刷新合在同一个任务里。
/// A refresh that must read what its trigger has just stored (a check-in, a sleep write) does not settle for an in-flight one that
/// may have read before: it waits for it and refreshes again (`refreshScene(settlementChanged:freshRead:)`).
///
/// **Live refresh while the app is open** (30 October 2026, `docs/research/2026-10-30-update-latency.md`): HealthKit observers fire
/// on every new sample while the app runs, but the recognizer only takes complete 5-minute buckets, and the pose's time rules
/// (10 minutes of sitting, bedtime − 30 minutes, E(t) falling) only change on a refresh. So while the app is in the foreground the
/// composition root calls `liveRefresh()` after each bucket ends (`LiveSceneRefresh.nextDue(after:)`): a position / posture
/// refresh when none ran since that bucket ended (`LiveSceneRefresh.isDue`). Local HealthKit and store reads only; the widget
/// reloads only on a visible change, free of WidgetKit's budget in the foreground (`SceneService` type doc "Widget reloads").
///
/// **Check-ins** (same date): `checkInRecorded(withEnergy:)` refreshes the scene at once from a fresh read, so the figure's spirit,
/// which follows the latest energy answer since LP4 Step C (SceneEngine 3.11.0), shows it without waiting for another trigger. A
/// check-in with an energy answer reloads the widget as `ReloadBudget.Reason.checkIn` (LP4-D16, at most 3 a day); a feel-only one
/// refreshes as a posture / position refresh (it reloads only when the widget would draw something else).
///
/// **实验单元的迟到补填**（阶段 4 Task 8，规格 18「手表心率同步延迟」）：每次结算成功（`settled` / `provisional` / `corrected`）后、
/// 场景刷新之后调一次 `lateOutcomes`（组合根接 `ExperimentUnitService.fillLateOutcomes()`）。结算成功说明设备已解锁、HealthKit 可读，
/// 且一天至少一次；已结算、待打分、无数据、限流、需重授权都不调。
///
/// **周任务**（阶段 4 Task 10）：同一时机、补填之后调一次 `weeklyJobs.runDue()`（`WeeklyJobRunner`：实验周分析、行为关联、周报、
/// 精神预报校准、感觉一致率; and the store's maintenance: the change-history prune and, last, the prune of superseded event rows,
/// 9 November 2026）。每个作业每周至多成功一次，失败不记、下一次结算成功时补跑；锁屏的后台唤醒在这里就静默退出，到不了周任务。
///
/// **检测器通知**（阶段 4 Task 12，规格 7.4「主 app 下次运行或后台任务内再调度」）：结算成功后**先**调 `notifications.afterSettlement()`
///（急性红色要及时：排在补填与周任务之前；它自己确认周报送达、重算周报）；触发 2（前台）这次没有结算成功（已结算、待打分、
/// 限流等）时调 `notifications.appBecameActive()`（确认周报送达、重算周报）——结算成功的那次，`afterSettlement` 已做同样的事。
///
/// **动作决定**（阶段 4b Task 16 规则 C）：结算成功（`settled` / `provisional` / `corrected`）后、**场景刷新之前**调
/// `actions.afterSettlement()`（到期校准 → 窗口已关的采纳 → 今天的决定），结算后的第一张快照就带上字幕行；排在场景刷新之后的话，
/// 那张快照读不到今天的决定，整天没有字幕直到下一次刷新。
/// 其余结果（已结算、待打分、无数据、限流、需重授权）都不决定。动作一步最多等 `actionTimeout`（缺省
/// `AppCoreConstants.Action.stepTimeout`）：它里面有 HealthKit 查询（采纳），挂住时不能让场景刷新与之后各步一起挂住——超时即往下走，
/// 在飞的那次不取消，决定晚一点照样落（下一次刷新带上字幕）。
///
/// **当天的报告**（阶段 7 Task 19，裁定 R-P7-3）：结算成功后、动作决定**之后**、场景刷新**之前**调 `insights.afterSettlement(cycleID:)`
///（补齐今天的动作行与数据说明，需要时升版重算历史报告）——报告的档在结算时已写好，这一步不改档，排在场景之前只为结算后的第一张快照
/// 就读到补齐后的那一份。与动作一步同一时限模式：最多等 `insightsTimeout`（缺省 `AppCoreConstants.Reports.stepTimeout`），超时即往下走，
/// 在飞的那次由通行证持有、跑完为止。完整顺序：结算 → 动作决定 → 报告 → 场景刷新 → 检测器通知 → 迟到补填 → 周任务。
///
/// **Follow-ups after a lost settlement** (29 October 2026): the steps after a successful settlement (action decision, report,
/// scene, notifications, late fill, weekly jobs) run only in the trigger that got the result. When a background refresh gives up
/// at its time limit, or the system ends the background task, the settlement still finishes and writes its row, and every later
/// trigger gets `.alreadySettled`: those steps would never run for that cycle. So the hub records in the App Group (`followUps`,
/// `AppCoreConstants.Pipeline.followUpsDoneDefaultsKey`) the last cycle whose steps ran to the end (not when the task was
/// cancelled, nor, since 31 October 2026, when a foreground action decision or report ran past its limit: it runs on in the pass,
/// but the app may be suspended or ended before it finishes), and a trigger that gets `.alreadySettled(X)` for another cycle
/// runs them as for `.settled(X)`, once even when triggers come together. Every step is idempotent (sticky action decision,
/// report written only when it changes, acute push once per cycle, weekly jobs once per week, late fill only for units still
/// open), so a rerun, for instance once after an upgrade or a backup import, costs time only.
///
/// **Background time budget** (29 October 2026): a background refresh has one deadline, set at the task handler's entry
/// (`AppCoreConstants.Background.taskBudget`, about 25 s of the system's roughly 30 s window), so the cold launch, the readiness
/// work and the generation handover count against it. The bounded steps used to add up to 20 + 5 + 5 + 8 = 38 s, with the scene,
/// the notifications, the late fill and Monday's weekly jobs unbounded between them. Now every step gets at most the time left
/// (`runStep`); the optional ones (late fill, weekly jobs, backfill: the next foreground runs them anyway) do not start with less
/// than `AppCoreConstants.Background.optionalStepReserve` left (`runOptionalStep`). A step skipped, or past the time left, is not
/// done: the cycle is not recorded (`recordFollowUps`), so the next trigger runs the steps after the settlement again. Since
/// research BG-1 (1 November 2026) the pipeline's budget (`BackgroundBudget`) notes those steps, and `backgroundRefreshResult`
/// returns them with how the refresh ended; `BackgroundRefreshRunner` records them for the diagnostics report.
///
/// **Signposts** (research BG-1): each entry is one interval of `AppCoreSignposts.pipeline` named after it (`foreground`,
/// `backgroundRefresh`, `sleepObserver`…), the wait at the gate included (`gated`); a background step skipped or past its time
/// is an event (`stepSkipped`, `stepPastLimit`). The services mark their own work inside (settlement, engine, HealthKit reads,
/// report, scene, widget reloads).
///
/// **Source lists** (29 October 2026): every settlement and every backfill run first refreshes HealthKit's per-quantity source
/// lists (`HealthKitSource.refreshSourceCache()`, `refreshHealthSources`). The lists were read once per process, so a Watch paired
/// while the process lived was missing from heart rate, HRV, SpO₂, respiratory rate and temperature until relaunch. A failed refresh
/// keeps the old lists and the step reads on. No night needs a wider re-read: each read now starts from the lists of its own
/// trigger, and a source whose samples sync after its sleep is the late sync the 72-hour re-read already covers.
///
/// **代际闸**（阶段 4b 收口尾项，`PipelineGate`）：档案变化时组合根重建整代服务（含本中枢），旧一代只是被换掉引用。组合根只建一个闸、
/// 交给每一代中枢；本中枢凡是会碰引擎或结算的入口——触发 2、3、睡眠观察者的结算、触发 4、首次回填——都先在闸上拿本代的通行证：
/// 新一代的第一段流水线等旧一代在飞的流水线交还（最多 `AppCoreConstants.Pipeline.handoverTimeout`），旧一代在新一代签发之后不再开始
/// 新的流水线（入口直接返回，后台刷新返回 false，回填返回 nil）。限时的几步（后台刷新的结算与回填、动作一步）超时后调用方不等，
/// 但它们的任务由通行证持有（`bounded`）：跑完之前本代不算交还，新一代不会与它们重叠。只刷场景的入口（步数 / 心率 / 锻炼观察者）
/// 同样拿通行证（阶段 5：权益锁定、数据删除进行中、本代被取代时都不刷，R-P5-B5；收口闸起拿通行证而不只问准入——它们写场景快照，
/// 数据删除的排空要等得到在飞的那次）。
/// 没接闸（`gate` 为 nil：测试、单代组合）时直接跑。同一代内的并发不受闸影响（仍由编排器的在飞合并、场景刷新的合并管）。
/// 准入拒绝的入口与被取代一样直接返回（后台刷新返回 false，回填返回 nil）；本机维护（备份 / journal 导入，R-P5-B15）登记着时同样
/// 直接返回——导入独占，结束后组合根自己走一次触发 2。
///
/// 任何一步抛错记日志、不向上抛：触发是尽力而为，下一个触发会再来。锁屏读不到 HealthKit（`AppCoreError.healthDataLocked`）只记一条 notice。
public actor TriggerHub {
    /// 睡眠观察者的第二道过滤：夜间来源（WHOOP 或 Apple Watch）写入的 `endDate` 在最近 12 小时内（规格 11.4 触发 1）。
    public static let sleepWriteWindow: TimeInterval = 12 * 3_600

    /// 在飞的场景刷新。
    private struct SceneRefresh {
        let id: UInt64
        let task: Task<Void, Never>
    }

    /// 首次启动回填的一次运行（组合根把 `BackfillService.run(engine:)` 连同当前引擎包进来）。
    public typealias BackfillRun = @Sendable () async -> BackfillRunResult
    /// 实验单元的迟到补填（组合根把 `ExperimentUnitService.fillLateOutcomes()` 包进来）。
    public typealias LateOutcomeFill = @Sendable () async -> Void

    private let coordinator: any SettlementPerforming
    private let scene: SceneService
    private let health: HealthKitSource
    /// 夜间来源（阶段 7 车道 I Task 32）：睡眠观察者按它判「来源最近写过睡眠」。
    private let nightSource: NightSource
    private let focus: FocusSessionService?
    private let now: @Sendable () -> Date
    private let backfill: BackfillRun?
    private let lateOutcomes: LateOutcomeFill?
    private let weeklyJobs: WeeklyJobRunner?
    private let notifications: NotificationCoordinator?
    private let actions: ActionService?
    private let actionTimeout: TimeInterval
    private let insights: InsightsService?
    private let insightsTimeout: TimeInterval
    /// 代际闸（类型注释「代际闸」）；nil = 不经闸。
    private let gate: PipelineGate?
    /// 本中枢在闸上的代（构造时签发；没接闸为 0，不用）。
    private let generation: UInt64
    /// App Group defaults holding the last cycle whose post-settlement steps ran to the end (type doc "Follow-ups after a lost
    /// settlement"); nil = not kept, and `.alreadySettled` never runs the steps (tests).
    private let followUps: SharedDefaults?
    private let logger = Logger(subsystem: "com.longroad.app", category: "trigger-hub")

    private var sceneRefresh: SceneRefresh?
    private var nextSceneRefreshID: UInt64 = 0
    /// How many scene refreshes this hub has started (the latest refresh's ID): a trigger notes it when it begins
    /// (`refreshScene`'s `coveredSince`).
    private var sceneRefreshesStarted: UInt64 { nextSceneRefreshID }
    /// The ID of the latest refresh made for a new settlement (`lastSceneSettlement`'s).
    private var lastSettlementRefreshID: UInt64?
    /// When the latest scene refresh of this hub started (type doc "Live refresh while the app is open").
    private var lastSceneRefreshAt: Date?
    /// 最近一次按「新结算」刷新场景所用的结算结果。
    private var lastSceneSettlement: SettlementResult?
    /// Cycles whose post-settlement steps a trigger in this hub is running now: an `.alreadySettled` for one of them meanwhile does
    /// not run the steps a second time.
    private var followUpsRunning: Set<CycleID> = []

    /// - `focus`：会话服务；nil 时不做会话兜底与运动自动收尾（测试用）。
    /// - `backfill`：首次启动回填的一次运行；nil 时 `continueBackfill()` 什么也不做（测试用）。
    /// - `lateOutcomes`：实验单元的迟到补填（见类型注释）；nil 时不做（测试用）。
    /// - `weeklyJobs`：周任务运行器（见类型注释）；nil 时不跑周任务（测试用）。
    /// - `notifications`：检测器通知的协调器（见类型注释）；nil 时不做通知决定（测试用）。
    /// - `actions`：动作引擎的服务（见类型注释「动作决定」）；nil 时不做动作决定（测试用）。
    /// - `actionTimeout`：动作一步最多等多久（秒，见类型注释「动作决定」）；测试可缩短。
    /// - `insights`：数据产品的服务（见类型注释「当天的报告」）；nil 时不补齐报告（测试用）。
    /// - `insightsTimeout`：报告一步最多等多久（秒）；测试可缩短。
    /// - `gate`：代际闸（见类型注释「代际闸」）；构造即在闸上签发新的一代，更早的代从此不再开始新的流水线。nil = 不经闸。
    /// - `followUps`: the App Group defaults that record whose post-settlement steps ran (type doc "Follow-ups after a lost
    ///   settlement"); nil = no record, and `.alreadySettled` never runs the steps (tests).
    public init(
        coordinator: any SettlementPerforming, scene: SceneService, health: HealthKitSource,
        focus: FocusSessionService? = nil, now: @escaping @Sendable () -> Date,
        backfill: BackfillRun? = nil,
        lateOutcomes: LateOutcomeFill? = nil,
        weeklyJobs: WeeklyJobRunner? = nil,
        notifications: NotificationCoordinator? = nil,
        actions: ActionService? = nil,
        actionTimeout: TimeInterval = AppCoreConstants.Action.stepTimeout,
        insights: InsightsService? = nil,
        insightsTimeout: TimeInterval = AppCoreConstants.Reports.stepTimeout,
        gate: PipelineGate? = nil,
        nightSource: NightSource = .whoop,
        followUps: SharedDefaults? = nil
    ) {
        self.coordinator = coordinator
        self.scene = scene
        self.health = health
        self.nightSource = nightSource
        self.focus = focus
        self.now = now
        self.backfill = backfill
        self.lateOutcomes = lateOutcomes
        self.weeklyJobs = weeklyJobs
        self.notifications = notifications
        self.actions = actions
        self.actionTimeout = actionTimeout
        self.insights = insights
        self.insightsTimeout = insightsTimeout
        self.gate = gate
        self.followUps = followUps
        generation = gate?.issueGeneration() ?? 0
    }

    // MARK: - 首次启动回填（规格 11.3）

    /// 回填未完成就接着做；这一次做完且改变了历史 → 按 `.backfill` 重结算一次并刷新场景（见类型注释）。没接回填、或本代已被新一代取代
    ///（类型注释「代际闸」）返回 nil。
    @discardableResult
    public func continueBackfill() async -> BackfillRunResult? {
        guard backfill != nil else { return nil }
        return await gated("首次回填", signpost: "backfill") { pass in
            await self.runBackfill(pass: pass, refreshesSources: true)
        } ?? nil
    }

    /// 回填一次（已在闸内）。`refreshesSources`: refresh the source lists first (type doc "Source lists"); false right after a
    /// settlement of the same pass did.
    private func runBackfill(pass: PipelinePass?, refreshesSources: Bool) async -> BackfillRunResult? {
        guard let backfill else { return nil }
        if refreshesSources {
            await refreshHealthSources()
        }
        let result = await backfill()
        if result.requiresResettlement {
            let refreshesBefore = sceneRefreshesStarted
            let settlement = await settle(.backfill)
            await afterSettle(settlement, pass: pass, refreshesBefore: refreshesBefore)
        }
        return result
    }

    // MARK: - 触发 2 / 3

    /// 触发 2（前台）+ 一次场景刷新（新结算按结算、否则按位置 / 姿态）+ 会话兜底；这次没有结算成功时确认与重算周报（类型注释「检测器通知」）。
    public func appBecameActive() async {
        await gated("前台", signpost: "foreground") { pass in
            let refreshesBefore = self.sceneRefreshesStarted
            let result = await self.settle(.foreground)
            await self.afterSettle(result, pass: pass, refreshesBefore: refreshesBefore)
            if !Self.isSuccessfulSettlement(result) {
                await self.notifications?.appBecameActive()
            }
        }
    }

    /// 触发 3（解锁后重跑一次）：结算，并补一次场景刷新——锁屏期间的后台唤醒读不到 HealthKit、场景刷新是静默跳过的。
    public func protectedDataAvailable() async {
        await gated("解锁", signpost: "unlock") { pass in
            let refreshesBefore = self.sceneRefreshesStarted
            let result = await self.settle(.protectedDataAvailable)
            await self.afterSettle(result, pass: pass, refreshesBefore: refreshesBefore)
        }
    }

    // MARK: - 用户改了「身体不适」标签

    /// `UserStateTagService` 的 `onChange`（组合根接；阶段 7 T15、裁定 R-P7-25，2026-10-08）：经代际闸让引擎推进到最新已结算的周期
    ///（`SettlementPerforming.rerunEngineForLatestSettlement`），标签改到已处理过的夜就从检查点续跑。不结算、不刷场景：已显示的当日
    /// 判定不改（R-P7-3），当天的报告与推送由下一次结算按新标签给。
    public func userStateTagsChanged() async {
        _ = await gated("身体不适标签", signpost: "userStateTags") { _ in await self.coordinator.rerunEngineForLatestSettlement() }
    }

    // MARK: - Check-ins and the live refresh (type doc)

    /// A check-in was recorded (type doc "Check-ins"): a position / posture refresh that reads it, through the gate.
    public func checkInRecorded(withEnergy: Bool = false) async {
        let reason: ReloadBudget.Reason = withEnergy ? .checkIn : .postureOrPosition
        _ = await gated("check-in", signpost: "checkIn") { _ in
            await self.refreshScene(settlementChanged: false, freshRead: true, positionReason: reason)
        }
    }

    /// The live refresh while the app is in the foreground (type doc "Live refresh while the app is open"): a position / posture
    /// refresh through the gate when no scene refresh started since the latest bucket ended (`LiveSceneRefresh.isDue`). Returns
    /// whether one ran.
    @discardableResult
    public func liveRefresh() async -> Bool {
        guard LiveSceneRefresh.isDue(lastRefreshAt: lastSceneRefreshAt, now: now()) else { return false }
        return await gated("live refresh", signpost: "liveRefresh") { _ in await self.refreshScene(settlementChanged: false) } != nil
    }

    // MARK: - 触发 1 与其它观察者

    /// 接了代际闸时经闸（阶段 5 R-P5-B5：权益锁定或数据删除进行中，只刷场景的步数 / 心率 / 锻炼也不跑；本代被取代同样不跑）。
    /// 只刷场景的三个也**拿通行证**（阶段 5 收口闸）：它们写场景快照（由结算算出的画面），数据删除的排空要等得到在飞的那次——
    /// 否则它读过结算、删完库之后才写回快照，组件就把删掉的画面画出来。代价是档案刚重建时新一代的这几次刷新也等旧一代交还（有上限）。
    public func healthObserverFired(identifier: String) async {
        switch identifier {
        case "sleepAnalysis":
            // 先问一声再做 HealthKit 过滤；结算本身在 `sleepObserverFired` 里拿通行证。
            if let gate, await !gate.admits(generation: generation) {
                logger.notice("流水线暂停或本代已被取代，观察者 sleepAnalysis 的交付不处理")
                return
            }
            await sleepObserverFired()
        case "workoutType":
            _ = await gated("观察者 workoutType", signpost: "workoutObserver") { _ in await self.workoutObserverFired() }
        case "stepCount", "heartRate":
            _ = await gated("观察者 \(identifier)", signpost: "activityObserver") { _ in await self.refreshScene(settlementChanged: false) }
        default:
            logger.debug("观察者 \(identifier, privacy: .public) 交付，无需即时处理")
        }
    }

    /// 两道过滤（承接清单第一节第 7 条）：夜间来源写的、`endDate` 在 12 小时内才结算；过滤失败（读不到）也不结算。
    /// A locked device (research HK-1, 1 November 2026) is no failure and no "no recent sleep": the delivery settles nothing and
    /// nothing is stored, and trigger 3 after the unlock settles the night.
    private func sleepObserverFired() async {
        let recent: Bool
        do {
            recent = try await health.hasRecentSleepWrite(nightSource: nightSource, within: Self.sleepWriteWindow, now: now())
        } catch HealthSourceError.protectedDataUnavailable {
            logger.notice("Sleep observer: the device is locked, HealthKit cannot be read; the unlock trigger settles the night")
            return
        } catch {
            logger.error("睡眠观察者过滤失败，不结算：\(String(describing: error), privacy: .public)")
            return
        }
        guard recent else {
            logger.notice("睡眠观察者交付但 12 小时内夜间来源没写过睡眠（别的来源、小睡或旧数据），不结算")
            return
        }
        await gated("睡眠观察者", signpost: "sleepObserver") { pass in
            let result = await self.settle(.healthKitSleepObserver)
            // A step past its limit does not count as done here either (`runStep`, 1 November 2026): for an Apple Watch night
            // the morning settlement often arrives through this path, in a background delivery the app may be suspended after.
            let decided = await self.decideActions(after: result, pass: pass)
            let reported = await self.assembleReport(after: result, pass: pass)
            // No new settlement (a nap, a wake still waiting for its score): the settlement's re-read stored the sleep, which moves
            // the day's start and the sky, so the position is refreshed from a fresh read (type doc).
            let changed = self.takeNewSettlement(result)
            await self.refreshScene(settlementChanged: changed, freshRead: !changed)
            await self.afterSuccessfulSettlement(result, pass: pass, earlierStepsDone: decided && reported)
        }
    }

    /// `workoutType` 交付：最近 1 小时内结束的 Apple Watch 锻炼才算「刚结束」，取最晚一条。
    private func workoutObserverFired() async {
        let at = now()
        let ended: [Date]
        do {
            ended = try await health.workoutsEndedAfter(at.addingTimeInterval(-AppCoreConstants.Intraday.workoutDeliveryLookback), until: at).map(\.end)
        } catch {
            logger.error("读取刚结束的锻炼失败：\(String(describing: error), privacy: .public)")
            return
        }
        guard let end = ended.max() else {
            logger.notice("workoutType 交付但最近 1 小时没有结束的 Apple 锻炼，忽略")
            return
        }
        await exerciseEnded(at: end)
    }

    // MARK: - 触发 4

    /// BGAppRefreshTask：网络超时 20 秒（`timeout` 默认 `AppCoreConstants.Background.networkTimeout`，测试可缩短）；
    /// 返回是否成功（调用方据此 `setTaskCompleted`；重新 submit 由 `BackgroundRefreshRunner.run` 在调这里之前做）。
    /// 超时即返回，不等在飞的结算（`withTimeout` 不等输家）；在飞的那次由本代的通行证持有，跑完之前新一代不开始（类型注释「代际闸」）。
    /// 接了代际闸时，新一代的这次先等旧一代交还（最多 `AppCoreConstants.Pipeline.handoverTimeout`，只在档案刚重建时发生），
    /// 这段等待不计入 `timeout` (it counts against `deadline`)；本代已被取代时返回 false。
    ///
    /// 设备锁定时静默退出、返回 false（规格 11.5 与第 12 节故障表「设备锁定时后台唤醒 → 静默退出」）：热进程里组合根早已就绪，
    /// `HealthReadinessGate` 不再看锁屏，这里是 BG 路径上唯一的锁屏闸。WHOOP 与存储锁屏时照样可用、HealthKit 读不到——
    /// 照跑结算会把「读不到昨天的 Apple 日聚合」当成没戴表写进当天结算。结算留给解锁后的触发 3。
    ///
    /// 结算与场景刷新之后，首次回填未完成就在 `backfillTimeout`（默认 8 秒）内接着做（`continueBackfill()`）；超时不等它，
    /// 返回值只看结算。
    ///
    /// `deadline`: the end of the task's time budget, set at the handler's entry (type doc "Background time budget"); nil = this
    /// call's entry plus `AppCoreConstants.Background.taskBudget`. The handover wait above counts against it.
    ///
    /// `backgroundRefreshResult` with only its success, for `setTaskCompleted(success:)`.
    public func backgroundRefresh(
        timeout: TimeInterval = AppCoreConstants.Background.networkTimeout,
        backfillTimeout: TimeInterval = AppCoreConstants.Background.backfillTimeout,
        deadline: Date? = nil
    ) async -> Bool {
        await backgroundRefreshResult(timeout: timeout, backfillTimeout: backfillTimeout, deadline: deadline).succeeded
    }

    /// Trigger 4 as `backgroundRefresh`, with what it did (research BG-1, 1 November 2026): how it ended and the steps it skipped
    /// or that ran past the time they had (`BackgroundRefreshResult`), which `BackgroundRefreshRunner` records for the
    /// diagnostics report.
    public func backgroundRefreshResult(
        timeout: TimeInterval = AppCoreConstants.Background.networkTimeout,
        backfillTimeout: TimeInterval = AppCoreConstants.Background.backfillTimeout,
        deadline: Date? = nil
    ) async -> BackgroundRefreshResult {
        let deadline = deadline ?? now().addingTimeInterval(AppCoreConstants.Background.taskBudget)
        guard await scene.isProtectedDataAvailable() else {
            logger.notice("设备锁定，后台刷新静默退出（解锁后由触发 3 结算与刷新）")
            return BackgroundRefreshResult(ending: .locked)
        }
        return await gated("后台刷新", signpost: "backgroundRefresh") { pass in
            await self.backgroundPipeline(pass: pass, timeout: timeout, backfillTimeout: backfillTimeout, deadline: deadline)
        } ?? BackgroundRefreshResult(ending: .gateClosed)
    }

    /// 触发 4 的流水线本体（已在闸内）。限时的结算与回填由通行证持有（`bounded`）。A settlement past the limit still writes its
    /// row; the next trigger that gets `.alreadySettled` for it runs the steps after it (type doc "Follow-ups after a lost settlement").
    /// Every step gets at most the time left before `deadline` (type doc "Background time budget"); the budget notes the steps
    /// that lacked time for the result.
    private func backgroundPipeline(
        pass: PipelinePass?, timeout: TimeInterval, backfillTimeout: TimeInterval, deadline: Date
    ) async -> BackgroundRefreshResult {
        let budget = BackgroundBudget(deadline: deadline)
        let settleLimit = min(timeout, deadline.timeIntervalSince(now()))
        guard settleLimit > 0 else {
            logger.notice("Background refresh: no time left for the settlement (spent on launch or the handover), ends as failed")
            budget.noteSkipped(.settlement)
            return budget.result(.outOfTime)
        }
        let coordinator = self.coordinator
        let refreshesBefore = sceneRefreshesStarted
        guard let settled = await bounded(seconds: settleLimit, pass: pass, {
            await self.refreshHealthSources()
            return await coordinator.settle(trigger: .backgroundRefresh)
        }) else {
            logger.notice("后台刷新超过 \(settleLimit, privacy: .public) 秒，按失败结束（结算之后的各步由下一个触发补上）")
            budget.notePastLimit(.settlement)
            return budget.result(.outOfTime)
        }
        let result = resumingFollowUps(settled)
        await afterSettle(result, pass: pass, budget: budget, refreshesBefore: refreshesBefore)
        if backfill != nil {
            _ = await runOptionalStep(.backfill, limit: backfillTimeout, budget: budget, pass: pass) {
                _ = await self.runBackfill(pass: pass, refreshesSources: false)
            }
        }
        return budget.result(.succeeded)
    }

    // MARK: - 私有：结算成功之后（动作决定；检测器通知、实验单元的迟到补填、周任务）

    /// 结算之后的固定顺序（类型注释「当天的报告」的完整顺序）：动作决定 → 报告 → 场景刷新（新结算按结算、否则按位置 / 姿态）→
    /// 检测器通知、迟到补填、周任务。睡眠观察者只在有新结算时刷场景，不走这里。`budget`: the background refresh's (type doc
    /// "Background time budget"); nil elsewhere. `refreshesBefore`: `sceneRefreshesStarted` when the trigger began, before its
    /// settlement; when the result is the settlement the latest settlement refresh was for, that refresh covers this trigger's
    /// position refresh if it started since (`refreshScene`'s `coveredSince`).
    private func afterSettle(
        _ result: SettlementResult, pass: PipelinePass?, budget: BackgroundBudget? = nil, refreshesBefore: UInt64? = nil
    ) async {
        let decided = await decideActions(after: result, pass: pass, budget: budget)
        let reported = await assembleReport(after: result, pass: pass, budget: budget)
        let changed = takeNewSettlement(result)
        // The same settlement as the latest refresh for one (two triggers sharing the coordinator's merged settlement): that
        // refresh covers this trigger if it started after the trigger began (`refreshScene`'s `coveredSince`).
        let coveredSince: UInt64? = !changed && result == lastSceneSettlement ? refreshesBefore : nil
        let refreshed = await runStep(.sceneRefresh, limit: nil, budget: budget, pass: pass) {
            await self.refreshScene(settlementChanged: changed, coveredSince: coveredSince)
        }
        if changed, !refreshed, lastSceneSettlement == result {
            // Not refreshed for this settlement in time: the rerun of these steps refreshes for it again.
            lastSceneSettlement = nil
        }
        await afterSuccessfulSettlement(result, pass: pass, budget: budget, earlierStepsDone: decided && reported && refreshed)
    }

    /// 结算成功才做动作决定（见类型注释「动作决定」）；排在场景刷新之前，最多等 `actionTimeout`（超时后在飞的那次由通行证持有）。
    /// Returns whether the step counts as done (`runStep`).
    @discardableResult
    private func decideActions(after result: SettlementResult, pass: PipelinePass?, budget: BackgroundBudget? = nil) async -> Bool {
        guard Self.isSuccessfulSettlement(result), let actions else { return true }
        return await runStep(.actionDecision, limit: actionTimeout, budget: budget, pass: pass) { await actions.afterSettlement() }
    }

    /// 结算成功才补齐当天的报告（见类型注释「当天的报告」）；排在动作决定之后、场景刷新之前，最多等 `insightsTimeout`。
    /// Returns whether the step counts as done (`runStep`).
    @discardableResult
    private func assembleReport(after result: SettlementResult, pass: PipelinePass?, budget: BackgroundBudget? = nil) async -> Bool {
        guard let insights, let cycleID = Self.settledCycle(result) else { return true }
        return await runStep(.report, limit: insightsTimeout, budget: budget, pass: pass) {
            _ = await insights.afterSettlement(cycleID: cycleID)
        }
    }

    /// One step after a settlement; returns whether it counts as done for the follow-up record (`recordFollowUps`).
    ///
    /// Without a budget: within `limit` when there is one (past it the pipeline goes on and the step runs on in the pass, but
    /// does not count as done: the app may be suspended or ended before it finishes, 31 October 2026), otherwise awaited in place.
    /// With a budget (background refresh, type doc "Background time budget"): within the shorter of `limit` and the time left,
    /// not started when none is left; done only when it finished in time, because the system may suspend the app right after the
    /// handler returns. A step not done leaves the cycle unrecorded, so the next trigger that gets `.alreadySettled` for it runs
    /// the steps again (each is idempotent, type doc "Follow-ups after a lost settlement"); the budget notes it as skipped or
    /// past its limit for the run's record (research BG-1).
    private func runStep(
        _ step: PipelineStep, limit: TimeInterval?, budget: BackgroundBudget?, pass: PipelinePass?,
        _ operation: @escaping @Sendable () async -> Void
    ) async -> Bool {
        guard let budget else {
            guard let limit else {
                await operation()
                return true
            }
            guard await bounded(seconds: limit, pass: pass, operation) != nil else {
                logger.notice("Step \(step.rawValue, privacy: .public) past \(limit, privacy: .public) s: the pipeline goes on, the step runs on in its pass, not counted as done")
                return false
            }
            return true
        }
        let left = budget.deadline.timeIntervalSince(now())
        guard left > 0 else {
            logger.notice("Background refresh: no time left, \(step.rawValue, privacy: .public) skipped (the next trigger runs it)")
            budget.noteSkipped(step)
            return false
        }
        let seconds = min(limit ?? left, left)
        guard await bounded(seconds: seconds, pass: pass, operation) != nil else {
            logger.notice("Background refresh: \(step.rawValue, privacy: .public) past \(seconds, privacy: .public) s, not counted as done")
            budget.notePastLimit(step)
            return false
        }
        return true
    }

    /// An optional step (late fill, weekly jobs, backfill: the next foreground runs them anyway): in a background refresh it does
    /// not start with less than `AppCoreConstants.Background.optionalStepReserve` left (type doc "Background time budget"),
    /// otherwise as `runStep`.
    private func runOptionalStep(
        _ step: PipelineStep, limit: TimeInterval?, budget: BackgroundBudget?, pass: PipelinePass?,
        _ operation: @escaping @Sendable () async -> Void
    ) async -> Bool {
        if let budget, budget.deadline.timeIntervalSince(now()) < AppCoreConstants.Background.optionalStepReserve {
            logger.notice("Background refresh: little time left, \(step.rawValue, privacy: .public) skipped (the next trigger runs it)")
            budget.noteSkipped(step)
            return false
        }
        return await runStep(step, limit: limit, budget: budget, pass: pass, operation)
    }

    /// 本次写了结算的周期（`settled` / `provisional` / `corrected`）；其余为 nil。
    private static func settledCycle(_ result: SettlementResult) -> CycleID? {
        switch result {
        case .settled(let cycleID), .provisional(let cycleID), .corrected(let cycleID): cycleID
        case .alreadySettled, .pending, .noData, .needsReauthorization, .rateLimited: nil
        }
    }

    /// 结算成功（本次写了结算：`settled` / `provisional` / `corrected`）才先做通知决定、再补填、再跑到期的周任务；其余结果都不调
    ///（见类型注释）。通知在最前：急性红色要及时，不等补填与周分析。补填在周任务前：周分析读到的是补过心率的单元。
    /// The last of the steps after a settlement in both paths, so it ends by recording that they ran (`recordFollowUps`): only when
    /// these and the earlier steps (`earlierStepsDone`) all count as done (`runStep`). In a background refresh the late fill and the
    /// weekly jobs are optional steps (`runOptionalStep`).
    private func afterSuccessfulSettlement(
        _ result: SettlementResult, pass: PipelinePass? = nil, budget: BackgroundBudget? = nil, earlierStepsDone: Bool = true
    ) async {
        guard Self.isSuccessfulSettlement(result) else { return }
        var done = earlierStepsDone
        if let notifications {
            let notified = await runStep(.notifications, limit: nil, budget: budget, pass: pass) { await notifications.afterSettlement() }
            done = done && notified
        }
        if let lateOutcomes {
            let filled = await runOptionalStep(.lateFill, limit: nil, budget: budget, pass: pass) { await lateOutcomes() }
            done = done && filled
        }
        if let weeklyJobs {
            let ran = await runOptionalStep(.weeklyJobs, limit: nil, budget: budget, pass: pass) { await weeklyJobs.runDue() }
            done = done && ran
        }
        recordFollowUps(result, done: done)
    }

    // MARK: - Private: follow-ups after a lost settlement

    /// `coordinator.settle` after a refresh of the source lists (type doc "Source lists"), with the follow-up record applied
    /// (`resumingFollowUps`).
    private func settle(_ trigger: SettlementTrigger) async -> SettlementResult {
        await refreshHealthSources()
        return resumingFollowUps(await coordinator.settle(trigger: trigger))
    }

    /// The source lists as HealthKit has them now (type doc "Source lists"). A failure (locked, not authorized) keeps the old
    /// lists: the read goes on with them and reports a lock itself.
    private func refreshHealthSources() async {
        do {
            try await health.refreshSourceCache()
        } catch {
            logger.notice("HealthKit source lists not refreshed, reading with the previous ones: \(String(describing: error), privacy: .public)")
        }
    }

    /// The result the steps after a settlement run on (type doc "Follow-ups after a lost settlement"). `.alreadySettled(X)` whose
    /// steps never ran to the end (X is not the recorded cycle and no trigger in this hub is running them) comes back as
    /// `.settled(X)`; every other result as it is. Marks the cycle whose steps start now. No record kept (`followUps` nil): unchanged.
    private func resumingFollowUps(_ result: SettlementResult) -> SettlementResult {
        guard let followUps else { return result }
        switch result {
        case .settled(let cycleID), .provisional(let cycleID), .corrected(let cycleID):
            followUpsRunning.insert(cycleID)
            return result
        case .alreadySettled(let cycleID):
            let recorded = followUps.defaults.string(forKey: AppCoreConstants.Pipeline.followUpsDoneDefaultsKey)
            guard cycleID.rawValue != recorded, !followUpsRunning.contains(cycleID) else { return result }
            followUpsRunning.insert(cycleID)
            logger.notice(
                "周期 \(cycleID.rawValue, privacy: .private(mask: .hash)) 已结算，但结算之后的各步没有跑完（后台刷新超时或被系统结束），这次补上"
            )
            return .settled(cycleID)
        case .pending, .noData, .needsReauthorization, .rateLimited:
            return result
        }
    }

    /// The steps after `result`'s settlement have run: record its cycle. Not when one of them does not count as done (`done`: a
    /// background refresh skipped it or it ran past the time left, type doc "Background time budget"), nor when this task was
    /// cancelled (the system ended the background task, and some steps may have been cut short): the next trigger runs them again.
    private func recordFollowUps(_ result: SettlementResult, done: Bool) {
        guard let followUps, let cycleID = Self.settledCycle(result) else { return }
        followUpsRunning.remove(cycleID)
        guard done else {
            logger.notice("Steps after the settlement skipped or past the background time limit: not recorded, the next trigger runs them")
            return
        }
        guard !Task.isCancelled else {
            logger.notice("结算之后的各步被取消（后台任务到期），不记为已完成，下一个触发再跑")
            return
        }
        followUps.defaults.set(cycleID.rawValue, forKey: AppCoreConstants.Pipeline.followUpsDoneDefaultsKey)
    }

    /// 本次写了结算（`settled` / `provisional` / `corrected`）。
    private static func isSuccessfulSettlement(_ result: SettlementResult) -> Bool {
        switch result {
        case .settled, .provisional, .corrected: true
        case .alreadySettled, .pending, .noData, .needsReauthorization, .rateLimited: false
        }
    }

    // MARK: - 私有：代际闸

    /// 在代际闸里跑一段流水线（类型注释「代际闸」）：没接闸直接跑（通行证为 nil）；本代已被新一代取代时不跑、返回 nil。
    /// 流水线跑完即交还通行证，闸等它持有的在飞工作结束才放行下一代（调用方不等）。
    /// The whole entry, the wait at the gate included, is one `signpost` interval (research BG-1, `AppCoreSignposts.pipeline`).
    private func gated<Value: Sendable>(
        _ entry: String, signpost: StaticString, _ body: (PipelinePass?) async -> Value
    ) async -> Value? {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval(signpost, id: signposter.makeSignpostID())
        defer { signposter.endInterval(signpost, interval) }
        guard let gate else { return await body(nil) }
        switch await gate.admit(generation: generation) {
        case .pass(let pass):
            let value = await body(pass)
            gate.release(pass)
            return value
        case .superseded:
            logger.notice("本代触发中枢（\(self.generation, privacy: .public)）已被新一代取代，\(entry, privacy: .public) 不跑")
            return nil
        case .paused:
            logger.notice("流水线暂停（权益锁定或数据删除进行中，阶段 5 R-P5-B5 / B12），\(entry, privacy: .public) 不跑")
            return nil
        case .maintenance:
            logger.notice("本机维护（备份 / journal 导入，R-P5-B15）进行中，\(entry, privacy: .public) 不跑（导入结束后走一次触发 2）")
            return nil
        }
    }

    /// 限时等一步：`seconds` 内完成给结果，否则返回 nil，**不取消**它（类型注释「动作决定」：在飞的那次不取消）。这一步的任务由通行证持有——
    /// 超时后它还在跑时，本代不算交还（新一代不与它重叠）。
    /// Not cancelled on purpose (29 October 2026). The settlement and the backfill run in their services' own tasks and never saw the
    /// cancel; what did is the rest of the step: after a backfill past its limit, every `withTimeout` in its re-settlement returned nil
    /// at once (the scene did not wait for the action step and the report, and false "timed out" notices were logged), and the
    /// notifications, late fill and weekly jobs after it ran in a cancelled task.
    private func bounded<Value: Sendable>(
        seconds: TimeInterval, pass: PipelinePass?, _ operation: @escaping @Sendable () async -> Value
    ) async -> Value? {
        let task = Task { await operation() }
        pass?.hold(task)
        return await withTimeout(seconds: seconds, operation: { await task.value })
    }

    // MARK: - 私有：场景刷新合并

    /// 这次结算结果是否要按「新结算」刷新场景：带来新结算（或需重授权，字幕要换）且与上一次按结算刷新时的结果不同。
    private func takeNewSettlement(_ result: SettlementResult) -> Bool {
        switch result {
        case .settled, .provisional, .corrected, .needsReauthorization:
            guard result != lastSceneSettlement else { return false }
            lastSceneSettlement = result
            return true
        case .alreadySettled, .pending, .noData, .rateLimited:
            return false
        }
    }

    /// 合并后的场景刷新 + 会话兜底检查。这次只是位置 / 姿态请求时，在飞的刷新（无论哪种）覆盖它，只等它; with `freshRead` (the
    /// trigger has just stored something the picture reads: a check-in, a sleep) it refreshes again after it.
    ///
    /// `coveredSince` (1 November 2026): given only when this trigger's settlement result is the one the latest settlement refresh
    /// was for (`afterSettle`), with `sceneRefreshesStarted` as the trigger began. If that refresh started after the trigger began,
    /// it read the store after this very settlement was stored and HealthKit after the trigger began, so a position refresh now
    /// would only repeat it, in flight (waited for below) or ended (skipped here). Without this, two triggers sharing one
    /// settlement (unlock on returning to the app) refreshed twice whenever the second got here after the first's refresh had
    /// ended (Xcode Cloud build 14, `TriggerHubTests.concurrentTriggersShareOneSettlementRefresh`). Any other result, such as an
    /// `.alreadySettled` whose re-read stored a nap, still refreshes.
    /// `positionReason`: the reload reason of a refresh without a new settlement (`.checkIn` after an energy answer, type doc).
    private func refreshScene(
        settlementChanged: Bool, freshRead: Bool = false, coveredSince: UInt64? = nil,
        positionReason: ReloadBudget.Reason = .postureOrPosition
    ) async {
        if !settlementChanged, !freshRead, sceneRefresh == nil, let coveredSince,
           let settlementRefresh = lastSettlementRefreshID, settlementRefresh > coveredSince {
            return
        }
        if let inFlight = sceneRefresh {
            await inFlight.task.value
            if !settlementChanged && !freshRead { return }
            if !settlementChanged, let newer = sceneRefresh, newer.id != inFlight.id {
                // A fresh read: a refresh that started after this trigger stored its data reads it; wait for that one instead.
                await newer.task.value
                return
            }
            // 这次带来了新结算（`takeNewSettlement` 已保证与上一次按结算刷新的结果不同）：在飞的刷新——位置刷新，或按上一个结算结果
            // 的刷新——可能在这次的结算落库之前就读完了上下文，按结算再刷一次。The same for a fresh read.
        }
        lastSceneRefreshAt = now()
        nextSceneRefreshID &+= 1
        let id = nextSceneRefreshID
        if settlementChanged {
            lastSettlementRefreshID = id
        }
        let task = Task { await self.performSceneRefresh(settlementChanged: settlementChanged, positionReason: positionReason, id: id) }
        sceneRefresh = SceneRefresh(id: id, task: task)
        await task.value
    }

    private func performSceneRefresh(settlementChanged: Bool, positionReason: ReloadBudget.Reason, id: UInt64) async {
        do {
            if settlementChanged {
                try await scene.refreshAfterSettlement()
            } else {
                try await scene.refreshPosition(reason: positionReason)
            }
        } catch AppCoreError.healthDataLocked {
            logger.notice("设备锁定，场景刷新跳过（解锁后补）")
        } catch AppCoreError.erasureFenced {
            logger.notice("数据删除开始过，这次场景刷新读到的是删除之前的库：不写（写入栅栏）")
        } catch {
            logger.error("场景刷新失败：\(String(describing: error), privacy: .public)")
        }
        await checkFocusTimeout()
        // 在任务结束前清掉自己：等它的调用方醒来时看到的已经不是这个在飞刷新。
        if sceneRefresh?.id == id {
            sceneRefresh = nil
        }
    }

    private func exerciseEnded(at end: Date) async {
        do {
            try await scene.exerciseEnded(at: end)
        } catch AppCoreError.healthDataLocked {
            logger.notice("设备锁定，运动结束的场景刷新跳过（结束时刻已记下）")
        } catch AppCoreError.erasureFenced {
            logger.notice("数据删除开始过，运动结束的场景刷新不写（写入栅栏）")
        } catch {
            logger.error("运动结束刷新失败：\(String(describing: error), privacy: .public)")
        }
        await focus?.exerciseEnded(at: end)
    }

    private func checkFocusTimeout() async {
        guard let focus else { return }
        do {
            try await focus.checkTimeout()
        } catch {
            logger.error("会话兜底检查失败：\(String(describing: error), privacy: .public)")
        }
    }
}
