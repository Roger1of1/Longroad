import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// Shared fixtures for the LP4 current-energy tests: `GoldenDay` times (+8 h, day 0 = 1 March 2026), its fixed-offset calendar.
enum EnergyFixtures {
    static let calendar = Calendar.deterministic(offset: GoldenDay.offset)

    /// Day 0 `hour`:`minute` (+8 h). Seconds are summed from whole hours and minutes, so boundary instants are exact.
    static func at(_ hour: Double, _ minute: Double = 0, day: Int = 0) -> Date {
        GoldenDay.day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600 + minute * 60)
    }

    /// An in-app answer (available when observed) unless `available` is given.
    static func report(_ value: Int, at observed: Date, available: Date? = nil, id: String? = nil, version: Int = 1) -> CurrentEnergyReport {
        CurrentEnergyReport(
            value: value, observedAt: observed, availableAt: available ?? observed, surface: "app",
            questionVersion: version, recordID: id ?? "feel.\(Int(observed.timeIntervalSince1970))"
        )
    }

    static func report(_ value: Int, at hour: Double, id: String? = nil, version: Int = 1) -> CurrentEnergyReport {
        report(value, at: at(hour), id: id, version: version)
    }

    /// The scene-day horizon after `now` with the fixture calendar.
    static func horizon(after now: Date) -> Date { SceneHorizon.after(now, calendar: calendar) }

    /// The policy at `now` with the horizon of `now`, no prediction, the given fallback.
    static func reading(
        _ reports: [CurrentEnergyReport], sleeps: [Date] = [], now: Date, predicted: [SpiritTransition] = [],
        fallback: CurrentEnergyPolicy.Fallback = .unknown
    ) -> SpiritReading {
        CurrentEnergyPolicy.reading(
            reports: reports, knownSleepStarts: sleeps, horizon: horizon(after: now), predicted: predicted, now: now, fallback: fallback
        )
    }
}

@Suite("LP4: current-energy policy (validity, corrections, fallback)")
struct CurrentEnergyPolicyTests {

    private typealias F = EnergyFixtures

    @Test("Band mapping LP4-D5: 1 drained, 2 low, 3 steady, 4–5 high; anything else none; vectors are the four existing ones")
    func bandMapping() {
        #expect(SpiritBand(energy: 1) == .drained)
        #expect(SpiritBand(energy: 2) == .low)
        #expect(SpiritBand(energy: 3) == .steady)
        #expect(SpiritBand(energy: 4) == .high)
        #expect(SpiritBand(energy: 5) == .high)
        #expect(SpiritBand(energy: 0) == nil && SpiritBand(energy: 6) == nil && SpiritBand(energy: -1) == nil)
        #expect(SpiritBand.high.spirit == SceneConstants.Scene.SpiritByTier.go)
        #expect(SpiritBand.steady.spirit == SceneConstants.Scene.SpiritByTier.steady)
        #expect(SpiritBand.low.spirit == SceneConstants.Scene.SpiritByTier.care)
        #expect(SpiritBand.drained.spirit == SceneConstants.Scene.SpiritByTier.recover)
        #expect(SpiritReading(source: .unknown, noReport: .notReported).spirit == SceneConstants.Scene.SpiritByTier.steady)
    }

    @Test("Constants: 3 h validity, 5 min correction window, question versions 1 and 2, horizon 04:00, fallback predicted (Roger, 30 Oct 2026)")
    func constants() {
        typealias C = SceneConstants.Scene.CurrentEnergy
        #expect(C.validity == 3 * 3_600)
        #expect(C.correctionWindow == 5 * 60)
        #expect(C.questionVersions == 1...2)
        #expect(C.drainedThetaOffset == 0.08)
        #expect(SceneConstants.Scene.horizonHour == 4)
        #expect(CurrentEnergyPolicy.fallback == .predicted)
    }

    // MARK: - Design §8 test 3: the policy table

    @Test("Boundaries: valid from observedAt (inclusive) to expiresAt (exclusive)")
    func boundaries() {
        let report = F.report(4, at: 9)
        let atObservation = F.reading([report], now: F.at(9))
        #expect(atObservation == SpiritReading(source: .reported, band: .high, value: 4, observedAt: F.at(9), expiresAt: F.at(12)))
        #expect(F.reading([report], now: F.at(12) - 1).source == .reported)
        #expect(F.reading([report], now: F.at(12)) == SpiritReading(source: .unknown, noReport: .expired, lastReportAt: F.at(9)))
    }

    @Test("Availability: a report is ignored before availableAt; a late arrival does not extend the 3 hours")
    func lateArrival() {
        // §6 row: energy 1 answered in the widget at 09:00, synced 09:40 → drained from 09:40 until 12:00.
        let late = F.report(1, at: F.at(9), available: F.at(9, 40))
        #expect(F.reading([late], now: F.at(9.5)) == SpiritReading(source: .unknown, noReport: .notReported))
        let shown = F.reading([late], now: F.at(9, 40))
        #expect(shown.source == .reported && shown.band == .drained && shown.value == 1)
        #expect(shown.observedAt == F.at(9) && shown.expiresAt == F.at(12))
        #expect(F.reading([late], now: F.at(12)).source == .unknown)
    }

    @Test("The second version of the question (D-UI-25: \"Very low\" to \"Very high\") has the first one's bands")
    func bothVersionsMap() {
        for value in 1...5 {
            let first = F.report(value, at: 9, version: 1)
            let second = F.report(value, at: 9, version: 2)
            #expect(first.band != nil && second.band == first.band, "\(value)")
            #expect(F.reading([second], now: F.at(10)) == F.reading([first], now: F.at(10)), "\(value)")
        }
    }

    @Test("Future-dated observedAt is ignored; out-of-range values and question versions the mapping does not know are rejected")
    func rejected() {
        let future = F.report(5, at: 11)
        #expect(F.reading([future], now: F.at(10)) == SpiritReading(source: .unknown, noReport: .notReported))
        for value in [0, 6, -3] {
            #expect(F.reading([F.report(value, at: 9)], now: F.at(10)).noReport == .notReported)
        }
        #expect(F.reading([F.report(4, at: 9, version: 3)], now: F.at(10)).noReport == .notReported)
        // A rejected report never hides or corrects a usable one.
        let usable = F.report(2, at: 9)
        let invalidLater = F.report(9, at: F.at(9, 2))
        #expect(F.reading([usable, invalidLater], now: F.at(10)).band == .low)
    }

    @Test("Recorded sleep cuts: a nap and a main sleep after the answer; a sleep before it or not yet recorded does not")
    func sleepCuts() {
        let report = F.report(4, at: 12)
        // §6 row: nap 13:00–13:30 recorded 13:40, next refresh 13:45 → expired, expiresAt cut to 13:00 after the fact.
        #expect(F.reading([report], now: F.at(12.5)).expiresAt == F.at(15), "nap not yet recorded: no cut")
        let afterNap = F.reading([report], sleeps: [F.at(13)], now: F.at(13.75))
        #expect(afterNap == SpiritReading(source: .unknown, noReport: .expired, lastReportAt: F.at(12)))
        #expect(CurrentEnergyPolicy.expiresAt(report, knownSleepStarts: [F.at(13)], horizon: nil) == F.at(13))
        // A recorded main sleep starting after the answer cuts it the same way.
        let evening = F.report(3, at: 20)
        #expect(CurrentEnergyPolicy.expiresAt(evening, knownSleepStarts: [F.at(22.5)], horizon: nil) == F.at(22.5))
        // Sleeps that started before (or exactly at) the answer do not cut; the earliest later start wins.
        let starts = [F.at(11), F.at(12), F.at(14), F.at(13.5)]
        #expect(CurrentEnergyPolicy.expiresAt(report, knownSleepStarts: starts, horizon: nil) == F.at(13.5))
        // §6 row: energy 4 at 21:30, main sleep 23:10–06:50 not recorded until waking → high until 00:30 (validity).
        let night = F.reading([F.report(4, at: 21.5)], now: F.at(23.5))
        #expect(night.source == .reported && night.expiresAt == F.at(24.5))
    }

    @Test("Horizon: a 02:30 answer ends at 04:00, not 05:30; a 22:30 answer stays valid after midnight; nil horizon = no cut")
    func horizonCut() {
        let late = F.report(3, at: 26.5)   // day 1, 02:30
        let reading = F.reading([late], now: F.at(26.75))
        #expect(reading.source == .reported && reading.band == .steady && reading.expiresAt == F.at(28))
        #expect(CurrentEnergyPolicy.expiresAt(late, knownSleepStarts: [], horizon: nil) == F.at(29.5))
        let evening = F.report(4, at: 22.5)
        let afterMidnight = F.reading([evening], now: F.at(24.5))
        #expect(afterMidnight.source == .reported && afterMidnight.expiresAt == F.at(25.5))
    }

    @Test("Newest wins; corrections within 5 minutes are dropped (inclusive); an older answer is not used when the newest expired")
    func newestAndCorrections() {
        let first = F.report(2, at: 9, id: "a")
        let second = F.report(5, at: 11, id: "b")
        #expect(F.reading([first, second], now: F.at(11.5)).band == .high)
        // Point in time, not slot overwrite: between 09:00 and 11:00 the 09:00 answer is the reading.
        #expect(F.reading([first, second], now: F.at(10)).band == .low)

        // 09:00 then 09:05 (exactly 5 min): the first is a correction and never shown again once the second exists.
        let typo = F.report(1, at: 9, id: "t1")
        let fix = F.report(4, at: F.at(9, 5), id: "t2")
        #expect(F.reading([typo, fix], now: F.at(9.5)).band == .high)
        #expect(CurrentEnergyPolicy.candidates([typo, fix], at: F.at(9.5)) == [fix])
        // 5 min 1 s apart: both kept, newest shown.
        let apart = F.report(4, at: F.at(9).addingTimeInterval(301), id: "t3")
        #expect(CurrentEnergyPolicy.candidates([typo, apart], at: F.at(9.5)) == [typo, apart])
        // Same instant: the larger record id is the newer one (tie-break).
        let tieA = F.report(1, at: 9, id: "feel.a")
        let tieB = F.report(5, at: 9, id: "feel.b")
        #expect(F.reading([tieB, tieA], now: F.at(9.1)).value == 5)
        // A chain of corrections keeps only the last.
        let chain = [F.report(1, at: 9, id: "c1"), F.report(2, at: F.at(9, 4), id: "c2"), F.report(3, at: F.at(9, 8), id: "c3")]
        #expect(CurrentEnergyPolicy.candidates(chain, at: F.at(10)).map(\.recordID) == ["c3"])
        // Before the correction is available the corrected answer is still shown.
        let pending = F.report(4, at: F.at(9, 3), available: F.at(9.5), id: "p")
        #expect(F.reading([typo, pending], now: F.at(9.25)).value == 1)
        #expect(F.reading([typo, pending], now: F.at(9.5)).value == 4)
    }

    @Test("Input order never matters (reports and sleeps permuted)")
    func orderIndependence() {
        let reports = [
            F.report(2, at: 8, id: "a"), F.report(4, at: 9.5, id: "b"), F.report(1, at: F.at(9, 33), id: "c"),
            F.report(3, at: 13, id: "d"), F.report(5, at: F.at(14.25), available: F.at(15), id: "e"),
        ]
        let sleeps = [F.at(13.5), F.at(10), F.at(16)]
        var seen: Set<SpiritReading> = []
        for now in stride(from: 7.0, through: 20.0, by: 0.25).map({ F.at($0) }) {
            seen.removeAll()
            for rotation in 0..<reports.count {
                let rotated = Array(reports[rotation...] + reports[..<rotation])
                for sleepOrder in [sleeps, sleeps.reversed()] {
                    seen.insert(F.reading(rotated, sleeps: sleepOrder, now: now))
                    seen.insert(F.reading(rotated.reversed(), sleeps: sleepOrder, now: now))
                }
            }
            #expect(seen.count == 1, "\(now)")
        }
    }

    // MARK: - Fallback (LP4-D10, 30 October 2026)

    @Test("No valid answer: predicted when a prediction exists (marked .predicted), unknown otherwise or under the .unknown switch")
    func fallback() {
        let predicted = [
            SpiritTransition(at: F.at(7), band: .high), SpiritTransition(at: F.at(12.75), band: .steady),
            SpiritTransition(at: F.at(20), band: .low),
        ]
        // No answer today → predicted, "not reported".
        let estimate = F.reading([], now: F.at(14), predicted: predicted, fallback: .predicted)
        #expect(estimate == SpiritReading(
            source: .predicted, band: .steady, observedAt: F.at(12.75), expiresAt: F.at(20), noReport: .notReported
        ))
        // The same under the one-line switch → unknown.
        #expect(F.reading([], now: F.at(14), predicted: predicted, fallback: .unknown)
            == SpiritReading(source: .unknown, noReport: .notReported))
        // An expired answer: predicted, remembering when the answer was given.
        let expired = F.reading([F.report(5, at: 9)], now: F.at(14), predicted: predicted, fallback: .predicted)
        #expect(expired.source == .predicted && expired.band == .steady)
        #expect(expired.noReport == .expired && expired.lastReportAt == F.at(9))
        // A fresh answer overrides the prediction.
        let fresh = F.reading([F.report(1, at: 13.5)], now: F.at(14), predicted: predicted, fallback: .predicted)
        #expect(fresh.source == .reported && fresh.band == .drained)
        // After the last change the band holds until the horizon; before the first point (before waking) there is no prediction.
        let evening = F.reading([], now: F.at(22), predicted: predicted, fallback: .predicted)
        #expect(evening.band == .low && evening.observedAt == F.at(20) && evening.expiresAt == F.at(28))
        #expect(F.reading([], now: F.at(6), predicted: predicted, fallback: .predicted).source == .unknown)
        // No forecast (empty timeline) → unknown even under .predicted.
        #expect(F.reading([], now: F.at(14), predicted: [], fallback: .predicted).source == .unknown)
        // The predicted change is cut by the horizon; with no horizon and no further change the band simply holds.
        let noHorizon = CurrentEnergyPolicy.reading(
            reports: [], knownSleepStarts: [], horizon: nil, predicted: predicted, now: F.at(22), fallback: .predicted
        )
        #expect(noHorizon.expiresAt == nil && noHorizon.band == .low)
    }

    @Test("Predicted timeline input is normalized: order, repeated bands and same-instant points do not change the reading")
    func predictedNormalization() {
        let clean = [SpiritTransition(at: F.at(7), band: .high), SpiritTransition(at: F.at(13), band: .steady)]
        let messy = [
            SpiritTransition(at: F.at(13), band: .steady), SpiritTransition(at: F.at(10), band: .high),
            SpiritTransition(at: F.at(7), band: .high), SpiritTransition(at: F.at(15), band: .steady),
        ]
        for hour in [8.0, 12.0, 14.0, 16.0] {
            #expect(
                F.reading([], now: F.at(hour), predicted: clean, fallback: .predicted)
                    == F.reading([], now: F.at(hour), predicted: messy, fallback: .predicted)
            )
        }
        #expect(CurrentEnergyPolicy.normalized(messy) == clean)
        let tied = [SpiritTransition(at: F.at(7), band: .low), SpiritTransition(at: F.at(7), band: .steady)]
        #expect(CurrentEnergyPolicy.normalized(tied) == CurrentEnergyPolicy.normalized(tied.reversed()))
    }
}

/// The design's §6 composition table as rows, under `.currentEnergy` (target behaviour; production still composes `.morningTier`).
@Suite("LP4: composition examples under the current-energy policy")
struct CurrentEnergyCompositionTests {

    private typealias F = EnergyFixtures

    private static func compose(
        facts: SettlementFacts = SceneFixtures.facts(), reports: [CurrentEnergyReport], sleeps: [Date] = [], now: Date,
        activity: ActivityRecognizerState? = nil, predicted: [SpiritTransition] = []
    ) -> (parameters: SceneParameters, reading: SpiritReading) {
        let inputs = SceneFixtures.inputs(
            facts: facts, activity: activity ?? SceneFixtures.sedentaryActivity(sinceMinutesAgo: 5), now: now,
            habitualBedtime: F.at(23), spiritPolicy: .currentEnergy, currentEnergy: reports, knownSleepStarts: sleeps,
            spiritHorizon: F.horizon(after: now), predictedSpirit: predicted
        )
        return (SceneComposer.compose(inputs), SceneComposer.spiritReading(inputs))
    }

    @Test("Recover morning, nap 13:30–14:00, energy 5 at 14:40: steep slope with high spirits until 17:40")
    func recoverMorningHighAfterNap() {
        let facts = SceneFixtures.facts(statusTier: .recover)
        let result = Self.compose(facts: facts, reports: [F.report(5, at: F.at(14, 40))], sleeps: [F.at(13.5)], now: F.at(15))
        #expect(result.parameters.slopeTier == .recover)
        #expect(result.parameters.spirit == SceneConstants.Scene.SpiritByTier.go)
        #expect(result.reading.expiresAt == F.at(17, 40))
        let later = Self.compose(facts: facts, reports: [F.report(5, at: F.at(14, 40))], sleeps: [F.at(13.5)], now: F.at(17.75))
        #expect(later.reading.noReport == .expired && later.parameters.slopeTier == .recover)
    }

    @Test("Go morning, no answer: flat slope; spirit predicted when the sky is drawn, else neutral (unknown)")
    func goMorningNoAnswer() {
        let facts = SceneFixtures.facts(statusTier: .go)
        let predicted = [SpiritTransition(at: F.at(7), band: .high), SpiritTransition(at: F.at(9.5), band: .steady)]
        let estimated = Self.compose(facts: facts, reports: [], now: F.at(10), predicted: predicted)
        #expect(estimated.parameters.slopeTier == .go)
        #expect(estimated.reading.source == .predicted && estimated.reading.band == .steady)
        let unknown = Self.compose(facts: facts, reports: [], now: F.at(10))
        #expect(unknown.reading == SpiritReading(source: .unknown, noReport: .notReported))
        #expect(unknown.parameters.spirit == SceneConstants.Scene.SpiritByTier.steady)
        // No sleep record: the sky is blank, so no prediction either (the same gate).
        let noSleep = Self.compose(facts: SceneFixtures.facts(statusTier: .go, hasSleepRecord: false), reports: [], now: F.at(10), predicted: predicted)
        #expect(noSleep.reading.source == .unknown && noSleep.parameters.weather == nil)
    }

    @Test("Provisional settlement, energy 2 at 07:50: dashed gentle slope, low spirits until 10:50; travel day: as reported")
    func provisionalAndTravel() {
        let provisional = Self.compose(
            facts: SceneFixtures.facts(statusTier: .go, isProvisional: true), reports: [F.report(2, at: F.at(7, 50))], now: F.at(8)
        )
        #expect(provisional.parameters.slopeTier == .steady && provisional.parameters.sketch.contains(.dashedGround))
        #expect(provisional.parameters.spirit == SceneConstants.Scene.SpiritByTier.care)
        #expect(provisional.reading.expiresAt == F.at(10, 50))
        let travel = Self.compose(facts: SceneFixtures.facts(statusTier: .care, isTravel: true), reports: [F.report(5, at: 9)], now: F.at(10))
        #expect(travel.parameters.slopeTier == .steady && travel.parameters.sketch.contains(.dashedGround))
        #expect(travel.parameters.spirit == SceneConstants.Scene.SpiritByTier.go)
    }

    @Test("Likely / acute-red morning (Recover), energy 5 at 10:00: high until 13:00 and a seated figure still rests (LP4-D9, D14)")
    func acuteMorning() {
        let result = Self.compose(
            facts: SceneFixtures.facts(statusTier: .recover), reports: [F.report(5, at: 10)], now: F.at(10.5),
            activity: SceneFixtures.sedentaryActivity(sinceMinutesAgo: 20)
        )
        #expect(result.parameters.slopeTier == .recover)
        #expect(result.parameters.spirit == SceneConstants.Scene.SpiritByTier.go)
        #expect(result.parameters.posture == .resting)
        #expect(result.reading.expiresAt == F.at(13))
    }

    @Test("Independence matrix (design §8 test 2): slope from the tier only, spirit from the reading only")
    func independenceMatrix() {
        let tiers: [StatusTier?] = [.go, .steady, .care, .recover, nil]
        let readings: [(reports: [CurrentEnergyReport], now: Date, band: SpiritBand?)] = [
            ([F.report(5, at: 9)], F.at(10), .high), ([F.report(3, at: 9)], F.at(10), .steady),
            ([F.report(2, at: 9)], F.at(10), .low), ([F.report(1, at: 9)], F.at(10), .drained),
            ([F.report(5, at: 9)], F.at(13), nil), ([], F.at(10), nil),
        ]
        for tier in tiers {
            for row in readings {
                let result = Self.compose(facts: SceneFixtures.facts(statusTier: tier), reports: row.reports, now: row.now)
                #expect(result.parameters.slopeTier == SlopeTier(tier: tier))
                #expect(result.parameters.spirit == (row.band ?? .steady).spirit)
                #expect(result.reading.band == row.band)
            }
        }
    }
}
