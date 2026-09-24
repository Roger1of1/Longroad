import Foundation
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 5 C 线（裁定 R-P5-C4）：日常结算的轮询节制，逐条规则。
@Suite("WHOOP 轮询节制")
struct WhoopPollPolicyTests {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let cycle = CycleID("c1")
    private let calendar = WhoopTrafficFixtures.utc

    private func budget(used: Int) -> WhoopRequestBudget {
        var budget = WhoopRequestBudget(on: now, calendar: calendar)
        budget.requests = used
        return budget
    }

    private func decide(
        _ phase: WhoopPollPhase, trigger: SettlementTrigger = .foreground, sinceLastPoll: TimeInterval?, used: Int = 4
    ) -> WhoopPollPolicy.Decision {
        WhoopPollPolicy.decide(
            trigger: trigger, phase: phase, now: now, lastPollAt: sinceLastPoll.map { now.addingTimeInterval(-$0) }, budget: budget(used: used)
        )
    }

    @Test("回填之后的重结算总是拉；从没拉过总是拉（首次连接）")
    func alwaysPoll() {
        #expect(decide(.settled(cycle, mainSleepEnd: now), trigger: .backfill, sinceLastPoll: 1, used: 12) == .poll)
        #expect(decide(.bootstrap, sinceLastPoll: nil) == .poll)
        #expect(decide(.settled(cycle, mainSleepEnd: now.addingTimeInterval(-3_600)), sinceLastPoll: nil) == .poll)
    }

    @Test("等打分、首次连接：隔 5 min；不拉时给「等打分」与下一次可拉的时刻")
    func pending() {
        #expect(decide(.awaitingSettlement(cycle), sinceLastPoll: 299) == .skip(.pending(nextAttempt: now.addingTimeInterval(1))))
        #expect(decide(.awaitingSettlement(cycle), sinceLastPoll: 300) == .poll)
        #expect(decide(.bootstrap, sinceLastPoll: 60) == .skip(.noData))
    }

    @Test("临时结算之后：隔 60 min；睡眠观察者隔 5 min")
    func provisional() {
        #expect(decide(.provisional(cycle), sinceLastPoll: 3_000) == .skip(.alreadySettled(cycle)))
        #expect(decide(.provisional(cycle), sinceLastPoll: 3_600) == .poll)
        #expect(decide(.provisional(cycle), trigger: .healthKitSleepObserver, sinceLastPoll: 300) == .poll)
    }

    @Test("已正式结算：白天（醒后 < 16 h）每 4 h 一次更正检查且当日还剩 ≥ 8 次；夜里（16–23 h）不拉；23 h 起每 45 min 一个找新周期的探针；观察者隔 5 min、完整地拉")
    func settled() {
        let woke = { (hours: Double) in WhoopPollPhase.settled(cycle, mainSleepEnd: now.addingTimeInterval(-hours * 3_600)) }
        // 白天：更正检查。
        #expect(decide(woke(6), sinceLastPoll: 4 * 3_600, used: 4) == .poll)
        #expect(decide(woke(6), sinceLastPoll: 4 * 3_600 - 1, used: 4) == .skip(.alreadySettled(cycle)))
        #expect(decide(woke(6), sinceLastPoll: 5 * 3_600, used: 5) == .skip(.alreadySettled(cycle)), "只剩 7 次：留给次日清晨")
        // 夜里：不拉。
        #expect(decide(woke(18), sinceLastPoll: 10 * 3_600, used: 0) == .skip(.alreadySettled(cycle)))
        #expect(decide(woke(22.9), sinceLastPoll: 10 * 3_600, used: 0) == .skip(.alreadySettled(cycle)))
        // 下一次起床前后：找新周期的探针（先只拉周期那一页）。
        #expect(decide(woke(23), sinceLastPoll: 2_700) == .probe(cycle))
        #expect(decide(woke(24), sinceLastPoll: 2_699) == .skip(.alreadySettled(cycle)))
        // 不知道主睡眠结束：按找新周期。
        #expect(decide(.settled(cycle, mainSleepEnd: nil), sinceLastPoll: 2_700) == .probe(cycle))
        // 睡眠观察者（WHOOP 刚写了睡眠）：夜里也拉，隔 5 min。
        #expect(decide(woke(18), trigger: .healthKitSleepObserver, sinceLastPoll: 300) == .poll)
        #expect(decide(woke(18), trigger: .healthKitSleepObserver, sinceLastPoll: 299) == .skip(.alreadySettled(cycle)))
    }

    @Test("当日预算用尽：任何一段都至少隔 60 min（涓流），到点照拉——不会整天结算不出来")
    func exhaustedTrickle() {
        #expect(decide(.awaitingSettlement(cycle), sinceLastPoll: 3_599, used: 12)
                    == .skip(.pending(nextAttempt: now.addingTimeInterval(1))))
        #expect(decide(.awaitingSettlement(cycle), sinceLastPoll: 3_600, used: 12) == .poll)
        #expect(decide(.settled(cycle, mainSleepEnd: now), trigger: .healthKitSleepObserver, sinceLastPoll: 600, used: 15)
                    == .skip(.alreadySettled(cycle)))
        #expect(decide(.settled(cycle, mainSleepEnd: now.addingTimeInterval(-23 * 3_600)), sinceLastPoll: 3_600, used: 12) == .probe(cycle))
    }

    @Test("时钟倒退（改了系统时间）：当作隔了很久，照拉")
    func clockWentBackwards() {
        #expect(decide(.awaitingSettlement(cycle), sinceLastPoll: -600) == .poll)
    }
}
