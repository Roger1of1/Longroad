import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// CY-1 in shadow (`TemperatureOvulationShadow`, design note `docs/plans/2026-11-02-cy1-temperature-ovulation-shadow.md`): the
/// step and its four tests on hand-built nights, the acceptance window for short and long cycles, the fever guard, missing
/// nights, the amplitude and its near-zero fall-back, and the cycle-level comparison with the calendar labels on synthetic rows.
@Suite("CY-1 in shadow: the temperature-anchored ovulation detector and the cycle RHR amplitude")
struct TemperatureOvulationShadowTests {

    typealias Shadow = TemperatureOvulationShadow
    typealias Night = TemperatureOvulationShadow.Night

    /// A fixed ±0.04 °C pattern, so that no two nights tie by accident.
    private static let jitter: [Double] = [0, 0.03, -0.02, 0.01, -0.04, 0.02, -0.01]

    /// One cycle of `length` nights at 33.0 °C and 55 bpm (plus the jitter on the temperature): from `shiftDay` on, + `shift` °C
    /// and + `rhrLift` bpm; `overrides` set a night's temperature and RHR; `missing` nights are left out.
    private static func cycle(
        length: Int = 28, shiftDay: Int? = 14, shift: Double = 0.3, rhrLift: Double = 1, jittered: Bool = true,
        overrides: [Int: (temperature: Double, rhr: Double)] = [:], missing: Set<Int> = []
    ) -> [Night] {
        (0..<length).compactMap { day in
            guard !missing.contains(day) else { return nil }
            if let override = overrides[day] {
                return Night(day: day, temperature: override.temperature, sleepRHR: override.rhr)
            }
            let high = shiftDay.map { day >= $0 } ?? false
            let temperature = 33.0 + (jittered ? jitter[day % jitter.count] : 0) + (high ? shift : 0)
            return Night(day: day, temperature: temperature, sleepRHR: 55 + (high ? rhrLift : 0))
        }
    }

    // MARK: - The step

    @Test("A sustained +0.3 °C step from day 14 (cycle day 15) is found there, confirmed on day 16, in the window of cycle days 8–25")
    func stepIsFoundAtTheShiftNight() throws {
        let detection = Shadow.detect(nights: Self.cycle(), length: 28, expectedLength: 28)
        #expect(detection.window == 7...24)
        let shift = try #require(detection.shift)
        #expect(shift.day == 14)
        #expect(shift.confirmationDay == 16)
        #expect(abs(shift.step - 0.3) < 0.06)
        #expect(abs(shift.rhrRise - 1) < 1e-12)
        #expect(detection.steps == 1)
        #expect(detection.feverRejected == 0 && detection.unguarded == 0)
    }

    @Test("The threshold: a step of exactly 0.2 °C passes, 0.19 °C does not")
    func thresholdIsInclusive() {
        let exact = Shadow.detect(nights: Self.cycle(shift: 0.2, jittered: false), length: 28, expectedLength: 28)
        #expect(exact.shift?.day == 14)
        let below = Shadow.detect(nights: Self.cycle(shift: 0.19, jittered: false), length: 28, expectedLength: 28)
        #expect(below.verdict == .noShift)
        #expect(below.candidates > 0)
    }

    @Test("Two high nights are not a step; three high nights followed by low ones do not hold until the next period")
    func shortBumpsAreNotSteps() {
        var twoNights: [Int: (temperature: Double, rhr: Double)] = [:]
        for day in 14...15 { twoNights[day] = (33.4, 55) }
        #expect(Shadow.detect(nights: Self.cycle(shiftDay: nil, overrides: twoNights), length: 28, expectedLength: 28).verdict == .noShift)
        var threeNights = twoNights
        threeNights[16] = (33.4, 55)
        let bump = Shadow.detect(nights: Self.cycle(shiftDay: nil, overrides: threeNights), length: 28, expectedLength: 28)
        #expect(bump.verdict == .noShift)
        #expect(bump.steps == 0)
    }

    @Test("The step must start the high run: a rise before the window is not accepted at the window's first night")
    func riseBeforeTheWindowIsRejected() {
        // High from day 4 (cycle day 5); the window opens on day 7, whose previous night is already high.
        let early = Shadow.detect(nights: Self.cycle(shiftDay: 4), length: 28, expectedLength: 28)
        #expect(early.verdict == .noShift)
        // High only from day 25 (cycle day 26), after the window closes on day 24.
        let late = Shadow.detect(nights: Self.cycle(shiftDay: 25), length: 28, expectedLength: 28)
        #expect(late.verdict == .noShift)
    }

    @Test("Of two steps the larger wins; on a tie the earlier")
    func largestStepThenEarliest() throws {
        // High 10–13, low 14–15, high again from 16 with the same values: a tie, so the earlier step.
        var dip: [Int: (temperature: Double, rhr: Double)] = [:]
        for day in 10..<28 where !(14...15).contains(day) { dip[day] = (33.3, 55) }
        let tie = Shadow.detect(nights: Self.cycle(shiftDay: nil, jittered: false, overrides: dip), length: 28, expectedLength: 28)
        #expect(try #require(tie.shift).day == 10)
        #expect(tie.steps == 2)
        // The second rise is larger: it wins.
        var larger = dip
        for day in 16..<28 { larger[day] = (33.5, 55) }
        let later = Shadow.detect(nights: Self.cycle(shiftDay: nil, jittered: false, overrides: larger), length: 28, expectedLength: 28)
        #expect(try #require(later.shift).day == 16)
    }

    // MARK: - The window: short and long cycles

    @Test("The window scales with the expected length: cycle days 8–25 of 28, 6–20 of 22, 6–19 of 21, 11–36 of 40, 13–40 of 45")
    func windowScales() {
        #expect(Shadow.window(expectedLength: 28) == 7...24)
        #expect(Shadow.window(expectedLength: 22) == 5...19)
        #expect(Shadow.window(expectedLength: 21) == 5...18)
        #expect(Shadow.window(expectedLength: 40) == 10...35)
        #expect(Shadow.window(expectedLength: 45) == 12...39)
        #expect(Shadow.window(expectedLength: 0) == nil)
    }

    @Test("A 22-day cycle that ovulates early: found from cycle day 6 with its own length, missed with a 28-day expectation")
    func shortCycle() throws {
        let nights = Self.cycle(length: 22, shiftDay: 5)
        let own = Shadow.detect(nights: nights, length: 22, expectedLength: 22)
        #expect(try #require(own.shift).day == 5)
        #expect(Shadow.detect(nights: nights, length: 22, expectedLength: 28).verdict == .noShift)
    }

    @Test("A 40-day cycle with a 14-night luteal phase: found on cycle day 27 with its own length, missed with a 28-day expectation")
    func longCycle() throws {
        let nights = Self.cycle(length: 40, shiftDay: 26)
        let own = Shadow.detect(nights: nights, length: 40, expectedLength: 40)
        #expect(try #require(own.shift).day == 26)
        #expect(Shadow.detect(nights: nights, length: 40, expectedLength: 28).verdict == .noShift)
    }

    @Test("Without an expected length the cycle is not judged")
    func noExpectedLength() {
        let detection = Shadow.detect(nights: Self.cycle(), length: 28, expectedLength: nil)
        #expect(detection.verdict == .notJudged(.noExpectedLength))
        #expect(detection.window == nil)
    }

    // MARK: - The fever guard

    @Test("A fever at the shift (+0.6 °C, +6 bpm) is rejected: no shift, the calendar label stays")
    func feverAtTheShiftIsRejected() {
        var fever: [Int: (temperature: Double, rhr: Double)] = [:]
        for day in 14...17 { fever[day] = (33.9, 62) }
        let detection = Shadow.detect(nights: Self.cycle(overrides: fever), length: 28, expectedLength: 28)
        #expect(detection.verdict == .noShift)
        #expect(detection.feverRejected == 1)
    }

    @Test("A follicular fever before a real shift: the guard rejects the fever's step and the shift is still found")
    func feverBeforeTheShiftKeepsTheShift() throws {
        var fever: [Int: (temperature: Double, rhr: Double)] = [:]
        for day in 8...11 { fever[day] = (33.6, 61) }
        let detection = Shadow.detect(nights: Self.cycle(shiftDay: 15, overrides: fever), length: 28, expectedLength: 28)
        #expect(try #require(detection.shift).day == 15)
        #expect(detection.feverRejected == 1)
        #expect(detection.steps == 2)
    }

    @Test("The guard's bound: an RHR rise of 2.73 bpm passes, 2.74 bpm is a fever")
    func guardBound() {
        let atBound = Shadow.detect(nights: Self.cycle(rhrLift: 2.73), length: 28, expectedLength: 28)
        #expect(atBound.shift?.day == 14)
        let above = Shadow.detect(nights: Self.cycle(rhrLift: 2.74), length: 28, expectedLength: 28)
        #expect(above.verdict == .noShift)
        #expect(above.feverRejected == 1)
    }

    @Test("The guard reads the cluster around the step: high RHR on the two nights before it rejects a step whose confirming nights alone would pass")
    func guardReadsTheLeadNights() {
        var overrides: [Int: (temperature: Double, rhr: Double)] = [:]
        overrides[12] = (33.0, 62)
        overrides[13] = (33.0, 62)
        overrides[14] = (33.3, 62)
        let detection = Shadow.detect(nights: Self.cycle(overrides: overrides), length: 28, expectedLength: 28)
        // The confirming nights 14–16 hold 62, 56, 56 (median 56, +1 bpm); nights 12–14 hold 62 (+7 bpm).
        #expect(detection.verdict == .noShift)
        #expect(detection.feverRejected == 1)
    }

    @Test("The guard's bound: the population's 2.73 bpm, the person's established amplitude when larger, never above 4 bpm")
    func personalGuardBound() {
        func cycles(_ amplitude: Double, count: Int = 3) -> [Shadow.CycleRHR] {
            (0..<count).map { _ in Self.rhrCycle(amplitude: amplitude) }
        }
        #expect(Shadow.guardBound(before: []) == 2.73)
        #expect(Shadow.guardBound(before: cycles(3.5, count: 2)) == 2.73, "not established")
        #expect(Shadow.guardBound(before: cycles(3.5)) == 3.5)
        #expect(Shadow.guardBound(before: cycles(5)) == 4)
        #expect(Shadow.guardBound(before: cycles(1)) == 2.73)
        // A woman whose luteal RHR rises 3.2 bpm: a fever at the population's bound, luteal at her own 3.5 bpm.
        #expect(Shadow.detect(nights: Self.cycle(rhrLift: 3.2), length: 28, expectedLength: 28).verdict == .noShift)
        #expect(Shadow.detect(nights: Self.cycle(rhrLift: 3.2), length: 28, expectedLength: 28, guardBound: 3.5).shift?.day == 14)
    }

    @Test("A step whose nights carry too little RHR is rejected, not accepted unguarded")
    func unguardedStepIsRejected() {
        let nights = Self.cycle().map { night in
            night.day >= 14 && night.day <= 15 ? Night(day: night.day, temperature: night.temperature, sleepRHR: nil) : night
        }
        let detection = Shadow.detect(nights: nights, length: 28, expectedLength: 28)
        #expect(detection.verdict == .noShift)
        #expect(detection.unguarded == 1)
    }

    // MARK: - Missing nights

    @Test("Missing nights: one gap among the confirming nights is tolerated, two are not; a missing shift night moves it a day")
    func missingNights() throws {
        let oneGap = Shadow.detect(nights: Self.cycle(missing: [15]), length: 28, expectedLength: 28)
        let shift = try #require(oneGap.shift)
        #expect(shift.day == 14 && shift.confirmationDay == 17)
        #expect(Shadow.detect(nights: Self.cycle(missing: [15, 16]), length: 28, expectedLength: 28).verdict == .noShift)
        #expect(try #require(Shadow.detect(nights: Self.cycle(missing: [14]), length: 28, expectedLength: 28).shift).day == 15)
    }

    @Test("Too few temperature nights, or none around the window: not judged")
    func sparseCycles() {
        let six = Self.cycle().filter { $0.day % 5 == 0 }
        #expect(Shadow.detect(nights: six, length: 28, expectedLength: 28).verdict == .notJudged(.tooFewTemperatureNights))
        let outside = Self.cycle().filter { $0.day <= 5 || $0.day >= 26 }
        #expect(Shadow.detect(nights: outside, length: 28, expectedLength: 28).verdict == .notJudged(.noCandidate))
        let withoutTemperature = Self.cycle().map { Night(day: $0.day, temperature: nil, sleepRHR: $0.sleepRHR) }
        #expect(Shadow.detect(nights: withoutTemperature, length: 28, expectedLength: 28).verdict
            == .notJudged(.tooFewTemperatureNights))
    }

    @Test("Input order and nights outside the cycle do not matter; of two nights on one day the first counts")
    func orderAndBounds() {
        let nights = Self.cycle()
        let base = Shadow.detect(nights: nights, length: 28, expectedLength: 28)
        let shuffled = nights.enumerated().sorted { ($0.offset * 7) % 28 < ($1.offset * 7) % 28 }.map(\.element)
        #expect(Shadow.detect(nights: shuffled, length: 28, expectedLength: 28) == base)
        let extra = nights + [Night(day: -1, temperature: 40, sleepRHR: 90), Night(day: 28, temperature: 40, sleepRHR: 90)]
        #expect(Shadow.detect(nights: extra, length: 28, expectedLength: 28) == base)
        let duplicated = nights + [Night(day: 14, temperature: 30, sleepRHR: 50)]
        #expect(Shadow.detect(nights: duplicated, length: 28, expectedLength: 28) == base)
    }

    // MARK: - The amplitude and the fall-back

    /// A cycle's RHR: 54 bpm on cycle days 3–7, 54 + `amplitude` on the last five nights, halfway between otherwise.
    private static func rhrCycle(length: Int = 28, amplitude: Double = 3, missing: Set<Int> = []) -> Shadow.CycleRHR {
        let nights = (0..<length).compactMap { day -> Night? in
            guard !missing.contains(day) else { return nil }
            let rhr: Double
            if (2...6).contains(day) {
                rhr = 54
            } else if day >= length - 5 {
                rhr = 54 + amplitude
            } else {
                rhr = 54 + amplitude / 2
            }
            return Night(day: day, temperature: nil, sleepRHR: rhr)
        }
        return Shadow.CycleRHR(length: length, nights: nights)
    }

    @Test("Amplitude: late-luteal median minus early-follicular median, per cycle and pooled; three cycles establish it")
    func amplitudeOfACurve() throws {
        #expect(try #require(Self.rhrCycle().amplitude) == 3)
        let two = Shadow.amplitude([Self.rhrCycle(), Self.rhrCycle(length: 32, amplitude: 2)])
        #expect(two.state == .notEstablished)
        #expect(two.recent == nil)
        #expect(two.cyclesUsed == 2)
        let three = Shadow.amplitude([Self.rhrCycle(), Self.rhrCycle(length: 32, amplitude: 2), Self.rhrCycle(amplitude: 2.5)])
        #expect(three.state == .offset)
        #expect(three.cyclesUsed == 3)
        #expect(try #require(three.estimate) == 2.5)
    }

    @Test("Near zero for three cycles falls back to no offset; an older cycle with a swing does not prevent it")
    func nearZeroFallsBack() {
        let flat = (0..<3).map { _ in Self.rhrCycle(amplitude: 0.5) }
        let fallsBack = Shadow.amplitude(flat)
        #expect(fallsBack.state == .noOffset)
        #expect(fallsBack.recent == 0.5)
        #expect(Shadow.amplitude([Self.rhrCycle(amplitude: 4)] + flat).state == .noOffset)
        // The most recent three are 0.5, 3 and 3 bpm: pooled, the two larger cycles carry both medians (3 bpm), not near zero.
        let mixed = Shadow.amplitude([Self.rhrCycle(amplitude: 0.5), Self.rhrCycle(amplitude: 0.5), Self.rhrCycle(), Self.rhrCycle()])
        #expect(mixed.state == .offset)
        // Exactly at the line is not near zero.
        #expect(Shadow.amplitude((0..<3).map { _ in Self.rhrCycle(amplitude: 1) }).state == .offset)
    }

    @Test("A cycle with fewer than three nights in a bin has no amplitude and is skipped; the estimate pools the six most recent")
    func thinCyclesAreSkipped() {
        let thin = Self.rhrCycle(missing: [2, 3, 4])
        #expect(thin.amplitude == nil)
        let amplitude = Shadow.amplitude([thin, Self.rhrCycle(), Self.rhrCycle()])
        #expect(amplitude.cyclesUsed == 2)
        #expect(amplitude.state == .notEstablished)
        let many = Shadow.amplitude((0..<8).map { Self.rhrCycle(amplitude: Double($0)) })
        #expect(many.cyclesUsed == 6)
    }

    @Test("The days-since-menses curve: pooled centred medians in four-night bins, the last open")
    func curveBins() throws {
        let amplitude = Shadow.amplitude([Self.rhrCycle(), Self.rhrCycle(), Self.rhrCycle()])
        // Each cycle's median is 55.5: days 1–4 hold 55.5, 55.5, 54, 54 → median −0.75; days 5–8 hold 54, 54, 54, 55.5 → −1.5;
        // days 25–28 are the peak (57) → +1.5.
        let first = try #require(amplitude.curve.first)
        #expect(first.firstCycleDay == 1 && first.lastCycleDay == 4 && first.nights == 12)
        #expect(first.median == -0.75)
        #expect(amplitude.curve[1].median == -1.5)
        let last = try #require(amplitude.curve.last)
        #expect(last.firstCycleDay == 25 && last.lastCycleDay == 28 && last.median == 1.5)
        let long = Shadow.amplitude([Self.rhrCycle(length: 35), Self.rhrCycle(length: 35), Self.rhrCycle(length: 35)])
        #expect(long.curve.last?.firstCycleDay == 29 && long.curve.last?.lastCycleDay == nil)
    }

    // MARK: - Cycles of stored rows

    /// Seven 28-night cycles from row 3: the true luteal phase is the 13 nights before each next start (cycle days 16–28), with
    /// +0.5 °C and +1 bpm; production's LUTEAL labels follow the legacy calendar (`MenstrualAnchor`: the second half, from cycle day
    /// 15).
    private static func storedCycles(days: Int = 200) -> (rows: [FeatureRow], model: CycleModel) {
        let fixture = MenstrualFixtures.cycles(days: days, rhrLift: 1, skinLift: 0.5, labelled: false)
        let anchor = fixture.model.legacyAnchor
        let rows = fixture.rows.map { row in
            anchor.isLuteal(at: CycleModel.nightDate(of: row)) ? row.adding(labels: [.luteal]) : row
        }
        return (rows, fixture.model)
    }

    @Test("Stored cycles: each completed cycle's shift is on cycle day 16, a day after production's calendar; one label flips")
    func cyclesAgainstTheCalendar() throws {
        let (rows, model) = Self.storedCycles()
        let analysis = Shadow.analyze(rows: rows, cycle: model)
        #expect(analysis.cycles.count == 7)
        for (index, cycle) in analysis.cycles.enumerated() {
            #expect(cycle.length == 28 && cycle.expectedLength == 28)
            #expect(cycle.rows.count == 28 && cycle.scoredNights == 28 && cycle.temperatureNights == 28)
            #expect(cycle.detection.shift?.day == 15, "cycle \(index)")
            #expect(cycle.productionLutealStart == 14)
            #expect(cycle.productionDisagreement == 1)
            #expect(cycle.production == Shadow.LabelComparison(calendarLuteal: 14, temperatureLuteal: 13, removed: 1, added: 0))
            // The anchored rule needs three logged cycles: unknown in the first three, then the same 13 nights.
            if index < 3 {
                #expect(cycle.anchoredLutealStart == nil)
                #expect(cycle.anchored?.added == 13)
            } else {
                #expect(cycle.anchoredLutealStart == 15)
                #expect(cycle.anchoredDisagreement == 0)
                #expect(cycle.anchored?.flipped == 0)
            }
        }
        // The fixture's RHR has no cycle swing beyond the +1 bpm luteal lift: every cycle has an amplitude, the six most recent
        // pool.
        #expect(analysis.amplitude.cyclesUsed == 6)
        #expect(analysis.amplitude.state != .notEstablished)
    }

    @Test("The counterfactual rows: LUTEAL on cycle days 16–28 of every cycle with a shift, every other field and row unchanged")
    func relabelledRows() {
        let (rows, model) = Self.storedCycles()
        let analysis = Shadow.analyze(rows: rows, cycle: model)
        let relabelled = Shadow.relabelled(rows, analysis: analysis)
        #expect(relabelled.count == rows.count)
        for index in rows.indices {
            let inCycle = analysis.cycles.first { $0.rows.contains(index) }
            let expected: Bool
            if let inCycle {
                let day = CycleModel.days(from: inCycle.start, to: CycleModel.nightDate(of: rows[index]))
                expected = day >= 15
            } else {
                expected = rows[index].labels.contains(.luteal)
            }
            #expect(relabelled[index].labels.contains(.luteal) == expected, "row \(index)")
            #expect(relabelled[index].replacingLabels(rows[index].labels) == rows[index])
        }
        // A placeholder predicate leaves those rows alone.
        let untouched = Shadow.relabelled(rows, analysis: analysis, isPlaceholder: { _ in true })
        #expect(untouched == rows)
    }

    @Test("A fever over the shift night in a stored cycle: that cycle keeps its calendar labels (no comparison, no relabel)")
    func storedFeverKeepsTheCalendar() throws {
        let stored = Self.storedCycles()
        let model = stored.model
        var rows = stored.rows
        // Cycle 4 starts at row 87; its shift would be row 102. A fever there: +0.6 °C, +6 bpm on rows 102–105.
        for index in 102...105 {
            rows = rows.editing(index) { row in
                row.skinTemp = row.skinTemp.map { $0 + 0.6 }
                row.sleepRHR = row.sleepRHR.map { $0 + 6 }
            }
        }
        let analysis = Shadow.analyze(rows: rows, cycle: model)
        let fevered = try #require(analysis.cycles.first { $0.rows.contains(102) })
        #expect(fevered.detection.verdict == .noShift)
        #expect(fevered.detection.feverRejected == 1)
        #expect(fevered.production == nil && fevered.anchored == nil)
        let relabelled = Shadow.relabelled(rows, analysis: analysis)
        #expect(fevered.rows.allSatisfy { relabelled[$0] == rows[$0] })
        let empty = CycleModel(periodStarts: [], fallbackCycleLengthDays: nil)
        #expect(Shadow.analyze(rows: rows, cycle: empty).cycles.isEmpty)
    }

    @Test("Expected length: the as-of median of the six most recent logged cycles from three on, before that the profile's")
    func expectedLength() {
        let origin = Date(timeIntervalSince1970: 1_767_225_600)
        func day(_ d: Int) -> Date { origin.addingTimeInterval(Double(d) * 86_400) }
        let model = CycleModel(periodStarts: [0, 30, 60, 92, 122].map(day), fallbackCycleLengthDays: 27)
        #expect(Shadow.expectedLength(before: day(30), cycle: model) == 27)
        #expect(Shadow.expectedLength(before: day(60), cycle: model) == 27)
        #expect(Shadow.expectedLength(before: day(92), cycle: model) == 30)
        #expect(Shadow.expectedLength(before: day(122), cycle: model) == 30)
        let noProfile = CycleModel(periodStarts: [0, 30].map(day), fallbackCycleLengthDays: nil)
        #expect(Shadow.expectedLength(before: day(30), cycle: noProfile) == nil)
    }
}
