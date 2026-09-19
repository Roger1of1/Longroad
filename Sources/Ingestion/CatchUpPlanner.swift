import Foundation
import Storage
import VitalsCore

/// 追赶与补拉的判定（承接清单第一节第 1 条；规格 11.3 请求预算）。纯函数，不读时钟。
///
/// 两个失败场景：
/// - **某天没解锁手机** → 那天的周期 N 从没被 `/v2/cycle?limit=2` 那一页带回，库里永远缺它（或停在 `end == nil`）：
///   N 的 strain 永远 nil、白天窗永远算不出、Apple 日聚合永远不聚、N+1 夜的协变量缺失。判定：库里最后一个**已闭合**
///   周期（不算这一页里的）与页里最早的周期开始时刻相差 > 36 h（`FeatureRowBuilder.missingCycleGapThreshold`，
///   同一个「中间缺了周期」的口径）→ 从那个已闭合周期的 `start` 起分页拉齐，最多回看 `maxCatchUpDays`。
/// - **N−1 整日 PENDING 转临时结算** → 编排器只拉目标周期的 recovery，N−1 的永远不再拉，该夜永久 unscored。
///   判定：近 `unscoredLookbackDays` 天里、不是本次结算目标的周期，recovery 缺失或仍 `PENDING_SCORE`，
///   且结算缺失或 `isProvisional` → 逐个补拉，按 `start` 升序，每日最多 `maxRecoveryRefetchesPerDay` 次。
///   `UNSCORABLE` 是终态（WHOOP 数据不足），不补拉——否则每天白耗预算直到出 14 天窗。
public enum CatchUpPlanner {
    /// 裁定值，规格未给：日预算 ≤12（规格 11.3：cycle / recovery / sleep / workout 各 1 + PENDING 重试 ≤4×2）里留给
    /// 补拉 recovery 的份额。（2026-09-19）
    public static let maxRecoveryRefetchesPerDay = 6
    /// 补拉 recovery 只看最近这么多天的周期。裁定值，规格未给：临时结算的夜超过两周仍未打分基本不会再打分。（2026-09-19）
    public static let unscoredLookbackDays = 14
    /// 分页追赶最多回看这么多天（规格 11.3：首次启动回填 90 天，追赶不超过回填深度）。
    public static let maxCatchUpDays = 90
    /// 库里最后一个已闭合周期与页里最早周期的开始时刻相差超过此值视为中间缺了周期（与 `FeatureRowBuilder` 同一口径）。
    public static var cycleGapThreshold: TimeInterval { FeatureRowBuilder.missingCycleGapThreshold }

    /// - `storedCycles`：库里的周期（含刚落库的这一页）。
    /// - `storedRecoveries`：这些周期在库里的 recovery。
    /// - `settlements`：库里近期的结算（按周期号查 `isProvisional`）。
    /// - `page`：本次 `/v2/cycle?limit=2` 那一页；`CycleSelection.latest` 是本次结算目标，它的 recovery 主路径已拉过。
    /// - `refetchesUsedToday`：当地日内已用掉的 recovery 补拉次数。
    public static func plan(
        storedCycles: [CycleRecord],
        storedRecoveries: [CycleID: RecoveryRecord],
        settlements: [DailySettlementSnapshot],
        page: [CycleRecord],
        now: Date,
        refetchesUsedToday: Int
    ) -> CatchUpPlan {
        CatchUpPlan(
            cycleFetchStart: cycleFetchStart(storedCycles: storedCycles, page: page, now: now),
            recoveryCycleIDs: recoveryCycleIDs(
                storedCycles: storedCycles, storedRecoveries: storedRecoveries,
                settlements: settlements, page: page, now: now, refetchesUsedToday: refetchesUsedToday
            )
        )
    }

    /// 见类型注释第一条。库里没有这一页之外的已闭合周期（首次运行、账号刚建）→ nil：那是回填的事，不是追赶。
    static func cycleFetchStart(storedCycles: [CycleRecord], page: [CycleRecord], now: Date) -> Date? {
        guard let pageEarliest = page.min(by: { $0.start < $1.start }) else { return nil }
        let pageIDs = Set(page.map(\.cycleID))
        let lastClosed = storedCycles
            .filter { !pageIDs.contains($0.cycleID) && $0.end != nil && $0.start < pageEarliest.start }
            .max { $0.start < $1.start }
        guard let lastClosed else { return nil }
        guard pageEarliest.start.timeIntervalSince(lastClosed.start) > cycleGapThreshold else { return nil }
        let floor = now.addingTimeInterval(-TimeInterval(maxCatchUpDays) * 86_400)
        return max(lastClosed.start, floor)
    }

    /// 见类型注释第二条。
    static func recoveryCycleIDs(
        storedCycles: [CycleRecord],
        storedRecoveries: [CycleID: RecoveryRecord],
        settlements: [DailySettlementSnapshot],
        page: [CycleRecord],
        now: Date,
        refetchesUsedToday: Int
    ) -> [CycleID] {
        let remaining = max(0, maxRecoveryRefetchesPerDay - refetchesUsedToday)
        guard remaining > 0 else { return [] }
        let target = CycleSelection.latest(in: page)?.cycleID
        let lookbackStart = now.addingTimeInterval(-TimeInterval(unscoredLookbackDays) * 86_400)
        let settlementByCycle = Dictionary(settlements.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer })

        let candidates = FeatureRowBuilder.sortedByStart(storedCycles).filter { cycle in
            guard cycle.cycleID != target, cycle.start >= lookbackStart, cycle.start <= now else { return false }
            guard needsRecoveryRefetch(storedRecoveries[cycle.cycleID]) else { return false }
            guard let settlement = settlementByCycle[cycle.cycleID.rawValue] else { return true }
            return settlement.isProvisional
        }
        return candidates.prefix(remaining).map(\.cycleID)
    }

    /// recovery 缺失或仍在 PENDING：要补拉。SCORED 不必，UNSCORABLE 是终态。
    static func needsRecoveryRefetch(_ recovery: RecoveryRecord?) -> Bool {
        guard let recovery else { return true }
        return recovery.scoreState == .pendingScore
    }
}
