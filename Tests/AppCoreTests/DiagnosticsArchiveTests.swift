import Foundation
import Testing
@testable import AppCore

/// 阶段 5 C 线：MetricKit 载荷的本机存档——保留 30 个且不超过 60 天、最新在前、拒收非 JSON 与超大载荷、目录排除 iCloud 备份、删除全部。
@Suite("MetricKit 载荷存档")
struct DiagnosticsArchiveTests {

    private let now = Date(timeIntervalSince1970: 1_790_235_072)
    private let payload = Data(#"{"appVersion":"1.0"}"#.utf8)

    private func withArchive(_ body: (DiagnosticsArchive, URL) throws -> Void) throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent("archive-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: container) }
        try body(try DiagnosticsArchive.prepare(inContainer: container), container)
    }

    @Test("目录在 App Group 容器下的 Diagnostics/，排除 iCloud 备份；准备是幂等的")
    func directoryExcludedFromBackup() throws {
        try withArchive { archive, container in
            #expect(archive.directory.lastPathComponent == AppCoreConstants.Diagnostics.directoryName)
            #expect(archive.directory.deletingLastPathComponent().standardizedFileURL == container.standardizedFileURL)
            let values = try archive.directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
            #expect(values.isExcludedFromBackup == true)
            _ = try DiagnosticsArchive.prepare(inContainer: container)
        }
    }

    @Test("The directory carries Data Protection class C, not A (research PR-1: MetricKit hands payloads over in background launches while locked): read back wherever the volume reports a class")
    func directoryIsClassC() throws {
        #expect(AppCoreConstants.Diagnostics.archiveProtection == .completeUntilFirstUserAuthentication)
        try withArchive { archive, _ in
            let value = try FileManager.default.attributesOfItem(atPath: archive.directory.path)[.protectionKey]
            if let protection = (value as? FileProtectionType)?.rawValue ?? (value as? String) {
                #expect(protection == FileProtectionType.completeUntilFirstUserAuthentication.rawValue)
            }
        }
    }

    @Test("存 35 个：只留最新的 30 个，最新在前；同一毫秒两个载荷都留下")
    func keepsNewestThirty() throws {
        try withArchive { archive, _ in
            for index in 0..<35 {
                try archive.store(payload, kind: index.isMultiple(of: 2) ? .metric : .diagnostic, receivedAt: now.addingTimeInterval(Double(index) * 3_600))
            }
            let stored = try archive.payloads()
            #expect(stored.count == AppCoreConstants.Diagnostics.maximumPayloads)
            #expect(stored.first?.receivedAt == now.addingTimeInterval(34 * 3_600))
            #expect(stored.last?.receivedAt == now.addingTimeInterval(5 * 3_600))
            #expect(zip(stored, stored.dropFirst()).allSatisfy { $0.receivedAt >= $1.receivedAt })

            try archive.store(payload, kind: .metric, receivedAt: now.addingTimeInterval(40 * 3_600))
            try archive.store(payload, kind: .metric, receivedAt: now.addingTimeInterval(40 * 3_600))
            #expect(try archive.payloads().prefix(2).allSatisfy { $0.receivedAt == now.addingTimeInterval(40 * 3_600) })
        }
    }

    @Test("超过 60 天的载荷在下一次存入时删掉")
    func dropsOlderThanSixtyDays() throws {
        try withArchive { archive, _ in
            try archive.store(payload, kind: .metric, receivedAt: now.addingTimeInterval(-61 * 86_400))
            try archive.store(payload, kind: .metric, receivedAt: now.addingTimeInterval(-59 * 86_400))
            #expect(try archive.payloads().count == 2)
            try archive.store(payload, kind: .diagnostic, receivedAt: now)
            let stored = try archive.payloads()
            #expect(stored.count == 2)
            #expect(stored.map(\.kind) == [.diagnostic, .metric])
            #expect(stored.first?.json == payload)
        }
    }

    /// 阶段 5 收口闸（B 线删除全部数据 × C 线诊断存档）：删除全部数据连目录一起删（`removeAll`），目录级的「排除 iCloud 备份」随目录
    /// 一起没了。MetricKit 订阅器是进程内的单例，只在启动时 `prepare` 一次；删除之后同一进程里下一次交来的载荷由 `store` 重建目录——
    /// 原先是个普通目录，直到下次启动之前存进去的诊断都进 iCloud 备份（R-P5-C2 承诺目录级排除）。
    @Test("删除全部数据之后再存：重建的目录照样排除 iCloud 备份")
    func recreatedDirectoryStaysExcludedFromBackup() throws {
        try withArchive { archive, _ in
            try archive.store(payload, kind: .metric, receivedAt: now)
            try archive.removeAll()
            try archive.store(payload, kind: .diagnostic, receivedAt: now.addingTimeInterval(86_400))
            let values = try archive.directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
            #expect(values.isExcludedFromBackup == true, "重建的诊断目录要排除 iCloud 备份")
            #expect(try archive.payloads().count == 1)
        }
    }

    @Test("拒收：不是 JSON 对象、超过大小上限；目录里认不出的文件跳过；删除全部数据后目录不在")
    func rejectsAndRemoves() throws {
        try withArchive { archive, _ in
            #expect(throws: DiagnosticsArchiveError.notJSONObject) { try archive.store(Data("[1,2]".utf8), kind: .metric, receivedAt: now) }
            #expect(throws: DiagnosticsArchiveError.notJSONObject) { try archive.store(Data("坏".utf8), kind: .metric, receivedAt: now) }
            let large = Data(repeating: 0x20, count: AppCoreConstants.Diagnostics.maximumPayloadBytes + 1)
            #expect(throws: DiagnosticsArchiveError.payloadTooLarge(large.count)) { try archive.store(large, kind: .metric, receivedAt: now) }
            try Data("x".utf8).write(to: archive.directory.appendingPathComponent("notes.txt"))
            try Data("{}".utf8).write(to: archive.directory.appendingPathComponent("metric-abc.json"))
            try archive.store(payload, kind: .metric, receivedAt: now)
            #expect(try archive.payloads().count == 1)
            try archive.removeAll()
            #expect(!FileManager.default.fileExists(atPath: archive.directory.path))
            #expect(try archive.payloads().isEmpty)
            try archive.removeAll()
        }
    }
}
