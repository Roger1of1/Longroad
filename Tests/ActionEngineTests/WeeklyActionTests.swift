import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("周动作 W：来源、冷启动、急性、周冷却与措辞轮换（规格 8.2 W、8.4、8.1 禁忌；R-A12）")
struct WeeklyActionTests {

    /// 第 20 周的周报时刻（周日 20:00 的某个固定时刻即可；选择器只拿它比 VO2 样本的新旧）。
    static let deliverAt = F.origin.addingTimeInterval(200 * 86_400)
    static let day: TimeInterval = 86_400

    static func inputs(
        week: Int = 20,
        daysSinceFirstScored: Int = 200,
        longTermActive: Bool = true,
        declines: [FeatureKey] = [],
        lastVO2: Date? = deliverAt.addingTimeInterval(-3 * day),
        acute: Bool = false
    ) -> WeeklyActionInputs {
        WeeklyActionInputs(
            weekIndex: week, deliverAt: deliverAt, daysSinceFirstScored: daysSinceFirstScored, longTermActive: longTermActive,
            aerobicDeclines: declines, lastQualifiedVO2At: lastVO2, acuteActive: acute
        )
    }

    @Test("周动作：第 84 天起 VO2 28 天无合格样本 → W；第 182 天起长期层 VO2 / 步速恶化 → W；好转与第 83 天不触发")
    func sources() {
        // VO2 过期：从没有合格样本，第 84 天出 W；第 83 天源成立但冷启动未开放。
        let stale = WeeklyActionSelector.decide(Self.inputs(daysSinceFirstScored: 84, longTermActive: false, lastVO2: nil), issued: [])
        #expect(stale.action == .weeklyAerobic && stale.sources == [.vo2Stale] && stale.blocked.isEmpty)
        #expect(stale.text(.zhHans) == "本周补一次户外有氧" && stale.variant == 0 && stale.weekIndex == 20 && stale.deliverAt == Self.deliverAt)
        let day83 = WeeklyActionSelector.decide(Self.inputs(daysSinceFirstScored: 83, longTermActive: false, lastVO2: nil), issued: [])
        #expect(day83.action == nil && day83.text(.zhHans) == nil)
        #expect(day83.blocked == [BlockedCandidate(action: .weeklyAerobic, source: .vo2Stale, reason: .coldStart)])

        // 28 天的边界（= 年龄引擎的「超 4 周无合格样本」）：恰 28 天前的样本不算过期，再早 1 秒过期。
        #expect(ActionConstants.Triggers.vo2StaleAfterDays == 28)
        let boundary = Self.deliverAt.addingTimeInterval(-28 * Self.day)
        #expect(WeeklyActionSelector.decide(Self.inputs(lastVO2: boundary), issued: []).action == nil)
        let expired = WeeklyActionSelector.decide(Self.inputs(lastVO2: boundary.addingTimeInterval(-1)), issued: [])
        #expect(expired.action == .weeklyAerobic && expired.sources == [.vo2Stale])

        // 长期层恶化：VO2 max 或步速；长期层没启用（第 27 周前）不出。
        for key in [FeatureKey.vo2Max, .walkingSpeed] {
            let decline = WeeklyActionSelector.decide(Self.inputs(daysSinceFirstScored: 182, declines: [key]), issued: [])
            #expect(decline.action == .weeklyAerobic && decline.sources == [.aerobicDecline], "\(key)")
        }
        let beforeLongTerm = WeeklyActionSelector.decide(
            Self.inputs(daysSinceFirstScored: 181, longTermActive: false, declines: [.vo2Max]), issued: []
        )
        #expect(beforeLongTerm.action == nil)
        #expect(beforeLongTerm.blocked == [BlockedCandidate(action: .weeklyAerobic, source: .aerobicDecline, reason: .coldStart)])
        // 两个源都在：按 allCases 序列出，挡时记第一个开放的源。
        let both = WeeklyActionSelector.decide(Self.inputs(declines: [.vo2Max], lastVO2: nil), issued: [])
        #expect(both.action == .weeklyAerobic && both.sources == [.aerobicDecline, .vo2Stale])

        // 好转不触发：引擎切片只收未好转的有氧发现，好转的 VO2 / 步速进不了 aerobicDeclines。
        let improving = LongTermFinding(
            key: .vo2Max, cumulativeChange: 2.5, credibleInterval: 1.0...4.0, isImprovement: true,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 190
        )
        let slice = F.engine(longTermFindings: [improving])
        #expect(slice.aerobicDeclines.isEmpty)
        let better = WeeklyActionSelector.decide(Self.inputs(declines: slice.aerobicDeclines), issued: [])
        #expect(better.action == nil && better.sources.isEmpty && better.blocked.isEmpty && better.text(.zhHans) == nil)
    }

    @Test("急性激活：W 被挡")
    func acuteBlocksWeekly() {
        // 规格 8.1 禁忌「急性层 R2 激活期间……禁用 A 与 W」。
        let blocked = WeeklyActionSelector.decide(Self.inputs(declines: [.vo2Max], lastVO2: nil, acute: true), issued: [])
        #expect(blocked.action == nil && blocked.text(.zhHans) == nil)
        #expect(blocked.sources == [.aerobicDecline, .vo2Stale])
        #expect(blocked.blocked == [BlockedCandidate(action: .weeklyAerobic, source: .aerobicDecline, reason: .acuteRestriction)])
    }

    @Test("周冷却：连续 2 周后第 3 周被挡；8 周内第 4 次被挡")
    func cooldown() {
        typealias W = ActionConstants.Weekly
        #expect(W.maxConsecutiveWeeks == 2 && W.windowWeeks == 8 && W.maxPerWindow == 3)
        let stale = Self.inputs(week: 20, lastVO2: nil)
        func sent(_ weeks: [Int]) -> [IssuedWeeklyAction] {
            weeks.enumerated().map { IssuedWeeklyAction(weekIndex: $0.element, variant: $0.offset % 2) }
        }

        // 上两周都发了 → 第 3 周挡。
        let third = WeeklyActionSelector.decide(stale, issued: sent([18, 19]))
        #expect(third.action == nil)
        #expect(third.blocked == [BlockedCandidate(action: .weeklyAerobic, source: .vo2Stale, reason: .cooldownConsecutive)])
        // 中间隔一周 → 照发。
        #expect(WeeklyActionSelector.decide(stale, issued: sent([17, 19])).action == .weeklyAerobic)

        // [w − 7, w − 1] 内已发 3 次 → 第 4 次挡；最早那次挪到 w − 8（窗外）→ 照发。
        let fourth = WeeklyActionSelector.decide(stale, issued: sent([13, 15, 17]))
        #expect(fourth.blocked == [BlockedCandidate(action: .weeklyAerobic, source: .vo2Stale, reason: .cooldownWindow)])
        #expect(WeeklyActionSelector.decide(stale, issued: sent([12, 15, 17])).action == .weeklyAerobic)
        // 不早于本周的记录丢弃。
        #expect(WeeklyActionSelector.decide(stale, issued: sent([20, 21, 17])).action == .weeklyAerobic)

        // 措辞按已发 W 的 variant 轮换：逐周决定、只把发出的记进 issued，相邻两次不同；隔 8 周以上从 0 起。
        var issued: [IssuedWeeklyAction] = []
        var variants: [Int] = []
        for week in 20...31 {
            let decision = WeeklyActionSelector.decide(Self.inputs(week: week, lastVO2: nil), issued: issued)
            guard let action = decision.action else { continue }
            #expect(action == .weeklyAerobic)
            issued.append(IssuedWeeklyAction(weekIndex: week, variant: decision.variant))
            variants.append(decision.variant)
            #expect(decision.text(.zhHans) == ActionCopy.render(.weeklyAerobic, parameters: .none, variant: decision.variant, language: .zhHans))
        }
        // 20、21 发，22 挡（连续），23 发，24–27 挡（[w − 7, w − 1] 里已有 20、21、23 三次），28、29 发，30 挡（连续），31 发。
        #expect(issued.map(\.weekIndex) == [20, 21, 23, 28, 29, 31])
        #expect(variants == [0, 1, 0, 1, 0, 1])
        #expect(ActionConstants.Weekly.variantLookbackWeeks == 8)
        #expect(WeeklyActionSelector.decide(stale, issued: [IssuedWeeklyAction(weekIndex: 12, variant: 0)]).variant == 1)
        #expect(WeeklyActionSelector.decide(stale, issued: [IssuedWeeklyAction(weekIndex: 11, variant: 0)]).variant == 0)
    }
}
