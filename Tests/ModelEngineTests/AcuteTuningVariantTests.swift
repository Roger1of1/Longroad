import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// A3 的各部件（阶段 7 Task 10，`AcuteTuning`）：Qn 干净窗与退回、下限、辅助通道、z 基 R1 判据、门变体、未确认 R1 补喂，
/// 以及变体下「逐日推进（每天编解码一次快照）= 全量重放」。
@Suite("AcuteTuning：A3 部件的规则（阶段 7 Task 10）")
struct AcuteTuningVariantTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    private var qnScale: BaselineScale { BaselineScale(source: AcuteTuning.qnCleanScale) }

    // MARK: - 刻度

    @Test("干净窗：t−67…t−7 全干净 → 四通道分母都是 Qn；RHR 的 z = (x − 15 夜中位) / Qn(干净窗的值)")
    func cleanWindowUsesQn() throws {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let t = 100
        let assessment = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard, scale: qnScale))
        #expect(assessment.qnChannels == Set(AcuteChannel.allCases))
        let legacy = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard))
        #expect(assessment.median == legacy.median)
        #expect(assessment.mad == legacy.mad)
        let clean = (33...93).compactMap { rows[$0].sleepRHR }
        let qn = try #require(QnScale.qn(clean))
        let median = try #require(legacy.median[.sleepRHR])
        let x = try #require(rows[t].sleepRHR)
        #expect(assessment.z[.sleepRHR] == (x - median) / qn)
    }

    @Test("干净窗：剔除标签、急性激活与校准夜；剩下 < 30 夜 → 退回 15 夜 MAD（与现行逐位相同）")
    func cleanWindowFallsBackToMAD() throws {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let t = 100
        let legacy = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard))
        let removed = 33...64   // 32 夜：61 − 32 = 29 < 30

        // 事后改标（EXOGENOUS 在基线剔除集里）。
        let overrides = Dictionary(uniqueKeysWithValues: removed.map { ($0, ContextLabel.exogenous) })
        // 对照是同一组改标下的现行 MAD（改标夜也不进皮温的 60 日趋势，皮温 z 本来就随改标变）。
        let relabelled = try #require(RobustBaseline.assess(rows: rows, at: t, labelOverrides: overrides, options: .standard, scale: qnScale))
        #expect(relabelled.qnChannels.isEmpty)
        #expect(relabelled.z == RobustBaseline.assess(rows: rows, at: t, labelOverrides: overrides, options: .standard)?.z)

        // 急性激活夜。
        let activeScale = BaselineScale(source: AcuteTuning.qnCleanScale, acuteActiveDays: Set(removed))
        let active = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard, scale: activeScale))
        #expect(active.qnChannels.isEmpty)
        #expect(active.z == legacy.z)

        // 校准夜（检测器不可用）。
        var calibrating = rows
        for day in removed {
            calibrating = calibrating.editing(day) { $0.isCalibrating = true }
        }
        let calibratingAssessment = try #require(
            RobustBaseline.assess(rows: calibrating, at: t, options: .standard, scale: qnScale)
        )
        #expect(calibratingAssessment.qnChannels.isEmpty)
        #expect(calibratingAssessment.z == RobustBaseline.assess(rows: calibrating, at: t, options: .standard)?.z)

        // 少剔一夜（31 个干净夜）就用 Qn。
        let fewer = Dictionary(uniqueKeysWithValues: (33...63).map { ($0, ContextLabel.exogenous) })
        let enough = try #require(RobustBaseline.assess(rows: rows, at: t, labelOverrides: fewer, options: .standard, scale: qnScale))
        #expect(enough.qnChannels.contains(.sleepRHR))
    }

    @Test("急性激活：黄夜与未撤销红夜的 7 夜进集合；被 R3 撤销的红不算")
    func acuteActiveDays() {
        let record = AcuteActivityRecord(yellowDays: [3, 4], redDays: [10, 30])
        let active = record.activeDays(relabels: [30: .transientImmune])
        #expect(active == Set([3, 4] + Array(10...16)))
    }

    @Test("下限：刻度低于下限时 z 用下限，并记进 floorBoundChannels；其余通道不变")
    func floorBinds() throws {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let t = 100
        let legacy = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard))
        let scale = BaselineScale(source: .mad15, floors: [.sleepRHR: 5])
        let floored = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard, scale: scale))
        let x = try #require(rows[t].sleepRHR)
        let median = try #require(legacy.median[.sleepRHR])
        #expect(floored.z[.sleepRHR] == (x - median) / 5)
        #expect(floored.floorBoundChannels == [.sleepRHR])
        for channel in [AcuteChannel.respiratoryRate, .skinTemp, .lnRMSSD] {
            #expect(floored.z[channel] == legacy.z[channel])
        }
        // 下限低于刻度：不生效。
        let loose = try #require(RobustBaseline.assess(
            rows: rows, at: t, options: .standard, scale: BaselineScale(source: .mad15, floors: [.sleepRHR: 0.01])
        ))
        #expect(loose.z == legacy.z)
        #expect(loose.floorBoundChannels.isEmpty)
    }

    @Test("Floors.resolved：男性皮温下限只对男性档案；女性皮温仍由 BaselineOptions 的 0.3 °C 管")
    func floorsResolveBySex() {
        let floors = AcuteTuning.Floors(sleepRHR: 1, respiratoryRate: 0.3, skinTempMale: 0.2, lnRMSSD: 0.05)
        #expect(floors.resolved(for: profile) == [.sleepRHR: 1, .respiratoryRate: 0.3, .skinTemp: 0.2, .lnRMSSD: 0.05])
        let female = UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        #expect(floors.resolved(for: female) == [.sleepRHR: 1, .respiratoryRate: 0.3, .lnRMSSD: 0.05])
    }

    @Test("辅助通道：SpO₂、REM 与四通道同一个 15 夜窗、同一刻度来源（这里 MAD），只在要了时才算")
    func auxiliaryChannels() throws {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let t = 100
        let none = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard))
        #expect(none.auxiliaryZ.isEmpty)
        let scale = BaselineScale(source: .mad15, auxiliary: Set(AuxiliaryChannel.allCases))
        let assessment = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard, scale: scale))
        let window = (79...93).compactMap { rows[$0].spo2 }
        let median = try #require(DeterministicStats.median(window))
        let mad = try #require(DeterministicStats.mad(window, center: median))
        let x = try #require(rows[t].spo2)
        #expect(assessment.auxiliaryMedian[.bloodOxygen] == median)
        #expect(assessment.auxiliaryZ[.bloodOxygen] == (x - median) / (EngineParameters.Baseline.madToSigma * mad))
        #expect(assessment.auxiliaryZ[.remMinutes] != nil)
        #expect(assessment.z == none.z)
    }

    // MARK: - R1 z 基判据

    @Test("z 基判据：SpO₂ 比前夜低 0.6 点但辅助 z > −1.5 → 不算变差；z ≤ −1.5 → 算；旧判据照旧算")
    func zBasedSleepWorsened() {
        let rows = makeSyntheticRows(days: 30, seed: 7)
        let previous = rows[20]
        let today = rows[21].editing { row in
            row.spo2 = previous.spo2.map { $0 - 0.6 }
            row.remTime = previous.remTime
            row.totalSleepTime = previous.totalSleepTime
        }
        func baseline(spo2Z: Double) -> BaselineAssessment {
            BaselineAssessment(
                z: [.sleepRHR: 3, .respiratoryRate: 0, .skinTemp: 0, .lnRMSSD: 0],
                median: [.sleepRHR: 52, .respiratoryRate: 14.5, .skinTemp: 33.2, .lnRMSSD: 4],
                mad: [.sleepRHR: 0.5, .respiratoryRate: 0.2, .skinTemp: 0.1, .lnRMSSD: 0.05],
                validNights: 15,
                auxiliaryZ: [.bloodOxygen: spo2Z, .remMinutes: 0],
                auxiliaryMedian: [.bloodOxygen: 96, .remMinutes: 5_400]
            )
        }
        func verdict(_ criteria: AcuteTuning.SleepWorsenedCriteria, spo2Z: Double) -> AcuteVerdict {
            var state = AcuteRuleState()
            return AcuteRuleEngine.step(
                &state, dayIndex: 21, baseline: baseline(spo2Z: spo2Z), row: today, previousRow: previous, sleepWorsened: criteria
            ).verdict
        }
        #expect(verdict(.fixedDeltas, spo2Z: -1.0) == .exogenousSingleNight)
        #expect(verdict(AcuteTuning.zBasedSleepWorsened, spo2Z: -1.0) == .none)
        #expect(verdict(AcuteTuning.zBasedSleepWorsened, spo2Z: -1.6) == .exogenousSingleNight)
    }

    // MARK: - 门变体

    @Test("门变体：窗里只有皮温 z ≥ 2、呼吸率都 < 1 → 门关；窗里有一夜 RR ≥ 1 → 开；RR ≥ 2 → 开")
    func gateVariantMemory() {
        let nights = EngineParameters.CUSUM.secondaryGateNights
        #expect(!SecondaryGateMemory(lastSkinElevatedDay: 10).isOpen(at: 10, nights: nights))
        #expect(!SecondaryGateMemory(lastSkinElevatedDay: 10, lastRespiratorySupportDay: 7).isOpen(at: 10, nights: nights))
        #expect(SecondaryGateMemory(lastSkinElevatedDay: 9, lastRespiratorySupportDay: 8).isOpen(at: 10, nights: nights))
        #expect(SecondaryGateMemory(lastRespiratoryElevatedDay: 8).isOpen(at: 10, nights: nights))
        #expect(!SecondaryGateMemory(lastRespiratoryElevatedDay: 7).isOpen(at: 10, nights: nights))
    }

    // MARK: - 未确认 R1 补喂

    @Test("feedLate：S ← max(0, S + z − k)，越阈记 alarmDay、否则清空；次夜 step 越阈即确认")
    func feedLateRecursion() {
        var state = CUSUMState(statistic: 2, threshold: 4, consecutiveMissing: 1, alarmDay: nil, positiveStreakDays: 3)
        UnivariateCUSUM.feedLate(&state, residual: 3, thresholdMultiplier: 1, dayIndex: 70)
        #expect(state.statistic == 4.5)
        #expect(state.alarmDay == 70)
        #expect(state.consecutiveMissing == 0)
        #expect(state.positiveStreakDays == 3)
        let step = UnivariateCUSUM.step(&state, residual: 1, thresholdMultiplier: 1, dayIndex: 71)
        #expect(step.statistic == 5)
        #expect(step.isConfirmedRed)

        var below = CUSUMState(statistic: 1, threshold: 4, consecutiveMissing: 1, alarmDay: 60)
        UnivariateCUSUM.feedLate(&below, residual: 3, thresholdMultiplier: 1.5, dayIndex: 70)
        #expect(below.statistic == 3.5)
        #expect(below.alarmDay == nil)
        // R0 倍数：3.5 < 4 × 1.5；非有限残差不补。
        UnivariateCUSUM.feedLate(&below, residual: .nan, thresholdMultiplier: 1, dayIndex: 71)
        #expect(below.statistic == 3.5)
    }

    /// 第 70 夜饮酒样（R1 判定）；`stayElevated` 时第 71 夜 RHR 仍高（R1b 不成立），呼吸率略低（门不开），
    /// 总睡眠与第 70 夜相同（夹具第 70→71 夜 TST 本来短 32 分，会让第 71 夜自己也判 R1）。
    private func r1Rows(stayElevated: Bool) -> [FeatureRow] {
        var rows = SyntheticRows.injectingDrinkingNight(makeSyntheticRows(days: 90, seed: 47), at: 70)
        if stayElevated {
            let tst = rows[70].totalSleepTime
            rows = rows.editing(71) { row in
                row.sleepRHR = 60
                row.respiratoryRate = row.respiratoryRate.map { $0 - 0.3 }
                row.totalSleepTime = tst
            }
        }
        return rows
    }

    @Test("R1 补喂：次夜未确认 → 次夜的统计量按两步递推 max(0, max(0, S + z₍t−1₎ − k) + z_t − k)")
    func unconfirmedR1IsFedLate() throws {
        let rows = r1Rows(stayElevated: true)
        let tuning = AcuteTuning(feedUnconfirmedR1: true)
        let on = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: tuning)
        let off = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: .legacy)
        #expect(on.outputs[70].acute == .exogenousSingleNight)
        #expect(on.outputs[71].acute != .exogenousSingleNight)
        #expect(on.outputs[71].labels.isDisjoint(with: [.exogenous]))
        #expect(on.outputs[70].cusumStatistic == on.outputs[69].cusumStatistic)   // 当夜按缺失
        let k = EngineParameters.CUSUM.k
        let s69 = on.outputs[69].cusumStatistic
        let z70 = try #require(on.outputs[70].baselineZ[.sleepRHR])
        let z71 = try #require(on.outputs[71].baselineZ[.sleepRHR])
        #expect(on.outputs[71].cusumStatistic == max(0, max(0, s69 + z70 - k) + z71 - k))
        #expect(off.outputs[71].cusumStatistic == max(0, off.outputs[69].cusumStatistic + z71 - k))
        #expect(on.outputs[71].cusumStatistic > off.outputs[71].cusumStatistic)
        #expect(on.snapshot.relabels[70] == nil)
    }

    @Test("R1 补喂：次夜确认（EXOGENOUS）→ 丢弃，全部输出与不补喂逐位相同")
    func confirmedR1IsDiscarded() {
        let rows = r1Rows(stayElevated: false)
        let on = EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: AcuteTuning(feedUnconfirmedR1: true)
        )
        let off = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: .legacy)
        #expect(on.snapshot.relabels[70] == .exogenous)
        #expect(on.outputs == off.outputs)
        #expect(on.snapshot.pendingR1Residual == nil)
    }

    // MARK: - 增量 = 全量

    /// A3 全开（计划 Task 10 的全部候选部件）：Qn 干净窗、四个下限、相邻对 φ、块自助、R1 补喂、z 基判据、皮温门。
    static let allComponents = AcuteTuning(
        scale: AcuteTuning.qnCleanScale,
        floors: AcuteTuning.Floors(sleepRHR: 1, respiratoryRate: 0.3, skinTempMale: 0.2, lnRMSSD: 0.05),
        phi: AcuteTuning.adjacentPairPhi,
        calibration: AcuteTuning.blockBootstrapCalibration,
        feedUnconfirmedR1: true,
        sleepWorsened: AcuteTuning.zBasedSleepWorsened,
        gate: AcuteTuning.skinNeedsRespiratoryGate
    )

    @Test("R1 补喂等新状态：逐日推进（每天编解码一次快照 = 检查点）与全量重放逐位相同；待补残差跨过检查点", arguments: [
        allComponents,
        AcuteTuning(scale: AcuteTuning.qnCleanScale, calibration: .empiricalVarianceAR1, feedUnconfirmedR1: true),
    ])
    func incrementalEqualsFull(tuning: AcuteTuning) throws {
        // 前 90 行与后 90 行各取一份夹具（后者是另一个种子的第 90–179 天：周期号与日期接得上）。
        var rows = r1Rows(stayElevated: true) + Array(makeSyntheticRows(days: 180, seed: 5).suffix(90))
        for day in 120...122 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = SyntheticRows.replacingWithMissing(rows, at: 140..<143)
        let full = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: tuning)

        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        var outputs: [DailyEngineOutput] = []
        var sawPending = false
        for t in rows.indices {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t, tuning: tuning))
            sawPending = sawPending || snapshot.pendingR1Residual != nil
            snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(snapshot))
        }
        #expect(sawPending)
        #expect(outputs == full.outputs)
        #expect(snapshot == full.snapshot)
        #expect(full.snapshot.acuteActivity != nil)
        #expect(full.snapshot.calibration != nil)
    }

    @Test("变体下快照记急性激活与门记忆，校准结果记方法；生产不写这些键")
    func variantSnapshotCarriesNewState() throws {
        let rows = r1Rows(stayElevated: true)
        let variant = EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: Self.allComponents
        )
        let json = try #require(String(data: JSONEncoder().encode(variant.snapshot), encoding: .utf8))
        #expect(json.contains("acuteActivity"))
        #expect(json.contains("gateMemory"))
        let calibration = try #require(variant.snapshot.calibration)
        #expect(calibration.bootstrapResidualCount != nil || calibration.marginalSD != nil)
    }
}

private extension FeatureRow {
    func editing(_ edit: (inout MutableRow) -> Void) -> FeatureRow {
        var mutable = MutableRow(self)
        edit(&mutable)
        return mutable.row
    }
}
