import CoreData
import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// The four indexes on stores SwiftData writes (`VitalsStoreIndexes`; the data review's D5, Roger, 9 November 2026:
/// "清理旧记录加索引"). They are made on the file at launch, not declared in the model, so the schema stays 5.0.0. Each test
/// opens stores the way the app does at launch (`VitalsSchema.container(at:)`), the way a build without the index step does
/// (the same schema, plan and configuration without it: `olderBuildContainer`) and the way the widget does
/// (`VitalsSchema.readOnlyContainer(at:)`). The SQL side, on plain SQLite files, is `StoreIndexesSQLiteTests` (also on Linux).
///
/// Lines start with `store-indexes:`. Serialized like every suite that builds on-disk containers (see `SchemaTests`); each store
/// lives in its own temporary directory (SwiftData 27 releases a store file a little after its container goes).
@Suite("Store indexes: SwiftData stores (D5)", .serialized)
struct StoreIndexesTests {

    private static let fiveZero = Schema.Version(5, 0, 0)

    /// The four, name → columns, as `VitalsStoreIndexes.all` declares them.
    private static let declared: [String: [String]] = Dictionary(
        uniqueKeysWithValues: VitalsStoreIndexes.all.map { ($0.name, $0.columns) }
    )

    /// How a build without the index step opens the store (every 5.0.0 build before 9 November 2026): the same schema, plan and
    /// configuration as `VitalsSchema.container(at:)`, and nothing done to the file first.
    private static func olderBuildContainer(at storeURL: URL) throws -> ModelContainer {
        try ModelContainer(
            for: VitalsSchema.schema, migrationPlan: VitalsSchema.MigrationPlan.self,
            configurations: [VitalsSchema.configuration(at: storeURL)]
        )
    }

    /// Longroad's indexes in the file, name → columns in order, read with SQLite once the store is quiet.
    private static func indexes(_ storeURL: URL) async throws -> [String: [String]] {
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL), "the store stayed busy after its container went")
        let file = try SQLiteStoreFile(storeURL)
        var found: [String: [String]] = [:]
        for row in try file.rows("SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'LR\\_%' ESCAPE '\\'") {
            guard let name = row.first ?? nil else { continue }
            found[name] = try file.rows("PRAGMA index_info(\(SQLiteStoreFile.quoted(name)))").compactMap { $0.count > 2 ? $0[2] : nil }
        }
        return found
    }

    /// The schema's version (`PRAGMA schema_version`), which every change to the file's tables or indexes moves.
    private static func schemaCookie(_ storeURL: URL) throws -> Int {
        try SQLiteStoreFile(storeURL).integer("PRAGMA schema_version")
    }

    /// True when the file, read without opening it, is a 5.0.0 store: compatible with the V5 model, hash for hash.
    private static func isFiveZeroStore(_ storeURL: URL) throws -> Bool {
        let metadata = try StoreFixture.metadata(of: storeURL)
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V5.models)
        let model = try #require(made)
        let hashes: [String: String] = model.entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        return model.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata)
            && StoreFixture.versionHashes(in: metadata) == hashes
    }

    /// One launch: the app's factory opens the store, every row is compared with `expected`, the container goes; then the file is
    /// still a 5.0.0 store with the 5.0.0 marker.
    private func launch(_ storeURL: URL, expected: [String: [StoredRow]], label: String) async throws {
        do {
            let container = try VitalsSchema.container(at: storeURL)
            #expect(container.schema.version == Self.fiveZero, "\(label)")
            let differences = StoredRows.differences(expected: expected, actual: try StoredRows.all(in: ModelContext(container)))
            for difference in differences {
                print("store-indexes: \(label): \(difference)")
            }
            #expect(differences.isEmpty, "\(label): \(differences.joined(separator: " | "))")
        }
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL), "\(label): the store stayed busy")
        #expect(try Self.isFiveZeroStore(storeURL), "\(label): the file is not a 5.0.0 store")
        let marker = try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: storeURL.deletingLastPathComponent())
        #expect(marker == Self.fiveZero, "\(label): marker")
    }

    // MARK: - At launch

    @Test("A 5.0.0 store gets the four indexes at the launch after the one that created it, with every row intact, the schema still 5.0.0 (metadata hash for hash, marker); the indexed columns are the columns SwiftData wrote; a further launch changes nothing in the file's schema")
    func fiveZeroStoreIsIndexedAtLaunch() async throws {
        let directory = try StoreFixture.temporaryDirectory("StoreIndexesTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)

        // The first launch: there was no file, so the step waited and SwiftData created the tables.
        let expected = try StoreFixtureSeed.write(at: storeURL)
        #expect(try await Self.indexes(storeURL).isEmpty, "a new store waits for the next launch")
        do {
            let file = try SQLiteStoreFile(storeURL)
            for index in VitalsStoreIndexes.all {
                let columns = try file.columnNames(index.table)
                print("store-indexes: \(index.table): \(columns.joined(separator: ", "))")
                #expect(index.columns.allSatisfy(columns.contains), "\(index.name): \(index.columns) in \(index.table) (\(columns))")
            }
        }

        try await launch(storeURL, expected: expected, label: "second launch (creates the indexes)")
        #expect(try await Self.indexes(storeURL) == Self.declared)
        let cookie = try Self.schemaCookie(storeURL)

        try await launch(storeURL, expected: expected, label: "third launch (nothing to do)")
        #expect(try await Self.indexes(storeURL) == Self.declared)
        #expect(try Self.schemaCookie(storeURL) == cookie, "the third launch changed the file's schema")
        #expect(VitalsStoreIndexes.ensure(storeURL: storeURL) == VitalsStoreIndexes.Outcome(), "nothing left to make")
    }

    @Test("An indexed store opens in a build without the index step (same schema and plan) with every row and keeps its indexes; the widget's read-only container opens it while the app has it open")
    func olderBuildAndWidgetOpenAnIndexedStore() async throws {
        let directory = try StoreFixture.temporaryDirectory("StoreIndexesTests-older")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)
        let expected = try StoreFixtureSeed.write(at: storeURL)
        try await launch(storeURL, expected: expected, label: "launch")
        #expect(try await Self.indexes(storeURL) == Self.declared, "premise: the store is indexed")

        do {
            let older = try Self.olderBuildContainer(at: storeURL)
            #expect(older.schema.version == Self.fiveZero)
            let differences = StoredRows.differences(expected: expected, actual: try StoredRows.all(in: ModelContext(older)))
            #expect(differences.isEmpty, "a build without the step: \(differences.joined(separator: " | "))")
            // It writes, too: an append goes through the indexes.
            let context = ModelContext(older)
            context.insert(EventLogEntry(recordedAt: Date(timeIntervalSince1970: 1), cycleID: "x", kind: "finding", detail: Data([1])))
            try context.save()
        }
        #expect(try await Self.indexes(storeURL) == Self.declared, "Core Data left the indexes in place")
        #expect(try Self.isFiveZeroStore(storeURL))
        #expect(try SQLiteStoreFile(storeURL).integrityCheck() == "ok")

        let app = try VitalsSchema.container(at: storeURL)
        let readOnly = try VitalsSchema.readOnlyContainer(at: storeURL)
        #expect(readOnly.schema.version == Self.fiveZero)
        let events = try ModelContext(readOnly).fetch(FetchDescriptor<EventLogEntry>(sortBy: [SortDescriptor(\.recordedAt)]))
        let eventsBefore: Int = expected["EventLogEntry"]?.count ?? 0
        #expect(events.count == eventsBefore + 1)
        let observations = try ModelContext(readOnly).fetchCount(FetchDescriptor<RawObservation>())
        #expect(observations == expected["RawObservation"]?.count)
        withExtendedLifetime(app) {}
    }

    @Test("A 4.0.0 store is indexed at the launch that migrates it to 5.0.0, every value bit for bit; whether the migration kept the indexes is printed, and the next launch has all four")
    func fourZeroStoreIsIndexedAndMigrated() async throws {
        let directory = try StoreFixture.temporaryDirectory("StoreIndexesTests-v4")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)
        let expected = try StoreFixtureSeed.writeV4(at: storeURL)
        #expect(try await Self.indexes(storeURL).isEmpty)

        try await launch(storeURL, expected: expected, label: "first launch (indexes, then 4.0.0 → 5.0.0)")
        let afterMigration = try await Self.indexes(storeURL)
        print("store-indexes: after the 4.0.0 → 5.0.0 migration: \(afterMigration.keys.sorted()) (made before the migration)")
        try await launch(storeURL, expected: expected, label: "second launch")
        #expect(try await Self.indexes(storeURL) == Self.declared)
    }

    @Test("Every committed fixture store (4.0.0 and 5.0.0, two toolchains), opened twice on a copy the app's way, has all four indexes and every value of its sidecar")
    func committedFixturesAreIndexed() async throws {
        let fixtures = StoreFixture.committedFixtures()
        #expect(fixtures.count >= 4, "premise: the committed fixtures are found")
        for fixture in fixtures {
            let name = fixture.lastPathComponent
            let sidecarURL = fixture.appendingPathComponent(StoreFixture.sidecarFileName)
            let sidecar = try JSONDecoder().decode(StoreFixtureSidecar.self, from: Data(contentsOf: sidecarURL))
            let work = try StoreFixture.temporaryDirectory("StoreIndexesTests-\(name)")
            defer { try? FileManager.default.removeItem(at: work) }
            let copy = work.appendingPathComponent(StoreFixture.storeFileName)
            try FileManager.default.copyItem(at: fixture.appendingPathComponent(StoreFixture.storeFileName), to: copy)

            try await launch(copy, expected: sidecar.rows, label: "\(name): first launch")
            try await launch(copy, expected: sidecar.rows, label: "\(name): second launch")
            #expect(try await Self.indexes(copy) == Self.declared, "\(name)")
            #expect(try SQLiteStoreFile(copy).integrityCheck() == "ok", "\(name)")
        }
    }

    // MARK: - The readers

    private static func at(_ seconds: Double) -> Date {
        Date(timeIntervalSince1970: 1_800_000_000 + seconds)
    }

    private static let cycles: [String] = (0..<20).map { $0 < 10 ? "c0\($0)" : "c\($0)" }

    /// A store's worth of rows with many equal sort keys: every cycle's `engineRun`, `dailyReport` and `finding` written by the
    /// same replays (one instant for all cycles), two rows of one kind and cycle at one instant, marks, degraded rows (distinct
    /// times per key, as their writers record them), and observations with distinct starts. Each replay writes the cycles in
    /// another order, so the insertion order of equal times is not the cycles' order: an index on (kind, cycle) that reordered
    /// them would show.
    private static func seed(_ store: VitalsStore) async throws {
        for (replay, instant) in [100.0, 200.0, 300.0].enumerated() {
            var batch: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
            let order = replay == 0 ? Array(cycles.reversed()) : Array(cycles[(replay * 7)...] + cycles[..<(replay * 7)])
            for cycle in order {
                batch.append((cycleID: cycle, kind: "engineRun", detail: Data("\(cycle)-run-\(replay)".utf8), at: at(instant)))
                batch.append((cycleID: cycle, kind: "dailyReport", detail: Data("\(cycle)-report-\(replay)".utf8), at: at(instant)))
                batch.append((cycleID: cycle, kind: "finding", detail: Data("\(cycle)-finding-\(replay)".utf8), at: at(instant)))
            }
            batch.append((cycleID: "c03", kind: "engineRun", detail: Data("c03-run-\(replay)-again".utf8), at: at(instant)))
            batch.append((cycleID: "c07", kind: "dailyReport", detail: Data("c07-report-\(replay)-again".utf8), at: at(instant)))
            try await store.appendEvents(batch)
        }
        let marks: [(cycleID: String, kind: String, detail: Data, at: Date)] = cycles.map { cycle in
            (cycleID: cycle, kind: "dailyReportShown", detail: Data("\(cycle)-shown".utf8), at: at(250))
        }
        try await store.appendEvents(marks)
        for (offset, key) in ["holiday.yearNotCovered", "engine.hardwareChange", "whoop.needsReauthorization"].enumerated() {
            for index in 0..<3 {
                let time = at(400 + Double(offset * 10 + index))
                try await store.recordDegradation(cycleID: CycleID(cycles[index]), key: key, reason: "reason-\(index)", at: time)
            }
        }
        for (index, cycle) in cycles.enumerated() {
            let start = Date(timeIntervalSince1970: 1_790_000_000 + Double(index) * 86_400)
            let updated = start.addingTimeInterval(90_000)
            let fetched = start.addingTimeInterval(90_100)
            _ = try await store.ingest(
                cycle: CycleRecord(
                    cycleID: CycleID(cycle), start: start, end: start.addingTimeInterval(86_000), timezoneOffset: 0,
                    strain: 10 + Double(index) / 4, scoreState: .scored, updatedAt: updated
                ),
                fetchedAt: fetched
            )
            _ = try await store.ingest(
                recovery: RecoveryRecord(
                    cycleID: CycleID(cycle), sleepID: SleepID("s-\(cycle)"), scoreState: .scored, userCalibrating: false,
                    restingHeartRate: 50 + Double(index % 5), hrvRMSSD: 40 + Double(index), spo2Percentage: 96,
                    skinTempCelsius: 33.25, updatedAt: updated
                ),
                fetchedAt: fetched
            )
            _ = try await store.ingest(
                sleep: SleepRecord(
                    sleepID: SleepID("s-\(cycle)"), start: start.addingTimeInterval(-28_000), end: start, timezoneOffset: 0,
                    isNap: false, scoreState: .scored, totalSleepTime: 25_000, remTime: 6_000, slowWaveTime: 5_000,
                    awakeTime: 2_000, respiratoryRate: 14.5, sleepNeeded: 27_000, updatedAt: start.addingTimeInterval(1_000)
                ),
                fetchedAt: fetched
            )
        }
    }

    /// What `removeEvents`' rule is handed for each cycle, as text (it removes nothing here).
    private final class Handed: @unchecked Sendable {
        var lines: [String] = []
    }

    /// Runs `read` on both stores and expects equal results. Returns 1, for the count of reads compared.
    private static func agree<Value: Equatable & Sendable>(
        _ label: String, _ plain: VitalsStore, _ indexed: VitalsStore, _ read: @Sendable (VitalsStore) async throws -> Value
    ) async throws -> Int {
        let without = try await read(plain)
        let with = try await read(indexed)
        #expect(without == with, "\(label) differs:\n  without the indexes: \(without)\n  with them: \(with)")
        return 1
    }

    @Test("The store's readers of the event log and the raw observations return the same with and without the indexes, on a store full of equal times (replays of every cycle at one instant, two rows of a kind and cycle at one instant), the backup's rows and what the prune's rule is handed included")
    func readersAgree() async throws {
        let plainDirectory = try StoreFixture.temporaryDirectory("StoreIndexesTests-plain")
        let indexedDirectory = try StoreFixture.temporaryDirectory("StoreIndexesTests-indexed")
        defer {
            try? FileManager.default.removeItem(at: plainDirectory)
            try? FileManager.default.removeItem(at: indexedDirectory)
        }
        let plainURL = plainDirectory.appendingPathComponent(StoreFixture.storeFileName)
        let indexedURL = indexedDirectory.appendingPathComponent(StoreFixture.storeFileName)
        do {
            // A new file: the step waits, so this store has no index.
            let container = try VitalsSchema.container(at: plainURL)
            try await Self.seed(VitalsStore(modelContainer: container))
        }
        #expect(try await SQLiteStoreFile.waitUntilQuiet(plainURL))
        try FileManager.default.copyItem(at: plainURL, to: indexedURL)
        #expect(VitalsStoreIndexes.ensure(storeURL: indexedURL).created == VitalsStoreIndexes.all.map(\.name))
        #expect(try await Self.indexes(plainURL).isEmpty, "premise: one copy without the indexes")
        #expect(try await Self.indexes(indexedURL) == Self.declared, "premise: one copy with them")

        let plain = VitalsStore(modelContainer: try Self.olderBuildContainer(at: plainURL))
        let indexed = VitalsStore(modelContainer: try Self.olderBuildContainer(at: indexedURL))
        let some: Set<String> = ["c01", "c03", "c07", "c12"]
        var compared = 0
        for kind in ["engineRun", "dailyReport", "finding", "dailyReportShown", EventLogEntry.degradedKind] {
            compared += try await Self.agree("events(\(kind))", plain, indexed) { try await $0.events(kind: kind) }
            compared += try await Self.agree("events(\(kind), from:to:)", plain, indexed) {
                try await $0.events(kind: kind, from: Self.at(150), to: Self.at(350))
            }
            compared += try await Self.agree("events(\(kind), cycleIDs:)", plain, indexed) { try await $0.events(kind: kind, cycleIDs: some) }
            compared += try await Self.agree("events(\(kind), cycleIDs:recordedSince:)", plain, indexed) {
                try await $0.events(kind: kind, cycleIDs: some, recordedSince: Self.at(200))
            }
            compared += try await Self.agree("latestEventPerCycle(\(kind))", plain, indexed) { try await $0.latestEventPerCycle(kind: kind) }
            compared += try await Self.agree("cycleIDs(withEventKind: \(kind))", plain, indexed) { try await $0.cycleIDs(withEventKind: kind) }
            compared += try await Self.agree("cycleIDs(withEventKind: \(kind), recordedSince:)", plain, indexed) {
                try await $0.cycleIDs(withEventKind: kind, recordedSince: Self.at(250))
            }
        }
        for cycle in ["c03", "c07", "c11"] {
            compared += try await Self.agree("cycleEvents(\(cycle))", plain, indexed) {
                try await $0.cycleEvents(cycleID: cycle, kinds: ["engineRun", "dailyReport", "dailyReportShown"])
            }
        }
        for key in ["holiday.yearNotCovered", "engine.hardwareChange", "whoop.needsReauthorization", "never"] {
            compared += try await Self.agree("latestDegradationReason(\(key))", plain, indexed) { try await $0.latestDegradationReason(key: key) }
        }
        compared += try await Self.agree("recentEvents", plain, indexed) { try await $0.recentEvents(limit: 40) }
        compared += try await Self.agree("eventCountsByKind", plain, indexed) { try await $0.eventCountsByKind() }
        compared += try await Self.agree("eventCount", plain, indexed) { try await $0.eventCount() }

        let from = Date(timeIntervalSince1970: 1_790_000_000)
        let to = from.addingTimeInterval(30 * 86_400)
        let cycleIDs = Self.cycles.map { CycleID($0) }
        compared += try await Self.agree("cycles(from:to:)", plain, indexed) { try await $0.cycles(from: from, to: to) }
        compared += try await Self.agree("sleeps(from:to:)", plain, indexed) { try await $0.sleeps(from: from.addingTimeInterval(-86_400), to: to) }
        compared += try await Self.agree("latestCycle(before:)", plain, indexed) { try await $0.latestCycle(before: from.addingTimeInterval(7.5 * 86_400)) }
        compared += try await Self.agree("recoveries(forCycles:)", plain, indexed) { try await $0.recoveries(forCycles: cycleIDs) }
        compared += try await Self.agree("recovery(forCycle:)", plain, indexed) { try await $0.recovery(forCycle: CycleID("c05")) }
        compared += try await Self.agree("observationCount(kind:before:)", plain, indexed) {
            try await $0.observationCount(kind: .cycle, before: from.addingTimeInterval(10 * 86_400))
        }
        compared += try await Self.agree("exportEnvelope().observations", plain, indexed) { try await $0.exportEnvelope().observations }
        compared += try await Self.agree("exportEnvelope().events", plain, indexed) { try await $0.exportEnvelope().events }
        compared += try await Self.agree("removeEvents' rule is handed", plain, indexed) { store in
            let handed = Handed()
            let removed = try await store.removeEvents(kind: "engineRun", cycleIDs: Self.cycles, reading: ["dailyReportShown"]) {
                cycle, times, detail, context in
                let details = times.indices.map { String(decoding: detail($0), as: UTF8.self) }
                let marks = context.keys.sorted().map { "\($0)=\(context[$0]?.count ?? 0)" }
                handed.lines.append("\(cycle): \(times.map(\.timeIntervalSince1970)) \(details) \(marks)")
                return []
            }
            return handed.lines + ["removed \(removed)"]
        }
        #expect(compared > 50, "premise: \(compared) reads")
        print("store-indexes: \(compared) reads compared with and without the indexes")
    }
}
