import Foundation
import Storage
import Testing
@testable import AppCore

/// The backup import refuses every wellness export, of this format version and of any later one (TS-5 finding 2, approved by
/// Roger on 3 November 2026). Before, `BackupImport.run` recognized only the exact marker `wellness-export-v1`, so a file of a
/// later format version with a new marker would have passed the guard and been imported as a backup (its one event written into
/// the log). **Mac only** (AppCore, SwiftData).
@Suite("The backup import refuses every wellness export", .serialized)
struct WellnessExportImportGuardTests {

    private static let at = Date(timeIntervalSince1970: 1_793_700_000)

    private static func envelope(engineVersion: String, eventKind: String, observations: Bool = true) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: engineVersion, exportedAt: at,
            observations: observations
                ? [ExportEnvelope.Observation(
                    kind: "cycle", externalID: "guard-1", payload: Data(#"{"cycleID":"guard-1"}"#.utf8), observedAt: at, fetchedAt: at,
                    sourceUpdatedAt: at
                )]
                : [],
            settlements: [],
            events: [ExportEnvelope.Event(recordedAt: at, cycleID: "", kind: eventKind, detail: Data(#"{"formatVersion":2}"#.utf8))],
            journalTags: []
        )
    }

    @Test("Every marker that starts with wellness-export-, and any envelope with a wellnessExport event, is a wellness export; a backup is not")
    func recognizesEveryFormatVersion() {
        let kind = WellnessExportFile.eventKind
        #expect(WellnessExportFile.envelopeMarker.hasPrefix(WellnessExportFile.envelopeMarkerPrefix))
        for marker in ["wellness-export-v1", "wellness-export-v2", "wellness-export-v10", "wellness-export-"] {
            #expect(WellnessExportFile.isAnyWellnessExport(Self.envelope(engineVersion: marker, eventKind: kind)), "\(marker)")
            #expect(WellnessExportFile.isAnyWellnessExport(Self.envelope(engineVersion: marker, eventKind: "engineRun")), "\(marker)")
        }
        // A marker the guard did not know, or none at all, but the export's event: refused all the same.
        #expect(WellnessExportFile.isAnyWellnessExport(Self.envelope(engineVersion: "2.19.0", eventKind: kind)))
        #expect(WellnessExportFile.isAnyWellnessExport(Self.envelope(engineVersion: "", eventKind: kind)))
        // Backups: a ModelEngine version or nothing, and the events a store writes.
        for version in ["2.19.0", ""] {
            #expect(!WellnessExportFile.isAnyWellnessExport(Self.envelope(engineVersion: version, eventKind: "engineRun")), "\(version)")
        }
        // Only this version's file is decoded; a later version's is refused, never misread as version 1.
        #expect(WellnessExportFile.isWellnessExport(Self.envelope(engineVersion: "wellness-export-v1", eventKind: kind)))
        #expect(!WellnessExportFile.isWellnessExport(Self.envelope(engineVersion: "wellness-export-v2", eventKind: kind)))
        #expect(WellnessExportFile.decode(Self.envelope(engineVersion: "wellness-export-v2", eventKind: kind)) == nil)
    }

    @Test("A later version's export, or an envelope carrying the export's event, is refused with NotABackup and nothing is written")
    func importRefusesLaterVersions() async throws {
        let cases: [(name: String, envelope: ExportEnvelope)] = [
            ("format version 2's marker", Self.envelope(engineVersion: "wellness-export-v2", eventKind: WellnessExportFile.eventKind)),
            ("an unknown marker with the export's event", Self.envelope(engineVersion: "3.0.0", eventKind: WellnessExportFile.eventKind)),
            ("the prefix with another event", Self.envelope(engineVersion: "wellness-export-v7", eventKind: "engineRun")),
        ]
        for (name, envelope) in cases {
            let store = try Fixture.makeStore()
            let defaults = makeDefaults()
            defaults.set(Data("[\"1.3.0\"]".utf8), forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey)
            let adopted = TestFlag(false)
            await #expect(throws: WellnessExportFile.NotABackup.self, "\(name)") {
                _ = try await BackupImport.run(
                    envelope, store: store, defaults: defaults, gate: PipelineGate(), adoptRestoredState: { _ in adopted.set(true) },
                    engine: { nil }
                )
            }
            let after = try await store.exportEnvelope()
            #expect(after.observations.isEmpty && after.events.isEmpty, "\(name): something was written")
            #expect(defaults.data(forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey) != nil, "\(name): the history marker was cleared")
            #expect(!adopted.isOn, "\(name)")
        }
    }

    @Test("A backup still imports: the guard leaves every envelope without the marker or the event alone")
    func backupsStillImport() async throws {
        let store = try Fixture.makeStore()
        let backup = Self.envelope(engineVersion: "2.19.0", eventKind: "engineRun")
        let result = try await BackupImport.run(
            backup, store: store, defaults: makeDefaults(), gate: PipelineGate(), adoptRestoredState: { _ in }, engine: { nil }
        )
        #expect(result.appState == nil)
        let after = try await store.exportEnvelope()
        #expect(after.observations.map(\.externalID) == ["guard-1"] && after.events.map(\.kind).contains("engineRun"))
    }
}
