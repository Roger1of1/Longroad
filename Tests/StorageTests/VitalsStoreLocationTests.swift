import Foundation
import Testing
@testable import Storage

@Suite("存储文件的备份排除")
struct VitalsStoreLocationTests {

    private func makeTempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalsStoreLocationTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func isExcludedFromBackup(_ url: URL) throws -> Bool {
        try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup ?? false
    }

    @Test("主文件与两个伴生文件都存在时，三个都被打上排除备份标志")
    func excludesMainAndSidecarFiles() throws {
        let directory = try makeTempDirectory()
        let mainURL = directory.appendingPathComponent("default.store")
        let walURL = directory.appendingPathComponent("default.store-wal")
        let shmURL = directory.appendingPathComponent("default.store-shm")
        for url in [mainURL, walURL, shmURL] {
            #expect(FileManager.default.createFile(atPath: url.path, contents: Data()))
        }

        try VitalsStoreLocation.excludeFromBackup(at: mainURL)

        #expect(try isExcludedFromBackup(mainURL))
        #expect(try isExcludedFromBackup(walURL))
        #expect(try isExcludedFromBackup(shmURL))
    }

    @Test("只有主文件存在（WAL/SHM 还没生成）时不抛错")
    func onlyMainFileExistsDoesNotThrow() throws {
        let directory = try makeTempDirectory()
        let mainURL = directory.appendingPathComponent("default.store")
        #expect(FileManager.default.createFile(atPath: mainURL.path, contents: Data()))

        try VitalsStoreLocation.excludeFromBackup(at: mainURL)

        #expect(try isExcludedFromBackup(mainURL))
    }

    @Test("重复调用同样成功")
    func repeatedCallSucceeds() throws {
        let directory = try makeTempDirectory()
        let mainURL = directory.appendingPathComponent("default.store")
        #expect(FileManager.default.createFile(atPath: mainURL.path, contents: Data()))

        try VitalsStoreLocation.excludeFromBackup(at: mainURL)
        try VitalsStoreLocation.excludeFromBackup(at: mainURL)

        #expect(try isExcludedFromBackup(mainURL))
    }
}
