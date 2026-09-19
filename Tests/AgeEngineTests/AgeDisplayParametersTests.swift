import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// Task 4 常量表回归（规格 6.4、6.5、15）：状态项与显示规则的每个数钉死；与 ModelEngine 同源的常量钉住相等。
@Suite("AgeParameters.Status / .Display 常量回归")
struct AgeDisplayParametersTests {

    @Test("状态项：HRV 裁剪 0.5 ln、2.5 岁/ln、上限 1.25 = 0.5 × 2.5；RHR 0.55 岁/5 bpm = 0.11 岁/bpm")
    func statusHRVAndRHR() {
        typealias S = AgeParameters.Status
        #expect(S.hrvClipLn == 0.5)
        #expect(S.hrvYearsPerLn == 2.5)
        #expect(S.hrvCapYears == 1.25)
        #expect(S.hrvCapYears == S.hrvClipLn * S.hrvYearsPerLn)
        #expect(S.rhrYearsPer5bpm == 0.55)
        #expect(S.rhrUnitBPM == 5)
        #expect(isApproximatelyEqual(S.rhrYearsPerBPM, 0.11, tolerance: 1e-12))
    }

    @Test("状态项：ρ 0.5、≥42 对、钳制 [0, 0.9]、合并截断 1.5、权重 0.25、σ 0.15 / 2.0、1.645")
    func statusCombination() {
        typealias S = AgeParameters.Status
        #expect(S.defaultIntraCorrelation == 0.5)
        #expect(S.intraCorrelationMinimumPairs == 42)
        #expect(S.intraCorrelationClamp == 0...0.9)
        #expect(S.combinedCapYears == 1.5)
        #expect(S.weight == 0.25)
        #expect(S.observationNoiseSDLnRMSSD == 0.15)
        #expect(S.observationNoiseSDSleepRHR == 2.0)
        #expect(S.levelIntervalHalfWidthToSD == 1.645)
        // 与 ModelEngine 规格 5.6 初值同源
        #expect(S.observationNoiseSDLnRMSSD == EngineParameters.FeatureModel.observationNoiseSD(for: .lnRMSSD))
        #expect(S.observationNoiseSDSleepRHR == EngineParameters.FeatureModel.observationNoiseSD(for: .sleepRHR))
        // 1.645 对应的是 90% 可信区间；若 ModelEngine 改水平，这里要跟着改
        #expect(EngineParameters.Runner.levelIntervalCredibleLevel == 0.90)
    }

    @Test("状态项标签：置零 {EXOGENOUS, TRAINING, TRANSIENT_IMMUNE}，不评估 {TRAVEL}")
    func statusLabels() {
        #expect(AgeParameters.Status.zeroedLabels == [.exogenous, .training, .transientImmune])
        #expect(AgeParameters.Status.unavailableLabels == [.travel])
        #expect(AgeParameters.Status.zeroedLabels.isDisjoint(with: AgeParameters.Status.unavailableLabels))
    }

    @Test("显示：滞后 2 周；MDC95 vo2Max 3.3、walkingSpeed 0.22、sleepRHR 4.7、SRI 5（裁定）、SBP 5（裁定）；1.96")
    func displayConstants() {
        typealias D = AgeParameters.Display
        #expect(D.lagConsecutiveWeeks == 2)
        #expect(D.mdc95(for: .vo2Max) == 3.3)
        #expect(D.mdc95(for: .walkingSpeed) == 0.22)
        #expect(D.mdc95(for: .sleepRHR) == 4.7)
        #expect(D.mdc95(for: .sleepRegularity) == 5)
        #expect(D.mdc95(for: .systolicBP) == 5)
        #expect(D.posteriorZ == 1.96)
        #expect(D.hrCIHalfWidthTakesLargerSide)
        for metric in AgeMetric.allCases {
            #expect(D.mdc95(for: metric) > 0)
        }
    }

    @Test("StatusTier 四档编码 0–3、顺序 recover < care < steady < go（与 DailySettlement.statusTier 同编码）")
    func statusTierEncoding() {
        #expect(StatusTier.allCases == [.recover, .care, .steady, .go])
        #expect(StatusTier.allCases.map(\.rawValue) == [0, 1, 2, 3])
        #expect(StatusTier(rawValue: 0) == .recover)
        #expect(StatusTier(rawValue: 4) == nil)
    }
}
