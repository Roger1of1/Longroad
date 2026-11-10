import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// The figure's daily age, a design lane's preview (`DailyAgeRule`, `DailyAgeEvaluation`, 10 November 2026; lab only): the score's
/// parts and signs, the overrides, the level from the person's own history and its fallback, and the evaluation's counts.
@Suite("Daily age preview: the score, the level, the evaluation and the section")
struct DailyAgeTests {

    static let rule = DailyAgeRule.proposed

    // MARK: - The score

    @Test("The night part: HRV up and heart rate down are good, breathing counts only above usual, a TRAINING night halves the bad side")
    func nightPart() throws {
        let calm = try #require(Self.rule.nightPart(DailyAgeInputs(hrvZ: 1, rhrZ: -1, respiratoryZ: -2)))
        #expect(abs(calm - 0.8) < 1e-12)   // (0.4 · 1 + 0.4 · 1 + 0.2 · 0) / 1
        let strained = try #require(Self.rule.nightPart(DailyAgeInputs(hrvZ: -1, rhrZ: 2, respiratoryZ: 1)))
        #expect(abs(strained - (-0.4 - 0.8 - 0.2)) < 1e-12)
        let training = try #require(Self.rule.nightPart(DailyAgeInputs(hrvZ: -1, rhrZ: 2, respiratoryZ: 1, labels: [.training])))
        #expect(abs(training - strained / 2) < 1e-12)
        let trainingGood = try #require(Self.rule.nightPart(DailyAgeInputs(hrvZ: 1, rhrZ: -1, labels: [.training])))
        #expect(abs(trainingGood - 1) < 1e-12)
        // SDNN-only watches have no HRV z: the parts present are renormalized.
        let noHRV = try #require(Self.rule.nightPart(DailyAgeInputs(rhrZ: 1)))
        #expect(abs(noHRV - (-1)) < 1e-12)
        // Every z is clipped at ±3.
        let extreme = try #require(Self.rule.nightPart(DailyAgeInputs(rhrZ: 9)))
        #expect(abs(extreme - (-3)) < 1e-12)
        #expect(Self.rule.nightPart(DailyAgeInputs()) == nil)
    }

    @Test("The sleep part: longer than usual counts up to +1.5, a later bedtime counts against, an earlier one never")
    func sleepPart() throws {
        let long = try #require(Self.rule.sleepParts(DailyAgeInputs(sleepDurationZ: 3, sleepOnsetZ: -2)))
        #expect(abs(long.length - 0.9) < 1e-12 && long.bedtime == 0)
        let late = try #require(Self.rule.sleepParts(DailyAgeInputs(sleepDurationZ: -1, sleepOnsetZ: 2)))
        #expect(abs(late.length - (-0.6)) < 1e-12 && abs(late.bedtime - (-0.8)) < 1e-12)
        let onlyLength = try #require(Self.rule.sleepParts(DailyAgeInputs(sleepDurationZ: -1)))
        #expect(abs(onlyLength.length - (-1)) < 1e-12 && onlyLength.bedtime == 0)
        #expect(Self.rule.sleepParts(DailyAgeInputs()) == nil)
    }

    @Test("The composite: weighted, renormalized over the parts present; movement alone scores nothing")
    func composite() throws {
        let all = Self.rule.score(DailyAgeInputs(hrvZ: 1, rhrZ: -1, sleepDurationZ: 1, sleepOnsetZ: 0, stepsZ: 1))
        // night 1 · 0.45, sleep 0.6 · 0.35, movement 1 · 0.20.
        let allValue = try #require(all.value)
        #expect(abs(allValue - (0.45 + 0.21 + 0.20)) < 1e-12)
        #expect(all.override == nil && all.countsInHistory)
        let noNight = Self.rule.score(DailyAgeInputs(sleepDurationZ: 1, sleepOnsetZ: 0, stepsZ: 1))
        let noNightValue = try #require(noNight.value)
        #expect(abs(noNightValue - (0.6 * 0.35 + 0.20) / 0.55) < 1e-12)
        let parts = [noNight.night, noNight.sleepLength, noNight.bedtime, noNight.movement].compactMap { $0 }
        #expect(abs(parts.reduce(0, +) - (noNight.value ?? 0)) < 1e-12)
        #expect(Self.rule.score(DailyAgeInputs(stepsZ: 2)).value == nil)
        // The night-only variant reads nothing else.
        let nightOnly = DailyAgeRule.nightOnly.score(DailyAgeInputs(rhrZ: 1, sleepDurationZ: 3, stepsZ: 3))
        #expect(nightOnly.value == -1)
    }

    @Test("Overrides: strain and feeling unwell are old, travel is middle; none of them enters the history")
    func overrides() {
        #expect(Self.rule.score(DailyAgeInputs(rhrZ: -2, acuteIsYellow: true)).override == .strain)
        #expect(Self.rule.score(DailyAgeInputs(rhrZ: -2, recentRed: true)).override == .strain)
        #expect(Self.rule.score(DailyAgeInputs(rhrZ: -2, labels: [.feelingUnwell])).override == .unwell)
        #expect(Self.rule.score(DailyAgeInputs(rhrZ: -2, labels: [.travel])).override == .travel)
        let scored = DailyAgeRule.withoutStrainOverride.score(DailyAgeInputs(rhrZ: -2, acuteIsYellow: true, recentRed: true))
        #expect(scored.override == nil && scored.countsInHistory)
        let days = Self.rule.run([
            (0, DailyAgeInputs(rhrZ: -2, acuteIsYellow: true)),
            (1, DailyAgeInputs(rhrZ: -2, labels: [.travel])),
            (2, DailyAgeInputs(labels: [.feelingUnwell])),
            (3, DailyAgeInputs(stepsZ: 1)),
        ])
        #expect(days.map(\.level) == [.old, .middle, .old])
        #expect(days.map(\.basis) == [.override, .override, .override])
        #expect(days.map(\.reason) == [.strain, .travel, .unwell])
        #expect(!days.contains { $0.score.countsInHistory })
    }

    // MARK: - The level

    @Test("The fixed cut before 21 days of history, then the percentile among the person's own days")
    func percentileAndFallback() throws {
        // 21 mornings of slowly rising heart rate z (scores −0.2 … +0.2 through the fixed band), then three test mornings.
        var mornings: [(night: Int, inputs: DailyAgeInputs)] = (0..<21).map { night in
            (night, DailyAgeInputs(rhrZ: Double(night - 10) * -0.02))
        }
        mornings.append((21, DailyAgeInputs(rhrZ: -1)))     // the best score so far: child
        mornings.append((22, DailyAgeInputs(rhrZ: 0)))      // the median: middle
        mornings.append((23, DailyAgeInputs(rhrZ: 1)))      // the worst: old
        let days = Self.rule.run(mornings)
        #expect(days.count == 24)
        #expect(days[..<21].allSatisfy { $0.basis == .fallback && $0.level == .middle })
        #expect(days[21].basis == .history && days[21].level == .child && days[21].reason == .nightHeart)
        #expect(days[22].level == .middle && days[22].reason == .usual)
        #expect(days[23].level == .old && days[23].reason == .nightHeart)
        #expect(days[21].percentile == 1)
        #expect(days[23].percentile == 0)
        // The fixed cut itself.
        #expect(Self.rule.fallbackLevel(DailyAgeRule.fallbackChildCut) == .child)
        #expect(Self.rule.fallbackLevel(DailyAgeRule.fallbackOldCut) == .old)
        #expect(Self.rule.fallbackLevel(0) == .middle)
    }

    @Test("Percentiles count ties as half; the history drops days older than 56 calendar days")
    func historyWindow() {
        #expect(DailyAgeRule.percentile(of: 1, in: [0, 1, 2, 1]) == 0.5)
        #expect(DailyAgeRule.percentile(of: 5, in: [0, 1]) == 1)
        // 30 good mornings, a gap of 60 days, then 21 ordinary ones: the good ones have left the window, so the fallback is back.
        var mornings: [(night: Int, inputs: DailyAgeInputs)] = (0..<30).map { ($0, DailyAgeInputs(rhrZ: -2)) }
        mornings += (100..<121).map { ($0, DailyAgeInputs(rhrZ: 0)) }
        let days = Self.rule.run(mornings)
        #expect(days.first { $0.night == 100 }?.basis == .fallback)
        #expect(days.first { $0.night == 29 }?.basis == .history)
    }

    @Test("The cycle adjustment: a luteal night is read against the person's own luteal nights, and never counts against")
    func cycleAdjustment() throws {
        // Luteal nights run one z higher in heart rate than the person's other nights.
        var mornings: [(night: Int, inputs: DailyAgeInputs)] = (0..<28).map { night in
            (night, night % 2 == 0 ? DailyAgeInputs(rhrZ: 1, labels: [.luteal]) : DailyAgeInputs(rhrZ: 0))
        }
        mornings.append((28, DailyAgeInputs(rhrZ: 1, labels: [.luteal])))
        let adjusted = try #require(DailyAgeRule.proposed.run(mornings).last)
        let plain = try #require(DailyAgeRule.withoutCycleAdjustment.run(mornings).last)
        #expect(plain.score.value == -1 && plain.score.night == -1)
        let adjustedValue = try #require(adjusted.score.value)
        let adjustedNight = try #require(adjusted.score.night)
        #expect(abs(adjustedValue) < 1e-12 && abs(adjustedNight) < 1e-12)
        typealias Entry = DailyAgeRule.HistoryEntry
        let worse = (0..<7).map { Entry(day: $0, value: -1, night: -1, isLuteal: true) }
        let other = (7..<14).map { Entry(day: $0, value: 0, night: 0, isLuteal: false) }
        #expect(DailyAgeRule.cycleShift(history: worse + other) == 1)
        #expect(DailyAgeRule.cycleShift(history: Array(worse.dropFirst()) + other) == nil)
        let better = (0..<7).map { Entry(day: $0, value: 1, night: 1, isLuteal: true) }
        #expect(DailyAgeRule.cycleShift(history: better + other) == 0)
        // Without the label nothing moves.
        let unlabelled = DailyAgeRule.proposed.run(mornings.map { ($0.night, DailyAgeInputs(rhrZ: $0.inputs.rhrZ)) })
        #expect(unlabelled.last?.score.value == -1)
    }

    @Test("Hysteresis: yesterday's child stays a child down to 10 points under the cut")
    func hysteresis() {
        let rule = DailyAgeRule.hysteresisVariant
        #expect(rule.level(percentile: 0.70, previous: .child) == .child)
        #expect(rule.level(percentile: 0.70, previous: .middle) == .middle)
        #expect(rule.level(percentile: 0.64, previous: .child) == .middle)
        #expect(rule.level(percentile: 0.30, previous: .old) == .old)
        #expect(rule.level(percentile: 0.30, previous: nil) == .middle)
        #expect(Self.rule.level(percentile: 0.70, previous: .child) == .middle)
        #expect(DailyAgeRule.wideMiddle.level(percentile: 0.78, previous: nil) == .middle)
    }

    @Test("The stand-out part names the line: the largest contribution in the level's direction")
    func reasons() {
        let score = Self.rule.score(DailyAgeInputs(hrvZ: -0.2, rhrZ: 0.2, sleepDurationZ: -2, sleepOnsetZ: 0.5, stepsZ: 1))
        #expect(DailyAgeRule.reason(for: .old, score: score) == .sleepLength)
        #expect(DailyAgeRule.reason(for: .child, score: score) == .movement)
        #expect(DailyAgeRule.reason(for: .middle, score: score) == .usual)
        let late = Self.rule.score(DailyAgeInputs(sleepDurationZ: 0, sleepOnsetZ: 3))
        #expect(DailyAgeRule.reason(for: .old, score: late) == .lateBedtime)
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
