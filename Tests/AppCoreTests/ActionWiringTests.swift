import ActionEngine
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 接线（阶段 4b Task 16 规则 C、D 与收口闸第 1 条的数据链）：触发中枢的顺序、非成功结算不决定、字幕合成与 20:00 条目、
/// 字幕读取器的时窗、端到端 120 天。串行（内存库）。
@Suite("动作接线：触发中枢、字幕行、端到端（阶段 4b Task 16）", .serialized)
struct ActionWiringTests {

    private static let easyDayText = ActionCopy.render(.easyDay, parameters: .none, variant: 0, language: .zhHans)

    /// 场景服务与动作服务共用一个库：第 −19…0 天（下标 0…19，每夜有 HRV），今天 SWC 带下 → D。
    private func sceneAndActions() async throws -> (scene: SceneServiceTests.Harness, actions: ActionService) {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -19...0) { day, draft in
            if day == 0 { draft.band = .below }
        }
        let reader = ActionWiring.lineReader(store: store, calendar: Fixture.calendar, language: .zhHans)
        let scene = try await SceneServiceTests.Harness(store: store, actionLines: { await reader.lines(at: $0) })
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let actions = ActionService(
            store: store, sources: FakeActionSources().sources, defaults: scene.defaults, profile: ActionFixtures.profile,
            now: scene.clock.closure, calendar: Fixture.calendar
        )
        return (scene, actions)
    }

    @Test("TriggerHub：决定先于场景刷新（结算后第一张快照就带字幕）")
    func decisionPrecedesSceneRefresh() async throws {
        let (scene, actions) = try await sceneAndActions()
        let hub = TriggerHub(
            coordinator: FakeSettlementPerformer(result: .settled(CycleID("c0"))), scene: scene.service, health: scene.health,
            now: scene.clock.closure, actions: actions
        )
        await hub.appBecameActive()

        let (row, snapshot) = try await scene.latestSnapshot()
        #expect(row.reason == "settlement")
        #expect(await scene.reloader.reloadCount == 1, "结算后只刷了这一次")
        #expect(snapshot.base.subtitle == Self.easyDayText, "第一张快照就带今天的动作")
        #expect(snapshot.eveningSubtitle == "", "D 没有晚窗：20:00 清空")
        #expect(try await ActionFixtures.decisions(scene.store).map(\.action) == [.easyDay])
    }

    @Test("非成功结算不决定：已结算、待打分、无数据、限流、需重授权都不落 actionDecision；临时 / 修正 / 正式才决定")
    func onlySuccessfulSettlementsDecide() async throws {
        let (scene, actions) = try await sceneAndActions()
        let coordinator = FakeSettlementPerformer(result: .alreadySettled(CycleID("c0")))
        let hub = TriggerHub(coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure, actions: actions)
        let unsuccessful: [SettlementResult] = [
            .alreadySettled(CycleID("c0")), .pending(nextAttempt: nil), .noData, .rateLimited(retryAfter: 60), .needsReauthorization,
        ]
        for result in unsuccessful {
            await coordinator.setResult(result)
            await hub.appBecameActive()
            await hub.protectedDataAvailable()
        }
        #expect(try await ActionFixtures.decisions(scene.store).isEmpty)

        for result in [SettlementResult.provisional(CycleID("c0")), .corrected(CycleID("c0"))] {
            await coordinator.setResult(result)
            await hub.protectedDataAvailable()
        }
        #expect(try await ActionFixtures.decisions(scene.store).count == 1, "决定了一次，之后同内容不追加")
    }

    @Test("字幕合成：需要重连 / 等待打分优先于动作；没有系统状态句时基准字幕 = 此刻的动作行、20:00 条目 = 晚间行")
    func systemSentencesTakePrecedenceOverActions() async throws {
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: false, action: "今晚 23:00 前躺下", language: .zhHans) == "今晚 23:00 前躺下")
        #expect(SubtitleComposer.subtitle(isProvisional: true, needsReauth: false, action: "今晚 23:00 前躺下", language: .zhHans) == "等待 WHOOP 打分")
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: true, action: "今晚 23:00 前躺下", language: .zhHans) == "需要重新连接 WHOOP")
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: false, action: nil, language: .zhHans) == "")

        let bed = DayAdvice.bedtime(minuteOfDay: 1_380)
        let lines = ActionLines(now: "今晚 23:00 前躺下", fromEvening: "今晚 23:00 前躺下", nowAdvice: bed, eveningAdvice: bed)
        let harness = try await SceneServiceTests.Harness(actionLines: { _ in lines })
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)
        try await harness.service.refreshAfterSettlement()
        let (_, plain) = try await harness.latestSnapshot()
        #expect(plain.base.subtitle == "今晚 23:00 前躺下")
        #expect(plain.eveningSubtitle == "今晚 23:00 前躺下")
        // SceneEngine 3.15.0 (D-UI-25): what the sentence asks for travels with it, and never beside a sentence about the system.
        #expect(plain.base.advice == bed && plain.eveningAdvice == bed)
        #expect(SceneTimelineBuilder.parameters(at: Fixture.at(day: 0, hour: 21), snapshot: plain).subtitle == "今晚 23:00 前躺下")

        try await harness.store.upsertSettlement(try Fixture.settlement(isProvisional: true))
        harness.clock.advance(by: 600)
        try await harness.service.refreshAfterSettlement()
        let (_, provisional) = try await harness.latestSnapshot()
        #expect(provisional.base.subtitle == "等待 WHOOP 打分")
        #expect(provisional.eveningSubtitle == nil, "有系统状态句：20:00 沿用基准")
        #expect(provisional.base.advice == nil && provisional.eveningAdvice == nil)

        try await harness.store.recordDegradation(
            cycleID: CycleID(""), key: EventLogEntry.whoopReauthKey, reason: "令牌失效", at: harness.clock.now
        )
        harness.clock.advance(by: 600)
        try await harness.service.refreshAfterSettlement()
        let (_, reauth) = try await harness.latestSnapshot()
        #expect(reauth.base.subtitle == "需要重新连接 WHOOP")
        #expect(reauth.eveningSubtitle == nil)
        #expect(reauth.base.advice == nil && reauth.eveningAdvice == nil)
    }

    @Test("没有注入动作行：字幕与快照与 3.2.0 相同（eveningSubtitle 恒 nil）")
    func withoutActionLinesSnapshotIsUnchanged() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 50, heartRate: 60)
        try await harness.service.refreshAfterSettlement()
        let (row, snapshot) = try await harness.latestSnapshot()
        #expect(snapshot.base.subtitle == "" && snapshot.eveningSubtitle == nil)
        #expect(!String(decoding: row.payload, as: UTF8.self).contains("eveningSubtitle"))
        #expect(!String(decoding: row.payload, as: UTF8.self).contains("\"advice\""))
        #expect(!String(decoding: row.payload, as: UTF8.self).contains("eveningAdvice"))
    }

    @Test("字幕读取器：早窗、晚窗与次日 04:00；最新结算还是昨天的时，昨晚的晚间行不挂到今天的 20:00")
    func lineReaderWindows() async throws {
        let harness = try ActionHarness(now: Fixture.at(day: 45, hour: 7.5))
        try await ActionFixtures.seed(harness.store, days: 0...45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        await harness.service.afterSettlement()
        let decision = try #require(try await ActionFixtures.decisions(harness.store).first)
        let text = try #require(decision.text(.zhHans))
        let advice = try #require(decision.advice)
        let reader = ActionLineReader(store: harness.store, calendar: Fixture.calendar, language: .zhHans)

        let tonight = ActionLines(now: text, fromEvening: text, nowAdvice: advice, eveningAdvice: advice)
        #expect(await reader.lines(at: Fixture.at(day: 45, hour: 10)) == tonight)
        #expect(await reader.lines(at: Fixture.at(day: 45, hour: 21)) == tonight)
        // 次日凌晨（第 46 天还没结算）：昨晚的晚窗到 04:00 为止；今天 20:00 的条目不再用它。
        #expect(await reader.lines(at: Fixture.at(day: 46, hour: 1)) == ActionLines(now: text, fromEvening: "", nowAdvice: advice))
        #expect(await reader.lines(at: Fixture.at(day: 46, hour: 5)) == ActionLines(now: nil, fromEvening: ""))

        // 库里没有决定：两行都是 nil（沿用基准）。
        let empty = try ActionHarness()
        try await ActionFixtures.seed(empty.store, days: 0...3)
        #expect(await ActionLineReader(store: empty.store, calendar: Fixture.calendar, language: .zhHans).lines(at: Fixture.at(day: 3, hour: 10))
            == ActionLines(now: nil, fromEvening: nil))
    }

    @Test("字幕读取器：A 在当日读书会话的走动段累计 ≥ N 后此刻行清空")
    func lineReaderClearsWalkOnceDelivered() async throws {
        let harness = try ActionHarness(now: Fixture.at(day: 46, hour: 7.5))
        try await ActionFixtures.seed(harness.store, days: 0...46) { day, draft in
            if [44, 45].contains(day) { draft.steps = 4_400 }
        }
        await harness.service.afterSettlement()
        let decision = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(decision.action == .walk && decision.parameters.walkMinutes == 25)
        let reader = ActionLineReader(store: harness.store, calendar: Fixture.calendar, language: .zhHans)
        #expect(await reader.lines(at: Fixture.at(day: 46, hour: 10)).now == decision.text(.zhHans))

        // 09:00 起的读书会话：40 / 5 交替，到 12:30 已走了 3 段 × 5 分钟 + … ≥ 25 分钟。
        let start = Fixture.at(day: 46, hour: 9)
        var segments: [Segment] = []
        var cursor = start
        for _ in 0..<6 {
            segments.append(Segment(kind: .reading, start: cursor, end: cursor.addingTimeInterval(40 * 60)))
            cursor = cursor.addingTimeInterval(40 * 60)
            segments.append(Segment(kind: .walking, start: cursor, end: cursor.addingTimeInterval(5 * 60)))
            cursor = cursor.addingTimeInterval(5 * 60)
        }
        let session = FocusSessionState(
            id: UUID(), kind: .reading, start: start, rhythm: Rhythm(readingMinutes: 40, walkingMinutes: 5), statusTier: .steady,
            plannedSegments: segments, end: nil, endReason: nil, selfRating: nil, experimentArm: nil, cost: nil
        )
        try await harness.store.upsertFocusSession(try FocusSessionRecordMapper.snapshot(session))
        #expect(await reader.lines(at: Fixture.at(day: 46, hour: 11)).now == decision.text(.zhHans), "两段 10 分钟 < 25")
        #expect(await reader.lines(at: start.addingTimeInterval(5 * 45 * 60)).now == nil, "五段 25 分钟：投放完成")
    }

    @Test(
        "TriggerHub：动作一步挂住（HealthKit 查询不返回）时场景不等它——超过时限照常按结算刷新；放开后决定照样落（晚一点）",
        .timeLimit(.minutes(1))
    )
    func hungActionStepDoesNotBlockSceneRefresh() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -19...0) { day, draft in
            if day == 0 { draft.band = .below }
        }
        let reader = ActionWiring.lineReader(store: store, calendar: Fixture.calendar, language: .zhHans)
        let scene = try await SceneServiceTests.Harness(store: store, actionLines: { await reader.lines(at: $0) })
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let fakes = FakeActionSources()
        fakes.hangDecisions()
        let actions = ActionService(
            store: store, sources: fakes.sources, defaults: scene.defaults, profile: ActionFixtures.profile,
            now: scene.clock.closure, calendar: Fixture.calendar
        )
        let hub = TriggerHub(
            coordinator: FakeSettlementPerformer(result: .settled(CycleID("c0"))), scene: scene.service, health: scene.health,
            now: scene.clock.closure, actions: actions, actionTimeout: 0.2
        )
        // 外面再套一层 10 秒：退化成「等挂住的一步」时这里判红，而不是整个测试挂住。
        let returned: Void? = await withTimeout(seconds: 10) { await hub.appBecameActive() }
        #expect(returned != nil, "触发中枢没有等挂住的动作一步")
        let written = try? await scene.latestSnapshot()
        let decisionsWhileHung = try await ActionFixtures.decisions(store)
        fakes.releaseDecisions()

        let (row, snapshot) = try #require(written)
        #expect(row.reason == "settlement", "没等挂住的动作一步，照常按结算刷新")
        #expect(snapshot.base.subtitle == "", "这张快照还没有今天的动作行")
        #expect(decisionsWhileHung.isEmpty)
        await actions.afterSettlement()
        #expect(try await ActionFixtures.decisions(store).map(\.action) == [.easyDay], "在飞的那次没被取消：决定晚一点照样落")
    }

    @Test(
        "TriggerHub: a foreground action step past its limit is not recorded as done; the next trigger that gets .alreadySettled for that cycle runs the steps again, once (31 October 2026)",
        .timeLimit(.minutes(1))
    )
    func hungActionStepIsNotRecordedAsDone() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -19...0) { day, draft in
            if day == 0 { draft.band = .below }
        }
        let scene = try await SceneServiceTests.Harness(store: store)
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let fakes = FakeActionSources()
        fakes.hangDecisions()
        let actions = ActionService(
            store: store, sources: fakes.sources, defaults: scene.defaults, profile: ActionFixtures.profile,
            now: scene.clock.closure, calendar: Fixture.calendar
        )
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("c0")))
        // The late fill is the last step but one; counting it counts the runs of the steps after a settlement.
        let followUps = CallCounter()
        let record = makeDefaults()
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
            lateOutcomes: { followUps.increment() }, actions: actions, actionTimeout: 2, followUps: record
        )
        let doneKey = AppCoreConstants.Pipeline.followUpsDoneDefaultsKey

        // The decision hangs past its limit: the pipeline goes on, but the cycle is not recorded.
        let returned: Void? = await withTimeout(seconds: 20) { await hub.appBecameActive() }
        #expect(returned != nil, "the hub did not wait for the hung action step")
        #expect(followUps.count == 1)
        #expect(record.defaults.string(forKey: doneKey) == nil, "a step past its limit: not done")

        // Say the app was suspended before the decision landed. At the next foreground the settlement is already there.
        fakes.releaseDecisions()
        await coordinator.setResult(.alreadySettled(CycleID("c0")))
        await hub.appBecameActive()
        #expect(followUps.count == 2, "the steps after the settlement run again")
        #expect(record.defaults.string(forKey: doneKey) == "c0")
        #expect(try await ActionFixtures.decisions(store).map(\.action) == [.easyDay], "the sticky decision: one, not two")
        await hub.appBecameActive()
        #expect(followUps.count == 2, "recorded: not again")
    }

    @Test("The same on the sleep observer's path: a hung action step there leaves the cycle unrecorded, and the next foreground reruns the steps once")
    func hungActionStepOnTheSleepObserverIsNotRecordedAsDone() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -19...0) { day, draft in
            if day == 0 { draft.band = .below }
        }
        let scene = try await SceneServiceTests.Harness(store: store)
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        await scene.querying.setLatestCategoryEnd(Fixture.at(day: 0, hour: 7.2))
        let fakes = FakeActionSources()
        fakes.hangDecisions()
        let actions = ActionService(
            store: store, sources: fakes.sources, defaults: scene.defaults, profile: ActionFixtures.profile,
            now: scene.clock.closure, calendar: Fixture.calendar
        )
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("c0")))
        let followUps = CallCounter()
        let record = makeDefaults()
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
            lateOutcomes: { followUps.increment() }, actions: actions, actionTimeout: 2, followUps: record
        )
        let doneKey = AppCoreConstants.Pipeline.followUpsDoneDefaultsKey

        let returned: Void? = await withTimeout(seconds: 20) { await hub.healthObserverFired(identifier: "sleepAnalysis") }
        #expect(returned != nil, "the sleep observer did not wait for the hung action step")
        #expect(await coordinator.triggers == [.healthKitSleepObserver])
        #expect(followUps.count == 1)
        #expect(record.defaults.string(forKey: doneKey) == nil, "a step past its limit on the sleep observer's path: not done")

        fakes.releaseDecisions()
        await coordinator.setResult(.alreadySettled(CycleID("c0")))
        await hub.appBecameActive()
        #expect(followUps.count == 2, "the steps after the settlement run again")
        #expect(record.defaults.string(forKey: doneKey) == "c0")
    }
}
