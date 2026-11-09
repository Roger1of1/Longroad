import Foundation
import VitalsCore

/// Observation payloads for the schema tests (TS-5, 3 November 2026): VitalsCore records as `VitalsStore` stores them, built
/// from the production types and encoded with the store's coder (a plain `JSONEncoder`: dates as seconds since 2001).
///
/// The representative records reach every member of `docs/schemas/observation-payloads.schema.json` present and, where
/// optional, absent, and every value of its closed sets (`ObservationPayloadSchemaTests.everyMemberAndValueIsExercised` proves
/// it). The committed samples (`docs/schemas/examples/payload.*.json`) stand for the payloads already stored and backed up:
/// each kind as this version writes it, and the older shapes of the two kinds that grew (an Apple day before phase 4 added its
/// resting heart rate and phase 7 its supplementary fields, an Apple night before HK-4's quality record). They are the store's encoder output with sorted keys,
/// so the files are stable (the store itself writes members in an unspecified order); never regenerate one.
enum ObservationPayloadSamples {
    /// The store's payload coder: `VitalsStore`'s `JSONEncoder()` with Foundation's defaults.
    static func encoder() -> JSONEncoder {
        JSONEncoder()
    }

    static func decoder() -> JSONDecoder {
        JSONDecoder()
    }

    /// An instant by its seconds since 2001-01-01, the payloads' epoch.
    static func date(_ secondsSince2001: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: secondsSince2001)
    }

    // MARK: - Representative records

    static func cycles() -> [CycleRecord] {
        [
            committedCycle(),
            // Open (in progress, no strain yet, pending), and an Apple Watch night's cycle.
            CycleRecord(
                cycleID: CycleID("1180234568"), start: date(815_097_600), end: nil, timezoneOffset: -25_200, strain: nil,
                scoreState: .pendingScore, updatedAt: date(815_097_700)
            ),
            CycleRecord(
                cycleID: CycleID("aw-2026-10-31"), start: date(815_200_000), end: date(815_286_400), timezoneOffset: 3_600, strain: nil,
                scoreState: .unscorable, updatedAt: date(815_290_000)
            ),
        ]
    }

    static func sleeps() -> [SleepRecord] {
        [
            committedSleep(),
            SleepRecord(
                sleepID: SleepID("aw-2026-10-31-nap-1793534400"), start: date(815_227_200), end: date(815_229_000), timezoneOffset: 3_600,
                isNap: true, scoreState: .pendingScore, totalSleepTime: nil, remTime: nil, slowWaveTime: nil, awakeTime: nil,
                respiratoryRate: nil, sleepNeeded: nil, updatedAt: date(815_290_000)
            ),
        ]
    }

    static func recoveries() -> [RecoveryRecord] {
        [
            committedRecovery(),
            // An SDNN-only Apple Watch night: hrvSDNN only, and a pending one with nothing measured.
            RecoveryRecord(
                cycleID: CycleID("aw-2026-10-31"), sleepID: SleepID("aw-2026-10-31-main"), scoreState: .scored, userCalibrating: true,
                restingHeartRate: 55.5, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: 35.25, updatedAt: date(815_290_000),
                hrvSDNN: 48.5
            ),
            RecoveryRecord(
                cycleID: CycleID("1180234568"), sleepID: SleepID("b5a0c1d2-0000-4000-8000-000000000002"), scoreState: .unscorable,
                userCalibrating: false, restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil,
                updatedAt: date(815_190_000)
            ),
        ]
    }

    /// No build stores a `workout` observation; these show what such a payload would hold.
    static func workouts() -> [WorkoutRecord] {
        let kinds = WorkoutActivityKind.allCases
        var records = kinds.enumerated().map { index, kind in
            WorkoutRecord(
                workoutID: WorkoutID("apple:6F9619FF-8B86-D011-B42D-00C04FC964F\(index)"), start: date(815_300_000), end: date(815_303_600),
                sport: "cycling", strain: nil, zoneDurations: [0, 600, 1_200, 900, 600, 300], source: .appleWatch, activityKind: kind,
                averageMETs: 7.25, weatherTemperatureCelsius: 31.5, activeEnergyKilocalories: 412.5
            )
        }
        records.append(WorkoutRecord(
            workoutID: WorkoutID("whoop:9d6c2f9e-1d7a-4c39-9a64-1b2b6f1d0c11"), start: date(815_310_000), end: date(815_312_000),
            sport: nil, strain: 8.5, zoneDurations: [], source: .whoop
        ))
        return records
    }

    static func whoopWorkouts() -> [WhoopWorkoutRecord] {
        [
            committedWhoopWorkout(),
            WhoopWorkoutRecord(
                workoutID: WorkoutID("0a1b2c3d-0000-4000-8000-000000000009"), start: date(815_320_000), end: date(815_321_800),
                timezoneOffset: 0, sportName: nil, sportID: nil, scoreState: .pendingScore, strain: nil, averageHeartRate: nil,
                maxHeartRate: nil, kilojoule: nil, percentRecorded: nil, distanceMeter: nil, altitudeGainMeter: nil, altitudeChangeMeter: nil,
                zoneDurations: [], updatedAt: date(815_321_900)
            ),
        ]
    }

    static func appleDailies() -> [AppleDailyRecord] {
        [
            committedAppleDaily(), committedAppleDailyBeforePhase4(),
            // Nothing readable: no Apple Watch source, no steps, no stand time.
            AppleDailyRecord(
                cycleID: CycleID("1180234568"), windowStart: date(815_126_400), windowEnd: date(815_184_000), steps: nil, walkingSpeed: nil,
                vo2Max: nil, standHours: nil, heartSampleCount: nil, fetchedAt: date(815_190_000)
            ),
        ]
    }

    static func appleNights() -> [AppleNightRecord] {
        let unstaged = SleepSession(
            start: date(815_400_000), end: date(815_426_000), timezoneOffset: 3_600, asleepTime: 24_000, remTime: nil, deepTime: nil,
            awakeTime: 1_200, anchorDay: "2026-11-01"
        )
        return [
            committedAppleNight(),
            committedAppleNightBeforeHK4(),
            // Quality with every member absent, and with coverage but no RMSSD median.
            AppleNightRecord(
                cycleID: CycleID("aw-2026-11-01"), main: unstaged, naps: [], sleepRHR: nil, heartBucketCount: 0, hrvRMSSD: nil,
                rmssdSampleCount: 0, hrvSDNN: nil, sdnnSampleCount: 0, respiratoryRate: nil, wristTemperatureCelsius: nil,
                spo2Percentage: nil, watchProductType: nil, isSyncedAfterWake: false, fetchedAt: date(815_430_000),
                quality: AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil)
            ),
            AppleNightRecord(
                cycleID: CycleID("aw-2026-11-01"), main: unstaged, naps: [], sleepRHR: 50, heartBucketCount: 80, hrvRMSSD: 40,
                rmssdSampleCount: 3, hrvSDNN: nil, sdnnSampleCount: 0, respiratoryRate: 15, wristTemperatureCelsius: nil,
                spo2Percentage: nil, watchProductType: "Watch7,1", isSyncedAfterWake: true, fetchedAt: date(815_430_100),
                quality: AppleNightQuality(
                    watchOSVersion: "26.0.1", heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: 0, firstHalf: 0, secondHalf: 0),
                    asleepRMSSD: AppleNightQuality.AsleepRMSSD(median: nil, sampleCount: 0)
                )
            ),
        ]
    }

    /// Every representative payload, by its observation kind and a name for failure messages, as the store encodes it.
    static func representatives() throws -> [(kind: String, name: String, payload: Data)] {
        let encoder = encoder()
        var result: [(String, String, Data)] = []
        for (index, record) in cycles().enumerated() { result.append(("cycle", "cycle \(index)", try encoder.encode(record))) }
        for (index, record) in sleeps().enumerated() { result.append(("sleep", "sleep \(index)", try encoder.encode(record))) }
        for (index, record) in recoveries().enumerated() { result.append(("recovery", "recovery \(index)", try encoder.encode(record))) }
        for (index, record) in workouts().enumerated() { result.append(("workout", "workout \(index)", try encoder.encode(record))) }
        for (index, record) in whoopWorkouts().enumerated() {
            result.append(("whoopWorkout", "whoopWorkout \(index)", try encoder.encode(record)))
        }
        for (index, record) in appleDailies().enumerated() {
            result.append(("appleDaily", "appleDaily \(index)", try encoder.encode(record)))
        }
        for (index, record) in appleNights().enumerated() {
            result.append(("appleNight", "appleNight \(index)", try encoder.encode(record)))
        }
        return result
    }

    // MARK: - The committed samples

    /// Each committed sample: its file under docs/schemas/, its kind, and whether it decodes with the store's decoder to exactly
    /// the value it was written from (and the value's payload, for the round trip).
    static func committed() -> [(file: String, kind: String, decodesToItsValue: (Data) throws -> Bool, payload: () throws -> Data)] {
        func entry<Record: Codable & Equatable>(
            _ file: String, _ kind: String, _ value: Record
        ) -> (String, String, (Data) throws -> Bool, () throws -> Data) {
            (file, kind, { try decoder().decode(Record.self, from: $0) == value }, { try encoder().encode(value) })
        }
        return [
            entry("examples/payload.cycle.json", "cycle", committedCycle()),
            entry("examples/payload.sleep.json", "sleep", committedSleep()),
            entry("examples/payload.recovery.json", "recovery", committedRecovery()),
            entry("examples/payload.whoopWorkout.json", "whoopWorkout", committedWhoopWorkout()),
            entry("examples/payload.appleDaily.json", "appleDaily", committedAppleDaily()),
            entry("examples/payload.appleDaily.beforePhase4.json", "appleDaily", committedAppleDailyBeforePhase4()),
            entry("examples/payload.appleNight.json", "appleNight", committedAppleNight()),
            entry("examples/payload.appleNight.beforeHK4.json", "appleNight", committedAppleNightBeforeHK4()),
        ]
    }

    /// A closed, scored WHOOP cycle (2026-10-30, UTC−07:00).
    static func committedCycle() -> CycleRecord {
        CycleRecord(
            cycleID: CycleID("1180234567"), start: date(815_011_200), end: date(815_097_600), timezoneOffset: -25_200, strain: 11.75,
            scoreState: .scored, updatedAt: date(815_100_000.5)
        )
    }

    /// The cycle's scored main sleep.
    static func committedSleep() -> SleepRecord {
        SleepRecord(
            sleepID: SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"), start: date(815_011_200), end: date(815_040_000), timezoneOffset: -25_200,
            isNap: false, scoreState: .scored, totalSleepTime: 25_920, remTime: 6_480, slowWaveTime: 5_760, awakeTime: 2_880,
            respiratoryRate: 14.625, sleepNeeded: 28_800, updatedAt: date(815_041_000)
        )
    }

    /// The cycle's scored WHOOP recovery.
    static func committedRecovery() -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID("1180234567"), sleepID: SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"), scoreState: .scored,
            userCalibrating: false, restingHeartRate: 52, hrvRMSSD: 61.25, spo2Percentage: 96.5, skinTempCelsius: 33.875,
            updatedAt: date(815_041_000)
        )
    }

    /// A scored WHOOP run with GPS.
    static func committedWhoopWorkout() -> WhoopWorkoutRecord {
        WhoopWorkoutRecord(
            workoutID: WorkoutID("9d6c2f9e-1d7a-4c39-9a64-1b2b6f1d0c11"), start: date(815_060_000), end: date(815_063_600),
            timezoneOffset: -25_200, sportName: "running", sportID: 0, scoreState: .scored, strain: 12.5, averageHeartRate: 148,
            maxHeartRate: 176, kilojoule: 2_510.5, percentRecorded: 100, distanceMeter: 10_250.75, altitudeGainMeter: 85.5,
            altitudeChangeMeter: -2.25, zoneDurations: [60, 300, 900, 1_500, 720, 120], updatedAt: date(815_064_000)
        )
    }

    /// An Apple day with every member, as this version writes it.
    static func committedAppleDaily() -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("aw-2026-10-31"), windowStart: date(815_226_000), windowEnd: date(815_286_400), steps: 8_412, walkingSpeed: 1.375,
            vo2Max: 44.5, standHours: 9.25, heartSampleCount: 168, fetchedAt: date(815_300_000), restingHeartRate: 58,
            zeroStepHeartRate: 63.5, zeroStepBucketCount: 41, walkingHeartRateAverage: 101.5, heartRateRecovery: 24.75, pushCount: 0,
            maxWorkoutTemperatureCelsius: 31.5, daytimeLoad: 512.25, daytimeRMSSD: 38.5, daytimeRMSSDSampleCount: 57
        )
    }

    /// An Apple day in the shape written before phase 4: the six quantities and the read time, no member added since (resting
    /// heart rate in phase 4, the supplementary fields in phase 7).
    static func committedAppleDailyBeforePhase4() -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("1180234567"), windowStart: date(815_040_000), windowEnd: date(815_097_600), steps: 10_250, walkingSpeed: nil,
            vo2Max: nil, standHours: 11.5, heartSampleCount: 0, fetchedAt: date(815_098_000)
        )
    }

    /// An Apple Watch night with a nap and the quality record (HK-4 and DQ-1), as this version writes it.
    static func committedAppleNight() -> AppleNightRecord {
        AppleNightRecord(
            cycleID: CycleID("aw-2026-10-31"),
            main: SleepSession(
                start: date(815_197_200), end: date(815_226_000), timezoneOffset: 3_600, asleepTime: 26_400, remTime: 5_400,
                deepTime: 3_600, awakeTime: 1_800, anchorDay: "2026-10-31"
            ),
            naps: [
                SleepSession(
                    start: date(815_252_400), end: date(815_254_200), timezoneOffset: 3_600, asleepTime: 1_500, remTime: 0, deepTime: 0,
                    awakeTime: 300, anchorDay: "2026-10-31"
                ),
            ],
            sleepRHR: 51.5, heartBucketCount: 92, hrvRMSSD: 47.25, rmssdSampleCount: 64, hrvSDNN: 55.5, sdnnSampleCount: 9,
            respiratoryRate: 14.5, wristTemperatureCelsius: 35.125, spo2Percentage: 95.5, watchProductType: "Watch7,5",
            isSyncedAfterWake: true, fetchedAt: date(815_230_000),
            quality: AppleNightQuality(
                watchOSVersion: "26.1.0",
                heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: 0.9583, firstHalf: 1, secondHalf: 0.9167),
                asleepRMSSD: AppleNightQuality.AsleepRMSSD(median: 46.5, sampleCount: 58)
            )
        )
    }

    /// An Apple Watch night as written before HK-4 (1 November 2026): no quality record.
    static func committedAppleNightBeforeHK4() -> AppleNightRecord {
        AppleNightRecord(
            cycleID: CycleID("aw-2026-10-29"),
            main: SleepSession(
                start: date(815_024_800), end: date(815_052_400), timezoneOffset: 3_600, asleepTime: 25_200, remTime: nil, deepTime: nil,
                awakeTime: 2_400, anchorDay: "2026-10-29"
            ),
            naps: [], sleepRHR: 53, heartBucketCount: 88, hrvRMSSD: nil, rmssdSampleCount: 0, hrvSDNN: 44, sdnnSampleCount: 7,
            respiratoryRate: 15.25, wristTemperatureCelsius: nil, spo2Percentage: nil, watchProductType: "Watch6,18",
            isSyncedAfterWake: true, fetchedAt: date(815_056_000)
        )
    }
}
