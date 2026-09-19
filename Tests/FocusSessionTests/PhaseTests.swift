import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("相与结束（规格 10.5）")
struct PhaseTests {
    @Test("phase 在读段、走动段、结束、超时四态；边界左闭右开")
    func phaseFourStates() {
        var state = FocusFixture.reading(tier: .go)
        let segments = state.plannedSegments
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.start) == .reading(segment: segments[0], index: 0))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(49.99)) == .reading(segment: segments[0], index: 0))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(50)) == .walking(segment: segments[1], index: 1))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(54.99)) == .walking(segment: segments[1], index: 1))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(55)) == .reading(segment: segments[2], index: 2))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(179.99)) == .reading(segment: segments[6], index: 6))
        // 兜底时刻起为超时，尚未落库也如此。
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(180)) == .ended(reason: .timeout))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(600)) == .ended(reason: .timeout))
        // 起点之前按第一段。
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(-1)) == .reading(segment: segments[0], index: 0))
        // 用户结束后：end 起为结束，end 前仍按预排。
        FocusSessionMachine.end(&state, at: FocusFixture.at(70), reason: .user)
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(70)) == .ended(reason: .user))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(69)) == .reading(segment: segments[2], index: 2))
    }

    @Test("运动会话相为 exercising(since:)，4 小时后超时")
    func exercisePhase() {
        let state = FocusFixture.exercise()
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(90)) == .exercising(since: FocusFixture.start))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(239.99)) == .exercising(since: FocusFixture.start))
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(240)) == .ended(reason: .timeout))
    }

    @Test("用户结束记录 end 与 reason；再 end 无副作用")
    func userEndRecordsOnce() {
        var state = FocusFixture.reading(tier: .go)
        #expect(!state.isEnded)
        FocusSessionMachine.end(&state, at: FocusFixture.at(95), reason: .user)
        #expect(state.end == FocusFixture.at(95))
        #expect(state.endReason == .user)
        let snapshot = state
        FocusSessionMachine.end(&state, at: FocusFixture.at(100), reason: .timeout)
        #expect(state == snapshot)
    }

    @Test("结束路径一：手动结束")
    func endPathUser() {
        var state = FocusFixture.reading(tier: .steady)
        FocusSessionMachine.end(&state, at: FocusFixture.at(30), reason: .user)
        #expect(state.endReason == .user)
        #expect(FocusSessionMachine.completedSegments(state, until: FocusFixture.at(999)) == [Segment(kind: .reading, start: FocusFixture.start, end: FocusFixture.at(30))])
    }

    @Test("结束路径二：运动会话自动收尾")
    func endPathAuto() {
        var state = FocusFixture.exercise()
        FocusSessionMachine.end(&state, at: FocusFixture.at(45), reason: .auto)
        #expect(state.end == FocusFixture.at(45))
        #expect(state.endReason == .auto)
        #expect(FocusSessionMachine.phase(of: state, at: FocusFixture.at(46)) == .ended(reason: .auto))
    }

    @Test("结束路径三：三小时兜底——到点的 end 原因强制 timeout、时刻钳到兜底")
    func endPathTimeout() {
        var state = FocusFixture.reading(tier: .go)
        // app 睡着后 3 h 10 min 才补记的「手动结束」，真实结束是兜底。
        FocusSessionMachine.end(&state, at: FocusFixture.at(190), reason: .user)
        #expect(state.end == FocusFixture.at(180))
        #expect(state.endReason == .timeout)
        // 运动 4 h 同理。
        var exercise = FocusFixture.exercise()
        FocusSessionMachine.end(&exercise, at: FocusFixture.at(240), reason: .auto)
        #expect(exercise.endReason == .timeout)
        #expect(exercise.end == FocusFixture.at(240))
    }

    @Test("end 早于 start 钳到 start")
    func endBeforeStartClamps() {
        var state = FocusFixture.reading(tier: .go)
        FocusSessionMachine.end(&state, at: FocusFixture.at(-5), reason: .user)
        #expect(state.end == FocusFixture.start)
        #expect(state.endReason == .user)
    }
}
