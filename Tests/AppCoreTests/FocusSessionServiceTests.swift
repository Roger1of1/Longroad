import FocusSession
import Foundation
import HealthKitSource
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 会话服务：真实内存库 + 真场景服务 + 假 presenter / 假通知 / 假 HealthKit。
@Suite("专注会话服务（规格 10.5）", .serialized)
struct FocusSessionServiceTests {

    struct Harness {
        let scene: SceneServiceTests.Harness
        let presenter: FakeLiveActivityPresenter
        let notifications: FakeNotificationScheduler
        let service: FocusSessionService
        let sessionID = UUID()

        init(now: Date = Fixture.at(day: 0, hour: 10)) async throws {
            scene = try await SceneServiceTests.Harness(now: now)
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
            presenter = FakeLiveActivityPresenter()
            notifications = FakeNotificationScheduler()
            let id = sessionID
            service = FocusSessionService(
                store: scene.store, scene: scene.service, health: scene.health,
                activity: presenter, notifications: notifications,
                now: scene.clock.closure, idGenerator: { id }
            )
        }

        func events(kind: String) async throws -> [FocusLogEntry] {
            try await scene.store.events(kind: kind).map { try JSONDecoder().decode(FocusLogEntry.self, from: $0.detail) }
        }
    }

    @Test("会话开始：写记录、Live Activity start、≤8 条时间敏感通知、reload(.sessionStart)、focusSession 事件、快照带姿态时刻表")
    func startWritesRecordActivityNotificationsAndReloads() async throws {
        let harness = try await Harness()

        let state = try await harness.service.start(kind: .reading)

        #expect(state.id == harness.sessionID)
        #expect(state.kind == .reading)
        #expect(state.statusTier == .steady)
        #expect(state.rhythm == Rhythm.standard(for: .steady))
        // 记录
        let active = try #require(try await harness.scene.store.activeFocusSession())
        #expect(active.sessionID == harness.sessionID.uuidString)
        #expect(active.readingMinutes == 40 && active.walkingMinutes == 5)
        #expect(FocusSessionRecordMapper.state(active) == state, "记录列是状态的完整投影")
        // Live Activity
        let calls = await harness.presenter.calls
        #expect(calls.count == 1)
        if case .start(let id, let content) = calls[0] {
            #expect(id == harness.sessionID)
            #expect(content.posture == "reading")
            #expect(content.current?.kind == .reading)
            #expect(content.next?.kind == .walking)
            #expect(content.isEnded == false)
        } else {
            Issue.record("第一步应是 start")
        }
        // 通知：Steady 40/5 在 3 h 内有 4 个走动段 → 4 条，全部时间敏感、id 带会话号。
        let scheduled = await harness.notifications.scheduled
        #expect(scheduled.count == FocusSessionMachine.transitionTimes(state).count)
        #expect(scheduled.count <= 8)
        #expect(scheduled.allSatisfy { $0.isTimeSensitive })
        #expect(scheduled.map(\.at) == FocusSessionMachine.transitionTimes(state))
        #expect(scheduled.allSatisfy { $0.id.hasPrefix("focus.walk." + harness.sessionID.uuidString) })
        #expect(scheduled.first?.title == "起身走走")
        #expect(scheduled.first?.body == "走 5 分钟")
        // reload 与事件
        #expect(await harness.scene.reloader.reloadCount == 1)
        #expect(await harness.scene.budget.countsToday()[.sessionStart] == 1)
        let started = try await harness.events(kind: "focusSession")
        #expect(started.map(\.payload) == [.started(.reading)])
        // 场景快照：姿态覆盖坐着读书、姿态时刻表就位。
        let (row, snapshot) = try await harness.scene.latestSnapshot()
        #expect(row.reason == "session")
        #expect(snapshot.base.posture == .reading)
        #expect(snapshot.postureTimeline.count == state.plannedSegments.count)

        // 进行中再开一场 → 拒绝。
        await #expect(throws: AppCoreError.sessionAlreadyActive) {
            _ = try await harness.service.start(kind: .reading)
        }
    }

    @Test("Recover 档读 25 走 10，8 个走动段封顶 8 条通知；kind nil 时按识别选（静坐 → 读书）")
    func rhythmFollowsTierAndNotificationCap() async throws {
        let harness = try await Harness()
        try await harness.scene.store.upsertSettlement(try Fixture.settlement(statusTier: .recover))

        let state = try await harness.service.start(kind: nil)

        #expect(state.kind == .reading)
        #expect(state.rhythm == Rhythm(readingMinutes: 25, walkingMinutes: 10))
        // 25 + 10 = 35 min 一对，3 h 内 5 对 + 截断 → 走动段 5 个；封顶逻辑用 8 钉常量。
        let scheduled = await harness.notifications.scheduled
        #expect(scheduled.count == min(8, state.plannedSegments.filter { $0.kind == .walking }.count))
        #expect(FocusConstants.notificationCap == 8)
    }

    @Test("会话结束：先更新无句的收尾内容，成本句到达后才 end（15 分钟保留）、取消通知、reload(.sessionEnd)、focusSession 事件、记录列填成本")
    func endComputesCostThenEndsActivity() async throws {
        let harness = try await Harness()
        _ = try await harness.service.start(kind: .reading)
        // Steady 读 40 / 走 5：读段 10:00–10:40 心率 70（HR_base 58 → +12 略高），走动段 10:40–10:45 心率 90 / 400 步，
        // 10:45 的桶心率 61（≤ 63，回落 0 分钟 → 落得快），10:50 结束 → 坐了 40 + 5 = 45 分钟。
        var hr: [Date: Double] = [:]
        var steps: [Date: Double] = [:]
        for index in 0..<36 {
            let start = Fixture.at(day: 0, hour: 7).addingTimeInterval(Double(index) * 300)
            hr[start] = 60
            steps[start] = 0
        }
        for index in 0..<10 {
            let start = Fixture.at(day: 0, hour: 10).addingTimeInterval(Double(index) * 300)
            hr[start] = index == 8 ? 90 : (index == 9 ? 61 : 70)
            steps[start] = index == 8 ? 400 : 0
        }
        await harness.scene.querying.setBucketStatistics(hr, for: .heartRate)
        await harness.scene.querying.setBucketStatistics(steps, for: .stepCount)
        harness.scene.clock.set(Fixture.at(day: 0, hour: 10).addingTimeInterval(50 * 60))

        let result = try #require(try await harness.service.end(reason: .user))

        #expect(result.state.endReason == .user)
        #expect(result.state.end == Fixture.at(day: 0, hour: 10).addingTimeInterval(50 * 60))
        #expect(result.cost.seatedMinutes == 45)
        // 10 个有心率的桶：8 × 70 + 90 + 61 = 711，均值 71.1 − 58 = 13.1（略高）。
        let expectedElevation = (70.0 * 8 + 90.0 + 61.0) / 10.0 - 58.0
        let elevation = try #require(result.cost.elevationBPM)
        #expect(isApproximatelyEqual(elevation, expectedElevation, tolerance: 1e-9))
        #expect(result.cost.recoveryMinutes == 0)
        #expect(result.cost.hrCoverage == 1)
        let sentence = FocusCostCalculator.sentence(result.cost)
        #expect(sentence == "坐了 45 分钟，心率略高，起身后落得快")

        // Live Activity 顺序：start → update(已结束、无句) → end(带句、保留 15 min)。end 只有一次、且在带句之后。
        let calls = await harness.presenter.calls
        #expect(calls.count == 3)
        if case .update(_, let content) = calls[1] {
            #expect(content.isEnded)
            #expect(content.costSentence == nil, "成本句要等心率桶")
            #expect(content.awaitingRating)
        } else {
            Issue.record("第二步应是 update 收尾内容")
        }
        let ends = await harness.presenter.endCalls
        #expect(ends.count == 1)
        #expect(ends.first?.content.costSentence == sentence)
        #expect(ends.first?.content.isEnded == true)
        #expect(ends.first.map { isApproximatelyEqual($0.retention, 15 * 60, tolerance: 1e-6) } == true)
        // 通知取消、reload、事件、记录列
        let cancelled = await harness.notifications.cancelled
        #expect(Set(cancelled) == Set(await harness.notifications.scheduled.map(\.id)))
        #expect(await harness.scene.budget.countsToday() == [.sessionStart: 1, .sessionEnd: 1])
        let events = try await harness.events(kind: "focusSession")
        #expect(events.map(\.payload) == [.started(.reading), .ended(.user)])
        #expect(try await harness.scene.store.activeFocusSession() == nil)
        let rows = try await harness.scene.store.focusSessions(from: Fixture.at(day: 0, hour: 0), to: Fixture.at(day: 1, hour: 0))
        #expect(rows.count == 1)
        #expect(rows.first?.endReason == "user")
        #expect(rows.first.flatMap(\.costPayload).flatMap { try? FocusSessionCodec.decodeCost($0) } == result.cost)
        #expect(rows.first?.hrCoverage == result.cost.hrCoverage)
        // 场景：姿态覆盖解除、姿态时刻表清空。
        let (_, snapshot) = try await harness.scene.latestSnapshot()
        #expect(snapshot.postureTimeline.isEmpty)
        // 再次 end 无会话 → nil。
        #expect(try await harness.service.end(reason: .user) == nil)
    }

    @Test("拉桶失败也回喂空桶：覆盖 0、只说坐了多久，Live Activity 照常 end")
    func costFallsBackToEmptyBucketsOnHealthFailure() async throws {
        let harness = try await Harness()
        _ = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 30 * 60)
        await harness.scene.querying.setBucketError(FakeFailure(message: "未授权"))

        let result = try #require(try await harness.service.end(reason: .user))

        #expect(result.cost.hrCoverage == 0)
        #expect(result.cost.elevationBPM == nil)
        #expect(result.cost.seatedMinutes == 30)
        let ends = await harness.presenter.endCalls
        #expect(ends.count == 1)
        #expect(ends.first?.content.costSentence == "坐了 30 分钟")
    }

    @Test("自评写事件与记录列：selfRating 事件是真相，列是副本；首击为准；Live Activity 不再更新")
    func ratingWritesEventAndColumn() async throws {
        let harness = try await Harness()
        _ = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 20 * 60)
        _ = try await harness.service.end(reason: .user)
        let callsBefore = await harness.presenter.calls.count

        try await harness.service.rate(try #require(SelfRating(rawValue: 4)))
        try await harness.service.rate(try #require(SelfRating(rawValue: 2)))

        let rated = try await harness.events(kind: "selfRating")
        #expect(rated.map(\.payload) == [.rated(try #require(SelfRating(rawValue: 4)))])
        #expect(rated.first?.sessionID == harness.sessionID)
        let rows = try await harness.scene.store.focusSessions(from: Fixture.at(day: 0, hour: 0), to: Fixture.at(day: 1, hour: 0))
        #expect(rows.first?.selfRating == 4)
        #expect(await harness.presenter.calls.count == callsBefore, "已 end 的 Live Activity 不再 update")
        let current = try #require(try await harness.service.currentSession())
        #expect(current.selfRating?.rawValue == 4)
    }

    @Test("没有可评的会话时自评抛 noSession；进行中的会话也不能评")
    func ratingRequiresEndedSession() async throws {
        let harness = try await Harness()
        await #expect(throws: AppCoreError.noSession) {
            try await harness.service.rate(try #require(SelfRating(rawValue: 3)))
        }
        _ = try await harness.service.start(kind: .reading)
        await #expect(throws: AppCoreError.noSession) {
            try await harness.service.rate(try #require(SelfRating(rawValue: 3)))
        }
    }

    @Test("3 小时兜底 timeout 收尾：未到点的检查只刷新 Live Activity（按 == 去重），到点以 timeout 结束")
    func readingSessionTimesOutAfterThreeHours() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)

        harness.scene.clock.advance(by: 10 * 60)
        try await harness.service.checkTimeout()
        #expect(await harness.presenter.calls.count == 1, "同一读段内容相同，不重复 update")
        harness.scene.clock.set(state.plannedSegments[1].start.addingTimeInterval(60))   // 进入第一个走动段
        try await harness.service.checkTimeout()
        #expect(await harness.presenter.calls.count == 2)

        harness.scene.clock.set(state.timeoutDate.addingTimeInterval(5 * 60))
        try await harness.service.checkTimeout()

        let current = try #require(try await harness.service.currentSession())
        #expect(current.endReason == .timeout)
        #expect(current.end == state.timeoutDate)
        #expect(current.cost != nil)
        let events = try await harness.events(kind: "focusSession")
        #expect(events.last?.payload == .ended(.timeout))
        #expect(await harness.presenter.endCalls.count == 1)
        #expect(try await harness.scene.store.activeFocusSession() == nil)
    }

    @Test("运动会话由识别收尾判定自动结束：识别状态的 lastExerciseEnd 晚于会话开始 → auto 结束于那一刻")
    func exerciseSessionEndsWhenRecognizerSaysSo() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .exercise)
        #expect(state.plannedSegments == [Segment(kind: .exercising, start: state.start, end: state.timeoutDate)])
        #expect(await harness.notifications.scheduled.isEmpty, "运动会话没有走动通知")

        // 会话开始前的旧结束不算。
        ActivityRecognitionStore(defaults: harness.scene.defaults).save(ActivityRecognitionSnapshot(
            state: ActivityRecognizerState(current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0,
                                           stateSince: nil, lastExerciseEnd: state.start.addingTimeInterval(-600), lastHeartRateAt: nil)
        ))
        harness.scene.clock.advance(by: 20 * 60)
        try await harness.service.checkTimeout()
        #expect(try await harness.service.currentSession()?.isEnded == false)

        // 识别在 10:30 判定运动结束。
        let recognizedEnd = state.start.addingTimeInterval(30 * 60)
        ActivityRecognitionStore(defaults: harness.scene.defaults).save(ActivityRecognitionSnapshot(
            state: ActivityRecognizerState(current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0,
                                           stateSince: recognizedEnd, lastExerciseEnd: recognizedEnd, lastHeartRateAt: recognizedEnd)
        ))
        harness.scene.clock.advance(by: 15 * 60)
        try await harness.service.checkTimeout()

        let ended = try #require(try await harness.service.currentSession())
        #expect(ended.endReason == .auto)
        #expect(ended.end == recognizedEnd)
        #expect(await harness.presenter.endCalls.count == 1)
    }

    @Test("workoutType 交付经 exerciseEnded 收尾运动会话；读书会话忽略")
    func workoutDeliveryEndsExerciseSessionOnly() async throws {
        let reading = try await Harness()
        _ = try await reading.service.start(kind: .reading)
        await reading.service.exerciseEnded(at: Fixture.at(day: 0, hour: 10.5))
        #expect(try await reading.service.currentSession()?.isEnded == false)

        let exercise = try await Harness()
        _ = try await exercise.service.start(kind: .exercise)
        exercise.scene.clock.advance(by: 3_600)
        await exercise.service.exerciseEnded(at: Fixture.at(day: 0, hour: 10.5))
        let ended = try #require(try await exercise.service.currentSession())
        #expect(ended.endReason == .auto)
        #expect(ended.end == Fixture.at(day: 0, hour: 10.5))
    }

    @Test("Live Activity 请求失败不中断会话：记录、通知、reload 照常")
    func activityStartFailureDoesNotAbortSession() async throws {
        let harness = try await Harness()
        await harness.presenter.setStartError(FakeFailure(message: "用户关闭了 Live Activity"))

        let state = try await harness.service.start(kind: .reading)

        #expect(try await harness.scene.store.activeFocusSession()?.sessionID == state.id.uuidString)
        #expect(await harness.notifications.scheduled.count > 0)
        #expect(await harness.scene.reloader.reloadCount == 1)
    }

    @Test("重启后从库里载入进行中的会话，结束路径照常")
    func reloadsActiveSessionFromStore() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)

        let presenter = FakeLiveActivityPresenter()
        let fresh = FocusSessionService(
            store: harness.scene.store, scene: harness.scene.service, health: harness.scene.health,
            activity: presenter, notifications: harness.notifications,
            now: harness.scene.clock.closure, idGenerator: { UUID() }
        )
        harness.scene.clock.advance(by: 15 * 60)
        let loaded = try #require(try await fresh.currentSession())
        #expect(loaded == state)
        let result = try #require(try await fresh.end(reason: .user))
        #expect(result.state.id == state.id)
        #expect(await presenter.endCalls.count == 1)
    }
}
