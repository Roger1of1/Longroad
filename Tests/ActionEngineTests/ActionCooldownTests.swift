import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("冷却：连续 ≤ 2 天、14 天 ≤ 5 次、只数已投放（规格 8.3 反习惯化；R-A6）")
struct ActionCooldownTests {

    @Test("冷却：同一动作连续第 3 天被挡，降到下一个候选")
    func consecutive() {
        #expect(ActionConstants.Cooldown.maxConsecutiveDays == 2)
        let days = S.with([.lateOnset, .sleepDebt])

        // B 昨天、前天都投放了 → 今天 B 挡（cooldownConsecutive），降到 C。
        let third = S.decide(days, issued: [S.issued(.bedtime, on: S.t - 1), S.issued(.bedtime, on: S.t - 2, variant: 1)])
        #expect(third.action == .extraSleep && third.chosenSource == .sleepDebt)
        #expect(third.blocked == [BlockedCandidate(action: .bedtime, source: .lateOnset, reason: .cooldownConsecutive)])

        // 连续只有 1 天（t − 1 与 t − 3，中间断开）、或前天是别的动作：B 照出。
        #expect(S.decide(days, issued: [S.issued(.bedtime, on: S.t - 1), S.issued(.bedtime, on: S.t - 3)]).action == .bedtime)
        #expect(S.decide(days, issued: [S.issued(.bedtime, on: S.t - 1), S.issued(.extraSleep, on: S.t - 2)]).action == .bedtime)
        // 巩固句（E）不算 B 的投放。
        #expect(S.decide(days, issued: [S.issued(.bedtime, on: S.t - 1), S.issued(.hold, on: S.t - 2, after: .bedtime)]).action == .bedtime)

        // 只有 B 一个候选：挡了就是 E 空行（B 的来源仍成立，不是好转日）。
        let alone = S.decide(S.with([.lateOnset]), issued: [S.issued(.bedtime, on: S.t - 1), S.issued(.bedtime, on: S.t - 2)])
        #expect(alone.action == .hold && alone.text(.zhHans) == nil && alone.blocked.map(\.reason) == [.cooldownConsecutive])
    }

    @Test("冷却：[t−13, t−1] 内第 6 次被挡（按 dayIndex 窗，不按条数）")
    func window() {
        typealias C = ActionConstants.Cooldown
        #expect(C.windowDays == 14 && C.maxPerWindow == 5)
        let days = S.with([.stepsDrift, .sleepDebt])

        // 窗内 5 次（t − 13 … t − 5，隔天，没有连续）→ 今天第 6 次挡，降到 C。
        let five = [13, 11, 9, 7, 5].map { S.issued(.walk, on: S.t - $0) }
        let sixth = S.decide(days, issued: five)
        #expect(sixth.action == .extraSleep)
        #expect(sixth.blocked == [BlockedCandidate(action: .walk, source: .stepsDrift, reason: .cooldownWindow)])

        // 最早那次挪到 t − 14（窗外）：窗内只有 4 次，照出。按「最近 5 条」数会误挡——记录恰好只有 5 条。
        let shifted = [14, 11, 9, 7, 5].map { S.issued(.walk, on: S.t - $0) }
        #expect(S.decide(days, issued: shifted).action == .walk)

        // 别的动作的投放不占 A 的名额；缺结算的日子（记录里没有的下标）不让窗往前伸。
        let mixed = [13, 11, 9, 7].map { S.issued(.walk, on: S.t - $0) }
            + [12, 10, 8, 6, 4].map { S.issued(.extraSleep, on: S.t - $0) }
            + [40, 30, 20].map { S.issued(.walk, on: S.t - $0) }
        #expect(S.decide(days, issued: mixed).action == .walk)

        // 连续与窗同时满足时记连续（规则 A 第 3 步先查连续）。
        let both = [13, 11, 9, 2, 1].map { S.issued(.walk, on: S.t - $0) }
        #expect(S.decide(days, issued: both).blocked.first?.reason == .cooldownConsecutive)

        // 不早于今天的记录丢弃（记录的是「严格早于今天」）。
        let future = [0, -1].map { S.issued(.walk, on: S.t - $0) } + [13, 11, 9, 7].map { S.issued(.walk, on: S.t - $0) }
        #expect(S.decide(days, issued: future).action == .walk)
    }

    @Test("冷却只数已投放：12:00 后决定的 A（无时窗）不算")
    func onlyIssuedCounts() {
        // 生产路径：前两天的决定按时序算出，issued 取各决定的 `.issued`。
        let t = S.t
        func decision(_ day: Int, hour: Int, issued: [IssuedAction]) -> DailyActionDecision {
            S.decide(S.with([.stepsDrift], through: day), issued: issued, decidedAt: S.at(day, hour))
        }
        let dayBefore = decision(t - 2, hour: 8, issued: [])
        #expect(dayBefore.action == .walk && dayBefore.isIssued && dayBefore.variant == 0)

        // 昨天 13:00 才决定：A 选中、有文案，但没有任何时窗 → 没投放，不进冷却也不进轮换。
        let late = decision(t - 1, hour: 13, issued: [dayBefore].compactMap(\.issued))
        #expect(late.action == .walk && late.text(.zhHans) != nil)
        #expect(late.morning == nil && late.evening == nil && !late.isIssued && late.issued == nil)

        let today = decision(t, hour: 8, issued: [dayBefore, late].compactMap(\.issued))
        #expect(today.action == .walk && today.blocked.isEmpty)
        // 轮换也只看已投放：上一次投放是前天的 variant 0 → 今天 1。
        #expect(today.variant == 1)

        // 对照：昨天 08:00 决定（已投放）→ 今天连续第 3 天，挡。
        let early = decision(t - 1, hour: 8, issued: [dayBefore].compactMap(\.issued))
        #expect(early.isIssued)
        let blocked = decision(t, hour: 8, issued: [dayBefore, early].compactMap(\.issued))
        #expect(blocked.action == .hold)
        #expect(blocked.blocked == [BlockedCandidate(action: .walk, source: .stepsDrift, reason: .cooldownConsecutive)])
    }

    @Test("Javaloyes：D 最多连续 2 天，第 3 天换下一个候选或 E（R-A6 出处）")
    func easyDayAtMostTwoInARow() {
        // 规格 8.2 D 参数列「连续完全休息日 ≤ 2（Javaloyes 2019）」= 冷却的「连续 ≤ 2」（R-A6）：带下连续 5 天，
        // D 出两天、第 3 天换 E、之后再出两天。
        let first = 96
        let days = S.quiet(through: 101) { index, draft in
            if (first...101).contains(index) { draft.engine = F.engine(band: .below) }
        }
        let decisions = ActionSelector.replay(
            days: days,
            decidedAt: { S.at($0.dayIndex, 8) },
            context: { _ in F.context() },
            adoption: { _ in .adopted },
            deviceInconsistent: { _ in false },
            calendar: S.calendar
        )
        let tail = decisions.filter { $0.dayIndex >= first }
        #expect(tail.map(\.action) == [.easyDay, .easyDay, .hold, .easyDay, .easyDay, .hold])
        // 第 3 天：D 记连续冷却；D 的来源仍成立 → 不是好转日，E 空行（即便昨天的 D 已采纳）。
        let third = tail[2]
        #expect(third.blocked == [BlockedCandidate(action: .easyDay, source: .hrvBelowBand, reason: .cooldownConsecutive)])
        #expect(third.text(.zhHans) == nil && third.consolidatedAfter == nil && !third.isIssued)

        // 第 3 天有别的候选（入睡晚）→ 换成它。
        let withBedtime = S.with([.hrvBelowBand, .lateOnset])
        let swapped = S.decide(withBedtime, issued: [S.issued(.easyDay, on: S.t - 1), S.issued(.easyDay, on: S.t - 2)])
        #expect(swapped.action == .bedtime)
        #expect(swapped.blocked == [BlockedCandidate(action: .easyDay, source: .hrvBelowBand, reason: .cooldownConsecutive)])
    }
}
