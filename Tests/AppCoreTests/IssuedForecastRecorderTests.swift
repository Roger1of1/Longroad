import Foundation
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// LP3: issued forecasts are appended once per 30-minute slot and never rewritten (docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md).
/// Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("IssuedForecastRecorder: one append-only record per slot", .serialized)
struct IssuedForecastRecorderTests {

    /// A slot boundary: 1,800 × 990,000 seconds after 1970.
    private static let slotStart = Date(timeIntervalSince1970: 1_800 * 990_000)

    private static func forecast(issuedAt: Date, band: ForecastRatingBand = .mid) -> IssuedForecast {
        let weather: Weather = band == .low ? .rain : (band == .mid ? .cloudy : .clear)
        let inputs = IssuedForecast.Inputs(
            wakeTime: issuedAt.addingTimeInterval(-3 * 3_600), wakeSource: .mainSleep, usesSteadyStateStart: false,
            habitualWakeSecondsOfDay: 25_200, timezoneOffset: 0, lastWorkoutEnd: nil, lastWorkoutIntensity: nil, travel: nil,
            homeostaticAtWake: 0.09, sleepEpisodeCount: 7, latestSleepEnd: issuedAt.addingTimeInterval(-3 * 3_600), sleepEpisodesAfterWake: 0
        )
        return IssuedForecast(
            issuedAt: issuedAt, issueSlot: IssuedForecast.slot(of: issuedAt), targetTime: issuedAt.addingTimeInterval(3_600),
            horizon: 3_600, responseWindow: 900, outcome: .explicitEnergyResponse, predictedWeather: weather, predictedBand: band,
            shownWeather: .cloudy, resistanceAtIssue: 0.3, resistanceAtTarget: 0.31, sceneVersion: SceneEngine.version,
            parameters: .initial, inputs: inputs
        )
    }

    @Test("The first write in a slot is kept; later writes in the slot add nothing; the next slot gets its own record")
    func oneRecordPerSlot() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        let first = Self.forecast(issuedAt: Self.slotStart.addingTimeInterval(60), band: .high)
        #expect(await recorder.record(first, cycleID: "c1", admit: { true }))
        let sameSlot = Self.forecast(issuedAt: Self.slotStart.addingTimeInterval(1_700), band: .low)
        #expect(await recorder.record(sameSlot, cycleID: "c1", admit: { true }) == false)
        let nextSlot = Self.forecast(issuedAt: Self.slotStart.addingTimeInterval(1_800))
        #expect(await recorder.record(nextSlot, cycleID: "c1", admit: { true }))

        let stored = try await store.events(kind: IssuedForecast.eventKind)
            .map { try CanonicalJSON.decode(IssuedForecast.self, from: $0.detail) }
        #expect(stored == [first, nextSlot])
        #expect(try await store.events(kind: IssuedForecast.eventKind).map(\.recordedAt) == [first.issuedAt, nextSlot.issuedAt])
    }

    @Test("The erasure fence's refusal writes nothing")
    func fenceRefusal() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        #expect(await recorder.record(Self.forecast(issuedAt: Self.slotStart), cycleID: "c1", admit: { false }) == false)
        #expect(try await store.events(kind: IssuedForecast.eventKind).isEmpty)
    }

    @Test("Slot check: half-open [start, end); a refusal wins")
    func shouldAppend() {
        let end = Self.slotStart.addingTimeInterval(1_800)
        #expect(IssuedForecastRecorder.shouldAppend(existingTimes: [], slotStart: Self.slotStart, slotEnd: end, admitted: true))
        #expect(!IssuedForecastRecorder.shouldAppend(existingTimes: [Self.slotStart], slotStart: Self.slotStart, slotEnd: end, admitted: true))
        #expect(IssuedForecastRecorder.shouldAppend(existingTimes: [end], slotStart: Self.slotStart, slotEnd: end, admitted: true))
        #expect(!IssuedForecastRecorder.shouldAppend(existingTimes: [], slotStart: Self.slotStart, slotEnd: end, admitted: false))
    }
}
