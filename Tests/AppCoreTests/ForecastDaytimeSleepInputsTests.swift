import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

/// Forecast inputs carry daytime sleep known at issue time (SceneEngine 3.7.0, LP1; preregistration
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
        let expectedAvailability: Date = nap.end.addingTimeInterval(300)
        #expect(observed.episodes == [ObservedSleepEpisode(start: nap.start, end: nap.end, availableAt: expectedAvailability)])
        #expect(DaytimeSleep.knownIntervals(inputs: built).count == 1)
    }

    @Test("Without a nap, without an issue time, or with only an in-progress nap the inputs are the 3.6.0 ones")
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
}
