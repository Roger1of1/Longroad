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
