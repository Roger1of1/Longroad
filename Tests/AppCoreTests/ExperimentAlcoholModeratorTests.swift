import Experiment
import Foundation
import Ingestion
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周分析的 alcohol 调节项（规格 9.2「导入了 journal 时把 Alcohol = yes 作为事后分层变量」、11.7「按 cycle 起止时间与 cycle.id 对齐」；
/// 阶段 4 收口）：journal 标签经 `VitalsStore.journalTags` 进 `AnalysisInputs.alcoholAnswers`。没有答案的单元（没戴 WHOOP 的占位日、
/// 导入时段之外）不进 alcohol 调节项、不按「没喝」计（阶段 4 收口遗留项）。
@Suite("实验周分析：journal 饮酒标签进调节分析", .serialized)
struct ExperimentAlcoholModeratorTests {

    private static let alcohol = "Have any alcoholic drinks?"

    private static func tag(_ start: Date, _ question: String = alcohol, yes: Bool) -> ExportEnvelope.JournalTag {
        ExportEnvelope.JournalTag(
            cycleStart: start, cycleEnd: start.addingTimeInterval(86_400), question: question, answeredYes: yes, notes: ""
        )
    }

    @Test("对齐：起点最近且相差 ≤ 1 小时的周期；只认饮酒一问；同一周期任一为「是」即是；单元周期一个都没配到饮酒答案 → nil，配到了都答否 → 全是 false")
    func alcoholAnswersAlignByCycleStart() {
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
        let aligned = ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: tags, cycles: cycles, unitCycles: units)
        #expect(aligned == ["cycle-0": false, "cycle-1": true], "cycle-2 没有配到饮酒答案：缺键（不是「没喝」）")

        // 1 小时整算同一周期（端点含）。
        let edge = Self.tag(cycles[2].start.addingTimeInterval(3_600), yes: true)
        #expect(ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: [edge], cycles: cycles, unitCycles: units) == ["cycle-2": true])

        // 没导入过；或导入的时段只覆盖单元之外的周期 → 不可得。
        #expect(ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: [], cycles: cycles, unitCycles: units) == nil)
        #expect(ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: [Self.tag(cycles[3].start, yes: true)], cycles: cycles, unitCycles: units) == nil)
        #expect(ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: [Self.tag(cycles[2].start, "Were you sick or ill?", yes: true)], cycles: cycles, unitCycles: units) == nil)
        // 单元日都答了否：可得、全是 false（与「没导入」分开）。
        let allNo = cycles.prefix(3).map { Self.tag($0.start, yes: false) }
        #expect(ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: allNo, cycles: cycles, unitCycles: units) == ["cycle-0": false, "cycle-1": false, "cycle-2": false])
        // 库里没有周期：什么也配不上。
        #expect(ExperimentAnalysisInputsBuilder.alcoholAnswers(tags: allNo, cycles: [], unitCycles: units) == nil)
    }

    @Test("周任务从库里读 journal：导入了饮酒标签的库，分析事件带 alcohol 调节项，与按同一份标签离线整理的分析逐位相同；没导入的库不带")
    func weeklyJobReadsJournalTags() async throws {
        // 84 days of two drawn stretches each (a session's first is not drawn since `rhythm-2x2-v2`): past the 150 a factor needs.
        let units = ExperimentAnalysisJobTests.units(days: 0..<84)
        let cycles = (0..<90).map { Fixture.cycle(startDay: $0, id: "cycle-\($0)") }
        // 每三天喝一次（按周期）。
        let tags = cycles.prefix(84).enumerated().map { index, cycle in Self.tag(cycle.start, yes: index % 3 == 0) }
        // The Friday two weeks after `ExperimentAnalysisJobTests.week`'s; its Monday is day 85.
        let friday = Fixture.at(day: 89, hour: 8)
        let week = WeekIndex.index(of: friday, calendar: Fixture.calendar)
        let weekStart = try #require(ExperimentAnalysisJob.weekStart(week, calendar: Fixture.calendar))

        var analyses: [Bool: ExperimentAnalysis] = [:]
        for imported in [true, false] {
            let harness = try await ExperimentAnalysisJobTests.Harness(units: units, now: friday)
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

    @Test("没戴 WHOOP 的占位日与 journal 导入时段之外的单元没有饮酒答案：不进 alcohol 调节项（不按「没喝」计）；主分析与其余调节项与没导入 journal 时逐位相同")
    func placeholderAndOutOfRangeUnitsHaveNoAnswer() throws {
        let units = ExperimentAnalysisJobTests.units(days: 0..<90)
        // 第 39 天夜里没戴 WHOOP：库里没有 cycle-40，引擎在第 39 天 23:00 插占位行，第 40 天的会话落在它上面（R4-C-3）。
        let startDays = (0..<96).filter { $0 != 40 }
        let cycles = startDays.map { Fixture.cycle(startDay: $0, id: "cycle-\($0)") }
        // journal 只导到第 80 个周期之前（每三天喝一次）：第 80–89 天的会话在导入时段之外。
        let tags = zip(startDays, cycles).filter { $0.0 < 80 }.map { Self.tag($0.1.start, yes: $0.0 % 3 == 0) }

        let inputs = ExperimentAnalysisInputsBuilder.inputs(
            units: units, outputs: [:], cycles: cycles, calendar: Fixture.calendar, journalTags: tags
        )
        let answers = try #require(inputs.alcoholAnswers)
        let placeholder = try #require(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: 40, hour: 10), in: cycles))
        #expect(placeholder.isPlaceholder)
        let dayForty = units.filter { $0.plannedStart >= Fixture.at(day: 40, hour: 0) && $0.plannedStart < Fixture.at(day: 41, hour: 0) }
        #expect(!dayForty.isEmpty && dayForty.allSatisfy { inputs.cycleID(of: $0) == placeholder.cycleID.rawValue })
        #expect(answers[placeholder.cycleID.rawValue] == nil, "占位行没有答案")
        for day in 80..<90 {
            #expect(answers["cycle-\(day)"] == nil, "第 \(day) 天在导入时段之外")
        }
        for day in startDays where day < 80 {
            #expect(answers["cycle-\(day)"] == (day % 3 == 0))
        }

        let asOf = Fixture.at(day: 97, hour: 0)
        let withJournal = ExperimentAnalyzer.analyze(inputs, asOf: asOf)
        let without = ExperimentAnalyzer.analyze(
            ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: [:], cycles: cycles, calendar: Fixture.calendar),
            asOf: asOf
        )
        #expect(withJournal.rating == without.rating, "主效应逐位不变")
        #expect(withJournal.moderators.filter { $0.moderator != "alcohol" } == without.moderators)
        let alcohol = withJournal.moderators.filter { $0.moderator == "alcohol" }
        #expect(!alcohol.isEmpty, "答了的单元（79 天 × 2 段：每场第一段不随机化，`rhythm-2x2-v2`）够间隔因子的 150")

        // 旧口径：占位日与导入时段之外按「没喝」计——参照组混进了不知道的日子，alcohol 一项不同。
        var asNo = answers
        for unit in units where asNo[inputs.cycleID(of: unit)] == nil {
            asNo[inputs.cycleID(of: unit)] = false
        }
        let legacy = ExperimentAnalyzer.analyze(
            AnalysisInputs(
                units: inputs.units, unitCycleID: inputs.unitCycleID, dayLabels: inputs.dayLabels,
                acuteCandidateCycles: inputs.acuteCandidateCycles, nextCycleDeviation: inputs.nextCycleDeviation,
                morningDeviation: inputs.morningDeviation, alcoholAnswers: asNo, unitDayIndex: inputs.unitDayIndex
            ),
            asOf: asOf
        )
        #expect(legacy.rating == withJournal.rating)
        #expect(legacy.moderators.filter { $0.moderator == "alcohol" } != alcohol)
    }
}
