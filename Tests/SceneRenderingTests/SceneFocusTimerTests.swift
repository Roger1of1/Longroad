import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// 专注计时区间的选取：读段倒计时、走动段位移与时间线展开逐点一致（组件条目与 app 连续位移画的是同一个 u(t)）。
@Suite("专注计时区间")
struct SceneFocusTimerTests {

    /// 读 0–40、走 40–45（Δu 0.06）、读 45–85；运动会话另测。
    private static let intervals = [
        PostureInterval(start: minutes(0), end: minutes(40), posture: .reading, positionDelta: 0),
        PostureInterval(start: minutes(40), end: minutes(45), posture: .walking, positionDelta: 0.06),
        PostureInterval(start: minutes(45), end: minutes(85), posture: .reading, positionDelta: 0),
    ]

    private static func snapshot(
        generatedAt: Date = minutes(-1),
        postures: [PostureInterval] = intervals,
        sketch: SketchFlags = []
    ) -> SceneSnapshot {
        SceneSnapshot(
            base: SceneSamples.parameters(position: 0.4, projectedPosition: nil, posture: .standing, sketch: sketch),
            generatedAt: generatedAt,
            weatherTimeline: [],
            postureTimeline: postures,
            eveningEntryAt: nil,
            ageLineUntil: nil,
            eveningSubtitle: nil
        )
    }

    @Test("读段：整段倒计时，没有位移")
    func readingCountsDown() throws {
        let timer = try #require(SceneFocusTimer.current(in: Self.snapshot(), at: minutes(10)))
        #expect(timer.kind == .reading)
        #expect(timer.countsDown)
        #expect(timer.interval == minutes(0)...minutes(40))
        #expect(timer.travel == nil)
    }

    @Test("走动段：正计时；位移两端与中点和时间线展开逐点一致")
    func walkingMatchesTimeline() throws {
        let snapshot = Self.snapshot()
        let timer = try #require(SceneFocusTimer.current(in: snapshot, at: minutes(41)))
        #expect(timer.kind == .walking)
        #expect(timer.countsDown == false)
        #expect(timer.interval == minutes(40)...minutes(45))
        let travel = try #require(timer.travel)
        #expect(travel.interval == minutes(40)...minutes(45))
        #expect(isApproximatelyEqual(travel.from, 0.4, tolerance: 1e-12))
        #expect(isApproximatelyEqual(travel.to, 0.46, tolerance: 1e-12))
        for at in [minutes(40), minutes(42.5), minutes(44.9), minutes(45)] {
            let expected = SceneTimelineBuilder.parameters(at: at, snapshot: snapshot).position
            #expect(isApproximatelyEqual(travel.position(at: at), expected, tolerance: 1e-12))
        }
    }

    @Test("会话中途写的快照：位移从生成时刻起算，仍与时间线逐点一致（不把已走的算两遍）")
    func midWalkSnapshot() throws {
        let snapshot = Self.snapshot(generatedAt: minutes(42))
        let timer = try #require(SceneFocusTimer.current(in: snapshot, at: minutes(43)))
        #expect(timer.interval == minutes(40)...minutes(45))
        let travel = try #require(timer.travel)
        #expect(travel.interval == minutes(42)...minutes(45))
        #expect(isApproximatelyEqual(travel.from, 0.4, tolerance: 1e-12))
        for at in [minutes(42), minutes(43.5), minutes(45)] {
            let expected = SceneTimelineBuilder.parameters(at: at, snapshot: snapshot).position
            #expect(isApproximatelyEqual(travel.position(at: at), expected, tolerance: 1e-12))
        }
    }

    @Test("小人线稿时走动段原地不动（时间线不按预期步数前移）")
    func sketchFigureDoesNotTravel() throws {
        let travel = try #require(SceneFocusTimer.current(in: Self.snapshot(sketch: [.figureSketch]), at: minutes(41))?.travel)
        #expect(travel.from == travel.to)
    }

    @Test("运动段、会话前后、区间右端点都不给计时")
    func noTimerOutsideReadingAndWalking() {
        #expect(SceneFocusTimer.current(in: Self.snapshot(), at: minutes(-5)) == nil)
        #expect(SceneFocusTimer.current(in: Self.snapshot(), at: minutes(85)) == nil)
        let exercise = [PostureInterval(start: minutes(0), end: minutes(240), posture: .running, positionDelta: 0)]
        #expect(SceneFocusTimer.current(in: Self.snapshot(postures: exercise), at: minutes(30)) == nil)
    }

    @Test("位移比例钳到 [0, 1]；零长区间视为已到")
    func travelFractionClamps() {
        let travel = SceneFocusTimer.Travel(interval: minutes(0)...minutes(10), from: 0.2, to: 0.3)
        #expect(travel.fraction(at: minutes(-1)) == 0)
        #expect(travel.fraction(at: minutes(20)) == 1)
        #expect(isApproximatelyEqual(travel.position(at: minutes(5)), 0.25, tolerance: 1e-12))
        let instant = SceneFocusTimer.Travel(interval: minutes(3)...minutes(3), from: 0.2, to: 0.3)
        #expect(instant.position(at: minutes(0)) == 0.3)
    }
}
