import Foundation

/// 首次启动回填（规格 11.3）的持久进度：`EngineStateRecord` 里 `featureKey == BackfillService.featureKey`（`"_backfill"`）的一行，
/// 负载是它的 JSON（`.sortedKeys`），`updatedAt = .distantPast`——不是周期状态，`invalidateDerivedState` 删不到它；
/// 也不进导出（派生状态行都不导出），换机导入后新机按库里的历史重新判定要不要回填。
///
/// 每拉成一页、每落一批日聚合都写回一次：进程随时被回收（BG 窗口到期、被系统挂起后杀掉），下次触发从这里接着做——
/// 已落库的记录再拉一遍是 `.unchanged`，游标只在那一页落库之后才前移，所以最坏是重拉一页，不会漏页。
public struct BackfillProgress: Sendable, Equatable, Codable {
    /// 回填走到哪一步。
    public enum Phase: String, Sendable, Codable {
        /// 逐页拉 WHOOP（睡眠 → recovery → 周期 → 锻炼）。
        case whoop
        /// 为已闭合周期聚合 Apple 白天窗（HealthKit）。
        case health
        /// 数据齐了，等一次全量引擎重放。
        case replay
        /// 完成（落过 `backfill` 摘要事件）。
        case completed
        /// 库里已有覆盖回填窗的历史（换机导入过），不回填。
        case notNeeded
    }

    public var phase: Phase
    /// 回填窗 `[windowStart, windowEnd)`：[now − 90 天, now)。第一页拉到之前每次运行都重新对齐（在等 WHOOP 连接的那几天不算进窗口），
    /// 拉到第一页之后不再变——游标只对同一组查询参数有效。
    public var windowStart: Date
    public var windowEnd: Date
    /// 窗口最后一次对齐的时刻（= `windowEnd`）：开始真正拉 WHOOP 的那次运行。
    public var startedAt: Date
    public var sleeps = BackfillResourceProgress()
    public var recoveries = BackfillResourceProgress()
    public var cycles = BackfillResourceProgress()
    /// 锻炼一类（阶段 4 收口）；nil = 还没开始——新开的回填与这一类加进来之前落的进度行（没有这个键）都是 nil。经下标读写
    ///（nil 读作空进度），不直接用。
    public var workouts: BackfillResourceProgress?
    /// 锻炼补拉（`BackfillService` 类型注释「锻炼补拉」）的窗口 `[workoutsWindowStart, workoutsWindowEnd)`：回填早已完成（或不需要）、
    /// 锻炼还没拉时，窗口对齐到补拉时的 [now − 90 天, now)，第一页拉到之后不再变。nil = 锻炼跟回填窗一起拉（新开的回填）。
    public var workoutsWindowStart: Date?
    public var workoutsWindowEnd: Date?
    /// 已用的 WHOOP 请求：成功的页 + 被限流（429）的请求。回填自己的一次性额度，不计入日常 12 次（`WhoopRequestBudget`）。
    public var requestsUsed = 0
    /// 429 之后暂停到这个时刻（`X-RateLimit-Reset`）；之前的触发不发请求。
    public var pausedUntil: Date?
    /// 本次回填落库的 Apple 日聚合条数。
    public var dailiesIngested = 0
    /// 已闭合但算不出白天窗（配不到主睡眠、或窗口倒置）的周期数。
    public var dailiesUnavailable = 0
    /// HealthKit 读失败（锁屏与来源缓存未就绪之外的错误）的周期数；不重试。
    public var dailiesFailed = 0
    /// 任何一次落库 ≠ `.unchanged`：完成时要全量重放、按 `.backfill` 重结算。
    public var historyChanged = false
    /// `run` 在回填未完成时被调了几次（含只因限流暂停而什么也没做的那几次）。
    public var runs = 0
    /// 各次运行的时长之和，秒（注入的时钟量，测试里固定为 0）。
    public var activeSeconds: Double = 0
    /// 同一处连续失败的次数（WHOOP 被拒、全量重放抛错；瞬时失败不计）；推进一步就清零。到了门槛就换条路走，不让回填永远挡着追赶
    ///（`BackfillPlanner.cursorResetAfterFailures` / `abandonResourceAfterFailures` / `replayAttempts`）。
    public var failureStreak = 0
    /// 最近一次停下的原因；顺利推进时清空。
    public var issue: BackfillIssue?
    /// 原因的细节（错误描述）。
    public var issueDetail: String?
    /// 全量重放的目标周期（最后一个已闭合周期）；nil = 没有重放（历史没变，或库里没有已闭合周期）。
    public var replayedUpTo: String?
    /// 完成时刻。
    public var completedAt: Date?
    /// 库里的日聚合已按哪一版白天窗口径核对过（`BackfillPlanner.dailyWindowRevision`）；nil = 还没核对
    ///（2026-09-24 之前的进度行没有这个键）。回填完成或不需要之后，版本不等就做一次修订（`BackfillService` 类型注释）。
    public var dailyWindowRevision: Int?
    /// 修订（白天窗口径、日间 RHR 补拉，两者共用）重拉的日聚合有变化、还欠一次全量重放（没有引擎或重放抛错时留到下次）。
    /// nil 与 false 同义。键名沿用白天窗修订时的（进度行已在真机上落过）。
    public var dailyWindowReplayPending: Bool?
    /// 修订累计重拉且内容有变的日聚合条数。
    public var dailyWindowsRevised: Int?
    /// 窗内缺日间静息心率的日聚合已按哪一版补拉过（`BackfillPlanner.restingHeartRateRevision`）；nil = 还没补过
    ///（这一版之前的进度行没有这个键）。回填完成或不需要之后，版本不等就补拉一次（`BackfillService` 类型注释）。
    public var restingHeartRateRevision: Int?
    /// 日间 RHR 补拉累计重拉且内容有变的日聚合条数。
    public var restingHeartRatesRevised: Int?
    /// 库里的日聚合已按哪一版来源分类重读过（`BackfillPlanner.appleSourceRevision`，实地核对 1）；nil = 还没重读
    ///（这一版之前的进度行没有这个键）。回填完成或不需要之后，版本不等就把全部日聚合重读一次（`BackfillService` 类型注释）。
    public var appleSourceRevision: Int?
    /// 来源分类重读累计重拉且内容有变的日聚合条数。
    public var appleSourcesRevised: Int?
    /// 来源分类重读的断点（锁屏打断后从这里接着读）；nil = 从头。记下版本时清空。
    public var appleSourceCursor: BackfillDailyCursor?
    /// 库里的日聚合已按哪一版补过补充字段（`BackfillPlanner.appleFieldsRevision`，阶段 7 Task 4）；nil = 还没补过
    ///（这一版之前的进度行没有这个键）。回填完成或不需要之后，版本不等就把全部日聚合重读一次、只写补充字段。
    public var appleFieldsRevision: Int?
    /// 补充字段重读累计写入（补充字段有变化）的日聚合条数。
    public var appleFieldsRevised: Int?
    /// 补充字段重读的断点（同 `appleSourceCursor`）；nil = 从头。记下版本时清空。
    public var appleFieldsCursor: BackfillDailyCursor?
    /// 解锁补齐（阶段 5 R-P5-B7，`BackfillService.rearm()`）重开的回填：窗口起点至少回到这个时刻（库里最新周期开始 − 48 h），
    /// 窗口在第一页之前重新对齐时也保留它（`BackfillPlanner.catchUpWindowStart`）。nil = 首次回填（窗口就是近 90 天）。
    public var catchUpFloor: Date?
    /// 有限历史（iOS 27，裁定 R-P7-I17）：最近一次查到的、本人授权读取的最早时刻；nil = 完整历史（或从没查到过界）。
    /// 回填第 2 步与四项修订只读窗起点不早于它的日聚合；它变了就落一条 `apple.limitedHistory`；往前放了（放开）就补读一次
    ///（`BackfillService` 类型注释「有限历史」）。这一项加进来之前的进度行没有这个键，解出 nil。
    public var authorizedHistorySince: Date?
    /// 回填第 2 步因有限历史跳过的已闭合周期数（窗起点早于界）；nil 与 0 同义。
    public var dailiesBeforeAuthorizedHistory: Int?
    /// 某项修订因有限历史跳过过库里已有的日聚合：放开之后四项修订要整体再做一次（那些行没按新口径重读过）。nil 与 false 同义。
    public var revisionsSkippedBeforeAuthorizedHistory: Bool?

    /// 新开的一次回填：窗口定下，从 WHOOP 阶段开始。
    public init(window: Range<Date>, startedAt: Date) {
        phase = .whoop
        windowStart = window.lowerBound
        windowEnd = window.upperBound
        self.startedAt = startedAt
    }

    /// 完成或不需要：不再做任何事，追赶放行。
    public var isFinished: Bool { phase == .completed || phase == .notNeeded }

    /// 日聚合的四项修订（白天窗口径、来源分类、日间 RHR、补充字段）还有没做完的：任一项记下的版本与 `BackfillPlanner` 的不等。
    public var revisionsPending: Bool {
        dailyWindowRevision != BackfillPlanner.dailyWindowRevision
            || appleSourceRevision != BackfillPlanner.appleSourceRevision
            || restingHeartRateRevision != BackfillPlanner.restingHeartRateRevision
            || appleFieldsRevision != BackfillPlanner.appleFieldsRevision
    }

    /// 重开一次回填（解锁补齐；有限历史放开后 Apple 夜间来源从头再来）时从旧进度带过来的：四项修订的版本与断点（做过的不重做）、
    /// 有限历史的界与「修订跳过过界前的行」（放开的判定接着用）。
    public mutating func carryRevisions(from previous: BackfillProgress) {
        dailyWindowRevision = previous.dailyWindowRevision
        restingHeartRateRevision = previous.restingHeartRateRevision
        appleSourceRevision = previous.appleSourceRevision
        appleSourceCursor = previous.appleSourceCursor
        appleFieldsRevision = previous.appleFieldsRevision
        appleFieldsCursor = previous.appleFieldsCursor
        authorizedHistorySince = previous.authorizedHistorySince
        revisionsSkippedBeforeAuthorizedHistory = previous.revisionsSkippedBeforeAuthorizedHistory
    }

    /// 还在 WHOOP 阶段、一页都没拉到（也没有哪一类被放弃）：没有游标，窗口可以重新对齐。
    public var hasNotFetchedAnyPage: Bool {
        phase == .whoop && BackfillResource.allCases.allSatisfy { self[$0].pages == 0 && !self[$0].isDone }
    }

    /// 按资源取进度（锻炼没开始时读作空进度）。
    public subscript(resource: BackfillResource) -> BackfillResourceProgress {
        get {
            switch resource {
            case .sleeps: sleeps
            case .recoveries: recoveries
            case .cycles: cycles
            case .workouts: workouts ?? BackfillResourceProgress()
            }
        }
        set {
            switch resource {
            case .sleeps: sleeps = newValue
            case .recoveries: recoveries = newValue
            case .cycles: cycles = newValue
            case .workouts: workouts = newValue
            }
        }
    }

    /// 这一类按哪个窗口拉：锻炼有自己的补拉窗口时用它，其余（与没有补拉窗口的锻炼）用回填窗。游标只对同一组查询参数有效。
    public func window(for resource: BackfillResource) -> Range<Date> {
        if resource == .workouts, let start = workoutsWindowStart, let end = workoutsWindowEnd {
            return start..<end
        }
        return windowStart..<windowEnd
    }

    /// 锻炼一类还没拉完（没开始、或停在页边界上）。
    public var workoutsPending: Bool { !self[.workouts].isDone }

    /// 还没拉完的第一类资源（拉取顺序见 `BackfillResource`）；都拉完了 nil。
    public var currentResource: BackfillResource? {
        BackfillResource.allCases.first { !self[$0].isDone }
    }

    /// 被页数上限截断的资源（`rawValue`，按拉取顺序）。
    public var truncatedResources: [String] {
        BackfillResource.allCases.filter { self[$0].isTruncated }.map(\.rawValue)
    }
}
