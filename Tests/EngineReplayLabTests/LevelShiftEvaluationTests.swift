import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// RD-2's replay evaluation (`LevelShiftEvaluation`, 2 November 2026; lab only): the injected step changes only the readings it
/// names from its night on, the null runs stay the lab's own, the counts are consistent, the parallel run equals the sequential one,
/// and the section renders under its own prefix.
@Suite("RD-2 replay evaluation: the injected step, the counts, determinism and the section")
struct LevelShiftEvaluationTests {

    static let small = ReplayConfiguration(
        populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 3), dayRange: 600...620,
        calibrationSimulations: 100, scenarios: LevelShiftEvaluation.scenarios
    )

    @Test("The step moves only the named readings, from its night on, by exactly its size; without it the run is the lab's")
    func injectedStep() throws {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 600...620, population: .phase7)
        let start = LevelShiftInjection.startNight(userIndex: 0)
        #expect(start == 420 && LevelShiftInjection.startNight(userIndex: 1) == 431 && LevelShiftInjection.startNight(userIndex: 8) == 424)
        for scenario in LevelShiftEvaluation.scenarios {
            var memo = CalibrationMemo()
            let effects = EffectSchedule.effects(for: scenario, user: user)
            let null = UserReplay.run(user: user, scenario: scenario, effects: effects, calibrationSimulations: 100, memo: &memo)
            let unshifted = UserReplay.run(
                user: user, scenario: scenario, effects: effects, calibrationSimulations: 100, memo: &memo, readingShift: nil
            )
            #expect(unshifted == null)
            for injection in [LevelShiftInjection.rhrDown3, .hrvDown20] {
                let shifted = UserReplay.run(
                    user: user, scenario: scenario, effects: effects, calibrationSimulations: 100, memo: &memo,
                    readingShift: injection.shift(startNight: start)
                )
                #expect(shifted.rows.count == null.rows.count)
                var moved = 0
                for (t, (a, b)) in zip(shifted.rows, null.rows).enumerated() {
                    let after = null.days[t].night >= start
                    let rhr = injection.series == .sleepingRHR ? injection.size : 0
                    let hrv = injection.series == .nightlyHRV ? injection.size : 0
                    #expect(a == (after ? b.shiftingReadings(rhr: rhr, hrv: hrv) : b))
                    if after, b.sleepRHR != nil || b.swcHRV != nil { moved += 1 }
                }
                #expect(moved > 100)
                // Before the start the engine's days are the null run's.
                let firstShifted = try #require(null.days.firstIndex { $0.night >= start })
                #expect(Array(shifted.days[..<firstShifted]) == Array(null.days[..<firstShifted]))
            }
        }
    }

    @Test("The counts: one null rate per person and group, one response per step and stratum, consistent sums")
    func counts() async {
        let sequential = LevelShiftEvaluation.evaluateSequentially(Self.small)
        let parallel = await LevelShiftEvaluation.evaluate(Self.small)
        #expect(parallel == sequential)
        let users = Self.small.usersPerSeed
        #expect(Set(sequential.panels.keys) == [.appleWatch, .whoop])
        for (panel, tally) in sequential.panels {
            for series in LevelShiftShadow.Series.allCases {
                let all = tally.null[series]?[.all]
                #expect(all?.people == users)
                let records = (tally.null[series] ?? [:]).filter { if case .record = $0.key { true } else { false } }
                #expect(records.values.map(\.people).reduce(0, +) == users)
                if panel == .appleWatch {
                    let devices = (tally.null[series] ?? [:]).filter { if case .device = $0.key { true } else { false } }
                    #expect(devices.values.map(\.people).reduce(0, +) == users)
                }
            }
            for injection in LevelShiftInjection.allCases {
                let strata = tally.responses[injection] ?? [:]
                let all = strata[.all]
                #expect(all?.people == users)
                if panel == .appleWatch {
                    #expect((strata[.rmssd]?.people ?? 0) + (strata[.sdnnOnly]?.people ?? 0) == users)
                } else {
                    #expect(strata.keys.sorted() == [.all])
                }
                if let all {
                    #expect(all.delays.count == all.detected && all.startErrors.count == all.detected)
                    #expect(all.longTermDelays.count == all.longTermCaught)
                    #expect(all.bothCaught + all.detectorOnly == all.detected)
                    #expect(all.bothCaught + all.longTermOnly == all.longTermCaught)
                    #expect(all.delays.allSatisfy { (0...LevelShiftInjection.horizonNights).contains($0) })
                    #expect(all.tierNightsTowardStep <= all.tierNightsChanged && all.tierNightsChanged <= all.transitionNights)
                }
            }
        }
        let markdown = ReplayReport.levelShiftMarkdown(sequential, command: "test")
        #expect(markdown.contains("### 41.A. Run information"))
        #expect(markdown.contains("### 41.LS1.") && markdown.contains("### 41.LS2.") && markdown.contains("### 41.LS3."))
        #expect(markdown.contains(LevelShiftShadow.method))
        #expect(ReplayReport.Section.rd2LevelShift.beginMarker.contains("replay-results-rd2:begin"))
    }
}
