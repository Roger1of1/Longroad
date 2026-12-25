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

        /// - `distinctIDs`：每场会话一个新 UUID（默认所有会话共用 `sessionID`，便于断言）。
        /// - `protectedDataAvailable`：设备是否已解锁（默认恒为 true）。
        init(
            now: Date = Fixture.at(day: 0, hour: 10), distinctIDs: Bool = false,
            protectedDataAvailable: @escaping @Sendable () async -> Bool = { true }
        ) async throws {
            scene = try await SceneServiceTests.Harness(now: now, protectedDataAvailable: protectedDataAvailable)
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
            presenter = FakeLiveActivityPresenter()
            notifications = FakeNotificationScheduler()
            let id = sessionID
            let idGenerator: @Sendable () -> UUID
            if distinctIDs {
                idGenerator = { UUID() }
            } else {
                idGenerator = { id }
            }
            service = FocusSessionService(
                store: scene.store, scene: scene.service, health: scene.health,
                activity: presenter, notifications: notifications,
                now: scene.clock.closure, idGenerator: idGenerator,
                language: .zhHans
            )
        }

        func events(kind: String) async throws -> [FocusLogEntry] {
            try await scene.store.events(kind: kind).map { try FocusSessionCodec.decodeLogEntry($0.detail) }
        }

        /// 与 `service` 共用库、场景服务与时钟的另一个会话服务实例（模拟重启后的进程）。
        func freshService(presenter: FakeLiveActivityPresenter = FakeLiveActivityPresenter()) -> FocusSessionService {
            FocusSessionService(
                store: scene.store, scene: scene.service, health: scene.health,
                activity: presenter, notifications: notifications,
                now: scene.clock.closure, idGenerator: { UUID() },
                language: .zhHans
            )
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

    /// 阶段 4 Task 8 回归：不注入 `planner` 时会话服务与 3.1.0 逐位相同——单一节奏、无实验标签、不写实验单元，
    /// 结束与自评照旧（状态与 3.1.0 的单一节奏原语产出的逐位相同）。
    @Test("planner 为 nil 时会话行为与 3.1.0 相同（AppCore 回归）")
    func withoutPlannerMatchesLegacy() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)
        let legacy = FocusSessionMachine.start(
            kind: .reading, at: Fixture.at(day: 0, hour: 10), statusTier: .steady, rhythm: FocusConstants.Rhythms.steady, id: harness.sessionID
        )
        #expect(state == legacy)
        #expect(try CanonicalJSON.encode(state) == CanonicalJSON.encode(legacy))
        #expect(state.experimentArm == nil)
        #expect(await harness.notifications.scheduled.allSatisfy { $0.body == "走 5 分钟" })
        #expect(try await harness.scene.store.activeFocusSession()?.experimentArm == nil)

        harness.scene.clock.set(Fixture.at(day: 0, hour: 10.9))
        _ = try await harness.service.end(reason: .user)
        try await harness.service.rate(try #require(SelfRating(rawValue: 3)), sessionID: harness.sessionID)
        #expect(try await harness.service.currentSession()?.selfRating?.rawValue == 3)
        #expect(try await harness.scene.store.experimentUnits(from: .distantPast, to: .distantFuture).isEmpty)
    }

    /// "Remind me then" (D-UI-25): the walks were scheduled at the start, before the person had allowed notifications.
    @Test("remindOfWalks schedules the running session's walks that are still ahead, under their own ids; without a session, nothing")
    func remindOfWalksSchedulesTheWalksAhead() async throws {
        let harness = try await Harness()
        try await harness.service.remindOfWalks()
        #expect(await harness.notifications.scheduled.isEmpty, "no session")

        // Steady: 40 minutes and a walk of 5. At 10:50 the first walk is over.
        _ = try await harness.service.start(kind: .reading)
        let atStart: [NotificationRequestSpec] = await harness.notifications.scheduled
        harness.scene.clock.set(Fixture.at(day: 0, hour: 10 + 50.0 / 60))
        try await harness.service.remindOfWalks()
        let again: [NotificationRequestSpec] = Array(await harness.notifications.scheduled.dropFirst(atStart.count))
        #expect(atStart.count > 1 && again == Array(atStart.dropFirst()))

        _ = try await harness.service.end(reason: .user)
        try await harness.service.remindOfWalks()
        #expect(await harness.notifications.scheduled.count == atStart.count + again.count, "an ended session has none ahead")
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
        let sentence = FocusCostCalculator.sentence(result.cost, language: .zhHans)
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

    @Test("成本拉桶只问心率一列（区间 [开始, 结束)），成本与改前「日内桶取心率列」算出的逐项相同")
    func costQueriesHeartRateColumnOnly() async throws {
        let harness = try await Harness()
        let started = try await harness.service.start(kind: .reading)
        // 与上一条同一套桶：读段心率 70、走动段 90 / 400 步、回落桶 61；中间挖掉一个心率桶，覆盖率不是 1。
        var hr: [Date: Double] = [:]
        var steps: [Date: Double] = [:]
        for index in 0..<10 {
            let start = started.start.addingTimeInterval(Double(index) * 300)
            if index != 3 { hr[start] = index == 8 ? 90 : (index == 9 ? 61 : 70) }
            steps[start] = index == 8 ? 400 : 0
        }
        await harness.scene.querying.setBucketStatistics(hr, for: .heartRate)
        await harness.scene.querying.setBucketStatistics(steps, for: .stepCount)
        let until = started.start.addingTimeInterval(50 * 60)
        harness.scene.clock.set(until)

        let result = try #require(try await harness.service.end(reason: .user))

        // 成本那次查询（区间从会话开始起；场景刷新的日内桶从起床栅格起、HR_base 从 14 天前起，不混进来）。
        let costCalls = await harness.scene.querying.bucketStatisticsCalls.filter { $0.range.lowerBound == started.start }
        #expect(costCalls.map(\.quantity) == [.heartRate])
        #expect(costCalls.first?.range == started.start..<until)
        // 改前的路径：日内桶（步数 + 心率两列）取心率列，喂同一个计算器。
        let baseline = try #require(await harness.scene.service.heartRateBaseline())
        let legacyBuckets = try await harness.scene.health.intradayBuckets(from: started.start, to: until)
            .map { HeartRateBucket(start: $0.start, meanHR: $0.heartRate) }
        #expect(result.cost == FocusCostCalculator.cost(session: result.state, buckets: legacyBuckets, baseline: baseline, until: until))
        #expect(result.cost.hrCoverage == 0.9)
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

        try await harness.service.rate(try #require(SelfRating(rawValue: 4)), sessionID: harness.sessionID)
        try await harness.service.rate(try #require(SelfRating(rawValue: 2)), sessionID: harness.sessionID)

        let rated = try await harness.events(kind: "selfRating")
        #expect(rated.map(\.payload) == [.rated(try #require(SelfRating(rawValue: 4)))])
        #expect(rated.first?.sessionID == harness.sessionID)
        let rows = try await harness.scene.store.focusSessions(from: Fixture.at(day: 0, hour: 0), to: Fixture.at(day: 1, hour: 0))
        #expect(rows.first?.selfRating == 4)
        #expect(await harness.presenter.calls.count == callsBefore, "已 end 的 Live Activity 不再 update")
        let current = try #require(try await harness.service.currentSession())
        #expect(current.selfRating?.rawValue == 4)
    }

    @Test("A rating that names a session other than the current, ended one throws noSession and writes nothing; naming the current one rates it")
    func ratingForAnotherSessionIsDropped() async throws {
        let harness = try await Harness()
        _ = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 20 * 60)
        _ = try await harness.service.end(reason: .user)
        let three = try #require(SelfRating(rawValue: 3))

        await #expect(throws: AppCoreError.noSession) {
            try await harness.service.rate(three, sessionID: UUID())
        }
        #expect(try await harness.events(kind: "selfRating").isEmpty)
        #expect(try await harness.service.currentSession()?.selfRating == nil)

        try await harness.service.rate(three, sessionID: harness.sessionID)
        #expect(try await harness.events(kind: "selfRating").map(\.payload) == [.rated(three)])
    }

    @Test("没有可评的会话时自评抛 noSession；进行中的会话也不能评")
    func ratingRequiresEndedSession() async throws {
        let harness = try await Harness()
        await #expect(throws: AppCoreError.noSession) {
            try await harness.service.rate(try #require(SelfRating(rawValue: 3)), sessionID: harness.sessionID)
        }
        _ = try await harness.service.start(kind: .reading)
        await #expect(throws: AppCoreError.noSession) {
            try await harness.service.rate(try #require(SelfRating(rawValue: 3)), sessionID: harness.sessionID)
        }
    }

    @Test("3 小时兜底 timeout 收尾：未到点的检查只刷新 Live Activity（按 == 去重），到点以 timeout 结束")
    func readingSessionTimesOutAfterThreeHours() async throws {
        let harness = try await Harness()
        // 生产里结算后总有一行带当日天气时刻表的快照：Live Activity 内容从开始那一刻就带着未来 3 h 的天气转换，
        // 之后同一读段内的检查内容才相同（否则第一次检查会补上天气、多一次 update）。
        try await harness.scene.service.refreshForSession(nil)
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

    @Test("兜底已过却没收尾的会话：再点开始先按兜底收尾旧会话（end、ended 事件、成本、记录），再开新会话；库里不留孤儿")
    func startClosesTimedOutSessionFirst() async throws {
        let harness = try await Harness(distinctIDs: true)
        let old = try await harness.service.start(kind: .reading)
        // 10:00 开的读书会话 13:00 兜底；这期间没有任何时钟检查，13:30 用户再点开始。
        harness.scene.clock.set(old.timeoutDate.addingTimeInterval(30 * 60))

        let new = try await harness.service.start(kind: .reading)

        #expect(new.id != old.id)
        #expect(new.start == old.timeoutDate.addingTimeInterval(30 * 60))
        #expect(try await harness.scene.store.activeFocusSession()?.sessionID == new.id.uuidString, "唯一进行中的是新会话")
        let rows = try await harness.scene.store.focusSessions(from: Fixture.at(day: 0, hour: 0), to: Fixture.at(day: 1, hour: 0))
        let oldRow = try #require(rows.first { $0.sessionID == old.id.uuidString })
        #expect(oldRow.end == old.timeoutDate)
        #expect(oldRow.endReason == "timeout")
        #expect(oldRow.costPayload != nil, "旧会话的成本照算")
        let events = try await harness.events(kind: "focusSession")
        #expect(events.map(\.payload) == [.started(.reading), .ended(.timeout), .started(.reading)])
        #expect(events.map(\.sessionID) == [old.id, old.id, new.id])
        #expect(await harness.presenter.endCalls.count == 1, "旧会话的 Live Activity 按收尾路径 end")
    }

    @Test("运动会话：结束时刻早于会话开始的运动结束（开始前就结束的锻炼、晚到的交付）不收尾会话")
    func exerciseEndBeforeSessionStartIsIgnored() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .exercise)
        harness.scene.clock.advance(by: 120)

        await harness.service.exerciseEnded(at: state.start.addingTimeInterval(-600))
        #expect(try await harness.service.currentSession()?.isEnded == false, "10 分钟前结束的锻炼不是这场会话的结束")
        await harness.service.exerciseEnded(at: state.start)
        #expect(try await harness.service.currentSession()?.isEnded == false, "恰在开始时刻也不算（零时长）")

        await harness.service.exerciseEnded(at: state.start.addingTimeInterval(60))
        let ended = try #require(try await harness.service.currentSession())
        #expect(ended.endReason == .auto)
        #expect(ended.end == state.start.addingTimeInterval(60))
    }

    @Test("结算陈旧（WHOOP 两天没同步）或今晨待打分时开始会话：节奏不按旧的状态档，按 Steady")
    func rhythmIgnoresStaleOrPendingTier() async throws {
        let stale = try await Harness()
        try await stale.scene.store.upsertSettlement(try Fixture.settlement(statusTier: .recover))
        stale.scene.clock.set(Fixture.at(day: 2, hour: 10))   // 结算在 50.5 小时前
        let staleState = try await stale.service.start(kind: .reading)
        #expect(staleState.statusTier == nil)
        #expect(staleState.rhythm == Rhythm.standard(for: nil))

        // 次日 07:10：新周期与主睡眠已拉回、今晨 recovery 未打分，最新结算仍是昨天的 recover。
        let pending = try await Harness()
        try await pending.scene.store.upsertSettlement(try Fixture.settlement(statusTier: .recover))
        pending.scene.clock.set(Fixture.at(day: 1, hour: 7.17))
        _ = try await pending.scene.store.ingest(cycle: Fixture.cycle(startDay: 1, id: "cycle-1", isOpen: true), fetchedAt: Fixture.at(day: 1, hour: 7.1))
        _ = try await pending.scene.store.ingest(sleep: Fixture.sleep(endDay: 1), fetchedAt: Fixture.at(day: 1, hour: 7.1))
        let pendingState = try await pending.service.start(kind: .reading)
        #expect(pendingState.statusTier == nil)

        // 对照：当前的结算照常按档（Recover 读 25 走 10）。
        let current = try await Harness()
        try await current.scene.store.upsertSettlement(try Fixture.settlement(statusTier: .recover))
        #expect(try await current.service.start(kind: .reading).statusTier == .recover)
    }

    @Test("载入进行中的会话时并发进来的查询与开始都等载入完成：看得到库里的会话，也不会再开一场")
    func concurrentCallsWaitForLoad() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 60)

        for _ in 0..<5 {
            let fresh = harness.freshService()
            async let seen = fresh.currentSession()
            async let startedAgain: Bool = {
                do {
                    _ = try await fresh.start(kind: .reading)
                    return true
                } catch {
                    return false
                }
            }()
            #expect(try await seen == state)
            #expect(await startedAgain == false, "库里已有进行中的会话，不能再开一场")
        }
        let rows = try await harness.scene.store.focusSessions(from: Fixture.at(day: 0, hour: 0), to: Fixture.at(day: 1, hour: 0))
        #expect(rows.count == 1)
    }

    @Test("锁屏时到兜底的会话不收尾（成本不按空桶定稿）；解锁后收尾：结束时刻仍钳在兜底、成本按真实心率算（跨组核验第 7 条）")
    func timeoutWhileLockedDefersEndingUntilUnlock() async throws {
        let unlocked = TestFlag(true)
        let harness = try await Harness(protectedDataAvailable: { unlocked.isOn })
        let state = try await harness.service.start(kind: .reading)
        // 会话 3 小时里心率一直 70（HR_base 58）。
        var hr: [Date: Double] = [:]
        for index in 0..<36 { hr[state.start.addingTimeInterval(Double(index) * 300)] = 70 }
        await harness.scene.querying.setBucketStatistics(hr, for: .heartRate)

        // 过了兜底没收尾；锁屏时的一次触发（场景刷新静默跳过，兜底检查照常进来）。
        harness.scene.clock.set(state.timeoutDate.addingTimeInterval(30 * 60))
        unlocked.set(false)
        await harness.scene.querying.setBucketError(HealthSourceError.protectedDataUnavailable)
        try await harness.service.checkTimeout()
        #expect(try await harness.service.currentSession()?.isEnded == false, "锁屏读不到心率桶，收尾推迟到解锁")
        #expect(await harness.presenter.endCalls.isEmpty)
        #expect(try await harness.events(kind: "focusSession").map(\.payload) == [.started(.reading)])

        // 解锁（触发 3 的刷新带的兜底检查）。
        unlocked.set(true)
        await harness.scene.querying.setBucketError(nil)
        try await harness.service.checkTimeout()
        let ended = try #require(try await harness.service.currentSession())
        #expect(ended.endReason == .timeout)
        #expect(ended.end == state.timeoutDate)
        let cost = try #require(ended.cost)
        #expect(cost.hrCoverage == 1)
        #expect(cost.elevationBPM.map { isApproximatelyEqual($0, 12, tolerance: 1e-9) } == true)
        #expect(await harness.presenter.endCalls.count == 1)
    }

    @Test("锁屏时未到兜底的检查照常刷新 Live Activity 内容（只推迟收尾，不停刷新）")
    func lockedCheckStillUpdatesLiveActivity() async throws {
        let unlocked = TestFlag(true)
        let harness = try await Harness(protectedDataAvailable: { unlocked.isOn })
        try await harness.scene.service.refreshForSession(nil)
        let state = try await harness.service.start(kind: .reading)
        unlocked.set(false)
        harness.scene.clock.set(state.plannedSegments[1].start.addingTimeInterval(60))   // 进入第一个走动段
        try await harness.service.checkTimeout()
        #expect(await harness.presenter.calls.count == 2)
        #expect(try await harness.service.currentSession()?.isEnded == false)
    }

    // MARK: - 并发（跨组核验第 6 条）

    /// 竞态重复次数：交错靠调度，改前单次命中率约 5%–10%，150 次不中的概率约 1e-4；改后每一次都得对。
    private static let raceRepetitions = 150

    @Test("读书会话：用户结束与一次兜底检查并发——只收尾一次，Live Activity 真 end，库里不复活成进行中")
    func concurrentUserEndAndTimeoutCheckEndOnce() async throws {
        for _ in 0..<Self.raceRepetitions {
            let harness = try await Harness()
            _ = try await harness.service.start(kind: .reading)
            harness.scene.clock.advance(by: 20 * 60)

            async let ended = harness.service.end(reason: .user)
            async let checked: Void = harness.service.checkTimeout()
            let (result, _) = try await (ended, checked)

            #expect(result?.state.endReason == .user)
            #expect(try await harness.service.currentSession()?.isEnded == true)
            #expect(try await harness.scene.store.activeFocusSession() == nil, "结束的会话不能被旧状态写回 end == nil")
            #expect(await harness.presenter.endCalls.count == 1)
            #expect(try await harness.events(kind: "focusSession").map(\.payload) == [.started(.reading), .ended(.user)])
        }
    }

    @Test("运动会话：锻炼交付的自动收尾与一次兜底检查（识别已判运动结束）并发——只收尾一次：一条 ended 事件、一次成本、一次 end")
    func concurrentExerciseEndAndTimeoutCheckEndOnce() async throws {
        for _ in 0..<Self.raceRepetitions {
            let harness = try await Harness()
            let state = try await harness.service.start(kind: .exercise)
            let workoutEnd = state.start.addingTimeInterval(30 * 60)
            // TriggerHub 的 workoutType 路径：scene.exerciseEnded 先记下结束时刻，再调会话服务；同时一次场景刷新带着兜底检查进来。
            ActivityRecognitionStore(defaults: harness.scene.defaults).save(ActivityRecognitionSnapshot(
                state: ActivityRecognizerState(current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0,
                                               stateSince: workoutEnd, lastExerciseEnd: workoutEnd, lastHeartRateAt: workoutEnd)
            ))
            harness.scene.clock.advance(by: 40 * 60)
            let reloadsBefore = await harness.scene.budget.countsToday()[.sessionEnd] ?? 0

            async let delivered: Void = harness.service.exerciseEnded(at: workoutEnd)
            async let checked: Void = harness.service.checkTimeout()
            _ = try await (delivered, checked)

            let ended = try #require(try await harness.service.currentSession())
            #expect(ended.endReason == .auto)
            #expect(ended.end == workoutEnd)
            #expect(ended.cost != nil)
            #expect(try await harness.events(kind: "focusSession").map(\.payload) == [.started(.exercise), .ended(.auto)])
            #expect(await harness.presenter.endCalls.count == 1)
            #expect((await harness.scene.budget.countsToday()[.sessionEnd] ?? 0) - reloadsBefore == 1)
        }
    }

    @Test("收尾的成本还在拉心率桶时点下自评：自评与成本都留下，不互相用旧状态覆盖")
    func ratingWhileCostIsComputingKeepsBoth() async throws {
        let harness = try await Harness()
        let started = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 20 * 60)
        // 成本四量的心率桶查询（起点 = 会话开始）挂 300 ms：收尾停在这里时状态已是「已结束、无句」，正是可自评的时候。
        await harness.scene.querying.setBucketDelay(from: started.start, duration: .milliseconds(300))
        let rating = try #require(SelfRating(rawValue: 4))

        async let ended = harness.service.end(reason: .user)
        async let rated: Void = {
            while await !harness.scene.querying.bucketStatisticsCalls.contains(where: { $0.range.lowerBound == started.start }) {
                try await Task.sleep(for: .milliseconds(5))
            }
            try await harness.service.rate(rating, sessionID: harness.sessionID)
        }()
        _ = try await (ended, rated)

        let current = try #require(try await harness.service.currentSession())
        #expect(current.cost != nil)
        #expect(current.selfRating == rating, "自评事件已落，状态也得带着它")
        let rows = try await harness.scene.store.focusSessions(from: Fixture.at(day: 0, hour: 0), to: Fixture.at(day: 1, hour: 0))
        #expect(rows.first?.selfRating == 4)
        #expect(rows.first?.costPayload != nil)
        #expect(try await harness.events(kind: "selfRating").count == 1)
    }

    @Test("Live Activity 携带未来 3 小时内的天气转换（时刻 + 档位），取自最新场景快照；随时间推移按窗口更新")
    func liveActivityCarriesUpcomingWeather() async throws {
        let harness = try await Harness()
        try await harness.scene.service.refreshForSession(nil)   // 当日快照：07:00 晴、11:25 多云、20:00 雨
        let (_, snapshot) = try await harness.scene.latestSnapshot()
        let now = Fixture.at(day: 0, hour: 10)
        let expected = snapshot.weatherTimeline
            .filter { $0.at > now && $0.at <= now.addingTimeInterval(3 * 3_600) }
            .map { UpcomingWeather(at: $0.at, weather: $0.weather.rawValue) }
        #expect(!expected.isEmpty)
        #expect(ForecastParameters.initial.forecastWindow == 3 * 3_600)

        _ = try await harness.service.start(kind: .reading)

        let calls = await harness.presenter.calls
        if case .start(_, let content) = calls.first {
            #expect(content.upcomingWeather == expected)
        } else {
            Issue.record("第一步应是 start")
        }
        // 12:00：11:25 的多云已过，窗内没有转换 → 内容更新为空。
        harness.scene.clock.set(Fixture.at(day: 0, hour: 12))
        try await harness.service.checkTimeout()
        if case .update(_, let content) = await harness.presenter.calls.last {
            #expect(content.upcomingWeather.isEmpty)
        } else {
            Issue.record("窗内转换变了应 update")
        }
    }

    @Test("Exercise session: the Live Activity goes stale at the first weather change ahead, so the system redraws it then; with no change ahead it goes stale at the timeout")
    func exerciseActivityGoesStaleAtTheFirstWeatherChange() async throws {
        let harness = try await Harness()
        try await harness.scene.service.refreshForSession(nil)   // 当日快照：07:00 晴、11:25 多云、20:00 雨
        let state = try await harness.service.start(kind: .exercise)
        guard case .start(_, let started) = await harness.presenter.calls.first else {
            Issue.record("第一步应是 start")
            return
        }
        let change = try #require(started.upcomingWeather.map(\.at).min())
        #expect(change < state.timeoutDate)
        #expect(started.staleDate == change)

        // 12:00: 11:25 has passed and no change is ahead in the window, so the update goes stale at the timeout.
        harness.scene.clock.set(Fixture.at(day: 0, hour: 12))
        try await harness.service.checkTimeout()
        guard case .update(_, let updated) = await harness.presenter.calls.last else {
            Issue.record("窗内转换变了应 update")
            return
        }
        #expect(updated.upcomingWeather.isEmpty)
        #expect(updated.staleDate == state.timeoutDate)
    }

    @Test("redrawingAtWeatherChange: only an exercise content with a change before its staleDate moves; reading, walking, ended and change-free contents stay as built")
    func onlyExerciseContentGoesStaleEarly() {
        let at = Fixture.at(day: 0, hour: 10)
        let rain = [UpcomingWeather(at: at.addingTimeInterval(20 * 60), weather: "rain")]
        func content(_ kind: SegmentKind?, minutes: Double = 240, upcoming: [UpcomingWeather] = rain, isEnded: Bool = false) -> LiveActivityContent {
            let segment = kind.map { Segment(kind: $0, start: at, end: at.addingTimeInterval(minutes * 60)) }
            return LiveActivityContent(
                current: segment, next: nil, staleDate: segment?.end, posture: FocusConstants.Posture.running, isEnded: isEnded,
                costSentence: nil, awaitingRating: false, upcomingWeather: upcoming
            )
        }
        let exercise = content(.exercising)
        let moved = FocusSessionService.redrawingAtWeatherChange(exercise)
        #expect(moved.staleDate == rain[0].at)
        #expect(moved.current == exercise.current && moved.next == nil && moved.upcomingWeather == rain && moved.posture == exercise.posture)
        let unchanged = [
            content(.reading, minutes: 40), content(.walking, minutes: 45), content(.exercising, upcoming: []),
            content(.exercising, minutes: 10), content(nil, isEnded: true),
        ]
        for item in unchanged {
            #expect(FocusSessionService.redrawingAtWeatherChange(item) == item, "\(String(describing: item.current?.kind))")
        }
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
            now: harness.scene.clock.closure, idGenerator: { UUID() },
            language: .zhHans
        )
        harness.scene.clock.advance(by: 15 * 60)
        let loaded = try #require(try await fresh.currentSession())
        #expect(loaded == state)
        let result = try #require(try await fresh.end(reason: .user))
        #expect(result.state.id == state.id)
        #expect(await presenter.endCalls.count == 1)
    }

    // MARK: - Relaunch reconciliation (WG-1)

    @Test("WG-1: a load with no session in the store ends every leftover Live Activity at once and draws none; it runs once per load")
    func loadWithoutSessionEndsLeftoverCards() async throws {
        let harness = try await Harness()

        #expect(try await harness.service.currentSession() == nil)
        #expect(await harness.presenter.endAllCalls == [nil])
        #expect(await harness.presenter.calls.isEmpty)

        _ = try await harness.service.start(kind: .reading)
        #expect(await harness.presenter.endAllCalls == [nil], "already loaded: starting does not reconcile again")
    }

    @Test("WG-1: a relaunch during a running session keeps its card, ends every other one, and the next clock check redraws it")
    func relaunchDuringSessionKeepsItsCard() async throws {
        let harness = try await Harness()
        let state = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 5 * 60)

        let presenter = FakeLiveActivityPresenter()
        let fresh = harness.freshService(presenter: presenter)
        #expect(try await fresh.currentSession() == state)
        #expect(await presenter.endAllCalls == [state.id])
        #expect(await presenter.calls.isEmpty)

        try await fresh.checkTimeout()
        guard case .update(let id, let content) = await presenter.calls.last else {
            Issue.record("the first clock check after a load redraws the running card")
            return
        }
        #expect(id == state.id)
        #expect(content.current == state.plannedSegments.first && !content.isEnded)
    }

    @Test("WG-1: a relaunch after a session ended ends its card with the end state for what is left of the 15 minutes, at once after them")
    func relaunchAfterEndEndsTheEndedSessionsCard() async throws {
        let harness = try await Harness()
        _ = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 50 * 60)
        let result = try #require(try await harness.service.end(reason: .user))
        let end = try #require(result.state.end)

        // The process may have died between writing the end and ending the card; the store looks the same either way, and the
        // production presenter leaves a card that had been ended as it is.
        harness.scene.clock.set(end.addingTimeInterval(5 * 60))
        let presenter = FakeLiveActivityPresenter()
        let fresh = harness.freshService(presenter: presenter)
        let loaded = try #require(try await fresh.currentSession())
        #expect(loaded.id == result.state.id && loaded.end == end)
        #expect(await presenter.endAllCalls == [result.state.id])
        let ends = await presenter.endCalls
        try #require(ends.count == 1)
        #expect(await presenter.calls.first == .end(result.state.id, ends[0].content, ends[0].retention))
        #expect(ends[0].content.isEnded && ends[0].content.awaitingRating)
        #expect(ends[0].content.current == nil && ends[0].content.staleDate == nil)
        let sentence = try #require(loaded.cost.map { FocusCostCalculator.sentence($0, language: .zhHans) })
        #expect(ends[0].content.costSentence == (sentence.isEmpty ? nil : sentence))
        #expect(isApproximatelyEqual(ends[0].retention, 10 * 60, tolerance: 1e-6))

        // A rating after the relaunch changes the record, not the card (ActivityKit cannot update an ended card).
        try await fresh.rate(try #require(SelfRating(rawValue: 4)), sessionID: result.state.id)
        #expect(await presenter.calls.count == 1)

        // Past the 15 minutes: at once.
        harness.scene.clock.set(end.addingTimeInterval(20 * 60))
        let late = FakeLiveActivityPresenter()
        _ = try await harness.freshService(presenter: late).currentSession()
        #expect(await late.endCalls.map(\.retention) == [0])
    }
}
