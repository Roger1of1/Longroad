import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// ST-3 (`docs/research/2026-11-01-backend-and-prediction-research.md`, "Storage at multi-year scale"): what SwiftData's
/// history (Core Data's persistent history, the tables `ATRANSACTION`, `ACHANGE` and `ATRANSACTIONSTRING`) holds in the store
/// file, how fast it grows with the app's mornings, what of it is left after "Delete All Data" and the compaction, and what the
/// weekly prune leaves. The app reads no history: "Delete All Data" deletes all of it (`deleteAllRows()`, since build 10) and
/// `StoreHistoryPruneJob` deletes what is older than a week (`pruneChangeHistory(before:)`).
///
/// The store is built through the production factory and written through `VitalsStore` as the pipeline writes it
/// (`writeMorning`). After each phase the container is released and the test waits until the file is quiet, then reads it
/// with SQLite: every table and its row count, so nothing is missed. Its lines start with `store-history:`.
///
/// It asserts only what must hold whatever SwiftData records: the raw entity tables count what `VitalsStore.rowCounts()`
/// counts, and after Delete All Data and the compaction the eight tables are empty and a marker string written into every
/// kind of row is gone from the file and its log (a history row that kept a deleted value, a tombstone, would fail that).
/// History rows that remain are reported as a known issue (build 10: only Core Data's one-row string table of author and
/// bundle names). The prune test asserts that a cutoff before every write keeps the log and one after them empties it.
///
/// Serialized like every suite that builds on-disk containers (see `SchemaTests`); the store lives in a temporary directory.
@Suite("Storage: SwiftData history in the store file (ST-3)", .serialized)
struct StoreHistoryTests {

    /// A string written into every kind of row (payloads, details, headlines, labels, notes) and nowhere else.
    private static let residue = "LONGROAD-HISTORY-RESIDUE-4c81e2"
    private static let firstMorning = Date(timeIntervalSince1970: 1_790_000_000)
    /// Mornings written before the first look at the file, and in all; growth is measured between the two looks.
    private static let firstLook = 7
    private static let mornings = 28
    /// Two years of mornings, for the extrapolation printed with the growth.
    private static let twoYears = 730

    private static let entityNames: [String] = [
        "RawObservation", "EngineStateRecord", "EventLogEntry", "DailySettlement",
        "JournalTag", "SceneSnapshotRecord", "FocusSessionRecord", "ExperimentUnitRecord",
    ]

    /// Core Data's table for an entity: `Z` and the entity name in capitals.
    private static func table(of entity: String) -> String {
        "Z" + entity.uppercased()
    }

    /// Core Data's persistent-history tables (`ATRANSACTION`, `ACHANGE`, `ATRANSACTIONSTRING`), and any table a later release
    /// adds beside them under the same naming.
    static func isHistoryTable(_ name: String) -> Bool {
        let upper = name.uppercased()
        return upper.hasPrefix("A") && (upper.contains("TRANSACTION") || upper.contains("CHANGE") || upper.contains("HISTORY"))
    }

    private static func kind(of table: String) -> String {
        if isHistoryTable(table) { return "history" }
        if table.hasPrefix("Z_") { return "core-data" }
        if entityNames.map({ Self.table(of: $0) }).contains(table) { return "entity" }
        if table.hasPrefix("sqlite_") { return "sqlite" }
        return "other"
    }

    private func makeStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("StoreHistoryTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
    }

    private func removeStore(at storeURL: URL) {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    // MARK: - The app's writes

    /// One morning as the pipeline writes it, call for call and save for save: the night's cycle (inserted, still open) and
    /// the previous one closed (replaced), the recovery, the engine snapshot (updated in place), the checkpoint group (rows
    /// replaced and removed), the run's events, the settlement (provisional, then scored: an update), four scene snapshots
    /// (trimmed to `keepSceneSnapshots`: deletes), and once a week the weekly age state and a focus session (started, then
    /// ended: an update) with its experiment unit. On day 14 the weekly state is deleted.
    private static func writeMorning(_ day: Int, into store: VitalsStore) async throws {
        let start = firstMorning.addingTimeInterval(Double(day) * 86_400)
        let cycleID = String(93_000 + day)
        let marked = Data("{\"note\":\"\(residue)\",\"day\":\(day)}".utf8)

        _ = try await store.ingest(cycle: CycleRecord(
            cycleID: CycleID(cycleID), start: start, end: nil, timezoneOffset: 0,
            strain: nil, scoreState: .pendingScore, updatedAt: start
        ), fetchedAt: start)
        if day > 0 {
            _ = try await store.ingest(cycle: CycleRecord(
                cycleID: CycleID(String(93_000 + day - 1)), start: start.addingTimeInterval(-86_400), end: start,
                timezoneOffset: 0, strain: 11.5, scoreState: .scored, updatedAt: start.addingTimeInterval(60)
            ), fetchedAt: start)
        }
        _ = try await store.ingest(recovery: RecoveryRecord(
            cycleID: CycleID(cycleID), sleepID: SleepID("s-\(cycleID)"), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 61, spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: start.addingTimeInterval(120)
        ), fetchedAt: start)

        try await store.saveEngineSnapshot(marked, engineVersion: "2.19.0", at: start)
        try await store.replaceStates(
            featureKeyPrefix: "_checkpoint.", keeping: ["_checkpoint.\(day / 7 - 1)"],
            upserting: [(featureKey: "_checkpoint.\(day / 7)", payload: marked, engineVersion: "2.19.0", at: start)]
        )
        try await store.appendEvents([
            (cycleID: cycleID, kind: "engineRun", detail: marked, at: start),
            (cycleID: cycleID, kind: "settlement", detail: marked, at: start),
            (cycleID: cycleID, kind: "dailyReport", detail: marked, at: start),
        ])

        var settlement = DailySettlementSnapshot(
            cycleID: cycleID, sleepID: "s-\(cycleID)", sourceUpdatedAt: start, settledAt: start,
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39, statusTier: 2,
            contextLabels: ["WEEKEND", residue], headline: "\(residue) \(day)", advice: "a",
            dataQuality: .partial, isProvisional: true,
            ladderPayload: marked, ageEngineVersion: "3.6.0"
        )
        try await store.upsertSettlement(settlement)
        settlement.isProvisional = false
        settlement.dataQuality = .complete
        settlement.settledAt = start.addingTimeInterval(3_600)
        try await store.upsertSettlement(settlement)

        for hour in 0..<4 {
            try await store.saveSceneSnapshot(SceneSnapshotSnapshot(
                cycleID: cycleID, generatedAt: start.addingTimeInterval(Double(hour) * 3_600), reason: "settlement",
                payload: marked
            ))
        }

        if day % 7 == 0 {
            try await store.saveState(featureKey: "_ageWeekly", payload: marked, engineVersion: "3.6.0", at: start)
            let sessionID = "session-\(day)"
            let sessionStart = start.addingTimeInterval(36_000)
            var session = FocusSessionSnapshot(
                sessionID: sessionID, kind: "reading", start: sessionStart, end: nil, endReason: nil, statusTier: 2,
                readingMinutes: 25, walkingMinutes: 5, segmentsPayload: marked, costPayload: nil,
                selfRating: nil, experimentArm: "treatment", hrCoverage: 0
            )
            try await store.upsertFocusSession(session)
            try await store.upsertExperimentUnits([ExperimentUnitSnapshot(
                unitID: "\(sessionID)#0", sessionID: sessionID, readingIndex: 0, cycleID: cycleID,
                plannedStart: sessionStart, payload: marked, updatedAt: sessionStart
            )])
            session.end = sessionStart.addingTimeInterval(1_800)
            session.endReason = "user"
            session.costPayload = marked
            session.hrCoverage = 0.8
            try await store.upsertFocusSession(session)
        }
        if day == 14 {
            _ = try await store.deleteState(featureKey: "_ageWeekly")
        }
    }

    /// Writes mornings `days` through the production factory (the first phase also imports a WHOOP journal tag, the only
    /// way that table is written) and returns the store's own row counts. The container is released on return.
    private func writeMornings(_ days: Range<Int>, at storeURL: URL) async throws -> [String: Int] {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        if days.lowerBound == 0 {
            let tag = ExportEnvelope.JournalTag(
                cycleStart: Self.firstMorning, cycleEnd: Self.firstMorning.addingTimeInterval(86_400),
                question: "Have any alcoholic drinks?", answeredYes: true, notes: Self.residue
            )
            let envelope = ExportEnvelope(
                schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Self.firstMorning,
                observations: [], settlements: [], events: [], journalTags: [tag]
            )
            _ = try await store.importEnvelope(envelope)
        }
        for day in days {
            try await Self.writeMorning(day, into: store)
        }
        return try await store.rowCounts()
    }

    /// The weekly prune's call (`StoreHistoryPruneJob`) through the production factory; the container is released on return.
    private func pruneHistory(at storeURL: URL, before cutoff: Date) async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        try await store.pruneChangeHistory(before: cutoff)
    }

    /// "Delete All Data" as `DataErasureService` does it: every row deleted in one save, then the compaction scheduled.
    private func deleteAllData(at storeURL: URL) async throws -> Int {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        let deleted = try await store.deleteAllRows()
        try await store.scheduleCompaction()
        return deleted
    }

    // MARK: - Looking at the file

    /// What the file holds after a phase: every table's row count, bytes per table and index when SQLite has `dbstat`.
    private struct FileLook {
        let counts: [String: Int]
        let bytes: [String: Int]?
        let fileBytes: Int

        var historyTables: [String] {
            counts.keys.filter { StoreHistoryTests.isHistoryTable($0) }.sorted()
        }

        /// Bytes of the history tables and their indexes (any b-tree whose name contains a history table's name).
        var historyBytes: Int? {
            guard let bytes else { return nil }
            let tables = historyTables.map { $0.uppercased() }
            return bytes.reduce(0) { total, entry in
                let name = entry.key.uppercased()
                return tables.contains { name.contains($0) } ? total + entry.value : total
            }
        }
    }

    /// Waits until the file is quiet, then prints and returns every table's row count (and the history tables' details).
    private func look(at storeURL: URL, phase: String) async throws -> FileLook {
        let quiet = try await SQLiteStoreFile.waitUntilQuiet(storeURL)
        #expect(quiet, "\(phase): another connection kept the store busy for 5 s")
        let file = try SQLiteStoreFile(storeURL)
        let found = FileLook(counts: try file.rowCounts(), bytes: file.bytesByName(), fileBytes: try file.fileBytes())
        print("store-history: \(phase): \(found.counts.count) tables, file \(found.fileBytes) bytes")
        for table in found.counts.keys.sorted() {
            let size: String = found.bytes?[table].map { ", \($0) bytes" } ?? ""
            print("store-history: \(phase): \(Self.kind(of: table)) \(table): \(found.counts[table] ?? 0) rows\(size)")
        }
        for table in found.historyTables {
            for line in Self.historyDetails(table, in: file) {
                print("store-history: \(phase): \(line)")
            }
        }
        return found
    }

    /// A history table's columns, its changes by entity and type (`ZCHANGETYPE`: 0 insert, 1 update, 2 delete), and the
    /// span of its transactions' timestamps. Core Data's history schema is private, so each query runs only when its columns
    /// are there, and a failed query is printed, never thrown.
    private static func historyDetails(_ table: String, in file: SQLiteStoreFile) -> [String] {
        var lines: [String] = []
        let columns: [String] = (try? file.columnNames(table)) ?? []
        lines.append("\(table) columns: \(columns.joined(separator: ", "))")
        let quoted = SQLiteStoreFile.quoted(table)
        var queries: [(label: String, sql: String)] = []
        if columns.contains("ZCHANGETYPE"), columns.contains("ZENTITY") {
            queries.append((
                label: "\(table) by entity and change type",
                sql: "SELECT coalesce(p.Z_NAME, c.ZENTITY), c.ZCHANGETYPE, count(*) FROM \(quoted) c "
                    + "LEFT JOIN Z_PRIMARYKEY p ON p.Z_ENT = c.ZENTITY GROUP BY 1, 2 ORDER BY 1, 2"
            ))
        }
        for query in queries {
            do {
                let rows: [[String?]] = try file.rows(query.sql)
                let text: String = rows.map { row in row.map { $0 ?? "NULL" }.joined(separator: " ") }.joined(separator: "; ")
                lines.append("\(query.label): \(text)")
            } catch {
                lines.append("\(query.label): query failed, \(error)")
            }
        }
        guard columns.contains("ZTIMESTAMP") else { return lines }
        do {
            let span: [String?] = try file.rows("SELECT min(ZTIMESTAMP), max(ZTIMESTAMP) FROM \(quoted)").first ?? []
            let seconds: [Double] = span.compactMap { text in text.flatMap { Double($0) } }
            if seconds.count == 2 {
                // Core Data's timestamps count seconds from 1 January 2001.
                let earliest = Date(timeIntervalSinceReferenceDate: seconds[0])
                let latest = Date(timeIntervalSinceReferenceDate: seconds[1])
                lines.append("\(table) records writes from \(earliest) to \(latest)")
            }
        } catch {
            lines.append("\(table) timestamps: query failed, \(error)")
        }
        return lines
    }

    /// Prints how the history tables grew per morning between the two looks, and what two years of mornings would hold.
    private func printGrowth(from first: FileLook, to second: FileLook) {
        let tables = Set(first.historyTables).union(second.historyTables).sorted()
        guard !tables.isEmpty else {
            print("store-history: no history tables: SwiftData keeps no history in this store on this toolchain")
            return
        }
        let elapsed = Double(Self.mornings - Self.firstLook)
        let remaining = Double(Self.twoYears - Self.firstLook)
        var grows = false
        for table in tables {
            let before = first.counts[table] ?? 0
            let after = second.counts[table] ?? 0
            let perMorning = Double(after - before) / elapsed
            let projected = Int((Double(before) + perMorning * remaining).rounded())
            grows = grows || after > before
            print("store-history: growth: \(table) \(before) rows after \(Self.firstLook) mornings, \(after) after \(Self.mornings): "
                + "\(String(format: "%.1f", perMorning)) a morning, about \(projected) after \(Self.twoYears)")
        }
        if let before = first.historyBytes, let after = second.historyBytes {
            let perMorning = Double(after - before) / elapsed
            let projected = Double(before) + perMorning * remaining
            print("store-history: growth: history tables and indexes \(before) bytes, then \(after): "
                + "\(Int(perMorning.rounded())) bytes a morning, about \(String(format: "%.1f", projected / 1_048_576)) MB after \(Self.twoYears)")
        } else {
            print("store-history: growth: bytes per table unavailable (this SQLite has no dbstat)")
        }
        if grows {
            print("store-history: FINDING (ST-3): the history grows with every morning; the weekly StoreHistoryPruneJob keeps one week of it")
        }
    }

    /// History rows left after Delete All Data and the compaction are a known issue: since build 10 the deletion removes the
    /// transactions and changes, and only Core Data's string table (author and bundle names) kept a row; with none left,
    /// nothing is recorded. Synchronous, so `withKnownIssue` is not the
    /// async overload.
    private static func expectNoHistoryLeft(_ remaining: [String: Int]) {
        let rows = remaining.values.reduce(0, +)
        let listing: String = remaining.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        if rows > 0 {
            print("store-history: FINDING (ST-3): after Delete All Data and the compaction \(rows) history rows remain (\(listing))")
        }
        withKnownIssue(
            "ST-3: after Delete All Data, Core Data's history string table (author and bundle names, no data of the person's) can keep a row",
            isIntermittent: true
        ) {
            #expect(rows == 0, "history rows left after Delete All Data and the compaction: \(listing)")
        }
    }

    // MARK: - The test

    @Test("SwiftData history across 28 mornings and after Delete All Data plus the compaction: every table printed; entity tables empty and the deleted values gone from the file afterwards")
    func historyAcrossMorningsAndDeleteAllData() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }

        _ = try await writeMornings(0..<Self.firstLook, at: storeURL)
        let first = try await look(at: storeURL, phase: "after \(Self.firstLook) mornings")
        let storeCounts = try await writeMornings(Self.firstLook..<Self.mornings, at: storeURL)
        let second = try await look(at: storeURL, phase: "after \(Self.mornings) mornings")

        // The raw tables are the entities' tables: they count what the store counts.
        for entity in Self.entityNames {
            #expect(second.counts[Self.table(of: entity)] == storeCounts[entity], "\(entity): raw table vs rowCounts()")
        }
        #expect(storeCounts["DailySettlement"] == Self.mornings)
        #expect(storeCounts["SceneSnapshotRecord"] == VitalsStore.keepSceneSnapshots)
        printGrowth(from: first, to: second)

        let deleted = try await deleteAllData(at: storeURL)
        #expect(deleted == storeCounts.values.reduce(0, +))
        _ = try await look(at: storeURL, phase: "after Delete All Data")

        // The next launch compacts before it opens the container (`VitalsSchema.container(at:)`); the same call, here
        // directly, after the file is quiet.
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))
        let attempt = VitalsStoreCompaction.compactIfPending(storeURL: storeURL)
        print("store-history: compaction: \(attempt.map { String(describing: $0) } ?? "no marker")")
        #expect(attempt?.outcome.isDone == true && attempt?.stillPending == false, "compaction: \(String(describing: attempt))")
        let final = try await look(at: storeURL, phase: "after the compaction")

        for entity in Self.entityNames {
            #expect(final.counts[Self.table(of: entity)] == 0, "\(entity) rows left after Delete All Data")
        }
        #expect(
            !SQLiteStoreFile.filesHold(Data(Self.residue.utf8), storeURL: storeURL),
            "a deleted value is still in default.store or its log after the compaction"
        )
        var remaining: [String: Int] = [:]
        for table in final.historyTables {
            remaining[table] = final.counts[table] ?? 0
        }
        Self.expectNoHistoryLeft(remaining)
    }

    /// Rows of the history tables that hold transactions and changes; Core Data's string table (author and bundle names, one
    /// row after a full deletion on build 10) is left out, since deleting history need not empty it.
    private static func transactionRows(_ look: FileLook) -> [String: Int] {
        var rows: [String: Int] = [:]
        for table in look.historyTables where !table.uppercased().contains("STRING") {
            rows[table] = look.counts[table] ?? 0
        }
        return rows
    }

    @Test("Pruning the change history (StoreHistoryPruneJob's call): a cutoff before every write keeps all of it; one after them deletes every transaction and change; the rows themselves stay")
    func pruneKeepsRecentHistoryAndTheRows() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        // History timestamps are the wall-clock times of the saves, not the dates of the rows written.
        let started = Date()
        let storeCounts = try await writeMornings(0..<Self.firstLook, at: storeURL)
        let written = try await look(at: storeURL, phase: "prune: after \(Self.firstLook) mornings")
        let history = Self.transactionRows(written)
        guard history.values.reduce(0, +) > 0 else {
            print("store-history: prune: no history rows to prune: SwiftData keeps no history in this store on this toolchain")
            return
        }

        try await pruneHistory(at: storeURL, before: started.addingTimeInterval(-3_600))
        let kept = try await look(at: storeURL, phase: "prune: cutoff an hour before the first write")
        #expect(Self.transactionRows(kept) == history, "a cutoff before every write deleted history")

        try await pruneHistory(at: storeURL, before: Date().addingTimeInterval(60))
        let pruned = try await look(at: storeURL, phase: "prune: cutoff after the last write")
        let left = Self.transactionRows(pruned)
        #expect(left.values.reduce(0, +) == 0, "history left after a cutoff past every write: \(left)")
        for entity in Self.entityNames {
            #expect(pruned.counts[Self.table(of: entity)] == storeCounts[entity], "\(entity): the prune changed the rows")
        }
    }
}
