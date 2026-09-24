import Experiment
import Foundation
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周分析的 alcohol 调节项（规格 9.2「导入了 journal 时把 Alcohol = yes 作为事后分层变量」、11.7「按 cycle 起止时间与 cycle.id 对齐」；
/// 阶段 4 收口）：journal 标签经 `VitalsStore.journalTags` 进 `AnalysisInputs.alcoholCycles`。
@Suite("实验周分析：journal 饮酒标签进调节分析", .serialized)
struct ExperimentAlcoholModeratorTests {

    private static let alcohol = "Have any alcoholic drinks?"

    private static func tag(_ start: Date, _ question: String = alcohol, yes: Bool) -> ExportEnvelope.JournalTag {
        ExportEnvelope.JournalTag(
            cycleStart: start, cycleEnd: start.addingTimeInterval(86_400), question: question, answeredYes: yes, notes: ""
        )
    }

    @Test("对齐：起点最近且相差 ≤ 1 小时的周期；只认饮酒一问；同一周期任一为「是」即是；单元周期一个都没配到饮酒答案 → nil，配到了都答否 → 空集")
    func alcoholCyclesAlignByCycleStart() {
        let cycles = (0..<4).map { Fixture.cycle(startDay: $0, id: "cycle-\($0)") }
        let units: Set<String> = ["cycle-0", "cycle-1", "cycle-2"]
        let tags = [
            Self.tag(cycles[0].start, yes: false),
            // CSV 到秒、API 到毫秒：导出的起点比库里早不到 1 秒，仍是同一周期（「取包含它的周期」会错配到前一个）。
            Self.tag(cycles[1].start.addingTimeInterval(-0.4), yes: true),
            // 同一周期另一版措辞答了否：任一为「是」即是。
            Self.tag(cycles[1].start, "Did you drink alcohol?", yes: false),
            // 不是饮酒一问：不看。
            Self.tag(cycles[2].start, "Were you sick or ill?", yes: true),
            // 超出容差（事后改了 2 小时）：库里没有这个周期，丢掉，不猜到最近的那个上。
            Self.tag(cycles[2].start.addingTimeInterval(2 * 3_600), yes: true),
        ]
        let aligned = ExperimentAnalysisInputsBuilder.alcoholCycles(tags: tags, cycles: cycles, unitCycles: units)
        #expect(aligned == ["cycle-1"])

        // 1 小时整算同一周期（端点含）。
        let edge = Self.tag(cycles[2].start.addingTimeInterval(3_600), yes: true)
        #expect(ExperimentAnalysisInputsBuilder.alcoholCycles(tags: [edge], cycles: cycles, unitCycles: units) == ["cycle-2"])

        // 没导入过；或导入的时段只覆盖单元之外的周期 → 不可得。
        #expect(ExperimentAnalysisInputsBuilder.alcoholCycles(tags: [], cycles: cycles, unitCycles: units) == nil)
        #expect(ExperimentAnalysisInputsBuilder.alcoholCycles(tags: [Self.tag(cycles[3].start, yes: true)], cycles: cycles, unitCycles: units) == nil)
        #expect(ExperimentAnalysisInputsBuilder.alcoholCycles(tags: [Self.tag(cycles[2].start, "Were you sick or ill?", yes: true)], cycles: cycles, unitCycles: units) == nil)
        // 单元日都答了否：可得、集合为空（与「没导入」分开）。
        let allNo = cycles.prefix(3).map { Self.tag($0.start, yes: false) }
        #expect(ExperimentAnalysisInputsBuilder.alcoholCycles(tags: allNo, cycles: cycles, unitCycles: units) == [])
        // 库里没有周期：什么也配不上。
        #expect(ExperimentAnalysisInputsBuilder.alcoholCycles(tags: allNo, cycles: [], unitCycles: units) == nil)
    }

    @Test("周任务从库里读 journal：导入了饮酒标签的库，分析事件带 alcohol 调节项，与按同一份标签离线整理的分析逐位相同；没导入的库不带")
    func weeklyJobReadsJournalTags() async throws {
        let units = ExperimentAnalysisJobTests.units(days: 0..<70)
        let cycles = (0..<76).map { Fixture.cycle(startDay: $0, id: "cycle-\($0)") }
        // 每三天喝一次（按周期）。
        let tags = cycles.prefix(70).enumerated().map { index, cycle in Self.tag(cycle.start, yes: index % 3 == 0) }
        let week = ExperimentAnalysisJobTests.week
        let weekStart = try #require(ExperimentAnalysisJob.weekStart(week, calendar: Fixture.calendar))

        var analyses: [Bool: ExperimentAnalysis] = [:]
        for imported in [true, false] {
            let harness = try await ExperimentAnalysisJobTests.Harness(units: units)
            for cycle in cycles {
                _ = try await harness.store.ingest(cycle: cycle, fetchedAt: Fixture.day0)
            }
            if imported {
                _ = try await harness.store.importEnvelope(ExportEnvelope(
                    schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Fixture.day0,
                    observations: [], settlements: [], events: [], journalTags: tags
                ))
            }
            try await harness.job.run(weekIndex: week)
            let events = try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind)
            try #require(events.count == 1)
            analyses[imported] = try ExperimentCodec.decode(ExperimentAnalysis.self, from: events[0].detail)
        }

        let withJournal = try #require(analyses[true])
        #expect(withJournal.moderators.contains { $0.moderator == "alcohol" })
        let expected = ExperimentAnalyzer.analyze(
            ExperimentAnalysisInputsBuilder.inputs(
                units: units, outputs: [:], cycles: cycles, calendar: Fixture.calendar, journalTags: tags
            ),
            asOf: weekStart
        )
        #expect(withJournal == expected)

        let withoutJournal = try #require(analyses[false])
        #expect(!withoutJournal.moderators.contains { $0.moderator == "alcohol" })
        #expect(withoutJournal.rating == withJournal.rating, "主分析不受 journal 影响")
    }
}
