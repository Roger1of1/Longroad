import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// The sleeping heart rate of a body age (AgeEngine 3.7.1): the trend level once it has settled, before that the plain mean of the nights.
@Suite("AgeInputsBuilder: the sleeping heart rate of the first weeks")
struct AgeInputsBuilderSleepHeartRateTests {

    /// 07:30 after the night that started on day 59.
    private let now = EngineFixtures.date(day: 60, hour: 7.5)

    /// The night of day `day` as a row: scored, with `rhr`, 23:00 to 07:00.
    private func night(_ day: Int, rhr: Double? = 55, isScored: Bool = true, labels: Set<ContextLabel> = []) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("\(day + 1)"), cycleStart: EngineFixtures.date(day: day, hour: 23), timezoneOffset: 0, labels: labels,
            lnRMSSD: 4, sleepRHR: rhr, spo2: 96, skinTemp: 33, isCalibrating: false, isScored: isScored,
            totalSleepTime: 27_000, remTime: nil, slowWaveTime: nil, respiratoryRate: 14, sleepOnset: nil, sleepEnd: nil,
            strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil
        )
    }

    /// The engine's output for row `day`, with the trend at `level`; `observed` false: the night did not enter the filter.
    private func output(_ day: Int, level: Double = 60, observed: Bool) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID("\(day + 1)"), dayIndex: day,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: [],
            features: [.sleepRHR: FeatureDailyOutput(
                level: level, levelInterval: (level - 3.29)...(level + 3.29), deviationFromLevel: observed ? 0.5 : nil,
                standardizedInnovation: nil, logPredictiveDensity: nil
            )],
            baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: .within, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    private func heartRate(outputs: [DailyEngineOutput] = [], nights: [FeatureRow]) -> MetricObservation? {
        AgeInputsBuilder.sleepRHRObservation(outputs: outputs, nights: nights, now: now)
    }

    @Test("Six nights: no sleeping heart rate yet, though the trend already gives its prior every day. Seven: their mean and its error")
    func sixAndSevenNights() throws {
        let prior = (53..<60).map { output($0, observed: false) }
        #expect(heartRate(outputs: prior, nights: (54..<60).map { night($0) }) == nil)

        let rates: [Double] = [52, 54, 53, 55, 51, 56, 50]
        let week = rates.enumerated().map { night(53 + $0.offset, rhr: $0.element) }
        let observation = try #require(heartRate(outputs: prior, nights: week))
        #expect(observation.value == 53 && !observation.isStale)
        // Sample SD of 50…56 is √(28 / 6); over √7 nights: √(28 / 42).
        #expect(isApproximatelyEqual(observation.posteriorSD, (28.0 / 42).squareRoot(), tolerance: 1e-12))
        // Whatever the order the nights come in: the same bits.
        #expect(heartRate(outputs: prior, nights: week.shuffled()) == observation)
    }

    @Test("Only the nights the filter itself would take count: not unscored, unwell, after drinks, after a vaccine, travelling or at altitude")
    func onlyNightsTheFilterWouldTake() {
        let six = (54..<60).map { night($0) }
        #expect(heartRate(nights: six + [night(53, isScored: false)]) == nil)
        #expect(heartRate(nights: six + [night(53, rhr: nil)]) == nil)
        for label in [ContextLabel.feelingUnwell, .exogenous, .transientImmune, .travel, .altitude] {
            #expect(heartRate(nights: six + [night(53, labels: [label])]) == nil, "\(label)")
        }
        for label in [ContextLabel.late, .weekend, .training] {
            #expect(heartRate(nights: six + [night(53, labels: [label])])?.value == 55, "\(label)")
        }
    }

    @Test("The mean looks back 28 days, and never past now")
    func theMeanLooksBackTwentyEightDays() {
        // Day 32, 23:00 is 27.4 days before now, day 31, 23:00 is 28.4 days before.
        let six = (54..<60).map { night($0) }
        #expect(heartRate(nights: six + [night(32)]) != nil)
        #expect(heartRate(nights: six + [night(31)]) == nil)
        #expect(heartRate(nights: six + [night(60)]) == nil, "a night after now")
    }

    @Test("The trend takes over with its seventh night, bit for bit the level it had in 3.7.0")
    func theTrendTakesOverOnceSettled() throws {
        let nights = (32..<60).map { night($0) }
        let sixth = (54..<60).map { output($0, level: 58, observed: true) }
        #expect(heartRate(outputs: sixth, nights: nights)?.value == 55, "six updates: still the mean of the nights")
        let seventh = [output(53, level: 58, observed: true)] + sixth
        let settled = try #require(heartRate(outputs: seventh, nights: nights))
        #expect(settled == AgeInputsBuilder.levelObservation(.sleepRHR, outputs: seventh))
        #expect(settled.value == 58 && !settled.isStale)
    }

    @Test("After more than 60 rows without a night the engine starts again, and so does the count")
    func aLongGapStartsTheCountAgain() {
        let before = (0..<20).map { output($0, observed: true) }
        // Rows 20 to 79 missing: 60 rows, the engine keeps its state. One more, and it starts from nothing.
        #expect(AgeInputsBuilder.hasSettledTrend(.sleepRHR, outputs: before + [output(80, observed: true)]))
        #expect(!AgeInputsBuilder.hasSettledTrend(.sleepRHR, outputs: before + [output(81, observed: true)]))
        #expect(AgeInputsBuilder.hasSettledTrend(.sleepRHR, outputs: before + (81..<88).map { output($0, observed: true) }))
        #expect(!AgeInputsBuilder.hasSettledTrend(.sleepRHR, outputs: []))
    }

    @Test("Back after a month: the old trend is greyed until there is a week of nights, then their mean stands in")
    func backAfterAMonth() {
        // Rows 0 to 25 observed, then nothing until day 53: the trend's last night is 28 rows and more behind.
        let old = (0..<60).map { output($0, level: 58, observed: $0 <= 25) }
        #expect(heartRate(outputs: old, nights: (54..<60).map { night($0) })?.isStale == true)
        let back = heartRate(outputs: old, nights: (53..<60).map { night($0) })
        #expect(back?.value == 55 && back?.isStale == false)
    }

    @Test("Worn too rarely for a week of nights in 28 days: the trend counts from its first night on, as in 3.7.0")
    func aRareWearerKeepsTheTrend() {
        let sparse = (0..<60).map { output($0, level: 58, observed: $0 % 9 == 5 && $0 > 40) }   // days 41, 50 and 59
        let observation = heartRate(outputs: sparse, nights: [41, 50, 59].map { night($0) })
        #expect(observation?.value == 58 && observation?.isStale == false)
    }

    @Test("The stored cycles as rows: a night's recovery, and the labels its engine output ran with")
    func nightsFromTheStore() {
        let cycles = [57, 58, 59].map { EngineFixtures.cycle(day: $0) }
        let recoveries = Dictionary(uniqueKeysWithValues: [57, 58].map { (CycleID("\($0 + 1)"), EngineFixtures.recovery(day: $0, rhr: 50 + Double($0 - 57))) })
        let outputs = [
            EngineFixtures.output(cycleID: CycleID("58"), dayIndex: 57),
            EngineFixtures.output(cycleID: CycleID("59"), dayIndex: 58, labels: [.travel]),
        ]
        let rows = AgeInputsBuilder.nights(cycles: cycles, recoveries: recoveries, outputs: outputs)
        #expect(rows.map(\.cycleID) == cycles.map(\.cycleID))
        #expect(rows.map(\.cycleStart) == cycles.map(\.start))
        #expect(rows.map(\.sleepRHR) == [50, 51, nil])
        #expect(rows.map(\.isScored) == [true, true, false])
        #expect(rows.map(\.labels) == [[], [.travel], []])
    }

    /// The whole way on the production engine: a person who wears the watch every night has a sleeping heart rate from the first morning
    /// with seven usable nights on, every day, and the change from the mean to the trend is far below what a body age shows.
    @Test("From the seventh night on there is one every day, and the step to the trend is small", arguments: [UInt64(4_711), 17, 99])
    func everyDayFromTheSeventhNight(dataSeed: UInt64) throws {
        let days = SyntheticHistory.days(60, seed: dataSeed)
        let rows = SyntheticHistory.rows(days)
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let outputs = EngineRunner.replay(rows: rows, profile: profile, seed: 20_260_924, calibrationSimulations: 200).outputs
        let firstObserved = try #require(outputs.firstIndex { $0.features[.sleepRHR]?.deviationFromLevel != nil })
        #expect(firstObserved >= EngineParameters.Covariates.zScoreMinimumCount, "the trend has no night of its own before the 15th")

        var usable = 0
        var previous: (value: Double, isTrend: Bool)?
        var takeovers = 0
        for (index, row) in rows.enumerated() {
            let isUsable = FeatureFilter.observationValue(key: .sleepRHR, row: row) != nil
                && FeatureFilter.mask(key: .sleepRHR, labels: row.labels, cusumFrozen: false) != UpdateMask.none
            usable += isUsable ? 1 : 0
            let morning = try #require(row.sleepEnd ?? rows[..<index].last { $0.sleepEnd != nil }?.sleepEnd).addingTimeInterval(3_600)
            let sofar = Array(outputs[...index])
            let observation = AgeInputsBuilder.sleepRHRObservation(outputs: sofar, nights: Array(rows[...index]), now: morning)
            guard usable >= 7 else {
                #expect(observation == nil, "night \(index + 1)")
                continue
            }
            let value = try #require(observation, "night \(index + 1)")
            #expect(!value.isStale)
            let isTrend = AgeInputsBuilder.hasSettledTrend(.sleepRHR, outputs: sofar)
            if let previous, isTrend, !previous.isTrend {
                takeovers += 1
                #expect(abs(value.value - previous.value) < 2.5, "the step is under 2.5 bpm, a fifth of a year in 3.7.1")
            }
            previous = (value.value, isTrend)
        }
        #expect(takeovers == 1)
    }
}
