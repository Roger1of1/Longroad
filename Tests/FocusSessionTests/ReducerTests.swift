import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("归约器：(state, event) → (state, effects)")
struct ReducerTests {
    let startEvent = FocusEvent.start(kind: .reading, at: FocusFixture.start, statusTier: .go, rhythms: [Rhythm.standard(for: .go)], id: FocusFixture.id, experimentTag: nil)

    func content(_ state: FocusSessionState, at minutes: Double, weather: [UpcomingWeather] = []) -> LiveActivityContent {
        LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(minutes), cost: state.cost, upcomingWeather: weather, language: .zhHans)
    }

    @Test("开始：空闲 → 新会话 + 记事件 + 走动通知 + Live Activity + reload")
    func startFromIdle() {
        let transition = FocusSessionMachine.reduce(nil, event: startEvent, language: .zhHans)
        let expected = FocusFixture.reading(tier: .go)
        #expect(transition.state == expected)
        #expect(transition.effects == [
            .recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.start, payload: .started(.reading))),
            .scheduleWalkNotifications(at: [FocusFixture.at(50), FocusFixture.at(105), FocusFixture.at(160)]),
            .presentLiveActivity(content(expected, at: 0)),
            .reloadWidget(.sessionStart),
        ])
        #expect(transition.effects.compactMap { if case .recordEvent(let entry) = $0 { entry.kind } else { nil } } == ["focusSession"])
    }

    @Test("开始运动会话：没有走动通知")
    func startExerciseHasNoNotifications() {
        let event = FocusEvent.start(kind: .exercise, at: FocusFixture.start, statusTier: .steady, rhythms: [Rhythm.standard(for: .steady)], id: FocusFixture.id, experimentTag: nil)
        let transition = FocusSessionMachine.reduce(nil, event: event, language: .zhHans)
        #expect(transition.state?.kind == .exercise)
        #expect(!transition.effects.contains { if case .scheduleWalkNotifications = $0 { true } else { false } })
        #expect(transition.effects.count == 3)
    }

    @Test("开始：进行中忽略；结束后可再开始")
    func startWhileActiveIgnored() {
        let active = FocusFixture.reading(tier: .go)
        let ignored = FocusSessionMachine.reduce(active, event: .start(kind: .exercise, at: FocusFixture.at(20), statusTier: nil, rhythms: [Rhythm.standard(for: nil)], id: UUID(), experimentTag: nil), language: .zhHans)
        #expect(ignored.state == active)
        #expect(ignored.effects.isEmpty)

        var ended = active
        FocusSessionMachine.end(&ended, at: FocusFixture.at(30), reason: .user)
        let newID = UUID()
        let restarted = FocusSessionMachine.reduce(ended, event: .start(kind: .reading, at: FocusFixture.at(40), statusTier: .care, rhythms: [Rhythm.standard(for: .care)], id: newID, experimentTag: nil), language: .zhHans)
        #expect(restarted.state?.id == newID)
        #expect(restarted.state?.start == FocusFixture.at(40))
        #expect(restarted.state?.isEnded == false)
        // 兜底到点但还没 end 的会话不能被 .start 直接覆盖（会留下 end == nil 的孤儿、丢掉 ended 事件与成本）：忽略；
        // 先 tick 按兜底收尾，再开始。
        let restartAt = FocusSessionMachine.reduce(active, event: .start(kind: .reading, at: FocusFixture.at(180), statusTier: .go, rhythms: [Rhythm.standard(for: .go)], id: newID, experimentTag: nil), language: .zhHans)
        #expect(restartAt.state == active)
        #expect(restartAt.effects.isEmpty)
        let closed = FocusSessionMachine.reduce(active, event: .tick(at: FocusFixture.at(180)), language: .zhHans)
        #expect(closed.state?.end == FocusFixture.at(180))
        #expect(closed.state?.endReason == .timeout)
        #expect(closed.effects.contains(.recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.at(180), payload: .ended(.timeout)))))
        let timedOut = FocusSessionMachine.reduce(closed.state, event: .start(kind: .reading, at: FocusFixture.at(180), statusTier: .go, rhythms: [Rhythm.standard(for: .go)], id: newID, experimentTag: nil), language: .zhHans)
        #expect(timedOut.state?.id == newID)
    }

    @Test("tick：未到兜底只刷新 Live Activity；到兜底走三小时兜底收尾")
    func tickRefreshesOrTimesOut() {
        let active = FocusFixture.reading(tier: .go)
        let refresh = FocusSessionMachine.reduce(active, event: .tick(at: FocusFixture.at(52)), language: .zhHans)
        #expect(refresh.state == active)
        #expect(refresh.effects == [.presentLiveActivity(content(active, at: 52))])

        let timeout = FocusSessionMachine.reduce(active, event: .tick(at: FocusFixture.at(181)), language: .zhHans)
        var expected = active
        FocusSessionMachine.end(&expected, at: FocusFixture.at(180), reason: .timeout)
        #expect(timeout.state == expected)
        #expect(timeout.state?.end == FocusFixture.at(180))
        #expect(timeout.state?.endReason == .timeout)
        #expect(timeout.effects == [
            .cancelWalkNotifications,
            .recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.at(180), payload: .ended(.timeout))),
            .computeCost(until: FocusFixture.at(180)),
            .presentLiveActivity(content(expected, at: 180)),
            .dismissLiveActivity(after: FocusFixture.at(195)),
            .reloadWidget(.sessionEnd),
        ])
        // 空闲或已结束的 tick 无副作用（不重复撤下）。
        #expect(FocusSessionMachine.reduce(nil, event: .tick(at: FocusFixture.at(1)), language: .zhHans) == FocusTransition(state: nil, effects: []))
        #expect(FocusSessionMachine.reduce(expected, event: .tick(at: FocusFixture.at(300)), language: .zhHans) == FocusTransition(state: expected, effects: []))
    }

    @Test("手动结束：以 user 收尾，收尾 effects 顺序固定")
    func userEnd() {
        let active = FocusFixture.reading(tier: .go)
        let transition = FocusSessionMachine.reduce(active, event: .userEnd(at: FocusFixture.at(95)), language: .zhHans)
        var expected = active
        FocusSessionMachine.end(&expected, at: FocusFixture.at(95), reason: .user)
        #expect(transition.state == expected)
        #expect(transition.effects == [
            .cancelWalkNotifications,
            .recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.at(95), payload: .ended(.user))),
            .computeCost(until: FocusFixture.at(95)),
            .presentLiveActivity(content(expected, at: 95)),
            .dismissLiveActivity(after: FocusFixture.at(110)),
            .reloadWidget(.sessionEnd),
        ])
        // 收尾内容等评。
        if case .presentLiveActivity(let content) = transition.effects[3] {
            #expect(content.isEnded && content.awaitingRating && content.costSentence == nil)
        } else {
            Issue.record("第 4 个 effect 应是 Live Activity 收尾内容")
        }
        // 再来一次无副作用。
        let again = FocusSessionMachine.reduce(expected, event: .userEnd(at: FocusFixture.at(96)), language: .zhHans)
        #expect(again == FocusTransition(state: expected, effects: []))
    }

    @Test("运动自动收尾：只对运动会话生效，读书会话忽略；运动会话没有取消通知")
    func exerciseEnded() {
        let reading = FocusFixture.reading(tier: .go)
        let ignored = FocusSessionMachine.reduce(reading, event: .exerciseEnded(at: FocusFixture.at(20)), language: .zhHans)
        #expect(ignored == FocusTransition(state: reading, effects: []))

        let exercise = FocusFixture.exercise()
        let transition = FocusSessionMachine.reduce(exercise, event: .exerciseEnded(at: FocusFixture.at(45)), language: .zhHans)
        #expect(transition.state?.endReason == .auto)
        #expect(transition.state?.end == FocusFixture.at(45))
        #expect(transition.effects.first == .recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.at(45), payload: .ended(.auto))))
        #expect(!transition.effects.contains(.cancelWalkNotifications))
        #expect(transition.effects.contains(.computeCost(until: FocusFixture.at(45))))
        #expect(transition.effects.last == .reloadWidget(.sessionEnd))
    }

    @Test("成本回喂：结束后填 cost、Live Activity 带成本句；结束前忽略")
    func costComputed() {
        let cost = FocusCost(elevationBPM: 10, slopePer10Min: 0, recoveryMinutes: 3, seatedMinutes: 90, hrCoverage: 1)
        let active = FocusFixture.reading(tier: .go)
        #expect(FocusSessionMachine.reduce(active, event: .costComputed(cost, at: FocusFixture.at(20)), language: .zhHans) == FocusTransition(state: active, effects: []))

        var ended = active
        FocusSessionMachine.end(&ended, at: FocusFixture.at(95), reason: .user)
        let transition = FocusSessionMachine.reduce(ended, event: .costComputed(cost, at: FocusFixture.at(95.1)), language: .zhHans)
        #expect(transition.state?.cost == cost)
        var expected = ended
        expected.cost = cost
        #expect(transition.effects == [.presentLiveActivity(content(expected, at: 95.1))])
        if case .presentLiveActivity(let content) = transition.effects[0] {
            #expect(content.costSentence == "专注了 1\u{00A0}小时\u{00A0}30\u{00A0}分")
            #expect(content.awaitingRating)
        }
    }

    @Test("自评：结束后首击为准、记 selfRating 事件；结束前与二次点击忽略")
    func rating() throws {
        let four = try #require(SelfRating(rawValue: 4))
        let two = try #require(SelfRating(rawValue: 2))
        let active = FocusFixture.reading(tier: .go)
        #expect(FocusSessionMachine.reduce(active, event: .rate(four, at: FocusFixture.at(20)), language: .zhHans) == FocusTransition(state: active, effects: []))

        var ended = active
        FocusSessionMachine.end(&ended, at: FocusFixture.at(95), reason: .user)
        let rated = FocusSessionMachine.reduce(ended, event: .rate(four, at: FocusFixture.at(97)), language: .zhHans)
        #expect(rated.state?.selfRating == four)
        var expected = ended
        expected.selfRating = four
        #expect(rated.effects == [
            .recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.at(97), payload: .rated(four))),
            .presentLiveActivity(content(expected, at: 97)),
        ])
        #expect(rated.effects.compactMap { if case .recordEvent(let entry) = $0 { entry.kind } else { nil } } == ["selfRating"])
        if case .presentLiveActivity(let content) = rated.effects[1] {
            #expect(!content.awaitingRating)
        }
        let second = FocusSessionMachine.reduce(expected, event: .rate(two, at: FocusFixture.at(98)), language: .zhHans)
        #expect(second == FocusTransition(state: expected, effects: []))
    }

    @Test("确定性：同一输入两次归约逐位相同；天气转换原样进内容")
    func deterministicAndWeather() {
        let weather = [UpcomingWeather(at: FocusFixture.at(60), weather: "rain")]
        let first = FocusSessionMachine.reduce(nil, event: startEvent, upcomingWeather: weather, language: .zhHans)
        let second = FocusSessionMachine.reduce(nil, event: startEvent, upcomingWeather: weather, language: .zhHans)
        #expect(first == second)
        let presented = first.effects.compactMap { if case .presentLiveActivity(let content) = $0 { content } else { nil } }
        #expect(presented.map(\.upcomingWeather) == [weather])
    }

    @Test("完整剧本：开始 → tick → 手动结束 → 成本 → 自评，状态往返 Codable 相等")
    func fullScenarioRoundTrip() throws {
        let four = try #require(SelfRating(rawValue: 4))
        let cost = FocusCost(elevationBPM: 8, slopePer10Min: 1, recoveryMinutes: 4, seatedMinutes: 90, hrCoverage: 0.9)
        var state: FocusSessionState? = nil
        var log: [FocusEffect] = []
        for event in [startEvent, .tick(at: FocusFixture.at(52)), .userEnd(at: FocusFixture.at(95)), .costComputed(cost, at: FocusFixture.at(95)), .rate(four, at: FocusFixture.at(100))] {
            let transition = FocusSessionMachine.reduce(state, event: event, language: .zhHans)
            state = transition.state
            log += transition.effects
        }
        let final = try #require(state)
        #expect(final.endReason == .user)
        #expect(final.cost == cost)
        #expect(final.selfRating == four)
        #expect(log.filter { if case .recordEvent = $0 { true } else { false } }.count == 3)
        let data = try JSONEncoder().encode(final)
        #expect(try JSONDecoder().decode(FocusSessionState.self, from: data) == final)
    }
}
