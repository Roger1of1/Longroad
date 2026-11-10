import Foundation
import Insights
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// The figure's daily age in the replay lab (`DailyAgeRule`, `DailyAgeEvaluation`, section 43): since 10 November 2026 the rule is
/// the shipped `Insights.DailyFigureAge` (its own tests: `DailyFigureAgeTests` in InsightsTests), so these check that the lab runs
/// that function with each variant's parameters, reads its day traces as the shipped mornings, and counts what it gives.
@Suite("Daily age preview: the shipped rule, its variants, the mornings, the evaluation and the section")
struct DailyAgeTests {

    static let rule = DailyAgeRule.proposed

    // MARK: - One implementation

    @Test("Rule A is the shipped production rule; each variant changes only the parameters its title names")
    func rulesAreTheShippedFunction() {
        let production = DailyFigureAge.Parameters.production
        #expect(DailyAgeRule.proposed.parameters == production)
        func changed(_ rule: DailyAgeRule, _ change: (inout DailyFigureAge.Parameters) -> Void) -> Bool {
            var expected = production
            change(&expected)
            return rule.parameters == expected && rule.parameters != production
        }
        #expect(changed(.hysteresisVariant) { $0.hysteresis = 0.10 })
        #expect(changed(.wideMiddle) { $0.oldBelowShare = 0.20; $0.childFromShare = 0.80 })
        #expect(changed(.fixedThreshold) { $0.usesHistory = false; $0.cycleAdjusted = false })
        #expect(changed(.nightOnly) { $0.nightWeight = 1; $0.sleepWeight = 0; $0.movementWeight = 0 })
        #expect(changed(.withoutCycleAdjustment) { $0.cycleAdjusted = false })
        #expect(changed(.withoutStrainOverride) { $0.strainOverride = false })
        #expect(DailyAgeRule.all.map(\.id) == ["A", "B", "C", "D", "E", "F", "G"])
        #expect(Set(DailyAgeRule.all.map(\.parameters)).count == DailyAgeRule.all.count)
        // The constants the preview prints are the shipped ones.
        #expect(DailyAgeRule.historyDays == 56 && DailyAgeRule.minimumHistory == 21)
        #expect(DailyAgeRule.fallbackChildCut == 0.25 && DailyAgeRule.fallbackOldCut == -0.50 && DailyAgeRule.cycleMinimumDays == 7)
        #expect(DailyAgeLevel.allCases.map(\.title) == ["Child", "Middle", "Old"])
    }

    @Test("The lab's run and score are the shipped function's, rule by rule")
    func runIsTheShippedRun() {
        // A small history through every branch: the fixed cut, the rank, the overrides, a luteal fortnight, a TRAINING night.
        let mornings: [(night: Int, inputs: DailyAgeInputs)] = (0..<80).map { night in
            var labels: Set<ContextLabel> = (night / 7) % 4 >= 2 ? [.luteal] : []
            if night % 11 == 0 { labels.insert(.training) }
            if night == 60 { labels.insert(.travel) }
            let wave = Double((night * 37) % 23 - 11) / 6
            return (night, DailyAgeInputs(
                hrvZ: night % 5 == 0 ? nil : -wave / 2, rhrZ: wave + (labels.contains(.luteal) ? 0.5 : 0),
                respiratoryZ: Double(night % 7) / 3 - 1, sleepDurationZ: Double((night * 13) % 9) / 3 - 1.5,
                sleepOnsetZ: Double((night * 5) % 7) / 3 - 1, stepsZ: night % 3 == 0 ? nil : Double((night * 7) % 11) / 4 - 1.2,
                labels: labels, acuteIsYellow: night == 70, recentRed: (44...50).contains(night)
            ))
        }
        let shipped = mornings.map { DailyFigureAge.Morning(day: $0.night, inputs: $0.inputs) }
        for rule in DailyAgeRule.all {
            let days = rule.run(mornings)
            #expect(days == DailyFigureAge.outcomes(shipped, parameters: rule.parameters), "rule \(rule.id)")
            #expect(days.map(\.night) == days.map(\.day))
            #expect(rule.score(mornings[30].inputs) == DailyFigureAge.score(mornings[30].inputs, parameters: rule.parameters))
        }
        let days = Self.rule.run(mornings)
        #expect(Set(days.map(\.level)) == Set(DailyAgeLevel.allCases))
        #expect(Set(days.map(\.basis)) == Set(DailyAgeBasis.allCases))
    }

    // MARK: - The evaluation

    static let small = ReplayConfiguration(
        populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 3), dayRange: 240...260,
        calibrationSimulations: 100, scenarios: [.null]
    )

    @Test("Mornings: one per calendar night, yesterday's steps from the previous night's row, the red window of seven nights")
    func mornings() throws {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 240...260, population: .phase7)
        var memo = CalibrationMemo()
        let trace = UserReplay.run(
            user: user, scenario: .appleNull, effects: [], calibrationSimulations: 100, memo: &memo
        )
        let mornings = DailyAgeEvaluation.mornings(trace)
        #expect(Set(mornings.map(\.night)).count == mornings.count)
        #expect(mornings.map(\.night) == mornings.map(\.night).sorted())
        var byNight: [Int: DayTrace] = [:]
        for day in trace.days where byNight[day.night] == nil { byNight[day.night] = day }
        for morning in mornings {
            let day = try #require(byNight[morning.night])
            #expect(morning.inputs.rhrZ == day.rhrZ && morning.inputs.sleepDurationZ == day.totalSleepInnovation)
            #expect(morning.inputs.stepsZ == byNight[morning.night - 1]?.stepsInnovation)
            let red = (morning.night - 6...morning.night).contains { byNight[$0]?.cusumIsRed == true }
            #expect(morning.inputs.recentRed == red)
        }
        // The innovations are the engine's own: the trace carries them where the night had a reading.
        #expect(trace.days.contains { $0.totalSleepInnovation != nil && $0.sleepOnsetInnovation != nil })
        #expect(trace.days.contains { $0.stepsInnovation != nil })
    }

    @Test("The counts: parallel equals sequential; days, runs, windows, tiers and events add up; the section renders")
    func counts() async {
        let panels: [DailyAgeEvaluation.Panel] = [.appleWatch, .whoop, .appleWatchRealismWear]
        let sequential = DailyAgeEvaluation.evaluateSequentially(Self.small, panels: panels)
        let parallel = await DailyAgeEvaluation.evaluate(Self.small, panels: panels)
        #expect(parallel == sequential)
        #expect(sequential.users.count == Self.small.usersPerSeed)
        for user in sequential.users {
            #expect(Set(user.panels.keys) == Set(panels))
            for (panel, outcome) in user.panels {
                #expect(Set(outcome.rules.keys) == Set(panel.isRealism ? [.proposed] : DailyAgeRule.all))
                for (rule, stats) in outcome.rules {
                    #expect(stats.people == 1)
                    #expect(stats.runs.reduce(0, +) == stats.steady.total)
                    #expect(stats.basis.values.reduce(0, +) == stats.steady.total)
                    #expect(stats.steady.total + stats.unlevelledNights == stats.steadyNights)
                    #expect(stats.changes <= stats.pairs && stats.jumps <= stats.changes)
                    #expect(stats.windowsAllLevels <= min(stats.windowsWithChild, stats.windowsWithOld))
                    #expect(outcome.events[rule]?[.all]?.total == stats.steady.total)
                    if !rule.usesHistory { #expect(stats.basis[.history] == nil) }
                }
                let proposed = outcome.rules[.proposed]
                #expect(outcome.tiers.values.reduce(0) { $0 + $1.total } == proposed?.steady.total)
                if !panel.isRealism {
                    // The acute run's clusters: the first infection (night 110–130) lies inside 240 nights.
                    #expect((outcome.events[.proposed]?[.infectionNights]?.total ?? 0) > 0)
                }
            }
        }
        let markdown = ReplayReport.dailyAgeMarkdown(sequential, command: "test")
        #expect(markdown.contains("### 43.A. Run information"))
        for table in ["D1", "D2", "D3", "D4", "D5", "D6", "D7", "D8", "D9", "D10"] {
            #expect(markdown.contains("### 43.\(table). "))
        }
        #expect(ReplayReport.Section.dailyAge.beginMarker.contains("replay-results-daily-age:begin"))
    }
}
