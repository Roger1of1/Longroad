import Foundation
import Testing
@testable import Storage

/// 按时间范围取 journal 标签（阶段 4 收口：实验周分析的 alcohol 调节项从它来）。串行：SwiftData 内存容器并发创建会段错误。
@Suite("Journal 标签按周期起点查询", .serialized)
struct JournalTagQueryTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func tag(_ start: TimeInterval, _ question: String, yes: Bool) -> ExportEnvelope.JournalTag {
        ExportEnvelope.JournalTag(
            cycleStart: Date(timeIntervalSince1970: start), cycleEnd: Date(timeIntervalSince1970: start + 86_400),
            question: question, answeredYes: yes, notes: "n-\(Int(start))"
        )
    }

    @Test("[from, to) 左闭右开，按 (cycleStart, question) 升序，字段原样带回；范围外的不返回；空库为空")
    func rangeIsHalfOpenAndOrdered() async throws {
        let store = try makeStore()
        #expect(try await store.journalTags(from: .distantPast, to: .distantFuture).isEmpty)

        // 导入顺序故意打乱：结果的顺序只看键。
        let tags = [
            tag(300_000, "Have any alcoholic drinks?", yes: true),
            tag(100_000, "Were you sick or ill?", yes: false),
            tag(100_000, "Have any alcoholic drinks?", yes: false),
            tag(200_000, "Have any alcoholic drinks?", yes: true),
        ]
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Date(timeIntervalSince1970: 400_000),
            observations: [], settlements: [], events: [], journalTags: tags
        )
        _ = try await store.importEnvelope(envelope)

        let all = try await store.journalTags(from: .distantPast, to: .distantFuture)
        #expect(all == [tags[2], tags[1], tags[3], tags[0]])

        // 起点含、终点不含。
        let window = try await store.journalTags(from: Date(timeIntervalSince1970: 100_000), to: Date(timeIntervalSince1970: 300_000))
        #expect(window == [tags[2], tags[1], tags[3]])
        #expect(try await store.journalTags(from: Date(timeIntervalSince1970: 100_001), to: Date(timeIntervalSince1970: 300_001)) == [tags[3], tags[0]])
        #expect(try await store.journalTags(from: Date(timeIntervalSince1970: 400_000), to: .distantFuture).isEmpty)
    }
}
