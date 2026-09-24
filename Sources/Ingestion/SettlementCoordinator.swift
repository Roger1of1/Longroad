import AgeEngine
import Foundation
import HealthKitSource
import ModelEngine
import os
import Storage
import VitalsCore

/// WHOOP 读取的抽象，便于测试。
public protocol WhoopReading: Sendable {
    /// `/v2/cycle?limit=2` 那一页，原样返回、顺序不保证。清晨就是今早这个**进行中**的周期
    /// 加刚闭合的上一个周期。挑「要结算的」用 `CycleSelection.latest`（规格 4.3：WHOOP 周期 =
    /// 主睡眠入睡 → 下次入睡，recovery 属周期首）；挑「昨天」用 `CycleSelection.previous`——
    /// 结算进行中周期 N 时，Apple 白天聚合的对象是 N−1 的白天（规格 4.4「昨日行为项」）。
    /// 整页都要落库：刚闭合的 N−1 在这一页里第一次带上 `end` 与最终 strain。
    func recentCycles() async throws -> [CycleRecord]
    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord?
    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord]
    /// `/v2/cycle?start=…` 分页拉齐（阶段 3 Task 11 追赶：库里最后一个已闭合周期之后缺了周期时用）。
    func cycles(start: Date, end: Date?) async throws -> [CycleRecord]
    /// `/v2/activity/workout?start=…` 分页拉齐（阶段 4 收口：与周期、睡眠同批拉，落为原始观测，动作 D 的采纳判定用）。
    func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord]
}

/// 从 WhoopClient 的错误里只暴露编排器关心的五类（分类见 `WhoopAPIAdapter`）。
public enum WhoopReadError: Error, Sendable, Equatable {
    /// 没有 client ID：从没连过，或本人在设置页断开了 WHOOP。与「需要重新授权」分开：它不落标志行、还解除挂着的标志。
    case notConnected
    case needsReauthorization
    case rateLimited(resetAfter: TimeInterval)
    /// 没得到 WHOOP 的答复（离线、超时、连接中断）或 WHOOP 5xx：过一会儿原样重试就会好。
    case transient
    /// WHOOP 答复了却拒绝了这次请求（401 / 429 之外的 4xx，含 404）或回包解不开：原样重试多半还是这样。
    /// 日常结算与 `.transient` 同样处理（等下一个触发）；首次启动回填据此认定游标坏了（`BackfillService`）。
    case rejected
}

/// HealthKit 侧的白天聚合（阶段 2 计划 R-16-4）。生产实现是 `HealthKitSummaryAdapter`。
///
/// 「读不到」（未授权、来源缓存未就绪、查询失败）原样抛出，由编排器落 `degraded` 事件；
/// 实现不得把错误压成 0 或 nil（承接清单第一节第 3 条的失败场景）。
public protocol HealthSummarising: Sendable {
    /// 一个周期白天窗口 [主睡眠 end, min(cycle.end, 主睡眠 end + 18 h))（`DayBoundary.daytimeWindow`）的 Apple 日聚合。`heartSampleCount` 是窗口内
    /// 有 Apple Watch 心率样本的 5 分钟桶数（R-16-1），没有手表来源时为 nil、有来源但没样本时为 0。
    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord

    /// `[from, to)` 内 Apple Watch 的逐条 VO2 max 估计（mL/kg/min），按时刻升序（阶段 3 Task 11：年龄引擎的 60 日均值）。
    /// 没有手表来源时空数组；读不到（未授权、缓存未就绪）照抛。
    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]
}

/// 把四级触发收敛成一次幂等的结算。
///
/// 结算对象是清晨的**进行中**周期 N（规格 4.3 / R-1-1）：它的 recovery 是今早这份、主睡眠是昨夜那觉。
/// 「昨天的白天」是上一个周期 N−1 的白天窗（`DayBoundary.daytimeWindow`：起床到下一次入睡，最长 18 h），Apple 行为项在那里聚合。
///
/// 阶段 2（Task 17）起，每次结算前先让引擎推进到周期 N（R-17-1）；引擎输出的标签写进
/// `DailySettlement.contextLabels`；引擎失败不影响结算。
///
/// # 什么时候 `forceReplay`（承接清单 I1，引擎增量前置条件 iii）
///
/// 引擎只能从头重放或推进一天；**已处理过的行**多了新观测就必须整段重放。编排器收集四处 ingest 的返回值
///（`IngestChanges`）并分成两类：
/// - **历史变了**：这一页里**别的**周期 `.replaced`（上一周期 N−1 闭合，第一次带上 `end` 与最终 strain）、
///   目标主睡眠**之外**的睡眠 `.replaced`（回看窗内的编辑重算）、Apple 日聚合落库结果 ≠ `.unchanged`
///   （N−1 的白天今天才能聚合：首次 `.inserted`；手表晚同步补齐：`.replaced`）→ 每条跑引擎的路径都 `forceReplay`。
///   WHOOP 模型下「正常的一天」因此就是一次 `forceReplay`（带 `earliestChange` = N−1 的开始时刻，引擎从检查点续跑）。
/// - **目标自己变了**：目标周期的 cycle / 主睡眠 / recovery `.replaced`。目标行若还没被引擎处理过
///   （正常日更、PENDING → SCORED），它的变化不影响快照，`forceReplay` 只会多一次白重放；若已处理过
///   （临时结算之后打分、回填），目标下标 ≤ `lastDayIndex`，引擎自己判「目标已处理」而重放。
///   只有 `.alreadySettled`（目标一定已处理、结算记录不动）要把它也算进去——这正是 I1 的失败场景。
///
/// 审查第三步 S1：每次跑引擎都另带 `IngestChanges.earliestChange`（这次触发里最早变化的时刻），引擎在 `forceReplay` /
/// 目标已处理时据此从变化之前的检查点续跑，结果与全量重放逐位相同；正常的一天因此只推进两天而不是整段重放。
///
/// 重放信号只在 ingest 那一刻出现一次（下次再拉就是 `.unchanged`）。不跑引擎到目标周期的两条路径
/// （PENDING 等重试、找不到主睡眠）若丢掉它，之后的增量会在已变的历史上推进（前置条件 iii 静默失效），
/// 而且日日重复——所以这两条路径在历史已变时先把引擎重放到**上一周期**，目标周期留给之后的增量。
///
/// # 阶段 3 Task 11 加的四件事
///
/// - **年龄与微生命**：写结算前调 `age.settle(...)`（`AgeService`），把 `AgeSettlement` 展开进 28 个字段（`writeSettlement`）。
/// - **追赶与补拉**（承接清单第一节第 1 条）：这一页落完之后、跑引擎之前，按 `CatchUpPlanner` 分页拉齐缺口周期与睡眠、
///   补拉未打分的 recovery；任何 `.inserted` / `.replaced` 都进 `historyChanged`。受当地日请求预算约束（`WhoopRequestBudget`）。
/// - **并发合并**（第 6 条）：`settle` 用 actor 内的在飞 `Task` 复用结果。
/// - **「需要重新授权」标志**：WHOOP 抛 `needsReauthorization` 时落一条 `EventLogEntry.whoopReauthKey` 的 degraded 事件
///   （只在翻转时落），令牌恢复后落一条 resolved；每次翻转随后写标志行 `EngineStateRecord.whoopReauthFeatureKey`
///   （审查第三步 S1 第 4 条：widget 与场景合成 O(1) 读它，事件照写供复盘）。WHOOP 未连接（没填凭据、或在设置里断开，
///   `WhoopReadError.notConnected`）不是需要重新授权：不落标志，挂着的标志按「已解除」写回 false，本次 `.noData`。
///
/// # 阶段 4 收口：WHOOP 锻炼
///
/// 每次触发在追赶之后拉一次 `/v2/activity/workout?start=周期起点 − 48 h`（与睡眠同一个回看窗，覆盖事后编辑与晚同步），逐条按
/// `updated_at` 幂等落库（`VitalsStore.ingest(whoopWorkout:)`）。锻炼不进引擎，落库结果不进 `IngestChanges`。
/// 请求预算：计入 `WhoopRequestBudget`，但与分页追赶一样只在当日还有余量时才拉（主路径的周期、睡眠、recovery 不受阻，锻炼受阻）——
/// 每次触发多 1 次，当日计数因锻炼本身至多到 12（规格 11.3 的 12 次里本来就含锻炼 1 次）；用尽了等次日第一次触发，48 h 的回看窗
/// 把前一天的锻炼补上。拉取失败（离线、限流、被拒、scope 缺失）只记日志、不影响结算。
///
/// # 首次启动回填（规格 11.3，`BackfillService`）
///
/// - **回填进行中不做追赶与补拉**：`backfill`（`BackfillGating`）说挡就跳过 `performCatchUp`——分页追赶与 recovery 补拉拉的
///   正是回填这段历史，两边一起拉只是重复请求。主路径（这一页、48 小时睡眠、目标 recovery）照常；回填完成或不需要之后日常路径照旧。
/// - **回填之后的重结算**（`SettlementTrigger.backfill`）：回填完成、改变了历史之后触发中枢按它结算一次。当天已结算且来源未变时
///   平常是 `.alreadySettled`，这个触发改为重写（结算事件记 `backfill → rebuilt`，返回 `.corrected`），让今天的年龄（`_ageWeekly`
///   已被回填作废、本周按整表账本重算）与状态项用上回填后的历史，而不是等到明天。引擎这里只推进：回填已经全量重放到最后一个已闭合
///   周期，目标（进行中周期）没处理过就是增量；万一处理过（目标本身已闭合），带上目标的开始时刻从检查点续跑——不再全量重放第二次。
///   这个触发不并进在飞的普通结算（等它跑完再跑自己的一次），否则拿不到重写；普通触发照旧并进在飞的任何一次。
///
/// # 设备锁定（规格 11.5 与第 12 节故障表「设备锁定时后台唤醒 → 静默退出」）
///
/// 锁屏时 WHOOP（令牌 AfterFirstUnlock、进程内缓存）与存储（默认保护级）都能用，只有 HealthKit 读不到。Apple 日聚合抛
/// `HealthSourceError.protectedDataUnavailable` 时**不写结算**（正式、临时、修正都不写）、不落 `heartSampleCount.unavailable`，
/// 本次返回 `.noData`：写下去的话，「读不到」会被当成「昨天没戴表」定稿（`watchWornYesterday = false`、缺昨日步数、`partial`），
/// 解锁后来源戳没变走 `.alreadySettled`，这一天再也补不上。ingest 与引擎照常：这一次 ingest 才出现一次的重放信号不能丢，
/// 引擎只读库。`.alreadySettled` 与等打分两条路径本来就不写，照旧。解锁后的触发 3 按完整数据结算。
public actor SettlementCoordinator {
    /// 规格 11.3：每次触发拉 `start` = 周期起始（= 主睡眠入睡时刻）− 48 小时，覆盖编辑重算与 nap。
    public static let lookbackWindow: TimeInterval = 48 * 3600
    /// 追赶事件的种类（阶段 3 计划「命名与版本」表）。
    public static let catchUpEventKind = "catchUp"
    /// 结算事件的种类（detail = `SettlementEvent`）。
    public static let settlementEventKind = "settlement"

    /// 编排器写的全部 JSON（阶梯、结算事件、追赶事件）共用一个 `.sortedKeys` 编码器，与 `EngineService` / `AgeService`
    /// 同一约定：同一内容在任何进程里编出同一串字节。
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private let whoop: any WhoopReading
    private let store: VitalsStore
    private let health: any HealthSummarising
    private let engine: any EngineRunning
    /// 阶段 3 Task 11：年龄与微生命。nil = 阶段 2 的骨架结算（微生命 0、「校准中」）。
    private let age: (any AgeSettling)?
    private let budgetStore: (any WhoopRequestBudgetStoring)?
    /// 首次启动回填的闸：未完成时不做追赶与补拉。nil = 没接回填（测试、阶段 3 之前的组合），追赶照旧。
    private let backfill: (any BackfillGating)?
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "settlement")

    /// 当地日的 WHOOP 请求计数；首次用到时从 `budgetStore` 读，之后每次记数都写回。
    private var budget: WhoopRequestBudget?
    /// 并发合并（承接清单第一节第 6 条）：在飞的那次结算。有它就等它的结果，不再跑一遍。
    private var inFlight: Task<SettlementResult, Never>?

    /// 阶段 3 Task 11 的完整版本。
    /// - `age`：年龄引擎入口（生产 `AgeService`）。
    /// - `budgetStore`：当地日请求计数的持久化（生产 App Group UserDefaults）；nil = 只在内存里计（测试）。
    /// - `backfill`：首次启动回填的闸（生产 `BackfillService`）；nil = 不看回填，追赶照旧。
    public init(
        whoop: any WhoopReading, store: VitalsStore, health: any HealthSummarising,
        engine: any EngineRunning, age: (any AgeSettling)?,
        budgetStore: (any WhoopRequestBudgetStoring)? = nil,
        backfill: (any BackfillGating)? = nil,
        now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.whoop = whoop
        self.store = store
        self.health = health
        self.engine = engine
        self.age = age
        self.budgetStore = budgetStore
        self.backfill = backfill
        self.now = now
        self.calendar = calendar
    }

    /// 阶段 2 的便捷版本：不接年龄引擎（`age = nil`），结算只落骨架。
    public init(
        whoop: any WhoopReading, store: VitalsStore, health: any HealthSummarising,
        engine: any EngineRunning,
        now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.init(
            whoop: whoop, store: store, health: health, engine: engine, age: nil, budgetStore: nil, backfill: nil,
            now: now, calendar: calendar
        )
    }

    /// 并发合并：前台 + HealthKit 观察者同时触发时，第二个调用等第一个的结果而不是再跑一遍——两次交错运行会让
    /// 晚存的旧快照覆盖新的（承接清单第一节第 6 条）。触发源记的是首个触发的。
    ///
    /// `.backfill`（回填之后的重结算）例外：它要的是「按回填后的历史重写当天」，并进一次普通结算只会拿到 `.alreadySettled`——
    /// 所以它等在飞的那次跑完，再跑自己的一次（仍是串行，不交错）。在飞的清理按任务身份比对：等待者醒来之前原来的发起者
    /// 可能已经起了新的一次，不能把别人的在飞任务清掉。
    public func settle(trigger: SettlementTrigger) async -> SettlementResult {
        if trigger == .backfill {
            while let current = inFlight {
                logger.notice("已有结算在飞，backfill 重结算等它跑完再跑自己的一次")
                _ = await current.value
                if inFlight == current { inFlight = nil }
            }
        } else if let inFlight {
            logger.notice("已有结算在飞，\(trigger.rawValue, privacy: .public) 触发合并进去等它的结果")
            return await inFlight.value
        }
        let task = Task { await self.settleUnmerged(trigger: trigger) }
        inFlight = task
        let result = await task.value
        if inFlight == task { inFlight = nil }
        return result
    }

    private func settleUnmerged(trigger: SettlementTrigger) async -> SettlementResult {
        do {
            return try await performSettlement(trigger: trigger)
        } catch let error as WhoopReadError {
            switch error {
            case .notConnected:
                // 未连接不是「需要重新授权」：库里若还挂着标志（断开前令牌被拒过、或旧版本把「没连过」记成了要重新授权），解除它，
                // 组件字幕不再说「需要重新连接 WHOOP」。没有 WHOOP 就没有可结算的周期。
                await clearReauthorizationFlagWhileNotConnected(at: now())
                logger.notice("WHOOP 未连接，本次不结算")
                return .noData
            case .needsReauthorization:
                await recordReauthorizationNeeded(at: now())
                return .needsReauthorization
            case .rateLimited(let resetAfter):
                return .rateLimited(retryAfter: resetAfter)
            case .transient, .rejected:
                logger.notice("本次拉取失败，等待下一个触发")
                return .noData
            }
        } catch HealthSourceError.protectedDataUnavailable {
            // 类型注释「设备锁定」：不是故障，结算留给解锁后的触发 3。
            logger.notice("设备锁定，HealthKit 读不到：本次不写结算，解锁后再结算")
            return .noData
        } catch {
            logger.error("结算失败：\(String(describing: error), privacy: .public)")
            return .noData
        }
    }

    // MARK: - 私有

    /// 上一周期白天聚合的结果：桶数（进数据质量）、要落的降级（key + 理由，若有）、是否要求引擎重放。
    private struct DaytimeSummary {
        var heartBuckets: Int?
        var degradation: (key: String, reason: String)?
        var requiresReplay: Bool
        /// 读到的记录（昨日行为项进年龄引擎）；读不到为 nil。
        var record: AppleDailyRecord?
        /// 设备锁定、HealthKit 读不到（类型注释「设备锁定」）：写结算的路径据此中止本次结算。
        var protectedDataLocked = false
    }

    /// 一次引擎运行的结果：输出（目标不在库里为 nil）与是否抛错（R-17-1：失败照常结算，质量上限 `.partial`）。
    private struct EngineOutcome {
        var output: DailyEngineOutput?
        var failed: Bool
    }

    /// 本次触发四处 ingest 的「来源重算」汇总（类型注释「什么时候 forceReplay」）。
    private struct IngestChanges {
        /// 这一页里目标之外的周期 `.replaced`。
        var otherCyclesReplaced = false
        /// 目标周期的 cycle 记录 `.replaced`。
        var targetCycleReplaced = false
        /// 回看窗内 `.replaced` 的睡眠；配到主睡眠后才分得出哪条是目标自己的。
        var replacedSleepIDs: Set<SleepID> = []
        /// 目标周期的 recovery `.replaced`。
        var recoveryReplaced = false
        /// 上一周期的 Apple 日聚合落库结果 ≠ `.unchanged`。
        var appleDailyChanged = false
        /// 追赶落库（周期、睡眠、补拉的 recovery）任一 `.inserted` / `.replaced`——都是目标之前的历史。
        var catchUpChanged = false
        /// 审查第三步 S1：这次触发里任何落库结果 ≠ `.unchanged` 的记录所在的最早时刻（历史与目标自己的都算），交给引擎
        /// 决定从哪份检查点续跑。周期取 `start`；睡眠取 `start − DayBoundary.onsetTolerance`（按入睡时刻配对时它可能归到
        /// 开始时刻比它早半小时的周期）；recovery 与 Apple 日聚合取所属周期的 `start`。宁早勿晚：早了只是多推进几天；
        /// 晚了（来源改动了周期开始时刻、旧的开始时刻 ingest 结果里没有）由引擎对检查点的行摘要核对兜住——对不上就退到更早的。
        private(set) var earliestChange: Date?

        mutating func noteChange(at date: Date) {
            earliestChange = earliestChange.map { min($0, date) } ?? date
        }

        /// 一条睡眠变了：它最早可能影响开始时刻比它早 `onsetTolerance` 的周期。
        mutating func noteSleepChange(_ sleep: SleepRecord) {
            noteChange(at: sleep.start.addingTimeInterval(-DayBoundary.onsetTolerance))
        }

        /// 已处理过的行（目标之前的历史）是否多了新观测。`mainSleepID` 是目标的主睡眠，它的变化不算历史；
        /// 配不到主睡眠时传 nil，所有睡眠变化都按历史算（保守）。
        func historyChanged(excludingMainSleep mainSleepID: SleepID?) -> Bool {
            let otherSleeps = mainSleepID.map { replacedSleepIDs.subtracting([$0]) } ?? replacedSleepIDs
            return otherCyclesReplaced || !otherSleeps.isEmpty || appleDailyChanged || catchUpChanged
        }

        /// 目标周期自己的记录是否被来源重算。
        func targetChanged(mainSleepID: SleepID) -> Bool {
            targetCycleReplaced || recoveryReplaced || replacedSleepIDs.contains(mainSleepID)
        }
    }

    private func performSettlement(trigger: SettlementTrigger) async throws -> SettlementResult {
        let timestamp = now()

        let page = try await whoop.recentCycles()
        countRequest(at: timestamp)
        // 令牌能用：上次记下的「需要重新授权」若还挂着，解除它（widget 读的是事件表里最近一条）。
        try await resolveReauthorizationIfNeeded(at: timestamp)
        guard let cycle = CycleSelection.latest(in: page) else {
            // 与 `.transient` 的 noData 区分开：这里请求是成功的，只是 WHOOP
            // 一个周期都没有返回（首次授权、账号刚建）。
            logger.notice("WHOOP 没有返回任何周期，本次不写入")
            return .noData
        }
        // 整页落库，按 start 升序（日志顺序稳定）。刚闭合的上一个周期昨天清晨落库时还是
        // 进行中的（end == nil、strain 未定），这一页里它第一次带上 end 与最终 strain，
        // updated_at 变了会走 .replaced → 已处理过的行多了新观测 → 引擎整段重放（承接清单 I1）。
        var changes = IngestChanges()
        for record in page.sorted(by: { $0.start < $1.start }) {
            let outcome = try await store.ingest(cycle: record, fetchedAt: timestamp)
            if outcome != .unchanged { changes.noteChange(at: record.start) }
            if record.cycleID == cycle.cycleID {
                changes.targetCycleReplaced = outcome.requiresReplay
            } else {
                changes.otherCyclesReplaced = changes.otherCyclesReplaced || outcome.requiresReplay
            }
        }
        let previousCycle = CycleSelection.previous(in: page, before: cycle)

        // 拉取覆盖编辑重算与 nap 的窗口：周期起始（= 主睡眠入睡时刻）往前 48 小时。
        // 周期自己的主睡眠 start == cycle.start，必在窗口里；上一个周期的主睡眠
        // （start ≈ cycle.start − 24 h）也在窗口里，它的白天窗口靠这份配对。
        let windowStart = cycle.start.addingTimeInterval(-Self.lookbackWindow)
        let sleeps = try await whoop.sleeps(start: windowStart, end: nil)
        countRequest(at: timestamp)
        for sleepRecord in sleeps {
            let outcome = try await store.ingest(sleep: sleepRecord, fetchedAt: timestamp)
            if outcome.requiresReplay { changes.replacedSleepIDs.insert(sleepRecord.sleepID) }
            if outcome != .unchanged { changes.noteSleepChange(sleepRecord) }
        }

        // recovery 先于主睡眠取：`recovery.sleepID` 是配对主睡眠的第一依据（规格 4.3）。
        let recovery = try await whoop.recovery(forCycle: cycle.cycleID)
        countRequest(at: timestamp)
        if let recovery {
            let outcome = try await store.ingest(recovery: recovery, fetchedAt: timestamp)
            changes.recoveryReplaced = outcome.requiresReplay
            if outcome != .unchanged { changes.noteChange(at: cycle.start) }
        }

        // 追赶（承接清单第一节第 1 条）：这一页落完之后、跑引擎之前——追赶拉回的周期与 recovery 是目标之前的历史，
        // 要进这一次的重放。追赶出错不影响主路径（错误进 catchUp 事件）。首次启动回填未完成时整个跳过（类型注释「首次启动回填」）。
        let catchUp: (historyChanged: Bool, earliestChange: Date?)
        if let backfill, await backfill.blocksCatchUp() {
            logger.notice("首次回填未完成，本次不做追赶与补拉（回填覆盖同一段历史）")
            catchUp = (false, nil)
        } else {
            catchUp = await performCatchUp(page: page, target: cycle, at: timestamp)
        }
        changes.catchUpChanged = catchUp.historyChanged
        if let earliest = catchUp.earliestChange { changes.noteChange(at: earliest) }

        // WHOOP 锻炼（阶段 4 收口）：与睡眠同一个回看窗，落为原始观测。不进引擎，不影响重放信号；排在追赶之后、只在当日预算还有
        // 余量时拉（类型注释「阶段 4 收口：WHOOP 锻炼」），出错只记日志——它挡不了结算。
        await ingestWorkouts(since: windowStart, at: timestamp)

        guard let mainSleep = DayBoundary.mainSleep(for: cycle, recovery: recovery, in: sleeps) else {
            // 周期起始那一觉还没同步到，或 recovery 指向的睡眠不在回看窗口里
            // 且没有入睡时刻相符的候选。规格 4.4 不插值。
            logger.notice("周期 \(cycle.cycleID.rawValue, privacy: .public) 找不到主睡眠，本次不写入")
            try await replayHistoryIfRequired(
                changes.historyChanged(excludingMainSleep: nil), previous: previousCycle, settling: cycle,
                earliestChange: changes.earliestChange, at: timestamp
            )
            return .noData
        }

        // 上一周期的 Apple 白天聚合：查、落库、三分法（Task 16）。每条路径都做——包括 alreadySettled：
        // 手表晚同步补齐的聚合是 I1 的一种，只有落库才知道内容变没变。降级事件只在写结算的路径上落。
        let daytime = try await ingestPreviousDaytime(
            settling: cycle, previous: previousCycle, sleeps: sleeps, at: timestamp
        )
        changes.appleDailyChanged = daytime.requiresReplay
        if daytime.requiresReplay, let previousCycle { changes.noteChange(at: previousCycle.start) }
        let historyChanged = changes.historyChanged(excludingMainSleep: mainSleep.sleepID)

        // R-17-5：按周期查，不按最新一行（承接清单 I2：回填时先结算 N 再结算 N−1，最新一行是 N−1）。
        let existing = try await store.settlement(forCycle: cycle.cycleID)

        // 已结算且来源未更新：幂等返回。
        if let existing, !existing.isProvisional {
            let sourceStamp = recovery?.updatedAt ?? existing.sourceUpdatedAt
            if sourceStamp <= existing.sourceUpdatedAt, trigger == .backfill, let recovery, recovery.scoreState.hasScore {
                // 回填之后的重结算（类型注释「首次启动回填」）：重写当天结算。引擎只推进（或从检查点续跑到目标），
                // 回填那一次已经是全量重放。
                let engineOutcome = try await runEngine(
                    cycle: cycle, forceReplay: historyChanged || changes.targetChanged(mainSleepID: mainSleep.sleepID),
                    earliestChange: changes.earliestChange ?? cycle.start, at: timestamp
                )
                try await writeSettlement(
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery, engine: engineOutcome,
                    daytime: daytime, isProvisional: false, at: timestamp
                )
                try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "rebuilt", at: timestamp)
                return .corrected(cycle.cycleID)
            }
            if sourceStamp <= existing.sourceUpdatedAt {
                if historyChanged || changes.targetChanged(mainSleepID: mainSleep.sleepID) {
                    // I1：结算记录不动（它的来源戳没变），但引擎的输入变了（这一夜的睡眠被编辑而 recovery 未变、
                    // 上一周期闭合、Apple 聚合补齐）→ 引擎整段重放，让派生状态与原始观测一致。
                    // 目标已结算 = 引擎已处理过它，所以目标自己的变化在这里也算。
                    _ = try await runEngine(
                        cycle: cycle, forceReplay: true, earliestChange: changes.earliestChange, at: timestamp
                    )
                }
                return .alreadySettled(cycle.cycleID)
            }
            // 来源事后重算：只有重算结果已经打分才覆盖。
            // 用户在 WHOOP app 里编辑睡眠会带来一个更新的 updated_at，但 score_state
            // 可能先回退到 PENDING_SCORE（见 docs/field-validation.md 第 3b 节）。
            // 那是个没有分数的中间态，既不能重放派生状态，也不能写成正式结算 ——
            // 落到下面的「尚未打分」分支去等重试或转临时结算。
            if let recovery, recovery.scoreState.hasScore {
                // 不调 invalidateDerivedState：forceReplay 已保证全量重放、快照会被新的覆盖；作废反而删掉快照，
                // 让引擎走 noSnapshot、previousLastDayIndex 为 nil，R-17-2「只为新天写事件」退化成把全部历史天的
                // engineRun / finding / degraded 重写一遍（一次睡眠编辑 → 365 天事件）。风险闸审查裁定（2026-09-18）。
                let engineOutcome = try await runEngine(
                    cycle: cycle, forceReplay: true, earliestChange: changes.earliestChange, at: timestamp
                )
                try await writeSettlement(
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery, engine: engineOutcome,
                    daytime: daytime, isProvisional: false, at: timestamp
                )
                try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "corrected", at: timestamp)
                return .corrected(cycle.cycleID)
            }
            logger.notice(
                "周期 \(cycle.cycleID.rawValue, privacy: .public) 的来源已重算但尚未打分，保留既有结算等待下一次触发"
            )
        }

        // 尚未打分：要么等，要么转临时结算。
        guard let recovery, recovery.scoreState.hasScore else {
            if RetrySchedule.hasPassedCutoff(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ) {
                // 临时结算也跑引擎：目标行按未打分处理，标签（TRAVEL / WEEKEND / LATE）仍可得；
                // 之后拿到 SCORED 时目标下标 ≤ lastDayIndex，引擎自会整段重放。
                let engineOutcome = try await runEngine(
                    cycle: cycle, forceReplay: historyChanged, earliestChange: changes.earliestChange, at: timestamp
                )
                try await writeSettlement(
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery, engine: engineOutcome,
                    daytime: daytime, isProvisional: true, at: timestamp
                )
                try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "provisional", at: timestamp)
                return .provisional(cycle.cycleID)
            }
            // 等重试：目标行还没打分，现在推进它只会在打分后再重跑一遍同一天——不推进目标；
            // 但历史若已变，先把引擎重放到上一周期，别让这次 ingest 才出现一次的重放信号丢掉。
            try await replayHistoryIfRequired(
                historyChanged, previous: previousCycle, settling: cycle, earliestChange: changes.earliestChange, at: timestamp
            )
            return .pending(nextAttempt: RetrySchedule.nextAttempt(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ))
        }

        // R-17-1：引擎先于结算运行，它的标签进结算记录。目标自己的 recovery 刚从 PENDING 变 SCORED（`.replaced`）
        // 不算历史变化：目标行没处理过就是增量，处理过（临时结算之后）引擎自己判「目标已处理」。
        let engineOutcome = try await runEngine(
            cycle: cycle, forceReplay: historyChanged, earliestChange: changes.earliestChange, at: timestamp
        )
        try await writeSettlement(
            cycle: cycle, mainSleep: mainSleep, recovery: recovery, engine: engineOutcome,
            daytime: daytime, isProvisional: false, at: timestamp
        )
        try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
        try await logEvent(cycle: cycle, trigger: trigger, outcome: "settled", at: timestamp)
        return .settled(cycle.cycleID)
    }

    /// 上一周期 N−1 的白天窗口（`DayBoundary.daytimeWindow`，起床后最长 18 h）：查 Apple 日聚合、落库、按三分法给出桶数与降级。
    ///
    /// 四种情况——前三种数据质量都判 `partial`，且各给一条 `degraded`、key 不同
    /// （承接清单第二节隐患 1：缺失与故障不能同形，复盘时按 key 分组）：
    /// - **没有「昨天」**：这一页里没有上一周期（账号刚建）→ `previousCycle.missing`，不查 Apple。
    /// - **算不出白天窗**：上一周期配不到主睡眠、或没有白天窗口 → `previousDaytime.unavailable`，不查 Apple。
    /// - **读不到**：`appleDaily` 抛错（未授权、来源缓存未就绪、查询失败），或读到了记录但
    ///   `heartSampleCount == nil`（没有 Apple Watch 心率来源）→ `heartSampleCount.unavailable`。
    ///   设备锁定（`HealthSourceError.protectedDataUnavailable`）不在此列：不给降级、记 `protectedDataLocked`，
    ///   写结算的路径据此中止（类型注释「设备锁定」）。
    /// - **读到了**：`ingest(appleDaily:)` 落库（每周期一行，内容没变就 `.unchanged`），返回桶数。
    ///   多少桶是数据，佩戴不足（< 120）由 `DataQualityAssessor` 判，不落事件。
    /// 落库结果 ≠ `.unchanged`（首次 `.inserted`，或手表晚同步补齐 `.replaced`）→ 要求引擎重放：
    /// N−1 的行已被引擎处理过，现在它多了白天的观测。
    /// N−1 的主睡眠按入睡时刻配（不多拉它的 recovery，规格 11.3 每日请求预算；48 小时回看窗覆盖它）。
    ///
    /// 阶段 1 这里是 `(try? …) ?? 0`，把四者全压成「佩戴不足」，每一天都判「部分」且日志
    /// 分不出「真的佩戴不足」与「根本读不到」（承接清单第一节第 3 条）。
    private func ingestPreviousDaytime(
        settling cycle: CycleRecord, previous: CycleRecord?, sleeps: [SleepRecord], at timestamp: Date
    ) async throws -> DaytimeSummary {
        guard let previous else {
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.previousCycleMissing,
                    reason: "结算周期 \(cycle.cycleID.rawValue) 时 /v2/cycle 这一页里没有上一个周期，算不出「昨天的白天」；心率桶数不可用，数据质量按 partial 处理"
                ),
                requiresReplay: false
            )
        }
        guard let previousMainSleep = DayBoundary.mainSleep(for: previous, recovery: nil, in: sleeps),
              let window = DayBoundary.daytimeWindow(for: previous, mainSleep: previousMainSleep) else {
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.previousDaytimeUnavailable,
                    reason: "上一个周期 \(previous.cycleID.rawValue) 在回看窗口里配不到主睡眠、或没有白天窗口（起床到下一次入睡、最长 18 h）；心率桶数不可用，数据质量按 partial 处理"
                ),
                requiresReplay: false
            )
        }

        let record: AppleDailyRecord
        do {
            record = try await health.appleDaily(for: previous.cycleID, window: window)
        } catch HealthSourceError.protectedDataUnavailable {
            logger.notice(
                "周期 \(previous.cycleID.rawValue, privacy: .public) 的 Apple 白天聚合读不到：设备锁定，本次不写结算"
            )
            return DaytimeSummary(heartBuckets: nil, degradation: nil, requiresReplay: false, protectedDataLocked: true)
        } catch {
            logger.error(
                "周期 \(previous.cycleID.rawValue, privacy: .public) 的 Apple 白天聚合读取失败：\(String(describing: error), privacy: .public)"
            )
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.heartSampleCountUnavailable,
                    reason: "读取周期 \(previous.cycleID.rawValue) 白天窗口 [\(window.lowerBound.formatted(.iso8601)), \(window.upperBound.formatted(.iso8601))) 的 Apple 日聚合失败：\(String(describing: error))；心率桶数不可用，数据质量按 partial 处理"
                ),
                requiresReplay: false
            )
        }
        // 读到了就落库：内容没变是 .unchanged，首次是 .inserted，手表晚同步补齐了才 .replaced。
        let outcome = try await store.ingest(appleDaily: record, fetchedAt: timestamp)
        let requiresReplay = outcome != .unchanged

        guard let buckets = record.heartSampleCount else {
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.heartSampleCountUnavailable,
                    reason: "周期 \(previous.cycleID.rawValue) 的 Apple 日聚合已读到，但没有 Apple Watch 心率来源（桶数 nil）；数据质量按 partial 处理"
                ),
                requiresReplay: requiresReplay, record: record
            )
        }
        return DaytimeSummary(heartBuckets: buckets, degradation: nil, requiresReplay: requiresReplay, record: record)
    }

    /// R-17-1：引擎失败不改变结算结果——吞错、记日志、落一条 `engine.failed`，返回 `failed = true`（标签为空、质量上限 `.partial`）。
    /// `earliestChange`：这次触发里最早变化的时刻（`IngestChanges.earliestChange`），引擎据此从检查点续跑（审查第三步 S1）。
    private func runEngine(
        cycle: CycleRecord, forceReplay: Bool, earliestChange: Date?, at timestamp: Date
    ) async throws -> EngineOutcome {
        do {
            let output = try await engine.run(upTo: cycle.cycleID, forceReplay: forceReplay, earliestChange: earliestChange)
            if output == nil {
                logger.notice("引擎没有为周期 \(cycle.cycleID.rawValue, privacy: .public) 产出输出，标签为空")
            }
            return EngineOutcome(output: output, failed: false)
        } catch {
            logger.error(
                "周期 \(cycle.cycleID.rawValue, privacy: .public) 的引擎运行失败：\(String(describing: error), privacy: .public)"
            )
            try await store.recordDegradation(
                cycleID: cycle.cycleID, key: SettlementDegradation.engineFailed,
                reason: "引擎运行失败：\(String(describing: error))；结算照写，上下文标签为空，数据质量上限 partial",
                at: timestamp
            )
            return EngineOutcome(output: nil, failed: true)
        }
    }

    /// 不跑到目标周期的路径（PENDING、找不到主睡眠）上，历史已变时把引擎重放到上一周期 N−1：
    /// N−1 的行是完整的（已闭合、白天聚合已落库），重放之后快照停在 N−1，之后 N 打分那次走增量。
    /// 没有上一周期（首日）就没有已处理过的历史，不调。引擎失败同 `runEngine`：吞错、落 `engine.failed`。
    private func replayHistoryIfRequired(
        _ historyChanged: Bool, previous: CycleRecord?, settling cycle: CycleRecord,
        earliestChange: Date?, at timestamp: Date
    ) async throws {
        guard historyChanged, let previous else { return }
        logger.notice(
            "周期 \(cycle.cycleID.rawValue, privacy: .public) 本次不结算但历史已变，引擎先重放到上一周期 \(previous.cycleID.rawValue, privacy: .public)"
        )
        _ = try await runEngine(cycle: previous, forceReplay: true, earliestChange: earliestChange, at: timestamp)
    }

    /// 落一条上一周期白天聚合的 `degraded` 事件并记日志。记在**被降级的那次结算**（进行中周期）名下，
    /// 理由文本里带上被查的上一周期号，复盘时才分得出成因。只在写结算的三条路径上调用。
    private func recordDaytimeDegradation(_ summary: DaytimeSummary, cycle: CycleRecord, at timestamp: Date) async throws {
        guard let degradation = summary.degradation else { return }
        try await store.recordDegradation(
            cycleID: cycle.cycleID, key: degradation.key, reason: degradation.reason, at: timestamp
        )
        logger.notice("[\(degradation.key, privacy: .public)] \(degradation.reason, privacy: .public)")
    }

    /// 写结算（28 字段）。阶段 2 只落骨架；阶段 3 Task 11 起先让年龄引擎结算（`age`），把 `AgeSettlement` 展开：
    /// - 微生命三值与两分量、可评估位；阶梯 JSON；周更的 Δ 区间、中心、显示整数、校准中、周序号；状态项年数与四档；年龄行。
    /// - `statusTier`：四档缺失（TRAVEL、未打分、带未建立）时**列保持上次结算的值**——本周期已有的结算优先，否则最新一行，
    ///   都没有取 `.steady`；场景侧靠事实位（`isProvisional` / 未 SCORED / TRAVEL）取 Steady，不看这一列（Task 8 裁定）。
    /// - 事实位：`hasSleepRecord` = 主睡眠已配对（走到这里必为 true）；`watchWornYesterday` = 心率桶数 ≥ 120（R-16-1）。
    /// - 数据质量：临时结算 `.partial`；引擎失败上限 `.partial`（承接清单第二节裁定：旅行日引擎失败不能判 complete）。
    /// - `headline` 暂与年龄行同文；`advice` 阶段 3 空串（Task 15 的字幕另有来源）。
    private func writeSettlement(
        cycle: CycleRecord, mainSleep: SleepRecord, recovery: RecoveryRecord?,
        engine: EngineOutcome, daytime: DaytimeSummary, isProvisional: Bool, at timestamp: Date
    ) async throws {
        // 设备锁定读不到 Apple 日聚合：一行都不写（类型注释「设备锁定」），`settleUnmerged` 按 `.noData` 收尾。
        if daytime.protectedDataLocked { throw HealthSourceError.protectedDataUnavailable }
        let labels = engine.output?.labels ?? []
        // 规格 4.4 / 12：状态项来自本周期的 recovery，行为项来自「昨天」= 上一周期的白天。
        // 临时结算也照常取昨日行为项（规格 12「最近一次 SCORED 的状态项 + 昨日行为项」）。
        let assessed = DataQualityAssessor.assess(
            hasScoredRecovery: recovery?.scoreState.hasScore ?? false,
            hasMainSleep: true,
            appleHeartBuckets: daytime.heartBuckets,
            labels: labels
        )
        let quality: DataQuality
        if isProvisional {
            quality = .partial
        } else if engine.failed, assessed == .complete {
            quality = .partial
        } else {
            quality = assessed
        }
        let watchWorn = (daytime.heartBuckets ?? 0) >= DataQualityAssessor.minimumHeartBuckets

        guard let age else {
            // 阶段 2 骨架：不计算年龄与微生命，让组件能显示「校准中」。
            try await store.upsertSettlement(DailySettlementSnapshot(
                cycleID: cycle.cycleID.rawValue,
                sleepID: mainSleep.sleepID.rawValue,
                sourceUpdatedAt: recovery?.updatedAt ?? cycle.updatedAt,
                settledAt: timestamp,
                microlives: 0, microlivesLower: 0, microlivesUpper: 0,
                baselineAgeLower: 0, baselineAgeUpper: 0,
                statusTier: 0, contextLabels: labels.map(\.rawValue).sorted(),
                headline: AgeLineFormatter.calibratingText, advice: "",
                dataQuality: quality,
                isProvisional: isProvisional,
                hasSleepRecord: true,
                watchWornYesterday: watchWorn
            ))
            return
        }

        // 目标行：只为状态项（isScored / isDetectorEligible / 标签）建，白天字段今天还没有。
        let row = FeatureRow(cycle: cycle, mainSleep: mainSleep, recovery: recovery, labels: labels)
        let settlement = try await age.settle(
            cycle: cycle, mainSleep: mainSleep, output: engine.output, row: engine.output == nil ? nil : row,
            previousDaytime: daytime.record, at: timestamp
        )
        let statusTier: Int
        if let tier = settlement.status.tier {
            statusTier = tier.rawValue
        } else if let existing = try await store.settlement(forCycle: cycle.cycleID) {
            statusTier = existing.statusTier
        } else if let latest = try await store.latestSettlement() {
            statusTier = latest.statusTier
        } else {
            statusTier = StatusTier.steady.rawValue
        }
        let ladderPayload = try Self.encoder.encode(settlement.ladder)

        try await store.upsertSettlement(DailySettlementSnapshot(
            cycleID: cycle.cycleID.rawValue,
            sleepID: mainSleep.sleepID.rawValue,
            sourceUpdatedAt: recovery?.updatedAt ?? cycle.updatedAt,
            settledAt: timestamp,
            microlives: settlement.daily.value,
            microlivesLower: settlement.daily.lower,
            microlivesUpper: settlement.daily.upper,
            baselineAgeLower: settlement.weekly.interval.lower,
            baselineAgeUpper: settlement.weekly.interval.upper,
            statusTier: statusTier,
            contextLabels: labels.map(\.rawValue).sorted(),
            headline: settlement.ageLine, advice: "",
            dataQuality: quality,
            isProvisional: isProvisional,
            ageDelta: settlement.weekly.delta,
            ageDisplayDelta: settlement.weekly.displayedDelta,
            ageIsCalibrating: settlement.weekly.isCalibrating,
            ageLine: settlement.ageLine,
            ageWeekIndex: settlement.weekly.weekIndex,
            statusAdjustmentYears: settlement.status.years,
            microlivesSleepComponent: settlement.daily.sleepComponent,
            microlivesStepsComponent: settlement.daily.stepsComponent,
            microlivesIsEvaluable: settlement.daily.isEvaluable,
            ladderPayload: ladderPayload,
            hasSleepRecord: true,
            watchWornYesterday: watchWorn,
            ageEngineVersion: AgeEngine.version
        ))
    }

    private func logEvent(
        cycle: CycleRecord, trigger: SettlementTrigger, outcome: String, at timestamp: Date
    ) async throws {
        let detail = try Self.encoder.encode(SettlementEvent(trigger: trigger.rawValue, outcome: outcome))
        try await store.appendEvent(
            cycleID: cycle.cycleID.rawValue, kind: Self.settlementEventKind,
            detail: detail, at: timestamp
        )
    }
}

// MARK: - 请求预算（规格 11.3）

extension SettlementCoordinator {
    /// 当地日计数：首次从 `budgetStore` 读，跨日清零。
    private func currentBudget(at timestamp: Date) -> WhoopRequestBudget {
        var current = budget ?? budgetStore?.load() ?? WhoopRequestBudget(on: timestamp, calendar: calendar)
        current.rollOver(to: timestamp, calendar: calendar)
        return current
    }

    private func persist(_ updated: WhoopRequestBudget) {
        budget = updated
        budgetStore?.save(updated)
    }

    /// 主路径的一次 WHOOP 请求：只计数、不阻断。
    private func countRequest(at timestamp: Date) {
        var current = currentBudget(at: timestamp)
        current.recordRequest()
        persist(current)
    }

    private func countRecoveryRefetch(at timestamp: Date) {
        var current = currentBudget(at: timestamp)
        current.recordRecoveryRefetch()
        persist(current)
    }

    /// 当地日已用的请求数与补拉数（测试与 catchUp 事件用）。
    public func requestBudget(at timestamp: Date) -> WhoopRequestBudget {
        currentBudget(at: timestamp)
    }
}

// MARK: - WHOOP 锻炼（阶段 4 收口）

extension SettlementCoordinator {
    /// 类型注释「阶段 4 收口：WHOOP 锻炼」：当日预算还有余量才拉；拉到的逐条落库（按开始时刻、id 升序，日志顺序稳定）。不抛。
    private func ingestWorkouts(since start: Date, at timestamp: Date) async {
        guard currentBudget(at: timestamp).remainingRequests > 0 else {
            logger.notice("当日请求预算用尽，WHOOP 锻炼留到下一次触发（回看窗 48 h）")
            return
        }
        let workouts: [WhoopWorkoutRecord]
        do {
            workouts = try await whoop.workouts(start: start, end: nil)
            countRequest(at: timestamp)
        } catch {
            // 请求发出去了（限流、被拒也打到了 WHOOP）；没得到答复的瞬时失败同样记一次，宁多勿少。
            countRequest(at: timestamp)
            logger.notice("WHOOP 锻炼拉取失败，不影响结算：\(String(describing: error), privacy: .public)")
            return
        }
        var changed = 0
        do {
            for record in workouts.sorted(by: { ($0.start, $0.workoutID.rawValue) < ($1.start, $1.workoutID.rawValue) }) {
                if try await store.ingest(whoopWorkout: record, fetchedAt: timestamp) != .unchanged { changed += 1 }
            }
        } catch {
            logger.error("WHOOP 锻炼落库失败：\(String(describing: error), privacy: .public)")
        }
        if changed > 0 {
            logger.info("WHOOP 锻炼 \(workouts.count, privacy: .public) 条，新增或更新 \(changed, privacy: .public) 条")
        }
    }
}

// MARK: - 追赶与补拉（承接清单第一节第 1 条）

extension SettlementCoordinator {
    /// 分页追赶 + 补拉 recovery。返回追赶落库是否改变了历史，以及变化里最早的时刻（周期取 `start`、睡眠取
    /// `start − onsetTolerance`、补拉的 recovery 取所属周期的 `start`；审查第三步 S1）。出错不抛：记日志、写进 `catchUp` 事件，主路径照常。
    ///
    /// 两步各自看预算：分页追赶要 2 次请求（周期 + 睡眠），补拉每个 recovery 1 次且当日 ≤ `CatchUpPlanner.maxRecoveryRefetchesPerDay`。
    /// 分页拉回的周期可能带来新的补拉候选，所以补拉计划在分页落库**之后**再算一次（只在真的分页拉过时）。
    ///
    /// 分页的周期与睡眠**两次都拉成之后**才落库，且先落睡眠、后落周期（跨组核验第 2 条）：缺口判定
    ///（`CatchUpPlanner.cycleFetchStart`）只看周期，周期先落而睡眠没拉成（瞬时失败、限流、BG 20 秒交还后进程被挂起回收）时，
    /// 缺口已按周期闭合，主路径又只拉目标前 48 小时的睡眠——这段睡眠就永远不会再拉，那些行的睡眠字段全缺。
    /// 现在任何一步失败、或进程在落库中途被杀，周期缺口都还在（周期按开始时刻升序落，停在哪里缺口就从哪里算起），
    /// 下一次触发整段重拉，已落的睡眠是 `.unchanged`。
    private func performCatchUp(
        page: [CycleRecord], target: CycleRecord, at timestamp: Date
    ) async -> (historyChanged: Bool, earliestChange: Date?) {
        var historyChanged = false
        var earliestChange: Date?
        func noteChange(at date: Date) {
            historyChanged = true
            earliestChange = earliestChange.map { min($0, date) } ?? date
        }
        var fetchedCycles = 0
        var fetchedSleeps = 0
        var refetched: [String] = []
        var scored = 0
        var failure: String?
        var cycleFetchStart: Date?

        do {
            let (plan, firstStarts) = try await catchUpPlan(page: page, at: timestamp)
            if let start = plan.cycleFetchStart {
                if currentBudget(at: timestamp).remainingRequests >= 2 {
                    cycleFetchStart = start
                    // 先把两页都拉回来，再落库：睡眠在前、周期在后（见上方注释）。
                    let cycles = try await whoop.cycles(start: start, end: nil)
                    countRequest(at: timestamp)
                    fetchedCycles = cycles.count
                    let sleeps = try await whoop.sleeps(start: start, end: nil)
                    countRequest(at: timestamp)
                    fetchedSleeps = sleeps.count
                    for record in sleeps.sorted(by: { ($0.start, $0.sleepID.rawValue) < ($1.start, $1.sleepID.rawValue) }) {
                        let outcome = try await store.ingest(sleep: record, fetchedAt: timestamp)
                        if outcome != .unchanged { noteChange(at: record.start.addingTimeInterval(-DayBoundary.onsetTolerance)) }
                    }
                    for record in FeatureRowBuilder.sortedByStart(cycles) {
                        let outcome = try await store.ingest(cycle: record, fetchedAt: timestamp)
                        if outcome != .unchanged { noteChange(at: record.start) }
                    }
                } else {
                    logger.notice("当日请求预算不足，分页追赶推迟到下一次触发")
                }
            }

            // 分页之后重算补拉候选（新拉回的周期也可能缺 recovery）。没分页就没落库、补拉计数也没动，
            // 第二次计划与第一次逐项相同，不再查三次库。
            let (recoveryPlan, cycleStarts) = cycleFetchStart == nil
                ? (plan, firstStarts) : try await catchUpPlan(page: page, at: timestamp)
            for cycleID in recoveryPlan.recoveryCycleIDs {
                guard currentBudget(at: timestamp).remainingRecoveryRefetches > 0 else {
                    logger.notice("当日补拉预算用尽，其余 recovery 留到下一次触发")
                    break
                }
                let recovery = try await whoop.recovery(forCycle: cycleID)
                countRecoveryRefetch(at: timestamp)
                refetched.append(cycleID.rawValue)
                guard let recovery else { continue }
                let outcome = try await store.ingest(recovery: recovery, fetchedAt: timestamp)
                if outcome != .unchanged {
                    // 计划里的周期一定在 `cycleStarts` 里（计划就是从这批周期里挑的）；万一不在，按「不知道变在哪」处理：
                    // 取追赶可能回看的最早时刻，宁早勿晚。
                    noteChange(at: cycleStarts[cycleID] ?? .distantPast)
                }
                if recovery.scoreState.hasScore { scored += 1 }
            }
        } catch {
            failure = String(describing: error)
            logger.error("追赶中途出错，主路径照常：\(failure ?? "", privacy: .public)")
        }

        let attempted = cycleFetchStart != nil || !refetched.isEmpty || failure != nil
        guard attempted else { return (historyChanged, earliestChange) }
        let summary = CatchUpEvent(
            cycleFetchStart: cycleFetchStart, fetchedCycles: fetchedCycles, fetchedSleeps: fetchedSleeps,
            recoveryRefetches: refetched, recoveriesScored: scored, historyChanged: historyChanged,
            requestsUsedToday: currentBudget(at: timestamp).requests, error: failure
        )
        do {
            try await store.appendEvent(
                cycleID: target.cycleID.rawValue, kind: Self.catchUpEventKind,
                detail: try Self.encoder.encode(summary), at: timestamp
            )
        } catch {
            logger.error("追赶事件写入失败：\(String(describing: error), privacy: .public)")
        }
        return (historyChanged, earliestChange)
    }

    /// 从库里取计划所需的三样再交给纯函数 `CatchUpPlanner.plan`。周期只看近 `maxCatchUpDays + 2` 天，结算只看近 `unscoredLookbackDays + 2` 天。
    /// 窗内没有页外的已闭合周期时多数一次窗口之前的周期（`observationCount`，只数不解码）：离开 app 超过 92 天的
    /// 用户窗内只有这一页，不数就会被当成首次运行、永远不追赶（WHOOP 仍能给的近 90 天周期与睡眠永久缺失）。
    /// 同时交回计划所看的那批周期的开始时刻（补拉的 recovery 变了时，`earliestChange` 取它所属周期的开始）。
    private func catchUpPlan(
        page: [CycleRecord], at timestamp: Date
    ) async throws -> (plan: CatchUpPlan, cycleStarts: [CycleID: Date]) {
        let cycleStart = timestamp.addingTimeInterval(-TimeInterval(CatchUpPlanner.maxCatchUpDays + 2) * 86_400)
        let storedCycles = try await store.cycles(from: cycleStart, to: .distantFuture)
        let hasHistoryBeforeWindow = CatchUpPlanner.needsHistoryProbe(storedCycles: storedCycles, page: page)
            ? try await store.observationCount(kind: .cycle, before: cycleStart) > 0
            : false
        let recoveries = try await store.recoveries(forCycles: storedCycles.map(\.cycleID))
        let settlementStart = timestamp.addingTimeInterval(-TimeInterval(CatchUpPlanner.unscoredLookbackDays + 2) * 86_400)
        let settlements = try await store.settlements(from: settlementStart, to: .distantFuture)
        let plan = CatchUpPlanner.plan(
            storedCycles: storedCycles, storedRecoveries: recoveries, settlements: settlements,
            page: page, now: timestamp, refetchesUsedToday: currentBudget(at: timestamp).recoveryRefetches,
            hasHistoryBeforeWindow: hasHistoryBeforeWindow
        )
        let starts = Dictionary(storedCycles.map { ($0.cycleID, $0.start) }, uniquingKeysWith: { lhs, _ in lhs })
        return (plan, starts)
    }
}

// MARK: - 「需要重新授权」标志（Task 10 的约定：degraded 事件 key = whoopReauthKey）

extension SettlementCoordinator {
    /// WHOOP 令牌要重新授权：只在状态翻转时落一条 degraded 事件（复盘用；上次已是「需要」就不再追加），随后写标志行
    /// （`EngineStateRecord.whoopReauthFeatureKey`，审查第三步 S1 第 4 条）——widget 与场景合成 O(1) 读那一行，不再扫事件表。
    /// 翻转判定也读标志行（`whoopReauthorizationNeeded()`；旧库没有这一行时 store 回退扫描一次并写回）。
    private func recordReauthorizationNeeded(at timestamp: Date) async {
        do {
            if try await store.whoopReauthorizationNeeded() { return }
            try await store.recordDegradation(
                cycleID: CycleID(""), key: EventLogEntry.whoopReauthKey,
                reason: "WHOOP 令牌刷新失败，需要在 app 里重新授权；组件第三行显示「WHOOP 需要重新授权」",
                at: timestamp
            )
            try await store.setWhoopReauthorizationNeeded(true)
        } catch {
            logger.error("记录需要重新授权失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// WHOOP 未连接时解除挂着的「需要重新授权」（与令牌恢复同一条「已解除」路径）；写失败只记日志，下一次结算再试。
    private func clearReauthorizationFlagWhileNotConnected(at timestamp: Date) async {
        do {
            try await resolveReauthorizationIfNeeded(at: timestamp)
        } catch {
            logger.error("WHOOP 未连接时解除重授权标志失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 令牌又能用了：标志还是「需要」才落一条「已解除」的 degraded 事件，再把标志行写成 false。
    private func resolveReauthorizationIfNeeded(at timestamp: Date) async throws {
        guard try await store.whoopReauthorizationNeeded() else { return }
        try await store.recordDegradation(
            cycleID: CycleID(""), key: EventLogEntry.whoopReauthKey,
            reason: EventLogEntry.whoopReauthResolvedReason, at: timestamp
        )
        try await store.setWhoopReauthorizationNeeded(false)
    }
}
