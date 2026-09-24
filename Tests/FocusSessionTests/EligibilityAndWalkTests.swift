import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("合格读段与走动段位移（规格 9.2、10.5）")
struct EligibilityAndWalkTests {
    @Test("合格读段：≥10 分钟且会话未被兜底截断（整场口径，裁定 R4-7-1）")
    func eligibleReadingSegment() {
        let state = FocusFixture.reading(tier: .go)
        let segments = state.plannedSegments
        // 会话尚未结束：按「将在兜底截断」判，整场都不合格（结局未定）。
        #expect(segments.allSatisfy { !FocusSessionMachine.isEligibleReadingSegment($0, session: state) })
        // 兜底收尾：末段 165 → 180 有 15 min 被截断，前面三个完整的 50 分钟读段也不合格（兜底多半是忘了结束）。
        var timedOut = state
        FocusSessionMachine.end(&timedOut, at: FocusFixture.at(180), reason: .timeout)
        #expect(segments.allSatisfy { !FocusSessionMachine.isEligibleReadingSegment($0, session: timedOut) })
        // 用户在 176 min 结束：末段实际 11 min 且早于兜底 → 合格；前面的完整读段合格，走动段恒不合格；在 172 结束：7 min → 不合格。
        var endedLate = state
        FocusSessionMachine.end(&endedLate, at: FocusFixture.at(176), reason: .user)
        #expect(FocusSessionMachine.isEligibleReadingSegment(segments[0], session: endedLate))
        #expect(!FocusSessionMachine.isEligibleReadingSegment(segments[1], session: endedLate))   // 走动段
        #expect(FocusSessionMachine.isEligibleReadingSegment(segments[6], session: endedLate))
        var endedEarly = state
        FocusSessionMachine.end(&endedEarly, at: FocusFixture.at(172), reason: .user)
        #expect(!FocusSessionMachine.isEligibleReadingSegment(segments[6], session: endedEarly))
        // 用户在第一个读段 9 min 结束：不合格；10 min 整：合格。
        var nine = state
        FocusSessionMachine.end(&nine, at: FocusFixture.at(9), reason: .user)
        #expect(!FocusSessionMachine.isEligibleReadingSegment(segments[0], session: nine))
        var ten = state
        FocusSessionMachine.end(&ten, at: FocusFixture.at(10), reason: .user)
        #expect(FocusSessionMachine.isEligibleReadingSegment(segments[0], session: ten))
    }

    @Test("Δu_walk 用 80 步/分与阶梯：5 分钟 400 步")
    func walkDeltaUsesStepsPerMinute() {
        let ladder = FocusFixture.ladder
        // 6,000 → 6,400 步：在 [6000, 8000] 节点段内线性，微生命 0 → 0.4533 × 0.2。
        let expectedMicrolives = 0.4533333333333333 * 400 / 2_000
        let range = ladder.maximum - ladder.minimum
        let delta = FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: ladder, stepsAtStart: 6_000)
        #expect(isApproximatelyEqual(delta, expectedMicrolives / range, tolerance: 1e-12))
        #expect(isApproximatelyEqual(delta, 0.044925, tolerance: 1e-5))
        // 10 分钟 = 800 步，位移翻倍（同一线性段内）。
        let ten = FocusSessionMachine.walkPositionDelta(walkingMinutes: 10, ladder: ladder, stepsAtStart: 6_000)
        #expect(isApproximatelyEqual(ten, 2 * delta, tolerance: 1e-12))
        // 已到步数封顶：位移 0。
        #expect(FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: ladder, stepsAtStart: 10_000) == 0)
        // 非有限起点按 0 步。
        let fromNaN = FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: ladder, stepsAtStart: .nan)
        let fromZero = FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: ladder, stepsAtStart: 0)
        #expect(fromNaN == fromZero)
        #expect(fromZero > 0)
    }

    @Test("阶梯退化（max == min）位移为 0 而不是除零")
    func degenerateLadderGivesZero() {
        let flat = MicrolifeLadder(sleepMicrolives: 0, sleepMinimum: 0, stepKnots: [0, 10_000], microliveKnots: [0, 0])
        #expect(FocusSessionMachine.walkPositionDelta(walkingMinutes: 5, ladder: flat, stepsAtStart: 100) == 0)
    }
}
