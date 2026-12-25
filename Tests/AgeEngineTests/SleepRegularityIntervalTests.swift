import Foundation
import ModelEngine
import Testing
@testable import AgeEngine

/// SRI 一项的区间（阶段 7 Task 6，AgeEngine 3.4.0，裁定 R-P7-8、R-P7-A3）：处理方式平移、CI 曲线、有限差分的后验项。
@Suite("AgeIntervalPropagator：SRI 的曲线区间")
struct SleepRegularityIntervalTests {

    private let b = AgeParameters.Gompertz.b
    /// The second factor of sleep regularity: 0.8 since AgeEngine 3.8.0, 0.5 until then.
    private static let weight = 0.8

    private func sriOnly(_ value: Double, posteriorSD: Double = 0) -> AgeInputs {
        AgeInputs(profile: makeProfile(), metrics: [.sleepRegularity: MetricObservation(value: value, posteriorSD: posteriorSD)])
    }

    private func sriContribution(_ inputs: AgeInputs) throws -> MetricContribution {
        try #require(BaselineAgeCalculator.contributions(inputs, b: b, retention: .mid).first { $0.metric == .sleepRegularity })
    }

    @Test("区间：节点 ±5 平移后区间变宽、中心不变")
    func processingShiftWidensAroundUnchangedCenter() throws {
        for value in [70.0, 81, 84, 88, 93] {
            let inputs = sriOnly(value)
            let center = BaselineAgeCalculator.center(inputs)
            // 中心不含平移：就是 s = 0 的曲线。
            #expect(center == SleepRegularityDose.years(sri: value, retention: 0.85, weight: Self.weight, b: b))
            // 只有 r 盒子（s = 0）的系统项：两个 b × r 两端。
            var rOnly: [Double] = []
            for bEnd in [0.085, 0.10] {
                for r in [0.80, 0.90] {
                    rOnly.append(SleepRegularityDose.years(sri: value, retention: r, weight: Self.weight, b: bEnd))
                }
            }
            let systematic = AgeIntervalPropagator.interval(inputs).systematic
            let rMin = try #require(rOnly.min())
            let rMax = try #require(rOnly.max())
            // 变宽：两端都不窄于只有 r 盒子，且整体严格更宽（Q5 以上时往「更好」一侧平移落在平坦段，那一端不动）。
            #expect(systematic.lowerBound <= rMin && systematic.upperBound >= rMax, "\(value)")
            #expect(systematic.upperBound - systematic.lowerBound > rMax - rMin, "\(value)")
            #expect(systematic.contains(center))
            // 盒子 = b 两端 × r 两端 × 平移 {−5, 0, +5} 上的极值（单项、不截断）。
            var box: [Double] = []
            for bEnd in [0.085, 0.10] {
                for r in [0.80, 0.90] {
                    for shift in [-5.0, 0, 5] {
                        box.append(SleepRegularityDose.years(sri: value, retention: r, weight: Self.weight, b: bEnd, curve: .point, shift: shift))
                    }
                }
            }
            #expect(systematic.lowerBound == box.min(), "\(value)")
            #expect(systematic.upperBound == box.max(), "\(value)")
        }
        // 参照处 3.3.0 的系统项是 0…0（偏差 0），3.4.0 因刻度平移不再是。
        let atReference = AgeIntervalPropagator.interval(sriOnly(81)).systematic
        #expect(atReference.lowerBound < 0 && atReference.upperBound > 0)
    }

    @Test("HR CI 半宽：Table 2 的 CI 下沿 / 上沿两条曲线在同一 r、w、b 上取较大的差；参照处为 0")
    func hazardRatioCIHalfWidthUsesConfidenceCurves() throws {
        let contribution = try sriContribution(sriOnly(70))
        let lower = SleepRegularityDose.years(sri: 70, retention: 0.85, weight: Self.weight, b: b, curve: .lowerConfidence, shift: 0)
        let upper = SleepRegularityDose.years(sri: 70, retention: 0.85, weight: Self.weight, b: b, curve: .upperConfidence, shift: 0)
        #expect(lower > contribution.years && upper < contribution.years)
        #expect(AgeIntervalPropagator.hrCIHalfWidth(for: contribution) == max(lower - contribution.years, contribution.years - upper))
        #expect(AgeIntervalPropagator.hrCIHalfWidth(for: try sriContribution(sriOnly(81))) == 0)
    }

    @Test("后验项按有限差分：Q5 中位以上也不为 0（局部斜率是 0），线性段内等于 1.96·SD·斜率")
    func posteriorHalfWidthByFiniteDifference() throws {
        // 93 分在平坦段，SD 3 → 93 − 5.88 = 87.12 落进 Q4–Q5 段，差分不为 0；往上 98.88 仍平坦。
        let flat = sriOnly(93, posteriorSD: 3)
        let flatContribution = try sriContribution(flat)
        let flatWidth = AgeIntervalPropagator.posteriorHalfWidth(for: flatContribution, inputs: flat)
        #expect(flatWidth > 0)
        #expect(flatWidth == abs(SleepRegularityDose.years(sri: 93 - 1.96 * 3, retention: 0.85, weight: Self.weight, b: b) - flatContribution.years))
        // 70 分、SD 1：±1.96 都在 Q1–Q2 段内 → 1.96 × 1 × r·w·|斜率| / b。
        let linear = sriOnly(70, posteriorSD: 1)
        let slope = log(0.80) / (75.62 - 65.10)
        #expect(isApproximatelyEqual(
            AgeIntervalPropagator.posteriorHalfWidth(for: try sriContribution(linear), inputs: linear),
            1.96 * 0.85 * Self.weight * abs(slope) / b, tolerance: 1e-12
        ))
    }
}
