import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// The figure's daily age (`DailyFigureAge`, rule A of the design note `docs/plans/2026-11-10-figure-daily-age-design.md`, adopted
/// 10 November 2026): the pinned constants, the score's parts and signs, the overrides, the level from the person's own history and
/// its fallback, the cycle adjustment, the reading of engine outputs as mornings, and that today's outcome needs only the look-back.
/// The replay lab's section 43 runs the same function (`DailyAgeTests` in EngineReplayLabTests); the shadow record is
/// `FigureAgeShadowTests`.
@Suite("Daily figure age: constants, score, level, overrides, cycle adjustment, mornings, look-back")
struct DailyFigureAgeTests {

    typealias Age = DailyFigureAge
    typealias Inputs = DailyFigureAge.Inputs
    typealias C = InsightsConstants.FigureAge

    static func run(_ mornings: [(Int, Inputs)], parameters: Age.Parameters = .production) -> [Age.Outcome] {
        Age.outcomes(mornings.map { Age.Morning(day: $0.0, inputs: $0.1) }, parameters: parameters)
    }

    // MARK: - Constants

    @Test("The constants are rule A's, as adopted on 10 November 2026; a change is a new rules version")
    func constantsArePinned() {
        #expect(Age.version == "1.0.0")
        #expect((C.nightWeight, C.sleepWeight, C.movementWeight) == (0.45, 0.35, 0.20))
        #expect((C.nightHRVWeight, C.nightRHRWeight, C.nightBreathingWeight) == (0.4, 0.4, 0.2))
        #expect((C.sleepDurationWeight, C.sleepBedtimeWeight) == (0.6, 0.4))
        #expect(C.zClip == 3 && C.sleepDurationClip == -2.5...1.5 && C.bedtimeClip == 0...2.5 && C.movementClip == -2.5...1.5)
        #expect(C.trainingNightFactor == 0.5)
        #expect((C.oldBelowShare, C.childFromShare) == (0.25, 0.75))
        #expect((C.historyDays, C.minimumHistory) == (56, 21))
        #expect((C.fallbackChildFrom, C.fallbackOldAtMost) == (0.25, -0.50))
        #expect(C.cycleMinimumDays == 7 && C.redWindowNights == 7)
        #expect(Age.lookbackDays == 118)
        let production = Age.Parameters.production
        #expect(production.nightWeight == 0.45 && production.sleepWeight == 0.35 && production.movementWeight == 0.20)
        #expect(production.oldBelowShare == 0.25 && production.childFromShare == 0.75)
        #expect(production.usesHistory && production.hysteresis == 0 && production.cycleAdjusted && production.strainOverride)
        #expect(FigureAgeLevel.allCases.map(\.rawValue) == ["child", "middle", "old"])
        #expect(FigureAgeLevel.child < .middle && FigureAgeLevel.middle < .old)
        #expect(Age.Reason.allCases.map(\.rawValue) == [
            "nightHeart", "sleepLength", "lateBedtime", "movement", "usual", "strain", "unwell", "travel",
        ])
        #expect(Age.Basis.allCases.map(\.rawValue) == ["history", "fallback", "override"])
    }

    // MARK: - The score

    @Test("The night part: HRV up and heart rate down are good, breathing counts only above usual, a TRAINING night halves the bad side")
    func nightPart() throws {
        let calm = try #require(Age.nightPart(Inputs(hrvZ: 1, rhrZ: -1, respiratoryZ: -2)))
        #expect(abs(calm - 0.8) < 1e-12)   // (0.4 · 1 + 0.4 · 1 + 0.2 · 0) / 1
        let strained = try #require(Age.nightPart(Inputs(hrvZ: -1, rhrZ: 2, respiratoryZ: 1)))
        #expect(abs(strained - (-0.4 - 0.8 - 0.2)) < 1e-12)
        let training = try #require(Age.nightPart(Inputs(hrvZ: -1, rhrZ: 2, respiratoryZ: 1, labels: [.training])))
        #expect(abs(training - strained / 2) < 1e-12)
        let trainingGood = try #require(Age.nightPart(Inputs(hrvZ: 1, rhrZ: -1, labels: [.training])))
        #expect(abs(trainingGood - 1) < 1e-12)
        // SDNN-only watches have no HRV z: the parts present are renormalized.
        let noHRV = try #require(Age.nightPart(Inputs(rhrZ: 1)))
        #expect(abs(noHRV - (-1)) < 1e-12)
        // Every z is clipped at ±3.
        let extreme = try #require(Age.nightPart(Inputs(rhrZ: 9)))
        #expect(abs(extreme - (-3)) < 1e-12)
        #expect(Age.nightPart(Inputs()) == nil)
    }

    @Test("The sleep part: longer than usual counts up to +1.5, a later bedtime counts against, an earlier one never")
    func sleepPart() throws {
        let long = try #require(Age.sleepParts(Inputs(sleepDurationZ: 3, sleepOnsetZ: -2)))
        #expect(abs(long.length - 0.9) < 1e-12 && long.bedtime == 0)
        let late = try #require(Age.sleepParts(Inputs(sleepDurationZ: -1, sleepOnsetZ: 2)))
        #expect(abs(late.length - (-0.6)) < 1e-12 && abs(late.bedtime - (-0.8)) < 1e-12)
        let onlyLength = try #require(Age.sleepParts(Inputs(sleepDurationZ: -1)))
        #expect(abs(onlyLength.length - (-1)) < 1e-12 && onlyLength.bedtime == 0)
        #expect(Age.sleepParts(Inputs()) == nil)
        #expect(Age.movementPart(Inputs(stepsZ: -3)) == -2.5 && Age.movementPart(Inputs(stepsZ: 2)) == 1.5)
    }

    @Test("The composite: weighted, renormalized over the parts present, the parts add up; movement alone scores nothing")
    func composite() throws {
        let all = Age.score(Inputs(hrvZ: 1, rhrZ: -1, sleepDurationZ: 1, sleepOnsetZ: 0, stepsZ: 1))
        // night 1 · 0.45, sleep 0.6 · 0.35, movement 1 · 0.20.
        let allValue = try #require(all.value)
        #expect(abs(allValue - (0.45 + 0.21 + 0.20)) < 1e-12)
        #expect(all.override == nil && all.countsInHistory)
        let noNight = Age.score(Inputs(sleepDurationZ: 1, sleepOnsetZ: 0, stepsZ: 1))
        let noNightValue = try #require(noNight.value)
        #expect(abs(noNightValue - (0.6 * 0.35 + 0.20) / 0.55) < 1e-12)
        let parts = [noNight.night, noNight.sleepLength, noNight.bedtime, noNight.movement].compactMap { $0 }
        #expect(abs(parts.reduce(0, +) - (noNight.value ?? 0)) < 1e-12)
        #expect(Age.score(Inputs(stepsZ: 2)).value == nil)
        // A weight of 0 leaves its part out: the night heart alone.
        var nightOnly = Age.Parameters.production
        nightOnly.nightWeight = 1
        nightOnly.sleepWeight = 0
        nightOnly.movementWeight = 0
        #expect(Age.score(Inputs(rhrZ: 1, sleepDurationZ: 3, stepsZ: 3), parameters: nightOnly).value == -1)
    }

    @Test("A reading that is not finite is no reading")
    func nonFiniteReadings() {
        let score = Age.score(Inputs(hrvZ: .nan, rhrZ: .infinity, respiratoryZ: -.infinity, sleepDurationZ: .nan, stepsZ: .nan))
        #expect(score.value == nil && score.night == nil && score.movement == nil)
        let partial = Age.score(Inputs(hrvZ: .nan, rhrZ: 1, sleepOnsetZ: .infinity))
        #expect(partial.value == -1 && partial.sleepLength == nil && partial.bedtime == nil)
    }

    @Test("Overrides: strain first, then feeling unwell, old; travel middle; none of them enters the history")
    func overrides() {
        #expect(Age.score(Inputs(rhrZ: -2, acuteIsYellow: true)).override == .strain)
        #expect(Age.score(Inputs(rhrZ: -2, recentRed: true)).override == .strain)
        #expect(Age.score(Inputs(rhrZ: -2, labels: [.feelingUnwell, .travel], recentRed: true)).override == .strain)
        #expect(Age.score(Inputs(rhrZ: -2, labels: [.feelingUnwell, .travel])).override == .unwell)
        #expect(Age.score(Inputs(rhrZ: -2, labels: [.transientImmune])).override == .unwell)
        #expect(Age.score(Inputs(rhrZ: -2, labels: [.travel])).override == .travel)
        var noStrain = Age.Parameters.production
        noStrain.strainOverride = false
        let scored = Age.score(Inputs(rhrZ: -2, acuteIsYellow: true, recentRed: true), parameters: noStrain)
        #expect(scored.override == nil && scored.countsInHistory)
        let days = Self.run([
            (0, Inputs(rhrZ: -2, acuteIsYellow: true)),
            (1, Inputs(rhrZ: -2, labels: [.travel])),
            (2, Inputs(labels: [.feelingUnwell])),
            (3, Inputs(stepsZ: 1)),
        ])
        #expect(days.map(\.level) == [.old, .middle, .old])
        #expect(days.map(\.basis) == [.override, .override, .override])
        #expect(days.map(\.reason) == [.strain, .travel, .unwell])
        #expect(days.map(\.historyCount) == [0, 0, 0])
        #expect(!days.contains { $0.score.countsInHistory })
    }

    // MARK: - The level

    @Test("The fixed cut before 21 days of history, then the percentile among the person's own days")
    func percentileAndFallback() throws {
        // 21 mornings of slowly rising heart rate z (scores −0.2 … +0.2 through the fixed band), then three test mornings.
        var mornings: [(Int, Inputs)] = (0..<21).map { night in (night, Inputs(rhrZ: Double(night - 10) * -0.02)) }
        mornings.append((21, Inputs(rhrZ: -1)))     // the best score so far: child
        mornings.append((22, Inputs(rhrZ: 0)))      // the median: middle
        mornings.append((23, Inputs(rhrZ: 1)))      // the worst: old
        let days = Self.run(mornings)
        #expect(days.count == 24)
        #expect(days[..<21].allSatisfy { $0.basis == .fallback && $0.level == .middle })
        #expect(days[21].basis == .history && days[21].level == .child && days[21].reason == .nightHeart)
        #expect(days[22].level == .middle && days[22].reason == .usual)
        #expect(days[23].level == .old && days[23].reason == .nightHeart)
        #expect(days[21].percentile == 1 && days[21].historyCount == 21)
        #expect(days[23].percentile == 0 && days[23].historyCount == 23)
        #expect(days.map(\.day) == Array(0..<24))
        // The fixed cut itself.
        #expect(Age.fallbackLevel(C.fallbackChildFrom) == .child)
        #expect(Age.fallbackLevel(C.fallbackOldAtMost) == .old)
        #expect(Age.fallbackLevel(0) == .middle)
    }

    @Test("Percentiles count ties as half; the history drops days older than 56 calendar days")
    func historyWindow() {
        #expect(Age.percentile(of: 1, in: [0, 1, 2, 1]) == 0.5)
        #expect(Age.percentile(of: 5, in: [0, 1]) == 1)
        // 30 good mornings, a gap of 60 days, then 21 ordinary ones: the good ones have left the window, so the fallback is back.
        var mornings: [(Int, Inputs)] = (0..<30).map { ($0, Inputs(rhrZ: -2)) }
        mornings += (100..<121).map { ($0, Inputs(rhrZ: 0)) }
        let days = Self.run(mornings)
        #expect(days.first { $0.day == 100 }?.basis == .fallback)
        #expect(days.first { $0.day == 100 }?.historyCount == 0)
        #expect(days.first { $0.day == 29 }?.basis == .history)
    }

    @Test("Mornings come in day order; a repeated or earlier day is skipped, and a morning without score or override has no outcome")
    func orderAndGaps() {
        let days = Self.run([(5, Inputs(rhrZ: 1)), (5, Inputs(rhrZ: -1)), (3, Inputs(rhrZ: -1)), (6, Inputs(stepsZ: 2)), (7, Inputs(rhrZ: -1))])
        #expect(days.map(\.day) == [5, 7])
        #expect(days[0].score.value == -1)
        #expect(Age.today([Age.Morning(day: 1, inputs: Inputs(rhrZ: 1)), Age.Morning(day: 2, inputs: Inputs())]) == nil)
        #expect(Age.today([]) == nil)
        #expect(Age.today([Age.Morning(day: 2, inputs: Inputs(labels: [.travel]))])?.level == .middle)
    }

    @Test("The cycle adjustment: a luteal night is read against the person's own luteal nights, and never counts against")
    func cycleAdjustment() throws {
        // Luteal nights run one z higher in heart rate than the person's other nights.
        var mornings: [(Int, Inputs)] = (0..<28).map { night in
            (night, night % 2 == 0 ? Inputs(rhrZ: 1, labels: [.luteal]) : Inputs(rhrZ: 0))
        }
        mornings.append((28, Inputs(rhrZ: 1, labels: [.luteal])))
        var unadjusted = Age.Parameters.production
        unadjusted.cycleAdjusted = false
        let adjusted = try #require(Self.run(mornings).last)
        let plain = try #require(Self.run(mornings, parameters: unadjusted).last)
        #expect(plain.score.value == -1 && plain.score.night == -1 && plain.cycleShift == nil)
        let adjustedValue = try #require(adjusted.score.value)
        let adjustedNight = try #require(adjusted.score.night)
        #expect(abs(adjustedValue) < 1e-12 && abs(adjustedNight) < 1e-12)
        #expect(adjusted.cycleShift == 1)
        typealias Entry = Age.HistoryEntry
        let worse = (0..<7).map { Entry(day: $0, value: -1, night: -1, isLuteal: true) }
        let other = (7..<14).map { Entry(day: $0, value: 0, night: 0, isLuteal: false) }
        #expect(Age.cycleShift(history: worse + other) == 1)
        #expect(Age.cycleShift(history: Array(worse.dropFirst()) + other) == nil)
        let better = (0..<7).map { Entry(day: $0, value: 1, night: 1, isLuteal: true) }
        #expect(Age.cycleShift(history: better + other) == 0)
        // Without the label nothing moves.
        let unlabelled = Self.run(mornings.map { ($0.0, Inputs(rhrZ: $0.1.rhrZ)) })
        #expect(unlabelled.last?.score.value == -1)
    }

    @Test("Hysteresis (a lab variant; production has none): yesterday's child stays a child down to the hysteresis under the cut")
    func hysteresis() {
        var sticky = Age.Parameters.production
        sticky.hysteresis = 0.10
        #expect(Age.level(percentile: 0.70, previous: .child, parameters: sticky) == .child)
        #expect(Age.level(percentile: 0.70, previous: .middle, parameters: sticky) == .middle)
        #expect(Age.level(percentile: 0.64, previous: .child, parameters: sticky) == .middle)
        #expect(Age.level(percentile: 0.30, previous: .old, parameters: sticky) == .old)
        #expect(Age.level(percentile: 0.30, previous: nil, parameters: sticky) == .middle)
        #expect(Age.level(percentile: 0.70, previous: .child, parameters: .production) == .middle)
        #expect(Age.level(percentile: 0.75, previous: nil, parameters: .production) == .child)
        #expect(Age.level(percentile: 0.2499, previous: nil, parameters: .production) == .old)
        #expect(Age.level(percentile: 0.25, previous: nil, parameters: .production) == .middle)
    }

    @Test("The stand-out part names the line: the largest contribution in the level's direction")
    func reasons() {
        let score = Age.score(Inputs(hrvZ: -0.2, rhrZ: 0.2, sleepDurationZ: -2, sleepOnsetZ: 0.5, stepsZ: 1))
        #expect(Age.reason(for: .old, score: score) == .sleepLength)
        #expect(Age.reason(for: .child, score: score) == .movement)
        #expect(Age.reason(for: .middle, score: score) == .usual)
        let late = Age.score(Inputs(sleepDurationZ: 0, sleepOnsetZ: 3))
        #expect(Age.reason(for: .old, score: late) == .lateBedtime)
        #expect(Age.reason(for: .child, score: Age.score(Inputs(rhrZ: 1))) == .usual)
    }

    // MARK: - Mornings from engine outputs

    @Test("A night from an engine output: the baseline z's, the innovations, the night's own labels and the acute flags")
    func nightFromOutput() {
        func feature(_ innovation: Double?) -> FeatureDailyOutput {
            FeatureDailyOutput(level: 0, levelInterval: 0...0, deviationFromLevel: nil, standardizedInnovation: innovation, logPredictiveDensity: nil)
        }
        let output = DailyEngineOutput(
            cycleID: CycleID("c"), dayIndex: 40,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: [.luteal, .weekend],
            features: [.totalSleepTime: feature(-1.25), .sleepOnsetShift: feature(0.5), .steps: feature(2), .lnRMSSD: feature(0.1)],
            baselineZ: [.lnRMSSD: 0.75, .sleepRHR: -0.5, .respiratoryRate: 1.5, .skinTemp: 2],
            acute: .none, acuteIsYellow: true, cusumStatistic: 0, cusumIsRed: true, band: .within, longTermFindings: [],
            behaviorFindings: [], degradations: []
        )
        let night = Age.Night(output: output)
        #expect(night == Age.Night(
            day: 40, hrvZ: 0.75, rhrZ: -0.5, respiratoryZ: 1.5, sleepDurationZ: -1.25, sleepOnsetZ: 0.5, stepsZ: 2,
            labels: [.luteal, .weekend], acuteIsYellow: true, cusumIsRed: true
        ))
    }

    @Test("Mornings: one per day in day order, yesterday's steps from the previous day's night, the seven-night red window")
    func mornings() {
        let nights: [Age.Night] = [
            Age.Night(day: 10, rhrZ: 0, stepsZ: 1.0, cusumIsRed: true),
            Age.Night(day: 3, rhrZ: 1, stepsZ: 0.5),
            Age.Night(day: 11, rhrZ: 0, stepsZ: 2.0),
            Age.Night(day: 11, rhrZ: 9, stepsZ: 9),
            Age.Night(day: 16, rhrZ: 0),
            Age.Night(day: 17, rhrZ: 0, labels: [.travel], acuteIsYellow: true),
        ]
        let mornings = Age.mornings(nights)
        #expect(mornings.map(\.day) == [3, 10, 11, 16, 17])
        #expect(mornings.map(\.inputs.stepsZ) == [nil, nil, 1.0, nil, nil])
        #expect(mornings[2].inputs.rhrZ == 0, "a repeated day keeps its first night")
        #expect(mornings.map(\.inputs.recentRed) == [false, true, true, true, false])
        #expect(mornings[4].inputs.labels == [.travel] && mornings[4].inputs.acuteIsYellow)
    }

    // MARK: - Determinism and the look-back

    /// A person's synthetic mornings: heart, sleep and steps z's, LUTEAL weeks, some TRAINING nights, trips, an unwell night, red
    /// and yellow nights and missing readings, from a counter-based generator (deterministic on every platform).
    static func syntheticNights(days: Int, seed: UInt64) -> [Age.Night] {
        var state = seed
        func next() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z ^= z >> 31
            return Double(z >> 11) / Double(1 << 53)
        }
        func gaussian() -> Double { (next() + next() + next() + next() - 2) * 1.7 }
        return (0..<days).compactMap { day -> Age.Night? in
            if next() < 0.05 { return nil }   // no row that day
            var labels: Set<ContextLabel> = []
            if (day / 7) % 4 >= 2 { labels.insert(.luteal) }
            if next() < 0.08 { labels.insert(.training) }
            if next() < 0.03 { labels.insert(.travel) }
            if next() < 0.01 { labels.insert(.feelingUnwell) }
            let luteal = labels.contains(.luteal) ? 0.6 : 0
            return Age.Night(
                day: day, hrvZ: next() < 0.3 ? nil : gaussian() - luteal / 2, rhrZ: next() < 0.1 ? nil : gaussian() + luteal,
                respiratoryZ: next() < 0.2 ? nil : gaussian(), sleepDurationZ: next() < 0.1 ? nil : gaussian(),
                sleepOnsetZ: next() < 0.15 ? nil : gaussian(), stepsZ: next() < 0.1 ? nil : gaussian(), labels: labels,
                acuteIsYellow: next() < 0.02, cusumIsRed: next() < 0.01
            )
        }
    }

    @Test("Deterministic: the same mornings give the same outcomes; every level shows on a long synthetic history")
    func deterministic() {
        let mornings = Age.mornings(Self.syntheticNights(days: 400, seed: 20_261_110))
        let first = Age.outcomes(mornings)
        #expect(first == Age.outcomes(mornings))
        #expect(Set(first.map(\.level)) == Set(FigureAgeLevel.allCases))
        #expect(Set(first.map(\.basis)) == Set(Age.Basis.allCases))
        #expect(first.contains { $0.cycleShift != nil })
    }

    @Test("Today's outcome needs only the mornings of the last 119 days (production parameters)")
    func lookbackIsExact() throws {
        for seed: UInt64 in [1, 2, 3, 20_261_110] {
            let mornings = Age.mornings(Self.syntheticNights(days: 360, seed: seed))
            let full = Dictionary(Age.outcomes(mornings).map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
            var checked = 0
            for (index, morning) in mornings.enumerated() where morning.day >= 200 {
                let window = mornings[...index].filter { $0.day >= morning.day - Age.lookbackDays }
                #expect(Age.today(Array(window)) == full[morning.day], "seed \(seed), day \(morning.day)")
                checked += 1
            }
            #expect(checked > 100)
        }
    }
}
