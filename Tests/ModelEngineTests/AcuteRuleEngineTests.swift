import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("急性层规则 R0–R4")
struct AcuteRuleEngineTests {

    // MARK: - 合成输入

    /// 基线固定：RHR 中位数 52 bpm、MAD 1.0。其余三通道只用 z，中位数 / MAD 仅为满足 BaselineAssessment 的键不变式。
    private static let rhrMedian = 52.0
    private static let rhrMAD = 1.0
    /// 1 个 z 对应的 bpm（规格 7.1：z = (x − median) / (1.4826 × MAD)）。
    private static let bpmPerZ = EngineParameters.Baseline.madToSigma * rhrMAD

    /// 一夜的合成输入。z 为 nil 表示该通道当夜缺观测（不进 baseline.z，原始字段也为 nil）。
    private struct Night: Sendable {
        var rhrZ: Double? = 0
        var rrZ: Double? = 0
        var tempZ: Double? = 0
        var hrvZ: Double? = 0
        var rem: TimeInterval? = 5_400        // 90 分钟
        var tst: TimeInterval? = 27_000       // 7.5 小时
        var spo2: Double? = 96
        var labels: Set<ContextLabel> = []
        var hasBaseline = true
        var sleepRHROverride: Double? = nil
        /// 整条通道没有基线（`median` / `mad` / `z` 都缺席）。与「z 为 nil」（有基线、当夜缺观测）是 R-8-8 区分的两种缺失。
        var channelsWithoutBaseline: Set<AcuteChannel> = []

        /// 由 z 反推的 sleepRHR：52 + z × 1.4826。z = 2 → 54.97（未到中位数 + 4）；z = 3 → 56.45（两条判据都到）。
        var sleepRHR: Double? {
            if let sleepRHROverride { return sleepRHROverride }
            return rhrZ.map { AcuteRuleEngineTests.rhrMedian + $0 * AcuteRuleEngineTests.bpmPerZ }
        }
    }

    private static let normal = Night()
    /// 感染 / 疫苗模式：RHR、呼吸率、皮温同向升高，HRV 下降。RHR 56.45 ≥ 56（中位数 + 4）且 z ≥ 2。
    private static let elevated = Night(rhrZ: 3, rrZ: 2.5, tempZ: 2.2, hrvZ: -2.5)
    /// 感染起病夜：RHR↑、HRV↓、REM 缩短 20 分钟——与饮酒夜唯一的区别是呼吸率已经升到 z = 2（皮温还没起来）。
    /// 规格 7.1「呼吸率：饮酒不升、感染必升」正是靠这一个通道把它从 R1 里挡出去。
    private static let infectionOnset = Night(rhrZ: 2.5, rrZ: 2.0, tempZ: 1.0, hrvZ: -2.0, rem: 4_200)
    /// 饮酒模式但睡眠结构未变：RHR 升（z 2.5 → 55.7 bpm，只到 z 判据）、HRV 略降、呼吸率与皮温正常。
    private static let drinkingCalm = Night(rhrZ: 2.5, rrZ: 0.3, tempZ: 0.2, hrvZ: -1.5)
    /// 饮酒模式：在 drinkingCalm 之上 REM 较正常夜缩短 20 分钟。
    private static let drinking = Night(rhrZ: 2.5, rrZ: 0.3, tempZ: 0.2, hrvZ: -1.5, rem: 4_200)
    /// 热夜模式：皮温升、RHR 升、呼吸率正常。
    private static let hot = Night(rhrZ: 2.3, rrZ: 0.4, tempZ: 2.5, hrvZ: -1.0)
    /// 尾巴夜：四通道 |z| = 1.5——不再算 RHR 升高（z < 2 且 54.2 < 56）、不成 R1（RR 与皮温都不 < 1.5）、
    /// 也没回到带内（1.5 > 2 / 1.4826 ≈ 1.349）。
    private static let tailing = Night(rhrZ: 1.5, rrZ: 1.5, tempZ: 1.5, hrvZ: -1.5)
    /// 只有 RHR 升高（z = 3）、次要通道全平静的夜：streak 照常累计，但永远凑不出次要通道。
    private static let rhrOnly = Night(rhrZ: 3)

    private func makeRow(day: Int, night: Night) -> FeatureRow {
        let cycleStart = Date(timeIntervalSince1970: TimeInterval(day) * 86_400)
        return FeatureRow(
            cycleID: CycleID("cycle-\(day)"),
            cycleStart: cycleStart,
            timezoneOffset: 0,
            labels: night.labels,
            lnRMSSD: night.hrvZ.map { 4.0 + $0 * 0.15 },
            sleepRHR: night.sleepRHR,
            spo2: night.spo2,
            skinTemp: night.tempZ.map { 33.5 + $0 * 0.15 },
            isCalibrating: false,
            isScored: true,
            totalSleepTime: night.tst,
            remTime: night.rem,
            slowWaveTime: 4_800,
            respiratoryRate: night.rrZ.map { 14.0 + $0 * 0.5 },
            sleepOnset: cycleStart,
            sleepEnd: cycleStart.addingTimeInterval(28_800),
            strain: 10,
            steps: nil,
            walkingSpeed: nil,
            vo2Max: nil,
            standHours: nil
        )
    }

    private func makeBaseline(_ night: Night) -> BaselineAssessment {
        var z: [AcuteChannel: Double] = [:]
        z[.sleepRHR] = night.rhrZ
        z[.respiratoryRate] = night.rrZ
        z[.skinTemp] = night.tempZ
        z[.lnRMSSD] = night.hrvZ
        // 中位数与 MAD 固定；引擎只用到 sleepRHR 的中位数做绝对值判据，其余通道的中位数只表示「该通道有基线」
        var median: [AcuteChannel: Double] = [.sleepRHR: Self.rhrMedian, .respiratoryRate: 14.0, .skinTemp: 33.5, .lnRMSSD: 4.0]
        var mad: [AcuteChannel: Double] = [.sleepRHR: Self.rhrMAD, .respiratoryRate: 0.35, .skinTemp: 0.1, .lnRMSSD: 0.15]
        for channel in night.channelsWithoutBaseline {
            z[channel] = nil
            median[channel] = nil
            mad[channel] = nil
        }
        return BaselineAssessment(z: z, median: median, mad: mad, validNights: 14)
    }

    /// 皮温通道整条缺席（无基线、当夜也无观测）的版本，R-8-8 用。
    private func withoutSkinTemp(_ night: Night) -> Night {
        var copy = night
        copy.tempZ = nil
        copy.channelsWithoutBaseline = [.skinTemp]
        return copy
    }

    private struct RunResult {
        var outputs: [AcuteStepOutput]
        /// 第 i 夜 step 之后的状态。
        var states: [AcuteRuleState]
        var state: AcuteRuleState { states[states.count - 1] }
    }

    /// 从第 startDay 夜起逐夜喂给引擎。第一夜的 previousRow 为 nil。
    private func run(_ nights: [Night], startDay: Int = 30) -> RunResult {
        var state = AcuteRuleState()
        var outputs: [AcuteStepOutput] = []
        var states: [AcuteRuleState] = []
        var previousRow: FeatureRow? = nil
        for (offset, night) in nights.enumerated() {
            let day = startDay + offset
            let row = makeRow(day: day, night: night)
            let output = AcuteRuleEngine.step(
                &state,
                dayIndex: day,
                baseline: night.hasBaseline ? makeBaseline(night) : nil,
                row: row,
                previousRow: previousRow
            )
            outputs.append(output)
            states.append(state)
            previousRow = row
        }
        return RunResult(outputs: outputs, states: states)
    }

    /// 模拟 Task 14 的合并：逐夜的 relabelDays 按键升序并入，后写覆盖先写。
    private func mergedRelabels(_ outputs: [AcuteStepOutput]) -> [Int: ContextLabel] {
        var merged: [Int: ContextLabel] = [:]
        for output in outputs {
            for day in output.relabelDays.keys.sorted() {
                merged[day] = output.relabelDays[day]
            }
        }
        return merged
    }

    // MARK: - 裁定值

    @Test("R-8-3 裁定值：REM 下降 ≥ 900 秒、总睡眠缩短 ≥ 1800 秒才算")
    func rulingConstants() {
        #expect(EngineParameters.AcuteRules.remReductionMinimum == 900)
        #expect(EngineParameters.AcuteRules.tstReductionMinimum == 1_800)
    }

    // MARK: - R0

    @Test("R0：带 TRAVEL / TRAINING / LATE / WEEKEND / LUTEAL 之一时阈值 ×1.5 且不许单独触发（LUTEAL 是阶段 3 Task 2 追加）",
          arguments: [ContextLabel.travel, .training, .late, .weekend, .luteal])
    func contextLabelRaisesThreshold(label: ContextLabel) throws {
        let out = try #require(run([Night(labels: [label])]).outputs.first)
        #expect(out.thresholdMultiplier == 1.5)
        #expect(out.allowsStandaloneTrigger == false)
    }

    @Test("R0：无标签或只有 EXOGENOUS / TRANSIENT_IMMUNE 时阈值 ×1.0 且允许单独触发")
    func nonContextLabelsDoNotRaiseThreshold() throws {
        let plain = try #require(run([Night()]).outputs.first)
        #expect(plain.thresholdMultiplier == 1.0)
        #expect(plain.allowsStandaloneTrigger == true)

        let engineLabelled = try #require(run([Night(labels: [.exogenous, .transientImmune])]).outputs.first)
        #expect(engineLabelled.thresholdMultiplier == 1.0)
        #expect(engineLabelled.allowsStandaloneTrigger == true)
    }

    @Test("同相位夜不足 10 时退回标准窗并 ×1.5 阈值：LUTEAL 夜的感染样偏离 thresholdMultiplier == 1.5、不置黄，但簇仍成立（R0 只压 verdict）")
    func lutealNightFallsBackToContextThreshold() throws {
        var luteal = Self.elevated
        luteal.labels = [.luteal]
        let result = run([Self.normal, luteal, luteal])
        #expect(result.outputs[1].thresholdMultiplier == 1.5)
        #expect(result.outputs[2].thresholdMultiplier == 1.5)
        #expect(result.outputs[2].allowsStandaloneTrigger == false)
        #expect(result.outputs[2].isYellow == false)
        #expect(result.outputs[2].verdict == .none)
        // 簇起点仍写（与 WEEKEND 同款：标签夜只是不置黄），CUSUM 那边靠 ×1.5 吸收
        #expect(result.state.candidateStreak == 2)
        #expect(result.state.clusterStartDay == 31)
    }

    // MARK: - 无基线

    @Test("无基线时判定 .none、不追加标签、不改标、不置黄，但 R0 仍按标签生效")
    func missingBaselineYieldsNone() throws {
        let out = try #require(run([Night(labels: [.travel], hasBaseline: false)]).outputs.first)
        #expect(out.verdict == .none)
        #expect(out.addedLabels.isEmpty)
        #expect(out.relabelDays.isEmpty)
        #expect(out.isYellow == false)
        #expect(out.thresholdMultiplier == 1.5)
        #expect(out.allowsStandaloneTrigger == false)
    }

    @Test("无基线的夜打断 R2 的 streak，且忘掉旧 streak 的次要通道：之后两夜只有 RHR 升高不成候选")
    func missingBaselineBreaksStreak() {
        let result = run([Self.elevated, Night(hasBaseline: false), Self.rhrOnly, Self.rhrOnly])
        let expected: [AcuteVerdict] = [.none, .none, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[1].candidateStreak == 0)
        #expect(result.states[1].lastSecondaryDay == nil)
        #expect(result.state.candidateStreak == 2)
        #expect(result.state.lastSecondaryDay == nil)
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("无基线的夜之后重新同升两夜，从头累计成候选")
    func streakRestartsAfterMissingBaseline() {
        let result = run([Self.elevated, Night(hasBaseline: false), Self.elevated, Self.elevated])
        let expected: [AcuteVerdict] = [.none, .none, .none, .illnessCandidate]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.state.candidateStreak == 2)
        #expect(result.state.clusterStartDay == 32)
    }

    @Test("确认夜无基线：前一夜的待定外源作废，不改标")
    func missingBaselineVoidsPendingWithoutRelabel() {
        let result = run([Self.normal, Self.drinking, Night(hasBaseline: false)])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[1].pendingExogenous == 31)
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.state.pendingExogenous == nil)
    }

    // MARK: - R1

    @Test("剧本·饮酒夜：单夜 RHR↑、RR 正常、REM 缩短，次夜回落 → 前夜改标 EXOGENOUS")
    func drinkingNightIsRelabelledExogenous() {
        let result = run([Self.normal, Self.drinking, Self.normal])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.map(\.isYellow) == [false, false, false])
        // 判定当夜：不打标签、不改标，只把待定记进状态（临时 EXOGENOUS 掩码由 Task 14 按 verdict 做，R-8-4）
        #expect(result.outputs[1].addedLabels.isEmpty)
        #expect(result.outputs[1].relabelDays.isEmpty)
        #expect(result.states[1].pendingExogenous == 31)
        // 次夜确认：给前一夜（第 31 夜）改标，当夜自己不打
        #expect(result.outputs[2].relabelDays == [31: .exogenous])
        #expect(result.outputs[2].addedLabels.isEmpty)
        #expect(mergedRelabels(result.outputs) == [31: .exogenous])
        #expect(result.state.pendingExogenous == nil)
        #expect(result.state.candidateStreak == 0)
    }

    @Test("R1 需要主通道恶化：RHR_z 1.0、rMSSD_z −1.0 即使 REM 缩短 20 分钟也不判外源")
    func exogenousNeedsPrimaryChannel() {
        let calmPrimary = Night(rhrZ: 1.0, rrZ: 0.3, tempZ: 0.2, hrvZ: -1.0, rem: 4_200)
        let result = run([Self.normal, calmPrimary])
        #expect(result.outputs[1].verdict == .none)
        #expect(result.state.pendingExogenous == nil)
    }

    @Test("R1 需要 REM 缩短 / 总睡眠缩短 / SpO2 下降之一，三者都不变则不判外源")
    func exogenousRequiresSleepWorsening() {
        let result = run([Self.normal, Self.drinkingCalm])
        #expect(result.outputs[1].verdict == .none)
        #expect(result.state.pendingExogenous == nil)
    }

    @Test("R1 的 REM 缩短要 ≥15 分钟：14 分钟不算，15 分钟算")
    func remReductionThreshold() {
        var fourteen = Self.drinkingCalm
        fourteen.rem = 5_400 - 14 * 60
        #expect(run([Self.normal, fourteen]).outputs[1].verdict == .none)

        var fifteen = Self.drinkingCalm
        fifteen.rem = 5_400 - 15 * 60
        #expect(run([Self.normal, fifteen]).outputs[1].verdict == .exogenousSingleNight)
    }

    @Test("R1 的总睡眠缩短要 ≥30 分钟：29 分钟不算，30 分钟算")
    func tstReductionThreshold() {
        var twentyNine = Self.drinkingCalm
        twentyNine.tst = 27_000 - 29 * 60
        #expect(run([Self.normal, twentyNine]).outputs[1].verdict == .none)

        var thirty = Self.drinkingCalm
        thirty.tst = 27_000 - 30 * 60
        #expect(run([Self.normal, thirty]).outputs[1].verdict == .exogenousSingleNight)
    }

    @Test("R1 的 SpO2 下降要 ≥0.5 点：0.4 不算，0.5 算")
    func spo2DropThreshold() {
        var small = Self.drinkingCalm
        small.spo2 = 95.6
        #expect(run([Self.normal, small]).outputs[1].verdict == .none)

        var enough = Self.drinkingCalm
        enough.spo2 = 95.5
        #expect(run([Self.normal, enough]).outputs[1].verdict == .exogenousSingleNight)
    }

    @Test("R1 需要前一夜可比：第一夜、或前一夜是缺失占位行时都不成立")
    func exogenousNeedsComparablePreviousRow() {
        let first = run([Self.drinking])
        #expect(first.outputs[0].verdict == .none)
        #expect(first.state.pendingExogenous == nil)

        // 前一夜是 FeatureRow.missing 占位：睡眠字段全 nil，无从比较
        var state = AcuteRuleState()
        let placeholder = FeatureRow.missing(
            cycleID: CycleID("cycle-30"),
            cycleStart: Date(timeIntervalSince1970: 30 * 86_400),
            timezoneOffset: 0
        )
        let out = AcuteRuleEngine.step(
            &state,
            dayIndex: 31,
            baseline: makeBaseline(Self.drinking),
            row: makeRow(day: 31, night: Self.drinking),
            previousRow: placeholder
        )
        #expect(out.verdict == .none)
        #expect(state.pendingExogenous == nil)
    }

    @Test("R1 确认用严格小于：次夜 RHR 恰为中位数 + 2 不确认，低 0.1 bpm 即确认")
    func exogenousConfirmationIsStrict() {
        let atMargin = Night(sleepRHROverride: Self.rhrMedian + 2.0)
        let notConfirmed = run([Self.normal, Self.drinking, atMargin])
        #expect(notConfirmed.outputs[2].relabelDays.isEmpty)
        #expect(notConfirmed.state.pendingExogenous == nil)

        let justBelow = Night(sleepRHROverride: Self.rhrMedian + 1.9)
        let confirmed = run([Self.normal, Self.drinking, justBelow])
        #expect(confirmed.outputs[2].relabelDays == [31: .exogenous])
    }

    @Test("R1 次夜 RHR 未回落则不改标，待定清除")
    func exogenousNotConfirmedWhenRHRStaysHigh() {
        // 第三夜 RHR 仍高但睡眠结构不再变差（REM 与前夜相同），不会再次进入 R1
        var stillHigh = Self.drinkingCalm
        stillHigh.rem = 4_200
        let result = run([Self.normal, Self.drinking, stillHigh])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.state.pendingExogenous == nil)
    }

    @Test("R1 待定只对紧接的下一夜有效：隔一夜再回落不改标")
    func pendingExogenousExpiresAfterOneNight() {
        // 第 32 夜 RHR 仍高（待定作废），第 33 夜回落——那时已没有待定可确认
        var stillHigh = Self.drinkingCalm
        stillHigh.rem = 4_200
        let result = run([Self.normal, Self.drinking, stillHigh, Self.normal])
        #expect(result.outputs.allSatisfy { $0.relabelDays.isEmpty })
        #expect(result.states[2].pendingExogenous == nil)
        #expect(result.state.pendingExogenous == nil)
    }

    @Test("R1 被 RR z ≥ 1.5 或皮温 z ≥ 1.5 否决")
    func exogenousVetoedByRespiratoryOrSkinTemp() {
        var breathing = Self.drinking
        breathing.rrZ = 1.5
        #expect(run([Self.normal, breathing]).outputs[1].verdict == .none)

        var warm = Self.drinking
        warm.tempZ = 1.5
        #expect(run([Self.normal, warm]).outputs[1].verdict == .none)
    }

    @Test("R1 可由 rMSSD z ≤ −2 单独驱动；RHR 正常时 streak 不累计")
    func exogenousDrivenByHRVOnly() {
        let hrvOnly = Night(rhrZ: 0.5, rrZ: 0.3, tempZ: 0.2, hrvZ: -2.0, rem: 4_200)
        let result = run([Self.normal, hrvOnly, Self.normal])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[2].relabelDays == [31: .exogenous])
        #expect(result.states[1].candidateStreak == 0)
    }

    @Test("REM 显著减少而 RR 与皮温均正常的夜退回 R1，不成候选；下一夜 RR 再升则成候选")
    func remDropWithCalmSecondariesFallsBackToR1() {
        let rhrAndRR = Night(rhrZ: 3, rrZ: 2.5, tempZ: 0.3, hrvZ: -1.0)
        let remDrop = Night(rhrZ: 3, rrZ: 0.3, tempZ: 0.2, hrvZ: -1.0, rem: 4_200)
        let result = run([rhrAndRR, remDrop, rhrAndRR])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .illnessCandidate]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[1].isYellow == false)
        // 第 31 夜的待定没有被确认（第 32 夜 RHR 仍高），不得改标
        #expect(result.outputs[2].relabelDays.isEmpty)
        // 簇起点是 streak 第一夜，含退回 R1 的那一夜
        #expect(result.state.clusterStartDay == 30)
        #expect(result.state.candidateStreak == 3)
    }

    @Test("连续两夜 R1：第一夜因次夜 RHR 仍高不获确认，只有最后一夜在回落后改标")
    func consecutiveExogenousNightsOnlyLastIsConfirmed() {
        var secondDrinking = Self.drinking
        secondDrinking.rem = 3_000   // 较前一夜再缩短 20 分钟
        let result = run([Self.normal, Self.drinking, secondDrinking, Self.normal])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .exogenousSingleNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.states[2].pendingExogenous == 32)
        #expect(result.outputs[3].relabelDays == [32: .exogenous])
        #expect(mergedRelabels(result.outputs) == [32: .exogenous])
    }

    // MARK: - R2 / R3

    @Test("剧本·疫苗簇（两夜反应）：同升 2 夜成候选，簇第 3 夜全部回带 → 簇起点..<当夜 改标 TRANSIENT_IMMUNE，回带夜不标")
    func vaccineClusterIsRevokedOnNightThree() {
        let result = run([Self.elevated, Self.elevated, Self.normal])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.map(\.isYellow) == [false, true, false])
        #expect(result.states[1].clusterStartDay == 30)
        #expect(result.outputs[1].relabelDays.isEmpty)
        // 簇第 3 夜（偏移 2）四通道回带：改标 30..<32，回带的第 32 夜自己不标（R-8-2）
        #expect(result.outputs[2].relabelDays == [30: .transientImmune, 31: .transientImmune])
        #expect(result.outputs[2].relabelDays[32] == nil)
        #expect(result.outputs[2].addedLabels.isEmpty)
        #expect(mergedRelabels(result.outputs) == [30: .transientImmune, 31: .transientImmune])
        #expect(result.state.clusterStartDay == nil)
        #expect(result.state.candidateStreak == 0)
    }

    @Test("剧本·疫苗簇（三夜反应）：同升 2 夜 + 尾巴夜，簇第 4 夜全部回带 → 改标 30..<33，尾巴夜在内、回带夜不标")
    func vaccineClusterIsRevokedOnNightFour() {
        let result = run([Self.elevated, Self.elevated, Self.tailing, Self.normal])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.map(\.isYellow) == [false, true, false, false])
        #expect(result.states[1].clusterStartDay == 30)
        // 簇第 3 夜（偏移 2）在窗口内但 |z| = 1.5 没回带，不撤销，起点保留
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.states[2].clusterStartDay == 30)
        // 簇第 4 夜（偏移 3）四通道回带：改标 30..<33，回带的第 33 夜自己不标（R-8-2）
        #expect(result.outputs[3].relabelDays == [30: .transientImmune, 31: .transientImmune, 32: .transientImmune])
        #expect(result.outputs[3].relabelDays[33] == nil)
        #expect(result.outputs[3].addedLabels.isEmpty)
        #expect(mergedRelabels(result.outputs) == [30: .transientImmune, 31: .transientImmune, 32: .transientImmune])
        #expect(result.state.clusterStartDay == nil)
        #expect(result.state.candidateStreak == 0)
    }

    @Test("R3 的「回带」用 |z| < 2/1.4826：|z| = 1.5 的夜不算回带（簇第 3 夜不撤销），第 4 夜回带才撤销")
    func revocationUsesTypicalRangeScale() {
        let result = run([Self.elevated, Self.elevated, Self.tailing, Self.normal])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.states[2].clusterStartDay == 30)
        #expect(result.outputs[3].relabelDays == [
            30: .transientImmune, 31: .transientImmune, 32: .transientImmune,
        ])
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("R3 的带内是双侧的：HRV z −1.5 未回带则簇第 3 夜不撤销，第 4 夜全部回带才撤销")
    func revocationIsTwoSided() {
        let hrvStillLow = Night(hrvZ: -1.5)
        let result = run([Self.elevated, Self.elevated, hrvStillLow, Self.normal])
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.states[2].clusterStartDay == 30)
        #expect(result.outputs[3].relabelDays == [
            30: .transientImmune, 31: .transientImmune, 32: .transientImmune,
        ])
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("R3 要求四个通道都有观测：簇第 3 夜缺皮温不撤销，第 4 夜齐全回带才撤销")
    func revocationNeedsAllChannels() {
        let missingTemp = Night(tempZ: nil)
        let result = run([Self.elevated, Self.elevated, missingTemp, Self.normal])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.states[2].clusterStartDay == 30)
        #expect(result.outputs[3].relabelDays == [
            30: .transientImmune, 31: .transientImmune, 32: .transientImmune,
        ])
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("R3 窗口（簇第 3–4 夜）过后簇起点作废，簇第 5 夜回带不改标；新簇重新记起点")
    func revocationWindowExpires() {
        let result = run([
            Self.elevated, Self.elevated, Self.tailing, Self.tailing, Self.normal,
            Self.elevated, Self.elevated,
        ])
        let expected: [AcuteVerdict] = [
            .none, .illnessCandidate, .none, .none, .none,
            .none, .illnessCandidate,
        ]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(mergedRelabels(result.outputs).isEmpty)
        // 簇第 4 夜（第 33 夜）仍未回带、起点保留；第 34 夜是簇第 5 夜，超窗，起点在 step 开头被清掉
        #expect(result.states[3].clusterStartDay == 30)
        #expect(result.states[4].clusterStartDay == nil)
        #expect(result.state.clusterStartDay == 35)
    }

    @Test("剧本·感染簇：起病夜只靠呼吸率与饮酒夜区分；同升 6 夜候选不撤销；之后回带已过第 3–4 夜窗口，仍不改标")
    func infectionClusterIsNeverRevoked() {
        // 首夜正常，让起病夜的 REM 缩短有前一夜可比——否则 R1 在「睡眠变差」那一项就已不成立，呼吸率判据没有机会起作用
        let result = run([
            Self.normal,
            Self.infectionOnset, Self.elevated, Self.elevated, Self.elevated, Self.elevated, Self.elevated,
            Self.normal, Self.normal,
        ])
        let expected: [AcuteVerdict] = [
            .none,
            .none, .illnessCandidate, .illnessCandidate, .illnessCandidate, .illnessCandidate, .illnessCandidate,
            .none, .none,
        ]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.map(\.isYellow) == [false, false, true, true, true, true, true, false, false])
        // 起病夜（第 31 夜）REM 缩短 20 分钟、RHR↑、皮温正常，只差呼吸率 z = 2 就是饮酒夜——它没进 R1、没留下待定，
        // 而是作为 streak 第一夜进了 R2，呼吸率同时记为次要通道
        #expect(result.states[1].pendingExogenous == nil)
        #expect(result.states[1].candidateStreak == 1)
        #expect(result.states[1].lastSecondaryDay == 31)
        #expect(result.outputs.allSatisfy { $0.relabelDays.isEmpty })
        #expect(result.outputs.allSatisfy { $0.addedLabels.isEmpty })
        #expect(mergedRelabels(result.outputs).isEmpty)
        // 簇起点 = 起病夜；簇第 5、6 夜在 step 开头过期后又被当夜的 R2 重新写回同一起点
        #expect(result.states[2].clusterStartDay == 31)
        #expect(result.states[6].clusterStartDay == 31)
        #expect(result.state.clusterStartDay == nil)
        #expect(result.state.candidateStreak == 0)
    }

    @Test("R2 也可由 RHR ≥ 中位数 + 4 bpm 触发（z 未到 2）；差 0.1 bpm 不触发")
    func candidateViaAbsoluteRHRMargin() {
        // z = 1.5 对应 52 + 1.5 × 1.4826 ≈ 54.2，未到 z 判据；绝对值 56.0 ≥ 52 + 4
        let atMargin = Night(rhrZ: 1.5, rrZ: 2.5, sleepRHROverride: 56.0)
        let fires = run([atMargin, atMargin])
        let expectedFires: [AcuteVerdict] = [.none, .illnessCandidate]
        #expect(fires.outputs.map(\.verdict) == expectedFires)

        let belowMargin = Night(rhrZ: 1.5, rrZ: 2.5, sleepRHROverride: 55.9)
        let silent = run([belowMargin, belowMargin])
        let expectedSilent: [AcuteVerdict] = [.none, .none]
        #expect(silent.outputs.map(\.verdict) == expectedSilent)
        #expect(silent.state.candidateStreak == 0)
    }

    @Test("z 阈值取等：RHR_z / RR_z / 皮温_z 恰为 2.0 即成立，1.99 不成立")
    func zTriggersAreInclusive() {
        // rhrZ 2.0 → sleepRHR 54.97 < 56，走的是 z 判据而非绝对值判据
        let atTwo = Night(rhrZ: 2.0, rrZ: 2.0, tempZ: 0.5)
        let fires = run([atTwo, atTwo])
        #expect(fires.outputs[1].verdict == .illnessCandidate)
        #expect(fires.states[0].lastSecondaryDay == 30)

        let justBelow = Night(rhrZ: 1.99, rrZ: 1.99, tempZ: 0.5)
        let silent = run([justBelow, justBelow])
        #expect(silent.outputs.map(\.verdict) == [.none, .none])
        #expect(silent.state.candidateStreak == 0)

        let hotAtTwo = Night(rhrZ: 2.0, rrZ: 0.4, tempZ: 2.0, hrvZ: -1.0)
        #expect(run([hotAtTwo]).outputs[0].verdict == .hotNight)
    }

    @Test("R2 需要 RR 或皮温至少一夜同向：只有 RHR 连续升高不成候选，但 streak 照常累计")
    func candidateNeedsSecondaryChannel() {
        let result = run([Self.rhrOnly, Self.rhrOnly, Self.rhrOnly])
        let expected: [AcuteVerdict] = [.none, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.allSatisfy { $0.isYellow == false })
        #expect(result.state.candidateStreak == 3)
        #expect(result.state.lastSecondaryDay == nil)
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("R2 的次要通道可来自 streak 内更早一夜")
    func secondaryChannelCarriesWithinStreak() {
        // 第 30 夜皮温 z 2.1 但 RR z 1.2 ≥ 1，不是热夜；第 31 夜只有 RHR 升高
        let warmFirst = Night(rhrZ: 3, rrZ: 1.2, tempZ: 2.1)
        let rhrOnly = Night(rhrZ: 3, rrZ: 0.5, tempZ: 1.0)
        let result = run([warmFirst, rhrOnly])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.state.lastSecondaryDay == 30)
        #expect(result.state.clusterStartDay == 30)
    }

    @Test("RHR 回落一夜即打断 streak，之前的次要通道记录不再作数")
    func normalNightBreaksStreakAndForgetsSecondary() {
        let result = run([Self.elevated, Self.normal, Self.rhrOnly, Self.rhrOnly])
        let expected: [AcuteVerdict] = [.none, .none, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[1].candidateStreak == 0)
        #expect(result.states[1].lastSecondaryDay == nil)
        #expect(result.state.candidateStreak == 2)
        #expect(result.state.lastSecondaryDay == nil)
    }

    @Test("带上下文标签的夜 streak 累计但不置黄；次夜无标签即成候选，簇起点含标签夜")
    func contextLabelBlocksYellowButKeepsStreak() {
        var weekend = Self.elevated
        weekend.labels = [.weekend]
        let result = run([Self.elevated, weekend, Self.elevated])
        let expected: [AcuteVerdict] = [.none, .none, .illnessCandidate]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[1].isYellow == false)
        #expect(result.outputs[1].allowsStandaloneTrigger == false)
        #expect(result.states[1].candidateStreak == 2)
        // R0 只压 verdict / isYellow，簇起点照写（风险闸修正 1）——否则 R3 看不见被压住的簇
        #expect(result.states[1].clusterStartDay == 30)
        #expect(result.outputs[2].isYellow == true)
        #expect(result.state.candidateStreak == 3)
        #expect(result.state.clusterStartDay == 30)
    }

    @Test("簇内的饮酒模式夜不退回 R1（R-8-9）：候选已成立后 RR 回落 + REM 缩短仍是候选，第 4 夜回带撤销整簇")
    func drinkingPatternInsideClusterStaysCandidate() {
        // 第 32 夜若退回 R1 会留下待定、第 33 夜确认成 EXOGENOUS 再被 R3 同键覆盖（契约 4.5）；
        // R-8-9 之下第 32 夜根本不进 R1，4.5 的同键覆盖场景不可达，R3 单独改标 30..<33。
        let result = run([Self.elevated, Self.elevated, Self.drinking, Self.normal])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .illnessCandidate, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[2].pendingExogenous == nil)
        #expect(result.states[2].clusterStartDay == 30)
        #expect(result.outputs[3].relabelDays == [30: .transientImmune, 31: .transientImmune, 32: .transientImmune])
        #expect(mergedRelabels(result.outputs) == [30: .transientImmune, 31: .transientImmune, 32: .transientImmune])
        #expect(result.state.pendingExogenous == nil)
        #expect(result.state.clusterStartDay == nil)
    }

    // MARK: - 风险闸修正（2026-09-18）

    @Test("簇起点不受 R0 压制：跨周末的疫苗簇（第 2、3 夜带 WEEKEND）第 4 夜回带仍撤销 30..<33")
    func clusterStartSurvivesContextLabels() {
        var weekend = Self.elevated
        weekend.labels = [.weekend]
        let result = run([Self.elevated, weekend, weekend, Self.normal])
        let expected: [AcuteVerdict] = [.none, .none, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.allSatisfy { $0.isYellow == false })
        #expect(result.states[1].clusterStartDay == 30)
        #expect(result.states[2].clusterStartDay == 30)
        #expect(result.outputs[3].relabelDays == [30: .transientImmune, 31: .transientImmune, 32: .transientImmune])
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("R3 不在 RHR 仍升高的夜撤销：MAD 大到 +4.5 bpm 只有 z 1.21 时绝对值判据与带内判据重叠，候选夜不得自撤")
    func revocationRequiresRHRNotElevated() {
        // MAD 2.5 bpm：+4.5 bpm 对应 z = 4.5 / (1.4826 × 2.5) ≈ 1.21 < 1.349，但 56.5 ≥ 52 + 4 仍算 RHR↑。
        // 引擎只读 z 与中位数，夹具直接给 z 与绝对值。
        let onset = Night(rhrZ: 1.21, rrZ: 2.5, sleepRHROverride: 56.5)
        let stillHigh = Night(rhrZ: 1.21, rrZ: 0.5, sleepRHROverride: 56.5)
        let result = run([onset, onset, stillHigh, stillHigh])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .illnessCandidate, .illnessCandidate]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.map(\.isYellow) == [false, true, true, true])
        #expect(result.outputs[2].relabelDays.isEmpty)
        #expect(result.outputs[3].relabelDays.isEmpty)
        #expect(result.states[2].clusterStartDay == 30)
        #expect(result.states[3].clusterStartDay == 30)
    }

    @Test("R-8-8：皮温通道无基线时 R1 跳过皮温上限——皮温全程缺席的饮酒序列进 R1 并在次夜改标 EXOGENOUS")
    func exogenousSkipsChannelWithoutBaseline() {
        let result = run([withoutSkinTemp(Self.normal), withoutSkinTemp(Self.drinking), withoutSkinTemp(Self.normal)])
        let expected: [AcuteVerdict] = [.none, .exogenousSingleNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[1].pendingExogenous == 31)
        #expect(result.outputs[2].relabelDays == [31: .exogenous])
    }

    @Test("R-8-8：皮温通道无基线时 R3 跳过皮温带内判定——皮温全程缺席的疫苗序列簇第 3 夜正常撤销")
    func revocationSkipsChannelWithoutBaseline() {
        let result = run([withoutSkinTemp(Self.elevated), withoutSkinTemp(Self.elevated), withoutSkinTemp(Self.normal)])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs[2].relabelDays == [30: .transientImmune, 31: .transientImmune])
        #expect(result.state.clusterStartDay == nil)
    }

    @Test("R-8-8 对照：皮温有基线但当夜缺观测，R1 的皮温上限仍视为不成立（R3 侧由 revocationNeedsAllChannels 钉住）")
    func intermittentlyMissingChannelStaysNegative() {
        var drinkingNoTemp = Self.drinking
        drinkingNoTemp.tempZ = nil
        let result = run([Self.normal, drinkingNoTemp])
        #expect(result.outputs[1].verdict == .none)
        #expect(result.state.pendingExogenous == nil)
    }

    @Test("R-8-9：候选已成立（streak ≥ 2 且已有次要通道）后，中途一夜 RR 回落 + REM 缩短不退回 R1，仍是候选")
    func establishedCandidateIsNotStolenByR1() {
        let onset = Night(rhrZ: 2.5, rrZ: 2.5, tempZ: 1.0, hrvZ: -2.0)
        let dip = Night(rhrZ: 2.5, rrZ: 1.2, tempZ: 1.0, hrvZ: -2.0, rem: 4_200)
        let result = run([onset, onset, dip, onset, onset])
        let expected: [AcuteVerdict] = [
            .none, .illnessCandidate, .illnessCandidate, .illnessCandidate, .illnessCandidate,
        ]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[2].pendingExogenous == nil)
        #expect(result.outputs.allSatisfy { $0.relabelDays.isEmpty })
        #expect(result.state.candidateStreak == 5)
        #expect(result.state.clusterStartDay == 30)
    }

    @Test("R-8-9 只看进入当夜时的状态：streak 第 2 夜（候选尚未成立）的 REM 缩短仍退回 R1")
    func unestablishedStreakStillFallsBackToR1() {
        let onset = Night(rhrZ: 2.5, rrZ: 2.5, tempZ: 1.0, hrvZ: -2.0)
        let dip = Night(rhrZ: 2.5, rrZ: 1.2, tempZ: 1.0, hrvZ: -2.0, rem: 4_200)
        let result = run([onset, dip])
        #expect(result.outputs[1].verdict == .exogenousSingleNight)
        #expect(result.state.pendingExogenous == 31)
        #expect(result.state.candidateStreak == 2)
    }

    // MARK: - R4

    @Test("剧本·热夜：皮温↑ RHR↑ RR 正常 → hotNight，连续两夜也不进 R2")
    func hotNightDoesNotEnterR2() {
        let result = run([Self.hot, Self.hot])
        let expected: [AcuteVerdict] = [.hotNight, .hotNight]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.outputs.allSatisfy { $0.isYellow == false })
        #expect(result.outputs.allSatisfy { $0.addedLabels.isEmpty })
        #expect(mergedRelabels(result.outputs).isEmpty)
        #expect(result.state.candidateStreak == 0)
        #expect(result.state.lastSecondaryDay == nil)
        #expect(result.state.clusterStartDay == nil)
        #expect(result.state.pendingExogenous == nil)
    }

    @Test("夹在两个夜之间的热夜打断 streak 并忘掉次要通道：之后两夜只有 RHR 升高不成候选")
    func hotNightBreaksStreak() {
        let result = run([Self.elevated, Self.hot, Self.rhrOnly, Self.rhrOnly])
        let expected: [AcuteVerdict] = [.none, .hotNight, .none, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.states[1].candidateStreak == 0)
        #expect(result.states[1].lastSecondaryDay == nil)
        #expect(result.state.candidateStreak == 2)
        #expect(result.state.lastSecondaryDay == nil)
    }

    @Test("热夜之后重新同升，从热夜次日起从头累计")
    func streakRestartsAfterHotNight() {
        let result = run([Self.elevated, Self.hot, Self.elevated])
        let expected: [AcuteVerdict] = [.none, .hotNight, .none]
        #expect(result.outputs.map(\.verdict) == expected)
        #expect(result.state.candidateStreak == 1)
        #expect(result.state.lastSecondaryDay == 32)
    }

    @Test("热夜也可由 HRV 下降单独驱动")
    func hotNightDrivenByHRV() {
        let night = Night(rhrZ: 0.5, rrZ: 0.2, tempZ: 2.2, hrvZ: -2.3)
        #expect(run([night]).outputs[0].verdict == .hotNight)
    }

    @Test("皮温↑ RR 正常但 RHR / HRV 都正常不是热夜：既不清 streak，也不记次要通道")
    func warmNightWithoutPrimaryIsNotHot() {
        let warmOnly = Night(rhrZ: 0.5, rrZ: 0.2, tempZ: 2.2, hrvZ: -1.0)
        let alone = run([warmOnly])
        #expect(alone.outputs[0].verdict == .none)
        #expect(alone.state.candidateStreak == 0)
        #expect(alone.state.lastSecondaryDay == nil)

        let afterElevated = run([Self.elevated, warmOnly])
        #expect(afterElevated.outputs[1].verdict == .none)
        #expect(afterElevated.states[1].candidateStreak == 0)
    }

    @Test("R4 的「RHR↑」与 R2 同判据：z 1.8 但 RHR = 中位数 + 5 bpm 的过热夜是热夜，不给 streak 计夜")
    func hotNightUsesAbsoluteRHRMargin() {
        let hotByMargin = Night(rhrZ: 1.8, rrZ: 0.3, tempZ: 2.5, sleepRHROverride: 57.0)
        let result = run([hotByMargin])
        #expect(result.outputs[0].verdict == .hotNight)
        #expect(result.state.candidateStreak == 0)
        #expect(result.state.lastSecondaryDay == nil)

        // 同一夜去掉绝对值判据（z 1.8 → 54.67 bpm）：RHR 不算升高，不是热夜也不进 streak
        let warmNotElevated = Night(rhrZ: 1.8, rrZ: 0.3, tempZ: 2.5)
        let silent = run([warmNotElevated])
        #expect(silent.outputs[0].verdict == .none)
        #expect(silent.state.candidateStreak == 0)
        #expect(silent.state.lastSecondaryDay == nil)
    }

    @Test("RR z ≥ 1 时不算热夜，皮温计入 R2 次要通道，第二夜成候选")
    func respiratoryAtOneIsNotHotNight() {
        var breathing = Self.hot
        breathing.rrZ = 1.0
        let result = run([breathing, breathing])
        let expected: [AcuteVerdict] = [.none, .illnessCandidate]
        #expect(result.outputs.map(\.verdict) == expected)
    }

    @Test("缺观测通道视为条件不成立：RR 缺失既不成 R1 也不成热夜；RHR 缺失不累计 streak")
    func missingChannelsAreNegativeEvidence() {
        var drinkingNoRR = Self.drinking
        drinkingNoRR.rrZ = nil
        let r1 = run([Self.normal, drinkingNoRR])
        #expect(r1.outputs[1].verdict == .none)
        #expect(r1.state.pendingExogenous == nil)

        var hotNoRR = Self.hot
        hotNoRR.rrZ = nil
        let r4 = run([hotNoRR])
        #expect(r4.outputs[0].verdict == .none)
        // RHR z 2.3 仍算升高、皮温 z 2.5 记为次要通道：不是热夜就照 R2 累计
        #expect(r4.state.candidateStreak == 1)
        #expect(r4.state.lastSecondaryDay == 30)

        let noRHR = Night(rhrZ: nil, rrZ: 2.5, tempZ: 2.2, hrvZ: -2.5)
        let r2 = run([noRHR, noRHR])
        let expected: [AcuteVerdict] = [.none, .none]
        #expect(r2.outputs.map(\.verdict) == expected)
        #expect(r2.state.candidateStreak == 0)
    }

    // MARK: - 状态

    @Test("状态 Codable 往返相等（全字段与全空）")
    func stateRoundTripsThroughCodable() throws {
        let populated = AcuteRuleState(
            pendingExogenous: 3, candidateStreak: 2, lastSecondaryDay: 4, clusterStartDay: 1, lastRedDay: 9
        )
        let populatedData = try JSONEncoder().encode(populated)
        let decodedPopulated = try JSONDecoder().decode(AcuteRuleState.self, from: populatedData)
        #expect(decodedPopulated == populated)

        let empty = AcuteRuleState()
        let emptyData = try JSONEncoder().encode(empty)
        let decodedEmpty = try JSONDecoder().decode(AcuteRuleState.self, from: emptyData)
        #expect(decodedEmpty == empty)
        #expect(decodedEmpty != decodedPopulated)
    }

    @Test("lastRedDay 由确认层写入，引擎不读不写：带着它走完一段序列后原样保留")
    func lastRedDayIsUntouched() {
        var state = AcuteRuleState(lastRedDay: 12)
        var previousRow: FeatureRow? = nil
        for (offset, night) in [Self.normal, Self.drinking, Self.normal, Self.elevated, Self.elevated].enumerated() {
            let day = 30 + offset
            let row = makeRow(day: day, night: night)
            _ = AcuteRuleEngine.step(&state, dayIndex: day, baseline: makeBaseline(night), row: row, previousRow: previousRow)
            previousRow = row
        }
        #expect(state.lastRedDay == 12)
    }

    @Test("同一序列重放两次，逐夜输出与逐夜状态逐位相同")
    func replayIsDeterministic() {
        let nights = [
            Self.normal, Self.drinking, Self.normal,
            Self.elevated, Self.elevated, Self.tailing, Self.normal,
            Self.hot, Self.infectionOnset, Self.elevated, Self.elevated,
        ]
        let first = run(nights)
        let second = run(nights)
        #expect(first.outputs == second.outputs)
        #expect(first.states == second.states)
    }
}
