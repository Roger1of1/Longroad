// Stub of the SDK's `SQLite3` module (the C API as Swift imports `sqlite3.h`; the subset this repository names) for Linux
// type-checking. Signatures copied from `swift-synthesize-interface` on the system sqlite3.h (3.45). Imported C functions
// are implicitly discardable, hence `@discardableResult`.

public typealias sqlite_int64 = Int64
public typealias sqlite3_int64 = sqlite_int64

public var SQLITE_OK: Int32 { 0 }
public var SQLITE_BUSY: Int32 { 5 }
public var SQLITE_LOCKED: Int32 { 6 }
public var SQLITE_INTERRUPT: Int32 { 9 }
public var SQLITE_CANTOPEN: Int32 { 14 }
public var SQLITE_NOTADB: Int32 { 26 }
public var SQLITE_NULL: Int32 { 5 }
public var SQLITE_ROW: Int32 { 100 }
public var SQLITE_DONE: Int32 { 101 }
public var SQLITE_OPEN_READONLY: Int32 { 0x0000_0001 }
public var SQLITE_OPEN_READWRITE: Int32 { 0x0000_0002 }
public var SQLITE_OPEN_CREATE: Int32 { 0x0000_0004 }

@discardableResult
public func sqlite3_open_v2(_ filename: UnsafePointer<CChar>!, _ ppDb: UnsafeMutablePointer<OpaquePointer?>!, _ flags: Int32, _ zVfs: UnsafePointer<CChar>!) -> Int32 { 0 }
@discardableResult
public func sqlite3_close(_: OpaquePointer!) -> Int32 { 0 }
@discardableResult
public func sqlite3_close_v2(_: OpaquePointer!) -> Int32 { 0 }
@discardableResult
public func sqlite3_exec(_: OpaquePointer!, _ sql: UnsafePointer<CChar>!, _ callback: (@convention(c) (UnsafeMutableRawPointer?, Int32, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> Int32)!, _: UnsafeMutableRawPointer!, _ errmsg: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>!) -> Int32 { 0 }
@discardableResult
public func sqlite3_extended_result_codes(_: OpaquePointer!, _ onoff: Int32) -> Int32 { 0 }
@discardableResult
public func sqlite3_busy_timeout(_: OpaquePointer!, _ ms: Int32) -> Int32 { 0 }
public func sqlite3_progress_handler(_: OpaquePointer!, _: Int32, _: (@convention(c) (UnsafeMutableRawPointer?) -> Int32)!, _: UnsafeMutableRawPointer!) {}
public func sqlite3_errmsg(_: OpaquePointer!) -> UnsafePointer<CChar>! { nil }
@discardableResult
public func sqlite3_prepare_v2(_ db: OpaquePointer!, _ zSql: UnsafePointer<CChar>!, _ nByte: Int32, _ ppStmt: UnsafeMutablePointer<OpaquePointer?>!, _ pzTail: UnsafeMutablePointer<UnsafePointer<CChar>?>!) -> Int32 { 0 }
@discardableResult
public func sqlite3_step(_: OpaquePointer!) -> Int32 { 0 }
@discardableResult
public func sqlite3_finalize(_ pStmt: OpaquePointer!) -> Int32 { 0 }
public func sqlite3_column_int(_: OpaquePointer!, _ iCol: Int32) -> Int32 { 0 }
public func sqlite3_column_int64(_: OpaquePointer!, _ iCol: Int32) -> sqlite3_int64 { 0 }
// The store-fixture tests' reader (StorageTests, build-tests.sh).
public func sqlite3_column_count(_ pStmt: OpaquePointer!) -> Int32 { 0 }
public func sqlite3_column_type(_: OpaquePointer!, _ iCol: Int32) -> Int32 { 0 }
public func sqlite3_column_text(_: OpaquePointer!, _ iCol: Int32) -> UnsafePointer<UInt8>! { nil }
public func sqlite3_column_blob(_: OpaquePointer!, _ iCol: Int32) -> UnsafeRawPointer! { nil }
public func sqlite3_column_bytes(_: OpaquePointer!, _ iCol: Int32) -> Int32 { 0 }
