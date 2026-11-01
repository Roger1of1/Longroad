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

    // 目录级 isExcludedFromBackup 向后建文件传播只在 macOS 成立（阶段 3 Task 1 在 iOS 模拟器实测不传播）。
    // iOS 上的保护靠开库后对主库与 -wal/-shm 逐文件排除；真机行为见 docs/field-validation.md。
    #if os(macOS)
    @Test("目录级排除：设标志之后在目录里新建的文件，也被系统算作排除")
    func directoryLevelExclusionCoversLaterFiles() throws {
        let containerDirectory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: containerDirectory) }

        let storeURL = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerDirectory)

        // 返回的 URL 落在容器目录内的专用子目录里。
        #expect(storeURL.path.hasPrefix(containerDirectory.path))
        let directory = storeURL.deletingLastPathComponent()
        #expect(try isExcludedFromBackup(directory))

        // 关键行为：文件是在目录设标志**之后**才新建的，直接读它自己的标志确认
        // 继承成立——这也是 SQLite checkpoint 删掉又重建 -wal/-shm 之后，
        // 新文件依然受保护的原理。
        #expect(FileManager.default.createFile(atPath: storeURL.path, contents: Data()))
        #expect(try isExcludedFromBackup(storeURL))
    }
    #endif

    /// The Data Protection class of a file or directory as its name (`FileProtectionType.rawValue`); nil when the volume reports
    /// none.
    static func protectionClass(of url: URL) throws -> String? {
        let value = try FileManager.default.attributesOfItem(atPath: url.path)[.protectionKey]
        return (value as? FileProtectionType)?.rawValue ?? (value as? String)
    }

    @Test("The store directory carries Data Protection class C, set explicitly (research PR-1): read back wherever the volume reports a class, and preparing never fails over it")
    func storeDirectoryIsClassC() throws {
        let containerDirectory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: containerDirectory) }

        #expect(VitalsStoreLocation.storeProtection == .completeUntilFirstUserAuthentication)
        let directory = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerDirectory).deletingLastPathComponent()
        if let protection = try Self.protectionClass(of: directory) {
            #expect(protection == FileProtectionType.completeUntilFirstUserAuthentication.rawValue)
        }
        // Again on the existing directory (every launch): the same class.
        _ = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerDirectory)
        if let protection = try Self.protectionClass(of: directory) {
            #expect(protection == FileProtectionType.completeUntilFirstUserAuthentication.rawValue)
        }
    }

    @Test("目录已存在时重复调用不报错，返回同一个存储文件 URL")
    func prepareStoreDirectoryIsIdempotent() throws {
        let containerDirectory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: containerDirectory) }

        let first = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerDirectory)
        let second = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerDirectory)

        #expect(first == second)
        #expect(try isExcludedFromBackup(first.deletingLastPathComponent()))
    }

    @Test("只读路径的存储 URL 与 prepareStoreDirectory 返回的同一个，且不建目录")
    func storeURLMatchesPreparedURLWithoutTouchingDisk() throws {
        let containerDirectory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: containerDirectory) }

        let pure = VitalsStoreLocation.storeURL(inContainer: containerDirectory)
        #expect(!FileManager.default.fileExists(atPath: pure.deletingLastPathComponent().path), "只拼路径，不建目录")

        let prepared = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerDirectory)
        #expect(pure == prepared)
        #expect(pure.lastPathComponent == VitalsStoreLocation.storeFileName)
        #expect(pure.deletingLastPathComponent().lastPathComponent == VitalsStoreLocation.storeDirectoryName)
    }

    // 没有单独测试 "App Group 容器解析不到时抛错" 这条路径：实测发现
    // `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)`
    // 在 `swift test` 这种未加沙箱的命令行进程里，对任意标识符（包括编造的
    // "group.does.not.exist"）都会返回一个计算出来的路径而不是 nil——沙箱校验
    // 是 App Sandbox/entitlement 生效时才会做的事，命令行测试进程绕过了它。
    // 这意味着 `.appGroupContainerUnavailable` 这条错误路径在这个测试环境里
    // 事实上造不出触发条件，不写一条注定通不过真实场景、只能靠假设造出的测试。

    @Test("主文件与两个伴生文件都存在时，三个都被打上排除备份标志")
    func excludesMainAndSidecarFiles() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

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
        defer { try? FileManager.default.removeItem(at: directory) }

        let mainURL = directory.appendingPathComponent("default.store")
        #expect(FileManager.default.createFile(atPath: mainURL.path, contents: Data()))

        try VitalsStoreLocation.excludeFromBackup(at: mainURL)

        #expect(try isExcludedFromBackup(mainURL))
    }

    @Test("重复调用同样成功")
    func repeatedCallSucceeds() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let mainURL = directory.appendingPathComponent("default.store")
        #expect(FileManager.default.createFile(atPath: mainURL.path, contents: Data()))

        try VitalsStoreLocation.excludeFromBackup(at: mainURL)
        try VitalsStoreLocation.excludeFromBackup(at: mainURL)

        #expect(try isExcludedFromBackup(mainURL))
    }
}
