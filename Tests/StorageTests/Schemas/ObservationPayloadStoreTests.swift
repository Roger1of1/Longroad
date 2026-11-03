import Foundation
import SwiftData
import Testing
import TestSupport
import VitalsCore
@testable import Storage

/// What a real store writes into each observation's payload, against `docs/schemas/observation-payloads.schema.json` (TS-5,
/// 3 November 2026). **Mac only** (SwiftData), so tools/linux-check does not compile it; `ObservationPayloadSchemaTests` checks
/// the same records with the store's coder on Linux too.
///
/// Every representative record of a kind the store ingests (all but `workout`, which no build stores) goes in through its
/// `ingest` function and comes back out through `exportEnvelope`, the backup's own path: each payload validates against its
/// kind's definition, decodes to the record, and has the same JSON value as the store's coder in `ObservationPayloadSamples`.
@Suite("Export schemas: the observation payloads a store writes (Mac)", .serialized)
struct ObservationPayloadStoreTests {

    private static let fetchedAt = Date(timeIntervalSince1970: 1_793_700_000)

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.observationPayloads)
    }

    /// One store per kind's records, so records sharing an external id (a cycle and its recovery) do not meet.
    private static func exported(_ ingest: (VitalsStore) async throws -> Void) async throws -> [ExportEnvelope.Observation] {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await ingest(store)
        return try await store.exportEnvelope().observations
    }

    @Test("Every payload a store writes for the six stored kinds validates against its kind and decodes to its record")
    func storedPayloadsValidate() async throws {
        let schema = try Self.schema()
        let at = Self.fetchedAt
        var observations: [ExportEnvelope.Observation] = []
        for record in ObservationPayloadSamples.cycles() {
            observations += try await Self.exported { _ = try await $0.ingest(cycle: record, fetchedAt: at) }
        }
        for record in ObservationPayloadSamples.sleeps() {
            observations += try await Self.exported { _ = try await $0.ingest(sleep: record, fetchedAt: at) }
        }
        for record in ObservationPayloadSamples.recoveries() {
            observations += try await Self.exported { _ = try await $0.ingest(recovery: record, fetchedAt: at) }
        }
        for record in ObservationPayloadSamples.whoopWorkouts() {
            observations += try await Self.exported { _ = try await $0.ingest(whoopWorkout: record, fetchedAt: at) }
        }
        for record in ObservationPayloadSamples.appleDailies() {
            observations += try await Self.exported { _ = try await $0.ingest(appleDaily: record, fetchedAt: at) }
        }
        for record in ObservationPayloadSamples.appleNights() {
            observations += try await Self.exported { _ = try await $0.ingest(appleNight: record, fetchedAt: at) }
        }
        let expected = try ObservationPayloadSamples.representatives().filter { $0.kind != ObservationKind.workout.rawValue }
        #expect(observations.map(\.kind) == expected.map(\.kind))
        for (observation, representative) in zip(observations, expected) {
            let json = try JSONValue(parsing: observation.payload)
            let failures = try schema.validate(json, at: "#/$defs/" + observation.kind)
            #expect(failures.isEmpty, "\(representative.name): \(failures)")
            #expect(json.isSchemaEqual(to: try JSONValue(parsing: representative.payload)), "\(representative.name): the store wrote another value")
        }
        // Decoding with the store's own reader gives the records back.
        let decoder = ObservationPayloadSamples.decoder()
        let nights = observations.filter { $0.kind == ObservationKind.appleNight.rawValue }
        #expect(try nights.map { try decoder.decode(AppleNightRecord.self, from: $0.payload) } == ObservationPayloadSamples.appleNights())
    }

    @Test("Every committed sample, stored through the backup import, comes back out with the same JSON value")
    func committedSamplesSurviveTheStore() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let at = Self.fetchedAt
        let samples = ObservationPayloadSamples.committed()
        var observations: [ExportEnvelope.Observation] = []
        for (index, sample) in samples.enumerated() {
            observations.append(ExportEnvelope.Observation(
                kind: sample.kind, externalID: "sample-\(index)", payload: try ExportSchemaFiles.data(sample.file),
                observedAt: at.addingTimeInterval(Double(index)), fetchedAt: at, sourceUpdatedAt: at
            ))
        }
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: at, observations: observations,
            settlements: [], events: [], journalTags: []
        )
        _ = try await store.importEnvelope(envelope)
        let exported = try await store.exportEnvelope().observations
        #expect(exported.count == samples.count)
        for (sample, observation) in zip(samples, exported) {
            #expect(observation.payload == (try ExportSchemaFiles.data(sample.file)), "\(sample.file): the backup carries payloads verbatim")
        }
    }
}
