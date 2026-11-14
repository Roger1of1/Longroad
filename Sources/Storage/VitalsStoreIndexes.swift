import Foundation
import SQLite3

/// Four indexes on the event log and the raw observations, created on the store's SQLite file (the data review's D5; Roger,
/// 9 November 2026: "清理旧记录加索引").
///
/// **What they serve.** Every read of the event log names one `kind`, then a recording time (`events(kind:from:to:)`, the
/// `recordedSince` reads, the order by `recordedAt` every read asks for) or some cycles (`events(kind:cycleIDs:)`, the guarded
/// appends, `latestEventPerCycle`, the prune); every read of the raw observations names one `kind`, then the source's identifier
/// (`upsertObservation`'s lookup on every ingest, `recoveries(forCycles:)`) or a time range (`observations(kind:from:to:)`).
/// Without an index each of them scanned the whole table, details and payloads included.
///
/// **Why on the file and not in the model.** Schema 6.0.0 (`#Index` on new classes nested in a `V6`, with a hash modifier on
/// `kind`) did not work as built: on Roger's Mac (Xcode 26.3, 9 November 2026) the two entities hashed exactly as in 5.0.0, so
/// a 5.0.0 store would never have migrated and the plan held two versions with one checksum. These indexes are SQLite objects of
/// Longroad's own beside the tables Core Data made, so the model, the schema version (5.0.0), the version hashes and the store's
/// metadata stay exactly as they were: Core Data neither records nor checks them, every build (older ones too) opens the file as
/// before, and SQLite's planner uses them for Core Data's queries. The names start with `LR_`, which no Core Data object uses.
///
/// **When.** At launch, in `VitalsSchema.container(at:)`, after the compaction and before the container opens: on a plain SQLite
/// connection while no Core Data connection of this process has the file open, as the compaction does. The connection opens the
/// file read-write without ever creating it, so it uses the store's own WAL mode and sees the log; it never removes the log
/// files; after creating an index it checkpoints with `PRAGMA wal_checkpoint(TRUNCATE)` (the pragma, as the compaction explains
/// at `checkpoint`), and a reader in the widget that keeps the log from emptying is no failure: the index is committed in the log,
/// and Core Data's own checkpoints copy it. A store that has no file yet, or no tables (the first launch), is left alone:
/// SwiftData creates the tables when the container opens, and the next launch indexes them while they hold a day's rows at most.
/// Creating them right after that first open would mean a second connection beside Core Data's, which this type never opens.
/// The widget's read-only path never writes. Once the four exist, a launch costs one read of `sqlite_master` and nothing is
/// written. A 4.0.0 store is indexed before SwiftData migrates it; the two tables are the same in 4.0.0, and the migration
/// changes other entities only.
///
/// **Bounded in time; never fails the launch.** Lock waits use a busy timeout of what is left of `launchBudget`, and a progress
/// handler interrupts a `CREATE INDEX` once the budget is spent (SQLite rolls that statement back; the indexes made before it
/// stay, each in its own transaction, so a large store finishes over several launches). Nothing here throws: every failure is
/// part of the `Outcome`, the caller logs it and opens the container as usual, and the next launch tries again.
///
/// **Rebuilt tables.** A later Core Data migration that rebuilds one of the two tables (a changed entity is copied into a new
/// table) drops its indexes with it; the next launch creates them again. A schema that renames one of the indexed columns must
/// update `all` in the same commit (`StoreIndexesTests` reads the columns from a store SwiftData writes).
///
/// **Rows and their order.** An index changes no row: every read returns the same rows. The order of rows whose sort keys are
/// equal is SQLite's choice. Measured with SQLite 3.45 on Core Data's tables and query shapes, on random stores with many ties
/// (`StoreIndexesSQLiteTests.ascendingReadsKeepTheirOrder`): every ascending read by kind and time, by kind and cycles, or by one cycle and kinds (per kind) returns its rows in the same
/// order with and without the indexes (SQLite's sorter keeps the scan's order on ties, and an index orders ties by row id, which
/// is insertion order). Three kinds of read can now order equal keys differently, and none of their readers depends on it: an
/// unsorted fetch follows an index (its readers build sets, counts, a multiset, or a dictionary keyed by a unique key: the import,
/// `cycleIDs(withEventKind:)`, `eventCountsByKind`, `recoveries(forCycles:)`, the Apple night removal); a descending read takes
/// the newest of exactly equal times last-inserted first (`latestDegradationReason`, whose holiday caller then checks every
/// recorded reason because entries of one run share a time; `latestCycle(before:)` and the Apple night restamp, where two cycles
/// or nights never share a start); and `cycleEvents` interleaves its kinds differently, then splits them by kind. The export
/// sorts the whole table, which no index orders, so backups are byte for byte as before. `StoreIndexesTests.readersAgree` checks
/// the store's readers on a Mac with and without the indexes.
public enum VitalsStoreIndexes {

    /// One index: its name in `sqlite_master`, its table and its columns as Core Data names them.
    public struct Index: Sendable, Equatable {
        public let name: String
        public let table: String
        public let columns: [String]

        /// The statement that creates it (`IF NOT EXISTS`: a second run, or another process that made it first, changes nothing).
        ///
        /// The names are bare identifiers, never in double quotes: SQLite takes a double-quoted name that matches no column for
        /// a string literal, so `"ZCYCLEID"` on a table without that column would index a constant instead of failing
        /// (`StoreIndexesSQLiteTests.renamedColumnFailsItsIndexOnly`). Every name here is capitals and underscores.
        var createStatement: String {
            "CREATE INDEX IF NOT EXISTS \(name) ON \(table) (\(columns.joined(separator: ", ")))"
        }
    }

    /// Core Data's tables for the two entities (`Z` and the entity's name in capitals; columns `Z` and the attribute's), as in
    /// every store it has written, the committed 4.0.0 and 5.0.0 fixtures included (`Tests/StorageTests/Fixtures`).
    static let eventLogTable = "ZEVENTLOGENTRY"
    static let observationTable = "ZRAWOBSERVATION"

    /// The four indexes, in the order they are created.
    public static let all: [Index] = [
        Index(name: "LR_EVENT_KIND_RECORDEDAT", table: eventLogTable, columns: ["ZKIND", "ZRECORDEDAT"]),
        Index(name: "LR_EVENT_KIND_CYCLEID", table: eventLogTable, columns: ["ZKIND", "ZCYCLEID"]),
        Index(name: "LR_OBSERVATION_KIND_EXTERNALID", table: observationTable, columns: ["ZKIND", "ZEXTERNALID"]),
        Index(name: "LR_OBSERVATION_KIND_OBSERVEDAT", table: observationTable, columns: ["ZKIND", "ZOBSERVEDAT"]),
    ]

    /// Time budget of one launch's index step, in seconds. Once the indexes exist it takes about a millisecond; the first time
    /// it reads the two tables once per index (not the details and payloads past each row's first page: the indexed columns come
    /// before them). Measured on Linux with a warm cache: 60,000 events of 3 KB (250 MB) in 0.08 s per index.
    public static let launchBudget: TimeInterval = 1

    /// VM instructions between two checks of the deadline while an index is built (tests pass 1).
    static let defaultProgressInterval: Int32 = 1_000

    /// The step a problem refers to.
    public enum Step: Sendable, Equatable {
        case open
        case readSchema
        case create(String)
        case checkpoint
    }

    /// What went wrong at a step.
    public enum Problem: Error, Sendable, Equatable {
        /// Another connection held a lock past the budget.
        case busy(Step)
        /// The budget ran out while an index was built; SQLite rolled that statement back.
        case timedOut(Step)
        /// Any other SQLite error: the primary or extended result code and SQLite's message (no row content).
        case failed(Step, code: Int32, message: String)
    }

    /// What one call did.
    public struct Outcome: Sendable, Equatable {
        /// The indexes this call created, in `all`'s order. Empty when the file was only read.
        public var created: [String] = []
        /// The indexes whose table the file does not have yet (no file at all, or one SwiftData has not filled): a later launch.
        public var waiting: [String] = []
        /// The indexes whose table exists but which are still not in the file: one that failed, or the rest once a lock held
        /// past the budget or the spent budget stopped the call. The next launch tries them again.
        public var missing: [String] = []
        /// The first problem: what stopped the call, an index that failed on its own (the others were still made), or a
        /// checkpoint that failed after the indexes were made; nil when there was none.
        public var problem: Problem?

        /// Every index whose table exists is in the file.
        public var isComplete: Bool { missing.isEmpty }

        public init(created: [String] = [], waiting: [String] = [], missing: [String] = [], problem: Problem? = nil) {
            self.created = created
            self.waiting = waiting
            self.missing = missing
            self.problem = problem
        }
    }

    /// Creates whichever of the four indexes the store at `storeURL` lacks and can take, within `budget` seconds. Never creates
    /// the file; never throws. Call it only while no container in this process has the store open.
    @discardableResult
    public static func ensure(storeURL: URL, budget: TimeInterval = launchBudget) -> Outcome {
        ensure(storeURL: storeURL, budget: budget, progressInterval: defaultProgressInterval)
    }

    static func ensure(storeURL: URL, budget: TimeInterval, progressInterval: Int32) -> Outcome {
        guard FileManager.default.fileExists(atPath: storeURL.path) else {
            return Outcome(waiting: all.map(\.name))
        }
        let deadline = ProcessInfo.processInfo.systemUptime + max(0, budget)
        var handle: OpaquePointer?
        let openCode = storeURL.withUnsafeFileSystemRepresentation { path in
            sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE, nil)
        }
        defer { sqlite3_close_v2(handle) }
        guard openCode == SQLITE_OK, let db = handle else {
            return Outcome(missing: all.map(\.name), problem: .failed(.open, code: openCode, message: message(handle)))
        }
        sqlite3_extended_result_codes(db, 1)

        setBusyTimeout(db, deadline: deadline)
        let present: SchemaObjects
        switch schemaObjects(db) {
        case .success(let found):
            present = found
        case .failure(let problem):
            return Outcome(missing: all.map(\.name), problem: problem)
        }

        // A lock held past the budget, or the budget spent, ends the step: the rest wait for the next launch. Any other error
        // belongs to its statement (a column a later schema renamed), so the other indexes are still made.
        var outcome = Outcome()
        var stopped = false
        for index in all where !present.indexes.contains(index.name) {
            guard present.tables.contains(index.table) else {
                outcome.waiting.append(index.name)
                continue
            }
            guard !stopped else {
                outcome.missing.append(index.name)
                continue
            }
            guard let problem = create(index, in: db, deadline: deadline, progressInterval: progressInterval) else {
                outcome.created.append(index.name)
                continue
            }
            outcome.missing.append(index.name)
            outcome.problem = outcome.problem ?? problem
            if case .failed = problem { continue }
            stopped = true
        }
        if !outcome.created.isEmpty, let problem = checkpoint(db, deadline: deadline), outcome.problem == nil {
            outcome.problem = problem
        }
        return outcome
    }

    // MARK: - Steps

    /// The two tables and the indexes of `all` that the file has, by name.
    struct SchemaObjects: Sendable, Equatable {
        var tables: Set<String> = []
        var indexes: Set<String> = []
    }

    /// One read of `sqlite_master` (the schema, through the log: the statement opens it).
    private static func schemaObjects(_ db: OpaquePointer) -> Result<SchemaObjects, Problem> {
        let tables = Set(all.map(\.table)).sorted().map(literal).joined(separator: ", ")
        let indexes = all.map(\.name).map(literal).joined(separator: ", ")
        let sql = "SELECT type, name FROM sqlite_master WHERE (type = 'table' AND name IN (\(tables)))"
            + " OR (type = 'index' AND name IN (\(indexes)))"
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else {
            return .failure(failure(.readSchema, code: prepared, db: db))
        }
        var found = SchemaObjects()
        while true {
            let stepped = sqlite3_step(statement)
            if stepped == SQLITE_DONE { break }
            guard stepped == SQLITE_ROW else {
                return .failure(failure(.readSchema, code: stepped, db: db))
            }
            guard let type = sqlite3_column_text(statement, 0), let name = sqlite3_column_text(statement, 1) else { continue }
            switch String(cString: type) {
            case "table": found.tables.insert(String(cString: name))
            case "index": found.indexes.insert(String(cString: name))
            default: break
            }
        }
        return .success(found)
    }

    /// `CREATE INDEX IF NOT EXISTS`, interrupted by the progress handler once `deadline` has passed. nil = done.
    private static func create(_ index: Index, in db: OpaquePointer, deadline: TimeInterval, progressInterval: Int32) -> Problem? {
        setBusyTimeout(db, deadline: deadline)
        let context = UnsafeMutablePointer<TimeInterval>.allocate(capacity: 1)
        context.initialize(to: deadline)
        defer { context.deallocate() }
        sqlite3_progress_handler(db, max(1, progressInterval), { raw in
            guard let raw else { return 0 }
            // Non-zero interrupts the statement (SQLITE_INTERRUPT); SQLite rolls it back.
            return ProcessInfo.processInfo.systemUptime >= raw.load(as: TimeInterval.self) ? 1 : 0
        }, UnsafeMutableRawPointer(context))
        let code = sqlite3_exec(db, index.createStatement, nil, nil, nil)
        sqlite3_progress_handler(db, 0, nil, nil)
        return code == SQLITE_OK ? nil : failure(.create(index.name), code: code, db: db)
    }

    /// `PRAGMA main.wal_checkpoint(TRUNCATE)` after an index was made. nil = done, or kept from emptying the log by another
    /// connection's read (the index is committed in the log; see the type's documentation). A store not in WAL mode has no log:
    /// SQLite reports success.
    private static func checkpoint(_ db: OpaquePointer, deadline: TimeInterval) -> Problem? {
        setBusyTimeout(db, deadline: deadline)
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, "PRAGMA main.wal_checkpoint(TRUNCATE)", -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else {
            return checkpointProblem(failure(.checkpoint, code: prepared, db: db))
        }
        let stepped = sqlite3_step(statement)
        guard stepped == SQLITE_ROW else {
            return checkpointProblem(failure(.checkpoint, code: stepped, db: db))
        }
        return nil
    }

    private static func checkpointProblem(_ problem: Problem) -> Problem? {
        if case .busy = problem { return nil }
        return problem
    }

    /// Lock waits get what is left of the budget (0 = do not wait).
    private static func setBusyTimeout(_ db: OpaquePointer, deadline: TimeInterval) {
        let remaining = max(0, deadline - ProcessInfo.processInfo.systemUptime)
        sqlite3_busy_timeout(db, Int32(min(remaining * 1_000, Double(Int32.max)).rounded(.up)))
    }

    private static func failure(_ step: Step, code: Int32, db: OpaquePointer) -> Problem {
        switch code & 0xFF {
        case SQLITE_BUSY, SQLITE_LOCKED: .busy(step)
        case SQLITE_INTERRUPT: .timedOut(step)
        default: .failed(step, code: code, message: message(db))
        }
    }

    private static func message(_ db: OpaquePointer?) -> String {
        sqlite3_errmsg(db).map { String(cString: $0) } ?? ""
    }

    /// An SQL string literal.
    private static func literal(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "''") + "'"
    }

    /// The outcome for the step's signpost (research BG-1): how many were created, and the problem's case; SQLite's message
    /// stays out.
    static func signpostLabel(_ outcome: Outcome) -> String {
        let problem: String
        switch outcome.problem {
        case nil: problem = "ok"
        case .busy?: problem = "busy"
        case .timedOut?: problem = "timedOut"
        case .failed?: problem = "failed"
        }
        return "created \(outcome.created.count), waiting \(outcome.waiting.count), missing \(outcome.missing.count), \(problem)"
    }
}
