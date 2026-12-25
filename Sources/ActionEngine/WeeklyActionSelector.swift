import Foundation

/// 周动作 W 的选择（规格 8.2 W、8.4、8.1 禁忌；阶段 4b 计划 Task 14 规则 F，裁定 R-A12）。纯函数，不读时钟。
///
/// 1. 源：`aerobicDecline`（`aerobicDeclines` 非空）；`vo2Stale`（`lastQualifiedVO2At` 为 nil 或早于 deliverAt − 28 天，
///    与年龄引擎「超 4 周无合格样本」同一口径）。源照常判定，开放与否另挡：`aerobicDecline` 随长期层（第 27 周）、
///    `vo2Stale` 第 84 天（`ActionColdStart`）；成立的源都没开放 → `coldStart`。
/// 2. 急性激活 → `acuteRestriction`（规格 8.1 禁忌「禁用 A 与 W」）。
/// 3. 周冷却（R-A12）：w − 1、w − 2 都发了 → `cooldownConsecutive`；[w − 7, w − 1] 内发了 ≥ 3 次 → `cooldownWindow`。
///    只数实际送出的（`IssuedWeeklyAction`）。
/// 4. 措辞：[w − 8, w − 1] 内最近一次送出的 variant + 1（模措辞数），没有为 0。
public enum WeeklyActionSelector {

    private typealias W = ActionConstants.Weekly

    public static func decide(_ inputs: WeeklyActionInputs, issued: [IssuedWeeklyAction]) -> WeeklyActionDecision {
        let w = inputs.weekIndex
        var sent: [Int: IssuedWeeklyAction] = [:]
        for record in issued where record.weekIndex < w {
            sent[record.weekIndex] = record
        }

        // 成立的源，按 `TriggerSource.allCases` 序（aerobicDecline 在 vo2Stale 之前）。
        var sources: [TriggerSource] = []
        if !inputs.aerobicDeclines.isEmpty { sources.append(.aerobicDecline) }
        if inputs.lastQualifiedVO2At.map({ $0 < staleCutoff(inputs.deliverAt) }) ?? true { sources.append(.vo2Stale) }

        func withoutAction(_ blocked: [BlockedCandidate]) -> WeeklyActionDecision {
            WeeklyActionDecision(
                weekIndex: w, deliverAt: inputs.deliverAt, action: nil, variant: 0, sources: sources, blocked: blocked
            )
        }

        guard let first = sources.first else { return withoutAction([]) }
        let open = sources.filter {
            ActionColdStart.isOpen(
                .weeklyAerobic, daysSinceFirstScored: inputs.daysSinceFirstScored, hrvNights: 0,
                longTermActive: inputs.longTermActive, source: $0
            )
        }
        guard let source = open.first else {
            return withoutAction([BlockedCandidate(action: .weeklyAerobic, source: first, reason: .coldStart)])
        }
        if let reason = blockReason(acuteActive: inputs.acuteActive, sent: sent, week: w) {
            return withoutAction([BlockedCandidate(action: .weeklyAerobic, source: source, reason: reason)])
        }

        let variant = nextVariant(sent: sent, week: w)
        return WeeklyActionDecision(
            weekIndex: w, deliverAt: inputs.deliverAt, action: .weeklyAerobic, variant: variant, sources: sources, blocked: []
        )
    }

    // MARK: - 内部

    /// deliverAt − 28 天：最近一个合格样本早于它即「超 4 周无合格样本」。Body age counts a reading longer, for 90 days since AgeEngine 3.8.0;
    /// this one asks for a walk that brings a new estimate, and keeps its 28.
    private static func staleCutoff(_ deliverAt: Date) -> Date {
        deliverAt.addingTimeInterval(-TimeInterval(ActionConstants.Triggers.vo2StaleAfterDays) * 86_400)
    }

    /// 急性 → 连续冷却 → 窗冷却；没被挡为 nil。
    private static func blockReason(acuteActive: Bool, sent: [Int: IssuedWeeklyAction], week w: Int) -> BlockReason? {
        if acuteActive { return .acuteRestriction }
        if (1...W.maxConsecutiveWeeks).allSatisfy({ sent[w - $0] != nil }) { return .cooldownConsecutive }
        let inWindow = ((w - W.windowWeeks + 1)..<w).filter { sent[$0] != nil }.count
        return inWindow >= W.maxPerWindow ? .cooldownWindow : nil
    }

    /// [w − 8, w − 1] 内最近一次送出的 variant + 1（模措辞数）；没有为 0。
    private static func nextVariant(sent: [Int: IssuedWeeklyAction], week w: Int) -> Int {
        let count = ActionCopy.variantCount(.weeklyAerobic)
        guard count > 0 else { return 0 }
        for index in stride(from: w - 1, through: w - W.variantLookbackWeeks, by: -1) {
            if let record = sent[index] { return ((record.variant + 1) % count + count) % count }
        }
        return 0
    }
}
