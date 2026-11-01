import Foundation
import SQLite3

/// A plain SQLite connection to a store file, for the tests that look at what SwiftData wrote (`StoreHistoryTests`,
/// `StoreFixtureTests`, `SchemaMigrationV5Tests`): the tables and their row counts, a table's columns, a column's raw bytes,
/// pragmas, and the log checkpoint. It reads only; the checkpoint copies the log into the file and changes no row. Closed on
/// deinit.
final class SQLiteStoreFile {
    struct Failure: Error, CustomStringConvertible {
        let code: Int32
        let message: String
        var description: String { "SQLite error \(code): \(message)" }
    }

    private let handle: OpaquePointer

    /// Opens the file read-write, never creating it: the store is in WAL mode, and a read-only connection cannot create
    /// `-wal` / `-shm` once the last close removed them (`InspectStoreLoader`). Lock waits up to 5 s, as Core Data's own
    /// connections wait (SwiftData 27 closes a store a little after its container goes, and that close briefly locks the file).
    init(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw Failure(code: SQLITE_CANTOPEN, message: "no file at \(url.path)")
        }
        var opened: OpaquePointer?
        let code: Int32 = url.withUnsafeFileSystemRepresentation { path in
            sqlite3_open_v2(path, &opened, SQLITE_OPEN_READWRITE, nil)
        }
        guard code == SQLITE_OK, let opened else {
            let message: String = opened.flatMap { sqlite3_errmsg($0) }.map { String(cString: $0) } ?? ""
            sqlite3_close(opened)
            throw Failure(code: code, message: message)
        }
        sqlite3_busy_timeout(opened, 5_000)
        handle = opened
    }

    deinit {
        sqlite3_close(handle)
    }

    // MARK: - Queries

    /// Every row of `sql`, each column as text (SQLite's own conversion; NULL as nil).
    func rows(_ sql: String) throws -> [[String?]] {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else { throw failure(prepared) }
        var result: [[String?]] = []
        while true {
            let stepped = sqlite3_step(statement)
            if stepped == SQLITE_DONE { break }
            guard stepped == SQLITE_ROW else { throw failure(stepped) }
            var row: [String?] = []
            for column in 0..<sqlite3_column_count(statement) {
                if let text = sqlite3_column_text(statement, column) {
                    row.append(String(cString: text))
                } else {
                    row.append(nil)
                }
            }
            result.append(row)
        }
        return result
    }

    /// The first column of the first row of `sql` as an integer (0 when there is no row or it is NULL).
    func integer(_ sql: String) throws -> Int {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else { throw failure(prepared) }
        let stepped = sqlite3_step(statement)
        if stepped == SQLITE_DONE { return 0 }
        guard stepped == SQLITE_ROW else { throw failure(stepped) }
        return Int(sqlite3_column_int64(statement, 0))
    }

    /// The bytes of `column` in every row of `table`, in row order (NULL as nil).
    func blobs(table: String, column: String) throws -> [Data?] {
        var statement: OpaquePointer?
        let sql = "SELECT \(Self.quoted(column)) FROM \(Self.quoted(table)) ORDER BY rowid"
        let prepared = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else { throw failure(prepared) }
        var result: [Data?] = []
        while true {
            let stepped = sqlite3_step(statement)
            if stepped == SQLITE_DONE { break }
            guard stepped == SQLITE_ROW else { throw failure(stepped) }
            if sqlite3_column_type(statement, 0) == SQLITE_NULL {
                result.append(nil)
                continue
            }
            // The pointer first, then the length (SQLite's documented order for one conversion).
            let bytes: UnsafeRawPointer? = sqlite3_column_blob(statement, 0)
            let length = Int(sqlite3_column_bytes(statement, 0))
            if let bytes, length > 0 {
                result.append(Data(bytes: bytes, count: length))
            } else {
                result.append(Data())
            }
        }
        return result
    }

    /// `keyColumn` as text and the bytes of `column`, for every row of `table` in row order (NULL as nil).
    func keyedBlobs(table: String, keyColumn: String, column: String) throws -> [(key: String?, bytes: Data?)] {
        var statement: OpaquePointer?
        let sql = "SELECT \(Self.quoted(keyColumn)), \(Self.quoted(column)) FROM \(Self.quoted(table)) ORDER BY rowid"
        let prepared = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else { throw failure(prepared) }
        var result: [(key: String?, bytes: Data?)] = []
        while true {
            let stepped = sqlite3_step(statement)
            if stepped == SQLITE_DONE { break }
            guard stepped == SQLITE_ROW else { throw failure(stepped) }
            let key: String? = sqlite3_column_text(statement, 0).map { String(cString: $0) }
            if sqlite3_column_type(statement, 1) == SQLITE_NULL {
                result.append((key: key, bytes: nil))
                continue
            }
            // The pointer first, then the length (SQLite's documented order for one conversion).
            let bytes: UnsafeRawPointer? = sqlite3_column_blob(statement, 1)
            let length = Int(sqlite3_column_bytes(statement, 1))
            if let bytes, length > 0 {
                result.append((key: key, bytes: Data(bytes: bytes, count: length)))
            } else {
                result.append((key: key, bytes: Data()))
            }
        }
        return result
    }

    /// The file's tables (`sqlite_master`), by name.
    func tableNames() throws -> [String] {
        let found: [[String?]] = try rows("SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name")
        return found.compactMap { row in row.first ?? nil }
    }

    /// Rows in `table`.
    func rowCount(_ table: String) throws -> Int {
        try integer("SELECT count(*) FROM \(Self.quoted(table))")
    }

    /// Row count of every table in the file.
    func rowCounts() throws -> [String: Int] {
        var counts: [String: Int] = [:]
        for table in try tableNames() {
            counts[table] = try rowCount(table)
        }
        return counts
    }

    /// The column names of `table` (`PRAGMA table_info`), in declaration order.
    func columnNames(_ table: String) throws -> [String] {
        let info: [[String?]] = try rows("PRAGMA table_info(\(Self.quoted(table)))")
        return info.compactMap { row in row.count > 1 ? row[1] : nil }
    }

    /// Bytes per table and index (the `dbstat` virtual table), or nil when this SQLite is built without it.
    func bytesByName() -> [String: Int]? {
        guard let found = try? rows("SELECT name, sum(pgsize) FROM dbstat GROUP BY name") else { return nil }
        var bytes: [String: Int] = [:]
        for row in found where row.count == 2 {
            guard let name = row[0], let text = row[1], let size = Int(text) else { continue }
            bytes[name] = size
        }
        return bytes
    }

    /// The file's size in bytes as SQLite counts it (pages × page size; the log not included).
    func fileBytes() throws -> Int {
        try integer("PRAGMA page_count") * integer("PRAGMA page_size")
    }

    /// `PRAGMA integrity_check`: "ok", or SQLite's findings joined by "; ".
    func integrityCheck() throws -> String {
        let found: [[String?]] = try rows("PRAGMA integrity_check")
        return found.compactMap { row in row.first ?? nil }.joined(separator: "; ")
    }

    /// `PRAGMA main.wal_checkpoint(TRUNCATE)`: true when the log was copied into the file and emptied (no other connection's
    /// read in the way). The pragma, not `sqlite3_wal_checkpoint_v2` (see `VitalsStoreCompaction.checkpoint`).
    func checkpoint() throws -> Bool {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(handle, "PRAGMA main.wal_checkpoint(TRUNCATE)", -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else { throw failure(prepared) }
        let stepped = sqlite3_step(statement)
        guard stepped == SQLITE_ROW else { throw failure(stepped) }
        return sqlite3_column_int(statement, 0) == 0
    }

    // MARK: - Helpers

    /// Waits until no other connection keeps the store's log from being emptied, by checkpointing it (at most 5 s). SwiftData
    /// has no explicit close, and SwiftData 27 lets go of the file a little after its container goes (Xcode Cloud build 4,
    /// 1 November 2026), so a test that reads the file after a container waits here first. False when the store stayed busy.
    static func waitUntilQuiet(_ storeURL: URL) async throws -> Bool {
        let connection = try SQLiteStoreFile(storeURL)
        for _ in 0..<100 {
            if try connection.checkpoint() { return true }
            try await Task.sleep(for: .milliseconds(50))
        }
        return false
    }

    /// The store file and its log hold `needle` somewhere (live rows, free pages or old log frames).
    static func filesHold(_ needle: Data, storeURL: URL) -> Bool {
        let log = storeURL.deletingLastPathComponent().appendingPathComponent(storeURL.lastPathComponent + "-wal")
        return [storeURL, log].contains { url in
            let bytes: Data = (try? Data(contentsOf: url)) ?? Data()
            return bytes.range(of: needle) != nil
        }
    }

    /// The first `limit` bytes of `data` as hex and as printable ASCII (`.` for the rest), with its length: enough to tell a
    /// binary property list (`bplist00`), a keyed archive inside one, JSON (`[`) or raw numbers apart.
    static func describeBytes(_ data: Data?, limit: Int = 24) -> String {
        guard let data else { return "NULL" }
        let head = data.prefix(limit)
        let hex: String = head.map { byte in
            let digits = String(byte, radix: 16)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
        let printable = String(head.map { byte in (0x20...0x7E).contains(byte) ? Character(UnicodeScalar(byte)) : "." })
        let more = data.count > limit ? "…" : ""
        return "\(data.count) bytes: \(hex)\(more) \"\(printable)\(more)\""
    }

    static func quoted(_ name: String) -> String {
        "\"" + name.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private func failure(_ code: Int32) -> Failure {
        let message: String = sqlite3_errmsg(handle).map { String(cString: $0) } ?? ""
        return Failure(code: code, message: message)
    }
}
