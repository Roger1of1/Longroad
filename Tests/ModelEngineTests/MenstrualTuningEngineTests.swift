import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 12 在引擎整段上的性质：不相干的档案逐位不变、增量 = 全量、处理之间只差在该差的地方、妊娠门控挡长期层。
@Suite("月经处理：引擎整段（阶段 7 Task 12）")
struct MenstrualTuningEngineTests {

    private static let simulations = 200
    private static let anchoredTunings = MenstrualHandling.allCases.map { MenstrualTuning(phaseRule: .anchoredCycle, handling: $0) }
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// 输出的规范字节（标签是集合，排序后比）。
    private static func canonical(_ outputs: [DailyEngineOutput]) throws -> [Data] {
        try outputs.map { output in
            let data = try encoder.encode(output)
            guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return data }
            if let labels = object["labels"] as? [String] { object["labels"] = labels.sorted() }
            return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        }
    }

    @Test("男性档案的全部输出与上一版逐位相同：旧规则（2.12.0）与四种锚定处理的逐日输出、快照 JSON 相同（没有锚点、没有 Fourier 块、没有 LUTEAL）")
    func maleProfileUnchanged() throws {
        var rows = makeSyntheticRows(days: 200, seed: 13)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 150)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 151)
        let legacy = EngineRunner.replay(
            rows: rows, profile: MenstrualFixtures.male, seed: 9, calibrationSimulations: Self.simulations, menstrual: .legacy
        )
        for tuning in Self.anchoredTunings {
            let other = EngineRunner.replay(
                rows: rows, profile: MenstrualFixtures.male, seed: 9, calibrationSimulations: Self.simulations, menstrual: tuning
            )
            #expect(try Self.canonical(other.outputs) == Self.canonical(legacy.outputs), "\(tuning.handling)")
            #expect(try Self.encoder.encode(other.snapshot) == Self.encoder.encode(legacy.snapshot))
        }
    }

    @Test("无经期记录的女性（档案没有周期长、没有锚点）逐位相同")
    func untrackedFemaleUnchanged() throws {
        let rows = makeSyntheticRows(days: 160, seed: 17)
        let legacy = EngineRunner.replay(
            rows: rows, profile: MenstrualFixtures.untrackedFemale, seed: 9, calibrationSimulations: Self.simulations, menstrual: .legacy
        )
        for tuning in Self.anchoredTunings {
            let other = EngineRunner.replay(
                rows: rows, profile: MenstrualFixtures.untrackedFemale, seed: 9, calibrationSimulations: Self.simulations,
                menstrual: tuning
            )
            #expect(try Self.canonical(other.outputs) == Self.canonical(legacy.outputs))
        }
    }

    @Test("锚定规则：逐日推进（每天编解码快照）与整段重放逐位相同（四种处理，含扣偏移的校准重算）")
    func incrementalEqualsFull() throws {
        let fixture = MenstrualFixtures.cycles(days: 170)
        for tuning in Self.anchoredTunings {
            let full = EngineRunner.replay(
                rows: fixture.rows, profile: MenstrualFixtures.female, seed: 21, calibrationSimulations: Self.simulations,
                cycle: fixture.model, menstrual: tuning
            )
            var snapshot = EngineSnapshot.initial(
                profile: MenstrualFixtures.female, seed: 21, calibrationSimulations: Self.simulations, cycleModel: fixture.model
            )
            var outputs: [DailyEngineOutput] = []
            for t in fixture.rows.indices {
                outputs.append(EngineRunner.advance(&snapshot, rows: fixture.rows, at: t, menstrual: tuning))
                snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: Self.encoder.encode(snapshot))
            }
            #expect(try Self.canonical(outputs) == Self.canonical(full.outputs), "\(tuning.handling)")
            #expect(try Self.encoder.encode(snapshot) == Self.encoder.encode(full.snapshot))
        }
    }

    @Test("LUTEAL 移出 R0：黄体夜的阈值倍数 1、允许单独触发、校准不剔除；留在 R0 的处理照旧 ×1.5、不单独触发、校准剔除")
    func r0Membership() {
        let row = makeSyntheticRows(days: 30, seed: 3)[29].adding(labels: [.luteal])
        for handling in MenstrualHandling.allCases {
            var state = AcuteRuleState()
            let output = AcuteRuleEngine.step(
                &state, dayIndex: 29, baseline: nil, row: row, previousRow: nil, r0Labels: handling.r0Labels
            )
            #expect(output.thresholdMultiplier == (handling.lutealInR0 ? 1.5 : 1))
            #expect(output.allowsStandaloneTrigger == !handling.lutealInR0)
            #expect(handling.calibrationExcludedLabels.contains(.luteal) == handling.lutealInR0)
        }
        #expect(MenstrualHandling.stratifiedR0.r0Labels == EngineParameters.AcuteRules.contextLabels)
        #expect(MenstrualHandling.stratifiedR0.calibrationExcludedLabels == EngineParameters.Runner.calibrationExcludedLabels)
    }

    @Test("锚定规则下回归 Fourier 读锚定相位：同一行、同一模型，旧规则（旋转）与锚定规则的 ln rMSSD 水平不同；没有模型时锚定规则每夜 F = 0")
    func anchoredFourierReadsCycle() throws {
        let fixture = MenstrualFixtures.cycles(days: 140)
        let tuning = MenstrualTuning(phaseRule: .anchoredCycle, handling: .stratifiedR0)
        let anchored = EngineRunner.replay(
            rows: fixture.rows, profile: MenstrualFixtures.female, seed: 21, calibrationSimulations: Self.simulations,
            cycle: fixture.model, menstrual: tuning
        )
        let withoutModel = EngineRunner.replay(
            rows: fixture.rows, profile: MenstrualFixtures.female, seed: 21, calibrationSimulations: Self.simulations,
            menstrual: tuning
        )
        let lastWith = try #require(anchored.outputs.last?.features[.lnRMSSD]?.level)
        let lastWithout = try #require(withoutModel.outputs.last?.features[.lnRMSSD]?.level)
        #expect(lastWith != lastWithout)
        // 没有模型：Fourier 系数的均值从头到尾停在先验中心 0（F = 0，只折扣不学）。
        let state = try #require(withoutModel.snapshot.filters[.lnRMSSD]?.dlm)
        #expect(Array(state.mean.suffix(4)) == [0, 0, 0, 0])
    }

    @Test("妊娠门控（读到了区间）：区间内睡眠 RHR 与 ln rMSSD 的长期层不评估；同一序列没有门控时第 214 天起的缓慢上升被报出（前提）")
    func pregnancyGateSkipsLongTerm() {
        let rows = SyntheticRows.rampingRHR(makeSyntheticRows(days: 300, seed: 7), from: 214, perDay: 0.1)
        let tuning = MenstrualTuning(phaseRule: .anchoredCycle, handling: .stratifiedR0)
        func findings(_ intervals: [ReproductiveStatusInterval]) -> [LongTermFinding] {
            let cycle = CycleModel(periodStarts: [], fallbackCycleLengthDays: 28, reproductiveStatus: .available(intervals))
            return EngineRunner.replay(
                rows: rows, profile: MenstrualFixtures.female, seed: 7, calibrationSimulations: Self.simulations,
                cycle: cycle, menstrual: tuning
            ).outputs.flatMap(\.longTermFindings)
        }
        let open = findings([])
        #expect(open.contains { $0.key == .sleepRHR }, "前提：没有门控时要报出睡眠 RHR 的上升")
        let pregnancy = ReproductiveStatusInterval(kind: .pregnancy, start: CycleModel.nightDate(of: rows[150]), end: nil)
        let gated = findings([pregnancy])
        #expect(!gated.contains { $0.key == .sleepRHR || $0.key == .lnRMSSD })
    }
}
