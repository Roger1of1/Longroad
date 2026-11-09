import Foundation
import Testing
import TestSupport
@testable import Storage

/// The App Group values inside a backup (`appState`'s base64 members) against their Longroad-owned schema,
/// `docs/schemas/app-group-values.schema.json` (TS-5, 3 November 2026). Runs on Linux and on the Mac.
///
/// Storage carries these bytes without knowing their types, so this suite checks the schema and the committed bytes: the
/// values the app really wrote on 24 September 2026 (the phase 4 golden vector, `GoldenVectorAppState`, whose plaintext is the
/// committed `backup.schemaVersion-4.json`) and this version's samples (`examples/appGroup.*.json`). The production writers are
/// checked where their types live: `ExperimentLifecycleSchemaTests` (ExperimentTests) and `ForecastCalibrationSchemaTests`
/// (SceneEngineTests) on Linux and the Mac, and `AppGroupValueSchemaTests` (AppCoreTests, Mac only) for all five through
/// `AppStateBackup.capture`, with the coverage of every member and the samples restored through `AppStateBackup.restore`.
@Suite("Export schemas: the App Group values in a backup")
struct AppGroupValueSchemaTests {

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.appGroupValues)
    }

    /// The members whose bytes this schema describes: every App Group member but the engine seed, which the envelope holds as text.
    static let members = ["profileSettings", "preferences", "experimentLifecycle", "forecastCalibration", "notificationReadiness"]

    /// The committed samples of this version's writers, by member.
    static let samples: [(member: String, file: String)] = members.map { ($0, "examples/appGroup.\($0).json") }

    /// The bytes the app wrote on 24 September 2026, by member.
    private static func goldenValues() throws -> [(member: String, data: Data)] {
        let state = try #require(GoldenVectorAppState.envelope().appState)
        let values: [Data?] = [
            state.profileSettings, state.preferences, state.experimentLifecycle, state.forecastCalibration, state.notificationReadiness,
        ]
        var result: [(member: String, data: Data)] = []
        for (member, value) in zip(Self.members, values) {
            result.append((member, try #require(value, "the golden vector has no \(member)")))
        }
        return result
    }

    @Test("The schema loads, has an $id, documents every member, and defines exactly the envelope's App Group members but the seed")
    func schemaIsCompleteAndDocumented() throws {
        let schema = try Self.schema()
        #expect(schema.id == "urn:longroad:schema:app-group-values:6")
        #expect(schema.undocumentedProperties().isEmpty, "members without a description: \(schema.undocumentedProperties())")
        let branches = try #require(schema.root.objectValue?["anyOf"]?.arrayValue).compactMap { $0.objectValue?["$ref"]?.stringValue }
        #expect(branches == Self.members.map { "#/$defs/" + $0 })
        let envelope = try ExportSchemaFiles.schema(ExportSchemaFiles.backupEnvelope)
        let appState = try #require(envelope.resolve("#/$defs/appState/properties")?.objectValue)
        #expect(appState.keys == ["engineSeed"] + Self.members, "a new App Group member needs a definition here")
    }

    @Test("The values the app wrote on 24 September 2026 (the phase 4 golden vector) validate")
    func goldenValuesValidate() throws {
        let schema = try Self.schema()
        for (member, data) in try Self.goldenValues() {
            let failures = try schema.validate(JSONValue(parsing: data), at: "#/$defs/" + member)
            #expect(failures.isEmpty, "\(member): \(failures)")
        }
    }

    @Test("This version's committed samples validate, and the golden vector's are the bytes inside the committed schema version 4 sample")
    func committedSamplesValidate() throws {
        let schema = try Self.schema()
        for (member, file) in Self.samples {
            let failures = try schema.validate(JSONValue(parsing: ExportSchemaFiles.data(file)), at: "#/$defs/" + member)
            #expect(failures.isEmpty, "\(file): \(failures)")
        }
        let envelope = try BackupArchiveJSON.decoder().decode(
            ExportEnvelope.self, from: ExportSchemaFiles.data(ExportSchemaFiles.Sample.backupSchemaVersion4)
        )
        #expect(envelope.appState == GoldenVectorAppState.envelope().appState)
    }

    @Test("Readiness lists are sorted and without repeats (what the schema cannot say)")
    func readinessIsSortedAndUnique() throws {
        let golden = try #require(Self.goldenValues().first { $0.member == "notificationReadiness" }?.data)
        for data in [golden, try ExportSchemaFiles.data("examples/appGroup.notificationReadiness.json")] {
            let names = try #require(JSONValue(parsing: data).arrayValue).compactMap(\.stringValue)
            #expect(names == names.sorted() && Set(names).count == names.count, "\(names)")
        }
    }

    @Test("The schema rejects the changes that would break an old backup's settings or their reader")
    func schemaRejectsBreakingChanges() throws {
        let schema = try Self.schema()
        func value(_ member: String) throws -> JSONValue {
            try JSONValue(parsing: ExportSchemaFiles.data("examples/appGroup.\(member).json"))
        }
        let mutations: [(name: String, member: String, value: JSONValue, expected: String)] = try [
            ("a required preference dropped", "preferences", value("preferences").removingMember(at: [], "hidesAgeLine"), "hidesAgeLine"),
            ("a rhythm of 0 minutes", "preferences",
             value("preferences").settingMember(at: ["rhythmOverrides", "care"], "walkingMinutes", .number(JSONNumber(0))), "walkingMinutes"),
            ("an unknown tier's rhythm", "preferences",
             value("preferences").settingMember(at: ["rhythmOverrides"], "rest", .object(JSONObject(members: []))), "rest"),
            ("an unknown night source", "profileSettings", value("profileSettings").settingMember(at: [], "nightSource", .string("oura")), "nightSource"),
            ("a region in lower case", "profileSettings", value("profileSettings").settingMember(at: [], "lifeTableRegion", .string("jp")), "lifeTableRegion"),
            ("an unknown factor", "experimentLifecycle",
             value("experimentLifecycle").settingMember(at: ["modes"], "sessionLength", .string("fixedHigh")), "sessionLength"),
            ("an unknown factor mode", "experimentLifecycle",
             value("experimentLifecycle").settingMember(at: ["modes"], "walkLength", .string("fixedMedium")), "walkLength"),
            ("a forecast parameter dropped", "forecastCalibration", value("forecastCalibration").removingMember(at: ["parameters"], "theta"), "theta"),
            ("a forecast parameter added", "forecastCalibration",
             value("forecastCalibration").settingMember(at: ["parameters"], "kappa2", .number(JSONNumber(1))), "kappa2"),
            ("an unknown layer", "notificationReadiness", .array([.string("acute"), .string("daily")]), "daily"),
        ]
        for mutation in mutations {
            let failures = try schema.validate(mutation.value, at: "#/$defs/" + mutation.member)
            #expect(!failures.isEmpty, "\(mutation.name) was accepted")
            #expect(failures.contains { $0.description.contains(mutation.expected) }, "\(mutation.name): \(failures)")
        }
    }
}
