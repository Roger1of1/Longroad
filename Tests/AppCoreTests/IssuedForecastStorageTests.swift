import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// The stored form of issued forecasts (31 October 2026, `IssuedForecast+SleepHistory`) through the real store: the recorder keeps
/// each distinct sleep history once per cycle and the records without their episodes; `IssuedForecastLog` gives back the records as
/// issued; records stored whole before then still read and recompute; the encrypted backup carries the histories.
/// Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("Issued forecasts: sleep histories stored once, records whole again on reading", .serialized)
struct IssuedForecastStorageTests {

    typealias Shadow = PersonalOffsetShadowTests

    static func historyEvents(_ store: VitalsStore) async throws -> [EventLogSnapshot] {
        try await store.events(kind: IssuedForecast.SleepHistory.eventKind)
    }

    @Test("A record is stored without its episodes; one history per distinct set and cycle; reading gives back the records as issued")
    func splitAndRejoin() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        // Day 0: two slots with the same seven nights, then a third with another last night (a different set).
        let first = try Shadow.record(day: 0, hour: 10, lastNightHours: 8)
        let second = try Shadow.record(day: 0, hour: 12, lastNightHours: 8)
        let other = try Shadow.record(day: 0, hour: 14, lastNightHours: 6)
        for record in [first, second, other] {
            #expect(await recorder.record(record, cycleID: "c0", admit: { true }))
        }
        // The next cycle: the same set as `first` gets its own copy on that cycle.
        let nextCycle = try Shadow.record(day: 0, hour: 16, lastNightHours: 8)
        #expect(await recorder.record(nextCycle, cycleID: "c1", admit: { true }))

        let histories = try await Self.historyEvents(store)
        #expect(histories.map(\.cycleID) == ["c0", "c0", "c1"])
        #expect(histories.map(\.recordedAt) == [first.issuedAt, other.issuedAt, nextCycle.issuedAt], "stored at the first use")
        let decodedHistories = try histories.map { try CanonicalJSON.decode(IssuedForecast.SleepHistory.self, from: $0.detail) }
        #expect(decodedHistories.allSatisfy { $0.isIntact })
        #expect(decodedHistories.map(\.episodes) == [first, other, nextCycle].map { $0.forecastInputs?.episodes ?? [] })

        let events = try await store.events(kind: IssuedForecast.eventKind)
        #expect(events.count == 4)
        for event in events {
            let text = String(decoding: event.detail, as: UTF8.self)
            #expect(!text.contains("\"forecastInputs\""), "the episodes are not repeated in the record")
            let raw = try CanonicalJSON.decode(IssuedForecast.self, from: event.detail)
            #expect(raw.awaitsSleepHistory && raw.sharedSleepInputs?.sleepEpisodeCount == 7)
        }

        let whole = try await IssuedForecastLog.all(store: store)
        #expect(whole.count == 4)
        #expect(whole.map { $0.withShadowForecasts(nil) } == [first, second, other, nextCycle], "the records as issued")
        #expect(whole.allSatisfy { !$0.awaitsSleepHistory && $0.shadowForecasts?.count == 5 })
        // Same canonical bytes as the record stored whole.
        for record in whole {
            let reread = try CanonicalJSON.decode(IssuedForecast.self, from: CanonicalJSON.encode(record))
            #expect(try CanonicalJSON.encode(reread) == CanonicalJSON.encode(record))
            #expect(record.recomputedWeather == record.predictedWeather)
            #expect(record.recomputedReferenceForecast == record.referenceForecast)
        }
    }

    @Test("A taken slot writes neither a record nor a history; a fence refusal writes neither")
    func takenSlotAndFence() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        #expect(await recorder.record(try Shadow.record(day: 0, hour: 10, lastNightHours: 8), cycleID: "c0", admit: { true }))
        #expect(await recorder.record(try Shadow.record(day: 0, hour: 10.25, lastNightHours: 6), cycleID: "c0", admit: { true }) == false)
        #expect(try await Self.historyEvents(store).count == 1, "the taken slot's different history is not written")
        #expect(await recorder.record(try Shadow.record(day: 0, hour: 11, lastNightHours: 6), cycleID: "c0", admit: { false }) == false)
        #expect(try await Self.historyEvents(store).count == 1)
        #expect(try await store.events(kind: IssuedForecast.eventKind).count == 1)
    }

    @Test("Records stored whole before 31 October 2026 read unchanged, train C1 next to new ones, and their pairs recompute")
    func embeddedRecordsStillRecompute() async throws {
        // The week before, with its shadow blocks and answers, then stored whole in a fresh store: the form the recorder wrote
        // until 31 October 2026.
        let store = try Fixture.makeStore()
        let seeder = IssuedForecastRecorder(store: store)
        try await Shadow.seedHistory(store: store) { record in
            _ = await seeder.record(record, cycleID: "history", admit: { true })
        }
        let embedded = try await IssuedForecastLog.all(store: store)
        #expect(embedded.count == 28)
        let legacy = try Fixture.makeStore()
        for record in embedded {
            try await legacy.appendEvent(
                cycleID: "history", kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode(record), at: record.issuedAt
            )
        }
        for event in try await store.events(kind: FeelCheckIn.eventKind) {
            try await legacy.appendEvent(cycleID: event.cycleID, kind: event.kind, detail: event.detail, at: event.recordedAt)
        }
        #expect(try await Self.historyEvents(legacy).isEmpty)
        let reread = try await IssuedForecastLog.all(store: legacy)
        #expect(reread == embedded, "embedded records read as they are")
        #expect(reread.allSatisfy { $0.forecastInputs != nil && $0.sharedSleepInputs == nil })

        // A new record on Monday learns from the 28 embedded pairs and is stored in the new form; everything recomputes.
        let recorder = IssuedForecastRecorder(store: legacy)
        #expect(await recorder.record(try Shadow.record(day: -6, hour: 10, lastNightHours: 6), cycleID: "c-6", admit: { true }))
        let records = try await IssuedForecastLog.all(store: legacy)
        let written = try #require(records.last)
        let raw = try #require(try await legacy.events(kind: IssuedForecast.eventKind).last)
        #expect(try CanonicalJSON.decode(IssuedForecast.self, from: raw.detail).awaitsSleepHistory, "the new record is split")
        let entries = try #require(written.shadowForecasts)
        #expect(entries.allSatisfy { $0.auxiliary.personalOffset?.trainingCount == 28 && $0.auxiliary.personalOffset?.pairsWithoutInputs == 0 })
        #expect(PersonalOffsetCalibration.recomputedShadowForecasts(
            for: written, records: records, responses: try await Shadow.answers(legacy)
        ) == entries)
    }

    @Test("A missing or damaged history leaves the record without inputs: counted, never guessed")
    func missingHistory() async throws {
        let store = try Fixture.makeStore()
        let issued = try Shadow.record(day: 0, hour: 10, lastNightHours: 8)
        let split = try #require(issued.storageForm())
        try await store.appendEvent(
            cycleID: "c0", kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode(split.record), at: issued.issuedAt
        )
        let alone = try await IssuedForecastLog.all(store: store)
        #expect(alone.count == 1 && alone[0].awaitsSleepHistory && alone[0].forecastInputs == nil)
        #expect(alone[0].recomputedWeather == nil)

        // A damaged copy (its content no longer matches its digest) is not used either.
        let damaged = IssuedForecast.SleepHistory(
            digest: split.sleepHistory.digest, episodes: Array(split.sleepHistory.episodes.dropLast())
        )
        try await store.appendEvent(
            cycleID: "c0", kind: IssuedForecast.SleepHistory.eventKind, detail: try CanonicalJSON.encode(damaged), at: issued.issuedAt
        )
        #expect(try await IssuedForecastLog.all(store: store).first?.awaitsSleepHistory == true)

        // The history on another cycle is still found (the second read takes every history).
        try await store.appendEvent(
            cycleID: "elsewhere", kind: IssuedForecast.SleepHistory.eventKind, detail: try CanonicalJSON.encode(split.sleepHistory),
            at: issued.issuedAt
        )
        #expect(try await IssuedForecastLog.all(store: store) == [issued])
    }

    @Test("The encrypted backup carries the histories: the restored store gives back the same whole records, which recompute")
    func backupCarriesHistories() async throws {
        let store = try Fixture.makeStore()
        let recorder = IssuedForecastRecorder(store: store)
        try await Shadow.seedHistory(store: store) { record in
            _ = await recorder.record(record, cycleID: "history", admit: { true })
        }
        _ = await recorder.record(try Shadow.record(day: -6, hour: 10, lastNightHours: 6), cycleID: "c-6", admit: { true })
        let original = try await IssuedForecastLog.all(store: store)
        let histories = try await Self.historyEvents(store)
        #expect(histories.count == 22, "three distinct last nights on each of the seven seeded days, and the Monday record's set")

        let sealed = try VitalsExport.encrypt(try await store.exportEnvelope(), passphrase: "lp6", iterations: 1_000)
        let restored = try Fixture.makeStore()
        _ = try await restored.importEnvelope(try VitalsExport.decrypt(sealed, passphrase: "lp6"))
        #expect(try await Self.historyEvents(restored).map(\.detail) == histories.map(\.detail))
        let records = try await IssuedForecastLog.all(store: restored)
        #expect(records == original)
        let last = try #require(records.last)
        #expect(PersonalOffsetCalibration.recomputedShadowForecasts(for: last, records: records, responses: try await Shadow.answers(restored))
            == last.shadowForecasts)
    }
}
