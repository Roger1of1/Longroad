import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("预排与通知时刻（规格 10.5）")
struct PlanningTests {
    @Test("预排读走交替直到 3 小时且最后一段截断")
    func readingPlanAlternatesUntilTimeout() {
        let state = FocusFixture.reading(tier: .go)
        let segments = state.plannedSegments
        // 50/5：3 对整 165 min，第 4 个读段 165 → 215 截到 180。
        #expect(segments.count == 7)
        #expect(segments.map(\.kind) == [.reading, .walking, .reading, .walking, .reading, .walking, .reading])
        #expect(segments.first?.start == FocusFixture.start)
        #expect(segments.last?.end == FocusFixture.at(180))
        #expect(segments.last?.minutes == 15)
        #expect(segments.last?.end == state.timeoutDate)
        // 段间无缝。
        for (previous, next) in zip(segments, segments.dropFirst()) {
            #expect(previous.end == next.start)
        }
        // 未截断的段长度按节奏。
        #expect(segments[0].minutes == 50)
        #expect(segments[1].minutes == 5)
    }

    @Test("逐档段数与走动段数", arguments: [
        (StatusTier.go, 7, 3, 15.0),        // 50/5：末段读 15 min
        (StatusTier.steady, 8, 4, 5.0),     // 40/5：4 对整 180，末段是完整走动 5 min
        (StatusTier.care, 9, 4, 20.0),      // 30/10：4 对 160，末段读 20 min
        (StatusTier.recover, 11, 5, 5.0),   // 25/10：5 对 175，末段读 5 min
    ])
    func planByTier(tier: StatusTier, count: Int, walks: Int, lastMinutes: Double) {
        let state = FocusFixture.reading(tier: tier)
        #expect(state.plannedSegments.count == count)
        #expect(state.plannedSegments.filter { $0.kind == .walking }.count == walks)
        #expect(state.plannedSegments.last?.minutes == lastMinutes)
        #expect(state.plannedSegments.last?.end == FocusFixture.at(180))
        // 陡坡与平地对调时这两条会红：陡坡走动段数 5 > 平地 3。
        if tier == .recover { #expect(walks > FocusFixture.reading(tier: .go).plannedSegments.filter { $0.kind == .walking }.count) }
    }

    @Test("运动会话 4 小时单段")
    func exerciseIsSingleSegment() {
        let state = FocusFixture.exercise()
        #expect(state.plannedSegments == [Segment(kind: .exercising, start: FocusFixture.start, end: FocusFixture.at(240))])
        #expect(state.timeoutDate == FocusFixture.at(240))
        #expect(FocusSessionMachine.transitionTimes(state).isEmpty)
    }

    @Test("走动段起点作为通知时刻且 ≤ 8 条")
    func transitionTimesAreWalkStartsCapped() {
        #expect(FocusSessionMachine.transitionTimes(FocusFixture.reading(tier: .go)) == [FocusFixture.at(50), FocusFixture.at(105), FocusFixture.at(160)])
        #expect(FocusSessionMachine.transitionTimes(FocusFixture.reading(tier: .recover)).count == 5)
        // 10/5 的自定义节奏：12 个走动段，只取前 8 个。
        let dense = FocusFixture.reading(rhythm: Rhythm(readingMinutes: 10, walkingMinutes: 5))
        #expect(dense.plannedSegments.filter { $0.kind == .walking }.count == 12)
        let times = FocusSessionMachine.transitionTimes(dense)
        #expect(times.count == FocusConstants.notificationCap)
        #expect(times.first == FocusFixture.at(10))
        #expect(times.last == FocusFixture.at(115))
    }

    @Test("逐对节奏注入点：第 k 对用 rhythms[k]，超出用最后一个（规格 9.2 留口）")
    func perPairRhythms() {
        let segments = FocusSessionMachine.plannedSegments(
            kind: .reading, start: FocusFixture.start, rhythms: [FocusConstants.Rhythms.go, FocusConstants.Rhythms.recover]
        )
        #expect(segments[0].minutes == 50)
        #expect(segments[1].minutes == 5)
        #expect(segments[2].minutes == 25)
        #expect(segments[3].minutes == 10)
        #expect(segments[4].minutes == 25)
        #expect(segments.last?.end == FocusFixture.at(180))
    }

    @Test("完成段截断到 end / until")
    func completedSegmentsTruncate() {
        var state = FocusFixture.reading(tier: .go)
        // 未结束：截到 until = 52 min，走动段截成 2 min。
        let partial = FocusSessionMachine.completedSegments(state, until: FocusFixture.at(52))
        #expect(partial.count == 2)
        #expect(partial[1] == Segment(kind: .walking, start: FocusFixture.at(50), end: FocusFixture.at(52)))
        // 结束在 95 min：until 更晚也只到 end。
        FocusSessionMachine.end(&state, at: FocusFixture.at(95), reason: .user)
        let done = FocusSessionMachine.completedSegments(state, until: FocusFixture.at(500))
        #expect(done.count == 3)
        #expect(done.last == Segment(kind: .reading, start: FocusFixture.at(55), end: FocusFixture.at(95)))
        // until 正好在段起点：零长段不出。
        #expect(FocusSessionMachine.completedSegments(state, until: FocusFixture.at(50)).count == 1)
    }
}
