import Foundation
import Testing
import TestSupport
import VitalsCore

/// The observation payloads (the JSON inside each raw observation, `observations[].payload` in a backup) against their
/// Longroad-owned schema, `docs/schemas/observation-payloads.schema.json` (TS-5, 3 November 2026).
///
/// Runs on Linux and on the Mac: the records are VitalsCore types and the store's payload coder is a plain `JSONEncoder`, used
/// here as `VitalsStore` uses it. `ObservationPayloadStoreTests` (Mac only) validates what a real store writes. What it keeps
/// honest: every representative record encodes to a payload its kind's definition accepts; together they exercise every member
/// and closed-set value; the closed sets are the production enums and the kinds the envelope names; the committed samples still
/// decode to exactly their records and validate; dates count from 2001; and the schema rejects the changes that would break
/// stored records.
@Suite("Export schemas: the observation payloads")
struct ObservationPayloadSchemaTests {

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.observationPayloads)
    }

    private static func pointer(_ kind: String) -> String {
        "#/$defs/" + kind
    }

    @Test("The schema loads (every keyword implemented), has an $id, documents every member, and defines every observation kind")
    func schemaIsCompleteAndDocumented() throws {
        let schema = try Self.schema()
        #expect(schema.id == "urn:longroad:schema:observation-payloads:6")
        #expect(schema.undocumentedProperties().isEmpty, "members without a description: \(schema.undocumentedProperties())")
        // The root's branches are exactly the envelope's observation kinds, in its order (pinned to `ObservationKind` on the Mac).
        let branches = try #require(schema.root.objectValue?["anyOf"]?.arrayValue).compactMap { $0.objectValue?["$ref"]?.stringValue }
        #expect(branches == BackupEnvelopeSamples.observationKinds.map(Self.pointer))
        let envelope = try ExportSchemaFiles.schema(ExportSchemaFiles.backupEnvelope)
        let kinds = try #require(envelope.resolve("#/$defs/observation/properties/kind")?.objectValue?["enum"]?.arrayValue)
        #expect(kinds.compactMap(\.stringValue) == BackupEnvelopeSamples.observationKinds)
    }

    @Test("Every representative record, encoded by the store's coder, is accepted by its kind's definition, and by the root")
    func representativePayloadsValidate() throws {
        let schema = try Self.schema()
        for (kind, name, payload) in try ObservationPayloadSamples.representatives() {
            let json = try JSONValue(parsing: payload)
            let failures = try schema.validate(json, at: Self.pointer(kind))
            #expect(failures.isEmpty, "\(name): \(failures)")
            #expect(try schema.validate(json).isEmpty, "\(name) against the root")
            // Another kind's definition refuses it: the definitions do not overlap, so the kind decides.
            for other in BackupEnvelopeSamples.observationKinds where other != kind {
                #expect(try !schema.validate(json, at: Self.pointer(other)).isEmpty, "\(name) is also a valid \(other)")
            }
        }
    }

    @Test("The representative records and the committed samples exercise every member (present and, if optional, absent) and every closed-set value")
    func everyMemberAndValueIsExercised() throws {
        let schema = try Self.schema()
        var coverage = JSONSchemaCoverage()
        for (kind, _, payload) in try ObservationPayloadSamples.representatives() {
            _ = try schema.validate(JSONValue(parsing: payload), at: Self.pointer(kind), coverage: &coverage)
        }
        for sample in ObservationPayloadSamples.committed() {
            _ = try schema.validate(JSONValue(parsing: ExportSchemaFiles.data(sample.file)), at: Self.pointer(sample.kind), coverage: &coverage)
        }
        var uncovered: [String] = []
        for kind in BackupEnvelopeSamples.observationKinds {
            uncovered += schema.uncovered(by: coverage, from: Self.pointer(kind))
        }
        #expect(uncovered.isEmpty, "\(uncovered.joined(separator: "\n"))")
    }

    @Test("The schema's closed sets are the production ones: score states, workout sources, activity kinds")
    func closedSetsMatchTheProductionTypes() throws {
        let schema = try Self.schema()
        func strings(_ pointer: String) throws -> [String] {
            try #require(schema.resolve(pointer)?.objectValue?["enum"]?.arrayValue, "no enum at \(pointer)").compactMap(\.stringValue)
        }
        #expect(try strings("#/$defs/scoreState") == ScoreState.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/workout/properties/source") == WorkoutSource.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/workout/properties/activityKind") == WorkoutActivityKind.allCases.map(\.rawValue))
        // An Apple night's cycle id is its prefix and anchor day.
        let pattern = try #require(schema.resolve("#/$defs/appleNight/properties/cycleID")?.objectValue?["pattern"]?.stringValue)
        #expect(pattern.hasPrefix("^" + AppleNightRecord.cycleIDPrefix))
    }

    @Test("The committed samples decode with the store's decoder to exactly their records, validate, and round-trip (backward compatibility)")
    func committedSamplesDecodeAndValidate() throws {
        let schema = try Self.schema()
        for sample in ObservationPayloadSamples.committed() {
            let data = try ExportSchemaFiles.data(sample.file)
            #expect(try sample.decodesToItsValue(data), "\(sample.file) no longer decodes to its record")
            let failures = try schema.validate(JSONValue(parsing: data), at: Self.pointer(sample.kind))
            #expect(failures.isEmpty, "\(sample.file): \(failures)")
            // The store's encoder writes the same JSON value (member order aside): the sample is what it writes.
            #expect(try JSONValue(parsing: sample.payload()).isSchemaEqual(to: JSONValue(parsing: data)), "\(sample.file) does not round-trip")
        }
    }

    @Test("Dates count seconds from 2001-01-01, not from 1970 like the envelope around them")
    func datesCountFrom2001() throws {
        let start = Date(timeIntervalSince1970: 1_793_318_400)   // 2026-10-30T00:00:00Z
        let cycle = CycleRecord(cycleID: CycleID("epoch"), start: start, end: nil, timezoneOffset: 0, strain: nil, scoreState: .scored, updatedAt: start)
        let json = try JSONValue(parsing: ObservationPayloadSamples.encoder().encode(cycle))
        let since2001: Double = 1_793_318_400 - 978_307_200
        #expect(json.objectValue?["start"]?.numberValue?.value == since2001)
        let sample = try JSONValue(parsing: ExportSchemaFiles.data("examples/payload.cycle.json"))
        #expect(sample.objectValue?["start"]?.numberValue?.value == ObservationPayloadSamples.committedCycle().start.timeIntervalSinceReferenceDate)
    }

    @Test("A non-finite double cannot be stored: the store's encoder refuses it, so no payload holds one")
    func nonFiniteValuesAreNeverStored() {
        let base = ObservationPayloadSamples.committedRecovery()
        let record = RecoveryRecord(
            cycleID: base.cycleID, sleepID: base.sleepID, scoreState: base.scoreState, userCalibrating: false,
            restingHeartRate: .nan, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: base.updatedAt
        )
        #expect(throws: (any Error).self) { _ = try ObservationPayloadSamples.encoder().encode(record) }
    }

    @Test("The schema rejects the changes that would break a stored record or its reader")
    func schemaRejectsBreakingChanges() throws {
        let schema = try Self.schema()
        let night = try JSONValue(parsing: ExportSchemaFiles.data("examples/payload.appleNight.json"))
        let recovery = try JSONValue(parsing: ExportSchemaFiles.data("examples/payload.recovery.json"))
        let mutations: [(name: String, kind: String, value: JSONValue, expected: String)] = try [
            ("a member renamed", "recovery", recovery.renamingMember(at: [], from: "hrvRMSSD", to: "hrvRmssd"), "hrvRmssd"),
            ("a required member dropped", "recovery", recovery.removingMember(at: [], "userCalibrating"), "userCalibrating"),
            ("an unknown score state", "recovery", recovery.settingMember(at: [], "scoreState", .string("scored")), "scoreState"),
            ("a date as ISO 8601 text", "recovery", recovery.settingMember(at: [], "updatedAt", .string("2026-10-30T00:00:00Z")), "updatedAt"),
            ("a non-finite value as a string", "recovery", recovery.settingMember(at: [], "restingHeartRate", .string("nan")), "restingHeartRate"),
            ("an unplanned member", "appleNight", night.settingMember(at: [], "hrvSource", .string("watch")), "hrvSource"),
            ("a session member dropped", "appleNight", night.removingMember(at: ["main"], "anchorDay"), "anchorDay"),
            ("a count with a fraction", "appleNight", night.settingMember(at: [], "heartBucketCount", .number(JSONNumber(text: "92.5", value: 92.5))), "heartBucketCount"),
            ("a coverage above 1", "appleNight", night.settingMember(at: ["quality", "heartRateCoverage"], "whole", .number(JSONNumber(2))), "whole"),
            ("a cycle id without the Apple prefix", "appleNight", night.settingMember(at: [], "cycleID", .string("2026-10-31")), "cycleID"),
        ]
        for mutation in mutations {
            let failures = try schema.validate(mutation.value, at: Self.pointer(mutation.kind))
            #expect(!failures.isEmpty, "\(mutation.name) was accepted")
            #expect(failures.contains { $0.description.contains(mutation.expected) }, "\(mutation.name): \(failures)")
        }
    }
}
