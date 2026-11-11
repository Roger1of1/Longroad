import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// The two lab-only parameters of `DailyFigureAge` for the picture-combinations preregistration (a draft,
/// `docs/plans/2026-11-10-picture-combinations-preregistration.md`): part B's heart reference (`heartReferenceWeight`) and part C's
/// scored strain day (`strainDayScored`). Production leaves both off, and its outcomes are those of rule A (the goldens of
/// `DailyFigureAgeTests` and `FigureAgeShadowTests` are unchanged); here, hand-made mornings only.
@Suite("Daily figure age: the preregistration's heart reference and scored strain day (lab-only parameters)")
struct DailyFigureAgeVariantTests {

    typealias Age = DailyFigureAge
    typealias Inputs = DailyFigureAge.Inputs
    typealias C = InsightsConstants.FigureAge

    static func run(_ mornings: [(Int, Inputs)], parameters: Age.Parameters) -> [Age.Outcome] {
        Age.outcomes(mornings.map { Age.Morning(day: $0.0, inputs: $0.1) }, parameters: parameters)
    }

    static func with(_ change: (inout Age.Parameters) -> Void) -> Age.Parameters {
        var parameters = Age.Parameters.production
        change(&parameters)
        return parameters
    }

    /// 40 ordinary mornings whose scores spread evenly (the sleep innovation steps through −1…+1), then `tail`.
    static func history(_ tail: [(Int, Inputs)] = []) -> [(Int, Inputs)] {
        let ordinary = (0..<40).map { day in
            (day, Inputs(rhrZ: 0, sleepDurationZ: -1 + 2 * Double((day * 7) % 40) / 39))
        }
        return ordinary + tail
    }

    @Test("Production leaves both parameters off; the defaults of the initializer are production's")
    func productionIsOff() {
        let production = Age.Parameters.production
        #expect(production.heartReferenceWeight == 0 && !production.strainDayScored)
        #expect((C.recentReferenceNights, C.recentReferenceMinimum) == (7, 4))
        let rebuilt = Age.Parameters(
            nightWeight: C.nightWeight, sleepWeight: C.sleepWeight, movementWeight: C.movementWeight,
            oldBelowShare: C.oldBelowShare, childFromShare: C.childFromShare, usesHistory: true, hysteresis: 0,
            cycleAdjusted: true, strainOverride: true
        )
        #expect(rebuilt == production)
    }

    // MARK: - Part B

    @Test("The heart reference: each z minus w × its mean over the previous seven days' reference nights (≥ 4, else no reading)")
    func heartReference() throws {
        let nights = (0..<7).map { Age.ReferenceNight(day: $0, inputs: Inputs(hrvZ: 1, rhrZ: Double($0), respiratoryZ: nil)) }
        let today = Inputs(hrvZ: 2, rhrZ: 4, respiratoryZ: 1)
        let full = Age.referenced(today, against: nights, weight: 1)
        #expect(try #require(full.hrvZ) == 1)          // 2 − 1
        #expect(try #require(full.rhrZ) == 1)          // 4 − mean(0…6) = 4 − 3
        #expect(full.respiratoryZ == nil)              // no reference nights for breathing
        let half = Age.referenced(today, against: nights, weight: 0.5)
        #expect(try #require(half.hrvZ) == 1.5 && (try #require(half.rhrZ)) == 2.5)
        let few = Age.referenced(today, against: Array(nights.prefix(3)), weight: 1)
        #expect(few.hrvZ == nil && few.rhrZ == nil)
        // Reference nights: not acute yellow, no label of the engine's baseline exclusions.
        #expect(Age.ReferenceNight.counts(Inputs(labels: [.training, .luteal])))
        #expect(!Age.ReferenceNight.counts(Inputs(acuteIsYellow: true)))
        #expect(!Age.ReferenceNight.counts(Inputs(labels: [.travel])) && !Age.ReferenceNight.counts(Inputs(labels: [.exogenous])))
    }

    @Test("Weight 1: a night as good as the last seven reads as usual; the window is the previous seven calendar days")
    func lastSevenNights() throws {
        // Eight nights of HRV z +1, then night 8 at +1 (as good as the week) and night 20 at +1 after a gap.
        var mornings = (0..<9).map { ($0, Inputs(hrvZ: 1, sleepDurationZ: 0)) }
        mornings.append((20, Inputs(hrvZ: 1, sleepDurationZ: 0)))
        let lastSeven = Self.run(mornings, parameters: Self.with { $0.heartReferenceWeight = 1 })
        let production = Self.run(mornings, parameters: .production)
        let byDay = Dictionary(uniqueKeysWithValues: lastSeven.map { ($0.day, $0) })
        // Production reads +1 as a good night; against the last seven it is ordinary (night part 0).
        #expect(try #require(production.first { $0.day == 8 }?.score.night) > 0)
        #expect(try #require(byDay[8]?.score.night) == 0)
        // The first four mornings have fewer than four reference nights: no night part.
        #expect(byDay[3]?.score.night == nil && byDay[4]?.score.night != nil)
        // After the gap, no reference night falls in days 13–19: no night part.
        #expect(byDay[20]?.score.night == nil)
    }

    @Test("Weight 0 reads nothing back: outcomes equal production's bit for bit on a mixed history")
    func weightZeroIsProduction() {
        let mornings = Self.history([
            (40, Inputs(hrvZ: -1.5, rhrZ: 1, sleepDurationZ: 0.3, labels: [.training])),
            (41, Inputs(hrvZ: 0.7, rhrZ: -0.2, respiratoryZ: 1.2, sleepOnsetZ: 1, acuteIsYellow: true)),
            (42, Inputs(hrvZ: 0.2, sleepDurationZ: -0.4, labels: [.travel])),
        ])
        #expect(Self.run(mornings, parameters: Self.with { $0.heartReferenceWeight = 0 }) == Self.run(mornings, parameters: .production))
    }

    // MARK: - Part C

    @Test("A scored strain morning: ranked by its score, never a child, kept out of the history; other mornings as production")
    func strainDayScored() throws {
        let scored = Self.with { $0.strainDayScored = true }
        let mornings = Self.history([
            (40, Inputs(rhrZ: 0, sleepDurationZ: 1.5, acuteIsYellow: true)),   // the best score: would be a child's day
            (41, Inputs(rhrZ: 0, sleepDurationZ: -2, recentRed: true)),        // the worst: old
            (42, Inputs(rhrZ: 0, sleepDurationZ: 0, recentRed: true)),         // the middle of the history: middle
            (43, Inputs(rhrZ: 0, sleepDurationZ: 1.5)),                        // an ordinary morning
        ])
        let outcomes = Self.run(mornings, parameters: scored)
        let production = Self.run(mornings, parameters: .production)
        let byDay = Dictionary(uniqueKeysWithValues: outcomes.map { ($0.day, $0) })
        #expect(byDay[40]?.level == .middle && byDay[40]?.reason == .strain && byDay[40]?.basis == .history)
        #expect(byDay[41]?.level == .old && byDay[42]?.level == .middle)
        // Production forces all three old.
        #expect(production.filter { (40...42).contains($0.day) }.allSatisfy { $0.level == .old && $0.basis == .override })
        // Strain mornings stay out of the history: the next morning sees the same history and the same outcome as production.
        #expect(byDay[43] == production.first { $0.day == 43 })
        #expect(byDay[43]?.level == .child)
        // Every non-strain morning is production's.
        #expect(outcomes.filter { !(40...42).contains($0.day) } == production.filter { !(40...42).contains($0.day) })
    }

    @Test("A scored strain morning keeps the other overrides, and stays old without a score; it needs the strain override")
    func strainDayScoredEdges() throws {
        let scored = Self.with { $0.strainDayScored = true }
        let mornings = Self.history([
            (40, Inputs(rhrZ: 0, sleepDurationZ: 1.5, labels: [.feelingUnwell], acuteIsYellow: true)),
            (41, Inputs(rhrZ: 0, sleepDurationZ: 1.5, labels: [.travel], recentRed: true)),
            (42, Inputs(stepsZ: 1, acuteIsYellow: true)),
        ])
        let byDay = Dictionary(uniqueKeysWithValues: Self.run(mornings, parameters: scored).map { ($0.day, $0) })
        #expect(byDay[40]?.level == .old && byDay[40]?.reason == .unwell)
        #expect(byDay[41]?.level == .middle && byDay[41]?.reason == .travel)
        #expect(byDay[42]?.level == .old && byDay[42]?.reason == .strain && byDay[42]?.basis == .override)
        // Without the strain override the parameter has nothing to act on: variant G's outcomes.
        let withoutOverride = Self.with { $0.strainOverride = false }
        var both = withoutOverride
        both.strainDayScored = true
        #expect(Self.run(mornings, parameters: both) == Self.run(mornings, parameters: withoutOverride))
    }

    @Test("Before 21 days of history a scored strain morning takes the fixed cut, still never a child")
    func strainDayScoredFallback() {
        let scored = Self.with { $0.strainDayScored = true }
        let outcomes = Self.run([(0, Inputs(rhrZ: -2, sleepDurationZ: 1.5, acuteIsYellow: true))], parameters: scored)
        #expect(outcomes.count == 1 && outcomes[0].level == .middle && outcomes[0].basis == .fallback)
    }
}
