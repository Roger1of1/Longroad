import Foundation
import os
import SQLite3

/// Compacts the store file after a deletion, so that deleted rows do not linger on disk.
///
/// Deleting rows (`VitalsStore.deleteAllRows()`) only marks their pages free: the bytes stay in `default.store` (free
/// pages, unused space inside pages) and in `default.store-wal` (older copies of the pages) until SQLite happens to
/// overwrite them. Compaction removes them, in three steps on a plain SQLite connection to the store file:
/// 1. `PRAGMA wal_checkpoint(TRUNCATE)` copies the log into the file and empties the log;
/// 2. `VACUUM` rebuilds the file from the live rows only, dropping the free pages (its scratch copy is kept in memory,
///    `PRAGMA temp_store = MEMORY`, so no temporary file outside the store directory ever holds the rows);
/// 3. `PRAGMA wal_checkpoint(TRUNCATE)` again: writes the rebuilt pages into the file, truncates the file to its new
///    size and empties the log.
///
/// **When.** Only while no SwiftData container in this process has the store open: the deletion leaves a marker file
/// beside the store (`markPending(inStoreDirectory:)`, from `VitalsStore.scheduleCompaction()`), and the app's next launch
/// compacts before it opens its container (`VitalsSchema.container(at:)`). The widget's read-only path never compacts.
/// The widget may have the file open in its own process: SQLite's locks keep that safe, and a read the widget is in the
/// middle of makes a checkpoint report busy, which leaves the marker for the next launch.
///
/// **Bounded in time.** Lock waits use a busy timeout of whatever is left of the budget, and a progress handler interrupts
/// the VACUUM once the budget is spent (SQLite rolls it back; the file keeps its rows). A VACUUM that runs out of time on
/// `maxTimedOutAttempts` launches is given up (the marker is removed), so a store that has grown large again cannot cost
/// every launch its budget. Nothing here throws: every failure is an `Outcome`, and the caller opens the container as usual.
public enum VitalsStoreCompaction {

    /// Name of the marker file, beside `default.store` in the store directory. Its content is the number of launches whose
    /// VACUUM ran out of time (empty = none). The App Group defaults are not used: "Delete All Data" clears that domain
    /// after it deletes the rows.
    public static let markerFileName = "compact-pending"

    /// Time budget of one compaction at launch, in seconds. After "Delete All Data" the store holds almost nothing and the
    /// three steps take milliseconds; the budget is for a busy widget and for a store that has filled up again.
    public static let launchBudget: TimeInterval = 0.5

    /// Launches whose VACUUM may run out of time before the marker is given up.
    public static let maxTimedOutAttempts = 3

    /// VM instructions between two checks of the deadline during the VACUUM (tests pass 1).
    static let defaultProgressInterval: Int32 = 1_000

    /// The step an outcome refers to.
    public enum Step: String, Sendable, Equatable {
        case open
        case checkpointBefore
        case vacuum
        case checkpointAfter
    }

    /// The result of one compaction.
    public enum Outcome: Sendable, Equatable {
        /// Both checkpoints and the VACUUM succeeded. Sizes are the store file plus its log, before and after.
        case compacted(bytesBefore: Int64, bytesAfter: Int64)
        /// There is no store file: nothing to compact.
        case noStore
        /// Another connection held a lock past the budget (the widget in the middle of a read).
        case busy(Step)
        /// The budget ran out during the VACUUM, which SQLite rolled back.
        case timedOut(Step)
        /// Any other SQLite error: the primary or extended result code and SQLite's message (no row content).
        case failed(Step, code: Int32, message: String)

        /// The store holds no deleted rows any more (or has no file): the marker can go.
        public var isDone: Bool {
            switch self {
            case .compacted, .noStore: true
            case .busy, .timedOut, .failed: false
            }
        }
    }

    /// What `compactIfPending` did: the attempt's outcome, and whether the marker is still there for the next launch.
    public struct Attempt: Sendable, Equatable {
        public let outcome: Outcome
        public let stillPending: Bool
    }

    // MARK: - Marker

    /// Asks the next launch to compact (idempotent; resets the count of timed-out attempts).
    public static func markPending(inStoreDirectory directory: URL) throws {
        try Data().write(to: markerURL(inStoreDirectory: directory), options: .atomic)
    }

    /// A compaction is pending.
    public static func isPending(inStoreDirectory directory: URL) -> Bool {
        FileManager.default.fileExists(atPath: markerURL(inStoreDirectory: directory).path)
    }

    /// Removes the marker (no-op when there is none).
    public static func clearPending(inStoreDirectory directory: URL) throws {
        let url = markerURL(inStoreDirectory: directory)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// Launches whose VACUUM ran out of time so far; nil = no marker. Unreadable content counts as none.
    static func timedOutAttempts(inStoreDirectory directory: URL) -> Int? {
        let url = markerURL(inStoreDirectory: directory)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    private static func markerURL(inStoreDirectory directory: URL) -> URL {
        directory.appendingPathComponent(markerFileName)
    }

    // MARK: - Compaction

    /// Compacts `storeURL` when its directory holds the marker, and updates the marker: removed when the compaction is
    /// done (or there is no store file) or after the `maxTimedOutAttempts`-th timed-out VACUUM, kept otherwise. nil = no
    /// marker, nothing done. Call it only while no container in this process has the store open.
    @discardableResult
    public static func compactIfPending(storeURL: URL, budget: TimeInterval = launchBudget) -> Attempt? {
        compactIfPending(storeURL: storeURL, budget: budget, progressInterval: defaultProgressInterval)
    }

    static func compactIfPending(storeURL: URL, budget: TimeInterval, progressInterval: Int32) -> Attempt? {
        let directory = storeURL.deletingLastPathComponent()
        guard let timedOutSoFar = timedOutAttempts(inStoreDirectory: directory) else { return nil }
        let signposter = StorageSignposts.store
        let interval = signposter.beginInterval("compaction", id: signposter.makeSignpostID())
        let outcome = compact(storeURL: storeURL, budget: budget, progressInterval: progressInterval)
        signposter.endInterval("compaction", interval, "\(signpostLabel(outcome), privacy: .public)")
        var clear = outcome.isDone
        if case .timedOut = outcome {
            let attempts = timedOutSoFar + 1
            if attempts >= maxTimedOutAttempts {
                clear = true
            } else {
                // A failed write keeps the old count: at worst one more attempt.
                try? Data(String(attempts).utf8).write(to: markerURL(inStoreDirectory: directory), options: .atomic)
            }
        }
        // A failed removal leaves the marker: the next launch compacts an already compact file, which takes milliseconds.
        if clear {
            try? clearPending(inStoreDirectory: directory)
        }
        return Attempt(outcome: outcome, stillPending: isPending(inStoreDirectory: directory))
    }

    /// Compacts the store file at `storeURL` (checkpoint, VACUUM, checkpoint) within `budget` seconds. The file must
    /// exist; it is never created. Call it only while no container in this process has the store open.
    static func compact(
        storeURL: URL, budget: TimeInterval = launchBudget, progressInterval: Int32 = defaultProgressInterval
    ) -> Outcome {
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return .noStore }
        let deadline = ProcessInfo.processInfo.systemUptime + max(0, budget)
        let bytesBefore = footprint(of: storeURL)

        var handle: OpaquePointer?
        let openCode = storeURL.withUnsafeFileSystemRepresentation { path in
            sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE, nil)
        }
        defer { sqlite3_close_v2(handle) }
        guard openCode == SQLITE_OK, let db = handle else {
            return .failed(.open, code: openCode, message: message(handle))
        }
        sqlite3_extended_result_codes(db, 1)

        // VACUUM's scratch copy in memory, not in a temporary file (see the type's documentation).
        let pragma = sqlite3_exec(db, "PRAGMA temp_store = MEMORY", nil, nil, nil)
        if pragma != SQLITE_OK {
            return failure(.open, code: pragma, db: db)
        }
        if let failed = checkpoint(db, step: .checkpointBefore, deadline: deadline) {
            return failed
        }
        if let failed = vacuum(db, deadline: deadline, progressInterval: progressInterval) {
            return failed
        }
        if let failed = checkpoint(db, step: .checkpointAfter, deadline: deadline) {
            return failed
        }
        return .compacted(bytesBefore: bytesBefore, bytesAfter: footprint(of: storeURL))
    }

    /// `PRAGMA main.wal_checkpoint(TRUNCATE)`. nil = done. A store not in WAL mode has no log: SQLite reports success and
    /// there is nothing to do.
    ///
    /// The pragma, not `sqlite3_wal_checkpoint_v2`: on a connection that has not read the file yet (this one, at the first
    /// step) the C function finds no log open and returns `SQLITE_OK` without checkpointing anything (measured with
    /// SQLite 3.45); the pragma reads the schema first, which opens the log.
    private static func checkpoint(_ db: OpaquePointer, step: Step, deadline: TimeInterval) -> Outcome? {
        setBusyTimeout(db, deadline: deadline)
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, "PRAGMA main.wal_checkpoint(TRUNCATE)", -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else {
            return failure(step, code: prepared, db: db)
        }
        let stepped = sqlite3_step(statement)
        guard stepped == SQLITE_ROW else {
            return failure(step, code: stepped, db: db)
        }
        // One row: busy (1 = another connection's read kept the log from being emptied), log frames, checkpointed frames.
        return sqlite3_column_int(statement, 0) == 0 ? nil : .busy(step)
    }

    /// `VACUUM`, interrupted by the progress handler once `deadline` has passed. nil = done.
    private static func vacuum(_ db: OpaquePointer, deadline: TimeInterval, progressInterval: Int32) -> Outcome? {
        setBusyTimeout(db, deadline: deadline)
        let context = UnsafeMutablePointer<TimeInterval>.allocate(capacity: 1)
        context.initialize(to: deadline)
        defer { context.deallocate() }
        sqlite3_progress_handler(db, max(1, progressInterval), { raw in
            guard let raw else { return 0 }
            // Non-zero interrupts the statement (SQLITE_INTERRUPT); SQLite rolls the VACUUM back.
            return ProcessInfo.processInfo.systemUptime >= raw.load(as: TimeInterval.self) ? 1 : 0
        }, UnsafeMutableRawPointer(context))
        let code = sqlite3_exec(db, "VACUUM", nil, nil, nil)
        sqlite3_progress_handler(db, 0, nil, nil)
        return code == SQLITE_OK ? nil : failure(.vacuum, code: code, db: db)
    }

    /// Lock waits get what is left of the budget (0 = do not wait).
    private static func setBusyTimeout(_ db: OpaquePointer, deadline: TimeInterval) {
        let remaining = max(0, deadline - ProcessInfo.processInfo.systemUptime)
        sqlite3_busy_timeout(db, Int32(min(remaining * 1_000, Double(Int32.max)).rounded(.up)))
    }

    private static func failure(_ step: Step, code: Int32, db: OpaquePointer) -> Outcome {
        switch code & 0xFF {
        case SQLITE_BUSY, SQLITE_LOCKED: .busy(step)
        case SQLITE_INTERRUPT: .timedOut(step)
        default: .failed(step, code: code, message: message(db))
        }
    }

    private static func message(_ db: OpaquePointer?) -> String {
        sqlite3_errmsg(db).map { String(cString: $0) } ?? ""
    }

    /// The outcome's case and step for the compaction's signpost (research BG-1); SQLite's message stays out.
    static func signpostLabel(_ outcome: Outcome) -> String {
        switch outcome {
        case .compacted: "compacted"
        case .noStore: "noStore"
        case .busy(let step): "busy." + step.rawValue
        case .timedOut(let step): "timedOut." + step.rawValue
        case .failed(let step, _, _): "failed." + step.rawValue
        }
    }

    /// Bytes of the store file plus its log (a missing file counts 0).
    static func footprint(of storeURL: URL) -> Int64 {
        let files = [storeURL, storeURL.deletingLastPathComponent().appendingPathComponent(storeURL.lastPathComponent + "-wal")]
        return files.reduce(0) { total, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            return total + Int64(size)
        }
    }
}
