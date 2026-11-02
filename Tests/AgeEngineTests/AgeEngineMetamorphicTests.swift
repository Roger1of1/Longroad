import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// TS-2 (research report `docs/research/2026-11-01-backend-and-prediction-research.md`, "Testing and determinism"): metamorphic
/// relations for AgeEngine.
///
/// 1. Sleep regularity (AgeEngine 3.4.0, R-P7-7: a missed night is missing, not awake; only pairs of sleep days both covered are
///    compared): a perfectly regular sleeper's weekly SRI is exactly 100 with any set of missing nights that leaves at least 4
///    comparable pairs, and nil otherwise, for several bedtimes, a regular nap and several fixed UTC offsets. A permanent guard
///    for the 3.3.0 bug (1 missed night 100 → 81).
/// 2. Body age (spec 6.2–6.3; HR per unit: VO₂ max 0.87 per MET, sleep RHR 1.12 per 10 bpm, walking speed 0.88 per 0.1 m/s,
///    SRI the Windred 2024 curve, flat outside its knots; no blood pressure since AgeEngine 3.7.0): with everything else fixed, a
///    better input never makes body age older. Δ_base and both ends of its systematic range are non-increasing in VO₂ max (and its
///    lab calibration offset), SRI and walking speed, and non-decreasing in sleep RHR, for both sexes and the three walking-speed
///    weight bands, at the centre (r mid, b 0.09) and the two extreme corners of the r and b box. Not strictly: input clamps, the
///    SRI curve's flat ends, a zero walking-speed weight under 50 and the ±10 total clamp all hold Δ still.
/// 3. Found by relation 1 and fixed in AgeEngine 3.7.0 (open decision 11; `nightShiftMissingNightsKeepHundred`): sleep that
///    crosses the 12:00 boundary of the sleep-day grid lost minutes when a night was missed.
@Suite("AgeEngine metamorphic relations (TS-2)")
struct AgeEngineMetamorphicTests {

    // MARK: - 1. SRI: a regular sleeper stays at 100 with missing nights

    /// A regular schedule: the main sleep of night anchor d starts at day d + `startHour` (hours past local midnight of day d,
    /// so 24.5 is 00:30 the next morning) and lasts `hours`; optionally a daily nap.
    struct Schedule: CustomTestStringConvertible, Sendable {
        let name: String
        let startHour: Double
        let hours: Double
        let napHour: Double?
        var testDescription: String { name }
    }

    static let schedules: [Schedule] = [
        Schedule(name: "23:00–07:00", startHour: 23, hours: 8, napHour: nil),
        Schedule(name: "22:00–06:00 with a 13:00 nap", startHour: 22, hours: 8, napHour: 13),
        Schedule(name: "00:30–08:30", startHour: 24.5, hours: 8, napHour: nil),
        Schedule(name: "03:00–11:00", startHour: 27, hours: 8, napHour: nil),
        Schedule(name: "20:00–04:00", startHour: 20, hours: 8, napHour: nil),
    ]

    /// The night shift: 06:00–14:00 crosses the noon boundary of the sleep-day grid (see `nightShiftMissingNightsKeepHundred`).
    static let nightShift = Schedule(name: "06:00–14:00 (night shift)", startHour: 30, hours: 8, napHour: nil)

    /// Fixed offsets in hours (records and the window calendar share the offset).
    static let offsets: [Double] = [8, 0, -5, 5.5, 13.75]

    /// Records for anchors −1 … 8 (the window is anchors 0 … 7; −1 and 8 are always worn), except the missing anchors, whose main
    /// sleep and nap are both absent (a night without the watch). Day 0 is local midnight of 2026-03-01 at `offsetHours`.
    static func records(_ schedule: Schedule, offsetHours: Double, missing: Set<Int>) -> [SleepRecord] {
        let day0 = Date(timeIntervalSince1970: 1_772_323_200 - offsetHours * 3_600)   // 2026-03-01T00:00:00 local
        func record(_ id: String, start: Date, hours: Double, isNap: Bool) -> SleepRecord {
            SleepRecord(
                sleepID: SleepID(id), start: start, end: start.addingTimeInterval(hours * 3_600), timezoneOffset: offsetHours * 3_600,
                isNap: isNap, scoreState: .scored, totalSleepTime: hours * 3_600, remTime: nil, slowWaveTime: nil, awakeTime: nil,
                respiratoryRate: nil, sleepNeeded: nil, updatedAt: start
            )
        }
        var sleeps: [SleepRecord] = []
        for anchor in -1...8 where !missing.contains(anchor) {
            let dayStart = day0.addingTimeInterval(Double(anchor) * 86_400)
            sleeps.append(record("n\(anchor)", start: dayStart.addingTimeInterval(schedule.startHour * 3_600), hours: schedule.hours, isNap: false))
            if let napHour = schedule.napHour {
                // 13:00 on the anchor's own day falls in its sleep day [anchor 12:00, anchor + 1 12:00).
                sleeps.append(record("nap\(anchor)", start: dayStart.addingTimeInterval(napHour * 3_600), hours: 0.5, isNap: true))
            }
        }
        return sleeps
    }

    static func weekEnding(offsetHours: Double) -> Date {
        Date(timeIntervalSince1970: 1_772_323_200 - offsetHours * 3_600 + 7 * 86_400 + 12 * 3_600)   // day 7, 12:00 local
    }

    /// Adjacent window pairs (anchors k, k + 1, both in 0 … 7) with neither missing.
    static func comparablePairs(missing: Set<Int>) -> Int {
        (0..<7).filter { !missing.contains($0) && !missing.contains($0 + 1) }.count
    }

    /// Every subset of the 8 window anchors (256), or a deterministic selection: all subsets of size ≤ 2 and every eighth of the rest.
    static func missingSets(all: Bool) -> [Set<Int>] {
        (0..<256).compactMap { mask -> Set<Int>? in
            let set = Set((0..<8).filter { mask & (1 << $0) != 0 })
            return all || set.count <= 2 || mask % 8 == 3 ? set : nil
        }
    }

    /// Checks the relation for one schedule and offset over the given missing sets; returns the number of non-nil weeks.
    @discardableResult
    static func expectRegularStaysHundred(
        _ schedule: Schedule, offsetHours: Double, missingSets: [Set<Int>], sourceLocation: SourceLocation = #_sourceLocation
    ) -> Int {
        let calendar = Calendar.deterministic(offset: offsetHours * 3_600)
        let weekEnding = weekEnding(offsetHours: offsetHours)
        var weeks = 0
        for missing in missingSets {
            let sleeps = records(schedule, offsetHours: offsetHours, missing: missing)
            let coverage = SleepRegularityIndex.coverage(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
            let pairs = comparablePairs(missing: missing)
            #expect(
                coverage.coveredDays == 8 - missing.count && coverage.comparablePairs == pairs,
                "\(schedule.name) at \(offsetHours) h, missing \(missing.sorted()): coverage \(coverage)", sourceLocation: sourceLocation
            )
            let value = SleepRegularityIndex.weekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
            if pairs >= AgeParameters.Microlife.SRI.minimumComparablePairs {
                #expect(value == 100, "\(schedule.name) at \(offsetHours) h, missing \(missing.sorted()): SRI \(String(describing: value))",
                        sourceLocation: sourceLocation)
                weeks += 1
            } else {
                #expect(value == nil, "\(schedule.name) at \(offsetHours) h, missing \(missing.sorted()): \(String(describing: value))",
                        sourceLocation: sourceLocation)
            }
        }
        return weeks
    }

    @Test("Regular 23:00–07:00 sleeper at +8 h: SRI 100 for every one of the 256 missing-night patterns with ≥ 4 comparable pairs, else nil")
    func everyMissingPatternKeepsHundred() {
        let weeks = Self.expectRegularStaysHundred(Self.schedules[0], offsetHours: 8, missingSets: Self.missingSets(all: true))
        // 31 of the 256 patterns keep at least 4 of the 7 pairs (combinatorics of the window, not an engine output).
        #expect(weeks == 31)
        // Four such weeks smooth to the display clamp's upper end (spec 6.3: [60, 95]), not 100.
        #expect(SleepRegularityIndex.smoothed(weekly: [100, 100, 100, 100]) == AgeParameters.Microlife.SRI.clamp.upperBound)
    }

    @Test("Other bedtimes, a regular nap and other UTC offsets: SRI stays 100 with missing nights", arguments: schedules)
    func otherSchedulesKeepHundred(schedule: Schedule) {
        for offset in Self.offsets {
            Self.expectRegularStaysHundred(schedule, offsetHours: offset, missingSets: Self.missingSets(all: false))
        }
    }

    @Test("Night shift 06:00–14:00 fully worn: SRI 100 at every offset")
    func nightShiftFullyWornIsHundred() {
        for offset in Self.offsets {
            Self.expectRegularStaysHundred(Self.nightShift, offsetHours: offset, missingSets: [[]])
        }
    }

    /// Fixed in AgeEngine 3.7.0 (open decision 11, Roger, 1 November 2026): a main sleep that crosses the 12:00 boundary of the
    /// sleep-day grid also fills the first minutes of the next sleep day. When the night before a day was missed, that day's first
    /// minutes are not observed, so the pair it opens leaves out the minutes the next night's sleep fills (12:00–14:00 here) on both
    /// days. Until 3.6.0 they were scored as awake against a day where they are asleep: one missed night in the middle of the week
    /// gave 200 × (1 − 120/(5 × 1,440)) − 100 ≈ 96.7, two (the first and the seventh) ≈ 95.8 (`TS-2` recorded it as a known issue).
    @Test("Night shift 06:00–14:00 (crossing the noon boundary): SRI stays 100 with missing nights at every offset (AgeEngine 3.7.0)")
    func nightShiftMissingNightsKeepHundred() {
        for offset in Self.offsets {
            Self.expectRegularStaysHundred(Self.nightShift, offsetHours: offset, missingSets: Self.missingSets(all: false))
        }
        // Every one of the 256 missing-night patterns at +8 h, as for the 23:00–07:00 sleeper.
        let weeks = Self.expectRegularStaysHundred(Self.nightShift, offsetHours: 8, missingSets: Self.missingSets(all: true))
        #expect(weeks == 31)
    }

    @Test("The 3.4.0–3.6.0 rule, kept for the replay lab, still gives the night shift the old values: 96.7 with one missed night, 95.8 with two")
    func nightShiftUnderTheOldRule() throws {
        let calendar = Calendar.deterministic(offset: 8 * 3_600)
        let weekEnding = Self.weekEnding(offsetHours: 8)
        for (missing, pairs) in [(Set([3]), 5.0), (Set([5]), 5.0), (Set([0, 6]), 4.0)] {
            let sleeps = Self.records(Self.nightShift, offsetHours: 8, missing: missing)
            let old = try #require(SleepRegularityIndex.legacySleepDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar))
            // One pair opened by a day after a missed night, 120 discordant minutes in it.
            #expect(isApproximatelyEqual(old, 200 * (1 - 120 / (pairs * 1_440)) - 100, tolerance: 1e-9), "missing \(missing.sorted()): \(old)")
            #expect(SleepRegularityIndex.weekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar) == 100)
        }
    }

    // MARK: - 2. Body age: a better input never makes it older

    /// Profiles covering both sexes and walking-speed weights 0 (< 50), 0.3 (50–64) and 0.5 (≥ 65).
    static let profiles: [UserProfile] = [
        UserProfile(sex: .male, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
        UserProfile(sex: .female, ageYears: 45, isRegularlyTrained: true, menstrualCycleLengthDays: 28),
        UserProfile(sex: .male, ageYears: 57, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
        UserProfile(sex: .female, ageYears: 63, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
        UserProfile(sex: .male, ageYears: 72, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
    ]

    /// The direction a better value moves the input, and a grid that runs past the input's clamp range at both ends.
    static let sweeps: [(metric: AgeMetric, betterIsHigher: Bool, grid: [Double])] = [
        (.vo2Max, true, stride(from: 5.0, through: 95, by: 0.5).map { $0 }),
        (.sleepRHR, false, stride(from: 30.0, through: 100, by: 0.5).map { $0 }),
        (.sleepRegularity, true, stride(from: 40.0, through: 100, by: 0.25).map { $0 }),
        (.walkingSpeed, true, stride(from: 0.5, through: 2.0, by: 0.01).map { $0 }),
    ]

    /// Backgrounds for the other inputs: a typical one, a fit one, an unfit one (the last two push Δ toward the ±10 clamp), and
    /// one with most metrics missing or stale.
    static let backgrounds: [[AgeMetric: MetricObservation]] = [
        [.vo2Max: obs(38), .sleepRHR: obs(60), .sleepRegularity: obs(80), .walkingSpeed: obs(1.3)],
        [.vo2Max: obs(60), .sleepRHR: obs(45), .sleepRegularity: obs(92), .walkingSpeed: obs(1.6)],
        [.vo2Max: obs(18), .sleepRHR: obs(85), .sleepRegularity: obs(62), .walkingSpeed: obs(0.85)],
        [.sleepRHR: obs(58), .walkingSpeed: obs(1.1, stale: true)],
    ]

    static func obs(_ value: Double, stale: Bool = false) -> MetricObservation {
        MetricObservation(value: value, posteriorSD: 0.8, isStale: stale)
    }

    /// The centre under (r mid, b 0.09) and the two corners of the systematic box that move furthest, (r low, b 0.10) and
    /// (r high, b 0.085).
    static let parameterCorners: [(set: RetentionSet, b: Double)] = [
        (.mid, AgeParameters.Gompertz.b),
        (.low, AgeParameters.Gompertz.bRange.upperBound),
        (.high, AgeParameters.Gompertz.bRange.lowerBound),
    ]

    @Test("Δ_base and its systematic range never get older as one input improves (every metric, profile, background, r and b corner)")
    func bodyAgeMonotoneInEachInput() {
        var checked = 0
        var violations: [String] = []
        for profile in Self.profiles {
            for background in Self.backgrounds {
                for sweep in Self.sweeps {
                    // Walk from the worst value to the best: Δ (older = larger) must never increase.
                    let grid = sweep.betterIsHigher ? sweep.grid : sweep.grid.reversed()
                    for corner in Self.parameterCorners {
                        var previous = Double.infinity
                        for value in grid {
                            var metrics = background
                            metrics[sweep.metric] = Self.obs(value)
                            let center = BaselineAgeCalculator.center(
                                AgeInputs(profile: profile, metrics: metrics), b: corner.b, retention: corner.set
                            )
                            if center > previous {
                                violations.append("\(sweep.metric) \(value), age \(profile.ageYears), \(corner): \(previous) → \(center)")
                            }
                            previous = center
                            checked += 1
                        }
                    }
                    // The systematic range (b box × r box, AgeIntervalPropagator) moves the same way at both ends.
                    var previous = (lower: Double.infinity, upper: Double.infinity)
                    for value in grid {
                        var metrics = background
                        metrics[sweep.metric] = Self.obs(value)
                        let systematic = AgeIntervalPropagator.interval(AgeInputs(profile: profile, metrics: metrics)).systematic
                        if systematic.lowerBound > previous.lower || systematic.upperBound > previous.upper {
                            violations.append("\(sweep.metric) \(value), age \(profile.ageYears): systematic \(previous) → \(systematic)")
                        }
                        previous = (systematic.lowerBound, systematic.upperBound)
                        checked += 1
                    }
                }
            }
        }
        #expect(violations.isEmpty, "\(violations.count) violations; first: \(violations.prefix(5))")
        #expect(checked > 40_000)
    }

    @Test("A larger VO₂ max lab calibration offset never makes Δ_base older")
    func vo2MaxCalibrationOffsetMonotone() {
        for profile in Self.profiles {
            for background in Self.backgrounds.prefix(3) {
                var previous = Double.infinity
                for offset in stride(from: -20.0, through: 20, by: 0.25) {
                    let center = BaselineAgeCalculator.center(
                        AgeInputs(profile: profile, metrics: background, vo2MaxCalibrationOffset: offset)
                    )
                    #expect(center <= previous, "offset \(offset), age \(profile.ageYears): \(previous) → \(center)")
                    previous = center
                }
            }
        }
    }
}
