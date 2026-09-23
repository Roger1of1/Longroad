import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 规格 6.4 区间五源传播：r 盒子 × b 两端的系统项、平方和统计项、VO2 max 偏置、高血压上界、典型回归夹具。
@Suite("AgeIntervalPropagator")
struct AgeIntervalPropagatorTests {

    private let b = AgeParameters.Gompertz.b

    // MARK: - 系统项

    @Test("系统项端点：单指标正偏离（RHR 70）只有一个 r 在动，端点即 r 两端 × b 两端，中心在其内")
    func systematicCornersPositiveDeviation() {
        // 40 岁男只有 RHR 70（偏差 +10 bpm，s = 1）：years = r × 0.6 × ln(1.12) / b。
        // 最小角 = r low 0.65 × b 0.10 = 0.65 × 0.6 × 0.1133287 / 0.10 = 0.441982
        // 最大角 = r high 1.0 × b 0.085 = 1.0 × 0.6 × 0.1133287 / 0.085 = 0.799967
        // 中心   = r mid 0.75 × b 0.09 = 0.566644
        let inputs = AgeInputs(profile: makeProfile(), metrics: [.sleepRHR: observation(70)])
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, 0.65 * 0.6 * log(1.12) / 0.10, tolerance: 1e-9))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, 1.0 * 0.6 * log(1.12) / 0.085, tolerance: 1e-9))
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, 0.44198, tolerance: 1e-4))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, 0.79997, tolerance: 1e-4))
        let center = BaselineAgeCalculator.center(inputs)
        #expect(isApproximatelyEqual(center, 0.56664, tolerance: 1e-4))
        #expect(interval.systematic.contains(center))
    }

    @Test("系统项端点：单指标负偏离（RHR 50）符号翻转，中心在其内")
    func systematicCornersNegativeDeviation() {
        // 偏差 −10 bpm：符号翻转，min 是 r high × b 0.085 角，max 是 r low × b 0.10 角。
        let inputs = AgeInputs(profile: makeProfile(), metrics: [.sleepRHR: observation(50)])
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -1.0 * 0.6 * log(1.12) / 0.085, tolerance: 1e-9))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, -0.65 * 0.6 * log(1.12) / 0.10, tolerance: 1e-9))
        let center = BaselineAgeCalculator.center(inputs)
        #expect(isApproximatelyEqual(center, -0.56664, tolerance: 1e-4))
        #expect(interval.systematic.contains(center))
    }

    @Test("系统项含收缩与 ±10 截断（70 岁极端输入上端被截到 10）")
    func systematicCornersAreClampedAndShrunk() {
        let inputs = AgeInputs(
            profile: makeProfile(ageYears: 70),
            metrics: [.vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60),
                      .walkingSpeed: observation(0.8), .systolicBP: observation(200)]
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(interval.systematic.upperBound == 10)
        #expect(interval.systematic.lowerBound <= 10)
        #expect(interval.systematic.contains(BaselineAgeCalculator.center(inputs)))
    }

    @Test("正负混合但只有一侧的 r 在动（SBP 的 r 恒 1.0）：盒子极值与四角重合，中心在其内")
    func systematicContainsCenterWithMixedSigns() {
        // VO2 max 60 与 RHR 50 偏年轻（r 可动），SBP 150 偏老（r 恒 1.0）。负项全取 r 低端就是「全 low」角、全取高端就是「全 high」角，
        // 所以与 3.1.0 的四角结果相同：[−1.15934, −0.32310]（Python 按同一表达式复算），中心 −0.59172。
        let inputs = AgeInputs(
            profile: makeProfile(),
            metrics: [.vo2Max: observation(60), .systolicBP: observation(150), .sleepRHR: observation(50)],
            vo2MaxCalibrationOffset: 0
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        let center = BaselineAgeCalculator.center(inputs)
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -1.15934, tolerance: 1e-5))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, -0.32310, tolerance: 1e-5))
        #expect(isApproximatelyEqual(center, -0.59172, tolerance: 1e-5))
        #expect(interval.systematic.contains(center))
        #expect(interval.lower <= center && center <= interval.upper)
    }

    @Test("r 盒子按贡献符号逐项取端：VO2 好、RHR 与 SRI 差时「指标重叠」不再被四角互相抵消（3.2.0）")
    func systematicBoxTakesPerTermExtremes() {
        // 40 岁男（s = 1），VO2 55（已校准，HUNT 参照 48.15 → +6.85 mL = +1.95714 MET，偏年轻）、RHR 66（+6 bpm，偏老）、SRI 70（−10 分，偏老）。
        // 每项 = r × w × ln(HR) / b / unit × 偏差：
        //   b 0.085：VO2 r 0.85 → −1.63533、r 1.0 → −1.92392；RHR r 0.65 → +0.31199、r 1.0 → +0.47998；SRI r 0.80 → +0.65535、r 0.90 → +0.73727
        //   b 0.10 ：VO2 −1.39003 / −1.63533；RHR +0.26519 / +0.40798；SRI +0.55705 / +0.62668
        // 最小 = 负项取高端 + 正项取低端：b 0.085 → −1.92392 + 0.31199 + 0.65535 = −0.95658；b 0.10 → −0.81310
        // 最大 = 负项取低端 + 正项取高端：b 0.085 → −1.63533 + 0.47998 + 0.73727 = −0.41808；b 0.10 → −0.35537
        // → 系统项 [−0.95658, −0.35537]，宽 0.601。3.1.0 的四角（五个 r 同时取 low / high）只有 [−0.70667, −0.56780]，宽 0.139。
        let inputs = AgeInputs(
            profile: makeProfile(),
            metrics: [.vo2Max: observation(55), .sleepRHR: observation(66), .sleepRegularity: observation(70)],
            vo2MaxCalibrationOffset: 0
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -0.956585, tolerance: 1e-6))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, -0.355372, tolerance: 1e-6))
        // 端点就是逐项取端的和（同一表达式重算），且严格宽于四角。
        var corners: [Double] = []
        for bEnd in [0.085, 0.10] {
            for set in [RetentionSet.low, .high] {
                corners.append(BaselineAgeCalculator.center(inputs, b: bEnd, retention: set))
            }
        }
        #expect(interval.systematic.lowerBound < (corners.min() ?? 0) - 0.2)
        #expect(interval.systematic.upperBound > (corners.max() ?? 0) + 0.2)
        let center = BaselineAgeCalculator.center(inputs)
        #expect(isApproximatelyEqual(center, -0.637722, tolerance: 1e-6))
        #expect(interval.systematic.contains(center))
    }

    // MARK: - 统计项

    @Test("统计半宽按平方和合成并乘收缩：两指标各 hw 3、4 → 5 × s")
    func statisticalHalfWidthCombinesInQuadrature() {
        // 直接钉住合成规则：√(3² + 4²) = 5，乘 s = 0.7 → 3.5。
        #expect(isApproximatelyEqual(AgeIntervalPropagator.statisticalHalfWidth(components: [3, 4], shrinkage: 0.7), 3.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(AgeIntervalPropagator.statisticalHalfWidth(components: [3, 0, 4, 0], shrinkage: 1.0), 5, tolerance: 1e-12))
        #expect(AgeIntervalPropagator.statisticalHalfWidth(components: [], shrinkage: 0.7) == 0)

        // 再从输入端走一遍：70 岁男（s 0.7），RHR 与 SRI 都在参照点（偏差 0 → hw_HRCI = 0），后验 SD 配成 hw_post 恰为 3 与 4。
        // hw_post = 1.96 × SD × |r · w · yearsPerUnit|：RHR r 0.75 w 0.6，SRI r 0.85 w 0.5。
        let rhrScale = abs(0.75 * 0.6 * BaselineAgeCalculator.yearsPerUnit(for: .sleepRHR, b: b))
        let sriScale = abs(0.85 * 0.5 * BaselineAgeCalculator.yearsPerUnit(for: .sleepRegularity, b: b))
        let inputs = AgeInputs(
            profile: makeProfile(ageYears: 70),
            metrics: [
                .sleepRHR: MetricObservation(value: 60, posteriorSD: 3 / (1.96 * rhrScale)),
                .sleepRegularity: MetricObservation(value: 80, posteriorSD: 4 / (1.96 * sriScale)),
            ]
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(isApproximatelyEqual(interval.statisticalHalfWidth, 3.5, tolerance: 1e-9))
        #expect(interval.systematic == 0...0)
        #expect(interval.biasHalfWidth == 0)
        #expect(isApproximatelyEqual(interval.lower, -3.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(interval.upper, 3.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(interval.halfWidth, 3.5, tolerance: 1e-9))
    }

    @Test("HR CI 半宽取两侧较大者；VO2 max 的后验半宽按 mL/kg/min 换算")
    func hrCIAndPosteriorHalfWidths() {
        // 40 岁男 VO2 max 55（HUNT 40 岁参照 48.15 → 偏差 +6.85 mL = 1.957 MET），r 0.9 w 0.6。
        // years(HR) = 0.54 × ln(HR) / 0.09 × 1.957：HR 0.84 → −2.0475；0.87 → −1.6353；0.90 → −1.2374。
        // 两侧差 0.4121（下侧）与 0.3979（上侧）→ 取 0.4121。
        let inputs = AgeInputs(profile: makeProfile(), metrics: [.vo2Max: MetricObservation(value: 55, posteriorSD: 2.0)])
        let contributions = BaselineAgeCalculator.contributions(inputs, b: b, retention: .mid)
        let vo2 = contributions[0]
        #expect(vo2.metric == .vo2Max)
        let unitDeviation = vo2.deviation / 3.5
        let lowSide = abs(0.54 * log(0.84) / b * unitDeviation - vo2.years)
        let highSide = abs(0.54 * log(0.90) / b * unitDeviation - vo2.years)
        #expect(lowSide > highSide)
        #expect(isApproximatelyEqual(AgeIntervalPropagator.hrCIHalfWidth(for: vo2), lowSide, tolerance: 1e-12))
        #expect(isApproximatelyEqual(AgeIntervalPropagator.hrCIHalfWidth(for: vo2), 0.41207, tolerance: 1e-4))
        // hw_post = 1.96 × 2.0 × |0.54 × (−1.547356) / 3.5| = 0.93584
        #expect(isApproximatelyEqual(AgeIntervalPropagator.posteriorHalfWidth(for: vo2, inputs: inputs), 0.93584, tolerance: 1e-4))
    }

    @Test("灰项（缺失 / stale）不进统计项")
    func greyedMetricsContributeNothing() {
        let stale = AgeInputs(profile: makeProfile(), metrics: [.vo2Max: MetricObservation(value: 55, posteriorSD: 50, isStale: true)])
        let interval = AgeIntervalPropagator.interval(stale)
        #expect(interval.statisticalHalfWidth == 0)
        #expect(interval.systematic == 0...0)
        #expect(interval.biasHalfWidth == 0, "stale 的 VO2 max 不在算，也不加偏置")
    }

    // MARK: - 偏置与高血压

    @Test("VO2 max 未校准加 2.6 偏置、校准后为 0")
    func vo2MaxBias() {
        let uncalibrated = AgeInputs(profile: makeProfile(), metrics: [.vo2Max: observation(50)])
        let calibrated = AgeInputs(profile: makeProfile(), metrics: [.vo2Max: observation(50)], vo2MaxCalibrationOffset: 0)
        let withoutVO2 = AgeInputs(profile: makeProfile(), metrics: [.sleepRHR: observation(58)])
        let a = AgeIntervalPropagator.interval(uncalibrated)
        let c = AgeIntervalPropagator.interval(calibrated)
        #expect(a.biasHalfWidth == AgeParameters.Metric.VO2Max.uncalibratedBiasYears)
        #expect(a.biasHalfWidth == 2.6)
        #expect(c.biasHalfWidth == 0)
        #expect(AgeIntervalPropagator.interval(withoutVO2).biasHalfWidth == 0)
        // 偏置对称加在两端；其余分项相同
        #expect(a.systematic == c.systematic)
        #expect(a.statisticalHalfWidth == c.statisticalHalfWidth)
        #expect(isApproximatelyEqual(a.lower, c.lower - 2.6, tolerance: 1e-12))
        #expect(isApproximatelyEqual(a.upper, c.upper + 2.6, tolerance: 1e-12))
    }

    @Test("高血压事件只加上界 2：lower 不变")
    func hypertensionExtendsUpperOnly() {
        let base = AgeInputs(profile: makeProfile(), metrics: [.systolicBP: observation(135)])
        let flagged = AgeInputs(profile: makeProfile(), metrics: [.systolicBP: observation(135)], hasRecentHypertensionEvent: true)
        let a = AgeIntervalPropagator.interval(base)
        let h = AgeIntervalPropagator.interval(flagged)
        #expect(a.hypertensionUpperExtension == 0)
        #expect(h.hypertensionUpperExtension == 2)
        #expect(h.lower == a.lower)
        #expect(isApproximatelyEqual(h.upper, a.upper + 2, tolerance: 1e-12))
        #expect(BaselineAgeCalculator.center(flagged) == BaselineAgeCalculator.center(base), "不改中心值")
    }

    // MARK: - 回归夹具

    @Test("典型输入的半宽落在 2–3 岁（规格 6.4 回归夹具）")
    func typicalInputsHalfWidth() {
        // 40 岁男、VO2 max 55（校准偏置 0）、RHR 52、SRI 88、步速 1.4（w 0）、SBP 112；后验 SD 2.0 / 1.5 / 3.0 / 0.05 / 5.0。
        // 中心 −3.36247；系统 [−3.94541, −2.86220]；统计 1.49711；偏置 0 → [−5.44252, −1.36510]，半宽 2.03871。
        // 3.2.0 按 r 盒子重算：四个在算的项全是负贡献（偏年轻），逐项取端的最小 = 全取 r 高端、最大 = 全取 r 低端，
        // 与 3.1.0 的四角逐位相同（Python 按同一表达式复算，位模式一致），所以夹具数值不变。
        let interval = AgeIntervalPropagator.interval(makeTypicalInputs())
        #expect((2.0...3.0).contains(interval.halfWidth))
        #expect(isApproximatelyEqual(interval.halfWidth, 2.03871, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.lower, -5.44252, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.upper, -1.36510, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -3.94541, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, -2.86220, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.statisticalHalfWidth, 1.49711, tolerance: 1e-3))
        #expect(interval.biasHalfWidth == 0)
        #expect(isApproximatelyEqual(BaselineAgeCalculator.center(makeTypicalInputs()), -3.36247, tolerance: 1e-3))
    }

    @Test("同一典型输入未校准 VO2 max 时半宽 4.64（= 2.03871 + 2.6）：偏置线性相加把典型用户推出 2–3（记录事实，见报告）")
    func typicalInputsUncalibratedHalfWidth() {
        // 3.2.0 重算：系统项与统计项同上（五项同号，r 盒子与四角重合），只多 ±2.6 偏置；旧标题的「3.55」与断言不符，按断言改正。
        let calibrated = makeTypicalInputs()
        let uncalibrated = AgeInputs(profile: calibrated.profile, metrics: calibrated.metrics)
        let interval = AgeIntervalPropagator.interval(uncalibrated)
        #expect(isApproximatelyEqual(interval.halfWidth, 2.03871 + 2.6, tolerance: 1e-3))
    }

    @Test("确定性：同一输入两次传播逐位相同")
    func deterministic() {
        let a = AgeIntervalPropagator.interval(makeTypicalInputs())
        let b = AgeIntervalPropagator.interval(makeTypicalInputs())
        #expect(a == b)
        #expect(a.lower.bitPattern == b.lower.bitPattern && a.upper.bitPattern == b.upper.bitPattern)
    }

    @Test("传入现成的 mid 贡献与自己算逐位相同")
    func midContributionsOverloadIsBitwiseIdentical() {
        let inputs = makeTypicalInputs()
        let mid = BaselineAgeCalculator.contributions(inputs, b: b, retention: .mid)
        let reused = AgeIntervalPropagator.interval(inputs, midContributions: mid)
        let direct = AgeIntervalPropagator.interval(inputs)
        #expect(reused == direct)
        #expect(reused.lower.bitPattern == direct.lower.bitPattern && reused.upper.bitPattern == direct.upper.bitPattern)
    }
}
