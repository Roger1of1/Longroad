import Foundation
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 关闭身体年龄（阶段 7 Task 7，裁定 R-P7-33）在场景事实位上的样子：年龄行隐藏、体型锁持平、不画年龄的线稿；结算里的年龄照旧。
@Suite("关闭身体年龄：场景事实位")
struct BodyAgeOptOutSceneTests {

    @Test("关闭：年龄行隐藏、lockedBody 为真、figureSketch 为假（报告的 bodyAge 由 T19 读同一个偏好）")
    func optOutFacts() throws {
        let settlement = try Fixture.settlement()
        let facts = SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .en, bodyAgeOptOut: true)
        #expect(facts.ageLine.isEmpty)
        #expect(facts.bodyAgeOptOut)
        #expect(facts.ageDisplayDelta == settlement.ageDisplayDelta, "年龄照算：事实位只是不显示")
        let parameters = SceneComposer.compose(SceneInputs(
            facts: facts, ladder: MicrolifeLadder(sleepMicrolives: 0, sleepMinimum: 0, stepKnots: [0, 10_000], microliveKnots: [0, 1]),
            stepsNow: 5_000, stepRatePerMinute120: nil,
            activity: ActivityRecognizerState(
                current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0, stateSince: nil,
                lastExerciseEnd: nil, lastHeartRateAt: nil
            ),
            exerciseRecovery: 0, weather: .clear, body: BodyShapeState(), session: nil, subtitle: "", now: Fixture.at(day: 0, hour: 10),
            habitualBedtime: nil
        ))
        #expect(parameters.sketch.contains(.lockedBody))
        #expect(!parameters.sketch.contains(.figureSketch))
        #expect(parameters.ageLine.isEmpty)
    }

    @Test("关闭再打开：历史年龄照在（结算没动，打开后年龄行原样回来）")
    func reopening() throws {
        let settlement = try Fixture.settlement()
        let closed = SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .zhHans, bodyAgeOptOut: true)
        let reopened = SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .zhHans, bodyAgeOptOut: false)
        #expect(closed.ageLine.isEmpty)
        #expect(reopened.ageLine == "身体年龄 −3 岁")
        #expect(reopened == SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .zhHans))
    }

    @Test("The figure's age (phase 2): the record's level reaches a current settlement's facts only; body age off draws a grown-up")
    func figureAgeFacts() throws {
        let settlement = try Fixture.settlement()
        let current = SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .en, figureAge: .old)
        #expect(current.figureAge == .old)
        #expect(SceneInputsBuilder.facts(settlement: settlement, freshness: .stale, language: .en, figureAge: .old).figureAge == nil)
        let pending = SceneInputsBuilder.facts(
            settlement: settlement, freshness: .pendingNewerCycle(hasSleepRecord: true), language: .en, figureAge: .child
        )
        #expect(pending.figureAge == nil)
        #expect(SceneInputsBuilder.facts(settlement: settlement, report: nil, freshness: .current, language: .en, figureAge: .child)
            .figureAge == .child)
        // No record: as before.
        #expect(SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .en).figureAge == nil)
        // The record's reason goes with its level (SceneEngine 3.15.0): into a current settlement's facts, and into no other.
        #expect(current.figureAgeCause == nil, "a level handed over without a reason")
        let caused = SceneInputsBuilder.facts(
            settlement: settlement, report: nil, freshness: .current, language: .en, figureAge: .old, figureAgeCause: .lateBedtime
        )
        #expect(caused.figureAge == .old && caused.figureAgeCause == .lateBedtime)
        let staleCause = SceneInputsBuilder.facts(
            settlement: settlement, freshness: .stale, language: .en, figureAge: .old, figureAgeCause: .lateBedtime
        )
        #expect(staleCause.figureAge == nil && staleCause.figureAgeCause == nil)
        // Who he was last (SceneEngine 3.16.0) reaches every picture that has no age of today, and none that has one.
        for freshness in [SettlementFreshness.stale, .pendingNewerCycle(hasSleepRecord: true), .current] {
            let waiting = SceneInputsBuilder.facts(
                settlement: settlement, report: nil, freshness: freshness, language: .en, lastFigureAge: .old
            )
            #expect(waiting.figureAge == nil && waiting.lastFigureAge == .old, "\(freshness)")
        }
        let known = SceneInputsBuilder.facts(
            settlement: settlement, freshness: .current, language: .en, figureAge: .child, lastFigureAge: .old
        )
        #expect(known.figureAge == .child && known.lastFigureAge == nil)
        let optedOut = SceneInputsBuilder.facts(
            settlement: settlement, freshness: .current, language: .en, bodyAgeOptOut: true, figureAge: .old, figureAgeCause: .lateBedtime
        )
        let parameters = SceneComposer.compose(SceneInputs(
            facts: optedOut, ladder: MicrolifeLadder(sleepMicrolives: 0, sleepMinimum: 0, stepKnots: [0, 10_000], microliveKnots: [0, 1]),
            stepsNow: 5_000, stepRatePerMinute120: nil,
            activity: ActivityRecognizerState(
                current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0, stateSince: nil,
                lastExerciseEnd: nil, lastHeartRateAt: nil
            ),
            exerciseRecovery: 0, weather: .clear, body: BodyShapeState(), session: nil, subtitle: "", now: Fixture.at(day: 0, hour: 10),
            habitualBedtime: nil
        ))
        #expect(parameters.figureAge == .middle, "one switch: body age off keeps a grown-up's day")
        #expect(parameters.figureAgeCause == nil, "and gives no reason for it")
    }
}
