import Foundation
import HealthKitSource
import Ingestion
import VitalsCore

/// A fake HealthKit for an Apple Watch-only user (31 October 2026, `AppleWatchMorningsTests`), on a schedule of nights.
///
/// - **Nights** answer as `HealthKitSource.appleNightRead` does: the nights whose main sleep starts in `[from, to)` and has
///   ended by `now`, each read at `now` (`fetchedAt`), with the coverage that lets `AppleNightlyReader` see a night deleted in
///   Health (the samples formed every night present from `appleNightLookback` before the window up to `min(to, now)`; Watch
///   heart rate is held through every night that has reached HealthKit, deleted or not, as deleting a sleep in Health keeps
///   it). A night is present from `visibleAt` (the Watch synced its sleep) until `deletedAt`; it reads as synced after the wake
///   (`isSyncedAfterWake`) from `syncedAt`.
/// - **Days**: each cycle's Apple daily depends only on its night and window and is stamped with the time of the read, as
///   `HealthKitSummaryAdapter` stamps it, so a re-read of the same day is `.unchanged` in the store. Its daytime load is the
///   value the row's strain slot must carry (`daytimeLoad(night:)`).
/// - Every night read and every daily read is recorded; the next night read can be made to fail once or to wait.
actor AppleWatchWorld: AppleNightFetching, HealthSummarising {

    struct Night: Sendable {
        /// Night `index` begins on the evening of day `index` (day 0 = 1 March 2026).
        let index: Int
        let offset: TimeInterval
        let onset: Date
        let wake: Date
        /// When the night's sleep samples reach HealthKit.
        let visibleAt: Date
        /// When heart rate after the wake reaches HealthKit.
        let syncedAt: Date
        /// When the user deletes the night in Health; nil = never.
        let deletedAt: Date?

        /// `aw-<night anchor day>`, as `HealthKitSource` forms it.
        var cycleID: CycleID {
            AppleNightRecord.cycleID(anchorDay: SleepSessionBuilder.anchorDay(start: onset, offset: offset))
        }
    }

    struct NightRead: Sendable, Equatable {
        let from: Date
        let to: Date
        let now: Date
        let failed: Bool
    }

    /// A HealthKit query that failed and would succeed if asked again.
    struct TransientFailure: Error, Equatable {}

    nonisolated let nights: [Int: Night]
    private nonisolated let indexByCycle: [CycleID: Int]
    private let now: @Sendable () -> Date
    private(set) var nightReads: [NightRead] = []
    private(set) var dailyReads: [CycleID] = []
    private var failNextRead = false
    private var nextReadDelay: Duration?

    init(nights: [Night], now: @escaping @Sendable () -> Date) {
        self.nights = Dictionary(uniqueKeysWithValues: nights.map { ($0.index, $0) })
        indexByCycle = Dictionary(uniqueKeysWithValues: nights.map { ($0.cycleID, $0.index) })
        self.now = now
    }

    nonisolated func night(_ index: Int) -> Night? { nights[index] }

    nonisolated func cycleID(ofNight index: Int) -> CycleID? { nights[index]?.cycleID }

    nonisolated func index(of cycleID: CycleID) -> Int? { indexByCycle[cycleID] }

    /// Night `index`'s daytime load (active energy, kcal) in its day's Apple daily.
    static func daytimeLoad(night index: Int) -> Double {
        360 + 45 * Double(((index % 5) + 5) % 5)
    }

    static func steps(night index: Int) -> Double {
        6_400 + 550 * Double(((index % 4) + 4) % 4)
    }

    func failNextNightRead() { failNextRead = true }

    func delayNextNightRead(by delay: Duration) { nextReadDelay = delay }

    // MARK: - AppleNightFetching

    func appleNights(from: Date, to: Date, now: Date) async throws -> [AppleNightRecord] {
        try await appleNightRead(from: from, to: to, now: now).nights
    }

    func appleNightRead(from: Date, to: Date, now: Date) async throws -> AppleNightRead {
        let failing = failNextRead
        failNextRead = false
        nightReads.append(NightRead(from: from, to: to, now: now, failed: failing))
        if let delay = nextReadDelay {
            nextReadDelay = nil
            try await Task.sleep(for: delay)
        }
        if failing { throw TransientFailure() }
        let present = nights.values
            .filter { $0.visibleAt <= now && ($0.deletedAt.map { $0 > now } ?? true) }
            .sorted { $0.onset < $1.onset }
        let returned = present.filter { $0.onset >= from && $0.onset < to && $0.wake <= now }.map { record($0, readAt: now) }
        let samplesTo = min(to, now)
        let formed = present.filter { $0.onset >= from.addingTimeInterval(-HealthKitSource.appleNightLookback) && $0.onset < samplesTo }
        let heartRate = nights.values.filter { $0.visibleAt <= now }.sorted { $0.onset < $1.onset }.map { $0.onset..<$0.wake }
        return AppleNightRead(nights: returned, coverage: AppleNightRead.Coverage(
            onsetsFrom: from, onsetsTo: to, samplesTo: samplesTo, formedCycleIDs: Set(formed.map(\.cycleID)),
            heartRateSpans: heartRate
        ))
    }

    /// Night `night` as HealthKit reads it at `now`: its physiology varies by night, its Watch never changes.
    private func record(_ night: Night, readAt now: Date) -> AppleNightRecord {
        let n = Double(night.index)
        let length = night.wake.timeIntervalSince(night.onset)
        let anchor = SleepSessionBuilder.anchorDay(start: night.onset, offset: night.offset)
        let main = SleepSession(
            start: night.onset, end: night.wake, timezoneOffset: night.offset, asleepTime: length - 1_800,
            remTime: 5_400 + 300 * sin(n), deepTime: 3_600 + 240 * cos(n), awakeTime: 1_800, anchorDay: anchor
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: 52 + 2 * sin(n / 3), heartBucketCount: 90,
            hrvRMSSD: 55 + 6 * cos(n / 4), rmssdSampleCount: 12, hrvSDNN: 62, sdnnSampleCount: 5,
            respiratoryRate: 14.5 + 0.3 * sin(n / 2), wristTemperatureCelsius: 34.2 + 0.1 * sin(n), spo2Percentage: 96,
            watchProductType: "Watch7,1", isSyncedAfterWake: night.syncedAt <= now, fetchedAt: now
        )
    }

    // MARK: - HealthSummarising

    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        dailyReads.append(cycleID)
        let index = indexByCycle[cycleID] ?? 0
        return AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: Self.steps(night: index), walkingSpeed: 1.3, vo2Max: nil, standHours: 10,
            heartSampleCount: 150, fetchedAt: now(), restingHeartRate: 58,
            daytimeLoad: Self.daytimeLoad(night: index)
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] { [] }
}
