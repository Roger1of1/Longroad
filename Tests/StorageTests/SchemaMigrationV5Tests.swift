import CoreData
import Foundation
import SwiftData
import Testing
@testable import Storage

/// The migration from 4.0.0 to 5.0.0 (owner decision 10, research ST-1; the plan is `VitalsSchema.MigrationPlan`, the reasons
/// for the bridge `VitalsSchema.V4_1`). Each test writes a store the way it would be on a phone, with the bare schema of that
/// version and no migration plan, then opens it the way the app does (`VitalsSchema.container(at:)`) and checks:
/// - every value of every row, bit for bit, against the rows written (`StoredRows`, the fixture seed's 13 rows: π and 1/3 in
///   the arrays, empty arrays, labels in an order that is not sorted);
/// - the file afterwards, read without SwiftData: compatible with the current model hash for hash (since 9 November 2026 the
///   plan goes on to 6.0.0, `SchemaMigrationV6Tests`), the current schema marker, and the `Data` columns holding exactly
///   `ArrayColumnCoding`'s bytes (`StoreFixture.dataColumnFindings`, which also prints whether Core Data left the old array
///   columns in the SQLite tables, where no model reads them);
/// - that a second open changes nothing.
/// A store left at 4.1.0 stands for a process that died between the steps; the tests cannot kill SwiftData mid-step, so they
/// write each state a step can leave behind.
///
/// Lines start with `schema-migration-v5:`. Serialized like every suite that builds on-disk containers (see `SchemaTests`);
/// each store lives in its own temporary directory (SwiftData 27 releases a store file a little after its container goes).
@Suite("Schema V5: migration from V4", .serialized)
struct SchemaMigrationV5Tests {

    /// Where every store ends: the current schema (6.0.0 since 9 November 2026; a 4.0.0 store passes 5.0.0 on the way).
    private static let current = VitalsSchema.schema.version

    private func managedObjectModel(_ models: [any PersistentModel.Type]) throws -> NSManagedObjectModel {
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: models)
        return try #require(made)
    }

    /// True when the store at `storeURL`, read without opening it, is a store of `models` (compatible and hash for hash).
    private func isStore(_ storeURL: URL, of models: [any PersistentModel.Type]) throws -> Bool {
        let metadata = try StoreFixture.metadata(of: storeURL)
        let model = try managedObjectModel(models)
        let hashes: [String: String] = model.entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        return model.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata)
            && StoreFixture.versionHashes(in: metadata) == hashes
    }

    /// Opens `storeURL` through the production factory, compares every row with `expected`, releases the container, then
    /// checks the file: the current model's metadata, the marker, the `Data` columns byte for byte. `label` names the open.
    private func openThroughFactory(_ storeURL: URL, expected: [String: [StoredRow]], label: String) async throws {
        do {
            let container = try VitalsSchema.container(at: storeURL)
            #expect(container.schema.version == Self.current, "\(label)")
            let actual = try StoredRows.all(in: ModelContext(container))
            let differences = StoredRows.differences(expected: expected, actual: actual)
            for difference in differences {
                print("schema-migration-v5: \(label): \(difference)")
            }
            #expect(differences.isEmpty, "\(label): \(differences.count) difference(s): \(differences.joined(separator: " | "))")
            let total = expected.values.reduce(0) { $0 + $1.count }
            if differences.isEmpty {
                print("schema-migration-v5: \(label): all \(total) rows bit for bit")
            }
        }
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL), "\(label): the store stayed busy after its container went")
        #expect(try isStore(storeURL, of: VitalsSchema.V6.models), "\(label): the file is not a store at the current schema")
        let directory = storeURL.deletingLastPathComponent()
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Self.current, "\(label): marker")
        let findings = try StoreFixture.dataColumnFindings(storeURL: storeURL, expected: expected)
        for line in findings.notes + findings.problems.map({ "PROBLEM: \($0)" }) {
            print("schema-migration-v5: \(label): \(line)")
        }
        #expect(findings.problems.isEmpty, "\(label): \(findings.problems.joined(separator: " | "))")
    }

    @Test("A 4.0.0 store (13 rows, written with the bare V4 schema and the frozen 4.0.0 classes) migrates through container(at:) to the current schema (6.0.0, through 5.0.0) with every value bit for bit; on disk it is a current store whose Data columns hold ArrayColumnCoding's bytes; a second open changes nothing")
    func v4StoreMigratesBitForBit() async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaMigrationV5Tests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)

        let expected = try StoreFixtureSeed.writeV4(at: storeURL)
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))
        #expect(try isStore(storeURL, of: VitalsSchema.V4.models), "the seed is a 4.0.0 store")
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == nil)
        #expect(StoredValue.strings(in: expected["DailySettlement"]?.first?["contextLabels"]) == ["TRAVEL", "WEEKEND", "LUTEAL"])

        try await openThroughFactory(storeURL, expected: expected, label: "first open (migrates 4.0.0 → 5.0.0 → 6.0.0)")
        try await openThroughFactory(storeURL, expected: expected, label: "second open (6.0.0, nothing to migrate)")
    }

    @Test(
        "A store a migration left at 4.1.0 (the process died after a step) reaches the current schema on the next open with every value taken from its arrays: payloads still empty, already copied, or holding other bytes",
        arguments: StoreFixtureSeed.BridgeState.allCases
    )
    func resumesFromTheBridge(state: StoreFixtureSeed.BridgeState) async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaMigrationV5Tests-\(state.rawValue)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)

        let expected = try StoreFixtureSeed.writeBridge(at: storeURL, state: state)
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))
        #expect(try isStore(storeURL, of: VitalsSchema.V4_1.models), "\(state): the seed is a 4.1.0 store")

        try await openThroughFactory(storeURL, expected: expected, label: "\(state): open (resumes at 4.1.0 → 5.0.0 → 6.0.0)")
        try await openThroughFactory(storeURL, expected: expected, label: "\(state): second open")
    }

    @Test("The widget's read-only path neither opens nor migrates a store the app has not migrated (marker 4.0.0): the file stays a 4.0.0 store; once the app has opened it, the widget opens the migrated (6.0.0) store read-only, reads the labels, and its writes are refused")
    func widgetWaitsForTheAppsMigration() async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaMigrationV5Tests-widget")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)

        // A 4.0.0 store with the marker a 4.0.0 build wrote.
        _ = try StoreFixtureSeed.writeV4(at: storeURL)
        try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: Schema.Version(4, 0, 0))
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))

        #expect(throws: VitalsSchemaError.needsMigrationByApp) {
            try VitalsSchema.readOnlyContainer(at: storeURL)
        }
        #expect(try isStore(storeURL, of: VitalsSchema.V4.models), "the widget's attempt left the file a 4.0.0 store")
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Schema.Version(4, 0, 0))

        // The app opens it (and keeps it open, as when the widget reads while the app runs: a read-only connection needs the
        // log files a live connection keeps).
        let app = try VitalsSchema.container(at: storeURL)
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Self.current)
        let readOnly = try VitalsSchema.readOnlyContainer(at: storeURL)
        #expect(readOnly.schema.version == Self.current)
        let context = ModelContext(readOnly)
        let settlements = try context.fetch(FetchDescriptor<DailySettlement>(sortBy: [SortDescriptor(\.cycleID)]))
        #expect(settlements.map(\.contextLabels) == [["TRAVEL", "WEEKEND", "LUTEAL"], []])
        context.insert(JournalTag(cycleStart: Date(timeIntervalSince1970: 0)))
        #expect(throws: (any Error).self) {
            try context.save()
        }
        withExtendedLifetime(app) {}
    }
}
