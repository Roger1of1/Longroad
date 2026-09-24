import Experiment
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周分析读引擎的事后改标（阶段 4 收口 M2）：真实引擎（`EngineRunner.replay`）跑出 R1 / R3 的改标，经 `engineRun` 事件与
/// 快照一路走到 `ExperimentAnalysisInputsBuilder` 与周作业的合格判定。
@Suite("实验分析读事后改标：真实引擎的 R1 / R3 到合格判定（阶段 4 收口 M2）", .serialized)
struct ExperimentRelabelEngineTests {
    static let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let engineSeed: UInt64 = 20_260_918
    static let experimentSeed: UInt64 = 0x5EED_0000_0000_0B3E
    /// 行的时区（+08:00），会话归日与周作业用同一个。
    static let calendar = Calendar.deterministic(offset: SyntheticEngineRows.timezoneOffset)

    /// 第 30 夜 R1a 未确认、第 80–81 夜 R3 撤销簇、第 92 夜 R1 确认；第 50 夜平静。
    static let unconfirmedR1 = 30
    static let calm = 50
    static let clusterNights = [80, 81]
    static let confirmedR1 = 92

    struct Scenario {
        let rows: [FeatureRow]
        let snapshot: EngineSnapshot
        let outputs: [DailyEngineOutput]
        /// 每夜一条 `engineRun`（记录时刻 = 该夜入睡后 9 小时，即起床后的结算）。
        let events: [EventLogSnapshot]
    }

    /// 100 天平静序列（seed 41，与 `EngineRunnerTests` 的疫苗样簇同一夹具）：第 30 夜饮酒（R1a）、第 31 夜 RHR 仍高 3 bpm
    ///（R1b 不确认）；第 80–81 夜感染样（第 82 夜 R3 撤销，两夜改标 TRANSIENT_IMMUNE）；第 92 夜饮酒、第 93 夜回落（R1b 确认 EXOGENOUS）。
    static func scenario() throws -> Scenario {
        var rows = SyntheticEngineRows.rows(days: 100, seed: 41)
        rows = SyntheticEngineRows.injectingDrinkingNight(rows, at: unconfirmedR1)
        rows = SyntheticEngineRows.raisingRHR(rows, at: unconfirmedR1 + 1, by: 3)
        for night in clusterNights {
            rows = SyntheticEngineRows.injectingIllnessNight(rows, at: night)
        }
        rows = SyntheticEngineRows.injectingDrinkingNight(rows, at: confirmedR1)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: engineSeed, calibrationSimulations: 500)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let events = try result.outputs.indices.map { index in
            EventLogSnapshot(
                recordedAt: rows[index].cycleStart.addingTimeInterval(9 * 3_600), cycleID: rows[index].cycleID.rawValue,
                kind: EngineService.engineRunEventKind, detail: try encoder.encode(result.outputs[index])
            )
        }
        return Scenario(rows: rows, snapshot: result.snapshot, outputs: result.outputs, events: events)
    }

    /// 第 `night` 行的起床日 10:00（+08:00）开的读书会话的单元：两因子随机化，前 3 个读段读满、未兜底（合格与否只看当日标签与
    /// 急性候选），其余没读（不合格）。
    static func units(night: Int) -> [ExperimentUnit] {
        let start = SyntheticEngineRows.epoch.addingTimeInterval(Double(night) * 86_400 + 11 * 3_600)
        let context = ExperimentContextBuilder.context(
            kind: .reading, tier: .steady, explicitRhythm: nil, preferences: AppPreferences(), latestOutput: nil,
            cycleID: "", seed: experimentSeed, factorModes: [:], isRestDay: false, timezoneOffset: SyntheticEngineRows.timezoneOffset
        )
        let sessionID = UUID(uuid: (0x0E, 0x5E, 0x7A, 0x3E, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, UInt8(night)))
        return ExperimentPlanner.plan(sessionID: sessionID, start: start, context: context).units.map { planned in
            var unit = planned
            unit.truncatedByTimeout = false
            unit.effectiveMinutes = unit.readingIndex < fullyReadSegments ? unit.plannedEnd.timeIntervalSince(unit.plannedStart) / 60 : 0
            return unit
        }
    }

    static let nights = [unconfirmedR1, calm] + clusterNights + [confirmedR1]
    /// 每场读满的读段数。
    static let fullyReadSegments = 3

    @Test("真实引擎 → 输入整理：R3 簇内的读段不合格；未被次夜确认的 R1a 夜不被排除；确认的 R1 夜仍排除")
    func relabelsReachEligibility() throws {
        let scenario = try Self.scenario()
        let outputs = scenario.outputs
        let relabels = scenario.snapshot.relabels
        // 夹具承诺（引擎的判定，与 `EngineRunnerTests` 同一构造）。
        try #require(outputs[Self.unconfirmedR1].acute == .exogenousSingleNight)
        try #require(outputs[Self.unconfirmedR1].labels.contains(.exogenous))
        try #require(relabels[Self.unconfirmedR1] == nil, "第 31 夜 RHR 仍高：R1b 不确认")
        try #require(relabels[80] == .transientImmune && relabels[81] == .transientImmune)
        try #require(!outputs[80].labels.contains(.transientImmune) && !outputs[80].acuteIsYellow, "改标是事后的：当天的输出不知道")
        try #require(outputs[81].acuteIsYellow)
        try #require(outputs[Self.confirmedR1].acute == .exogenousSingleNight && relabels[Self.confirmedR1] == .exogenous)
        try #require(outputs[Self.calm].labels.isEmpty && !outputs[Self.calm].acuteIsYellow)

        let cycles = SyntheticEngineRows.cycles(scenario.rows)
        let byNight = Dictionary(uniqueKeysWithValues: Self.nights.map { ($0, Self.units(night: $0)) })
        let units = Self.nights.flatMap { byNight[$0] ?? [] }
        let needed = ExperimentAnalysisInputsBuilder.neededCycles(units: units, cycles: cycles)
        let inputs = ExperimentAnalysisInputsBuilder.inputs(
            units: units, outputs: ExperimentAnalysisInputsBuilder.latestOutputs(scenario.events, cycles: needed), cycles: cycles,
            calendar: Self.calendar, relabels: relabels
        )

        /// 读满的读段（前 3 个）的合格判定。
        func eligible(_ night: Int) -> [Bool] {
            (byNight[night] ?? []).filter { $0.readingIndex < Self.fullyReadSegments }.map { unit in
                let cycle = inputs.cycleID(of: unit)
                return UnitEligibility.evaluate(
                    unit: unit, dayLabels: inputs.dayLabels[cycle] ?? [], acuteCandidateActive: inputs.acuteCandidateCycles.contains(cycle)
                ).eligible
            }
        }
        for night in Self.nights {
            let nightUnits = byNight[night] ?? []
            #expect(!nightUnits.isEmpty && nightUnits.allSatisfy { inputs.cycleID(of: $0) == "synthetic-\(night)" })
        }
        #expect(eligible(Self.unconfirmedR1) == [true, true, true], "未确认的临时 EXOGENOUS 不排除")
        #expect(eligible(Self.calm) == [true, true, true])
        #expect(eligible(80) == [false, false, false], "R3 撤销簇：TRANSIENT_IMMUNE 排除")
        #expect(eligible(81) == [false, false, false])
        #expect(eligible(Self.confirmedR1) == [false, false, false], "次夜确认的 EXOGENOUS 仍排除")
        #expect(inputs.dayLabels["synthetic-80"] == [.transientImmune])
        #expect(inputs.dayLabels["synthetic-\(Self.unconfirmedR1)"] == [])
        #expect(inputs.dayLabels["synthetic-\(Self.confirmedR1)"] == [.exogenous])

        // 对照：只看 `output.labels`（修正前）两处恰好相反——未确认的 R1a 夜被排除、R3 簇的第一夜合格。
        let unconfirmedUnit = try #require(byNight[Self.unconfirmedR1]?.first)
        let clusterUnit = try #require(byNight[80]?.first)
        #expect(!UnitEligibility.evaluate(unit: unconfirmedUnit, dayLabels: outputs[Self.unconfirmedR1].labels, acuteCandidateActive: false).eligible)
        #expect(UnitEligibility.evaluate(unit: clusterUnit, dayLabels: outputs[80].labels, acuteCandidateActive: false).eligible)
    }

    @Test("周作业从库里的引擎快照读改标：合格单元数与带改标的输入整理一致")
    func jobReadsRelabelsFromStoredSnapshot() async throws {
        let scenario = try Self.scenario()
        let store = try Fixture.makeStore()
        let fetchedAt = SyntheticEngineRows.epoch.addingTimeInterval(101 * 86_400)
        for cycle in SyntheticEngineRows.cycles(scenario.rows) {
            _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt)
        }
        try await store.appendEvents(scenario.events.map { (cycleID: $0.cycleID, kind: $0.kind, detail: $0.detail, at: $0.recordedAt) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.saveEngineSnapshot(
            try encoder.encode(scenario.snapshot), engineVersion: ModelEngine.version, at: try #require(scenario.rows.last).cycleStart
        )
        let byNight = Dictionary(uniqueKeysWithValues: Self.nights.map { ($0, Self.units(night: $0)) })
        let units = Self.nights.flatMap { byNight[$0] ?? [] }
        try await store.upsertExperimentUnits(try units.map { try ExperimentUnitService.snapshot($0, at: fetchedAt) })

        let defaults = makeDefaults()
        let job = ExperimentAnalysisJob(store: store, defaults: defaults, calendar: Self.calendar, now: { fetchedAt })
        let week = WeekIndex.index(of: fetchedAt, calendar: Self.calendar)
        try await job.run(weekIndex: week)
        let events = try await store.events(kind: AppCoreConstants.ExperimentData.analysisEventKind)
        try #require(events.count == 1)
        let analysis = try ExperimentCodec.decode(ExperimentAnalysis.self, from: events[0].detail)
        #expect(analysis.totalUnits == units.count)
        #expect(analysis.eligibleUnits == 2 * Self.fullyReadSegments, "合格的只有未确认 R1a 夜与平静夜读满的读段")
    }
}
