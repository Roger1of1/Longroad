import Foundation
import HealthKitSource
import os
import Storage
import VitalsCore
import WhoopClient

/// 规格 11.3 的首次启动回填：WHOOP 近 90 天的周期、睡眠（含小睡）、recovery、锻炼分页拉回落库，为每个已闭合周期聚合 Apple 白天窗，
/// 然后让引擎全量重放一次——引擎不再从零历史起步（急性层第 28 天、确认层第 56 天才启用）。
///
/// # 什么时候回填
///
/// 第一次 `run` / `blocksCatchUp` 时判定一次并落库（`BackfillProgress`，`"_backfill"` 状态行）：库里有开始早于
/// `BackfillPlanner.coverageThreshold`（now − 83 天）的周期 = 已有覆盖回填窗的历史（换机导入过）→ `notNeeded`，永不回填；
/// 否则从 now 往前 90 天开一次回填。不以「库里一个周期都没有」为准：首次连接 WHOOP 时日常结算先落了 `/v2/cycle?limit=2`
/// 那一页，旧版本装机后也已经跑过几天——这两种库里都有周期，但远没有 90 天。
///
/// # 三个阶段，每一步都可断点续做
///
/// 1. **WHOOP**：睡眠 → recovery → 周期 → 锻炼（顺序的理由见 `BackfillResource`），每类逐页拉（`WhoopBackfillReading`，每页 25 条），
///    每页落库之后才把游标写回进度行——进程随时被回收，最坏重拉一页（`.unchanged`），不会漏页。429 → 暂停到
///    `X-RateLimit-Reset` 之后；未连接、需要重新授权、瞬时失败、被拒 → 停在页边界，下次触发同一游标重试。每类有页数上限
///   （合计 20，规格 11.3「至多 20 次」），这是回填自己的一次性额度，不计入日常 12 次（`WhoopRequestBudget` 碰都不碰）。
///    锻炼不进引擎，它的落库不算「改变了历史」（不因它全量重放、重结算）。
///    For the Apple Watch night source these pages are read from HealthKit (`AppleNightlyReader`): a locked device stops at the
///    page boundary as well (`healthLocked`, nothing of the page stored), and the next trigger reads the page again.
///    窗口在**第一页真正拉到之前**每次运行都重新对齐到这次运行的时刻：首启引导里点了「稍后再连」的用户，回填从那时起就开了、
///    停在等连接，几天后连上时窗口若还停在第一次判定那一刻，最前面几天白拉、最近几天反倒留给追赶。
/// 2. **HealthKit**：库里窗内每个已闭合、还没有日聚合（或日聚合的窗口与现行白天窗不同）、算得出白天窗的周期，调 `HealthSummarising.appleDaily`
///   （生产是 `HealthKitSource.appleDaily`，与日常结算同一个入口），同时在飞 ≤ `BackfillPlanner.healthConcurrency` 个。
///    锁屏（`protectedDataUnavailable`）或来源缓存没刷上 → 已读到的照样落库，其余留到下次（规格 11.5「锁屏读不到就留到下次」）；
///    其它错误记「失败」，不重试。
/// 3. **重放**：回填改变了库（任何一次落库 ≠ `.unchanged`）→ 引擎全量重放一次（`forceReplay`、`earliestChange = nil`，
///    目标 = 库里最后一个**已闭合**周期：进行中的周期是结算的目标，随后的 `.backfill` 重结算只推进一天，不再全量重放），
///    再作废本周的周更估计（`_ageWeekly`：它是回填之前按薄历史算的；`_ageLag` / `_bodyShape` 不动，同一周重算对它们是空操作）。
///    没有引擎（档案缺失）→ 停在这一步等档案齐。最后落一条 `backfill` 摘要事件（`BackfillEvent`）并把进度记成完成。
///
/// 不会永远卡住（未完成时追赶被挡着）：同一处 WHOOP 请求连续被拒（`WhoopReadError.rejected`：WHOOP 答复了 4xx 或回包解不开）
/// 3 次丢掉游标从最新一页重拉，6 次放弃**这一类**（记截断，后面的资源照拉——周期排在最后，放弃 recovery 不能连带丢掉周期）；
/// 全量重放连续失败 3 次按没有重放完成（`BackfillPlanner` 的三个门槛）。未连接、需要重新授权、限流、瞬时失败（离线、超时、5xx：
/// 没得到答复，说明不了游标坏了）、锁屏、档案缺失都是会自己好的状态，不计入——离线时每次解锁都是一次触发，计进去的话一趟地铁
/// 就能把游标丢掉（重拉的页计入页数上限，等于截断）、一次航班就能把整段回填放弃掉。
///
/// # 锻炼补拉（阶段 4 收口）
///
/// 锻炼一类加进来之前就已完成（或判为不需要）的回填，进度行里没有锻炼（`BackfillProgress.workoutsPending`）：下一次触发单独把近 90 天的
/// 锻炼拉一遍（与第 1 步同一个逐页循环、同一套限流 / 被拒 / 放弃规则，页数计入同一份额度），窗口在第一页拉到之前每次对齐到这次运行的
/// [now − 90 天, now)（`workoutsWindowStart` / `workoutsWindowEnd`；原回填窗停在当初完成那一刻，用它会漏掉之后的锻炼）。
/// 判为不需要（换机导入过）的库同样补拉：导入的备份若出自这一版之前，里面没有锻炼；出自这一版之后，重拉落库是 `.unchanged`。
/// 补拉不挡追赶（`isFinished` 不变），停在页边界上时下次触发接着拉；不落事件、不改本次运行的结果（锻炼不需要重结算）。
///
/// # 日聚合修订（白天窗口径 2026-09-24；日间 RHR 补拉，阶段 4 收口；来源分类，实地核对 1；补充字段，阶段 7 Task 4）
///
/// 已经完成（或判为不需要）的回填，在下一次触发对库里的旧日聚合做一次性修订，四项各有版本号、按顺序做：
///
/// 1. **白天窗口径**：`DayBoundary.daytimeWindow` 加了起床后 18 h 上限（没戴 WHOOP 的夜让周期延长，旧窗跨两三个白天、步数翻倍）。
///    回填第 2 步本来就按「窗口与现行不同」重拉（`BackfillPlanner.dailyTargets`）；修订把库里全部已闭合周期里窗口不同的日聚合
///    按现行窗重拉（`BackfillProgress.dailyWindowRevision`）。
/// 2. **来源分类**（实地核对 1）：iPhone 与手表改按样本上的设备分（`SourceAllowlist`）——真机上两者的来源都是 `com.apple.health.<UUID>`，
///    之前 iPhone 的步速被判成手表而被挡掉。库里**全部**日聚合按原窗口整条重读一次（`BackfillPlanner.appleSourceTargets`，
///    `BackfillProgress.appleSourceRevision`）。只读本机 HealthKit，不发 WHOOP 请求。按（窗起点, 周期号）的固定顺序读，每读完一段把
///    断点记进进度（`appleSourceCursor`）：锁屏打断后下次从断点接着读，不从头再来；重读已读过的只会是 `.unchanged`。
/// 3. **日间静息心率**：阶段 4 Task 6 起日聚合带 Apple 日间 RHR 终值（跨源一致性检查用），之前落库的记录没有。回填窗内缺它的
///    日聚合按原窗口重拉一次（`BackfillPlanner.restingHeartRateTargets`，`BackfillProgress.restingHeartRateRevision`），
///    跨源一致性不必再等 28 天攒数。在第 1 项之后做：窗口改过的记录重拉时已经带上了 RHR，不再拉第二遍；同一趟里做了第 2 项的，
///    全部日聚合刚整条重读过，这一项直接记版本、不再拉。
///
/// 4. **补充字段**（阶段 7 Task 4）：日聚合加了五个补充字段（零步心率与桶数、步行平均心率、心率恢复、推动次数；Task 18 加第六个：
///    锻炼气温）。库里**全部**日聚合按原窗口重读一次（`BackfillPlanner.appleFieldsTargets`，`BackfillProgress.appleFieldsRevision`），
///    **只写补充字段**：原有六个量照库里的（`AppleDailyRecord.withSupplementaryFields(from:)`）；只补了不进引擎的字段时不记「待重放」
///   （裁定 R-P7-G5），进引擎行的（T13 零步心率、T18 步行心率、心率恢复、锻炼气温、T33b 白天负荷）变了照记「待重放」。断点续做同第 2 项（`appleFieldsCursor`）。同一趟里第 2 项从头整条重读了全部日聚合（读到的已带补充字段）时，
///    这一项直接记版本、不再读。
///
/// 锁屏、来源缓存未就绪 → 已读到的落库、不记版本，下次接着做（只重拉仍不合现行的；第 2、4 项从断点接着读）。任一项重拉有变化就记「待重放」，
/// 各项都读完后全量重放**一次**、作废本周周更估计（与第 3 步同一个入口：日常的增量推进看不见更早行的变化；只有 RHR 变了时重放本身不必要——
/// RHR 不进行、不进引擎——但顺带让下一次结算用上新的跨源判定，一次性的代价可以接受），最后记下各项的版本。
/// 修订不挡追赶（`isFinished` 不变），没有引擎或重放抛错时留着「待重放」、下次只补重放。
///
/// 年龄账本：回填把开始早于 `_ageWeekly` 账本边界的周期写进库，下次周更 `AgeService.verifiedLedger` 数行数对不上会自己整表重建；
/// 这里作废本周估计，是让「下次周更」提前到回填完成后的第一次结算，而不是等到下周一。
///
/// # 与日常路径的关系
///
/// - 未完成（含还没判定、判定为需要）时 `blocksCatchUp()` 为 true：编排器不做分页追赶与 recovery 补拉——它们拉的正是回填这段历史。
///   主路径（这一页、48 小时睡眠、目标 recovery）照常，回填与它重叠的记录落库时是 `.unchanged`。
/// - 完成或不需要之后日常路径照旧；回填窗的末端到今天之间若有缺口（回填跨了几天才做完），第一次结算的追赶会补上。
/// - 触发：WHOOP 连接成功后、以及每次前台 / 解锁 / 后台刷新触发时若未完成就接着做（组合根与 `TriggerHub.continueBackfill`），
///   不挡首屏；并发的两次 `run` 合并成一次。
///
/// 回填不读系统时钟（`now` 注入）；HealthKit 读取的并发只影响耗时，落库按周期开始时刻的固定顺序，结果与并发无关。
///
/// # 退避闸（阶段 5 C 线；注入了 `traffic` 时）
///
/// 与日常结算共用一个 `WhoopTrafficGovernor`（限额是整个 app 共用的）：闸关着 → 这次一页都不拉，暂停到闸开（`pausedUntil`，
/// 问题记 `whoopRateLimited`）；429 → 暂停到闸开（≥ 服务端要求的等待，指数退避 + 按安装的确定性抖动），5xx → 同样按退避暂停
///（问题记 `whoopTransient`，不计入连续被拒）。回填**不原地重试**：暂停之后的下一个触发就是重试，停在页边界上、游标不丢。
/// 429 与 5xx 都打到了 WHOOP，计入 `requestsUsed`；20 页的上限只数成功的页，重试同一页不多占页数。
///
/// # 有限历史（iOS 27，裁定 R-P7-I17）
///
/// iOS 27 起本人可以只给 app「有限历史」：HealthKit 只交出结束时刻在某个界之后的样本，界之前是「不知道」、不是「没有」。
/// 回填起点 = max(90 天前, 界)：WHOOP 的周期照拉近 90 天（与健康授权无关），日聚合只读窗起点不早于界的周期（`BackfillPlanner.authorizedTargets`，
/// 跳过的计入 `dailiesBeforeAuthorizedHistory`）；Apple 夜间来源的夜由 `HealthKitSource.appleNights` 只出入睡在界后（再加并段间隙）的，界之前没有周期。
/// 四项修订同样只重读界之后的日聚合，界之前的行原样留着（不拿空读数盖掉真数据）。冷启动照常从第一夜数，不另加门槛。
///
/// 界每次运行查一次（回填没完成、还有修订要做、或记过界时；`HealthSummarising.earliestAuthorizedDate()`），记进进度
///（`authorizedHistorySince`），变了就落一条 `apple.limitedHistory` 降级事件（reason 是界或「已放开」）。查不到（锁屏、出错）沿用记下的。
/// 往前放了（放开成完整历史、或换成更早的界）→ 补读一次：修订跳过过的行让四项修订整体再做；WHOOP 已完成的回填回到第 2 步补日聚合；
/// Apple 夜间来源的回填从头再来（重读不花 WHOOP 请求）。没有这个 API 的系统与工具链（iOS 27 / Xcode 27 之前）界恒为 nil，一切照旧。
///
/// # Health allowed late (D-UI-25, 25 December 2026)
///
/// HealthKit answers a refusal like an empty record, so for a person who refuses Apple's sheet the backfill ends at once, with nothing
/// in it. When they allow Health later, nothing else brings the nights from before that day: a settlement reads 72 hours
/// (`AppleNightlyReader.recentWindow`), its catch-up has no stored cycle to start from (`CatchUpPlanner.cycleFetchStart`: that is the
/// backfill's work), and an observer only settles. So a completed backfill that found no night that counts looks again at every run
/// (`BackfillPlanner.looksAgain`, `lateAccessWindow`), in a source that reads HealthKit (`historyAccessWidened()`):
///
/// - **Still none**, or a look that fails (a locked phone): `.alreadyCompleted`, as before. The look leaves no progress, no event and
///   no line in the log; without a sleep record of a Watch it is a single query for the sources.
/// - **A night counts:** the backfill starts over in the same run (`lateAccessRestart`) and goes the way of the first one, to its
///   replay, its event and the `.backfill` settlement. Catch-up waits meanwhile (`blocksCatchUp()`).
///
/// "Counts" is scored: a person who allowed sleep without heart rate has nights that do not, and the rule holds for them too. A kind of
/// data without which nights still count (heart rate variability, steps), allowed later, is not noticed here: it comes with the nights
/// and days that are read from then on.
public actor BackfillService: BackfillGating {
    /// 进度行的 `featureKey`（`EngineStateRecord`；下划线开头，不与 `FeatureKey.rawValue` 撞名）。
    public static let featureKey = "_backfill"
    /// 摘要事件的种类（detail = `BackfillEvent`）。
    public static let eventKind = "backfill"
    /// 进度行布局的版本（写进行的 `engineVersion`）。不等时按「没判定过」重判：已有历史的库会判成不需要，其余从头回填（落库幂等）。
    static let progressVersion = "backfill-1"

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    private let whoop: any WhoopBackfillReading
    private let store: VitalsStore
    private let health: any HealthSummarising
    private let now: @Sendable () -> Date
    /// WHOOP 的退避闸（类型注释「退避闸」）；nil = 只按 429 的 `resetAfter` 暂停（阶段 5 之前的行为）。
    private let traffic: WhoopTrafficGovernor?
    private let logger = Logger(subsystem: "com.longroad.app", category: "backfill")
    /// 并发合并：在飞的那次运行。
    private var inFlight: Task<BackfillRunResult, Never>?

    /// - `whoop`：单页读取（生产 `WhoopAPIAdapter`）。
    /// - `health`：Apple 日聚合（生产 `HealthKitSummaryAdapter`，与结算同一个实现）。
    /// - `now`：窗口、`fetchedAt`、事件时刻与耗时的时钟；库代码不读系统时钟。
    /// - `traffic`：与日常结算共用的退避闸（生产 `WhoopTrafficGovernor`）；nil = 不看闸。
    public init(
        whoop: any WhoopBackfillReading, store: VitalsStore, health: any HealthSummarising,
        now: @escaping @Sendable () -> Date, traffic: WhoopTrafficGovernor? = nil
    ) {
        self.whoop = whoop
        self.store = store
        self.health = health
        self.now = now
        self.traffic = traffic
    }

    // MARK: - 入口

    /// 回填未完成就接着做（见类型注释）。`engine`：全量重放用的引擎；nil = 档案缺失，做到重放那一步停下等它。
    /// 并发进来的调用等同一次运行的结果。
    public func run(engine: (any EngineRunning)?) async -> BackfillRunResult {
        if let inFlight { return await inFlight.value }
        let task = Task { await self.runUnmerged(engine: engine) }
        inFlight = task
        let result = await task.value
        if inFlight == task { inFlight = nil }
        return result
    }

    /// 持久的进度；nil = 还没判定过（或进度行解不开）。调试页读它。
    public func progress() async -> BackfillProgress? {
        do {
            return try await loadProgress()
        } catch {
            logger.error("读取回填进度失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 回填未完成（含还没判定、判定为需要）时挡住追赶与补拉。读库失败不挡：追赶是日常路径的安全默认。
    public func blocksCatchUp() async -> Bool {
        do {
            if let progress = try await loadProgress() { return !progress.isFinished }
            return try await !historyCoversWindow(now: now())
        } catch {
            logger.error("判定回填状态失败，不挡追赶：\(String(describing: error), privacy: .public)")
            return false
        }
    }

    /// 解锁补齐（阶段 5 B 线，裁定 R-P5-B7）：锁定一天以上之后放行时，把**已完成**（或判为不需要）的回填重新打开，窗口
    /// [`BackfillPlanner.catchUpWindowStart`, now)——回到锁定开始时那个周期（库里开始早于 `lockedSince` 的最后一个周期）的开始 − 48 h，
    /// 至多 93 天。按锁定起点而不是库里最新的周期找：放行之后、重开之前若已有一次结算落了今天的周期，最新的周期就不是缺口的起点。
    /// 之后与首次回填完全同一条路径：未完成时挡住追赶、逐页拉 WHOOP（落库幂等，已有的是 `.unchanged`）、聚合缺的 Apple 日聚合、
    /// 历史变了就全量重放并按 `.backfill` 重结算。日聚合四项修订的版本号与有限历史的界带过去（`carryRevisions`，已做过的不重做）。回填还没判定过或没完成时什么也不做
    ///（它本来就会拉这段），返回 false。在飞的运行先等它结束。幂等：重开之后、第一页之前再调一次，只是把同一个窗口再写一遍。
    @discardableResult
    public func rearm(lockedSince: Date?) async -> Bool {
        if let inFlight { _ = await inFlight.value }
        do {
            guard let previous = try await loadProgress(), previous.isFinished else { return false }
            let at = now()
            let floor = try await store.latestCycle(before: lockedSince ?? at).map {
                $0.start.addingTimeInterval(-BackfillPlanner.catchUpLookback)
            }
            var progress = BackfillProgress(
                window: BackfillPlanner.catchUpWindowStart(floor: floor, now: at)..<at, startedAt: at
            )
            progress.catchUpFloor = floor
            progress.carryRevisions(from: previous)
            try await save(progress)
            logger.notice("解锁补齐：回填重开，窗口起点 \(progress.windowStart.formatted(.iso8601), privacy: .public)")
            return true
        } catch {
            logger.error("解锁补齐时重开回填失败：\(String(describing: error), privacy: .public)")
            return false
        }
    }

    // MARK: - 运行

    private func runUnmerged(engine: (any EngineRunning)?) async -> BackfillRunResult {
        let started = now()
        do {
            var progress: BackfillProgress
            if let stored = try await loadProgress() {
                progress = stored
                if let restarted = await restartedByLateAccess(stored, at: started) {
                    progress = restarted
                    try await save(progress)
                    logger.notice("The finished read had no night that counts; there is one now, so the history is read from its start")
                }
            } else if try await historyCoversWindow(now: started) {
                var skipped = BackfillProgress(window: BackfillPlanner.window(endingAt: started), startedAt: started)
                skipped.phase = .notNeeded
                try await save(skipped)
                logger.notice("库里已有覆盖近 \(BackfillPlanner.windowDays, privacy: .public) 天的历史（换机导入过），不回填")
                return .notNeeded
            } else {
                progress = BackfillProgress(window: BackfillPlanner.window(endingAt: started), startedAt: started)
                logger.notice("开始首次回填：近 \(BackfillPlanner.windowDays, privacy: .public) 天")
            }
            // 有限历史（类型注释「有限历史」）：回填没完成、还有修订要做、或记过界（看放开没有）时，每次运行查一次界。
            // 放开了可能把已完成的回填重开，下面就按进行中的阶段接着做。
            var authorizedSince = progress.authorizedHistorySince
            if !progress.isFinished || progress.revisionsPending || progress.authorizedHistorySince != nil {
                authorizedSince = try await applyAuthorizedHistory(&progress, at: started)
            }
            switch progress.phase {
            case .notNeeded, .completed:
                let idle: BackfillRunResult = progress.phase == .notNeeded ? .notNeeded : .alreadyCompleted
                if progress.workoutsPending {
                    try await backfillWorkouts(&progress, at: started)
                }
                guard progress.revisionsPending else { return idle }
                guard let revised = try await reviseDailies(&progress, engine: engine, since: authorizedSince, at: started) else {
                    return idle
                }
                return revised.windows + revised.restingHeartRates + revised.appleSources > 0
                    ? .revisedDailies(
                        windows: revised.windows, restingHeartRates: revised.restingHeartRates, appleSources: revised.appleSources
                    )
                    : idle
            case .whoop, .health, .replay: break
            }
            if progress.hasNotFetchedAnyPage, progress.windowEnd != started {
                // 一页都还没拉到（在等 WHOOP 连接、或第一页就失败）：没有游标，窗口对齐到这次运行（类型注释「三个阶段」第 1 步）。
                // 解锁补齐重开的回填保留它的起点下限（`rearm()`）。
                let window = BackfillPlanner.window(endingAt: started)
                progress.windowStart = BackfillPlanner.catchUpWindowStart(floor: progress.catchUpFloor, now: started)
                progress.windowEnd = window.upperBound
                progress.startedAt = started
            }
            progress.runs += 1

            if progress.phase == .whoop {
                guard try await fetchWhoop(&progress, resources: BackfillResource.allCases, at: started) else {
                    return try await pause(progress, started: started)
                }
                advance(&progress, to: .health)
                try await save(progress)
            }
            if progress.phase == .health {
                guard try await aggregateDailies(&progress, since: authorizedSince, at: started) else {
                    return try await pause(progress, started: started)
                }
                advance(&progress, to: .replay)
                try await save(progress)
            }
            return try await finish(&progress, engine: engine, started: started)
        } catch {
            logger.error("回填读写库失败，下次触发重试：\(String(describing: error), privacy: .public)")
            return .failed(String(describing: error))
        }
    }

    private func advance(_ progress: inout BackfillProgress, to phase: BackfillProgress.Phase) {
        progress.phase = phase
        progress.issue = nil
        progress.issueDetail = nil
        progress.failureStreak = 0
    }

    /// 停下：记上这次运行的时长，存进度。
    private func pause(_ progress: BackfillProgress, started: Date) async throws -> BackfillRunResult {
        var paused = progress
        paused.activeSeconds += max(0, now().timeIntervalSince(started))
        try await save(paused)
        logger.notice(
            "回填停在 \(paused.phase.rawValue, privacy: .public)：\(paused.issue?.rawValue ?? "—", privacy: .public) \(paused.issueDetail ?? "", privacy: .public)"
        )
        return .inProgress(paused)
    }

    // MARK: - 第 1 步：WHOOP

    /// 一页拉回、落库之后的摘要。
    private struct FetchedPage {
        let count: Int
        let naps: Int
        let oldestStart: Date?
        let nextToken: String?
        let changed: Bool
        /// The recoveries with a score; nil for the other resources (`BackfillResourceProgress.scored`).
        var scored: Int?
    }

    /// `resources` 里的各类逐类逐页拉（按给的顺序，每类在 `progress.window(for:)` 里拉），每页落库后写回进度。
    /// 返回 true = 这几类都拉完；false = 停下（原因在 `issue`）。
    private func fetchWhoop(
        _ progress: inout BackfillProgress, resources: [BackfillResource], at timestamp: Date
    ) async throws -> Bool {
        // 先问闸（每次都问：它顺带把设备时钟拨回过的截止重锚，见 `WhoopTrafficGovernor.gateRemaining`）。
        let gateRemaining = traffic?.gateRemaining()
        if var until = progress.pausedUntil, timestamp < until {
            // 暂停离此刻超过闸可能关的最长时长 = 暂停时设备时钟比现在快（拨回过）：按此刻重锚到那个上限，不跟着拨回的天数一起停
            //（与闸同一条底线，阶段 5 收口闸）。调用方停下时存进度。
            let ceiling = timestamp.addingTimeInterval(WhoopBackoff.maximumGateClosure)
            if until > ceiling {
                until = ceiling
                progress.pausedUntil = ceiling
            }
            logger.notice("WHOOP 限流暂停中，\(until.formatted(.iso8601), privacy: .public) 之前不发请求")
            return false
        }
        progress.pausedUntil = nil
        if let remaining = gateRemaining {
            // 日常结算那边刚被限流（或提前闭闸）：限额是整个 app 共用的，回填同样停下。
            traffic?.noteSkippedWhileGated()
            progress.pausedUntil = timestamp.addingTimeInterval(remaining)
            progress.issue = .whoopRateLimited
            progress.issueDetail = "WHOOP 退避闸还关 \(Int(remaining.rounded())) 秒"
            logger.notice("WHOOP 退避闸关着，回填这次不拉")
            return false
        }
        var sleepStarts: [SleepID: Date]?
        while let resource = resources.first(where: { !progress[$0].isDone }) {
            var state = progress[resource]
            if state.pages >= resource.pageCap {
                // 到了这一类的页数上限而 WHOOP 还有下一页：截断（最早的那些记录不拉了），这一类算拉完。
                state.isDone = true
                state.isTruncated = true
                progress[resource] = state
                logger.notice("回填 \(resource.rawValue, privacy: .public) 到了 \(resource.pageCap, privacy: .public) 页上限，截断")
                try await save(progress)
                continue
            }
            let fetched: FetchedPage
            do {
                if resource == .recoveries, sleepStarts == nil {
                    // recovery 没有自己的开始时刻：按它指向的睡眠（上一步已全部落库）换算进度天数，只用于调试页。
                    let sleeps = try await store.sleeps(from: progress.windowStart.addingTimeInterval(-86_400), to: .distantFuture)
                    sleepStarts = Dictionary(sleeps.map { ($0.sleepID, $0.start) }, uniquingKeysWith: { first, _ in first })
                }
                let window = progress.window(for: resource)
                fetched = try await fetchPage(
                    resource, start: window.lowerBound, end: window.upperBound, nextToken: state.nextToken,
                    sleepStarts: sleepStarts ?? [:], at: timestamp
                )
            } catch let error as WhoopReadError {
                note(error, in: &progress, at: timestamp)
                guard error == .rejected, abandonIfStuck(&progress, resource: resource) else { return false }
                // 这一类放弃了：记截断，接着拉下一类。
                try await save(progress)
                continue
            } catch let error as HealthSourceError where Self.deferral(for: error) != nil {
                // The Apple Watch night source reads these pages from HealthKit (`AppleNightlyReader`): a locked device (or source
                // lists not ready) stops at the page boundary like the HealthKit step, nothing of the page stored, and the next
                // trigger reads it again (research HK-1, 1 November 2026). It used to end the run as a store failure.
                progress.issue = Self.deferral(for: error)
                progress.issueDetail = String(describing: error)
                return false
            }
            traffic?.noteSuccess()
            progress.failureStreak = 0
            progress.requestsUsed += 1
            progress.historyChanged = progress.historyChanged || fetched.changed
            state.pages += 1
            state.records += fetched.count
            state.naps += fetched.naps
            if let scored = fetched.scored {
                state.scored = (state.scored ?? 0) + scored
            }
            if let oldest = fetched.oldestStart {
                state.oldestStart = min(state.oldestStart ?? oldest, oldest)
            }
            state.nextToken = fetched.nextToken
            state.isDone = fetched.nextToken == nil
            progress[resource] = state
            progress.issue = nil
            progress.issueDetail = nil
            try await save(progress)
        }
        return true
    }

    /// 拉一页并落库（页内按开始时刻升序落，日志顺序稳定）。WHOOP 的错误原样抛出（`WhoopReadError`），落库的错误也原样抛出。
    private func fetchPage(
        _ resource: BackfillResource, start: Date, end: Date, nextToken: String?,
        sleepStarts: [SleepID: Date], at timestamp: Date
    ) async throws -> FetchedPage {
        var changed = false
        switch resource {
        case .sleeps:
            let page = try await whoop.sleepPage(start: start, end: end, nextToken: nextToken)
            for record in page.records.sorted(by: { ($0.start, $0.sleepID.rawValue) < ($1.start, $1.sleepID.rawValue) }) {
                changed = try await store.ingest(sleep: record, fetchedAt: timestamp) != .unchanged || changed
            }
            return FetchedPage(
                count: page.records.count, naps: page.records.filter(\.isNap).count,
                oldestStart: page.records.map(\.start).min(), nextToken: page.nextToken, changed: changed
            )
        case .recoveries:
            let page = try await whoop.recoveryPage(start: start, end: end, nextToken: nextToken)
            for record in page.records.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
                changed = try await store.ingest(recovery: record, fetchedAt: timestamp) != .unchanged || changed
            }
            let starts = page.records.compactMap { sleepStarts[$0.sleepID] }
            return FetchedPage(
                count: page.records.count, naps: 0, oldestStart: starts.min(), nextToken: page.nextToken, changed: changed,
                scored: page.records.filter(\.scoreState.hasScore).count
            )
        case .cycles:
            let page = try await whoop.cyclePage(start: start, end: end, nextToken: nextToken)
            for record in FeatureRowBuilder.sortedByStart(page.records) {
                changed = try await store.ingest(cycle: record, fetchedAt: timestamp) != .unchanged || changed
            }
            return FetchedPage(
                count: page.records.count, naps: 0, oldestStart: page.records.map(\.start).min(),
                nextToken: page.nextToken, changed: changed
            )
        case .workouts:
            let page = try await whoop.workoutPage(start: start, end: end, nextToken: nextToken)
            for record in page.records.sorted(by: { ($0.start, $0.workoutID.rawValue) < ($1.start, $1.workoutID.rawValue) }) {
                _ = try await store.ingest(whoopWorkout: record, fetchedAt: timestamp)
            }
            // 锻炼不进引擎：落库有变化也不算「改变了历史」（不因它全量重放、重结算）。
            return FetchedPage(
                count: page.records.count, naps: 0, oldestStart: page.records.map(\.start).min(),
                nextToken: page.nextToken, changed: false
            )
        }
    }

    /// 同一处连续被拒的兜底（回填不能永远挡着追赶）：连续 `BackfillPlanner.cursorResetAfterFailures` 次 → 丢掉游标，
    /// 这一类从最新一页重拉（游标可能过期或属于断开前的另一个账号；重拉的页 `.unchanged`、计入页数上限）；连续
    /// `abandonResourceAfterFailures` 次 → 放弃这一类，记截断，连续计数清零，后面的资源照拉。返回 true = 这一类已放弃。
    /// 只由 `.rejected` 调：瞬时失败（离线、超时、5xx）说明不了游标坏了，不计（类型注释「不会永远卡住」）。
    private func abandonIfStuck(_ progress: inout BackfillProgress, resource: BackfillResource) -> Bool {
        progress.failureStreak += 1
        if progress.failureStreak >= BackfillPlanner.abandonResourceAfterFailures {
            progress[resource].isDone = true
            progress[resource].isTruncated = true
            progress.failureStreak = 0
            logger.error(
                "回填 \(resource.rawValue, privacy: .public) 连续被拒 \(BackfillPlanner.abandonResourceAfterFailures, privacy: .public) 次，放弃这一类没拉完的部分"
            )
            return true
        }
        if progress.failureStreak >= BackfillPlanner.cursorResetAfterFailures, progress[resource].nextToken != nil {
            progress[resource].nextToken = nil
            logger.notice("回填 \(resource.rawValue, privacy: .public) 的游标连续被拒，丢掉游标从最新一页重拉")
        }
        return false
    }

    /// WHOOP 的错误记进进度。429 与 5xx 也算一次请求（打到了 WHOOP），429 暂停到重置之后（注入了闸时按闸：含退避与抖动）；5xx 在注入了
    /// 闸时按退避暂停、否则下次触发就重试；其余不计、不暂停。
    private func note(_ error: WhoopReadError, in progress: inout BackfillProgress, at timestamp: Date) {
        switch error {
        case .rateLimited(let resetAfter):
            progress.requestsUsed += 1
            let wait = traffic?.noteRateLimited(serverWait: resetAfter) ?? resetAfter
            progress.pausedUntil = timestamp.addingTimeInterval(max(0, wait))
            progress.issue = .whoopRateLimited
        case .serverError:
            progress.requestsUsed += 1
            if let wait = traffic?.noteServerError() { progress.pausedUntil = timestamp.addingTimeInterval(wait) }
            progress.issue = .whoopTransient
        case .notConnected:
            progress.issue = .whoopNotConnected
        case .needsReauthorization:
            progress.issue = .whoopNeedsReauthorization
        case .transient:
            progress.issue = .whoopTransient
        case .rejected:
            progress.issue = .whoopRejected
        }
        progress.issueDetail = String(describing: error)
    }

    // MARK: - 锻炼补拉

    /// 类型注释「锻炼补拉」：回填早已完成（或不需要）、锻炼还没拉完时单独拉锻炼一类。一页都没拉到之前窗口对齐到这次运行。
    /// 停下（限流、未连接、瞬时失败、被拒）时进度已存，下次触发接着拉。
    private func backfillWorkouts(_ progress: inout BackfillProgress, at timestamp: Date) async throws {
        if progress[.workouts].pages == 0, progress.workoutsWindowEnd != timestamp {
            let window = BackfillPlanner.window(endingAt: timestamp)
            progress.workoutsWindowStart = window.lowerBound
            progress.workoutsWindowEnd = window.upperBound
        }
        let finished = try await fetchWhoop(&progress, resources: [.workouts], at: timestamp)
        try await save(progress)
        let state = progress[.workouts]
        if finished {
            let note = state.isTruncated ? "（截断）" : ""
            logger.notice("锻炼补拉完成：\(state.records, privacy: .public) 条、\(state.pages, privacy: .public) 页\(note, privacy: .public)")
        } else {
            let issue = progress.issue?.rawValue ?? "—"
            logger.notice("锻炼补拉停下：\(issue, privacy: .public)，下次触发接着拉")
        }
    }

    // MARK: - 第 2 步：HealthKit 日聚合

    /// 这一遍读到的日聚合（按目标顺序）、失败数、延后的原因（锁屏 / 来源缓存未就绪）、从头连续读完（成功或失败）的目标数。
    private struct DailyReads {
        var records: [AppleDailyRecord] = []
        var failures = 0
        var deferral: (issue: BackfillIssue, detail: String)?
        /// 目标从下标 0 起连续读完（成功，或读失败但不是延后）的个数：延后时并发在飞的几个可能越过第一个没读成的，断点只能记到连续段的末尾。
        var completedPrefix = 0
    }

    /// 返回 true = 这一遍跑完（失败的周期计数、不重试）；false = 延后（已读到的照样落库，下一遍只查还没有日聚合的周期）。
    /// `since`：有限历史的界（类型注释「有限历史」）；窗起点早于它的周期不读，计入 `dailiesBeforeAuthorizedHistory`。
    private func aggregateDailies(_ progress: inout BackfillProgress, since: Date?, at timestamp: Date) async throws -> Bool {
        // 主睡眠入睡可早于周期开始半小时（`DayBoundary.onsetTolerance`），日聚合的窗口起点是主睡眠 end：多看一天，宁宽勿窄。
        let lookback = progress.windowStart.addingTimeInterval(-86_400)
        let cycles = try await store.cycles(from: progress.windowStart, to: .distantFuture)
        let sleeps = try await store.sleeps(from: lookback, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let existing = Self.windows(of: try await store.appleDailies(from: lookback, to: .distantFuture))
        let plan = BackfillPlanner.dailyTargets(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, existingWindows: existing
        )
        let authorized = BackfillPlanner.authorizedTargets(plan.targets, since: since)
        let reads = await readDailies(authorized.targets)
        for record in reads.records {
            let outcome = try await store.ingest(appleDaily: record, fetchedAt: timestamp)
            progress.historyChanged = progress.historyChanged || outcome != .unchanged
            progress.dailiesIngested += 1
        }
        if let deferral = reads.deferral {
            progress.issue = deferral.issue
            progress.issueDetail = deferral.detail
            return false
        }
        progress.dailiesUnavailable = plan.unavailable
        progress.dailiesFailed = reads.failures
        progress.dailiesBeforeAuthorizedHistory = authorized.skipped > 0 ? authorized.skipped : nil
        if reads.failures > 0 {
            logger.notice("回填日聚合有 \(reads.failures, privacy: .public) 个周期读失败，不重试")
        }
        if authorized.skipped > 0 {
            logger.notice("有限历史：回填窗里 \(authorized.skipped, privacy: .public) 个周期的白天早于授权的起点，日聚合不读（是「不知道」，不是「没有」）")
        }
        return true
    }

    /// 并发有界地读日聚合：先发 `healthConcurrency` 个，每回来一个补发一个；第一次撞上锁屏或来源缓存未就绪就不再补发，
    /// 等在飞的回来。结果按目标顺序排好（落库顺序与并发无关）。
    private func readDailies(_ targets: [(cycleID: CycleID, window: Range<Date>)]) async -> DailyReads {
        guard !targets.isEmpty else { return DailyReads() }
        let health = self.health
        var results = [Result<AppleDailyRecord, any Error>?](repeating: nil, count: targets.count)
        var deferral: (issue: BackfillIssue, detail: String)?
        await withTaskGroup(of: (Int, Result<AppleDailyRecord, any Error>).self) { group in
            var next = 0
            func submit(_ index: Int) {
                let target = targets[index]
                group.addTask {
                    do {
                        return (index, .success(try await health.appleDaily(for: target.cycleID, window: target.window)))
                    } catch {
                        return (index, .failure(error))
                    }
                }
            }
            while next < min(BackfillPlanner.healthConcurrency, targets.count) {
                submit(next)
                next += 1
            }
            for await (index, result) in group {
                results[index] = result
                if case .failure(let error) = result, deferral == nil, let issue = Self.deferral(for: error) {
                    deferral = (issue, String(describing: error))
                }
                if deferral == nil, next < targets.count {
                    submit(next)
                    next += 1
                }
            }
        }
        var reads = DailyReads(deferral: deferral)
        // 连续段止于第一个没结果的、或因锁屏 / 缓存未就绪没读成的（它下次要重读，断点不能越过它）。
        reads.completedPrefix = results.firstIndex { result in
            guard let result else { return true }
            if case .failure(let error) = result { return Self.deferral(for: error) != nil }
            return false
        } ?? results.count
        for result in results {
            switch result {
            case .success(let record):
                reads.records.append(record)
            case .failure(let error):
                if Self.deferral(for: error) == nil { reads.failures += 1 }
            case nil:
                break
            }
        }
        // 延后的这一遍不计失败：下一遍这些周期还没有日聚合，会再查。
        if deferral != nil { reads.failures = 0 }
        return reads
    }

    /// 锁屏与来源缓存未就绪是「稍后再读」，不是失败。早于有限历史的界（挑目标与读之间界变了）是读不到，按失败计、不重试。
    private static func deferral(for error: any Error) -> BackfillIssue? {
        switch error as? HealthSourceError {
        case .protectedDataUnavailable: .healthLocked
        case .sourceCacheNotReady: .healthNotReady
        case .beforeAuthorizedHistory, nil: nil
        }
    }

    // MARK: - 第 3 步：重放与收尾

    private func finish(
        _ progress: inout BackfillProgress, engine: (any EngineRunning)?, started: Date
    ) async throws -> BackfillRunResult {
        if progress.historyChanged {
            if let target = try await latestClosedCycle() {
                guard let engine else {
                    progress.issue = .engineUnavailable
                    progress.issueDetail = nil
                    return try await pause(progress, started: started)
                }
                do {
                    _ = try await engine.run(upTo: target.cycleID, forceReplay: true, earliestChange: nil)
                    progress.replayedUpTo = target.cycleID.rawValue
                } catch {
                    progress.failureStreak += 1
                    progress.issueDetail = String(describing: error)
                    guard progress.failureStreak >= BackfillPlanner.replayAttempts else {
                        progress.issue = .replayFailed
                        return try await pause(progress, started: started)
                    }
                    // 连续几次都重放不了：不再挡着追赶。回填插进了更早的周期，下一次结算的引擎运行会因快照的行错位自己全量重放。
                    logger.error(
                        "回填后的全量重放连续失败 \(BackfillPlanner.replayAttempts, privacy: .public) 次，不再等：\(String(describing: error), privacy: .public)"
                    )
                }
            }
            // 本周的周更估计是回填之前按薄历史算的：作废，下一次结算用回填后的整表账本重算本周（类型注释「年龄账本」）。
            try await store.deleteState(featureKey: AgeService.weeklyFeatureKey)
        }
        let completedAt = now()
        advance(&progress, to: .completed)
        progress.completedAt = completedAt
        progress.activeSeconds += max(0, completedAt.timeIntervalSince(started))
        let event = BackfillEvent(progress: progress, completedAt: completedAt)
        // 先落事件、再把进度记成完成：进度存成完成之后就不会再补这条事件。
        try await store.appendEvent(
            cycleID: progress.replayedUpTo ?? "", kind: Self.eventKind, detail: try Self.encoder.encode(event), at: completedAt
        )
        try await save(progress)
        logger.notice(
            "首次回填完成：周期 \(event.cycles, privacy: .public)、睡眠 \(event.sleeps, privacy: .public)、recovery \(event.recoveries, privacy: .public)、日聚合 \(event.appleDailies, privacy: .public)，请求 \(event.requestsUsed, privacy: .public)/\(event.requestAllotment, privacy: .public)"
        )
        return .completed(event)
    }

    // MARK: - 日聚合修订

    /// 类型注释「日聚合修订」。返回这次完成的各项累计重拉且有变化的条数（早已做过的那一项记 0）；nil = 这次没做完（锁屏、来源缓存
    /// 未就绪、没有引擎、重放抛错），已做的部分存进进度，下次触发接着做。
    /// `since`：有限历史的界（类型注释「有限历史」）；四项都只重读窗起点不早于它的日聚合，界之前的行原样留着（跳过过就记下，放开后整体再做）。
    private func reviseDailies(
        _ progress: inout BackfillProgress, engine: (any EngineRunning)?, since: Date?, at timestamp: Date
    ) async throws -> (windows: Int, restingHeartRates: Int, appleSources: Int)? {
        let windowsPending = progress.dailyWindowRevision != BackfillPlanner.dailyWindowRevision
        let sourcesPending = progress.appleSourceRevision != BackfillPlanner.appleSourceRevision
        let restingPending = progress.restingHeartRateRevision != BackfillPlanner.restingHeartRateRevision
        let fieldsPending = progress.appleFieldsRevision != BackfillPlanner.appleFieldsRevision
        // 第 2 项这一趟从头读（没有断点）才涵盖第 4 项：断点之前的那些可能是升级之前读的，没有补充字段。
        let sourcesRereadAll = sourcesPending && progress.appleSourceCursor == nil
        if windowsPending {
            let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
            let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
            let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
            let existing = Self.windows(of: try await store.appleDailies(from: .distantPast, to: .distantFuture))
            // 只修订已有的记录；库里没有日聚合的周期归日常结算与回填第 2 步，这里不补。
            let stale = authorized(BackfillPlanner.dailyTargets(
                cycles: cycles, sleeps: sleeps, recoveries: recoveries, existingWindows: existing
            ).targets.filter { existing[$0.cycleID] != nil }, since: since, into: &progress, label: "白天窗口径修订")
            guard try await refetch(stale, into: &progress, counter: \.dailyWindowsRevised, label: "白天窗口径修订", at: timestamp) else {
                return nil
            }
        }
        if sourcesPending {
            let targets = authorized(BackfillPlanner.appleSourceTargets(
                dailies: try await store.appleDailies(from: .distantPast, to: .distantFuture), after: progress.appleSourceCursor
            ), since: since, into: &progress, label: "来源分类重读")
            guard try await refetch(
                targets, into: &progress, counter: \.appleSourcesRevised, label: "来源分类重读", at: timestamp, cursor: \.appleSourceCursor
            ) else {
                return nil
            }
        }
        // 同一趟里刚把全部日聚合整条重读过（第 2 项）：缺 RHR 的就是真没有，不再拉第二遍。
        if restingPending && !sourcesPending {
            let window = BackfillPlanner.window(endingAt: timestamp)
            let missing = authorized(BackfillPlanner.restingHeartRateTargets(
                dailies: try await store.appleDailies(from: window.lowerBound, to: .distantFuture), now: timestamp
            ), since: since, into: &progress, label: "日间静息心率补拉")
            guard try await refetch(missing, into: &progress, counter: \.restingHeartRatesRevised, label: "日间静息心率补拉", at: timestamp) else {
                return nil
            }
        }
        // 第 4 项：只补补充字段（类型注释「日聚合修订」）；第 2 项这一趟从头整条重读过就被它涵盖。
        if fieldsPending && !sourcesRereadAll {
            let dailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
            let targets = authorized(
                BackfillPlanner.appleFieldsTargets(dailies: dailies, after: progress.appleFieldsCursor),
                since: since, into: &progress, label: "补充字段重读"
            )
            guard try await refetch(
                targets, into: &progress, counter: \.appleFieldsRevised, label: "补充字段重读", at: timestamp, cursor: \.appleFieldsCursor,
                supplementaryOnly: Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { first, _ in first })
            ) else {
                return nil
            }
        }
        if progress.dailyWindowReplayPending == true {
            guard let engine else {
                try await save(progress)
                return nil
            }
            if let target = try await latestClosedCycle() {
                do {
                    _ = try await engine.run(upTo: target.cycleID, forceReplay: true, earliestChange: nil)
                } catch {
                    try await save(progress)
                    logger.error("日聚合修订后的全量重放失败，下次重试：\(String(describing: error), privacy: .public)")
                    return nil
                }
            }
            try await store.deleteState(featureKey: AgeService.weeklyFeatureKey)
            progress.dailyWindowReplayPending = nil
        }
        if windowsPending { progress.dailyWindowRevision = BackfillPlanner.dailyWindowRevision }
        if sourcesPending {
            progress.appleSourceRevision = BackfillPlanner.appleSourceRevision
            progress.appleSourceCursor = nil
        }
        if restingPending { progress.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision }
        if fieldsPending {
            progress.appleFieldsRevision = BackfillPlanner.appleFieldsRevision
            progress.appleFieldsCursor = nil
        }
        try await save(progress)
        return (
            windows: windowsPending ? progress.dailyWindowsRevised ?? 0 : 0,
            restingHeartRates: restingPending ? progress.restingHeartRatesRevised ?? 0 : 0,
            appleSources: sourcesPending ? progress.appleSourcesRevised ?? 0 : 0
        )
    }

    /// 修订的一项：重拉 `targets`、落库，有变化的条数累加进 `counter` 并记「待重放」。返回 false = 延后（锁屏、来源缓存未就绪；
    /// 已读到的照样落库、进度已存）。读失败的周期不重试（与回填第 2 步同一处理）。
    /// `cursor`（来源分类重读、补充字段重读）：把从头连续读完的最后一个目标记成断点，延后之后从它之后接着读。
    /// `supplementaryOnly`（补充字段重读，裁定 R-P7-G5）：库里的原记录，按周期号；给了就只把读到的补充字段并进原记录再落库
    ///（原有六个量不动），只补了不进引擎的补充字段时**不**记「待重放」；进引擎行的补充字段（`AppleDailyRecord.engineFieldsMatch`：
    /// T13 的零步心率、T18 的步行心率、心率恢复与锻炼气温、T33b 的白天负荷）变了照记——引擎行变了。库里没有原记录的读数不落（这一项只补已有的）。
    private func refetch(
        _ targets: [(cycleID: CycleID, window: Range<Date>)], into progress: inout BackfillProgress,
        counter: WritableKeyPath<BackfillProgress, Int?>, label: String, at timestamp: Date,
        cursor: WritableKeyPath<BackfillProgress, BackfillDailyCursor?>? = nil,
        supplementaryOnly stored: [CycleID: AppleDailyRecord]? = nil
    ) async throws -> Bool {
        guard !targets.isEmpty else { return true }
        let reads = await readDailies(targets)
        var changed = 0
        var engineRowsChanged = false
        for record in reads.records {
            let written: AppleDailyRecord
            if let stored {
                guard let existing = stored[record.cycleID] else { continue }
                written = existing.withSupplementaryFields(from: record)
                if !existing.engineFieldsMatch(written) { engineRowsChanged = true }
            } else {
                written = record
            }
            if try await store.ingest(appleDaily: written, fetchedAt: timestamp) != .unchanged { changed += 1 }
        }
        if changed > 0 {
            progress[keyPath: counter] = (progress[keyPath: counter] ?? 0) + changed
            // 只补了不进引擎的补充字段：不要求重放；进引擎行的补充字段变了（T13 / T18 / T33b）照记。
            if stored == nil || engineRowsChanged { progress.dailyWindowReplayPending = true }
        }
        if let cursor, reads.completedPrefix > 0 {
            let last = targets[reads.completedPrefix - 1]
            progress[keyPath: cursor] = BackfillDailyCursor(windowStart: last.window.lowerBound, cycleID: last.cycleID)
        }
        logger.notice(
            "\(label, privacy: .public)：\(targets.count, privacy: .public) 条日聚合待重拉，读到 \(reads.records.count, privacy: .public) 条、有变化 \(changed, privacy: .public) 条"
        )
        if let deferral = reads.deferral {
            try await save(progress)
            logger.notice("\(label, privacy: .public)延后：\(deferral.issue.rawValue, privacy: .public)")
            return false
        }
        return true
    }

    // MARK: - Health allowed late

    /// Type doc, "Health allowed late": the progress of the backfill that starts over because a completed one, which had found no night
    /// that counts, would find one now. nil: nothing to look for, a source that does not read HealthKit, still no such night, or a look
    /// that failed; the next run looks again.
    private func restartedByLateAccess(_ finished: BackfillProgress, at timestamp: Date) async -> BackfillProgress? {
        guard let window = BackfillPlanner.lateAccessWindow(after: finished, now: timestamp),
              await whoop.historyAccessWidened(),
              let page = try? await whoop.recoveryPage(start: window.lowerBound, end: window.upperBound, nextToken: nil),
              page.records.contains(where: \.scoreState.hasScore) else { return nil }
        return BackfillPlanner.lateAccessRestart(after: finished, now: timestamp)
    }

    // MARK: - 有限历史

    /// 类型注释「有限历史」：查这次的界，与进度里记的比；变了就记下、落一条 `apple.limitedHistory`，往前放了（放开）就补读
    ///（`reopenForWidenedHistory`）。返回这次挑日聚合目标用的界。查不到（锁屏、出错）沿用记下的界、什么也不改——「这次没查到」
    /// 不能当成「放开了」。
    private func applyAuthorizedHistory(_ progress: inout BackfillProgress, at timestamp: Date) async throws -> Date? {
        let previous = progress.authorizedHistorySince
        let current: Date?
        do {
            current = try await health.earliestAuthorizedDate()
        } catch {
            logger.notice("查询有限历史的起点失败，沿用记下的界：\(String(describing: error), privacy: .public)")
            return previous
        }
        guard current != previous else { return current }
        progress.authorizedHistorySince = current
        let reason = current.map { $0.formatted(.iso8601) } ?? SettlementDegradation.limitedHistoryLiftedReason
        // 先落事件、再存进度：存失败时下次还会再比出不同、再落一条（重复好过漏掉）。
        try await store.recordDegradation(
            cycleID: CycleID(""), key: SettlementDegradation.limitedHistory, reason: reason, at: timestamp
        )
        if let previous, BackfillPlanner.authorizedHistoryWidened(from: previous, to: current) {
            await reopenForWidenedHistory(&progress, previous: previous, at: timestamp)
        }
        try await save(progress)
        logger.notice(
            "有限历史的界变了：\(previous.map { $0.formatted(.iso8601) } ?? "完整历史", privacy: .public) → \(reason, privacy: .public)"
        )
        return current
    }

    /// 有限历史往前放了（放开）：之前因界跳过的读得到了，补读一次。
    /// - 修订跳过过库里已有的日聚合 → 四项修订的版本与断点清掉，回填完成之后整体再做一次（只读本机 HealthKit）。
    /// - 判为不需要（换机导入过）的回填不重开：它没跑过第 2 步，没有因界跳过的日聚合。
    /// - Apple 夜间来源（`WhoopBackfillReading.historyAccessWidened()` 为 true，读过的窗已作废）：界之前的夜从没落过库
    ///  （`HealthKitSource.appleNights` 不出入睡早于「界 + 并段间隙」的夜），这段落进回填窗时回填从头再来——
    ///   窗口对齐到这次运行（解锁补齐的下限照留），不发 WHOOP 请求，已有的夜落库是 `.unchanged`。
    /// - WHOOP：周期早已落库，只缺日聚合 → 第 2 步因界跳过过周期时，已完成或等着重放的回填回到第 2 步（原窗口，按新的界挑目标）；
    ///   已完成的清掉「历史变了」，只有这次补进来的日聚合才要求重放。还在第 1、2 步的照常往下走（第 2 步每次按当时的界挑目标）。
    private func reopenForWidenedHistory(_ progress: inout BackfillProgress, previous: Date, at timestamp: Date) async {
        if progress.revisionsSkippedBeforeAuthorizedHistory == true {
            progress.dailyWindowRevision = nil
            progress.restingHeartRateRevision = nil
            progress.appleSourceRevision = nil
            progress.appleSourceCursor = nil
            progress.appleFieldsRevision = nil
            progress.appleFieldsCursor = nil
            progress.revisionsSkippedBeforeAuthorizedHistory = nil
            logger.notice("有限历史放开：日聚合的四项修订整体再做一次")
        }
        let readsHealthKit = await whoop.historyAccessWidened()
        guard progress.phase != .notNeeded else { return }
        if readsHealthKit {
            guard previous.addingTimeInterval(HealthKitSource.authorizedHistoryNightMargin) > progress.windowStart else { return }
            progress = BackfillPlanner.startedOver(after: progress, now: timestamp)
            logger.notice("有限历史放开：Apple 夜间来源的回填从头再来")
        } else if (progress.dailiesBeforeAuthorizedHistory ?? 0) > 0, progress.phase == .completed || progress.phase == .replay {
            if progress.phase == .completed {
                progress.historyChanged = false
                progress.replayedUpTo = nil
                progress.completedAt = nil
            }
            advance(&progress, to: .health)
            logger.notice("有限历史放开：回填回到 HealthKit 日聚合一步，补读界之前的周期")
        }
    }

    /// 修订的目标过有限历史这一道（`BackfillPlanner.authorizedTargets`）；跳过了就记下，放开之后修订整体再做一次。
    private func authorized(
        _ targets: [(cycleID: CycleID, window: Range<Date>)], since: Date?, into progress: inout BackfillProgress, label: String
    ) -> [(cycleID: CycleID, window: Range<Date>)] {
        let result = BackfillPlanner.authorizedTargets(targets, since: since)
        if result.skipped > 0 {
            progress.revisionsSkippedBeforeAuthorizedHistory = true
            logger.notice("\(label, privacy: .public)：有限历史，界之前的 \(result.skipped, privacy: .public) 条日聚合不重读、原样留着")
        }
        return result.targets
    }

    /// 库里日聚合的窗口，按周期号键控（同一周期只有一行；万一重复取第一条）。
    private static func windows(of dailies: [AppleDailyRecord]) -> [CycleID: Range<Date>] {
        Dictionary(dailies.map { ($0.cycleID, $0.windowStart..<$0.windowEnd) }, uniquingKeysWith: { first, _ in first })
    }

    /// 全量重放的目标：库里最后一个已闭合周期（按开始时刻）。
    private func latestClosedCycle() async throws -> CycleRecord? {
        try await store.cycles(from: .distantPast, to: .distantFuture).last { $0.end != nil }
    }

    // MARK: - 进度行

    /// 库里有开始早于门槛的周期 → 已有覆盖回填窗的历史。
    private func historyCoversWindow(now: Date) async throws -> Bool {
        try await store.observationCount(kind: .cycle, before: BackfillPlanner.coverageThreshold(now: now)) > 0
    }

    private func loadProgress() async throws -> BackfillProgress? {
        guard let stored = try await store.loadState(featureKey: Self.featureKey) else { return nil }
        guard stored.engineVersion == Self.progressVersion else {
            logger.notice("回填进度行版本 \(stored.engineVersion, privacy: .public) 不认识，按没判定过重判")
            return nil
        }
        do {
            return try Self.decoder.decode(BackfillProgress.self, from: stored.data)
        } catch {
            logger.error("回填进度解不开，按没判定过重判：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// `updatedAt = .distantPast`：不是周期状态。
    private func save(_ progress: BackfillProgress) async throws {
        try await store.saveState(
            featureKey: Self.featureKey, payload: try Self.encoder.encode(progress),
            engineVersion: Self.progressVersion, at: .distantPast
        )
    }
}
