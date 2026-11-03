import Foundation
import Testing
import TestSupport
@testable import Experiment

/// The experiment lifecycle as a backup carries it (`appState.experimentLifecycle`, App Group key experiment.lifecycle) against
/// `#/$defs/experimentLifecycle` of `docs/schemas/app-group-values.schema.json` (TS-5, 3 November 2026), written by the
/// production coder (`ExperimentCodec`, `CanonicalJSON`: sorted keys, dates as seconds since 1970). Runs on Linux and on the Mac.
@Suite("Export schemas: the experiment lifecycle in a backup")
struct ExperimentLifecycleSchemaTests {

    private static let pointer = "#/$defs/experimentLifecycle"

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.appGroupValues)
    }

    private static func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }

    /// States that between them reach every member present and absent, every factor and every mode.
    private static func representatives() -> [ExperimentLifecycleState] {
        [
            .initial,
            committedSample(),
            ExperimentLifecycleState(
                startedAt: date(1_760_000_000), modes: [.walkLength: .fixedHigh, .readingInterval: .fixedLow],
                streak: [.walkLength: 4, .readingInterval: -3], concludedAt: [.walkLength: date(1_790_000_000), .readingInterval: date(1_791_000_000)],
                lastAnalyzedWeek: 2_960, votedThrough: [:], analysisTag: nil
            ),
        ]
    }

    /// What `docs/schemas/examples/appGroup.experimentLifecycle.json` decodes to (written on 3 November 2026 from this value by
    /// `ExperimentCodec`); never regenerate it.
    static func committedSample() -> ExperimentLifecycleState {
        ExperimentLifecycleState(
            startedAt: date(1_761_000_000), modes: [.walkLength: .randomized, .readingInterval: .tableDefault],
            streak: [.walkLength: 2], concludedAt: [.readingInterval: date(1_792_800_000)], lastAnalyzedWeek: 2_965,
            votedThrough: [.walkLength: date(1_793_300_000)], analysisTag: Experiment.analysisTag
        )
    }

    /// What the phase 4 golden vector's lifecycle (written on 24 September 2026) decodes to.
    private static let goldenSample = ExperimentLifecycleState(
        startedAt: date(1_760_000_000), modes: [.walkLength: .fixedHigh], streak: [.readingInterval: -2],
        concludedAt: [.walkLength: date(1_765_000_000)], lastAnalyzedWeek: 2_900, votedThrough: [.readingInterval: date(1_766_000_000)]
    )

    /// The golden vector's lifecycle bytes, from the committed plaintext of the phase 4 backup (`backup.schemaVersion-4.json`).
    private static func goldenBytes() throws -> Data {
        let envelope = try JSONValue(parsing: ExportSchemaFiles.data(ExportSchemaFiles.Sample.backupSchemaVersion4))
        let text = try #require(envelope.objectValue?["appState"]?.objectValue?["experimentLifecycle"]?.stringValue)
        return try #require(Data(base64Encoded: text))
    }

    @Test("The production coder's output validates, and the states reach every member and closed-set value")
    func productionOutputValidatesAndCoversTheDefinition() throws {
        let schema = try Self.schema()
        var coverage = JSONSchemaCoverage()
        for state in Self.representatives() {
            let failures = try schema.validate(JSONValue(parsing: ExperimentCodec.encode(state)), at: Self.pointer, coverage: &coverage)
            #expect(failures.isEmpty, "\(state): \(failures)")
        }
        _ = try schema.validate(JSONValue(parsing: Self.goldenBytes()), at: Self.pointer, coverage: &coverage)
        let uncovered = schema.uncovered(by: coverage, from: Self.pointer)
        #expect(uncovered.isEmpty, "\(uncovered.joined(separator: "\n"))")
    }

    @Test("The schema's factors and modes are the production enums")
    func closedSetsMatchTheProductionTypes() throws {
        let schema = try Self.schema()
        let factors = try #require(schema.resolve("#/$defs/experimentFactor")?.objectValue?["enum"]?.arrayValue).compactMap(\.stringValue)
        #expect(factors == ExperimentFactor.allCases.map(\.rawValue))
        let modes = try #require(schema.resolve(Self.pointer + "/properties/modes/additionalProperties")?.objectValue?["enum"]?.arrayValue)
        #expect(modes.compactMap(\.stringValue) == FactorMode.allCases.map(\.rawValue))
    }

    @Test("The committed sample is exactly the production bytes of its state; it and the 24 September 2026 value decode to their states")
    func samplesDecode() throws {
        let data = try ExportSchemaFiles.data("examples/appGroup.experimentLifecycle.json")
        #expect(try ExperimentCodec.decode(ExperimentLifecycleState.self, from: data) == Self.committedSample())
        #expect(try ExperimentCodec.encode(Self.committedSample()) == data, "CanonicalJSON is deterministic: the sample is its output")
        #expect(try ExperimentCodec.decode(ExperimentLifecycleState.self, from: Self.goldenBytes()) == Self.goldenSample)
        // Dates count from 1970 here, unlike the profile settings beside them.
        let sample = try JSONValue(parsing: data)
        #expect(sample.objectValue?["startedAt"]?.numberValue?.value == 1_761_000_000)
    }
}
