import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// LP3 section 6d (docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md): the saved band reaches the evaluator unchanged, the
/// cutoff is one second after the latest stored record or response, and the loader keeps only explicit energy answers.
/// The loader test builds a `ModelContainer`, so the suite runs serially.
@Suite("Section 6d: issued forecasts scored against explicit energy", .serialized)
struct IssuedForecastLinesTests {

    /// UTC midnight and a 30-minute slot boundary (1,782,000,000 s = 20,625 days).
    private static let day = Date(timeIntervalSince1970: 1_782_000_000)

    private static func at(_ hour: Double) -> Date {
        day.addingTimeInterval(hour * 3_600)
    }

    private static func forecast(issuedAt: Date, band: ForecastRatingBand) -> IssuedForecast {
        let weather: Weather = band == .low ? .rain : (band == .mid ? .cloudy : .clear)
        let inputs = IssuedForecast.Inputs(
            wakeTime: at(7), wakeSource: .mainSleep, usesSteadyStateStart: false, habitualWakeSecondsOfDay: 25_200, timezoneOffset: 0,
            lastWorkoutEnd: nil, lastWorkoutIntensity: nil, travel: nil, homeostaticAtWake: 0.09, sleepEpisodeCount: 7,
            latestSleepEnd: at(7), sleepEpisodesAfterWake: 0
        )
        return IssuedForecast(
            issuedAt: issuedAt, issueSlot: IssuedForecast.slot(of: issuedAt), targetTime: issuedAt.addingTimeInterval(3_600),
            horizon: 3_600, responseWindow: 900, outcome: .explicitEnergyResponse, predictedWeather: weather, predictedBand: band,
            shownWeather: .cloudy, resistanceAtIssue: 0.3, resistanceAtTarget: 0.31, sceneVersion: SceneEngine.version,
            parameters: .initial, inputs: inputs
        )
    }

    private static func dataset(_ forecasts: [IssuedForecast], _ responses: [EnergyResponse]) -> InspectDataset {
        InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [],
            undecodableDegradedEvents: 0, eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory,
            issuedForecasts: forecasts, energyResponses: responses
        )
    }

    /// A (09:00, low) answered 1 at 10:05; B (10:30, high) answered 5 at 11:25; C (12:00, mid) still open at the 12:00:01 cutoff.
    private static let forecasts: [IssuedForecast] = [
        forecast(issuedAt: at(9), band: .low), forecast(issuedAt: at(10.5), band: .high), forecast(issuedAt: at(12), band: .mid),
    ]
    private static let responses: [EnergyResponse] = [
        EnergyResponse(id: "feel.a", recordedAt: at(10 + 5.0 / 60), timezoneOffset: 0, energy: 1),
        EnergyResponse(id: "feel.b", recordedAt: at(11 + 25.0 / 60), timezoneOffset: 0, energy: 5),
    ]

    @Test("The saved band maps one-to-one, and the prediction keeps the record's timing and issue-time offset")
    func bandMappingAndPrediction() {
        #expect(ForecastRatingBand.allCases.map { IssuedForecastLines.band($0) } == [.low, .mid, .high])
        let record = Self.forecast(issuedAt: Self.at(9), band: .high)
        let prediction = IssuedForecastLines.prediction(record)
        #expect(prediction == IssuedPrediction(
            issueSlot: record.issueSlot, issuedAt: record.issuedAt, targetTime: record.targetTime, responseWindow: 900, predicted: .high,
            timezoneOffset: record.inputs.timezoneOffset
        ))
    }

    @Test("No issued forecasts: one line naming the explicit energy responses, no table")
    func emptyBranch() {
        let lines = IssuedForecastLines.lines(Self.dataset([], Self.responses), offset: 0)
        #expect(lines.contains("No issued forecasts recorded yet (2 explicit energy responses in the store)."))
        #expect(!lines.contains { $0.hasPrefix("| Method") })
    }

    @Test("Counts at the cutoff, the scores, the paired comparison, and the mean paired difference per baseline")
    func countsAndTable() {
        let text = IssuedForecastLines.lines(Self.dataset(Self.forecasts, Self.responses), offset: 0).joined(separator: "\n")
        let cutoff = InspectFormat.timestamp(Self.at(12).addingTimeInterval(1), offset: 0)
        #expect(text.contains("Cutoff \(cutoff): issued 3 (duplicate slots 0), matched 2 on 1 days, missing 0, pending 1."))
        #expect(text.contains("Responses 2 (duplicates 0, corrections 0); unmatched: uncovered 0, displaced 0, awaiting 0."))
        #expect(text.contains(
            "| Method | Mean abs. error | Exact | Forecast better / worse / tied | Mean paired diff. (forecast − baseline) | Fallbacks to mid |"
        ))
        // The forecast hit both bands. Before A no response exists (every baseline falls back to mid); before B the only one is
        // A's low answer, in the same 3-hour bin as B's target, so persistence, frequency and clock time all say low.
        #expect(text.contains("| Forecast (as issued) | 0.00 | 100% | — | — | — |"))
        #expect(text.contains("| Persistence | 1.50 | 0% | 2 / 0 / 0 | -1.50 | 1 |"))
        #expect(text.contains("| Personal frequency | 1.50 | 0% | 2 / 0 / 0 | -1.50 | 1 |"))
        #expect(text.contains("| Clock time | 1.50 | 0% | 2 / 0 / 0 | -1.50 | 1 |"))
        #expect(text.contains("| Always mid | 1.00 | 0% | 2 / 0 / 0 | -1.00 | — |"))

        // A swapped band would show up in the forecast's own score.
        var swapped = Self.forecasts
        swapped[0] = Self.forecast(issuedAt: Self.at(9), band: .high)
        let swappedText = IssuedForecastLines.lines(Self.dataset(swapped, Self.responses), offset: 0).joined(separator: "\n")
        #expect(swappedText.contains("| Forecast (as issued) | 1.00 | 50% | — | — | — |"))
    }

    @Test("The loader reads issued forecasts in issue order and only check-ins with an explicit energy answer")
    func loaderRoundTrip() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        for record in Self.forecasts.reversed() {
            try await store.appendEvent(
                cycleID: "", kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode(record), at: record.issuedAt
            )
        }
        let checkIns: [FeelCheckIn] = [
            FeelCheckIn(id: "feel.a", recordedAt: Self.at(10 + 5.0 / 60), timezoneOffset: 0, slot: .morning, feel: 2, energy: 1, entry: .app),
            FeelCheckIn(id: "feel.b", recordedAt: Self.at(11 + 25.0 / 60), timezoneOffset: 0, slot: .morning, feel: 4, energy: 5, entry: .app),
            FeelCheckIn(id: "feel.c", recordedAt: Self.at(11.75), timezoneOffset: 0, slot: .morning, feel: 3, energy: nil, entry: .widget),
        ]
        for checkIn in checkIns {
            try await store.appendEvent(
                cycleID: "", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: checkIn.recordedAt
            )
        }

        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.issuedForecasts == Self.forecasts)
        #expect(dataset.energyResponses.map(\.id).sorted() == ["feel.a", "feel.b"])
        #expect(dataset.energyResponses.map(\.energy).sorted() == [1, 5])
    }
}
