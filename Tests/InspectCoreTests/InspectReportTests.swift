import Foundation
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// 报告生成器在合成库上的端到端行为：七个章节都在、按顺序；第 0 项在「文档模型」「相反模型」两份历史上给出对应结论；同一份库两次生成逐字相同。
/// 串行：建 `ModelContainer` 的 suite 都要 `.serialized`（`StorageTests/SchemaTests` 顶部的原因）。
@Suite("核对报告：章节与第 0 项结论", .serialized)
struct InspectReportTests {

    /// 小校准预算、固定档案与种子：真实引擎在 debug 构建里也跑得动。
    static let options = InspectOptions(sex: .male, ageYears: 35, seed: 7, calibrationSimulations: 200)

    static func dataset(_ history: SyntheticWhoop) async throws -> InspectDataset {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await history.ingest(into: store)
        return try await InspectStoreLoader.load(from: store, source: .inMemory)
    }

    @Test("七个章节都在，且按规定顺序出现")
    func allSectionsPresentInOrder() async throws {
        let report = InspectReport.markdown(dataset: try await Self.dataset(.documented(days: 70)), options: Self.options)
        var cursor = report.startIndex
        for title in InspectReport.sectionTitles {
            let heading = "\n## " + title + "\n"
            let range = try #require(report.range(of: heading, range: cursor..<report.endIndex), "缺章节或顺序不对：\(title)")
            cursor = range.upperBound
        }
        #expect(report.hasPrefix("# DualVitals 真实数据核对报告"))
    }

    @Test("文档模型的历史：第 0 项结论为「方向对」，没有反例")
    func documentedHistoryIsDocumented() async throws {
        let dataset = try await Self.dataset(.documented(days: 40))
        let audit = CycleModelAudit.audit(
            cycles: dataset.cycles, sleeps: dataset.sleeps, recoveries: dataset.recoveries,
            appleDailies: InspectAnalysis.dailiesByCycle(dataset.appleDailies)
        )
        #expect(audit.verdict == .documented)
        #expect(audit.reversedCount == 0)
        #expect(audit.counterexamples.isEmpty)
        // 40 个周期：入睡与 recovery 各 40 次，strain 只看 39 个已闭合周期。
        #expect(audit.documentedCount == 40 + 40 + 39)

        let report = InspectReport.markdown(dataset: dataset, options: Self.options)
        #expect(report.contains("**结论：方向对（文档模型成立）**"))
        #expect(report.contains("第 0 项结论：**方向对（文档模型成立）**"))
        #expect(report.contains("### 反例清单（0 个周期）"))
    }

    @Test("相反模型的历史：第 0 项结论为「方向反」，每个周期都进反例清单")
    func reversedHistoryIsReversed() async throws {
        let dataset = try await Self.dataset(.reversed(days: 40))
        let audit = CycleModelAudit.audit(
            cycles: dataset.cycles, sleeps: dataset.sleeps, recoveries: dataset.recoveries,
            appleDailies: InspectAnalysis.dailiesByCycle(dataset.appleDailies)
        )
        #expect(audit.verdict == .reversed)
        #expect(audit.documentedCount == 0)
        // 40 个周期（39 个闭合 + 1 个进行中）：入睡 40、recovery 39、strain 39 次呈相反特征。
        #expect(audit.reversedCount == 40 + 39 + 39)
        #expect(audit.counterexamples.count == 40)

        let report = InspectReport.markdown(dataset: dataset, options: Self.options)
        #expect(report.contains("**结论：方向反（周期 = 醒来 → 下次醒来）**"))
        #expect(report.contains("### 反例清单（40 个周期）"))
        #expect(!report.contains("方向对（文档模型成立）"))
    }

    @Test("同一份库两次生成的报告逐字相同（不读时钟、不读 Mac 的时区与语言）")
    func reportIsDeterministic() async throws {
        let dataset = try await Self.dataset(.documented(days: 30))
        var options = Self.options
        options.includesForecastSweep = false
        #expect(InspectReport.markdown(dataset: dataset, options: options) == InspectReport.markdown(dataset: dataset, options: options))
    }

    @Test("没有快照也没给档案：重放与年龄两节写明跳过，其余章节照常")
    func missingProfileSkipsEngineSections() async throws {
        let dataset = try await Self.dataset(.documented(days: 20))
        let report = InspectReport.markdown(dataset: dataset, options: InspectOptions(calibrationSimulations: 200, includesForecastSweep: false))
        for title in InspectReport.sectionTitles {
            #expect(report.contains("## " + title))
        }
        #expect(report.contains("跳过：缺：库里没有可解的引擎快照"))
        #expect(report.contains("**结论：方向对（文档模型成立）**"))
    }

    @Test("空库：每节都给出「没有数据」的说明而不是崩溃")
    func emptyStoreRenders() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        let report = InspectReport.markdown(dataset: dataset, options: Self.options)
        for title in InspectReport.sectionTitles {
            #expect(report.contains("## " + title))
        }
        #expect(report.contains("库里没有周期，画不出缺失图。"))
        #expect(report.contains("**结论：无法判定**"))
    }

    @Test("快照里的档案与种子被读出来用于重放（没有命令行覆盖时）")
    func snapshotProfileAndSeedAreUsed() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await SyntheticWhoop.documented(days: 20).ingest(into: store)
        let profile = UserProfile(sex: .female, ageYears: 41, isRegularlyTrained: true, menstrualCycleLengthDays: nil)
        let snapshot = EngineSnapshot.initial(profile: profile, seed: 424_242, calibrationSimulations: 200)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.saveEngineSnapshot(try encoder.encode(snapshot), engineVersion: ModelEngine.version, at: .distantPast)
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)

        let report = InspectReport.markdown(dataset: dataset, options: InspectOptions(calibrationSimulations: 200, includesForecastSweep: false))
        #expect(report.contains("- 档案：女，41 岁，规律训练者 是"))
        #expect(report.contains("- 种子：424242（来源：库里引擎快照"))
        #expect(report.contains("非生产值"))
    }
}
