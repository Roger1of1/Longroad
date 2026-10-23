import FocusSession
import Foundation
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// Forecast inputs carry daytime sleep known at issue time (SceneEngine 3.8.0, LP1; preregistration
/// `docs/plans/2026-10-22-lp1-nap-aware-preregistration.md`).
@Suite("Forecast inputs: daytime sleep known at issue time (LP1)")
struct ForecastDaytimeSleepInputsTests {

    static let nights: [SleepRecord] = (-6...0).map { Fixture.sleep(endDay: $0) }

    static func nap(startHour: Double, minutes: Double, id: String = "nap", updatedAfter: TimeInterval = 0) -> SleepRecord {
        let start = Fixture.at(day: 0, hour: startHour)
        let end = start.addingTimeInterval(minutes * 60)
        return SleepRecord(
            sleepID: SleepID(id), start: start, end: end, timezoneOffset: Fixture.offset, isNap: true, scoreState: .scored,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil, sleepNeeded: nil,
            updatedAt: end.addingTimeInterval(updatedAfter)
        )
    }

    static func inputs(_ sleeps: [SleepRecord], issuedAt: Date?) -> ForecastInputs? {
        SceneInputsBuilder.forecastInputs(
            sleeps: sleeps, mainSleep: nights.last, firstHeartRateAt: nil, habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: Fixture.offset, issuedAt: issuedAt
        )
    }

    @Test("A completed nap in the store becomes daytime sleep issued at the refresh time")
    func napBecomesDaytimeSleep() throws {
        let nap = Self.nap(startHour: 14, minutes: 30, updatedAfter: 300)
        let issued = Fixture.at(day: 0, hour: 16)
        let built = try #require(Self.inputs(Self.nights + [nap], issuedAt: issued))
        let observed = try #require(built.daytimeSleep)
        #expect(observed.issuedAt == issued)
        // Availability is the store-read time, not the source's `updatedAt` (for WHOOP a server time that can precede the fetch).
        let expectedAvailability: Date = issued
        #expect(observed.episodes == [ObservedSleepEpisode(start: nap.start, end: nap.end, availableAt: expectedAvailability)])
        #expect(DaytimeSleep.knownIntervals(inputs: built).count == 1)
    }

    @Test("Without a nap, without an issue time, or with only an in-progress nap the inputs are the pre-LP1 ones")
    func noNapKeepsOldInputs() throws {
        let issued = Fixture.at(day: 0, hour: 16)
        let plain = try #require(Self.inputs(Self.nights, issuedAt: issued))
        #expect(plain.daytimeSleep == nil)
        let legacy = try #require(Self.inputs(Self.nights + [Self.nap(startHour: 14, minutes: 30)], issuedAt: nil))
        #expect(legacy.daytimeSleep == nil)
        let open = Self.nap(startHour: 15.75, minutes: 30)
        let inProgress = try #require(Self.inputs(Self.nights + [open], issuedAt: issued))
        #expect(inProgress.daytimeSleep == nil)
        // The legacy `episodes` field is unchanged by the new rule.
        #expect(inProgress.episodes.count == Self.nights.count + 1)
    }

    // MARK: - Forecast labels (LP1 review, 23 October 2026)

    static func labels(
        _ store: VitalsStore, kind: String = AppCoreConstants.ForecastCalibration.labelEventKind
    ) async throws -> [ForecastLabel] {
        try await store.events(kind: kind).map {
            try CanonicalJSON.decode(ForecastLabel.self, from: $0.detail)
        }
    }

    @Test("Labels: a nap between the reference time and a late rating does not enter the label; an earlier nap does")
    func labelCutsDaytimeSleepAtReferenceTime() async throws {
        // A reading segment ends 08:15; a nap 08:30–10:00 follows; the rating comes at 10:05 with inputs read then.
        let ratedAt = Fixture.at(day: 0, hour: 10).addingTimeInterval(5 * 60)
        let lateNap = Self.nap(startHour: 8.5, minutes: 90)
        let atRating = try #require(Self.inputs(Self.nights + [lateNap], issuedAt: ratedAt))
        try #require(atRating.daytimeSleep != nil, "premise: the scene at the rating time knows the nap")
        let store = try Fixture.makeStore()
        let recorder = ForecastLabelRecorder(store: store, inputs: { atRating })
        let reference = Fixture.at(day: 0, hour: 8.25)
        let three = try #require(SelfRating(rawValue: 3))
        await recorder.record(rating: three, referenceTime: reference, at: ratedAt)
        let late = try #require(try await Self.labels(store).last)
        #expect(late.inputs.daytimeSleep == nil, "the nap ended after the reference time")
        let napless = try #require(Self.inputs(Self.nights + [lateNap], issuedAt: nil))
        #expect(late.inputs == napless, "the pre-LP1 inputs and bytes")
        let plain = ForecastLabel.sessionRating(3, referenceTime: reference, inputs: napless)
        #expect(ForecastCalibrator.weatherOrdinal(label: late, parameters: .initial)
            == ForecastCalibrator.weatherOrdinal(label: plain, parameters: .initial))

        // A nap that ended before the reference time stays, with the store-read issue and availability times.
        let earlyNap = Self.nap(startHour: 7.5, minutes: 30, id: "early")
        let both = try #require(Self.inputs(Self.nights + [earlyNap, lateNap], issuedAt: ratedAt))
        let bothRecorder = ForecastLabelRecorder(store: store, inputs: { both })
        await bothRecorder.record(rating: three, referenceTime: reference, at: ratedAt)
        let kept = try #require(try await Self.labels(store).last?.inputs.daytimeSleep)
        #expect(kept == ObservedDaytimeSleep(
            issuedAt: ratedAt, episodes: [ObservedSleepEpisode(start: earlyNap.start, end: earlyNap.end, availableAt: ratedAt)]
        ))

        // A check-in (reference = rating time) keeps the inputs as read, in both of its labels (energy and feeling, LP2).
        await bothRecorder.record(checkInFeel: 3, energy: 4, referenceTime: ratedAt, at: ratedAt)
        let checkInLabels = try await Self.labels(store, kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind)
        #expect(checkInLabels.map(\.outcome).sorted { $0.rawValue < $1.rawValue } == [.energy, .feeling])
        #expect(checkInLabels.allSatisfy { $0.inputs == both })
    }
}
