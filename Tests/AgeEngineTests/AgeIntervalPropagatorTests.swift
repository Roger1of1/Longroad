import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 规格 6.4 区间五源传播：r 盒子 × b 两端的系统项、平方和统计项、VO2 max 偏置、典型回归夹具（AgeEngine 3.7.0 起没有高血压上界）。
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

    @Test("系统项含收缩与 ±10 截断（50 岁极端输入上端被截到 10）")
    func systematicCornersAreClampedAndShrunk() {
        // 50 岁男（s 0.9）四项都在不利极端：r 高端、b 0.085 的 Σ 超过 10 / 0.9，上端截到 10（`BaselineAgeCalculatorTests.totalClamp`）。
        let inputs = AgeInputs(
            profile: makeProfile(ageYears: 50),
            metrics: [.vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60),
                      .walkingSpeed: observation(0.8)]
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(interval.systematic.upperBound == 10)
        #expect(interval.systematic.lowerBound <= 10)
        #expect(interval.systematic.contains(BaselineAgeCalculator.center(inputs)))
    }

    @Test("各项同号（VO2 max 60 与 RHR 50 都偏年轻）：盒子极值就是四角，与 center(b:retention:) 的两个角逐位相同，中心在其内")
    func systematicEqualsCornersWithSameSigns() {
        // 两项都为负：最小 = 两项都取 r 高端、b 0.085 的角；最大 = 都取 r 低端、b 0.10 的角（Python 按同一表达式复算）：
        // [−4.128214, −2.846640]，中心 −3.395653。3.6.0 的这个测试用 SBP 150（r 恒 1.0）造「只有一侧的 r 在动」；3.7.0 起每项的 r 都可动。
        let inputs = AgeInputs(
            profile: makeProfile(),
            metrics: [.vo2Max: observation(60), .sleepRHR: observation(50)],
            vo2MaxCalibrationOffset: 0
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        let center = BaselineAgeCalculator.center(inputs)
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -4.128214, tolerance: 1e-6))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, -2.846640, tolerance: 1e-6))
        #expect(interval.systematic.lowerBound.bitPattern == BaselineAgeCalculator.center(inputs, b: 0.085, retention: .high).bitPattern)
        #expect(interval.systematic.upperBound.bitPattern == BaselineAgeCalculator.center(inputs, b: 0.10, retention: .low).bitPattern)
        #expect(isApproximatelyEqual(center, -3.395653, tolerance: 1e-6))
        #expect(interval.systematic.contains(center))
        #expect(interval.lower <= center && center <= interval.upper)
    }

    @Test("r 盒子按贡献符号逐项取端：VO2 好、RHR 与 SRI 差时「指标重叠」不再被四角互相抵消（3.2.0）")
    func systematicBoxTakesPerTermExtremes() {
        // 40 岁男（s = 1），VO2 55（已校准，HUNT 参照 48.15 → +6.85 mL = +1.95714 MET，偏年轻）、RHR 66（+6 bpm，偏老）、SRI 70（偏老）。
        // 线性两项 = r × w × ln(HR) / b / unit × 偏差：
        //   b 0.085：VO2 r 0.85 → −1.63533、r 1.0 → −1.92392；RHR r 0.65 → +0.31199、r 1.0 → +0.47998
        //   b 0.10 ：VO2 −1.39003 / −1.63533；RHR +0.26519 / +0.40798
        // SRI（3.4.0 曲线）= r × 0.5 × (ln HR(70 − s) − ln HR(81)) / b，r ∈ {0.80, 0.90} × 处理方式平移 s ∈ {−5, 0, +5}：
        //   b 0.085：[+0.36605（r 0.80、s +5，求值在 65 → Q1 平坦）, +1.52353（r 0.90、s −5，求值在 75）]
        //   b 0.10 ：[+0.31114, +1.29500]
        // 最小 = 负项取高端 + 正项取低端：b 0.085 → −1.92392 + 0.31199 + 0.36605 = −1.24588；b 0.10 → −1.05900
        // 最大 = 负项取低端 + 正项取高端：b 0.085 → −1.63533 + 0.47998 + 1.52353 = +0.36818；b 0.10 → +0.31295
        // → 系统项 [−1.245884, +0.368179]（全精度）。3.1.0 的四角（各 r 同时取 low / high、不含平移）严格在里面。
        let inputs = AgeInputs(
            profile: makeProfile(),
            metrics: [.vo2Max: observation(55), .sleepRHR: observation(66), .sleepRegularity: observation(70)],
            vo2MaxCalibrationOffset: 0
        )
        let interval = AgeIntervalPropagator.interval(inputs)
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -1.245884, tolerance: 1e-6))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, 0.368179, tolerance: 1e-6))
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
        // 中心：VO2 −1.635335 + RHR +0.339986 + SRI 0.85 × 0.5 × (ln HR(70) − ln HR(81)) / 0.09 = +0.868147 → −0.427202
        #expect(isApproximatelyEqual(center, -0.427202, tolerance: 1e-6))
        #expect(interval.systematic.contains(center))
    }

    // MARK: - 统计项

    @Test("统计半宽按平方和合成并乘收缩：两指标各 hw 3、4 → 5 × s")
    func statisticalHalfWidthCombinesInQuadrature() {
        // 直接钉住合成规则：√(3² + 4²) = 5，乘 s = 0.7 → 3.5。
        #expect(isApproximatelyEqual(AgeIntervalPropagator.statisticalHalfWidth(components: [3, 4], shrinkage: 0.7), 3.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(AgeIntervalPropagator.statisticalHalfWidth(components: [3, 0, 4, 0], shrinkage: 1.0), 5, tolerance: 1e-12))
        #expect(AgeIntervalPropagator.statisticalHalfWidth(components: [], shrinkage: 0.7) == 0)

        // 再从输入端走一遍：70 岁男（s 0.7），RHR 与步速都在参照点（偏差 0 → hw_HRCI = 0），后验 SD 配成 hw_post 恰为 3 与 4。
        // hw_post = 1.96 × SD × |r · w · yearsPerUnit|：RHR r 0.75 w 0.6，步速（≥ 65 岁）r 0.55 w 0.5。
        //（SRI 3.4.0 起在参照点也有处理方式平移的系统项，不再用它做「系统项为 0」的例子。）
        let rhrScale = abs(0.75 * 0.6 * BaselineAgeCalculator.yearsPerUnit(for: .sleepRHR, b: b))
        let speedScale = abs(0.55 * 0.5 * BaselineAgeCalculator.yearsPerUnit(for: .walkingSpeed, b: b))
        let inputs = AgeInputs(
            profile: makeProfile(ageYears: 70),
            metrics: [
                .sleepRHR: MetricObservation(value: 60, posteriorSD: 3 / (1.96 * rhrScale)),
                .walkingSpeed: MetricObservation(value: 1.3, posteriorSD: 4 / (1.96 * speedScale)),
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

    // MARK: - 偏置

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

    @Test("区间只有三个来源（AgeEngine 3.7.0 起没有高血压上界）：两端对称地由系统项、统计项与偏置合成")
    func endpointsHaveThreeSources() {
        for inputs in [makeTypicalInputs(), AgeInputs(profile: makeProfile(ageYears: 66), metrics: [.vo2Max: observation(30)])] {
            let interval = AgeIntervalPropagator.interval(inputs)
            #expect(interval.lower == interval.systematic.lowerBound - interval.statisticalHalfWidth - interval.biasHalfWidth)
            #expect(interval.upper == interval.systematic.upperBound + interval.statisticalHalfWidth + interval.biasHalfWidth)
        }
    }

    // MARK: - 回归夹具

    @Test("典型输入（四项）的半宽 1.63 岁，在规格 6.4 的「校准后约 ±1–2 岁」里（回归夹具；AgeEngine 3.7.0）")
    func typicalInputsHalfWidth() {
        // 40 岁男、VO2 max 55（校准偏置 0）、RHR 52、SRI 88、步速 1.4（w 0）；后验 SD 2.0 / 1.5 / 3.0 / 0.05。
        // 3.3.0（另有 SBP 112、SD 5.0）：中心 −3.36247；系统 [−3.94541, −2.86220]；统计 1.49711 → [−5.44252, −1.36510]，半宽 2.03871。
        // 3.4.0–3.6.0（SRI 走 Windred 五分位曲线、参照 81；仍有 SBP 112）：中心 −3.10943；系统 [−3.72034, −2.49377]；统计 1.45322
        // → [−5.17356, −1.04055]，半宽 2.06651。
        // 3.7.0 没有血压一项。SBP 112 的年数在 b 0.09 是 1.0 × 0.5 × 0.186929 × (−8) = −0.747716（b 0.085 −0.791699、b 0.10 −0.672944，
        // r 恒 1.0；各项同号，所以系统项的下端在 b 0.085、上端在 b 0.10），它的 hw_HRCI 0.342557 与 hw_post 0.915952 也离开平方和：
        // 中心 −3.10943 + 0.747716 = −2.36171；系统 [−3.72034 + 0.791699, −2.49377 + 0.672944] = [−2.92864, −1.82082]；
        // 统计 √(1.45322² − 0.342557² − 0.915952²) = 1.07496 → [−4.00360, −0.74587]，半宽 1.62887（Python 独立复算同值）。
        // 规格 6.4 原写「典型 ±2–3」，是带血压计读数的这个夹具给的（没有血压读数的人在 3.6.0 也是 1.63）；3.7.0 起写「校准后约 ±1–2、
        // 没校准约 ±4」，方法页同（`MethodsContentTests.typicalRangeFollowsTheEngine`）。
        let interval = AgeIntervalPropagator.interval(makeTypicalInputs())
        #expect(isApproximatelyEqual(interval.halfWidth, 1.62887, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.lower, -4.00360, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.upper, -0.74587, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.systematic.lowerBound, -2.92864, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.systematic.upperBound, -1.82082, tolerance: 1e-3))
        #expect(isApproximatelyEqual(interval.statisticalHalfWidth, 1.07496, tolerance: 1e-3))
        #expect(interval.biasHalfWidth == 0)
        #expect(isApproximatelyEqual(BaselineAgeCalculator.center(makeTypicalInputs()), -2.36171, tolerance: 1e-3))
    }

    @Test("同一典型输入未校准 VO2 max 时半宽 4.23（= 1.62887 + 2.6）：偏置线性相加（记录事实）")
    func typicalInputsUncalibratedHalfWidth() {
        // 系统项与统计项同上，只多 ±2.6 偏置。
        let calibrated = makeTypicalInputs()
        let uncalibrated = AgeInputs(profile: calibrated.profile, metrics: calibrated.metrics)
        let interval = AgeIntervalPropagator.interval(uncalibrated)
        #expect(isApproximatelyEqual(interval.halfWidth, 1.62887 + 2.6, tolerance: 1e-3))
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
