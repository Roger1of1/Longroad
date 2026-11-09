import FocusSession
import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import Storage

/// The backup envelope against its Longroad-owned schema, `docs/schemas/backup-envelope.schema.json` (TS-5).
///
/// Runs on Linux and on the Mac: `ExportEnvelope`'s Codable types are Foundation only, and the archive's JSON settings are
/// replicated in `BackupArchiveJSON` (pinned to `VitalsExport` by the Mac-only `BackupContainerSchemaTests`). What it keeps
/// honest: every representative envelope encodes to JSON the schema accepts; together they exercise every member and every
/// closed-set value the schema names; the closed sets are the production enums; the committed samples (one per format version
/// the app has written) still decode to exactly what they were written from and still validate; and the schema rejects the
/// changes that would break old backups (a renamed or dropped member, a wrong type, an unknown value).
@Suite("Export schemas: the backup envelope")
struct BackupEnvelopeSchemaTests {

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.backupEnvelope)
    }

    private static func encoded(_ envelope: ExportEnvelope) throws -> JSONValue {
        try JSONValue(parsing: BackupArchiveJSON.encoder().encode(envelope))
    }

    private static func sample(_ name: String) throws -> JSONValue {
        try JSONValue(parsing: ExportSchemaFiles.data(name))
    }

    /// The committed samples with the envelope each must decode to.
    private static func committedSamples() -> [(file: String, envelope: ExportEnvelope)] {
        [
            (ExportSchemaFiles.Sample.backupSchemaVersion1, GoldenVector.envelope()),
            (ExportSchemaFiles.Sample.backupSchemaVersion4, GoldenVectorAppState.envelope()),
            (ExportSchemaFiles.Sample.backupSchemaVersion5, BackupEnvelopeSamples.schemaVersion5Sample()),
            (ExportSchemaFiles.Sample.backupSchemaVersion6, BackupEnvelopeSamples.schemaVersion6Sample()),
        ]
    }

    @Test("The schema loads (every keyword implemented), has an $id, and documents every member")
    func schemaIsCompleteAndDocumented() throws {
        let schema = try Self.schema()
        #expect(schema.id == "urn:longroad:schema:backup-envelope:6")
        #expect(schema.undocumentedProperties().isEmpty, "members without a description: \(schema.undocumentedProperties())")
    }

    @Test("Every representative envelope encodes to JSON the schema accepts")
    func representativeEnvelopesValidate() throws {
        let schema = try Self.schema()
        for (name, envelope) in BackupEnvelopeSamples.all() {
            let failures = try schema.validate(Self.encoded(envelope))
            #expect(failures.isEmpty, "\(name): \(failures)")
        }
    }

    @Test("The representative envelopes and the committed samples exercise every member (present and, if optional, absent) and every closed-set value")
    func everyMemberAndValueIsExercised() throws {
        let schema = try Self.schema()
        var coverage = JSONSchemaCoverage()
        for (_, envelope) in BackupEnvelopeSamples.all() {
            _ = try schema.validate(Self.encoded(envelope), coverage: &coverage)
        }
        for (file, _) in Self.committedSamples() {
            _ = try schema.validate(Self.sample(file), coverage: &coverage)
        }
        let uncovered = schema.uncovered(by: coverage)
        #expect(uncovered.isEmpty, "\(uncovered.joined(separator: "\n"))")
    }

    @Test("The schema's closed sets are the production ones: tiers, context labels, focus kinds, end reasons, rating range, the schema major")
    func closedSetsMatchTheProductionTypes() throws {
        let schema = try Self.schema()
        func values(_ pointer: String) throws -> [JSONValue] {
            try #require(schema.resolve(pointer)?.objectValue?["enum"]?.arrayValue, "no enum at \(pointer)")
        }
        func strings(_ pointer: String) throws -> [String] {
            try values(pointer).compactMap(\.stringValue)
        }
        #expect(try values("#/$defs/statusTier").compactMap { $0.numberValue.map { Int($0.value) } } == StatusTier.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/settlement/properties/contextLabels/items") == ContextLabel.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/focusSession/properties/kind") == FocusKind.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/focusSession/properties/endReason") == EndReason.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/observation/properties/kind") == BackupEnvelopeSamples.observationKinds)
        #expect(try strings("#/$defs/settlement/properties/dataQuality") == BackupEnvelopeSamples.dataQualities)
        let rating = try #require(schema.resolve("#/$defs/focusSession/properties/selfRating")?.objectValue)
        #expect(rating["minimum"]?.numberValue?.value == Double(FocusConstants.ratingRange.lowerBound))
        #expect(rating["maximum"]?.numberValue?.value == Double(FocusConstants.ratingRange.upperBound))
        // The highest schemaVersion the schema accepts is the one this version writes (`BackupContainerSchemaTests` pins it to
        // `VitalsSchema` on the Mac): a new store major must update the schema in the same commit.
        let version = try #require(schema.resolve("#/properties/schemaVersion")?.objectValue)
        #expect(version["maximum"]?.numberValue?.value == 6 && version["minimum"]?.numberValue?.value == 1)
    }

    @Test("The committed samples decode to exactly what they were written from, and validate (backward compatibility)")
    func committedSamplesDecodeAndValidate() throws {
        let schema = try Self.schema()
        for (file, expected) in Self.committedSamples() {
            let data = try ExportSchemaFiles.data(file)
            let decoded = try BackupArchiveJSON.decoder().decode(ExportEnvelope.self, from: data)
            #expect(decoded == expected, "\(file) no longer decodes to its envelope")
            let failures = try schema.validate(JSONValue(parsing: data))
            #expect(failures.isEmpty, "\(file): \(failures)")
            // Encoding what it decoded to gives the same JSON value (member order aside), but for the tables a sample predates,
            // which come back as empty arrays: nothing is lost on the way in.
            let original = try JSONValue(parsing: data)
            let originalKeys = Set(original.objectValue?.keys ?? [])
            let reencoded = try #require(Self.encoded(decoded).objectValue)
            let added = reencoded.members.filter { !originalKeys.contains($0.key) }
            #expect(added.allSatisfy { $0.value == .array([]) }, "\(file): \(added.map(\.key))")
            let comparable = JSONValue.object(JSONObject(members: reencoded.members.filter { originalKeys.contains($0.key) }))
            #expect(comparable.isSchemaEqual(to: original), "\(file) does not round-trip")
        }
    }

    @Test("Every table the current writer has is written even when empty; the optional groups are left out when nil")
    func currentWriterAlwaysWritesItsTables() throws {
        let empty = try #require(Self.encoded(BackupEnvelopeSamples.empty()).objectValue)
        #expect(Set(empty.keys) == [
            "schemaVersion", "engineVersion", "exportedAt", "observations", "settlements", "events", "journalTags", "sceneSnapshots",
            "focusSessions", "experimentUnits",
        ])
        let appState = try #require(Self.encoded(BackupEnvelopeSamples.emptyAppState()).objectValue?["appState"]?.objectValue)
        #expect(appState.members.isEmpty)
    }

    @Test("Non-finite doubles travel as the strings +inf, -inf and nan, and decode back")
    func nonFiniteDoublesAreStrings() throws {
        let envelope = BackupEnvelopeSamples.full()
        let json = try Self.encoded(envelope)
        let settlement = try #require(json.objectValue?["settlements"]?.arrayValue?.last?.objectValue)
        #expect(settlement["microlives"] == .string("nan"))
        #expect(settlement["microlivesLower"] == .string("-inf"))
        #expect(settlement["microlivesUpper"] == .string("+inf"))
        let decoded = try BackupArchiveJSON.decoder().decode(ExportEnvelope.self, from: BackupArchiveJSON.encoder().encode(envelope))
        let row = try #require(decoded.settlements.last)
        #expect(row.microlives.isNaN && row.microlivesLower == -.infinity && row.microlivesUpper == .infinity)
    }

    @Test("The schema rejects the changes that would break an old backup or an old reader")
    func schemaRejectsBreakingChanges() throws {
        let schema = try Self.schema()
        let base = try Self.encoded(BackupEnvelopeSamples.full(nonFinite: false))
        let mutations: [(name: String, value: JSONValue, expected: String)] = try [
            ("a settlement member renamed", base.renamingMember(at: ["settlements", 0], from: "microlives", to: "microLives"), "microlives"),
            ("an age column dropped", base.removingMember(at: ["settlements", 0, "ageColumns"], "ageLine"), "ageLine"),
            ("an unknown top-level member", base.settingMember(at: [], "backupFormat", .number(JSONNumber(2))), "backupFormat"),
            ("a tier as a string", base.settingMember(at: ["settlements", 0], "statusTier", .string("2")), "statusTier"),
            ("a tier out of range", base.settingMember(at: ["settlements", 0], "statusTier", .number(JSONNumber(4))), "statusTier"),
            ("an unknown data quality", base.settingMember(at: ["settlements", 0], "dataQuality", .string("excellent")), "dataQuality"),
            ("an unknown context label", base.settingMember(at: ["settlements", 0], "contextLabels", .array([.string("HOLIDAY")])), "contextLabels"),
            ("a payload that is not base64", base.settingMember(at: ["observations", 1], "payload", .string("{\"id\":1}")), "payload"),
            ("a date as ISO 8601 text", base.settingMember(at: [], "exportedAt", .string("2026-11-02T00:00:00Z")), "exportedAt"),
            ("a newer schema major", base.settingMember(at: [], "schemaVersion", .number(JSONNumber(7))), "schemaVersion"),
            ("a seed as a JSON number", base.settingMember(at: ["appState"], "engineSeed", .number(JSONNumber(42))), "engineSeed"),
            ("a negative seed", base.settingMember(at: ["appState"], "engineSeed", .string("-1")), "engineSeed"),
            ("a rating of 6", base.settingMember(at: ["focusSessions", 0], "selfRating", .number(JSONNumber(6))), "selfRating"),
            ("a required table dropped", base.removingMember(at: [], "journalTags"), "journalTags"),
        ]
        #expect(try schema.validate(base).isEmpty)
        for mutation in mutations {
            let failures = try schema.validate(mutation.value)
            #expect(!failures.isEmpty, "\(mutation.name) was accepted")
            #expect(failures.contains { $0.description.contains(mutation.expected) }, "\(mutation.name): \(failures)")
        }
    }
}

// MARK: - Editing parsed JSON (test helpers)

/// A step into a JSON value: a member name or an array index.
protocol JSONPathStep: Sendable {}
extension String: JSONPathStep {}
extension Int: JSONPathStep {}

extension JSONValue {
    struct EditError: Error, CustomStringConvertible {
        let description: String
    }

    /// This value with the object at `path` changed by `edit`.
    func editingObject(at path: [any JSONPathStep], _ edit: ([JSONObject.Member]) throws -> [JSONObject.Member]) throws -> JSONValue {
        guard let step = path.first else {
            guard let object = objectValue else { throw EditError(description: "not an object: \(brief)") }
            return .object(JSONObject(members: try edit(object.members)))
        }
        let rest = Array(path.dropFirst())
        switch (self, step) {
        case (.object(let object), let name as String):
            guard object[name] != nil else { throw EditError(description: "no member \(name)") }
            return .object(JSONObject(members: try object.members.map { member in
                member.key == name ? JSONObject.Member(key: name, value: try member.value.editingObject(at: rest, edit)) : member
            }))
        case (.array(var items), let index as Int):
            guard items.indices.contains(index) else { throw EditError(description: "no item \(index)") }
            items[index] = try items[index].editingObject(at: rest, edit)
            return .array(items)
        default:
            throw EditError(description: "cannot step into \(brief) with \(step)")
        }
    }

    func settingMember(at path: [any JSONPathStep], _ name: String, _ value: JSONValue) throws -> JSONValue {
        try editingObject(at: path) { members in
            members.contains { $0.key == name }
                ? members.map { $0.key == name ? JSONObject.Member(key: name, value: value) : $0 }
                : members + [JSONObject.Member(key: name, value: value)]
        }
    }

    func removingMember(at path: [any JSONPathStep], _ name: String) throws -> JSONValue {
        try editingObject(at: path) { members in
            guard members.contains(where: { $0.key == name }) else { throw EditError(description: "no member \(name)") }
            return members.filter { $0.key != name }
        }
    }

    func renamingMember(at path: [any JSONPathStep], from old: String, to new: String) throws -> JSONValue {
        try editingObject(at: path) { members in
            guard members.contains(where: { $0.key == old }) else { throw EditError(description: "no member \(old)") }
            return members.map { $0.key == old ? JSONObject.Member(key: new, value: $0.value) : $0 }
        }
    }
}
