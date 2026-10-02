import ActionEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周报口（阶段 4b Task 16 规则 E、裁定 R-A18）：W 候选进周报、动作码记进通知事实、只有 W 的周报的反馈改落 `actionFeedback`、
/// 周候选在 HealthKit 读失败时回退本周缓存。串行（内存库）。
@Suite("动作服务：周报口（阶段 4b Task 16）", .serialized)
struct ActionWeeklyTests {

    private static let candidate = WeeklyActionCandidate(actionID: "W", variant: 1)

    @Test("周报：W 候选进 select、facts.actionID = \"W\"；旧 NotificationFacts JSON 无键解出 nil")
    func weeklyCandidateFlowsIntoTheDigest() async throws {
        let asked = AskedWeeks()
        let harness = try NotificationCoordinatorTests.Harness(weeklyAction: { deliverAt, week in
            await asked.record(deliverAt, week)
            return Self.candidate
        })
        try await harness.settle(day: 100, red: false)
        await harness.coordinator.afterSettlement()

        #expect(await asked.calls == [AskedWeeks.Call(deliverAt: NotificationCoordinatorTests.sunday, week: NotificationCoordinatorTests.weekIndex)])
        let scheduled = try #require(try await harness.records(NotificationCoordinatorTests.scheduled).last)
        #expect(scheduled.id == NotificationCoordinatorTests.weeklyID)
        #expect(scheduled.facts.featureKey == nil, "没有发现：只有 W 的周报")
        // 语言中立（阶段 5 copy-en，裁定 R-P5-A5）：记录只带动作码与措辞序号，不存文字；文字在渲染时按语言给出。
        #expect(scheduled.facts.action == nil && scheduled.facts.actionVariant == Self.candidate.variant)
        #expect(scheduled.facts.actionID == "W")
        #expect(scheduled.facts.weeklyActionText(.zhHans) == "这周出门快走或跑一次")
        #expect(scheduled.facts.weeklyActionText(.en) == "Get outside for a brisk walk or run")

        // 这一版之前落的通知事实没有 actionID 键：解出 nil。
        let legacy = Data(#"{"action":null,"featureKey":"vo2Max","layer":"longTerm","windowWeeks":8,"worsening":true}"#.utf8)
        let facts = try CanonicalJSON.decode(NotificationFacts.self, from: legacy)
        #expect(facts.actionID == nil && facts.featureKey == "vo2Max")
        // nil 不写键：没有周动作的记录与这一版之前同形。
        #expect(!String(decoding: try CanonicalJSON.encode(facts), as: UTF8.self).contains("actionID"))
    }

    @Test("周报：只有 W 的周报的反馈落 actionFeedback、收紧级不变")
    func weeklyActionOnlyFeedbackGoesToActionFeedback() async throws {
        let harness = try NotificationCoordinatorTests.Harness(weeklyAction: { _, _ in Self.candidate })
        try await harness.settle(day: 100, red: false)
        await harness.coordinator.afterSettlement()

        harness.clock.set(NotificationCoordinatorTests.sunday.addingTimeInterval(600))
        for _ in 0..<8 {
            await harness.coordinator.recordFeedback(notificationID: NotificationCoordinatorTests.weeklyID, useful: false)
        }
        #expect(try await harness.records(NotificationCoordinatorTests.sent).map(\.id) == [NotificationCoordinatorTests.weeklyID])
        #expect(try await harness.feedback().isEmpty, "不进检测器的反馈（PPV）")
        let actionFeedback = try await harness.store.events(kind: AppCoreConstants.Action.feedbackEventKind).map {
            try CanonicalJSON.decode(NotificationFeedback.self, from: $0.detail)
        }
        #expect(actionFeedback.count == 8)
        #expect(actionFeedback.allSatisfy { $0.layer == .behavior && !$0.useful && $0.notificationID == NotificationCoordinatorTests.weeklyID })
        #expect(DetectorTightening.levels(feedback: try await harness.feedback()) == DetectorTightening.levels(feedback: []), "收紧级不变")

        // 静态入口（组合根没建好协调器时 app 直接调）同一分流，返回落下的那条。
        let direct = try await NotificationCoordinator.recordFeedback(
            store: harness.store, defaults: harness.defaults, notificationID: NotificationCoordinatorTests.weeklyID, useful: true,
            at: NotificationCoordinatorTests.sunday.addingTimeInterval(900)
        )
        #expect(direct?.layer == .behavior)
        #expect(try await harness.store.events(kind: AppCoreConstants.Action.feedbackEventKind).count == 9)
    }

    @Test("周候选：HealthKit 读失败时回退本周缓存；换周不用上周缓存")
    func weeklyCandidateFallsBackToThisWeeksCache() async throws {
        // 第 0…90 天、首个打分日第 0 天：送达（第 92 天）时已过第 84 天，VO2 max 从没有合格样本 → W（vo2Stale）。
        let harness = try ActionHarness(now: Fixture.at(day: 90, hour: 9))
        try await ActionFixtures.seed(harness.store, days: 0...90)
        let deliverAt = Fixture.at(day: 92, hour: 20)
        let week = WeekIndex.index(of: deliverAt, calendar: Fixture.calendar)

        let fresh = try #require(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week))
        #expect(fresh.actionID == "W")
        #expect(fresh.variant == 0)

        harness.fakes.setVO2Error(FakeFailure(message: "locked"))
        #expect(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week) == fresh, "本周：回退缓存")
        let nextWeek = deliverAt.addingTimeInterval(7 * 86_400)
        #expect(await harness.service.weeklyCandidate(deliverAt: nextWeek, weekIndex: week + 1) == nil, "换周不用上周缓存")

        // 读得到时现算：最近 4 周有合格样本 → 不给 W（并覆盖缓存）。
        harness.fakes.setVO2Error(nil)
        harness.fakes.setVO2([(Fixture.at(day: 80, hour: 8), 45)])
        #expect(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week) == nil)
        harness.fakes.setVO2Error(FakeFailure(message: "locked"))
        #expect(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week) == nil, "缓存的是这周「不给」")
    }

    @Test("周候选（阶段 7 Task 18 / 27）：两个心肺通道进了周报（排除集为空）→ 步行心率走高、心率恢复走低的长期发现是 W 的来源；好转不算")
    func cardioFindingsSourceW() async throws {
        let cases: [(key: FeatureKey, change: Double, improving: Bool, expectW: Bool)] = [
            (.walkingHeartRate, 6, false, true), (.heartRateRecovery, -6, false, true), (.walkingHeartRate, -6, true, false),
        ]
        for item in cases {
            let harness = try ActionHarness(now: Fixture.at(day: 90, hour: 9))
            try await ActionFixtures.seed(harness.store, days: 0...90)
            // 最近 4 周有合格的 VO2 max 样本：没有 vo2Stale，W 只能来自发现。
            harness.fakes.setVO2([(Fixture.at(day: 80, hour: 8), 45)])
            let deliverAt = Fixture.at(day: 92, hour: 20)
            let week = WeekIndex.index(of: deliverAt, calendar: Fixture.calendar)
            #expect(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week) == nil, "\(item.key)：没有发现")

            let event = EngineFindingEvent(dayIndex: 86, layer: .longTerm, longTerm: LongTermFinding(
                key: item.key, cumulativeChange: item.change, credibleInterval: min(item.change, 0)...max(item.change, 0),
                isImprovement: item.improving, exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 86
            ), behavior: nil, cycleStart: Fixture.at(day: 85, hour: 23))
            try await harness.store.appendEvent(
                cycleID: ActionFixtures.cycleID(86), kind: EngineService.findingEventKind, detail: try JSONEncoder().encode(event),
                at: Fixture.at(day: 86, hour: 7.5)
            )
            let candidate = await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week)
            #expect((candidate?.actionID == "W") == item.expectW, "\(item.key) improving \(item.improving)")
        }
    }

    @Test("周候选：已送出的 W 按周冷却（连续 2 周后第 3 周挡）并按送出的文案轮换措辞")
    func weeklyCooldownAndVariantReadSentDigests() async throws {
        let harness = try ActionHarness(now: Fixture.at(day: 90, hour: 9))
        try await ActionFixtures.seed(harness.store, days: 0...90)
        let deliverAt = Fixture.at(day: 92, hour: 20)
        let week = WeekIndex.index(of: deliverAt, calendar: Fixture.calendar)
        let texts = ActionLibrary.entry(.weeklyAerobic).templates.indices.compactMap {
            ActionCopy.render(.weeklyAerobic, parameters: .none, variant: $0, language: .zhHans)
        }
        #expect(texts.count >= 2)

        // 上一周送出过 W（措辞 0）：本周轮到措辞 1。
        try await sendWeekly(harness.store, week: week - 1, deliverAt: deliverAt.addingTimeInterval(-7 * 86_400), text: texts[0])
        #expect(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week)?.variant == 1, "旧记录只有文字：按文字对回模板（\(texts[0])）")

        // 再往前一周也送过：连续两周 → 本周挡。
        try await sendWeekly(harness.store, week: week - 2, deliverAt: deliverAt.addingTimeInterval(-14 * 86_400), text: texts[1])
        #expect(await harness.service.weeklyCandidate(deliverAt: deliverAt, weekIndex: week) == nil)
    }

    @Test("周报链（收口闸第 2 条，真实接线）：W 候选 → 周报预约 → 过了送达时刻落 notificationSent（带 actionID）→ 下周读回（措辞轮换、连续两周后挡）→ 送出 7 天后恰好一条 W 采纳")
    func weeklyChainEndToEnd() async throws {
        // 第 0…90 天（第 90 天是周六），首个打分日第 0 天、VO2 max 从没有合格样本 → W（vo2Stale，第 84 天起开放）。
        let harness = try ActionHarness(now: Fixture.at(day: 90, hour: 9))
        try await ActionFixtures.seed(harness.store, days: 0...90)
        let service = harness.service
        let scheduler = FakeNotificationScheduler()
        let coordinator = NotificationCoordinator(
            store: harness.store,
            engine: EngineService(store: harness.store, profile: ActionFixtures.profile, seed: 1, now: harness.clock.closure),
            scheduler: scheduler, gate: AcuteNotificationGate(defaults: harness.defaults, now: harness.clock.closure, calendar: Fixture.calendar),
            defaults: harness.defaults, now: harness.clock.closure, calendar: Fixture.calendar, isForeground: { false },
            weeklyAction: { await service.weeklyCandidate(deliverAt: $0, weekIndex: $1) },
            language: .zhHans
        )
        let texts = ActionLibrary.entry(.weeklyAerobic).templates.indices.compactMap {
            ActionCopy.render(.weeklyAerobic, parameters: .none, variant: $0, language: .zhHans)
        }
        let firstDelivery = Fixture.at(day: 91, hour: 20)
        let week = WeekIndex.index(of: firstDelivery, calendar: Fixture.calendar)
        func sentWeekly() async throws -> [NotificationRecord] {
            try await NotificationCoordinator.sentRecords(store: harness.store).filter(ActionService.carriesWeeklyAction)
        }

        await coordinator.appBecameActive()
        harness.clock.set(firstDelivery.addingTimeInterval(3_600))
        await coordinator.appBecameActive()
        let first = try await sentWeekly()
        #expect(first.map(\.id) == [WeeklyDigestPolicy.id(weekIndex: week)])
        #expect(first.first?.facts.actionID == "W" && first.first?.facts.actionVariant == 0 && first.first?.facts.action == nil)
        #expect(first.first?.facts.weeklyActionText(.zhHans) == texts[0])

        // 下一周：读回上周送出的 W，措辞轮到 1；送出。
        harness.clock.set(firstDelivery.addingTimeInterval(7 * 86_400 + 3_600))
        await coordinator.appBecameActive()
        let second = try await sentWeekly()
        #expect(second.map(\.id) == [WeeklyDigestPolicy.id(weekIndex: week), WeeklyDigestPolicy.id(weekIndex: week + 1)])
        #expect(second.last?.facts.actionVariant == 1 && second.last?.facts.weeklyActionText(.zhHans) == texts[1])
        // 再下一周：连续两周都送过 W → 挡；没有别的候选 → 取消那一周的 id。
        #expect(await scheduler.cancelled.last == WeeklyDigestPolicy.id(weekIndex: week + 2))

        // 第一条 W 送出满 7 天（此刻）之后的结算：恰好一条 W 采纳（周序号 = 那一周；锻炼与样本都没有 → 未采纳）；重跑不重复。
        await service.afterSettlement()
        await service.afterSettlement()
        let adoptions = try await ActionFixtures.adoptions(harness.store).filter { $0.action == .weeklyAerobic }
        #expect(adoptions.map(\.weekIndex) == [week])
        #expect(adoptions.first?.outcome == .notAdopted)
    }

    private func sendWeekly(_ store: VitalsStore, week: Int, deliverAt: Date, text: String) async throws {
        let record = NotificationRecord(
            id: WeeklyDigestPolicy.id(weekIndex: week), kind: .weekly, cycleID: nil, dayIndex: nil, deliverAt: deliverAt, channel: .push,
            facts: NotificationFacts(
                layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil, action: text,
                actionID: "W"
            )
        )
        try await store.appendEvent(
            cycleID: "", kind: AppCoreConstants.Notification.sentEventKind, detail: try CanonicalJSON.encode(record), at: deliverAt
        )
    }
}

/// 记下周候选被问到的（送达时刻，周序号）。
private actor AskedWeeks {
    struct Call: Equatable {
        let deliverAt: Date
        let week: Int
    }

    private(set) var calls: [Call] = []

    func record(_ deliverAt: Date, _ week: Int) {
        calls.append(Call(deliverAt: deliverAt, week: week))
    }
}
