import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("Live Activity 内容（规格 10.5）")
struct LiveActivityContentTests {
    @Test("Live Activity 内容 staleDate 等于读段结束、走动段中切换")
    func staleDateFollowsCurrentSegment() {
        let state = FocusFixture.reading(tier: .go)
        let segments = state.plannedSegments
        let reading = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(10), cost: nil, upcomingWeather: [], language: .zhHans)
        #expect(reading.current == segments[0])
        #expect(reading.next == segments[1])
        #expect(reading.next?.kind == .walking)
        #expect(reading.staleDate == FocusFixture.at(50))
        #expect(reading.posture == "reading")
        #expect(!reading.isEnded)
        #expect(!reading.awaitingRating)
        #expect(reading.costSentence == nil)

        let walking = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(52), cost: nil, upcomingWeather: [], language: .zhHans)
        #expect(walking.current == segments[1])
        #expect(walking.next == segments[2])
        #expect(walking.next?.kind == .reading)
        #expect(walking.staleDate == FocusFixture.at(55))
        #expect(walking.posture == "walking")

        // 末段读到兜底：next 为空。
        let last = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(170), cost: nil, upcomingWeather: [], language: .zhHans)
        #expect(last.current == segments[6])
        #expect(last.next == nil)
        #expect(last.staleDate == FocusFixture.at(180))
    }

    @Test("运动会话：单段、戴头巾跑、staleDate 为兜底")
    func exerciseContent() {
        let state = FocusFixture.exercise()
        let content = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(30), cost: nil, upcomingWeather: [], language: .zhHans)
        #expect(content.current?.kind == .exercising)
        #expect(content.next == nil)
        #expect(content.staleDate == FocusFixture.at(240))
        #expect(content.posture == "running")
    }

    @Test("结束后 isEnded、awaitingRating = selfRating == nil、结束句")
    func endedContent() {
        var state = FocusFixture.reading(tier: .go)
        FocusSessionMachine.end(&state, at: FocusFixture.at(95), reason: .user)
        let cost = FocusCost(elevationBPM: 10, slopePer10Min: 0, recoveryMinutes: 3, seatedMinutes: 95, hrCoverage: 1)
        let awaiting = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(95), cost: cost, upcomingWeather: [], language: .zhHans)
        #expect(awaiting.isEnded)
        #expect(awaiting.awaitingRating)
        #expect(awaiting.current == nil)
        #expect(awaiting.next == nil)
        #expect(awaiting.staleDate == nil)
        #expect(awaiting.posture == "standing")
        #expect(awaiting.costSentence == "专注了 1\u{00A0}小时\u{00A0}35\u{00A0}分")

        state.selfRating = SelfRating(rawValue: 4)
        let rated = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(96), cost: cost, upcomingWeather: [], language: .zhHans)
        #expect(!rated.awaitingRating)
        // 成本未算：句子 nil；空句也 nil。
        #expect(LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(96), cost: nil, upcomingWeather: [], language: .zhHans).costSentence == nil)
        let empty = FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 0, hrCoverage: 0)
        #expect(LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(96), cost: empty, upcomingWeather: [], language: .zhHans).costSentence == nil)
        // A workout says its own length, from start to end.
        var workout = FocusFixture.exercise()
        FocusSessionMachine.end(&workout, at: FocusFixture.at(45), reason: .auto)
        #expect(LiveActivityContentBuilder.content(for: workout, at: FocusFixture.at(46), cost: empty, upcomingWeather: [], language: .en).costSentence
            == "You worked out for 45\u{00A0}min")
        // 兜底到点但未落库：也是收尾内容。
        let fresh = FocusFixture.reading(tier: .go)
        #expect(LiveActivityContentBuilder.content(for: fresh, at: FocusFixture.at(180), cost: nil, upcomingWeather: [], language: .zhHans).isEnded)
    }

    @Test("未来 3 h 天气转换（时刻 + 档位）原样携带；姿态字符串是 SceneEngine.Posture 的 rawValue")
    func weatherPassthroughAndPostureStrings() {
        let weather = [UpcomingWeather(at: FocusFixture.at(30), weather: "cloudy"), UpcomingWeather(at: FocusFixture.at(120), weather: "rain")]
        let content = LiveActivityContentBuilder.content(for: FocusFixture.reading(), at: FocusFixture.start, cost: nil, upcomingWeather: weather, language: .zhHans)
        #expect(content.upcomingWeather == weather)
        #expect(FocusConstants.Posture.reading == "reading")
        #expect(FocusConstants.Posture.walking == "walking")
        #expect(FocusConstants.Posture.running == "running")
        #expect(FocusConstants.Posture.standing == "standing")
    }
}
