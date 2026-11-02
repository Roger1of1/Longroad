import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// LP6 C1 in shadow through the real store (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 6, 10 and 11): the
/// recorder writes five entries with every record; they equal the recomputation from what the store holds (the export's data);
/// and `SceneService` writes a byte-identical snapshot whatever the person's history makes the shadow block say.
/// Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("LP6: the C1 shadow block written with each issued forecast", .serialized)
struct PersonalOffsetShadowTests {

    static func at(day: Int, hour: Double) -> Date { Fixture.at(day: day, hour: hour) }

    /// Seven regular nights ending at 07:00 on `day`, the last one `lastNightHours` long.
    static func inputs(day: Int, lastNightHours: Double) -> ForecastInputs {
        var episodes: [SleepEpisode] = []
        for endDay in (day - 6)...day {
            let end = at(day: endDay, hour: 7)
            let hours = endDay == day ? lastNightHours : 8
            episodes.append(SleepEpisode(start: end.addingTimeInterval(-hours * 3_600), end: end))
        }
        return ForecastInputs(
            episodes: episodes, wakeTime: at(day: day, hour: 7), habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil,
            timezoneOffset: Fixture.offset, usesSteadyStateStart: false
        )
    }

    /// The record a snapshot written at `hour` on `day` issues (the day's timeline from the wake to wake + 16 h, as SceneService).
    static func record(day: Int, hour: Double, lastNightHours: Double) throws -> IssuedForecast {
        let inputs = Self.inputs(day: day, lastNightHours: lastNightHours)
        let end = inputs.wakeTime.addingTimeInterval(16 * 3_600)
        let timeline = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: end, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: .initial
        )
        let time = at(day: day, hour: hour)
        let base = SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: timeline.last { $0.at <= time }?.weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: time, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
        return try #require(IssuedForecast.issue(
            snapshot: snapshot, inputs: inputs, parameters: .initial, timelineEnd: end, wakeSource: .mainSleep, trigger: "postureOrPosition"
        ))
    }

    static func checkIn(day: Int, hour: Double, energy: Int?) -> FeelCheckIn {
        let time = at(day: day, hour: hour)
        return FeelCheckIn(
            id: "feel.\(Int(time.timeIntervalSince1970))", recordedAt: time, timezoneOffset: Fixture.offset, slot: .morning, feel: 3,
            energy: energy, entry: .app
        )
    }

    static func append(_ checkIn: FeelCheckIn, to store: VitalsStore) async throws {
        try await store.appendEvent(cycleID: "history", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: checkIn.recordedAt)
    }

    /// The week before Monday day −6 (days −13 to −7): forecasts at 09:00, 12:00, 15:00 and 18:00, each answered an hour later
    /// with low energy (1 or 2), plus one feeling-only check-in. `record` stores one forecast.
    static func seedHistory(store: VitalsStore, record: (IssuedForecast) async throws -> Void) async throws {
        for day in -13 ... -7 {
            for (index, hour) in [9.0, 12, 15, 18].enumerated() {
                try await record(try Self.record(day: day, hour: hour, lastNightHours: [8, 6.5, 7][index % 3]))
                try await append(Self.checkIn(day: day, hour: hour + 1, energy: 1 + index % 2), to: store)
            }
        }
        try await append(Self.checkIn(day: -8, hour: 20, energy: nil), to: store)
    }

    /// The stored records as readers see them: made whole with their sleep histories (31 October 2026, `IssuedForecastLog`).
    static func stored(_ store: VitalsStore) async throws -> [IssuedForecast] {
        try await IssuedForecastLog.all(store: store)
    }

    static func answers(_ store: VitalsStore) async throws -> [PersonalOffsetCalibration.Response] {
        try await store.events(kind: FeelCheckIn.eventKind).compactMap { event -> PersonalOffsetCalibration.Response? in
            let checkIn = try CanonicalJSON.decode(FeelCheckIn.self, from: event.detail)
            return checkIn.energy.map {
                PersonalOffsetCalibration.Response(id: checkIn.id, observedAt: checkIn.recordedAt, availableAt: checkIn.recordedAt, energy: $0)
            }
        }
    }

    @Test("Each record gets five C1 entries; the first week has none to learn from (F0-fixed); the next week's entries equal the recomputation from the store")
    func entriesThroughTheStore() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        try await Self.seedHistory(store: store) { record in
            #expect(await recorder.record(record, cycleID: "history", admit: { true }))
        }
        let history = try await Self.stored(store)
        #expect(history.count == 28)
        for record in history {
            let entries = try #require(record.shadowForecasts)
            #expect(entries.map(\.candidateID) == SceneConstants.Forecast.PersonalOffset.candidates.map(\.id))
            #expect(entries.allSatisfy { $0.band == record.referenceForecast?.band && $0.auxiliary.personalOffset?.deltaSteps == 0 })
            #expect(entries.allSatisfy { $0.auxiliary.personalOffset?.trainingCount == 0 }, "no answer before Monday day −13")
        }

        // Monday day −6, 10:00: the week's estimate learns from the 28 answered forecasts of the week before.
        let monday = try Self.record(day: -6, hour: 10, lastNightHours: 6)
        #expect(await recorder.record(monday, cycleID: "c-6", admit: { true }))
        let records = try await Self.stored(store)
        let written = try #require(records.last)
        #expect(written.issuedAt == monday.issuedAt)
        let entries = try #require(written.shadowForecasts)
        #expect(entries.allSatisfy { $0.auxiliary.personalOffset?.trainingCount == 28 && $0.auxiliary.personalOffset?.pairsWithoutInputs == 0 })
        #expect(entries.allSatisfy { $0.auxiliary.personalOffset?.estimationCutoff == Self.at(day: -6, hour: 0) })
        #expect((entries.first?.auxiliary.personalOffset?.deltaSteps ?? 0) < 0, "premise: low answers pull θ down")
        let recomputed = PersonalOffsetCalibration.recomputedShadowForecasts(
            for: written, records: records, responses: try await Self.answers(store)
        )
        #expect(recomputed == entries)

        // A second record in the same week reuses the estimate (same answers before the cutoff) and still recomputes.
        let later = try Self.record(day: -6, hour: 14, lastNightHours: 6)
        #expect(await recorder.record(later, cycleID: "c-6", admit: { true }))
        let all = try await Self.stored(store)
        let second = try #require(all.last)
        #expect(PersonalOffsetCalibration.recomputedShadowForecasts(for: second, records: all, responses: try await Self.answers(store))
            == second.shadowForecasts)
        #expect(second.shadowForecasts?.map(\.auxiliary.personalOffset?.deltaSteps) == entries.map(\.auxiliary.personalOffset?.deltaSteps))
    }

    @Test("A week with a daylight-saving change keeps one cutoff: Monday 00:00 in the zone the forecast was issued in; it recomputes offline")
    func cutoffInTheIssueZone() async throws {
        let berlin = try #require(TimeZone(identifier: "Europe/Berlin"))
        // Sunday 25 October 2026, 11:00 UTC = 12:00 CET (+1 h): Berlin left summer time at 01:00 UTC that morning.
        let sunday = Date(timeIntervalSince1970: 1_792_926_000)
        let wake = sunday.addingTimeInterval(-5 * 3_600)
        let episodes = (0..<7).map { back -> SleepEpisode in
            let end = wake.addingTimeInterval(-Double(back) * 86_400)
            return SleepEpisode(start: end.addingTimeInterval(-8 * 3_600), end: end)
        }.reversed()
        let inputs = ForecastInputs(
            episodes: Array(episodes), wakeTime: wake, habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil, timezoneOffset: 3_600,
            usesSteadyStateStart: false
        )
        let end = wake.addingTimeInterval(16 * 3_600)
        let timeline = WeatherForecaster.timeline(
            from: wake, until: end, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: .initial
        )
        let base = SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: timeline.last { $0.at <= sunday }?.weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: sunday, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
        let issued = try #require(IssuedForecast.issue(
            snapshot: snapshot, inputs: inputs, parameters: .initial, timelineEnd: end, wakeSource: .mainSleep, trigger: "postureOrPosition"
        ))
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        #expect(await recorder.record(issued, cycleID: "c", timeZone: berlin, admit: { true }))
        let written = try #require(try await Self.stored(store).last)
        let entries = try #require(written.shadowForecasts)
        // Monday 19 October 00:00 CEST (18 October 22:00 UTC), the Saturday's cutoff too; the issue-time offset would give 23:00.
        #expect(Set(entries.compactMap { $0.auxiliary.personalOffset?.estimationCutoff }) == [Date(timeIntervalSince1970: 1_792_360_800)])
        #expect(entries.allSatisfy { $0.version == SceneConstants.Forecast.PersonalOffset.candidateVersion })
        #expect(PersonalOffsetCalibration.recomputedShadowForecasts(for: written, records: [written], responses: []) == entries)
    }

    @Test("The encrypted backup carries the LP6 fields unchanged, and the C1 entries recompute from the restored store")
    func encryptedBackupCarriesTheFields() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        try await Self.seedHistory(store: store) { record in
            _ = await recorder.record(record, cycleID: "history", admit: { true })
        }
        _ = await recorder.record(try Self.record(day: -6, hour: 10, lastNightHours: 6), cycleID: "c-6", admit: { true })
        let original = try await Self.stored(store)
        #expect(original.count == 29)

        let sealed = try VitalsExport.encrypt(try await store.exportEnvelope(), passphrase: "lp6", iterations: 1_000)
        let restored = try Fixture.makeStore()
        _ = try await restored.importEnvelope(try VitalsExport.decrypt(sealed, passphrase: "lp6"))
        let records = try await Self.stored(restored)
        #expect(records == original)
        let last = try #require(records.last)
        #expect(last.forecastInputs != nil && last.referenceForecast != nil && last.issueTrigger == "postureOrPosition")
        #expect(last.shadowForecasts?.count == 5)
        #expect(PersonalOffsetCalibration.recomputedShadowForecasts(for: last, records: records, responses: try await Self.answers(restored))
            == last.shadowForecasts)
    }

    @Test("A record without stored inputs gets no shadow block; a taken slot still writes nothing")
    func withoutInputsAndTakenSlot() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        let full = try Self.record(day: 0, hour: 10, lastNightHours: 8)
        let bare = IssuedForecast(
            issuedAt: full.issuedAt, issueSlot: full.issueSlot, targetTime: full.targetTime, horizon: full.horizon,
            responseWindow: full.responseWindow, outcome: full.outcome, predictedWeather: full.predictedWeather,
            predictedBand: full.predictedBand, shownWeather: full.shownWeather, resistanceAtIssue: full.resistanceAtIssue,
            resistanceAtTarget: full.resistanceAtTarget, sceneVersion: full.sceneVersion, parameters: full.parameters, inputs: full.inputs
        )
        #expect(await recorder.record(bare, cycleID: "c0", admit: { true }))
        #expect(await recorder.record(full, cycleID: "c0", admit: { true }) == false, "the slot is taken")
        #expect(try await Self.stored(store) == [bare])
    }

    @Test("SceneService: the record carries the full inputs, F0-fixed, the trigger and five entries; the snapshot is byte-identical with or without a history that moves δ")
    func snapshotIndependentOfHistory() async throws {
        let plain = try await SceneServiceTests.Harness()
        let trained = try await SceneServiceTests.Harness()
        let trainedRecorder = IssuedForecastRecorder(store: trained.store)
        try await Self.seedHistory(store: trained.store) { record in
            _ = await trainedRecorder.record(record, cycleID: "history", admit: { true })
        }
        for harness in [plain, trained] {
            try await harness.seedNormalDay()
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
            try await harness.service.refreshAfterSettlement()
        }
        let plainRow = try await plain.latestSnapshot().row
        let trainedRow = try await trained.latestSnapshot().row
        #expect(plainRow.payload == trainedRow.payload, "the shadow block never reaches the snapshot")
        #expect(plainRow.generatedAt == trainedRow.generatedAt)

        let issuedAt = Fixture.at(day: 0, hour: 10)
        let plainRecord = try #require(try await Self.stored(plain.store).last)
        let trainedRecord = try #require(try await Self.stored(trained.store).last)
        #expect(plainRecord.issuedAt == issuedAt && trainedRecord.issuedAt == issuedAt)
        let inputs = try #require(await plain.service.currentForecastInputs())
        #expect(plainRecord.forecastInputs == inputs)
        #expect(plainRecord.inputsAvailableAt == issuedAt)
        #expect(plainRecord.issueTrigger == "settlement")
        #expect(plainRecord.referenceForecast?.parameters == .initial)
        let plainEntries = try #require(plainRecord.shadowForecasts)
        #expect(plainEntries.count == 5)
        #expect(plainEntries.allSatisfy { $0.auxiliary.personalOffset?.deltaSteps == 0 && $0.band == plainRecord.referenceForecast?.band })
        // Same display record, different shadow block.
        #expect(trainedRecord.predictedWeather == plainRecord.predictedWeather)
        #expect(trainedRecord.withShadowForecasts(nil) == plainRecord.withShadowForecasts(nil))
        let trainedEntries = try #require(trainedRecord.shadowForecasts)
        #expect(trainedEntries.contains { ($0.auxiliary.personalOffset?.deltaSteps ?? 0) != 0 }, "premise: the history moves δ")
    }
}
