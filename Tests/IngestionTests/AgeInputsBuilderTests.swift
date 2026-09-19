import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 年龄输入的组装。时间用 `EngineFixtures` 的天序（第 d 天 = 2026-09-(1+d)）；`now` 取第 60 天清晨。
@Suite("年龄输入组装")
struct AgeInputsBuilderTests {

    private let calendar = Calendar.deterministic(offset: 0)
    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let now = EngineFixtures.date(day: 60, hour: 7.5)

    private func feature(level: Double, halfWidth: Double, deviation: Double?) -> FeatureDailyOutput {
        FeatureDailyOutput(
            level: level, levelInterval: (level - halfWidth)...(level + halfWidth),
            deviationFromLevel: deviation, standardizedInnovation: nil, logPredictiveDensity: nil
        )
    }

    /// 第 d 天的输出：sleepRHR 水平 `rhr`、步速水平 `speed`（nil 不带该特征）、两者的 d_t。
    private func output(
        day: Int, rhr: Double = 55, rhrHalfWidth: Double = 3.29, rhrDeviation: Double? = 0,
        speed: Double? = 1.3, hrvDeviation: Double? = 0
    ) -> DailyEngineOutput {
        var features: [FeatureKey: FeatureDailyOutput] = [
            .sleepRHR: feature(level: rhr, halfWidth: rhrHalfWidth, deviation: rhrDeviation),
            .lnRMSSD: feature(level: 4.0, halfWidth: 0.2, deviation: hrvDeviation),
        ]
        if let speed { features[.walkingSpeed] = feature(level: speed, halfWidth: 0.0329, deviation: 0) }
        return DailyEngineOutput(
            cycleID: CycleID("\(day + 1)"), dayIndex: day,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: [], features: features, baselineZ: [:],
            acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: .within, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    private func build(
        outputs: [DailyEngineOutput] = [], rows: [FeatureRow] = [], appleDailies: [AppleDailyRecord] = [],
        vo2: [(date: Date, value: Double)] = [], sleeps: [SleepRecord] = [], settings: ProfileSettings = ProfileSettings()
    ) -> (inputs: AgeInputs, gate: CalibrationGateInputs) {
        AgeInputsBuilder.inputs(
            profile: profile, settings: settings, outputs: outputs, rows: rows, appleDailies: appleDailies,
            vo2MaxSamples: vo2, sleeps: sleeps, now: now, calendar: calendar
        )
    }

    @Test("RHR 与步速来自最新一份 DLM 水平；posteriorSD = 区间半宽 ÷ 1.645；样本数 = 有观测的夜数")
    func rhrAndWalkingSpeedFromLatestLevel() {
        let outputs = [
            output(day: 57, rhr: 60, rhrDeviation: 1),
            output(day: 58, rhr: 58, rhrDeviation: nil),          // 这一夜无观测
            output(day: 59, rhr: 56, rhrHalfWidth: 3.29, rhrDeviation: -1, speed: 1.4),
        ]
        let (inputs, _) = build(outputs: outputs.shuffled())
        let rhr = inputs.metrics[.sleepRHR]
        #expect(rhr?.value == 56)
        #expect(isApproximatelyEqual(rhr?.posteriorSD ?? -1, 2.0, tolerance: 1e-9))
        #expect(rhr?.sampleCount == 2)
        #expect(rhr?.isStale == false)
        let speed = inputs.metrics[.walkingSpeed]
        #expect(speed?.value == 1.4)
        #expect(isApproximatelyEqual(speed?.posteriorSD ?? -1, 0.02, tolerance: 1e-9))
        // SBP 阶段 3 不接。
        #expect(inputs.metrics[.systolicBP] == nil)
        #expect(inputs.hasRecentHypertensionEvent == false)
    }

    @Test("最新一份输出没有步速特征时，退回更早一份带它的输出；从没有过则不出现")
    func walkingSpeedFallsBackToLastOutputWithFeature() {
        let outputs = [output(day: 58, speed: 1.2), output(day: 59, speed: nil)]
        let (inputs, _) = build(outputs: outputs)
        #expect(inputs.metrics[.walkingSpeed]?.value == 1.2)
        let (none, _) = build(outputs: [output(day: 59, speed: nil)])
        #expect(none.metrics[.walkingSpeed] == nil)
    }

    @Test("VO2 max 取 60 日合格样本均值，posteriorSD = 1.2/√n；61 天前与超出可信范围的样本不计；28 日无样本 → stale")
    func vo2MaxFromSixtyDayMean() {
        let vo2: [(date: Date, value: Double)] = [
            (EngineFixtures.date(day: 0), 30),      // 60 天前（第 0 天 00:00 早于 now − 60 天）→ 不计
            (EngineFixtures.date(day: 10), 40),
            (EngineFixtures.date(day: 20), 44),
            (EngineFixtures.date(day: 25), 12),     // 低于 15，不合格
            (EngineFixtures.date(day: 30), 42),
        ]
        let (inputs, gate) = build(vo2: vo2)
        let observation = inputs.metrics[.vo2Max]
        #expect(observation?.value == 42)
        #expect(observation?.sampleCount == 3)
        #expect(isApproximatelyEqual(observation?.posteriorSD ?? -1, 1.2 / 3.0.squareRoot(), tolerance: 1e-12))
        // 最近一条在第 30 天，距 now（第 60 天）30 天 > 28 天 → 过期。
        #expect(observation?.isStale == true)
        // 校准门只数近 8 周（56 天）：第 10 天在 50 天前、第 20 天在 40 天前、第 30 天在 30 天前 → 3。
        #expect(gate.vo2MaxSamples == 3)
    }

    @Test("28 日内有样本则不 stale；窗内一条都没有则 VO2 max 不出现在字典里")
    func vo2MaxFreshAndAbsent() {
        let fresh: [(date: Date, value: Double)] = [(EngineFixtures.date(day: 50), 45), (EngineFixtures.date(day: 55), 47)]
        #expect(build(vo2: fresh).inputs.metrics[.vo2Max]?.isStale == false)
        #expect(build(vo2: fresh).inputs.metrics[.vo2Max]?.value == 46)
        #expect(build(vo2: []).inputs.metrics[.vo2Max] == nil)
        #expect(build(vo2: []).gate.vo2MaxSamples == 0)
    }

    @Test("SRI 从 35 日睡眠算出并进 inputs：规律 23:00–07:00 的 40 夜 → 5 个有效周、平滑后钳到 95")
    func sleepRegularityFromThirtyFiveDays() {
        let sleeps = (20..<60).map { EngineFixtures.sleep(day: $0) }
        let (inputs, gate) = build(sleeps: sleeps)
        let sri = inputs.metrics[.sleepRegularity]
        #expect(sri?.value == 95)
        #expect(sri?.sampleCount == 5)
        #expect(sri?.posteriorSD == 0)
        #expect(gate.sriValidWeeks == 5)
    }

    @Test("只有 3 周睡眠 → 3 个有效周、SRI 不出现（平滑要 4 周）")
    func sleepRegularityNeedsFourWeeks() {
        let sleeps = (40..<60).map { EngineFixtures.sleep(day: $0) }
        let (inputs, gate) = build(sleeps: sleeps)
        #expect(inputs.metrics[.sleepRegularity] == nil)
        #expect(gate.sriValidWeeks == 3)
    }

    @Test("ρ：不足 42 对用 0.5；≥42 对用自身估计（|r| 钳到 0.9）")
    func intraCorrelationReplacesDefaultAfterFortyTwoPairs() {
        // 完全负相关：d_hrv = −d_rhr / 10。
        let paired = (0..<42).map { output(day: $0, rhrDeviation: Double($0 % 7) - 3, hrvDeviation: -(Double($0 % 7) - 3) / 10) }
        #expect(AgeInputsBuilder.intraIndividualCorrelation(outputs: Array(paired.prefix(41))) == 0.5)
        #expect(AgeInputsBuilder.intraIndividualCorrelation(outputs: paired) == 0.9)
    }

    @Test("校准门的其余计数：打分夜数、步速周数（近 8 周按周去重）、首个打分日至今天数")
    func gateCounts() {
        let rows = (30..<60).map { day -> FeatureRow in
            let scored = day >= 40
            return FeatureRow(
                cycle: EngineFixtures.cycle(day: day),
                mainSleep: EngineFixtures.sleep(day: day),
                recovery: scored ? EngineFixtures.recovery(day: day) : nil,
                labels: []
            )
        }
        // 第 50、51 天（同一周）与第 57 天有步速；第 2 天有但在 8 周之外。
        let dailies = [2, 50, 51, 57].map { EngineFixtures.appleDaily(day: $0) }
        let (_, gate) = build(rows: rows, appleDailies: dailies)
        #expect(gate.scoredNights == 20)
        #expect(gate.walkingSpeedWeeks == 2)
        // 第 40 天 23:00 开启的周期是首个打分周期；到第 60 天 07:30 差 20 天。
        #expect(gate.daysSinceFirstScored == 20)
        #expect(build().gate.daysSinceFirstScored == 0)
    }

    @Test("VO2 校准偏置：设置里存好的优先；没存但有校准值时按当前 60 日均值临时算；都没有为 nil")
    func calibrationOffset() {
        let vo2: [(date: Date, value: Double)] = [(EngineFixtures.date(day: 50), 45), (EngineFixtures.date(day: 55), 47)]
        let stored = ProfileSettings(vo2MaxCalibration: 52, vo2MaxCalibrationOffset: 3.5)
        #expect(build(vo2: vo2, settings: stored).inputs.vo2MaxCalibrationOffset == 3.5)
        let fresh = ProfileSettings(vo2MaxCalibration: 52)
        #expect(build(vo2: vo2, settings: fresh).inputs.vo2MaxCalibrationOffset == 6)
        #expect(build(vo2: [], settings: fresh).inputs.vo2MaxCalibrationOffset == nil)
        #expect(build(vo2: vo2).inputs.vo2MaxCalibrationOffset == nil)
        #expect(AgeInputsBuilder.vo2MaxCalibrationOffset(calibration: 52, samples: vo2, now: now) == 6)
    }

    @Test("RHR 参照覆盖从设置透传")
    func referenceOverridePassesThrough() {
        let (inputs, _) = build(settings: ProfileSettings(sleepRHRReferenceOverride: 58))
        #expect(inputs.sleepRHRReferenceOverride == 58)
    }
}
