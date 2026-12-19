import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// Section 6d additions of 31 October 2026: LP2's typed energy record (questions, surface, exposure, label links) and how the issued
/// records are stored (sleep histories stored once). Counts only; the loader makes stored records whole.
@Suite("Section 6d: the typed energy record and the storage of issued records")
struct EnergyRecordLinesTests {

    /// UTC midnight of a Monday (2026-06-22).
    private static let monday = Date(timeIntervalSince1970: 1_782_086_400)

    private static func at(_ hour: Double) -> Date { monday.addingTimeInterval(hour * 3_600) }

    private static func record(hour: Double, lastNightHours: Double = 8) throws -> IssuedForecast {
        var episodes: [SleepEpisode] = []
        for day in -6...0 {
            let end = monday.addingTimeInterval(Double(day) * 86_400 + 7 * 3_600)
            episodes.append(SleepEpisode(start: end.addingTimeInterval(-(day == 0 ? lastNightHours : 8) * 3_600), end: end))
        }
        let inputs = ForecastInputs(
            episodes: episodes, wakeTime: at(7), habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil, timezoneOffset: 0,
            usesSteadyStateStart: false
        )
        let end = inputs.wakeTime.addingTimeInterval(16 * 3_600)
        let timeline = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: end, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: .initial
        )
        let time = at(hour)
        let base = SceneParameters(
            slopeTier: .steady, position: 0.5, projectedPosition: 0.7, weather: timeline.last { $0.at <= time }?.weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: time, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
        return try #require(IssuedForecast.issue(
            snapshot: snapshot, inputs: inputs, parameters: .initial, timelineEnd: end, wakeSource: .mainSleep, trigger: "settlement"
        ))
    }

    private static func checkIn(
        _ id: String, hour: Double, energy: Int?, entry: CheckInEntry = .app, typed: Bool, exposure: CheckInExposure? = nil,
        context: CheckInContext? = nil
    ) -> FeelCheckIn {
        FeelCheckIn(
            id: id, recordedAt: at(hour), timezoneOffset: 0, slot: .morning, feel: 3, energy: energy, entry: entry,
            feelQuestion: typed ? InsightsConstants.CheckIn.feelQuestion : nil,
            energyQuestion: typed ? InsightsConstants.CheckIn.energyQuestion : nil, exposure: exposure, context: context
        )
    }

    private static let exposures: [CheckInExposure] = [
        CheckInExposure(shownAt: at(10) - 20, sky: .clear, spirit: .high, snapshotGeneratedAt: at(9.9), sceneVersion: "3.9.0"),
        CheckInExposure(shownAt: at(11) - 40, sky: nil, spirit: .steady, snapshotGeneratedAt: nil, sceneVersion: "3.9.0"),
        CheckInExposure(shownAt: at(12) - 30, sky: .rain, spirit: .high, snapshotGeneratedAt: at(11.9), sceneVersion: "3.9.0"),
    ]

    private static let checkIns: [FeelCheckIn] = [
        checkIn("feel.old", hour: 9, energy: 4, entry: .widget, typed: false),
        checkIn("feel.a", hour: 10, energy: 2, typed: true, exposure: exposures[0]),
        checkIn(
            "feel.b", hour: 11, energy: 3, typed: true, exposure: exposures[1],
            context: CheckInContext(stepsBefore: 380, minutesSinceWorkoutEnd: 25, workoutsRead: true)
        ),
        checkIn(
            "feel.c", hour: 12, energy: 5, typed: true, exposure: exposures[2],
            context: CheckInContext(stepsBefore: nil, minutesSinceWorkoutEnd: nil, workoutsRead: false)
        ),
        checkIn(
            "feel.d", hour: 13, energy: nil, typed: true, exposure: exposures[2],
            context: CheckInContext(stepsBefore: 0, minutesSinceWorkoutEnd: nil, workoutsRead: true)
        ),
    ]

    @Test("Typed energy record: questions, surfaces, exposure and label links counted; old check-ins are 'not recorded'")
    func energyRecordLines() {
        let summary = EnergyRecordLines.summary(Self.checkIns)
        #expect(summary.checkIns == 5 && summary.withEnergy == 4)
        #expect(summary.feelQuestionRecorded == 4 && summary.energyQuestionRecorded == 4)
        #expect(summary.energyQuestions == ["checkIn.energy v1": 4])
        #expect(summary.surfaces == [.widget: 1, .app: 3])
        #expect(summary.exposed == 3 && summary.fromSnapshot == 2)
        #expect(summary.skies == [.clear: 1, nil: 1, .rain: 1])
        #expect(summary.openToAnswer == [20, 30, 40])
        // Context counts energy answers only: feel.d (no energy) is left out.
        #expect(summary.withContext == 2 && summary.stepsRead == 1 && summary.workoutsRead == 1 && summary.afterWorkout == 1)

        let dataset = InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory, forecastCheckInLabelCount: 9, feelCheckIns: Self.checkIns,
            linkedCheckInLabelCount: 7
        )
        let text = EnergyRecordLines.lines(dataset).joined(separator: "\n")
        #expect(text.contains("Check-ins 5, 4 with an energy answer. Questions recorded: feel 4, energy 4 (checkIn.energy v1 ×4)"))
        #expect(text.contains("Energy answers by surface: app 3, widget 1, notification 0, liveActivity 0."))
        #expect(text.contains("Exposure recorded for 3 of 4 energy answers"))
        #expect(text.contains("Sky shown: clear 1, cloudy 0, rain 1, blank 1. Spirit worn: high 2, steady 1, low 0, drained 0."))
        #expect(text.contains("From a drawn snapshot 2, line art 1; opening to answer: median 30 s, longest 40 s."))
        #expect(text.contains(
            "Context recorded for 2 of 4 energy answers (research EV-2; earlier ones: not recorded): steps read 1, workouts read 1, "
                + "a workout ended in the 90 minutes before 1."
        ))
        #expect(text.contains("Check-in labels linked to their check-in: 7 of 9."))
        let empty = InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory
        )
        #expect(EnergyRecordLines.lines(empty).last == "No check-ins in the store yet.")
    }

    @Test("Storage: sharing, embedded and pre-LP6 records, missing and damaged histories, unreferenced ones, and the bytes")
    func storageSummary() throws {
        let shared = try Self.record(hour: 10)
        let embedded = try Self.record(hour: 11)
        let orphan = try Self.record(hour: 12, lastNightHours: 5)
        let split = try #require(shared.storageForm())
        let orphanSplit = try #require(orphan.storageForm())
        let unreferenced = try #require(try Self.record(hour: 13, lastNightHours: 6).storageForm()).sleepHistory
        let bare = IssuedForecast(
            issuedAt: shared.issuedAt, issueSlot: shared.issueSlot, targetTime: shared.targetTime, horizon: shared.horizon,
            responseWindow: shared.responseWindow, outcome: shared.outcome, predictedWeather: shared.predictedWeather,
            predictedBand: shared.predictedBand, shownWeather: shared.shownWeather, resistanceAtIssue: shared.resistanceAtIssue,
            resistanceAtTarget: shared.resistanceAtTarget, sceneVersion: shared.sceneVersion, parameters: shared.parameters, inputs: shared.inputs
        )
        let records = try [split.record, embedded, orphanSplit.record, bare].map { try CanonicalJSON.encode($0) }
        let damaged = IssuedForecast.SleepHistory(digest: orphanSplit.sleepHistory.digest, episodes: [])
        let histories = try [split.sleepHistory, unreferenced, damaged].map { try CanonicalJSON.encode($0) } + [Data("{".utf8)]
        let storage = IssuedForecastStorage.measure(records: records, histories: histories)
        #expect(storage.records == 4 && storage.sharingHistory == 2 && storage.embedded == 1 && storage.withoutInputs == 1)
        #expect(storage.unresolved == 1, "the orphan's history is only there damaged")
        #expect(storage.histories == 4 && storage.damagedHistories == 2 && storage.unreferencedHistories == 1)
        #expect(storage.recordBytes == records.map(\.count).reduce(0, +))
        #expect(storage.historyBytes == histories.map(\.count).reduce(0, +))
        #expect(storage.embeddedBytes == records[1].count && storage.sharingBytes == records[0].count + records[2].count)
        #expect(storage.sharingBytes / 2 < storage.embeddedBytes, "a sharing record is smaller than an embedded one")

        let text = IssuedForecastStorageLines.lines(storage).joined(separator: "\n")
        #expect(text.contains("Records 4: 2 share a sleep history, 1 embed their inputs (stored before 31 October 2026), 1 have none (before LP6)."))
        #expect(text.contains("Histories 4: damaged 2, named by no record 1. Records that could not be made whole: 1."))
        #expect(text.contains("⚠ Some records cannot recompute from the store"))
        #expect(IssuedForecastStorageLines.lines(IssuedForecastStorage()).last == "No issued forecasts recorded yet.")
    }

    @Test("The loader makes split records whole with their histories, keeps embedded ones, and loads check-ins and label links")
    func loaderMakesRecordsWhole() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let first = try Self.record(hour: 10)
        let second = try Self.record(hour: 11)
        let split = try #require(first.storageForm())
        try await store.appendEvent(
            cycleID: "c", kind: IssuedForecast.SleepHistory.eventKind, detail: try CanonicalJSON.encode(split.sleepHistory), at: first.issuedAt
        )
        try await store.appendEvent(cycleID: "c", kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode(split.record), at: first.issuedAt)
        try await store.appendEvent(cycleID: "c", kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode(second), at: second.issuedAt)
        for checkIn in Self.checkIns {
            try await store.appendEvent(cycleID: "c", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: checkIn.recordedAt)
        }
        let inputs = try #require(first.forecastInputs)
        let labels = ForecastLabel.checkInLabels(feel: 3, energy: 2, referenceTime: Self.at(10), inputs: inputs, checkInID: "feel.a")
            + ForecastLabel.checkInLabels(feel: 3, energy: 4, referenceTime: Self.at(9), inputs: inputs)
        for label in labels {
            try await store.appendEvent(
                cycleID: "c", kind: ForecastLabel.checkInEventKind, detail: try CanonicalJSON.encode(label), at: label.referenceTime
            )
        }

        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.issuedForecasts == [first, second], "the records as issued")
        #expect(dataset.issuedForecasts.allSatisfy { $0.recomputedWeather == $0.predictedWeather })
        #expect(dataset.issuedForecastStorage.sharingHistory == 1 && dataset.issuedForecastStorage.embedded == 1)
        #expect(dataset.issuedForecastStorage.histories == 1 && dataset.issuedForecastStorage.unresolved == 0)
        #expect(dataset.feelCheckIns == Self.checkIns)
        #expect(dataset.linkedCheckInLabelCount == 2 && dataset.forecastCheckInLabelCount == 4)
    }
}
