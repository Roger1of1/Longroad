import Foundation

/// 把存储文件排除出 iCloud 备份。
///
/// 阶段 1 的完成判据要求"文件排除 iCloud 备份"，但 App Group 容器与关闭 CloudKit
/// 本身不会自动做到这一点——必须显式对磁盘上的文件调用
/// `URLResourceValues.isExcludedFromBackup`。
///
/// `VitalsSchema.configuration(inMemory:)` 用 `groupContainer: .identifier(...)`
/// 而没有显式传 `url:`，真实落盘路径是 SwiftData 自己在 App Group 容器里解析出来的，
/// 调用方拼不出来——所以这个类型的接口是"给我一个 URL，我把它排除出备份"，而不是
/// "我来算出 URL"。调用方应在建好 `ModelContainer` 之后，从
/// `container.configurations.first?.url` 读出实际路径再传进来。
///
/// SwiftData 的 SQLite 存储不止一个文件：主库之外还有 `-wal`（预写日志，最近的写入
/// 都先落在这里）与 `-shm`（共享内存索引）两个伴生文件。只排除主库会漏掉最近写入的
/// 健康数据，所以这里对三个路径都打标志。
public enum VitalsStoreLocation {
    /// 对主存储文件及其 `-wal`/`-shm` 伴生文件都设置 `isExcludedFromBackup = true`。
    ///
    /// 幂等：某个文件还不存在时（例如容器刚建好、WAL 还没生成）直接跳过，不抛错；
    /// 已经设置过的文件重复调用同样成功。
    public static func excludeFromBackup(at url: URL) throws {
        for candidate in candidateURLs(for: url) {
            guard FileManager.default.fileExists(atPath: candidate.path) else { continue }
            var mutableCandidate = candidate
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = true
            try mutableCandidate.setResourceValues(resourceValues)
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
}
