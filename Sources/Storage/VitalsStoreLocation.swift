import Foundation
import os
import SwiftData

/// 把存储文件排除出 iCloud 备份。
///
/// 阶段 1 的完成判据要求"文件排除 iCloud 备份"，但 App Group 容器与关闭 CloudKit
/// 本身不会自动做到这一点——必须显式排除。
///
/// 主要保护来自**目录级**排除，不是逐文件排除：`isExcludedFromBackup` 虽然是
/// 逐文件属性，但系统会把目录上设置的这个标志向下传播给**之后**在这个目录里
/// 新建的文件（已用真实文件验证过这个行为，见
/// `VitalsStoreLocationTests.directoryLevelExclusionCoversLaterFiles`）——只在 macOS 上成立；
/// iOS 模拟器上目录标志不传播，iOS 靠开库后的逐文件排除（`excludeFromBackup(at:)`，
/// `AppEnvironment.production`），真机行为见 `docs/field-validation.md`。向下传播
/// 很关键：SQLite 干净关闭时会 checkpoint 并删除 `-wal`/`-shm`，下次打开重建的是
/// 全新文件——如果只逐个给"当下已经存在"的文件打标志，新建的 WAL/SHM（装着最近
/// 几天的睡眠与心率数据）就会漏出保护，直接进 iCloud 备份。`prepareStoreDirectory
/// (inContainer:)` 建一个专用子目录并在它上面设标志，`VitalsSchema.configuration
/// (inMemory:)` 的落盘分支用这个目录内的固定 URL，在 macOS 上从源头保证任何在这个目录里
/// 出现的文件（不管是主库、WAL、SHM，还是将来任何新加的伴生文件）都受保护。
public enum VitalsStoreLocation: Sendable {
    /// App Group 容器内的专用子目录名。对它设 `isExcludedFromBackup` 之后，
    /// 之后在里面新建的任何文件都继承这个排除标志（macOS；iOS 见类型文档）。
    public static let storeDirectoryName = "VitalsStore"
    /// 目录内的主存储文件名。
    public static let storeFileName = "default.store"

    /// 解析 App Group 容器的根 URL。
    ///
    /// 没有对应的 App Group entitlement，或标识符配错时，
    /// `containerURL(forSecurityApplicationGroupIdentifier:)` 返回 `nil`——这里
    /// 选择直接抛错，而不是静默退回到某个不受保护的路径（比如 Documents 目录）：
    /// 那样数据会先落进一个没有排除 iCloud 备份的地方，比报错更危险。
    public static func appGroupContainerURL(identifier: String) throws -> URL {
        guard let url = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: identifier
        ) else {
            throw VitalsStoreLocationError.appGroupContainerUnavailable(identifier: identifier)
        }
        return url
    }

    /// The store's Data Protection class (research PR-1, 1 November 2026): class C, complete until the first unlock after a
    /// restart. Apple's default for app files, now set explicitly so the choice is visible and survives a change of default.
    /// Class A (complete protection) would break three readers that run while the phone is locked: the Lock Screen widget
    /// (`ReadOnlyVitalsStore`), the settlement a HealthKit delivery starts after an unlock and a new lock, and BGAppRefresh.
    /// Files created in the directory afterwards (the store, its `-wal` and `-shm`, the markers) take the directory's class on iOS.
    public static let storeProtection: FileProtectionType = .completeUntilFirstUserAuthentication

    /// 在给定的 App Group 容器目录里准备一个专用子目录，对该目录本身设
    /// `isExcludedFromBackup = true`，返回目录内的存储文件 URL。Also sets `storeProtection` on the directory
    /// (`setProtection(_:onDirectory:)`).
    ///
    /// 幂等：子目录已存在时不报错，重复调用同样成功。
    public static func prepareStoreDirectory(inContainer containerURL: URL) throws -> URL {
        let storeURL = storeURL(inContainer: containerURL)
        let directory = storeURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var mutableDirectory = directory
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try mutableDirectory.setResourceValues(resourceValues)
        setProtection(storeProtection, onDirectory: directory)

        return storeURL
    }

    /// Sets the Data Protection class `protection` on `directory`, so that files created in it from now on take that class
    /// (research PR-1). Best effort: a volume or platform without Data Protection (the Linux check, some macOS volumes) refuses
    /// the attribute, and the files then keep the system default, which for app files is the same class C; so a refusal is
    /// logged and never stops the store from opening. Returns whether the attribute was set.
    @discardableResult
    public static func setProtection(_ protection: FileProtectionType, onDirectory directory: URL) -> Bool {
        do {
            try FileManager.default.setAttributes([.protectionKey: protection], ofItemAtPath: directory.path)
            return true
        } catch {
            Logger(subsystem: "com.longroad.app", category: "store").notice(
                "Data protection class \(protection.rawValue, privacy: .public) not set on \(directory.lastPathComponent, privacy: .public): \(String(describing: error), privacy: .public)"
            )
            return false
        }
    }

    /// 容器内存储文件的 URL（`<容器>/VitalsStore/default.store`），**不碰文件系统**。
    ///
    /// widget 的只读路径用它（阶段 3 Task 14）：widget 进程不建目录、不设备份标志——那是主 app 的写操作，
    /// 目录还不存在就说明 app 从没开过库，只读路径按 schema 标记缺失处理。`prepareStoreDirectory` 用同一个拼法。
    public static func storeURL(inContainer containerURL: URL) -> URL {
        containerURL
            .appendingPathComponent(storeDirectoryName, isDirectory: true)
            .appendingPathComponent(storeFileName)
    }

    /// 逐文件排除。macOS 上是第二道防线；iOS 上目录标志不传播给之后新建的文件，开库后这一步是主要保护。
    ///
    /// 对主存储文件及其 `-wal`/`-shm` 伴生文件都设置 `isExcludedFromBackup = true`。
    /// 只能一次性地对"调用这一刻已经存在"的文件打标志（之后重建的 `-wal`/`-shm` 不在其内）。
    ///
    /// 幂等：某个文件还不存在时直接跳过，不抛错；已经设置过的文件重复调用同样成功。
    /// A failure is logged with the file's name (D16, 8 November 2026: the store's own file or one of its two companions) and
    /// thrown as before.
    public static func excludeFromBackup(at url: URL) throws {
        for candidate in candidateURLs(for: url) {
            guard FileManager.default.fileExists(atPath: candidate.path) else { continue }
            var mutableCandidate = candidate
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = true
            do {
                try mutableCandidate.setResourceValues(resourceValues)
            } catch {
                Logger(subsystem: "com.longroad.app", category: "store").error(
                    "Excluding \(candidate.lastPathComponent, privacy: .public) from backup failed: \(String(describing: error), privacy: .public)"
                )
                throw error
            }
        }
    }

    /// 主文件 URL 加上 `-wal`/`-shm` 两个伴生文件的 URL。
    /// 注意是在完整文件名后面直接拼接后缀（`default.store-wal`），不是替换扩展名。
    private static func candidateURLs(for url: URL) -> [URL] {
        let directory = url.deletingLastPathComponent()
        let fileName = url.lastPathComponent
        return [
            url,
            directory.appendingPathComponent(fileName + "-wal"),
            directory.appendingPathComponent(fileName + "-shm"),
        ]
    }

    // MARK: - schema 标记（承接清单第 10 条：只读打开路径）

    /// 存储目录里 schema 标记文件的名字，与 `storeFileName` 同级。
    public static let schemaMarkerFileName = "schema-version"

    /// 主 app 每次成功建容器后调用（`VitalsSchema` 的私有 `container(configuration:)`），
    /// 把当前 schema 版本（1 November 2026 起 V5 → "5.0.0"，9 November 2026 起 V6 → "6.0.0"）写进 `inStoreDirectory` 下的标记文件。原子写入：widget 进程
    /// 并发读到的要么是完整的旧内容、要么是完整的新内容，不会读到半份。
    public static func writeSchemaMarker(inStoreDirectory directory: URL, version: Schema.Version) throws {
        let text = "\(version.major).\(version.minor).\(version.patch)"
        let url = directory.appendingPathComponent(schemaMarkerFileName)
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    /// 读回标记文件里的版本号。文件不存在 → `nil`（"缺失"是合法状态：从未用
    /// `VitalsSchema.container` 打开过，或标记文件所在目录被整个清掉）。内容存在但解不出
    /// 三段版本号 → 抛 `corruptedSchemaMarker`，调用方（`ReadOnlyVitalsStore.canOpen`）一律
    /// 按"不能打开"处理，不会把损坏的标记误判成"缺失"从而尝试别的逻辑。
    public static func readSchemaMarker(inStoreDirectory directory: URL) throws -> Schema.Version? {
        let url = directory.appendingPathComponent(schemaMarkerFileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let text = try String(contentsOf: url, encoding: .utf8)
        let parts = text.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 3 else { throw VitalsStoreLocationError.corruptedSchemaMarker }
        return Schema.Version(parts[0], parts[1], parts[2])
    }
}

public enum VitalsStoreLocationError: Error, Sendable, Equatable {
    /// 没有对应的 App Group entitlement，或标识符配错——绝不能静默退回到不受保护
    /// 的路径，宁可在这里报错。
    case appGroupContainerUnavailable(identifier: String)
    /// schema 标记文件存在但内容解不出三段版本号——不是「缺失」，用专门错误区分；
    /// `ReadOnlyVitalsStore.canOpen` 把它和缺失同样按「不能打开」处理，语义仍然安全。
    case corruptedSchemaMarker
}
