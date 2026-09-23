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
        outputs: [DailyEngineOutput] = [], scoredNights: Int = 0, firstScoredCycleStart: Date? = nil,
        appleDailies: [AppleDailyRecord] = [], vo2: [(date: Date, value: Double)] = [], sleeps: [SleepRecord] = [],
        settings: ProfileSettings = ProfileSettings()
    ) -> (inputs: AgeInputs, gate: CalibrationGateInputs) {
        AgeInputsBuilder.inputs(
            profile: profile, settings: settings, outputs: outputs,
            scoredNights: scoredNights, firstScoredCycleStart: firstScoredCycleStart, appleDailies: appleDailies,
            vo2MaxSamples: vo2, sleeps: sleeps, now: now, calendar: calendar
        )
    }

    /// 第 `days` 各天的周期；`scoredFrom` 起的周期带已打分的 recovery，更早的没有 recovery。
    private func history(_ days: Range<Int>, scoredFrom: Int) -> (cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord]) {
        let cycles = days.map { EngineFixtures.cycle(day: $0) }
        var recoveries: [CycleID: RecoveryRecord] = [:]
        for day in days where day >= scoredFrom {
            let recovery = EngineFixtures.recovery(day: day)
            recoveries[recovery.cycleID] = recovery
        }
        return (cycles, recoveries)
    }

    @Test("RHR 与步速来自最新一份 DLM 水平；posteriorSD = 区间半宽 ÷ 1.645")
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
        #expect(isApproximatelyEqual(observation?.posteriorSD ?? -1, 1.2 / 3.0.squareRoot(), tolerance: 1e-12))
        // 最近一条在第 30 天，距 now（第 60 天）30 天 > 28 天 → 过期。
        #expect(observation?.isStale == true)
        // 校准门只数近 8 周（56 天）：第 10 天在 50 天前、第 20 天在 40 天前、第 30 天在 30 天前 → 3。
        #expect(gate.vo2MaxSamples == 3)
        // 累计不限窗：第 0 天那条也算（30 在可信范围内）；第 25 天的 12 不合格 → 4。
        #expect(gate.vo2MaxSamplesTotal == 4)
    }

    @Test("CalibrationGateInputs Codable：往返逐字段相同；3.2.0 之前的事件没有累计键时按窗内计数补")
    func gateInputsCodable() throws {
        let gate = CalibrationGateInputs(
            vo2MaxSamples: 2, vo2MaxSamplesTotal: 9, scoredNights: 60, sriValidWeeks: 5, walkingSpeedWeeks: 7, daysSinceFirstScored: 61
        )
        #expect(try JSONDecoder().decode(CalibrationGateInputs.self, from: JSONEncoder().encode(gate)) == gate)
        let legacy = Data(#"{"vo2MaxSamples":2,"scoredNights":60,"sriValidWeeks":5,"walkingSpeedWeeks":7,"daysSinceFirstScored":61}"#.utf8)
        let decoded = try JSONDecoder().decode(CalibrationGateInputs.self, from: legacy)
        #expect(decoded.vo2MaxSamplesTotal == 2)
        #expect(decoded.scoredNights == 60 && decoded.daysSinceFirstScored == 61)
    }

    @Test("VO2 max 累计条数：不限 60 日窗，只数不晚于 now、有限且在可信范围内的样本；观测仍只用 60 日窗")
    func vo2MaxCumulativeCount() {
        let vo2: [(date: Date, value: Double)] = [
            (EngineFixtures.date(day: -400), 41),   // 一年多以前：只进累计
            (EngineFixtures.date(day: -200), 90),   // 超出可信范围：不计
            (EngineFixtures.date(day: -100), .nan), // 非有限：不计
            (EngineFixtures.date(day: 50), 45),
            (EngineFixtures.date(day: 61), 47),     // 晚于 now：不计
        ]
        let (inputs, gate) = build(vo2: vo2)
        #expect(gate.vo2MaxSamples == 1)
        #expect(gate.vo2MaxSamplesTotal == 2)
        #expect(inputs.metrics[.vo2Max]?.value == 45, "观测只用 60 日窗")
        #expect(build().gate.vo2MaxSamplesTotal == 0)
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
        #expect(sri?.posteriorSD == 0)
        #expect(gate.sriValidWeeks == 5)
    }

    @Test("SRI 后验 SD 与平滑均值同窗：只用最近 4 个周值的样本 SD ÷ √4")
    func sleepRegularityStandardErrorUsesSmoothingWindow() throws {
        // 最老一周是离群的 50、近 4 周恒 80：均值 80，同窗 SE = 0。旧算法用全部 5 个周值：SD 13.416 ÷ √5 = 6.0。
        let steady = try #require(AgeInputsBuilder.sriObservation(weekly: [50, 80, 80, 80, 80]))
        #expect(steady.value == 80)
        #expect(steady.posteriorSD == 0)
        // 反过来：最老一周贴着均值、近 4 周来回 70 / 90。同窗：SD = √(4 × 10² / 3) = 11.547 → ÷ 2 = 5.7735；
        // 旧算法 5 个值 SD = √(4 × 10² / 4) = 10 → ÷ √5 = 4.4721（低估）。
        let dispersed = try #require(AgeInputsBuilder.sriObservation(weekly: [80, 70, 90, 70, 90]))
        #expect(dispersed.value == 80)
        #expect(isApproximatelyEqual(dispersed.posteriorSD, (400.0 / 3).squareRoot() / 2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(dispersed.posteriorSD, 5.7735, tolerance: 1e-4))
        // 正好 4 个周值时两种算法一致。
        let four = try #require(AgeInputsBuilder.sriObservation(weekly: [70, 90, 70, 90]))
        #expect(four.posteriorSD == dispersed.posteriorSD)
        #expect(AgeInputsBuilder.sriObservation(weekly: [80, 80, 80]) == nil)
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
        let (cycles, recoveries) = history(30..<60, scoredFrom: 40)
        let scored = AgeInputsBuilder.scoredNights(ledger: .empty, cycles: cycles, recoveries: recoveries, now: now)
        // 第 50、51 天（同一周）与第 57 天有步速；第 2 天有但在 8 周之外。
        let dailies = [2, 50, 51, 57].map { EngineFixtures.appleDaily(day: $0) }
        let (_, gate) = build(
            scoredNights: scored.count, firstScoredCycleStart: scored.firstScoredCycleStart, appleDailies: dailies
        )
        #expect(gate.scoredNights == 20)
        #expect(gate.walkingSpeedWeeks == 2)
        // 第 40 天 23:00 开启的周期是首个打分周期；到第 60 天 07:30 差 20 天。
        #expect(gate.daysSinceFirstScored == 20)
        #expect(build().gate.daysSinceFirstScored == 0)
    }

    @Test("打分夜账本：空账本 + 全部周期 = 整表建行的计数与首个打分周期；未打分与缺 recovery 的周期不计")
    func scoredNightsFromEmptyLedgerMatchesFullRows() {
        let (cycles, recoveries) = history(0..<60, scoredFrom: 12)
        var mixed = recoveries
        // 第 20 天的 recovery 还没打分：不计（与 FeatureRow.isScored 同口径）。
        let pending = EngineFixtures.recovery(day: 20, scoreState: .pendingScore)
        mixed[pending.cycleID] = pending
        let scored = AgeInputsBuilder.scoredNights(ledger: .empty, cycles: cycles, recoveries: mixed, now: now)
        let rows = FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: mixed, appleDailies: [:], labels: [:])
        #expect(scored.count == rows.filter(\.isScored).count)
        #expect(scored.count == 47)
        #expect(scored.firstScoredCycleStart == rows.filter(\.isScored).map(\.cycleStart).min())
        #expect(scored.firstScoredCycleStart == EngineFixtures.cycle(day: 12).start)
        // 账本推进到 now − 60 天：第 0 天 23:00 起的周期都晚于它，还不记账。
        #expect(scored.ledger.settledBefore == now.addingTimeInterval(-60 * 86_400))
        #expect(scored.ledger.settledScoredNights == 0)
        #expect(scored.ledger.settledFirstScoredStart == nil)
    }

    @Test("打分夜账本：分两次结算（第二次只给账本边界之后的周期）与一次整表逐项相同；边界只前移")
    func scoredNightsLedgerIsIncremental() {
        let (cycles, recoveries) = history(0..<130, scoredFrom: 5)
        let firstNow = EngineFixtures.date(day: 100, hour: 7.5)
        let secondNow = EngineFixtures.date(day: 130, hour: 7.5)
        // 第一次：只有前 100 天。
        let early = cycles.filter { $0.start < firstNow }
        let first = AgeInputsBuilder.scoredNights(ledger: .empty, cycles: early, recoveries: recoveries, now: firstNow)
        #expect(first.count == 95)
        #expect(first.ledger.settledBefore == firstNow.addingTimeInterval(-60 * 86_400))
        // 第 5–39 天开启的周期早于第 40 天 07:30 → 35 夜记账，首个打分周期是第 5 天的。
        #expect(first.ledger.settledScoredNights == 35)
        #expect(first.ledger.settledFirstScoredStart == EngineFixtures.cycle(day: 5).start)

        // 第二次：库里取的是账本边界之后开始的周期（`store.cycles(from: settledBefore, …)`）。
        let tail = cycles.filter { $0.start >= first.ledger.settledBefore }
        let incremental = AgeInputsBuilder.scoredNights(ledger: first.ledger, cycles: tail, recoveries: recoveries, now: secondNow)
        let full = AgeInputsBuilder.scoredNights(ledger: .empty, cycles: cycles, recoveries: recoveries, now: secondNow)
        #expect(incremental.count == full.count)
        #expect(incremental.count == 125)
        #expect(incremental.firstScoredCycleStart == full.firstScoredCycleStart)
        #expect(incremental.ledger == full.ledger)
        // 账本之前的周期即使又被传进来也不重复计数。
        let everything = AgeInputsBuilder.scoredNights(ledger: first.ledger, cycles: cycles, recoveries: recoveries, now: secondNow)
        #expect(everything.count == 125)
        // 时钟回拨（now 比上次早 30 天）：边界不后退，计数仍是账本 + 边界之后的周期。
        let sameTail = early.filter { $0.start >= first.ledger.settledBefore }
        let rewound = AgeInputsBuilder.scoredNights(
            ledger: first.ledger, cycles: sameTail, recoveries: recoveries, now: firstNow.addingTimeInterval(-30 * 86_400)
        )
        #expect(rewound.ledger.settledBefore == first.ledger.settledBefore)
        #expect(rewound.count == 95)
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
