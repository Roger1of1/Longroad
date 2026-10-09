import Foundation
import Testing
@testable import AppCore

/// 急性红色的推送决定（规格 7.1 推送规则、7.4；阶段 4 Task 12 规则 A）：红夜按 7 天链式分事件；事件里第一个实际送出的红夜首推；
/// 以首推日为锚每 7 天一个窗、每窗至多一条升级；抑制的红夜不推但仍算进事件；07:00–22:00 立即，否则顺延到下一个 07:00。
@Suite("急性推送决定（规格 7.1 / 7.4）")
struct AcutePushPolicyTests {
    /// day 0 09:00 +08:00：时段内。
    static let morning = Fixture.at(day: 0, hour: 9)

    static func night(
        _ day: Int, red: Bool = true, statistic: Double = 5, threshold: Double? = 4, labels: [String] = []
    ) -> AcuteNight {
        AcuteNight(cycleID: "c\(day)", dayIndex: day, isRed: red, statistic: statistic, threshold: threshold, labels: labels)
    }

    static func decide(
        _ tonight: AcuteNight, history: [AcuteNight] = [], delivered: [NotificationRecord] = [],
        guards: NotificationGuards = NotificationGuards(), now: Date = morning
    ) -> AcutePushDecision {
        AcutePushPolicy.decide(
            tonight: tonight, history: history, delivered: delivered, guards: guards, now: now, calendar: Fixture.calendar
        )
    }

    /// 按夜序逐个红夜决定，送出的记进 `delivered`（协调器的做法）；返回每个红夜的结果（首推 / 升级 / 不推的理由）。
    /// 红夜之间的非红夜不影响决定（只有红夜进事件分段），这里不放。
    static func simulate(
        redDays: [Int], guards: (Int) -> NotificationGuards = { _ in NotificationGuards() }
    ) -> [Int: String] {
        var history: [AcuteNight] = []
        var delivered: [NotificationRecord] = []
        var outcome: [Int: String] = [:]
        for day in redDays {
            let tonight = night(day)
            switch decide(tonight, history: history, delivered: delivered, guards: guards(day)) {
            case .deliver(let record):
                delivered.append(record)
                outcome[day] = record.kind.rawValue
            case .none(let reason):
                outcome[day] = reason
            }
            history.append(tonight)
        }
        return outcome
    }

    @Test("事件首个红夜推 acuteInitial：id 按周期、时段内立即、系统推送；四要素：睡眠 RHR 恶化、连续 N 晚、当夜标签 CLOCK_SHIFT > TRAINING > LATE > WEEKEND")
    func firstRedNightOfEventIsInitial() throws {
        let history = [Self.night(97, red: false, statistic: 1), Self.night(98, red: false, statistic: 4.5), Self.night(99, red: false, statistic: 4.2)]
        let decision = Self.decide(Self.night(100, labels: ["LATE", "TRAINING", "WEEKEND"]), history: history)
        guard case .deliver(let record) = decision else {
            Issue.record("应推送，得到 \(decision)")
            return
        }
        #expect(record.id == "acute.c100")
        #expect(record.kind == .acuteInitial)
        #expect(record.cycleID == "c100")
        #expect(record.dayIndex == 100)
        #expect(record.deliverAt == Self.morning)
        #expect(record.channel == .push)
        #expect(record.facts == NotificationFacts(
            layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 3, windowWeeks: nil,
            cause: .label("TRAINING"), action: nil
        ))

        // 原因的优先级：没有 TRAINING 取 LATE，再取 WEEKEND；都没有 → 常见外因。
        let late = Self.decide(Self.night(100, labels: ["LATE", "WEEKEND"]))
        let weekend = Self.decide(Self.night(100, labels: ["LUTEAL", "WEEKEND"]))
        let none = Self.decide(Self.night(100, labels: ["TRAVEL"]))
        guard case .deliver(let lateRecord) = late, case .deliver(let weekendRecord) = weekend, case .deliver(let noneRecord) = none else {
            Issue.record("三条都应推送")
            return
        }
        #expect(lateRecord.facts.cause == .label("LATE"))
        #expect(weekendRecord.facts.cause == .label("WEEKEND"))
        #expect(noneRecord.facts.cause == .commonExternal)
        // 规格 7.1（2.17.0 起）：当夜带 CLOCK_SHIFT 时最可能的原因说时钟拨动，排在训练之前。
        let shifted = Self.decide(Self.night(100, labels: ["TRAINING", "CLOCK_SHIFT"]))
        guard case .deliver(let shiftedRecord) = shifted else {
            Issue.record("带 CLOCK_SHIFT 的红夜应推送")
            return
        }
        #expect(shiftedRecord.facts.cause == .label("CLOCK_SHIFT"))
        // 连续晚数至少 2（确认要连续两夜越阈）：看不到前一夜（没有历史、或旧事件没有阈值）时按 2。
        #expect(noneRecord.facts.consecutiveNights == 2)
        #expect(Self.decide(Self.night(100, red: false)) == .none(reason: AcutePushPolicy.Reason.notRed))
    }

    @Test("7 天内第二个红夜推一次升级，第三个不推")
    func secondRedWithinSevenDaysEscalatesThirdDoesNot() {
        let outcome = Self.simulate(redDays: [100, 102, 105])
        #expect(outcome[100] == NotificationKind.acuteInitial.rawValue)
        #expect(outcome[102] == NotificationKind.acuteEscalation.rawValue)
        #expect(outcome[105] == AcutePushPolicy.Reason.escalationWindowUsed)
    }

    @Test("第 8–14 天窗口再允许一次升级（窗以首推日为锚，不随红夜滑动）")
    func secondWindowAllowsAnotherEscalation() {
        // 首推 100：W1 = (100, 107]、W2 = (107, 114]、W3 = (114, 121]。
        let outcome = Self.simulate(redDays: [100, 103, 106, 109, 111, 114, 115])
        #expect(outcome[100] == NotificationKind.acuteInitial.rawValue)
        #expect(outcome[103] == NotificationKind.acuteEscalation.rawValue)
        #expect(outcome[106] == AcutePushPolicy.Reason.escalationWindowUsed)
        #expect(outcome[109] == NotificationKind.acuteEscalation.rawValue, "第 9 天落在 W2，距上一条推送只有 6 天也照推")
        #expect(outcome[111] == AcutePushPolicy.Reason.escalationWindowUsed)
        #expect(outcome[114] == AcutePushPolicy.Reason.escalationWindowUsed, "W2 右端含 114")
        #expect(outcome[115] == NotificationKind.acuteEscalation.rawValue)
    }

    @Test("相隔 > 7 天无红 → 新事件，重新首推；恰好 7 天仍是同一事件")
    func gapOverSevenDaysStartsNewEvent() {
        let outcome = Self.simulate(redDays: [100, 107, 115])
        #expect(outcome[100] == NotificationKind.acuteInitial.rawValue)
        #expect(outcome[107] == NotificationKind.acuteEscalation.rawValue, "相隔 7 天：同一事件")
        #expect(outcome[115] == NotificationKind.acuteInitial.rawValue, "相隔 8 天：新事件")
        #expect(Self.simulate(redDays: [100, 108])[108] == NotificationKind.acuteInitial.rawValue)
    }

    @Test("同一周期重结算不重推（临时 → 正式、修正：id 相同）")
    func resettledCycleIsNotPushedAgain() throws {
        guard case .deliver(let first) = Self.decide(Self.night(100)) else {
            Issue.record("首推应送出")
            return
        }
        let again = Self.decide(Self.night(100, statistic: 7.5), history: [], delivered: [first], now: Self.morning.addingTimeInterval(3_600))
        #expect(again == .none(reason: AcutePushPolicy.Reason.alreadyDelivered))

        // 临时结算时红、已推；正式结算时这一夜不红了。推过的夜仍把事件连着：3 天后的红夜是升级，不是又一条首推。
        let later = Self.decide(Self.night(103), history: [Self.night(100, red: false, statistic: 2)], delivered: [first])
        guard case .deliver(let escalation) = later else {
            Issue.record("应推送升级，得到 \(later)")
            return
        }
        #expect(escalation.kind == .acuteEscalation)
    }

    @Test("设备不一致期间的红夜不推；解除后同一事件的下一个红夜按首推发；被抑制的红夜仍算进事件")
    func deviceInconsistentSuppressesButStillCountsInEvent() {
        let suppressedFirst = Self.simulate(redDays: [100, 102, 104]) { day in
            NotificationGuards(deviceInconsistent: day == 100)
        }
        #expect(suppressedFirst[100] == AcutePushPolicy.Reason.deviceInconsistent)
        #expect(suppressedFirst[102] == NotificationKind.acuteInitial.rawValue)
        #expect(suppressedFirst[104] == NotificationKind.acuteEscalation.rawValue, "首推日 102 起的 W1 = (102, 109]")

        // 100 首推、106 被抑制、112：112 距 100 有 12 天，只靠被抑制的 106 才连成同一事件 → 升级（W2 = (107, 114]），不是首推。
        let chained = Self.simulate(redDays: [100, 106, 112]) { day in
            NotificationGuards(deviceInconsistent: day == 106)
        }
        #expect(chained[100] == NotificationKind.acuteInitial.rawValue)
        #expect(chained[106] == AcutePushPolicy.Reason.deviceInconsistent)
        #expect(chained[112] == NotificationKind.acuteEscalation.rawValue)
    }

    @Test("身体不适（T15）：标签夜的红夜不推；起于标签期内的事件整件不推（7 天链）；事件中途的标签夜只挡那一夜；隔 > 7 天的新事件照推")
    func userMarkedUnwellSuppresses() {
        let unwell = ["FEELING_UNWELL"]
        #expect(Self.decide(Self.night(100, labels: unwell)) == .none(reason: AcutePushPolicy.Reason.userMarkedUnwell))
        // 事件的第一个红夜（100）带标签：之后同一事件的红夜都不推，即使它们自己不带。
        let started = [Self.night(100, labels: unwell), Self.night(102)]
        #expect(Self.decide(Self.night(104), history: started) == .none(reason: AcutePushPolicy.Reason.userMarkedUnwell))
        // 隔 > 7 天的红夜是新事件，照常首推。
        guard case .deliver(let fresh) = Self.decide(Self.night(112), history: started + [Self.night(104)]) else {
            Issue.record("新事件应首推")
            return
        }
        #expect(fresh.kind == .acuteInitial)
        // 100 首推（没有标签）、102 带标签被挡、104 照常升级（事件不是起于标签期内）。
        var history: [AcuteNight] = []
        var delivered: [NotificationRecord] = []
        var outcome: [Int: String] = [:]
        for tonight in [Self.night(100), Self.night(102, labels: unwell), Self.night(104)] {
            switch Self.decide(tonight, history: history, delivered: delivered) {
            case .deliver(let record):
                delivered.append(record)
                outcome[tonight.dayIndex] = record.kind.rawValue
            case .none(let reason):
                outcome[tonight.dayIndex] = reason
            }
            history.append(tonight)
        }
        #expect(outcome[100] == NotificationKind.acuteInitial.rawValue)
        #expect(outcome[102] == AcutePushPolicy.Reason.userMarkedUnwell)
        #expect(outcome[104] == NotificationKind.acuteEscalation.rawValue)
    }

    @Test("急性交给 WHOOP 时不推；readiness 关掉急性层时不推")
    func deferredToWhoopOrNotReadySuppresses() {
        #expect(Self.decide(Self.night(100), guards: NotificationGuards(acuteDeferredToWhoop: true))
            == .none(reason: AcutePushPolicy.Reason.deferredToWhoop))
        #expect(Self.decide(Self.night(100), guards: NotificationGuards(readiness: [.longTerm, .behavior]))
            == .none(reason: AcutePushPolicy.Reason.notReady))
    }

    @Test("收紧一级：统计量 < 1.25 h 不推；阈值缺失且收紧 > 0 不推；二级 1.5 h；零级不看阈值")
    func tighteningRaisesStatisticRequirement() {
        let one = NotificationGuards(tightening: [.acute: 1])
        #expect(Self.decide(Self.night(100, statistic: 4.99, threshold: 4), guards: one) == .none(reason: AcutePushPolicy.Reason.tightened))
        #expect(Self.decide(Self.night(100, statistic: 5.0, threshold: 4), guards: one).isDeliver, "边界 1.25 × 4 = 5 放行")
        #expect(Self.decide(Self.night(100, statistic: 9, threshold: nil), guards: one)
            == .none(reason: AcutePushPolicy.Reason.thresholdMissing))

        let two = NotificationGuards(tightening: [.acute: 2])
        #expect(Self.decide(Self.night(100, statistic: 5.99, threshold: 4), guards: two) == .none(reason: AcutePushPolicy.Reason.tightened))
        #expect(Self.decide(Self.night(100, statistic: 6.0, threshold: 4), guards: two).isDeliver)
        // 其它层的收紧不影响急性。
        #expect(Self.decide(Self.night(100, statistic: 4.1, threshold: 4), guards: NotificationGuards(tightening: [.longTerm: 2])).isDeliver)
        #expect(Self.decide(Self.night(100, statistic: 4.1, threshold: nil)).isDeliver, "零级：阶段 4 之前没有阈值的事件照推")
    }

    @Test("22:00 后的决定顺延到次日 07:00；07:00 前顺延到当天 07:00；时段内立即")
    func outsideWindowDefersToSevenAM() throws {
        func deliverAt(_ now: Date) -> Date? {
            guard case .deliver(let record) = Self.decide(Self.night(100), now: now) else { return nil }
            return record.deliverAt
        }
        #expect(deliverAt(Fixture.at(day: 0, hour: 22)) == Fixture.at(day: 1, hour: 7))
        #expect(deliverAt(Fixture.at(day: 0, hour: 23.5)) == Fixture.at(day: 1, hour: 7))
        #expect(deliverAt(Fixture.at(day: 1, hour: 5)) == Fixture.at(day: 1, hour: 7))
        #expect(deliverAt(Fixture.at(day: 0, hour: 21 + 59.0 / 60)) == Fixture.at(day: 0, hour: 21 + 59.0 / 60))
        #expect(deliverAt(Fixture.at(day: 0, hour: 7)) == Fixture.at(day: 0, hour: 7))
    }

    @Test("前台走横幅通道；前台但顺延到之后的时刻仍走系统推送")
    func foregroundUsesBanner() {
        let foreground = NotificationGuards(appInForeground: true)
        guard case .deliver(let now) = Self.decide(Self.night(100), guards: foreground),
              case .deliver(let deferred) = Self.decide(Self.night(100), guards: foreground, now: Fixture.at(day: 0, hour: 23)) else {
            Issue.record("两条都应推送")
            return
        }
        #expect(now.channel == .banner)
        #expect(deferred.channel == .push)
        #expect(deferred.deliverAt == Fixture.at(day: 1, hour: 7))
    }
}

extension AcutePushDecision {
    var isDeliver: Bool {
        if case .deliver = self { return true }
        return false
    }
}
