import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// 裁定 R-F3（2026-09-25）：长期层 ln rMSSD 的四个旋钮（`LongTermTrendSettings`：专用滤波器的趋势折扣、可信水平、节拍、幅度门）。
/// 网格回放后生产保留 R-F2 的值（ModelEngine 仍是 2.11.0）。这里钉住：生产设置就是 R-F2 的四个值、旋钮的语义（节拍的相位、加评日只评
/// ln rMSSD、趋势折扣进了专用滤波器、可信水平与幅度门进判定）、`.rulingF2` 与 2.11.0 源码逐位相同、增量 = 全量在非生产设置下同样成立、
/// 旋钮不进日常输出。
@Suite("长期层 ln rMSSD 的旋钮（R-F3）")
struct LongTermTrendTuningTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    private func replay(
        _ rows: [FeatureRow], settings: LongTermTrendSettings = .production, tuning: AcuteTuning = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, longTermTrend: settings, tuning: tuning
        )
    }

    private func hrvFindings(_ outputs: [DailyEngineOutput]) -> [LongTermFinding] {
        outputs.flatMap(\.longTermFindings).filter { $0.key == .lnRMSSD }
    }

    // MARK: - 设置本身

    @Test("生产设置 = R-F2 的四个值（裁定 R-F3 保留）：折扣 0.97、90%、每 28 天、|Δ̂| > max(MDC95_week, MCID)")
    func productionIsRulingF2() {
        #expect(LongTermTrendSettings.production == .rulingF2)
        #expect(EngineParameters.LongTerm.trendFilterDiscount == 0.97)
        #expect(EngineParameters.LongTerm.trendFilterCredibleLevel == 0.90)
        #expect(EngineParameters.LongTerm.trendFilterEvaluationIntervalDays == 28)
        #expect(EngineParameters.LongTerm.trendFilterMagnitudeGate == .mdcAndMCID)
        // 与规格 7.2 另三个特征的口径相同。
        #expect(EngineParameters.LongTerm.trendFilterCredibleLevel == EngineParameters.LongTerm.credibleLevel)
        #expect(EngineParameters.LongTerm.trendFilterEvaluationIntervalDays == EngineParameters.LongTerm.evaluationIntervalDays)
        #expect(EngineParameters.LongTerm.trendFilterDiscount == EngineParameters.FeatureModel.trendDiscount)
    }

    @Test("节拍的相位跟着长期层整体评估走：28 只在整体评估日，14 另加第 14 天，7 另加第 7、14、21 天；节拍必须整除 28")
    func evaluationDays() {
        func days(_ interval: Int) -> [Int] {
            let settings = LongTermTrendSettings(
                trendDiscount: 0.97, credibleLevel: 0.9, evaluationIntervalDays: interval, magnitudeGate: .mdcAndMCID
            )
            return (0..<28).filter { settings.isEvaluationDay(daysSinceLayerEvaluation: $0) }
        }
        #expect(days(28) == [0])
        #expect(days(14) == [0, 14])
        #expect(days(7) == [0, 7, 14, 21])
        #expect(!LongTermTrendSettings.rulingF2.isEvaluationDay(daysSinceLayerEvaluation: -28))
        #expect(LongTermTrendSettings.rulingF2 == LongTermTrendSettings(
            trendDiscount: 0.97, credibleLevel: 0.90, evaluationIntervalDays: 28, magnitudeGate: .mdcAndMCID
        ))
        #expect(LongTermTrendSettings.rulingF2.credibleUpperTailProbability == EngineParameters.LongTerm.credibleUpperTailProbability)
    }

    @Test("可信水平进判定：Δ̂ = −0.10、SD 0.07（df 30）——90% 区间含 0 不报，80% 区间不含 0 且幅度过门，报恶化")
    func credibleLevelIsUsed() throws {
        // n = 56 → n_week 7，MDC95_week = 0.23 / √7 ≈ 0.0869 < 0.10，MCID 0.075 < 0.10：幅度门两种都过，只有区间在起作用。
        let slope = -0.10 / 56
        let variance: Double = (0.07 / 56.0) * (0.07 / 56.0)
        func evaluate(_ level: Double) -> LongTermFinding? {
            LongTermChangeTest.evaluate(
                key: .lnRMSSD, slope: slope, slopeVariance: variance, degreesOfFreedom: 30, sampleCount56Days: 56, dayIndex: 200,
                credibleLevel: level
            )
        }
        #expect(evaluate(0.90) == nil, "t₀.₉₅(30) × 0.07 ≈ 0.119 > 0.10")
        let finding = try #require(evaluate(0.80), "t₀.₉₀(30) × 0.07 ≈ 0.091 < 0.10")
        #expect(!finding.isImprovement && finding.credibleInterval.upperBound < 0)
    }

    @Test("幅度门：Δ̂ = −0.08（过 MCID 0.075、不过 MDC95_week 0.087）——规格的门不报，只 MCID 的门报，发现照实记 exceedsMDC = false")
    func magnitudeGateIsUsed() throws {
        let slope = -0.08 / 56
        let variance: Double = (0.02 / 56.0) * (0.02 / 56.0)
        func evaluate(_ gate: LongTermTrendSettings.MagnitudeGate) -> LongTermFinding? {
            LongTermChangeTest.evaluate(
                key: .lnRMSSD, slope: slope, slopeVariance: variance, degreesOfFreedom: 30, sampleCount56Days: 56, dayIndex: 200,
                magnitudeGate: gate
            )
        }
        #expect(evaluate(.mdcAndMCID) == nil)
        let finding = try #require(evaluate(.mcidOnly))
        #expect(!finding.exceedsMDC && finding.exceedsMCID && !finding.isImprovement)
        // 样本门槛照旧：只 MCID 的门也要 56 天 ≥ 32 夜。
        #expect(LongTermChangeTest.evaluate(
            key: .lnRMSSD, slope: slope, slopeVariance: variance, degreesOfFreedom: 30, sampleCount56Days: 31, dayIndex: 200,
            magnitudeGate: .mcidOnly
        ) == nil)
    }

    @Test("状态版与斜率版是同一段判定：同一状态逐位相同")
    func stateAndSlopeEntryPointsAgree() {
        let spec = FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile)
        var state = FeatureModelSpecs.longTermTrendPrior(for: .lnRMSSD, profile: profile)
        state.mean[1] = -0.2 / 56
        state.covariance[1 * 5 + 1] = (0.03 / 56.0) * (0.03 / 56.0)
        state.degreesOfFreedom = 40
        for level in [0.9, 0.8] {
            for gate in LongTermTrendSettings.MagnitudeGate.allCases {
                let byState = LongTermChangeTest.evaluate(
                    key: .lnRMSSD, state: state, spec: spec, sampleCount56Days: 50, dayIndex: 300, credibleLevel: level,
                    magnitudeGate: gate
                )
                let bySlope = LongTermChangeTest.evaluate(
                    key: .lnRMSSD, slope: state.mean[1], slopeVariance: state.covariance[6], degreesOfFreedom: 40,
                    sampleCount56Days: 50, dayIndex: 300, credibleLevel: level, magnitudeGate: gate
                )
                #expect(byState == bySlope && byState != nil)
            }
        }
    }

    @Test("趋势折扣只进专用滤波器首块：布局、先验不变；主滤波器与另三个特征的规格不读它")
    func trendDiscountOnlyChangesFirstBlock() {
        let a = FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile, trendDiscount: 0.97)
        let b = FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile, trendDiscount: 0.99)
        #expect(a.stateDimension == b.stateDimension)
        #expect(Array(a.blocks.dropFirst()) == Array(b.blocks.dropFirst()))
        guard case .trend(let discount)? = b.blocks.first else {
            Issue.record("首块应为趋势")
            return
        }
        #expect(discount == 0.99)
        #expect(FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile)
            == FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile, trendDiscount: EngineParameters.LongTerm.trendFilterDiscount))
        #expect(FeatureModelSpecs.spec(for: .sleepRHR, profile: profile).blocks.first == .trend(discount: EngineParameters.FeatureModel.trendDiscount))
    }

    // MARK: - 2.11.0 逐位可复现

    @Test("传 `.rulingF2` 时与 2.11.0 逐位相同：两条 300 天序列的专用滤波器快照与 ln rMSSD 长期发现的指纹等于 2.11.0 源码的值，其余指纹等于 2.10.0 的值")
    func rulingF2ReproducesTwoPointEleven() throws {
        var trend: [UInt64] = []
        var rest: [UInt64] = []
        // 2.14.0（A3 采纳，裁定 R-P7-C13）只改急性层的设置；这条历史对照（与更早版本逐位相同）在 A3 之前的急性层上核，
        // `AcuteTuning.legacy` 在当前源码上与上一版逐位相同由 `AcuteTuningParityTests` 钉住。
        for rows in LongTermHRVTests.fingerprintSequences() {
            let result = replay(rows, settings: .rulingF2, tuning: .legacy)
            trend.append(try EngineFingerprint.longTermTrend(result))
            rest.append(try EngineFingerprint.withoutLongTermFindings(for: [.lnRMSSD], result))
        }
        #expect(trend == Self.twoPointElevenTrendFingerprints)
        #expect(rest == LongTermHRVTests.twoPointTenFingerprints)
    }

    /// 2.11.0 源码（main df28f7f）上 `LongTermHRVTests.trendFilterFingerprint` 钉住的值。
    /// TS-4 (1 November 2026): the macOS values stay the authority; the glibc values beside them (`PlatformFingerprint`) were
    /// computed on Linux from the ModelEngine 2.19.0 source and only guard the Linux check.
    static let twoPointElevenTrendFingerprints: [UInt64] = PlatformFingerprint.expected(
        macOS: [4_278_486_736_836_630_164, 1_972_153_997_936_321_121],
        linux: [4_278_486_736_836_630_164, 13_940_241_318_116_716_682]
    )

    // MARK: - 节拍在引擎里

    /// 第 190 行起 ln rMSSD 8 周 −0.25（真实量级噪声 SD ≈ 0.15），330 天：长期层第 182 天起评估。
    private static func decliningRows() -> [FeatureRow] {
        LongTermHRVTests.rampingLnRMSSD(
            LongTermHRVTests.scalingLnRMSSDNoise(makeSyntheticRows(days: 330, seed: 7), by: 2.7), from: 190, total: -0.25
        )
    }

    @Test("节拍 7：ln rMSSD 在距整体评估 0、7、14、21 天的日子都评（有加评日的发现），另三个特征与 lastLongTermEvalDay 仍按 28 天")
    func interimEvaluationsOnlyForTrendFilterKeys() throws {
        let weekly = LongTermTrendSettings(
            trendDiscount: EngineParameters.LongTerm.trendFilterDiscount, credibleLevel: 0.8, evaluationIntervalDays: 7,
            magnitudeGate: .mcidOnly
        )
        let rows = Self.decliningRows()
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        var interimFindings = 0
        for t in rows.indices {
            let before = snapshot.lastLongTermEvalDay
            let output = EngineRunner.advance(&snapshot, rows: rows, at: t, longTermTrend: weekly)
            for finding in output.longTermFindings {
                #expect(t >= 182 && (t - 182) % 7 == 0, "第 \(t) 天有长期发现")
                if finding.key != .lnRMSSD {
                    #expect((t - 182) % 28 == 0, "另三个特征只在整体评估日：第 \(t) 天报了 \(finding.key)")
                }
            }
            if t >= 182, (t - 182) % 28 != 0 {
                #expect(snapshot.lastLongTermEvalDay == before, "加评日不推进整体评估日")
                if output.longTermFindings.contains(where: { $0.key == .lnRMSSD }) { interimFindings += 1 }
            }
        }
        #expect(interimFindings > 0, "这段下降应当在加评日被报（否则本测试没有牙齿）")
        #expect(snapshot.lastLongTermEvalDay == 182 + 28 * ((329 - 182) / 28))
    }

    @Test("趋势折扣进了专用滤波器（replay 与逐日 advance 两条入口）：0.99 与 0.97 的专用滤波器状态不同，主滤波器相同")
    func trendDiscountReachesTheFilter() throws {
        let rows = Self.decliningRows()
        let slow = LongTermTrendSettings(trendDiscount: 0.99, credibleLevel: 0.9, evaluationIntervalDays: 28, magnitudeGate: .mdcAndMCID)
        let viaReplay = replay(rows, settings: slow).snapshot
        let reference = replay(rows, settings: .rulingF2).snapshot
        #expect(viaReplay.longTermTrends != reference.longTermTrends)
        #expect(viaReplay.filters == reference.filters)
        var viaAdvance = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        for t in rows.indices {
            _ = EngineRunner.advance(&viaAdvance, rows: rows, at: t, longTermTrend: slow)
        }
        #expect(viaAdvance.longTermTrends == viaReplay.longTermTrends)
        // 折扣越大斜率后验越窄（记忆越长）：第 329 天的 Var(β̂) 更小。
        let slowVariance = try #require(viaReplay.longTermTrends[.lnRMSSD]?.filter.dlm.covariance[1 * 5 + 1])
        let referenceVariance = try #require(reference.longTermTrends[.lnRMSSD]?.filter.dlm.covariance[1 * 5 + 1])
        #expect(slowVariance < referenceVariance)
    }

    @Test("幅度门进了引擎：每 3 夜缺 1 夜（n_week ≈ 4.7，MDC95_week ≈ 0.106）上 −0.20 的 8 周下降（节拍 7、80%），只 MCID 的门比规格的门多报，多出的正是过 MCID、不过 MDC95_week 的那几条")
    func magnitudeGateReachesTheEngine() throws {
        let sparse = LongTermHRVTests.scalingLnRMSSDNoise(makeSyntheticRows(days: 330, seed: 7), by: 2.7).enumerated().map {
            index, row -> FeatureRow in
            guard index % 3 == 2 else { return row }
            var mutable = MutableRow(row)
            mutable.lnRMSSD = nil
            return mutable.row
        }
        let rows = LongTermHRVTests.rampingLnRMSSD(sparse, from: 190, total: -0.20)
        func settings(_ gate: LongTermTrendSettings.MagnitudeGate) -> LongTermTrendSettings {
            LongTermTrendSettings(trendDiscount: 0.97, credibleLevel: 0.8, evaluationIntervalDays: 7, magnitudeGate: gate)
        }
        let strict = hrvFindings(replay(rows, settings: settings(.mdcAndMCID)).outputs)
        let lenient = hrvFindings(replay(rows, settings: settings(.mcidOnly)).outputs)
        #expect(strict.allSatisfy { $0.exceedsMDC && $0.exceedsMCID })
        let extra = lenient.filter { !$0.exceedsMDC }
        #expect(!extra.isEmpty, "这段下降应当有过 MCID、不过 MDC95_week 的评估（否则本测试没有牙齿）")
        #expect(lenient.filter(\.exceedsMDC) == strict, "规格的门能过的，只 MCID 的门同样报、逐位相同")
    }

    @Test("增量 = 全量在非生产设置下同样成立（节拍 7、80%、只 MCID、折扣 0.99）：重放到第 330 天 == 重放到第 290 天再逐日 advance")
    func incrementalEqualsReplayUnderOtherSettings() {
        let settings = LongTermTrendSettings(trendDiscount: 0.99, credibleLevel: 0.8, evaluationIntervalDays: 7, magnitudeGate: .mcidOnly)
        let rows = Self.decliningRows()
        let full = replay(rows, settings: settings)
        var partial = replay(Array(rows[0..<290]), settings: settings).snapshot
        var tail: [DailyEngineOutput] = []
        for t in 290..<330 {
            tail.append(EngineRunner.advance(&partial, rows: rows, at: t, longTermTrend: settings))
        }
        #expect(partial == full.snapshot)
        #expect(tail == Array(full.outputs[290..<330]))
    }

    @Test("专用滤波器的旋钮不进日常输出：各种设置下，逐日输出去掉 ln rMSSD 长期发现、快照去掉专用滤波器后逐位相同")
    func settingsNeverTouchDailyOutputs() throws {
        let rows = Self.decliningRows()
        let reference = try EngineFingerprint.withoutLongTermFindings(for: [.lnRMSSD], replay(rows, settings: .rulingF2))
        for settings in [
            LongTermTrendSettings.production,
            LongTermTrendSettings(trendDiscount: 0.96, credibleLevel: 0.85, evaluationIntervalDays: 14, magnitudeGate: .mcidOnly),
            LongTermTrendSettings(trendDiscount: 0.99, credibleLevel: 0.8, evaluationIntervalDays: 7, magnitudeGate: .mdcAndMCID),
        ] {
            #expect(try EngineFingerprint.withoutLongTermFindings(for: [.lnRMSSD], replay(rows, settings: settings)) == reference)
        }
    }
}
