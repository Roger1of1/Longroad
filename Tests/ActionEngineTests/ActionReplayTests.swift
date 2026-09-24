import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("回放：一次跑完与逐日生产路径逐位相同（阶段 4b 地基闸第 2 条）")
struct ActionReplayTests {

    /// 120 个下标（0…119，缺第 57、58 两天的结算）的合成序列，由固定种子的伪随机数加几段有意安排的事件组成：
    /// 前 5 天没有引擎输出、前 28 天 SWC 带未建立；第 30–32 天旅行（洛杉矶、晚睡）；第 40 天红夜被 R3 撤销；
    /// 第 50–51、88–89 天步数低（触发 2）；第 60 天 Kiviniemi 骤降；第 64–65 天连续高强度；第 70–76 天微生命低；
    /// 第 80–84 天带下（D 的连续冷却）；第 95 天步数行为发现；第 100 天急性黄；第 105 天红（急性到 111）。
    static func synthetic() -> [ActionDay] {
        var random = SplitMix64(seed: 20_260_924)
        let losAngeles: TimeInterval = -7 * 3_600
        return (0...119).filter { $0 != 57 && $0 != 58 }.map { index in
            F.day(index) { draft in
                draft.steps = Double(random.int(6_000...10_000))
                draft.onset = 23 * 60 + random.int(-40...40)
                if index % 9 == 4 { draft.onset = 30 + random.int(0...30) }
                let tst = F.duration(hours: 7) + Double(random.int(-20...20)) * 60
                draft.tst = tst
                draft.need = tst + Double(index % 6 == 1 ? random.int(35...80) : random.int(0...25)) * 60
                draft.strain = Double(random.int(5...14))
                draft.microlives = 0.5 + (random.unit() - 0.5)
                draft.isProvisional = index % 17 == 3

                var yellow = false
                let red = index == 40 || index == 105
                var band: BandPosition = index < 28 ? .unavailable : .within
                var kiviniemi = false
                var deviation: Double? = index % 13 == 7 ? nil : 0.02 + (random.unit() - 0.5) * 0.1
                if (50...51).contains(index) || (88...89).contains(index) { draft.steps = 3_000 }
                if index == 60 {
                    kiviniemi = true
                    deviation = -0.3
                }
                if (64...65).contains(index) { draft.strain = 20 }
                if (70...76).contains(index) { draft.microlives = -1.5 }
                if (80...84).contains(index) { band = .below }
                if index == 100 { yellow = true }
                if (30...32).contains(index) {
                    draft.labels = [.travel]
                    draft.offset = losAngeles
                    draft.onset = 30
                    draft.microlivesEvaluable = false
                }
                if index % 11 == 6 { draft.labels.insert(.training) }
                draft.engine = index < 5 ? nil : F.engine(
                    yellow: yellow, red: red, band: band, kiviniemi: kiviniemi, deviation: deviation, stepsDecline: index == 95
                )
            }
        }
    }

    /// 每天的上下文：首个打分日 = 下标 0；HRV 夜 = 截至当天有 ln rMSSD 观测的夜数；第 40 天的红被 R3 撤销。
    static func context(_ days: [ActionDay]) -> (ActionDay) -> TriggerContext {
        var hrvNights: [Int: Int] = [:]
        var running = 0
        for day in days.sorted(by: { $0.dayIndex < $1.dayIndex }) {
            if day.engine?.hasLnRMSSDObservation == true { running += 1 }
            hrvNights[day.dayIndex] = running
        }
        return { day in
            F.context(
                daysSinceFirstScored: day.dayIndex, scoredNights: day.dayIndex + 1, hrvNights: hrvNights[day.dayIndex] ?? 0,
                revised: [40]
            )
        }
    }

    /// 决定时刻：平常 07:30；每 7 天有一天 13:00（A / D / E 无时窗）；每 11 天有一天 21:00。
    static func decidedAt(_ day: ActionDay) -> Date {
        if day.dayIndex % 7 == 3 { return S.at(day.dayIndex, 13) }
        if day.dayIndex % 11 == 5 { return S.at(day.dayIndex, 21) }
        return S.at(day.dayIndex, 7, 30)
    }

    /// 采纳：只对已投放的决定给；四天里一天没采纳、D 每 5 天一次不可判。
    static func adoption(_ decision: DailyActionDecision) -> AdoptionOutcome? {
        guard decision.isIssued else { return nil }
        if decision.action == .easyDay && decision.dayIndex % 5 == 0 { return .unassessable }
        return decision.dayIndex % 4 == 1 ? .notAdopted : .adopted
    }

    static func deviceInconsistent(_ day: ActionDay) -> Bool {
        (90...92).contains(day.dayIndex)
    }

    @Test("回放：replay 一次跑完与逐日 decideDay（历史取前几天的输出）逐位相同（120 天合成序列）")
    func replayMatchesDailyProduction() throws {
        let days = Self.synthetic()
        let context = Self.context(days)
        let replayed = ActionSelector.replay(
            days: days, decidedAt: Self.decidedAt, context: context, adoption: Self.adoption,
            deviceInconsistent: Self.deviceInconsistent, calendar: S.calendar
        )

        // 逐日生产路径：每天只给回看窗 [t − lookback, t − 1] 内的历史与投放记录（乱序），昨天的决定按下标 t − 1 取。
        let lookback = ActionConstants.decisionLookbackDays
        var production: [DailyActionDecision] = []
        for (position, today) in days.enumerated() {
            let t = today.dayIndex
            let history = days[..<position].filter { $0.dayIndex >= t - lookback }
            let issued = production.compactMap(\.issued).filter { $0.dayIndex >= t - lookback }
            let yesterday = production.last { $0.dayIndex == t - 1 }
            let inputs = DayDecisionInputs(
                today: today,
                history: position % 2 == 0 ? history.reversed() : history,
                issued: position % 3 == 0 ? issued.reversed() : issued,
                yesterdayDecision: yesterday,
                yesterdayAdoption: yesterday.flatMap(Self.adoption),
                context: context(today),
                deviceInconsistent: Self.deviceInconsistent(today),
                decidedAt: Self.decidedAt(today),
                calendar: S.calendar
            )
            production.append(ActionSelector.decideDay(inputs))
        }

        #expect(replayed.count == 118 && production.count == 118)
        #expect(replayed.map(\.dayIndex) == days.map(\.dayIndex))
        for (lhs, rhs) in zip(replayed, production) {
            #expect(lhs == rhs, "day \(lhs.dayIndex)")
        }
        #expect(try S.canonicalJSON(replayed) == S.canonicalJSON(production))
        // 回放与输入顺序无关（打乱、重复的日子取最后一个）。
        let shuffled = days.reversed() + [days[10]]
        let again = ActionSelector.replay(
            days: Array(shuffled), decidedAt: Self.decidedAt, context: context, adoption: Self.adoption,
            deviceInconsistent: Self.deviceInconsistent, calendar: S.calendar
        )
        #expect(again == replayed)

        // 序列不是空跑：每个周期恰好一条决定，覆盖了全部日动作、巩固句、各种挡法与未投放的决定。
        let actions = Set(replayed.map(\.action))
        #expect(actions == [.walk, .bedtime, .extraSleep, .easyDay, .hold])
        #expect(replayed.contains { $0.consolidatedAfter != nil && $0.isIssued })
        #expect(replayed.contains { $0.action != .hold && !$0.isIssued })
        let reasons = Set(replayed.flatMap(\.blocked).map(\.reason))
        #expect(reasons.isSuperset(of: [.coldStart, .acuteRestriction, .cooldownConsecutive, .lowerPriority]))
        #expect(replayed.filter { $0.dayIndex < 42 }.allSatisfy { $0.action == .hold || $0.action == .easyDay })
        #expect(replayed.filter(\.deviceInconsistent).map(\.dayIndex) == [90, 91, 92])
    }
}
