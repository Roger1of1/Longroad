import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import SceneEngine

/// The spirit forecast's personal parameters as a backup carries them (`appState.forecastCalibration`, App Group key
/// forecast.calibration) against `#/$defs/forecastCalibration` of `docs/schemas/app-group-values.schema.json` (TS-5, 3 November
/// 2026), written by the production coder (`CanonicalJSON`, as `ForecastCalibrationState.save` writes). Runs on Linux and on the Mac.
@Suite("Export schemas: the forecast calibration in a backup")
struct ForecastCalibrationSchemaTests {

    private static let pointer = "#/$defs/forecastCalibration"

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.appGroupValues)
    }

    /// What `docs/schemas/examples/appGroup.forecastCalibration.json` decodes to (written on 3 November 2026 from this value with
    /// `CanonicalJSON`): a calibrated θ, A₁₂, general-workout E₀ and κ. Never regenerate it.
    static func committedSample() -> ForecastCalibrationState {
        var parameters = ForecastParameters.initial
        parameters.theta = 0.35
        parameters.a12 = 0.1
        parameters.e0General = -0.1
        parameters.sleepDebtKappa = 0.003
        return ForecastCalibrationState(parameters: parameters, lastRunAt: Date(timeIntervalSince1970: 1_793_400_000))
    }

    /// The bytes the app wrote on 24 September 2026 (before SceneEngine 3.4.0: the single legacy `e0`, no `e0LongOrHard`,
    /// `e0General` or `sleepDebtKappa`), from the committed plaintext of the phase 4 backup (`backup.schemaVersion-4.json`).
    private static func goldenBytes() throws -> Data {
        let envelope = try JSONValue(parsing: ExportSchemaFiles.data(ExportSchemaFiles.Sample.backupSchemaVersion4))
        let text = try #require(envelope.objectValue?["appState"]?.objectValue?["forecastCalibration"]?.stringValue)
        return try #require(Data(base64Encoded: text))
    }

    @Test("The production coder's output validates; with the 24 September 2026 value it reaches every member present and absent")
    func productionOutputValidatesAndCoversTheDefinition() throws {
        let schema = try Self.schema()
        var coverage = JSONSchemaCoverage()
        for state in [ForecastCalibrationState.initial, Self.committedSample()] {
            let failures = try schema.validate(JSONValue(parsing: CanonicalJSON.encode(state)), at: Self.pointer, coverage: &coverage)
            #expect(failures.isEmpty, "\(state): \(failures)")
        }
        let golden = try schema.validate(JSONValue(parsing: Self.goldenBytes()), at: Self.pointer, coverage: &coverage)
        #expect(golden.isEmpty, "\(golden)")
        let uncovered = schema.uncovered(by: coverage, from: Self.pointer)
        #expect(uncovered.isEmpty, "\(uncovered.joined(separator: "\n"))")
    }

    @Test("The current writer writes every parameter but the legacy e0; the schema lists exactly the coder's members")
    func membersMatchTheCoder() throws {
        let schema = try Self.schema()
        let written = try #require(JSONValue(parsing: CanonicalJSON.encode(ForecastCalibrationState.initial)).objectValue?["parameters"]?.objectValue)
        let declared = try #require(schema.resolve("#/$defs/forecastParameters/properties")?.objectValue)
        #expect(Set(declared.keys) == Set(written.keys).union(["e0"]))
        #expect(!written.keys.contains("e0"))
    }

    @Test("The committed sample is exactly the production bytes of its state; the 24 September 2026 value still decodes, its e0 ignored")
    func samplesDecode() throws {
        let data = try ExportSchemaFiles.data("examples/appGroup.forecastCalibration.json")
        #expect(try CanonicalJSON.decode(ForecastCalibrationState.self, from: data) == Self.committedSample())
        #expect(try CanonicalJSON.encode(Self.committedSample()) == data, "CanonicalJSON is deterministic: the sample is its output")
        let golden = try CanonicalJSON.decode(ForecastCalibrationState.self, from: Self.goldenBytes())
        #expect(golden.parameters.theta == 0.38 && golden.parameters.a12 == 0.08)
        #expect(golden.parameters.e0LongOrHard == ForecastParameters.initial.e0LongOrHard)
        #expect(golden.parameters.e0General == ForecastParameters.initial.e0General)
        #expect(golden.parameters.sleepDebtKappa == ForecastParameters.initial.sleepDebtKappa)
        #expect(golden.lastRunAt == Date(timeIntervalSince1970: 1_766_500_000), "seconds since 1970")
    }
}
