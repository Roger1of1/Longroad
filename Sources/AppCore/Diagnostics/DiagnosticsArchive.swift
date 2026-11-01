import Foundation
import Storage

/// MetricKit 载荷的本机存档（阶段 5 C 线，裁定 R-P5-C2）：App Group 容器下 `Diagnostics/` 目录，每个载荷一个文件
///（`<kind>-<收到时刻的毫秒>[-n].json`），保留最近 `maximumPayloads` 个且不超过 `maximumAgeDays` 天（两者取严，每次存入后裁剪）。
///
/// - 内容：MetricKit 的 `jsonRepresentation()` 原样——崩溃 / 卡顿 / CPU / 磁盘写入诊断与每日指标，不含任何健康数据。脱敏报告只从里面取
///   计数与异常码（`MetricKitSummarizer`），原文不出这台设备。
/// - 不进备份：目录级 `isExcludedFromBackup`（与 `VitalsStoreLocation` 同一手法：之后在目录里新建的文件继承这个标志），也不进加密导出——
///   诊断是这台设备的，带到新设备只会误导。删除全部数据时调 `removeAll()`（连目录一起删）；之后 `store` 重建目录时照样排除备份。
/// - app target 的 MetricKit 订阅器只做搬运（`MetricKitAdapter`）；这里不 import MetricKit，逻辑可在 macOS 上测。
///
/// 值类型、不持有状态：每个方法直接读写目录（`FileManager.default` 线程安全），跨进程、跨实例看到的是同一份文件。
public struct DiagnosticsArchive: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// App Group 容器下的诊断目录：建好（幂等）、目录级排除 iCloud 备份。
    public static func prepare(inContainer containerURL: URL) throws -> DiagnosticsArchive {
        let archive = DiagnosticsArchive(
            directory: containerURL.appendingPathComponent(AppCoreConstants.Diagnostics.directoryName, isDirectory: true)
        )
        try archive.createExcludedDirectory()
        return archive
    }

    /// 存一个载荷，随后裁剪（`now` = `receivedAt`）。不是 JSON 对象或超过大小上限的拒收（抛 `DiagnosticsArchiveError`）。
    public func store(_ json: Data, kind: MetricKitPayloadKind, receivedAt: Date) throws {
        guard json.count <= AppCoreConstants.Diagnostics.maximumPayloadBytes else {
            throw DiagnosticsArchiveError.payloadTooLarge(json.count)
        }
        guard (try? JSONSerialization.jsonObject(with: json)) is [String: Any] else { throw DiagnosticsArchiveError.notJSONObject }
        if !FileManager.default.fileExists(atPath: directory.path) {
            // 目录被删过（删除全部数据的 `removeAll`，订阅器是进程内单例、只在启动时 `prepare` 一次）：重建时同样排除 iCloud 备份，
            // 否则到下次启动之前存进来的诊断都进备份（阶段 5 收口闸）。
            try createExcludedDirectory()
        }
        let stamp = Int64((receivedAt.timeIntervalSince1970 * 1_000).rounded(.down))
        var url = directory.appendingPathComponent("\(kind.rawValue)-\(stamp).json")
        var suffix = 1
        while FileManager.default.fileExists(atPath: url.path) {
            url = directory.appendingPathComponent("\(kind.rawValue)-\(stamp)-\(suffix).json")
            suffix += 1
        }
        try json.write(to: url, options: .atomic)
        try prune(now: receivedAt)
    }

    /// 全部载荷，最新在前（同一毫秒按文件名）。认不出的文件跳过。
    public func payloads() throws -> [StoredMetricKitPayload] {
        try entries().sorted(by: Self.newestFirst).compactMap { entry in
            guard let json = try? Data(contentsOf: entry.url) else { return nil }
            return StoredMetricKitPayload(kind: entry.kind, receivedAt: entry.receivedAt, json: json)
        }
    }

    /// 删掉早于 `now − maximumAgeDays` 的，再只留最新的 `maximumPayloads` 个。
    public func prune(now: Date) throws {
        let cutoff = now.addingTimeInterval(-TimeInterval(AppCoreConstants.Diagnostics.maximumAgeDays) * 86_400)
        let sorted = try entries().sorted(by: Self.newestFirst)
        for (index, entry) in sorted.enumerated()
        where index >= AppCoreConstants.Diagnostics.maximumPayloads || entry.receivedAt < cutoff {
            try FileManager.default.removeItem(at: entry.url)
        }
    }

    /// 删掉全部载荷与目录本身（删除全部数据；目录不存在不算错）。
    public func removeAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    // MARK: - 私有

    /// 建目录（幂等）并设目录级 `isExcludedFromBackup`, and its Data Protection class (`AppCoreConstants.Diagnostics.archiveProtection`,
    /// best effort as for the store: `VitalsStoreLocation.setProtection`).
    private func createExcludedDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var url = directory
        try url.setResourceValues(values)
        VitalsStoreLocation.setProtection(AppCoreConstants.Diagnostics.archiveProtection, onDirectory: directory)
    }

    private struct Entry {
        let url: URL
        let kind: MetricKitPayloadKind
        let receivedAt: Date
    }

    private static func newestFirst(_ lhs: Entry, _ rhs: Entry) -> Bool {
        lhs.receivedAt != rhs.receivedAt ? lhs.receivedAt > rhs.receivedAt : lhs.url.lastPathComponent > rhs.url.lastPathComponent
    }

    /// 目录里认得出的文件（`<kind>-<毫秒>[-n].json`）；目录不存在为空。
    private func entries() throws -> [Entry] {
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).compactMap { url in
            guard url.pathExtension == "json" else { return nil }
            let parts = url.deletingPathExtension().lastPathComponent.split(separator: "-")
            guard parts.count == 2 || parts.count == 3, let kind = MetricKitPayloadKind(rawValue: String(parts[0])),
                  let millis = Int64(parts[1]) else { return nil }
            return Entry(url: url, kind: kind, receivedAt: Date(timeIntervalSince1970: TimeInterval(millis) / 1_000))
        }
    }
}
