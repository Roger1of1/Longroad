import FocusSession
import Foundation
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 自评 → `forecastLabel` 事件（规格 10.3「校准」的标签之一，另一种是感觉打卡；阶段 4 Task 11）。
@Suite("自评落精神预报标签（规格 10.3 校准、10.5 自评）", .serialized)
struct FocusSessionForecastLabelTests {

    static func labels(_ store: VitalsStore) async throws -> [(event: EventLogSnapshot, label: ForecastLabel)] {
        try await store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind).map {
            ($0, try CanonicalJSON.decode(ForecastLabel.self, from: $0.detail))
        }
    }

    @Test("自评时落 forecastLabel；没有预报输入时不落")
    func ratingRecordsLabel() async throws {
        let harness = try await FocusSessionServiceTests.Harness()
        _ = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 20 * 60)
        _ = try await harness.service.end(reason: .user)
        harness.scene.clock.advance(by: 60)

        try await harness.service.rate(try #require(SelfRating(rawValue: 4)), sessionID: harness.sessionID)
        try await harness.service.rate(try #require(SelfRating(rawValue: 2)), sessionID: harness.sessionID)

        let recorded = try await Self.labels(harness.scene.store)
        try #require(recorded.count == 1, "首击为准：第二次点击不再落标签")
        let label = recorded[0].label
        #expect(label.referenceTime == Fixture.at(day: 0, hour: 10).addingTimeInterval(20 * 60), "参考时刻 = 会话结束")
        #expect(label.rating == 4)
        #expect(label.outcome == .sessionRating, "LP2: a session rating, not an energy label")
        #expect(!ForecastCalibrator.trainsEnergyForecast(label))
        #expect(label.inputs == (await harness.scene.service.currentForecastInputs()), "当时场景用的预报输入")
        #expect(label.inputs.wakeTime == Fixture.at(day: 0, hour: 7))
        #expect(recorded[0].event.recordedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(21 * 60), "记录时刻 = 自评时刻")
        #expect(recorded[0].event.cycleID == "cycle-0")

        // 没有预报输入（库里没有主睡眠、日内桶没有心率）：自评照常，不落标签。
        let bare = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        try await bare.store.upsertSettlement(try Fixture.settlement())
        await bare.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: nil)
        #expect(await bare.service.currentForecastInputs() == nil, "前提：没有预报输入")
        let service = FocusSessionService(
            store: bare.store, scene: bare.service, health: bare.health,
            activity: FakeLiveActivityPresenter(), notifications: FakeNotificationScheduler(),
            now: bare.clock.closure, idGenerator: { UUID() },
            language: .zhHans
        )
        let bareSession = try await service.start(kind: .reading)
        bare.clock.advance(by: 20 * 60)
        _ = try await service.end(reason: .user)
        try await service.rate(try #require(SelfRating(rawValue: 3)), sessionID: bareSession.id)
        #expect(try await Self.labels(bare.store).isEmpty)
        #expect(try await bare.store.events(kind: "selfRating").count == 1, "自评本身照落")
    }

    @Test("运动会话与 3 小时兜底收尾的自评不落标签（参考时刻说明不了读书时的精神）")
    func exerciseAndTimeoutRatingsAreNotLabels() async throws {
        let exercise = try await FocusSessionServiceTests.Harness()
        _ = try await exercise.service.start(kind: .exercise)
        exercise.scene.clock.advance(by: 30 * 60)
        _ = try await exercise.service.end(reason: .user)
        try await exercise.service.rate(try #require(SelfRating(rawValue: 5)), sessionID: exercise.sessionID)
        #expect(try await Self.labels(exercise.scene.store).isEmpty)
        #expect(try await exercise.service.currentSession()?.selfRating?.rawValue == 5)

        let timeout = try await FocusSessionServiceTests.Harness()
        _ = try await timeout.service.start(kind: .reading)
        timeout.scene.clock.advance(by: 3 * 3_600 + 60)
        try await timeout.service.checkTimeout()
        #expect(try await timeout.service.currentSession()?.endReason == .timeout)
        try await timeout.service.rate(try #require(SelfRating(rawValue: 2)), sessionID: timeout.sessionID)
        #expect(try await Self.labels(timeout.scene.store).isEmpty)
    }
}
