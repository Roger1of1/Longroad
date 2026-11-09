import Foundation
import SQLite3
import Testing
@testable import Storage

/// The index step on plain SQLite files that have Core Data's layout of the two tables (`VitalsStoreIndexes`; the data review's
/// D5, Roger, 9 November 2026: "清理旧记录加索引"). These run on Linux too, against the system SQLite
/// (tools/linux-check/Package.swift.linux), and on the Mac against Apple's. The SwiftData side (stores SwiftData wrote, opened
/// by the app, by a build without the step and by the widget, and the store's readers with and without the indexes) is
/// `StoreIndexesTests`, Mac-only.
@Suite("Store indexes on the SQLite file (D5)", .serialized)
struct StoreIndexesSQLiteTests {

    /// The two tables as Core Data creates them for schemas 4.0.0 and 5.0.0, copied from the committed fixture stores'
    /// `sqlite_master` (`Fixtures/StoreFixtures`, Xcode 26.3 and 27.1, both schemas).
    static let eventTable = "CREATE TABLE ZEVENTLOGENTRY ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZRECORDEDAT TIMESTAMP, ZCYCLEID VARCHAR, ZKIND VARCHAR, ZDETAIL BLOB )"
    static let observationTable = "CREATE TABLE ZRAWOBSERVATION ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZFETCHEDAT TIMESTAMP, ZOBSERVEDAT TIMESTAMP, ZSOURCEUPDATEDAT TIMESTAMP, ZEXTERNALID VARCHAR, ZKIND VARCHAR, ZPAYLOAD BLOB )"
    /// Another of Core Data's tables, which the step never touches.
    static let metadataTable = "CREATE TABLE Z_METADATA (Z_VERSION INTEGER PRIMARY KEY, Z_UUID VARCHAR(255), Z_PLIST BLOB)"

    static let names = VitalsStoreIndexes.all.map(\.name)
    static let kinds = ["engineRun", "dailyReport", "degraded", "finding"]

    // MARK: - Scratch stores

    /// A store file in a directory of its own, in WAL mode as Core Data's are.
    struct Scratch {
        let directory: URL
        var storeURL: URL { directory.appendingPathComponent("default.store") }

        /// Creates the file with `tables`, then `rows` rows in each of the two tables that are among them (times, cycles and
        /// kinds from `seed`, with many equal times), or no file at all for `tables == nil`.
        init(tables: [String]?, rows: Int = 0, seed: UInt64 = 1) throws {
            directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("StoreIndexesSQLiteTests-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            guard let tables else { return }
            var random = SplitMix64(seed: seed)
            var inserts: [String] = []
            for key in 0..<rows {
                let time = Double(random.next() % 40)
                let cycle = Scratch.cycle(Int(random.next() % 30))
                let kind = StoreIndexesSQLiteTests.kinds[Int(random.next() % 4)]
                if tables.contains(StoreIndexesSQLiteTests.eventTable) {
                    inserts.append(
                        "INSERT INTO ZEVENTLOGENTRY VALUES (\(key + 1), 3, 1, \(time), '\(cycle)', '\(kind)', randomblob(\(64 + key % 300)))"
                    )
                }
                if tables.contains(StoreIndexesSQLiteTests.observationTable) {
                    let observationKind = random.next() % 2 == 0 ? "cycle" : "recovery"
                    let observed = Double(random.next() % 40)
                    inserts.append(
                        "INSERT INTO ZRAWOBSERVATION VALUES (\(key + 1), 1, 1, 0, \(observed), 0, '\(cycle)', '\(observationKind)', randomblob(48))"
                    )
                }
            }
            // The journal mode outside the transaction, as SQLite requires.
            try Self.execute(["PRAGMA journal_mode = WAL", "BEGIN"] + tables + inserts + ["COMMIT"], creating: storeURL)
        }

        /// A cycle identifier, two digits.
        static func cycle(_ number: Int) -> String {
            number < 10 ? "c0\(number)" : "c\(number)"
        }

        func remove() {
            try? FileManager.default.removeItem(at: directory)
        }

        /// Runs `statements` in order on a new connection that creates the file.
        static func execute(_ statements: [String], creating url: URL) throws {
            var handle: OpaquePointer?
            let opened: Int32 = url.withUnsafeFileSystemRepresentation { path in
                sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
            }
            defer { sqlite3_close(handle) }
            guard opened == SQLITE_OK, let handle else {
                throw SQLiteStoreFile.Failure(code: opened, message: "could not create \(url.path)")
            }
            for statement in statements {
                let code = sqlite3_exec(handle, statement, nil, nil, nil)
                guard code == SQLITE_OK else {
                    let message: String = sqlite3_errmsg(handle).map { String(cString: $0) } ?? ""
                    throw SQLiteStoreFile.Failure(code: code, message: "\(statement): \(message)")
                }
            }
        }
    }

    /// A seeded generator, so a failing seed can be replayed.
    struct SplitMix64: RandomNumberGenerator {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// Longroad's indexes in the file: name → (table, columns in order).
    static func indexes(in storeURL: URL) throws -> [String: (table: String, columns: [String])] {
        let file = try SQLiteStoreFile(storeURL)
        var found: [String: (table: String, columns: [String])] = [:]
        for row in try file.rows("SELECT name, tbl_name FROM sqlite_master WHERE type = 'index' AND name LIKE 'LR\\_%' ESCAPE '\\'") {
            guard row.count == 2, let name = row[0], let table = row[1] else { continue }
            let columns = try file.rows("PRAGMA index_info(\(SQLiteStoreFile.quoted(name)))").compactMap { $0.count > 2 ? $0[2] : nil }
            found[name] = (table, columns)
        }
        return found
    }

    /// Every row of the two tables that exist, as text, in row order.
    static func contents(of storeURL: URL) throws -> [[String?]] {
        let file = try SQLiteStoreFile(storeURL)
        let tables = Set(try file.tableNames())
        var rows: [[String?]] = []
        if tables.contains("ZEVENTLOGENTRY") {
            rows += try file.rows("SELECT Z_PK, ZRECORDEDAT, ZCYCLEID, ZKIND, hex(ZDETAIL) FROM ZEVENTLOGENTRY ORDER BY Z_PK")
        }
        if tables.contains("ZRAWOBSERVATION") {
            rows += try file.rows("SELECT Z_PK, ZOBSERVEDAT, ZEXTERNALID, ZKIND, hex(ZPAYLOAD) FROM ZRAWOBSERVATION ORDER BY Z_PK")
        }
        return rows
    }

    // MARK: - Creating them

    @Test("A store with Core Data's two tables gets the four indexes on (ZKIND, ZRECORDEDAT), (ZKIND, ZCYCLEID), (ZKIND, ZEXTERNALID) and (ZKIND, ZOBSERVEDAT); every row is as before, the file passes SQLite's integrity check, and the log is checkpointed")
    func createsTheFour() throws {
        let scratch = try Scratch(tables: [Self.metadataTable, Self.eventTable, Self.observationTable], rows: 300)
        defer { scratch.remove() }
        let before = try Self.contents(of: scratch.storeURL)

        let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(outcome == VitalsStoreIndexes.Outcome(created: Self.names))
        #expect(outcome.isComplete)

        let found = try Self.indexes(in: scratch.storeURL)
        #expect(found.count == 4)
        #expect(found["LR_EVENT_KIND_RECORDEDAT"]?.table == "ZEVENTLOGENTRY")
        #expect(found["LR_EVENT_KIND_RECORDEDAT"]?.columns == ["ZKIND", "ZRECORDEDAT"])
        #expect(found["LR_EVENT_KIND_CYCLEID"]?.table == "ZEVENTLOGENTRY")
        #expect(found["LR_EVENT_KIND_CYCLEID"]?.columns == ["ZKIND", "ZCYCLEID"])
        #expect(found["LR_OBSERVATION_KIND_EXTERNALID"]?.table == "ZRAWOBSERVATION")
        #expect(found["LR_OBSERVATION_KIND_EXTERNALID"]?.columns == ["ZKIND", "ZEXTERNALID"])
        #expect(found["LR_OBSERVATION_KIND_OBSERVEDAT"]?.table == "ZRAWOBSERVATION")
        #expect(found["LR_OBSERVATION_KIND_OBSERVEDAT"]?.columns == ["ZKIND", "ZOBSERVEDAT"])
        #expect(try Self.contents(of: scratch.storeURL) == before)
        let file = try SQLiteStoreFile(scratch.storeURL)
        #expect(try file.integrityCheck() == "ok")
        #expect(try file.rows("PRAGMA journal_mode") == [["wal"]], "the store keeps its WAL mode")
        let log = scratch.storeURL.path + "-wal"
        let logBytes = (try? FileManager.default.attributesOfItem(atPath: log)[.size] as? Int) ?? 0
        #expect(logBytes == 0, "the TRUNCATE checkpoint emptied the log (or the last close removed it)")
    }

    @Test("A second run reads sqlite_master and writes nothing: no index created, the schema version and the file's bytes unchanged")
    func secondRunChangesNothing() throws {
        let scratch = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 50)
        defer { scratch.remove() }
        #expect(VitalsStoreIndexes.ensure(storeURL: scratch.storeURL).created == Self.names)
        let schemaVersion = try SQLiteStoreFile(scratch.storeURL).integer("PRAGMA schema_version")
        let bytes = try Data(contentsOf: scratch.storeURL)

        let second = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(second == VitalsStoreIndexes.Outcome())
        #expect(try Data(contentsOf: scratch.storeURL) == bytes)
        #expect(try SQLiteStoreFile(scratch.storeURL).integer("PRAGMA schema_version") == schemaVersion)
        #expect(try Self.indexes(in: scratch.storeURL).count == 4)
    }

    @Test("No store file yet (the first launch): nothing is opened or created, and the four wait for a later launch")
    func noFileWaits() throws {
        let scratch = try Scratch(tables: nil)
        defer { scratch.remove() }
        let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(outcome == VitalsStoreIndexes.Outcome(waiting: Self.names))
        #expect(outcome.isComplete && outcome.problem == nil)
        let left = try FileManager.default.contentsOfDirectory(atPath: scratch.directory.path)
        #expect(left.isEmpty, "no file, log or shared-memory file was created: \(left)")
    }

    @Test("A file without the tables waits quietly; with one table, its two indexes are made and the other two wait; once the second table exists, the next run makes those")
    func waitsForTheTables() throws {
        let scratch = try Scratch(tables: [Self.metadataTable])
        defer { scratch.remove() }
        #expect(VitalsStoreIndexes.ensure(storeURL: scratch.storeURL) == VitalsStoreIndexes.Outcome(waiting: Self.names))
        #expect(try Self.indexes(in: scratch.storeURL).isEmpty)

        _ = try SQLiteStoreFile(scratch.storeURL).rows(Self.eventTable)
        let first = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(first == VitalsStoreIndexes.Outcome(
            created: ["LR_EVENT_KIND_RECORDEDAT", "LR_EVENT_KIND_CYCLEID"],
            waiting: ["LR_OBSERVATION_KIND_EXTERNALID", "LR_OBSERVATION_KIND_OBSERVEDAT"]
        ))

        _ = try SQLiteStoreFile(scratch.storeURL).rows(Self.observationTable)
        let second = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(second == VitalsStoreIndexes.Outcome(created: ["LR_OBSERVATION_KIND_EXTERNALID", "LR_OBSERVATION_KIND_OBSERVEDAT"]))
        #expect(try Self.indexes(in: scratch.storeURL).count == 4)
    }

    // MARK: - Failures stay failures, never a crash or a lost row

    @Test("Another connection writing past the budget: the step reports busy, creates nothing and leaves the rows; once the lock goes, the next run makes all four")
    func busyWriterStopsTheStep() throws {
        let scratch = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 40)
        defer { scratch.remove() }
        let before = try Self.contents(of: scratch.storeURL)
        do {
            let writer = try SQLiteStoreFile(scratch.storeURL)
            _ = try writer.rows("BEGIN IMMEDIATE")
            let started = ProcessInfo.processInfo.systemUptime
            let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL, budget: 0.2)
            let elapsed = ProcessInfo.processInfo.systemUptime - started
            #expect(outcome == VitalsStoreIndexes.Outcome(missing: Self.names, problem: .busy(.create("LR_EVENT_KIND_RECORDEDAT"))))
            #expect(!outcome.isComplete)
            #expect(elapsed < 2, "bounded by the budget: \(elapsed) s")
            _ = try writer.rows("ROLLBACK")
        }
        #expect(try Self.indexes(in: scratch.storeURL).isEmpty)
        #expect(try Self.contents(of: scratch.storeURL) == before)
        #expect(VitalsStoreIndexes.ensure(storeURL: scratch.storeURL).created == Self.names)
    }

    @Test("The budget spent while an index is built: SQLite rolls that statement back, the step reports the time-out and stops, the file stays whole; the next run makes all four")
    func budgetRunsOut() throws {
        let scratch = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 500)
        defer { scratch.remove() }
        let before = try Self.contents(of: scratch.storeURL)
        let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL, budget: 0, progressInterval: 1)
        #expect(outcome == VitalsStoreIndexes.Outcome(missing: Self.names, problem: .timedOut(.create("LR_EVENT_KIND_RECORDEDAT"))))
        #expect(try Self.indexes(in: scratch.storeURL).isEmpty)
        #expect(try SQLiteStoreFile(scratch.storeURL).integrityCheck() == "ok")
        #expect(try Self.contents(of: scratch.storeURL) == before)
        #expect(VitalsStoreIndexes.ensure(storeURL: scratch.storeURL).created == Self.names)
    }

    @Test("A reader in the middle of a read (the widget) does not stop the step: the four are committed, the checkpoint it keeps from emptying the log is no problem, and the reader sees them in its next transaction")
    func readerDoesNotStopTheStep() throws {
        let scratch = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 40)
        defer { scratch.remove() }
        let reader = try SQLiteStoreFile(scratch.storeURL)
        _ = try reader.rows("BEGIN")
        #expect(try reader.rowCount("ZEVENTLOGENTRY") == 40)
        let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL, budget: 0.3)
        #expect(outcome == VitalsStoreIndexes.Outcome(created: Self.names))
        _ = try reader.rows("COMMIT")
        let seen = try reader.integer("SELECT count(*) FROM sqlite_master WHERE type = 'index' AND name LIKE 'LR\\_%' ESCAPE '\\'")
        #expect(seen == 4)
        #expect(try reader.rowCount("ZEVENTLOGENTRY") == 40)
    }

    @Test("A column a later schema renamed fails only its own index, with SQLite's message; the other three are made")
    func renamedColumnFailsItsIndexOnly() throws {
        let renamed = Self.eventTable.replacingOccurrences(of: "ZCYCLEID", with: "ZCYCLE")
        let scratch = try Scratch(tables: [renamed, Self.observationTable], rows: 10)
        defer { scratch.remove() }
        let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(outcome.created == ["LR_EVENT_KIND_RECORDEDAT", "LR_OBSERVATION_KIND_EXTERNALID", "LR_OBSERVATION_KIND_OBSERVEDAT"])
        #expect(outcome.missing == ["LR_EVENT_KIND_CYCLEID"])
        guard case .failed(.create("LR_EVENT_KIND_CYCLEID"), let code, let message)? = outcome.problem else {
            Issue.record("expected a failed create, got \(String(describing: outcome.problem))")
            return
        }
        #expect(code & 0xFF == 1, "SQLITE_ERROR")
        #expect(message.contains("ZCYCLEID"), "\(message)")
    }

    @Test("Every name in the statements is a bare identifier of capitals and underscores (no quoting, so a missing column fails), and the index names start with LR_, which Core Data never uses")
    func namesAreBareIdentifiers() throws {
        let identifier = try Regex("^[A-Z_]+$")
        for index in VitalsStoreIndexes.all {
            for name in [index.name, index.table] + index.columns {
                #expect(name.wholeMatch(of: identifier) != nil, "\(name)")
            }
            #expect(index.name.hasPrefix("LR_"))
            #expect(index.createStatement == "CREATE INDEX IF NOT EXISTS \(index.name) ON \(index.table) (\(index.columns.joined(separator: ", ")))")
        }
        #expect(Set(VitalsStoreIndexes.all.map(\.name)).count == 4)
    }

    @Test("A file that is not a database is a failure, never a crash, and is left as it was")
    func notADatabase() throws {
        let scratch = try Scratch(tables: nil)
        defer { scratch.remove() }
        let bytes = Data(repeating: 0x2A, count: 4_096)
        try bytes.write(to: scratch.storeURL)
        let outcome = VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        #expect(outcome.created.isEmpty && outcome.missing == Self.names)
        guard case .failed(.readSchema, let code, _)? = outcome.problem else {
            Issue.record("expected a failed schema read, got \(String(describing: outcome.problem))")
            return
        }
        #expect(code & 0xFF == SQLITE_NOTADB)
        #expect(try Data(contentsOf: scratch.storeURL) == bytes)
    }

    // MARK: - What they change for the reads

    /// The reads' SQL in the shape Core Data issues them (the columns of the row, `t0`, the predicate in parentheses), with
    /// arguments inlined. `cycles` are the cycles an `IN` list names.
    static func readQueries(kind: String, time: Double, cycles: [String]) -> [(name: String, sql: String, ascending: Bool)] {
        let event = "SELECT t0.Z_PK, t0.Z_OPT, t0.ZRECORDEDAT, t0.ZCYCLEID, t0.ZKIND, t0.ZDETAIL FROM ZEVENTLOGENTRY t0"
        let observation = "SELECT t0.Z_PK, t0.Z_OPT, t0.ZFETCHEDAT, t0.ZOBSERVEDAT, t0.ZSOURCEUPDATEDAT, t0.ZEXTERNALID, t0.ZKIND, t0.ZPAYLOAD FROM ZRAWOBSERVATION t0"
        let list = cycles.map { "'\($0)'" }.joined(separator: ",")
        return [
            ("events(kind:)", "\(event) WHERE t0.ZKIND = '\(kind)' ORDER BY t0.ZRECORDEDAT", true),
            ("events(kind:from:to:)", "\(event) WHERE ( t0.ZKIND = '\(kind)' AND t0.ZRECORDEDAT >= \(time) AND t0.ZRECORDEDAT < \(time + 10)) ORDER BY t0.ZRECORDEDAT", true),
            ("events(kind:cycleIDs:)", "\(event) WHERE ( t0.ZKIND = '\(kind)' AND t0.ZCYCLEID IN (\(list))) ORDER BY t0.ZRECORDEDAT", true),
            ("events(kind:cycleIDs:recordedSince:)", "\(event) WHERE ( t0.ZKIND = '\(kind)' AND t0.ZCYCLEID IN (\(list)) AND t0.ZRECORDEDAT >= \(time)) ORDER BY t0.ZRECORDEDAT", true),
            ("appendEvent(sameCycleOnly:)", "\(event) WHERE ( t0.ZKIND = '\(kind)' AND t0.ZCYCLEID = '\(cycles[0])') ORDER BY t0.ZRECORDEDAT", true),
            ("export (every event)", "\(event) ORDER BY t0.ZRECORDEDAT", true),
            ("observations(kind:from:to:)", "\(observation) WHERE ( t0.ZKIND = 'cycle' AND t0.ZOBSERVEDAT >= \(time) AND t0.ZOBSERVEDAT < \(time + 10)) ORDER BY t0.ZOBSERVEDAT", true),
            ("findObservation", "\(observation) WHERE ( t0.ZKIND = 'cycle' AND t0.ZEXTERNALID = '\(cycles[0])')", true),
            ("export (every observation)", "\(observation) ORDER BY t0.ZOBSERVEDAT", true),
            ("latestDegradationReason", "\(event) WHERE t0.ZKIND = '\(kind)' ORDER BY t0.ZRECORDEDAT DESC", false),
            ("latestCycle(before:)", "\(observation) WHERE ( t0.ZKIND = 'cycle' AND t0.ZOBSERVEDAT < \(time)) ORDER BY t0.ZOBSERVEDAT DESC LIMIT 1", false),
            ("recoveries(forCycles:)", "\(observation) WHERE ( t0.ZKIND = 'recovery' AND t0.ZEXTERNALID IN (\(list)))", false),
        ]
    }

    @Test("SQLite's planner uses the indexes for the reads by kind and time, by kind and cycles, and by kind and identifier")
    func readsUseThem() throws {
        let scratch = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 200)
        defer { scratch.remove() }
        VitalsStoreIndexes.ensure(storeURL: scratch.storeURL)
        let file = try SQLiteStoreFile(scratch.storeURL)
        let expected: [String: String] = [
            "events(kind:)": "LR_EVENT_KIND_RECORDEDAT",
            "events(kind:from:to:)": "LR_EVENT_KIND_RECORDEDAT",
            "events(kind:cycleIDs:)": "LR_EVENT_",
            "events(kind:cycleIDs:recordedSince:)": "LR_EVENT_",
            "appendEvent(sameCycleOnly:)": "LR_EVENT_",
            "observations(kind:from:to:)": "LR_OBSERVATION_KIND_OBSERVEDAT",
            "findObservation": "LR_OBSERVATION_KIND_EXTERNALID",
            "latestCycle(before:)": "LR_OBSERVATION_KIND_OBSERVEDAT",
            "recoveries(forCycles:)": "LR_OBSERVATION_KIND_EXTERNALID",
        ]
        for query in Self.readQueries(kind: "engineRun", time: 12, cycles: ["c01", "c02", "c03"]) {
            let plan = try file.rows("EXPLAIN QUERY PLAN " + query.sql).compactMap { $0.last ?? nil }.joined(separator: " | ")
            print("store-indexes: \(query.name): \(plan)")
            guard let index = expected[query.name] else { continue }
            #expect(plan.contains("INDEX \(index)"), "\(query.name): \(plan)")
        }
    }

    @Test("Ties: the ascending reads return their rows in the same order with and without the indexes (equal times in row id order either way), and every read returns the same rows (40 seeded stores with many equal times)")
    func ascendingReadsKeepTheirOrder() throws {
        var orderChanged: [String: Int] = [:]
        for seed in UInt64(1)...40 {
            let plain = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 240, seed: seed)
            let indexed = try Scratch(tables: [Self.eventTable, Self.observationTable], rows: 240, seed: seed)
            defer {
                plain.remove()
                indexed.remove()
            }
            #expect(VitalsStoreIndexes.ensure(storeURL: indexed.storeURL).created == Self.names)
            let plainFile = try SQLiteStoreFile(plain.storeURL)
            let indexedFile = try SQLiteStoreFile(indexed.storeURL)
            var random = SplitMix64(seed: seed &* 31)
            let cycles = (0..<5).map { _ in Scratch.cycle(Int(random.next() % 30)) }
            let kind = Self.kinds[Int(random.next() % 4)]
            for query in Self.readQueries(kind: kind, time: Double(random.next() % 40), cycles: cycles) {
                let before = try plainFile.rows(query.sql).map { $0.first ?? nil }
                let after = try indexedFile.rows(query.sql).map { $0.first ?? nil }
                if query.sql.contains("LIMIT") {
                    #expect(before.count == after.count, "seed \(seed), \(query.name)")
                } else {
                    #expect(before.compactMap { $0 }.sorted() == after.compactMap { $0 }.sorted(), "seed \(seed), \(query.name): the same rows")
                }
                if query.ascending {
                    #expect(before == after, "seed \(seed), \(query.name): the same order")
                } else if before != after {
                    orderChanged[query.name, default: 0] += 1
                }
            }
            // cycleEvents(cycleID:kinds:): its kinds may interleave differently on ties, and it splits them by kind.
            let byCycle = "SELECT t0.Z_PK, t0.ZKIND FROM ZEVENTLOGENTRY t0 WHERE ( t0.ZCYCLEID = '\(cycles[0])' AND t0.ZKIND IN ('engineRun','dailyReport')) ORDER BY t0.ZRECORDEDAT"
            let before = try plainFile.rows(byCycle)
            let after = try indexedFile.rows(byCycle)
            for kind in ["engineRun", "dailyReport"] {
                #expect(before.filter { $0[1] == kind }.map { $0[0] } == after.filter { $0[1] == kind }.map { $0[0] }, "seed \(seed), cycleEvents \(kind)")
            }
        }
        print("store-indexes: reads whose order of equal keys changed (descending or unsorted; no reader depends on it): \(orderChanged.sorted { $0.key < $1.key })")
    }
}
