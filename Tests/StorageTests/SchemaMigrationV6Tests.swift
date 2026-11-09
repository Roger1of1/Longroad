import CoreData
import Foundation
import SwiftData
import Testing
@testable import Storage

/// The migration from 5.0.0 to 6.0.0 (the data review's D5; Roger, 9 November 2026), the plan's lightweight `V5 → V6` stage. Each
/// test writes a 5.0.0 store the way a build before 6.0.0 did (the bare V5 schema, no plan, the frozen top-level classes), opens it
/// the way the app does (`VitalsSchema.container(at:)`) and checks every row, the file afterwards (a 6.0.0 store hash for hash,
/// marker 6.0.0, the four indexes in SQLite) and a second open. The committed 5.0.0 stores of Xcode 26.3 and 27.1 migrate in
/// `StoreFixtureTests.committedFixturesOpen`.
///
/// Lines start with `schema-migration-v6:`. Serialized like every suite that builds on-disk containers (see `SchemaTests`).
@Suite("Schema V6: migration from V5", .serialized)
struct SchemaMigrationV6Tests {

    private static let sixZero = Schema.Version(6, 0, 0)

    /// True when the store at `storeURL`, read without opening it, is a store of `models` (compatible and hash for hash).
    private func isStore(_ storeURL: URL, of models: [any PersistentModel.Type]) throws -> Bool {
        let metadata = try StoreFixture.metadata(of: storeURL)
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: models)
        let model = try #require(made)
        let hashes: [String: String] = model.entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        return model.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata)
            && StoreFixture.versionHashes(in: metadata) == hashes
    }

    /// Opens `storeURL` through the production factory, compares every row with `expected`, releases the container, then checks
    /// the file: a 6.0.0 store, marker 6.0.0, the four indexes. `label` names the open.
    private func openThroughFactory(_ storeURL: URL, expected: [String: [StoredRow]], label: String) async throws {
        do {
            let container = try VitalsSchema.container(at: storeURL)
            #expect(container.schema.version == Self.sixZero, "\(label)")
            let differences = StoredRows.differences(expected: expected, actual: try StoredRows.all(in: ModelContext(container)))
            for difference in differences {
                print("schema-migration-v6: \(label): \(difference)")
            }
            #expect(differences.isEmpty, "\(label): \(differences.count) difference(s): \(differences.joined(separator: " | "))")
        }
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL), "\(label): the store stayed busy after its container went")
        #expect(try isStore(storeURL, of: VitalsSchema.V6.models), "\(label): the file is not a 6.0.0 store")
        let directory = storeURL.deletingLastPathComponent()
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Self.sixZero, "\(label): marker")
        let missing = try SchemaV6Tests.missingIndexes(in: storeURL)
        #expect(missing.isEmpty, "\(label): \(missing.joined(separator: " | "))")
    }

    @Test("A 5.0.0 store (the fixture seed's 13 rows, the bare V5 schema, the frozen classes) migrates through container(at:) to 6.0.0 with every value bit for bit and gains the four indexes; a second open changes nothing")
    func v5StoreMigratesWithItsIndexes() async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaMigrationV6Tests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)

        let expected = try StoreFixtureSeed.writeV5(at: storeURL)
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))
        #expect(try isStore(storeURL, of: VitalsSchema.V5.models), "the seed is a 5.0.0 store")
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == nil)
        #expect(try SchemaV6Tests.missingIndexes(in: storeURL).count == 4, "a 5.0.0 file has none of the four indexes")

        try await openThroughFactory(storeURL, expected: expected, label: "first open (migrates 5.0.0 → 6.0.0)")
        try await openThroughFactory(storeURL, expected: expected, label: "second open (6.0.0, nothing to migrate)")
    }

    /// A 5.0.0 store with many rows, as a phone has after weeks: `events` events over five kinds and `observations` raw
    /// observations over three kinds, every row distinct, written with the bare V5 schema and the frozen classes.
    private func writeLargeV5Store(at storeURL: URL, events: Int, observations: Int) throws {
        let schema = Schema(versionedSchema: VitalsSchema.V5.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        let eventKinds = ["engineRun", "dailyReport", "finding", "degraded", "dailyReportShown"]
        for index in 0..<events {
            context.insert(EventLogEntry(
                recordedAt: Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(index) * 3_600.5),
                cycleID: "c\(index / 5)", kind: eventKinds[index % eventKinds.count], detail: Data("{\"i\":\(index)}".utf8)
            ))
        }
        let observationKinds = [ObservationKind.appleNight, .appleDaily, .cycle].map(\.rawValue)
        for index in 0..<observations {
            context.insert(RawObservation(
                kind: observationKinds[index % observationKinds.count], externalID: "id-\(index)",
                payload: Data("{\"o\":\(index)}".utf8),
                observedAt: Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(index) * 86_400.25),
                fetchedAt: Date(timeIntervalSinceReferenceDate: 800_000_100 + Double(index) * 86_400.25),
                sourceUpdatedAt: Date(timeIntervalSinceReferenceDate: 800_000_050 + Double(index) * 86_400.25)
            ))
        }
        try context.save()
    }

    @Test("A 5.0.0 store of 2,000 events and 600 observations keeps every row through the migration: the same counts per kind, the same rows by content, and the indexed reads return what a scan does")
    func largeV5StoreKeepsEveryRow() async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaMigrationV6Tests-large")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)
        try writeLargeV5Store(at: storeURL, events: 2_000, observations: 600)
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))

        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        #expect(try await store.eventCount() == 2_000)
        #expect(try await store.eventCountsByKind() == [
            "engineRun": 400, "dailyReport": 400, "finding": 400, "degraded": 400, "dailyReportShown": 400,
        ])
        let exported = try await store.exportEnvelope()
        #expect(exported.observations.count == 600)
        #expect(Set(exported.events.map { String(decoding: $0.detail, as: UTF8.self) }).count == 2_000)
        #expect(Set(exported.observations.map(\.externalID)).count == 600)
        // The reads the indexes serve answer as before: one kind, by time and by cycle.
        let runs = try await store.events(kind: "engineRun")
        #expect(runs.count == 400 && runs.map(\.recordedAt) == runs.map(\.recordedAt).sorted())
        let window = try await store.events(kind: "finding", from: runs[10].recordedAt, to: runs[20].recordedAt)
        #expect(window.count == 10)
        #expect(try await store.events(kind: "degraded", cycleIDs: ["c3", "c4"]).count == 2)
        #expect(try await store.observationCount(kind: .cycle, before: .distantFuture) == 200)
    }

    @Test("The widget waits for the app: a 5.0.0 store with marker 5.0.0 is neither opened nor migrated by the read-only path; once the app has opened it, the widget opens the 6.0.0 store read-only")
    func widgetWaitsForTheAppsMigration() async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaMigrationV6Tests-widget")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)

        _ = try StoreFixtureSeed.writeV5(at: storeURL)
        try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: Schema.Version(5, 0, 0))
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))
        #expect(throws: VitalsSchemaError.needsMigrationByApp) {
            try VitalsSchema.readOnlyContainer(at: storeURL)
        }
        #expect(try isStore(storeURL, of: VitalsSchema.V5.models), "the widget's attempt left the file a 5.0.0 store")

        let app = try VitalsSchema.container(at: storeURL)
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Self.sixZero)
        let readOnly = try VitalsSchema.readOnlyContainer(at: storeURL)
        #expect(readOnly.schema.version == Self.sixZero)
        let events = try ModelContext(readOnly).fetch(FetchDescriptor<EventLogRecord>(sortBy: [SortDescriptor(\.recordedAt)]))
        #expect(events.map(\.kind) == ["engineRun", EventLogEntry.nightSourceSwitchKind])
        withExtendedLifetime(app) {}
    }
}
