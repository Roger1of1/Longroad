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

    @Test("Last night's hours (SceneEngine 3.15.0) reach a current settlement's facts only, with a report or without, and body age off keeps them")
    func nightFacts() throws {
        let settlement = try Fixture.settlement()
        let night = try #require(NightHours(asleepHours: 5.8, usualHours: 7.6))
        let report = ReportSceneConsistencyTests.report(haze: .complete, tier: .steady)
        for report in [nil, report] {
            func facts(_ freshness: SettlementFreshness, optOut: Bool = false) -> SettlementFacts {
                SceneInputsBuilder.facts(
                    settlement: settlement, report: report, freshness: freshness, language: .en, bodyAgeOptOut: optOut, night: night
                )
            }
            #expect(facts(.current).night == night)
            #expect(facts(.current, optOut: true).night == night)
            #expect(facts(.stale).night == nil)
            #expect(facts(.pendingNewerCycle(hasSleepRecord: true)).night == nil, "the night of a cycle that is no longer today's")
        }
        #expect(SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .en).night == nil)
    }
}
