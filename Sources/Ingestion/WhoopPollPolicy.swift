import Foundation
import VitalsCore

/// 日常结算的轮询节制（阶段 5 C 线，裁定 R-P5-C4）：这次触发要不要去拉 WHOOP。纯函数。
///
/// **为什么要有**：WHOOP 的限额是整个 app 共用的 100 次 / 分、10,000 次 / 天，规格 11.3 给每台装机的日预算是 ≤ 12 次。原先主路径
///（周期页、睡眠、recovery，加锻炼）每个触发都发，而前台、解锁、睡眠观察者一天几十次——一个普通用户一天上百次请求，10,000 次只够
/// 几十个用户。结算的对象是「今晨的周期」，它定稿之后到下一次起床之前 WHOOP 不会有新周期（新周期要等下一次主睡眠被识别），这段时间
/// 每次都拉纯属浪费。
///
/// **规则**（`lastPollAt` = 上一次真的去拉的时刻；当日预算用尽 = `WhoopRequestBudget.remainingRequests == 0`）：
/// - 回填之后的重结算（`.backfill`）：总是拉（一次性，回填改了历史）。
/// - 当日预算用尽：任何一段都至少隔 `exhaustedSpacing`（60 min）——涓流，保证一整天都拉不到的日子也不会永远结算不出来。
/// - `bootstrap`、`awaitingSettlement`：隔 `pendingSpacing`（5 min，`RetrySchedule` 的早期间隔）。
/// - `provisional`：隔 `provisionalSpacing`（60 min，`RetrySchedule.lateInterval`）；睡眠观察者隔 5 min。
/// - `settled`：
///   - 睡眠观察者（WHOOP 刚往 HealthKit 写了睡眠，规格 11.4 触发 1）：隔 5 min，完整地拉；
///   - 距主睡眠结束 ≥ `discoveryDelay`（23 h，下一次起床前后）或不知道主睡眠结束：「找新周期」，隔 `discoverySpacing`（45 min），
///     只发**探针**（`.probe`）：先拉周期那一页，还是那个已结算的周期、页里什么都没变就到此为止（1 个请求），有新周期才接着走完整路径；
///   - 否则「静默期」：只在白天（距主睡眠结束 < `correctionWindow` 16 h）做更正检查（WHOOP 事后重算 recovery、编辑睡眠），隔
///     `correctionSpacing`（4 h）且当日还剩 ≥ `correctionReserve` 次（把预算留给次日清晨的找新周期与等打分）；夜里（16–22 h）不拉。
/// 不拉时返回给触发方的结果：`settled` / `provisional` → `.alreadySettled`；`awaitingSettlement` → `.pending(下一次可拉的时刻)`；
/// `bootstrap` → `.noData`。静默期的触发由编排器另做一步本地重聚合（不发请求，见 `SettlementCoordinator`「轮询节制」）。
///
/// 锻炼（`workoutsSpacing`）：注入了闸时至多 6 h 拉一次（48 h 回看窗，一天一两次就够动作 D 的采纳判定），不再每个触发都多 1 次。
///
/// 典型一天：探针 1–2 次（各 1 个请求）+ 清晨观察者或新周期那次完整拉取（周期、睡眠、recovery、锻炼 4 个）+ 等打分 1–2 次（各 3 个）
/// + 更正检查 0–1 次，≈ 8–12 次；`SettlementPollDayTests` 在每 10 分钟一个触发的压力下验证两天各 ≤ 12。这些间隔是裁定值，
/// 进实机验证（`docs/field-validation.md`「SCORED 延迟」）后可调。
public enum WhoopPollPolicy {
    /// 这次触发怎么办。
    public enum Decision: Sendable, Equatable {
        case poll
        /// 找新周期的探针：先只拉周期那一页；最新的还是这个已结算的周期、页里没有变化就返回已结算，否则接着走完整路径。
        case probe(CycleID)
        /// 不拉 WHOOP，直接把这个结果交还给触发方。
        case skip(SettlementResult)
    }

    /// 等打分、首次连接的间隔（`RetrySchedule.earlyInterval`）。
    public static let pendingSpacing: TimeInterval = RetrySchedule.earlyInterval
    /// 睡眠观察者触发的间隔。
    public static let observerSpacing: TimeInterval = RetrySchedule.earlyInterval
    /// 临时结算之后等打分的间隔（`RetrySchedule.lateInterval`）。
    public static let provisionalSpacing: TimeInterval = RetrySchedule.lateInterval
    /// 距最新正式结算的主睡眠结束多久开始找新周期。裁定值：一天 24 h 减 1 h 余量（起床时刻的日间波动），新周期在下次起床前不会出现；
    /// 比平时早起的日子由睡眠观察者兜住（它是主通道），没有观察者时晚到至多一个探针间隔。
    public static let discoveryDelay: TimeInterval = 23 * 3_600
    /// 找新周期的探针间隔（每个探针 1 个请求）。
    public static let discoverySpacing: TimeInterval = 45 * 60
    /// 注入了闸时锻炼的最小间隔（`SettlementCoordinator.ingestWorkouts`）。
    public static let workoutsSpacing: TimeInterval = 6 * 3_600
    /// 静默期更正检查的间隔。
    public static let correctionSpacing: TimeInterval = 4 * 3_600
    /// 静默期里做更正检查的时段：距主睡眠结束不到这么久（醒着的白天；更正多在当天发生）。
    public static let correctionWindow: TimeInterval = 16 * 3_600
    /// 静默期更正检查要求当日至少还剩这么多次请求（12 次里留 8 次给次日之前的找新周期与等打分）。
    public static let correctionReserve = 8
    /// 当日预算用尽之后任何一段的最小间隔（涓流）。
    public static let exhaustedSpacing: TimeInterval = 60 * 60

    public static func decide(
        trigger: SettlementTrigger, phase: WhoopPollPhase, now: Date, lastPollAt: Date?, budget: WhoopRequestBudget
    ) -> Decision {
        guard trigger != .backfill else { return .poll }
        // 从没拉过、或时钟倒退（改了系统时间）：当作隔了很久。
        let elapsed = lastPollAt.map { now.timeIntervalSince($0) }.flatMap { $0 >= 0 ? $0 : nil } ?? .infinity
        let exhausted = budget.remainingRequests == 0
        let observer = trigger == .healthKitSleepObserver
        func spacing(_ base: TimeInterval) -> TimeInterval { exhausted ? max(base, exhaustedSpacing) : base }

        switch phase {
        case .bootstrap:
            return elapsed >= spacing(pendingSpacing) ? .poll : .skip(.noData)
        case .awaitingSettlement:
            let required = spacing(pendingSpacing)
            return elapsed >= required ? .poll : .skip(.pending(nextAttempt: lastPollAt?.addingTimeInterval(required)))
        case .provisional(let cycleID):
            let required = spacing(observer ? observerSpacing : provisionalSpacing)
            return elapsed >= required ? .poll : .skip(.alreadySettled(cycleID))
        case .settled(let cycleID, let mainSleepEnd):
            let sinceWake = mainSleepEnd.map { now.timeIntervalSince($0) } ?? .infinity
            if observer {
                return elapsed >= spacing(observerSpacing) ? .poll : .skip(.alreadySettled(cycleID))
            }
            if sinceWake >= discoveryDelay {
                return elapsed >= spacing(discoverySpacing) ? .probe(cycleID) : .skip(.alreadySettled(cycleID))
            }
            let correcting = sinceWake < correctionWindow && elapsed >= spacing(correctionSpacing)
                && budget.remainingRequests >= correctionReserve
            return correcting ? .poll : .skip(.alreadySettled(cycleID))
        }
    }
}
