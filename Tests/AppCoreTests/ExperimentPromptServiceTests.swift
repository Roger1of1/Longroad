import Experiment
import FocusSession
import Foundation
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 走动段开始的一键自评提示在 app 进程里的数据通路（阶段 7 计划 Task 8，裁定 R-P7-9；阶段 6 裁定 R-P6-11 的通知入口）：
/// 计划时写提示决定并落 `segmentPrompt` 事件、`promptPlan` 与走动通知一一对应、走动通知按提示决定带自评类别、分段自评记窗内应答、
/// 自评关掉不提示、通知 id 与动作 id 的解析。真实内存库 + 真会话服务 + `ExperimentUnitService`（`ExperimentUnitServiceTests.Harness`）。
@Suite("走动段提示的数据通路：提示决定、segmentPrompt 事件、promptPlan、走动通知类别、窗内应答（阶段 7 Task 8）", .serialized)
struct ExperimentPromptServiceTests {
    typealias Harness = ExperimentUnitServiceTests.Harness
    static let fixed = ExperimentUnitServiceTests.fixed

    private func promptEvents(_ harness: Harness) async throws -> [EventLogSnapshot] {
        try await harness.scene.store.events(kind: AppCoreConstants.ExperimentData.segmentPromptEventKind)
    }

    @Test("segmentPrompt 事件：plan 时落（detail = 各读段的提示决定，挂在会话所属周期），同一会话再计划不重复写")
    func promptEventIsLoggedOncePerSession() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)
        let units = try await harness.units()
        let events = try await promptEvents(harness)
        try #require(events.count == 1)
        let logged = try ExperimentCodec.decode([PromptDecision].self, from: events[0].detail)
        #expect(logged == units.compactMap(\.promptDecision))
        #expect(logged.map(\.unitID) == units.filter { $0.promptDecision != nil }.map(\.unitID))
        #expect(logged.allSatisfy { $0.prompted && $0.probability == 1 })
        #expect(events[0].cycleID == "cycle-0" && events[0].recordedAt == harness.at(0))

        // 同一会话号再计划一次（进程重放同一场开始）：单元照 upsert，事件不再写。
        _ = await harness.experiment.plan(sessionID: state.id, start: harness.at(0), kind: .reading, tier: .steady, explicitRhythm: nil)
        #expect(try await promptEvents(harness).count == 1)
        // 另一场会话另落一条。
        let other = UUID()
        _ = await harness.experiment.plan(sessionID: other, start: harness.at(200), kind: .reading, tier: .steady, explicitRhythm: nil)
        let all = try await promptEvents(harness)
        #expect(all.count == 2)
        #expect(try ExperimentCodec.decode([PromptDecision].self, from: all[1].detail).first?.unitID.hasPrefix(other.uuidString) == true)
        // 运动会话没有单元，也就没有事件。
        _ = await harness.experiment.plan(sessionID: UUID(), start: harness.at(400), kind: .exercise, tier: .steady, explicitRhythm: nil)
        #expect(try await promptEvents(harness).count == 2)
    }

    @Test("promptPlan 与走动通知一一对应：时刻 = 通知时刻、通知 id 的序号 = 读段序号、抽中的走动通知带自评类别")
    func promptPlanMatchesWalkNotifications() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)
        let plan = await harness.experiment.promptPlan(sessionID: state.id)
        let specs = await harness.notifications.scheduled
        #expect(!plan.isEmpty)
        #expect(specs.map(\.at) == FocusSessionMachine.transitionTimes(state))
        #expect(plan.map(\.walkStart) == specs.map(\.at), "每个走动通知恰有一个提示决定，时刻相同")
        for (decision, spec) in zip(plan, specs) {
            let target = try #require(SegmentRatingTarget.walkPrompt(notificationID: spec.id))
            #expect(target.sessionID == state.id)
            #expect(decision.unitID == "\(state.id.uuidString)#\(target.readingIndex)")
            #expect(spec.categoryID == (decision.prompted ? AppCoreConstants.Notification.walkCategoryID : nil))
        }
        #expect(specs.allSatisfy { $0.categoryID == AppCoreConstants.Notification.walkCategoryID }, "π = 1：每条走动通知都带一键自评")
        #expect(await harness.experiment.promptPlan(sessionID: UUID()).isEmpty)
    }

    @Test("分段自评：走动段开始后 30 分钟内记为应答（进主分析集），之后的只记自评；会话结束弹层的一击不算；结束时写完成")
    func segmentRatingRecordsPromptResponse() async throws {
        // 固定 50/10：读 0–50 走 –60 读 –110 走 –120 读 –170 走 –180。
        let harness = try await Harness(lifecycle: Self.fixed)
        _ = try await harness.service.start(kind: .reading)
        let four = try #require(SelfRating(rawValue: 4))
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 0, rating: four, at: harness.at(55))
        // 读段 1 的走动段 110 开始，31 分钟后才点。
        await harness.experiment.segmentRated(sessionID: harness.sessionID, readingIndex: 1, rating: four, at: harness.at(141))
        harness.scene.clock.set(harness.at(145))
        _ = try await harness.service.end(reason: .user)
        let units = try await harness.units()
        try #require(units.count == 3)
        #expect(units.map(\.readingCompleted) == [true, true, false], "会话在读段 2 里结束")
        #expect(units[0].promptAnswered == true && units[0].answeredPrompt)
        #expect(units[1].promptAnswered == false && !units[1].answeredPrompt && units[1].rating == 4)
        #expect(units[2].rating == nil && !units[2].wasPrompted)

        // 在走动段里结束、用结束弹层自评：归到读段 0，但不是对提示的应答（只进敏感性分析）。
        let ended = try await Harness(lifecycle: Self.fixed)
        _ = try await ended.service.start(kind: .reading)
        ended.scene.clock.set(ended.at(53))
        _ = try await ended.service.end(reason: .user)
        try await ended.service.rate(four, sessionID: ended.sessionID)
        let endedUnits = try await ended.units()
        #expect(endedUnits[0].ratingSource == .sessionEnd && endedUnits[0].promptAnswered == false)
        #expect(endedUnits[0].wasPrompted && !endedUnits[0].answeredPrompt)
    }

    @Test("自评在设置里关掉：提示决定 π 记 0、不提示；走动通知不带自评类别")
    func selfRatingOffDisablesPrompts() async throws {
        var preferences = AppPreferences()
        preferences.selfRatingEnabled = false
        let harness = try await Harness(preferences: preferences)
        let state = try await harness.service.start(kind: .reading)
        let plan = await harness.experiment.promptPlan(sessionID: state.id)
        #expect(!plan.isEmpty && plan.allSatisfy { $0.probability == 0 && !$0.prompted })
        let specs = await harness.notifications.scheduled
        #expect(!specs.isEmpty && specs.allSatisfy { $0.categoryID == nil })
    }

    @Test("NotificationPlan：只有抽中的读段的走动通知带走动类别；缺省（没有实验通路）不带")
    func notificationPlanCarriesWalkCategory() {
        let id = UUID()
        let start = Fixture.at(day: 0, hour: 10)
        let state = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady, rhythms: [Rhythm(readingMinutes: 25, walkingMinutes: 5)], id: id,
            experimentTag: nil
        )
        let specs = NotificationPlan.requests(for: state, language: .en, promptedReadings: [0, 2, 5])
        #expect(specs.count == 6)
        #expect(specs.map(\.categoryID) == [0, 1, 2, 3, 4, 5].map { [0, 2, 5].contains($0) ? AppCoreConstants.Notification.walkCategoryID : nil })
        #expect(NotificationPlan.requests(for: state, language: .en).allSatisfy { $0.categoryID == nil })
        #expect(AppCoreConstants.Notification.walkCategoryID != AppCoreConstants.Notification.feedbackCategoryID)
    }

    @Test("SegmentRatingTarget：走动通知 id → (会话, 读段)；急性、周报、坏 id → nil；动作 id 与自评往返；读段终点 ±1 s → 序号")
    func segmentRatingTargetParsing() throws {
        let id = UUID()
        let parsed = try #require(SegmentRatingTarget.walkPrompt(notificationID: "focus.walk.\(id.uuidString).3"))
        #expect(parsed.sessionID == id && parsed.readingIndex == 3)
        #expect(SegmentRatingTarget.walkPrompt(notificationID: NotificationPlan.id(sessionID: id, index: 0))?.readingIndex == 0)
        for bad in ["acute.cycle-1", "weekly.2900", "focus.walk.not-a-uuid.1", "focus.walk.\(id.uuidString).-1", "focus.walk.\(id.uuidString)"] {
            #expect(SegmentRatingTarget.walkPrompt(notificationID: bad) == nil, "\(bad)")
        }
        for value in FocusConstants.ratingRange {
            let rating = try #require(SelfRating(rawValue: value))
            let action = SegmentRatingTarget.actionID(for: rating)
            #expect(action == "notification.walk.rate.\(value)")
            #expect(SegmentRatingTarget.rating(fromActionID: action) == rating)
        }
        for other in [AppCoreConstants.Notification.usefulActionID, AppCoreConstants.Notification.irrelevantActionID, "notification.walk.rate.9", ""] {
            #expect(SegmentRatingTarget.rating(fromActionID: other) == nil)
        }

        // 实验会话每对节奏不同：读段终点 → 序号；走动段中间、差 2 s → nil。
        let start = Fixture.at(day: 0, hour: 10)
        let state = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady,
            rhythms: [Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5)], id: id,
            experimentTag: Experiment.protocolTag
        )
        let readings = state.plannedSegments.filter { $0.kind == .reading }
        for (k, reading) in readings.enumerated() {
            #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: reading.end.addingTimeInterval(0.4)) == k)
        }
        #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: readings[0].end.addingTimeInterval(2)) == nil)
        #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: start.addingTimeInterval(30 * 60)) == nil)
    }
}
