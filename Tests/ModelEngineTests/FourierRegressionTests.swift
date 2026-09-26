import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 12 的锚定回归 Fourier（裁定 R-P7-20，缺陷 12）。
@Suite("锚定的回归 Fourier 项（阶段 7 Task 12）")
struct FourierRegressionTests {

    private let block = StateBlock.anchoredFourier(harmonics: 2, discount: 0.99)

    @Test("回归形式的 F 与相位对拍：F = [cos φ, sin φ, cos 2φ, sin 2φ]，G = I")
    func observationMatchesPhase() {
        for phase in stride(from: 0.0, to: 2 * Double.pi, by: 0.37) {
            var components: [Double] = []
            block.appendObservationComponents(for: DLMObservation(value: 1, phase: phase), to: &components)
            #expect(components == [cos(phase), sin(phase), cos(2 * phase), sin(2 * phase)])
        }
        #expect(block.evolutionBlock == Matrix.identity(4))
        #expect(block.dimension == 4)
    }

    @Test("相位未知的夜 F = 0、Fourier 系数的均值不动、协方差只按折扣放宽（先验只折扣不学）")
    func unknownPhaseOnlyDiscounts() {
        let spec = DLMSpec(
            blocks: [.level(discount: 1), block], varianceDiscount: 1, robustDF: .infinity, residualClip: 3
        )
        var components: [Double] = []
        block.appendObservationComponents(for: DLMObservation(value: 1, phase: nil), to: &components)
        #expect(components == [0, 0, 0, 0])
        var state = DLMState(
            prior: [60, 0.4, -0.2, 0.1, 0.05],
            covariance: [
                1, 0, 0, 0, 0,
                0, 0.04, 0, 0, 0,
                0, 0, 0.04, 0, 0,
                0, 0, 0, 0.04, 0,
                0, 0, 0, 0, 0.04,
            ],
            degreesOfFreedom: 5, scale: 4
        )
        _ = DiscountDLM.step(
            &state, spec: spec, observation: DLMObservation(value: 58, phase: nil), mask: .all, processNoiseMultiplier: 1
        )
        #expect(Array(state.mean[1...]) == [0.4, -0.2, 0.1, 0.05])
        // 协方差按 S 的更新缩放（W&H 4.6），Fourier 块与水平之间不产生相关。
        for j in 1..<5 {
            #expect(state.covariance[j] == 0)
        }
    }

    @Test("相位已知的夜：观测把残差按 F 分到 Fourier 系数上（与锚定相位对拍）")
    func knownPhaseLearns() {
        let spec = DLMSpec(blocks: [.level(discount: 1), block], varianceDiscount: 1, robustDF: .infinity, residualClip: 3)
        var state = DLMState(
            prior: [60, 0, 0, 0, 0],
            covariance: [
                1, 0, 0, 0, 0,
                0, 1, 0, 0, 0,
                0, 0, 1, 0, 0,
                0, 0, 0, 1, 0,
                0, 0, 0, 0, 1,
            ],
            degreesOfFreedom: 5, scale: 1
        )
        _ = DiscountDLM.step(
            &state, spec: spec, observation: DLMObservation(value: 61, phase: 0), mask: .all, processNoiseMultiplier: 1
        )
        // φ = 0：F = [1, 1, 0, 1, 0] → 余弦分量学到正值、正弦分量不动。
        #expect(state.mean[1] > 0)
        #expect(state.mean[2] == 0)
        #expect(state.mean[3] > 0)
        #expect(state.mean[4] == 0)
    }

    @Test("男性档案不建 Fourier（不变）；女性有经期记录时锚定规则建 anchoredFourier、旧规则建旋转块，维数与先验相同")
    func layout() {
        for key in [FeatureKey.lnRMSSD, .sleepRHR] {
            let male = FeatureModelSpecs.spec(for: key, profile: MenstrualFixtures.male, fourier: .anchoredRegression)
            #expect(!male.blocks.contains { if case .anchoredFourier = $0 { true } else if case .fourier = $0 { true } else { false } })
            let untracked = FeatureModelSpecs.spec(for: key, profile: MenstrualFixtures.untrackedFemale, fourier: .anchoredRegression)
            #expect(untracked.blocks == male.blocks)
            let anchored = FeatureModelSpecs.spec(for: key, profile: MenstrualFixtures.female, fourier: .anchoredRegression)
            let rotation = FeatureModelSpecs.spec(for: key, profile: MenstrualFixtures.female, fourier: .rotation)
            #expect(anchored.blocks.last == .anchoredFourier(harmonics: 2, discount: EngineParameters.FeatureModel.fourierDiscount))
            #expect(rotation.blocks.last == .fourier(harmonics: 2, period: 28, discount: EngineParameters.FeatureModel.fourierDiscount))
            #expect(anchored.stateDimension == rotation.stateDimension)
        }
    }

    @Test("三年相位未知（每夜 F = 0）：Fourier 块只按折扣放宽，睡眠 RHR 与 ln rMSSD 的 DLM 始终有限、正定、每天有输出")
    func longUnknownStretchStaysAdmissible() {
        let rows = makeSyntheticRows(days: 1_100, seed: 5)
        let cycle = CycleModel(periodStarts: [], fallbackCycleLengthDays: 28)
        let result = EngineRunner.replay(
            rows: rows, profile: MenstrualFixtures.female, seed: 3, calibrationSimulations: 100, cycle: cycle,
            menstrual: MenstrualTuning(phaseRule: .anchoredCycle, handling: .offsetNoR0)
        )
        #expect(result.outputs.allSatisfy { $0.features[.sleepRHR] != nil && $0.features[.lnRMSSD] != nil })
        #expect(!result.outputs.contains { output in output.degradations.contains { $0.key.hasSuffix("notPositiveDefinite") } })
    }
}
