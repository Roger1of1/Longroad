import FocusSession
import Foundation
import SceneEngine
import Testing
@testable import AppCore

@Suite("app 屏专注中与结束弹层（规格 10.5 / 10.6）")
struct SessionPresentationTests {
    private static let start = Date(timeIntervalSince1970: 1_800_000_000)

    private static func started(_ kind: FocusKind, rhythm: Rhythm = FocusConstants.Rhythms.steady) throws -> FocusSessionState {
        let transition = FocusSessionMachine.reduce(
            nil, event: .start(kind: kind, at: start, statusTier: .steady, rhythms: [rhythm], id: UUID(), experimentTag: nil),
            language: .zhHans
        )
        return try #require(transition.state)
    }

    @Test("专注中：读段倒计时、走动段正计时、运动到兜底时刻；结束后没有")
    func progressStages() throws {
        let reading = try Self.started(.reading)   // 40 读 / 5 走
        let first = try #require(SessionProgress.current(of: reading, at: Self.start.addingTimeInterval(600)))
        #expect(first.stage == .reading && first.countsDown)
        #expect(first.interval == Self.start...Self.start.addingTimeInterval(2_400))
        #expect(first.title(.zhHans) == "在读书" && first.title(.en) == "Reading")

        let walk = try #require(SessionProgress.current(of: reading, at: Self.start.addingTimeInterval(2_500)))
        #expect(walk.stage == .walking && !walk.countsDown)
        #expect(walk.interval == Self.start.addingTimeInterval(2_400)...Self.start.addingTimeInterval(2_700))

        let exercise = try Self.started(.exercise)
        let running = try #require(SessionProgress.current(of: exercise, at: Self.start.addingTimeInterval(60)))
        #expect(running.stage == .exercising && !running.countsDown)
        #expect(running.interval.upperBound == exercise.timeoutDate)

        #expect(SessionProgress.current(of: reading, at: reading.timeoutDate) == nil, "过了兜底时刻按已结束")
        let ended = try #require(FocusSessionMachine.reduce(reading, event: .userEnd(at: Self.start.addingTimeInterval(900)), language: .zhHans).state)
        #expect(SessionProgress.current(of: ended, at: Self.start.addingTimeInterval(901)) == nil)
    }

    @Test("结束弹层：成本句来自 FocusCostCalculator；自评开关与已评过决定是否请求自评")
    func endSummary() throws {
        let reading = try Self.started(.reading)
        let ended = try #require(FocusSessionMachine.reduce(reading, event: .userEnd(at: Self.start.addingTimeInterval(5_700)), language: .zhHans).state)
        let cost = FocusCost(elevationBPM: 8, slopePer10Min: 0.5, recoveryMinutes: 4, seatedMinutes: 95, hrCoverage: 0.9)
        let summary = SessionEndSummary.make(state: ended, cost: cost, selfRatingEnabled: true, language: .zhHans)
        #expect(summary.sentence == FocusCostCalculator.sentence(cost, language: .zhHans))
        #expect(summary.asksForRating)
        #expect(summary.id == ended.id)
        #expect(!SessionEndSummary.make(state: ended, cost: cost, selfRatingEnabled: false, language: .zhHans).asksForRating)
    }

    @Test("打开 app 补弹：别处结束、成本已出、未自评、在 15 分钟保留期内才弹")
    func pendingSummary() throws {
        let reading = try Self.started(.reading)
        let end = Self.start.addingTimeInterval(1_800)
        let ended = try #require(FocusSessionMachine.reduce(reading, event: .userEnd(at: end), language: .zhHans).state)
        let cost = FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 30, hrCoverage: 0)
        let costed = try #require(FocusSessionMachine.reduce(ended, event: .costComputed(cost, at: end), language: .zhHans).state)

        #expect(SessionEndSummary.pending(state: costed, at: end.addingTimeInterval(60), selfRatingEnabled: true, language: .zhHans) != nil)
        #expect(SessionEndSummary.pending(state: costed, at: end.addingTimeInterval(FocusConstants.endStateRetention), selfRatingEnabled: true, language: .zhHans) == nil)
        #expect(SessionEndSummary.pending(state: costed, at: end.addingTimeInterval(60), selfRatingEnabled: false, language: .zhHans) == nil)
        #expect(SessionEndSummary.pending(state: ended, at: end.addingTimeInterval(60), selfRatingEnabled: true, language: .zhHans) == nil, "成本还没回喂")
        #expect(SessionEndSummary.pending(state: reading, at: end, selfRatingEnabled: true, language: .zhHans) == nil, "进行中")
        let rating = try #require(SelfRating(rawValue: 4))
        let rated = try #require(FocusSessionMachine.reduce(costed, event: .rate(rating, at: end.addingTimeInterval(30)), language: .zhHans).state)
        #expect(SessionEndSummary.pending(state: rated, at: end.addingTimeInterval(60), selfRatingEnabled: true, language: .zhHans) == nil)
    }

    @Test("没有快照时画全线稿：坡面虚线、天空空白、小人线稿停在起点、体型持平；Reduce Motion 下相位 0")
    func noDataScene() {
        let params = SceneScreenFrame.noData
        #expect(params.sketch == [.dashedGround, .emptySky, .figureSketch, .lockedBody])
        #expect(params.position == 0 && params.weather == nil && params.projectedPosition == nil)
        #expect(params.body == .level && params.ageLine.isEmpty && params.subtitle.isEmpty)
        let at = Date(timeIntervalSinceReferenceDate: 1_000.25)
        #expect(SceneScreenFrame.noDataParameters(at: at, animatesLimbs: false).keyframePhase == 0)
        #expect(isApproximatelyEqual(SceneScreenFrame.noDataParameters(at: at, animatesLimbs: true).keyframePhase, 0.05, tolerance: 1e-9))
    }
}
