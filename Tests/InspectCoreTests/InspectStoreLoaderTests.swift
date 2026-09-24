import Foundation
import SQLite3
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// 读落盘库：与 `tools/pull-device-store.sh` 拷下来的目录同形（`default.store` + `-wal` / `-shm` + `schema-version`）。
/// 串行：建 `ModelContainer` 的 suite 都要 `.serialized`。
@Suite("读库：落盘目录、缺 WAL、原始拷贝不动", .serialized)
struct InspectStoreLoaderTests {

    private static func temporaryDirectory(_ label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("InspectStoreLoaderTests-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// 在 `directory/default.store` 建一个生产 schema 的落盘库（写 schema 标记）并灌入合成历史。返回容器以便调用方控制它的生命周期。
    private static func writeStore(in directory: URL, history: SyntheticWhoop) async throws -> VitalsStore {
        let url = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: url))
        try await history.ingest(into: store)
        return store
    }

    /// 目录下每个文件的 (名字, 大小, 修改时刻)，按名字排序——用来断言「读库不改原始拷贝」。
    private static func fingerprint(_ directory: URL) throws -> [String] {
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
        return try names.map { name in
            let attributes = try FileManager.default.attributesOfItem(atPath: directory.appendingPathComponent(name).path)
            let size = (attributes[.size] as? NSNumber)?.intValue ?? -1
            let modified = (attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? -1
            return "\(name) \(size) \(modified)"
        }
    }

    /// 用 SQLite 自己的连接把 WAL 全部写回主文件（`wal_checkpoint(TRUNCATE)`），返回 busy 标志（0 = 完整 checkpoint）。
    private static func checkpoint(_ storeURL: URL) throws -> Int32 {
        var database: OpaquePointer?
        guard sqlite3_open_v2(storeURL.path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            sqlite3_close(database)
            throw CheckpointError.open
        }
        defer { sqlite3_close(database) }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "PRAGMA wal_checkpoint(TRUNCATE);", -1, &statement, nil) == SQLITE_OK else {
            throw CheckpointError.prepare
        }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw CheckpointError.step }
        return sqlite3_column_int(statement, 0)
    }

    private enum CheckpointError: Error { case open, prepare, step }

    /// 目录下每个文件的全部字节，按名字键控——「一个字节都不动」的直接断言（大小与修改时刻之外）。
    private static func contents(_ directory: URL) throws -> [String: Data] {
        var result: [String: Data] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) {
            result[name] = try Data(contentsOf: directory.appendingPathComponent(name))
        }
        return result
    }

    @Test("完整拷贝（含 -wal / -shm）：只读容器打开临时副本，条数与写入一致，原目录一个字节不动")
    func fullCopyOpensReadOnlyAndLeavesOriginalUntouched() async throws {
        let source = try Self.temporaryDirectory("full-source")
        let directory = try Self.temporaryDirectory("full")
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: directory)
        }
        let history = SyntheticWhoop.documented(days: 12)
        // 与真机拷贝同形：写库的连接还活着时把四个文件原样拷走（-wal 里有未 checkpoint 的帧），
        // 之后这份拷贝**没有任何别的连接**持有——读库是唯一的连接。写库的连接若一直活着，
        // 直接打开原目录也不会动 -shm，这条测试就抓不到「没走临时副本」。
        do {
            let writer = try await Self.writeStore(in: source, history: history)
            for name in try FileManager.default.contentsOfDirectory(atPath: source.path) {
                try FileManager.default.copyItem(at: source.appendingPathComponent(name), to: directory.appendingPathComponent(name))
            }
            _ = writer
        }
        let walSize = try FileManager.default.attributesOfItem(
            atPath: directory.appendingPathComponent(VitalsStoreLocation.storeFileName + "-wal").path
        )[.size] as? NSNumber
        #expect((walSize?.intValue ?? 0) > 0, "拷贝里的 -wal 应带未 checkpoint 的帧")
        let before = try Self.fingerprint(directory)
        let bytesBefore = try Self.contents(directory)

        let dataset = try await InspectStoreLoader.load(storeDirectory: directory)

        #expect(try Self.fingerprint(directory) == before)
        #expect(try Self.contents(directory) == bytesBefore)
        #expect(dataset.source.hasWAL)
        #expect(dataset.source.schemaMarker == "3.0.0")
        #expect(dataset.source.openMode.hasPrefix("只读容器"))
        #expect(dataset.cycles.count == history.cycles.count)
        #expect(dataset.sleeps.count == history.sleeps.count)
        #expect(dataset.recoveries.count == history.recoveries.count)
        #expect(dataset.appleDailies.count == history.appleDailies.count)
        #expect(dataset.rawCounts[ObservationKind.cycle.rawValue] == history.cycles.count)
    }

    @Test("拷不到 -wal：照样打开主文件（只读容器打不开 WAL 库，改用普通容器开副本），报告头与数据覆盖一节都提示缺 WAL")
    func missingWALStillOpensAndWarns() async throws {
        let source = try Self.temporaryDirectory("source")
        let copy = try Self.temporaryDirectory("copy")
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: copy)
        }
        let history = SyntheticWhoop.documented(days: 12)
        let writer = try await Self.writeStore(in: source, history: history)
        let storeURL = source.appendingPathComponent(VitalsStoreLocation.storeFileName)
        #expect(try Self.checkpoint(storeURL) == 0)
        // 只拷主文件与 schema 标记：模拟 devicectl 没拿到 -wal / -shm。
        for name in [VitalsStoreLocation.storeFileName, VitalsStoreLocation.schemaMarkerFileName] {
            try FileManager.default.copyItem(at: source.appendingPathComponent(name), to: copy.appendingPathComponent(name))
        }
        _ = writer
        let bytesBefore = try Self.contents(copy)

        let dataset = try await InspectStoreLoader.load(storeDirectory: copy)

        #expect(try Self.contents(copy) == bytesBefore)
        #expect(!dataset.source.hasWAL)
        // WAL 模式的库没有 -wal 时只读连接打不开（SQLITE_CANTOPEN），只能用普通容器开临时副本。
        #expect(dataset.source.openMode.hasPrefix("普通容器"))
        #expect(!FileManager.default.fileExists(atPath: copy.appendingPathComponent("default.store-wal").path))
        #expect(dataset.cycles.count == history.cycles.count)
        let report = InspectReport.markdown(
            dataset: dataset, options: InspectOptions(sex: .male, ageYears: 35, seed: 1, calibrationSimulations: 100, includesForecastSweep: false)
        )
        #expect(report.contains("- ⚠ WAL：**缺**"))
        #expect(report.contains("> ⚠ 拷下来的目录里没有 `default.store-wal`"))
    }

    @Test("给的是上一级目录（devicectl 把 VitalsStore 整个拷下来）：自动找到 VitalsStore/default.store")
    func acceptsParentDirectory() async throws {
        let parent = try Self.temporaryDirectory("parent")
        defer { try? FileManager.default.removeItem(at: parent) }
        let nested = parent.appendingPathComponent(VitalsStoreLocation.storeDirectoryName, isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        let writer = try await Self.writeStore(in: nested, history: .documented(days: 5))

        let dataset = try await InspectStoreLoader.load(storeDirectory: parent)

        #expect(dataset.cycles.count == 5)
        _ = writer
    }

    @Test("schema 标记缺失：在临时副本上迁移后读，原目录里不会冒出标记文件")
    func missingMarkerMigratesOnCopyOnly() async throws {
        let directory = try Self.temporaryDirectory("nomarker")
        defer { try? FileManager.default.removeItem(at: directory) }
        let writer = try await Self.writeStore(in: directory, history: .documented(days: 5))
        let marker = directory.appendingPathComponent(VitalsStoreLocation.schemaMarkerFileName)
        try FileManager.default.removeItem(at: marker)

        let dataset = try await InspectStoreLoader.load(storeDirectory: directory)

        #expect(dataset.cycles.count == 5)
        #expect(dataset.source.schemaMarker == nil)
        #expect(dataset.source.openMode.contains("在临时副本上迁移"))
        #expect(!FileManager.default.fileExists(atPath: marker.path))
        _ = writer
    }

    @Test("目录不存在或里面没有 default.store：抛可读的错误")
    func missingStoreThrows() async throws {
        let empty = try Self.temporaryDirectory("empty")
        defer { try? FileManager.default.removeItem(at: empty) }
        await #expect(throws: InspectStoreLoader.LoadError.missingStoreFile(empty.path)) {
            try await InspectStoreLoader.load(storeDirectory: empty)
        }
        let absent = empty.appendingPathComponent("absent")
        await #expect(throws: InspectStoreLoader.LoadError.notADirectory(absent.path)) {
            try await InspectStoreLoader.load(storeDirectory: absent)
        }
    }
}
