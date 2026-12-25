import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 规格 13「换算金标准测试」与「版本化常量回归测试」：HR 表 → 年数的每一步与发表值对拍。
@Suite("BaselineAgeCalculator")
struct BaselineAgeCalculatorTests {

    // MARK: - 换算金标准

    @Test("换算列黄金值（b = 0.09）：VO2 −1.5474/MET、RHR +0.12592/bpm、步速 −14.204/(m/s)（SRI 3.4.0 起是曲线，没有每分常数）")
    func yearsPerUnitGoldenValues() {
        // 推导（b = 0.09）：
        // VO2   ln(0.87) / 0.09        = −0.139262 / 0.09        = −1.547356 岁/MET
        // RHR   ln(1.12) / 0.09 / 10   = 0.113329 / 0.09 / 10    = +0.125921 岁/bpm（+1.2592 岁/10 bpm，规格 6.3 写 +1.3）
        // 步速  ln(0.88) / 0.09 / 0.1  = −0.127833 / 0.09 / 0.1  = −14.203708 岁/(m/s)（−1.42 岁/0.1 m/s，规格写 −1.4）
        let b = AgeParameters.Gompertz.b
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .vo2Max, b: b), -1.5474, tolerance: 1e-3))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .sleepRHR, b: b), 0.12592, tolerance: 1e-3))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .walkingSpeed, b: b), -14.204, tolerance: 1e-3))
    }

    @Test("yearsPerUnit 用的是传入的 b，不是常量：b = 0.10 时 VO2 −1.3926/MET")
    func yearsPerUnitUsesPassedB() {
        // ln(0.87) / 0.10 = −1.392621
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .vo2Max, b: 0.10), -1.3926, tolerance: 1e-3))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .sleepRHR, b: 0.085), 0.13333, tolerance: 1e-4))
    }

    @Test("Spiegelhalter 金标准：HR 1.3 在 b 0.10 下为 2.62 岁")
    func spiegelhalterGoldStandard() {
        // Spiegelhalter 2012（BMJ 345:e8223）表：风险比 1.3 ≈ 老 2.6 岁；ln(1.3) / 0.10 = 0.262364 / 0.10 = 2.6236。
        #expect(isApproximatelyEqual(BaselineAgeCalculator.equivalentYears(hazardRatio: 1.3, b: 0.10), 2.62, tolerance: 0.005))
        // 同一 HR 在本引擎 b = 0.09 下：2.6236 × 10 / 9 = 2.9152 岁（写在这里作 b 差异的量级参考，规格 16.1b）。
        #expect(isApproximatelyEqual(BaselineAgeCalculator.equivalentYears(hazardRatio: 1.3, b: 0.09), 2.9152, tolerance: 0.001))
        // HR = 1 → 0 岁；HR < 1 → 负年数
        #expect(BaselineAgeCalculator.equivalentYears(hazardRatio: 1, b: 0.09) == 0)
        #expect(BaselineAgeCalculator.equivalentYears(hazardRatio: 0.87, b: 0.09) < 0)
    }

    // MARK: - 收缩（microlives only since AgeEngine 3.8.0）

    @Test("收缩系数四段与边界：44.99 → 1.0、45 → 0.9、54.99 → 0.9、55 → 0.8、64.99 → 0.8、65 → 0.7、90 → 0.7")
    func shrinkageSegments() {
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 20) == 1.0)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 44.99) == 1.0)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 45) == 0.9)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 54.99) == 0.9)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 55) == 0.8)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 64.99) == 0.8)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 65) == 0.7)
        #expect(BaselineAgeCalculator.shrinkage(ageYears: 90) == 0.7)
    }

    /// Until AgeEngine 3.7.1 the same heart rate was worth 0.7 of its years at 70: the sum was multiplied by s(age). Since 3.8.0 it is not
    /// (preregistration of 25 December 2026, section 2), so the old property holds of the comparison arithmetic only.
    @Test("The same reading is worth the same years at every age: 70 bpm gives a man +0.849965 at 20, 40, 60 and 70 (3.7.1 gave 0.7 of it at 70)")
    func noFactorByAgeOnTheTotal() {
        // 只给睡眠 RHR（权重不随年龄变、参照同性别不随年龄变），70 bpm 男：deviation +10 → 0.75 × 0.9 × 0.125921 × 10 = 0.849965。
        let metrics: [AgeMetric: MetricObservation] = [.sleepRHR: observation(70)]
        func inputs(_ age: Double) -> AgeInputs { AgeInputs(profile: makeProfile(ageYears: age), metrics: metrics) }
        let at40 = BaselineAgeCalculator.center(inputs(40))
        #expect(isApproximatelyEqual(at40, 0.849965, tolerance: 1e-5))
        for age in [20.0, 60, 70] {
            #expect(BaselineAgeCalculator.center(inputs(age)) == at40, "\(age)")
        }
        // 3.7.1: 0.75 × 0.6 × 0.125921 × 10 = 0.566643, and 0.7 of it from 65 on.
        #expect(isApproximatelyEqual(BaselineAgeCalculator.Legacy.center(inputs(40)), 0.566643, tolerance: 1e-5))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.Legacy.center(inputs(70)), 0.7 * 0.566643, tolerance: 1e-5))
    }

    // MARK: - 保留比、权重、参照、截断

    @Test("保留比三集合逐值回归：四指标 × 三集合 12 个数")
    func retentionSets() {
        let expected: [AgeMetric: (low: Double, mid: Double, high: Double)] = [
            .vo2Max: (0.85, 0.90, 1.0),
            .sleepRHR: (0.65, 0.75, 1.0),
            .sleepRegularity: (0.80, 0.85, 0.90),
            .walkingSpeed: (0.50, 0.55, 0.70),
        ]
        for metric in AgeMetric.allCases {
            guard let triple = expected[metric] else {
                Issue.record("缺少 \(metric) 的期望值")
                continue
            }
            #expect(BaselineAgeCalculator.retention(for: metric, set: .low) == triple.low, "\(metric) low")
            #expect(BaselineAgeCalculator.retention(for: metric, set: .mid) == triple.mid, "\(metric) mid")
            #expect(BaselineAgeCalculator.retention(for: metric, set: .high) == triple.high, "\(metric) high")
        }
    }

    @Test("步速权重按年龄三段：49 → 0、50 → 0.3、64 → 0.3、65 → 0.5")
    func walkingSpeedWeightByAge() {
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 49)) == 0)
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 49.99)) == 0)
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 50)) == 0.3)
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 64)) == 0.3)
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 64.99)) == 0.3)
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 65)) == 0.5)
        #expect(BaselineAgeCalculator.weight(for: .walkingSpeed, profile: makeProfile(ageYears: 80)) == 0.5)
    }

    @Test("步速以外的三项权重与年龄无关：VO2 max 0.8、睡眠 RHR 0.9、SRI 0.8（AgeEngine 3.8.0；3.7.1 was 0.6, 0.6, 0.5）")
    func otherWeightsDoNotDependOnAge() {
        for age in [20.0, 59, 60, 65, 80] {
            let profile = makeProfile(ageYears: age)
            #expect(BaselineAgeCalculator.weight(for: .vo2Max, profile: profile) == 0.8)
            #expect(BaselineAgeCalculator.weight(for: .sleepRHR, profile: profile) == 0.9)
            #expect(BaselineAgeCalculator.weight(for: .sleepRegularity, profile: profile) == 0.8)
            #expect(BaselineAgeCalculator.Legacy.weight(for: .vo2Max, profile: profile) == 0.6)
            #expect(BaselineAgeCalculator.Legacy.weight(for: .sleepRHR, profile: profile) == 0.6)
            #expect(BaselineAgeCalculator.Legacy.weight(for: .sleepRegularity, profile: profile) == 0.5)
            #expect(
                BaselineAgeCalculator.Legacy.weight(for: .walkingSpeed, profile: profile)
                    == BaselineAgeCalculator.weight(for: .walkingSpeed, profile: profile)
            )
        }
    }

    @Test("参照点：VO2 max 取 FRIEND 同龄同性别（3.8.0）、RHR 按性别 60/64、SRI 81（3.4.0 起队列中位）、步速 1.3；RHR 覆盖只影响 RHR")
    func references() {
        let male40 = makeProfile(sex: .male, ageYears: 40)
        let female40 = makeProfile(sex: .female, ageYears: 40)
        // Half-way between the anchors at 35 and 45: (42.4 + 37.8) / 2 and (30.2 + 26.7) / 2. HUNT gave 48.15 and 39.2.
        #expect(isApproximatelyEqual(BaselineAgeCalculator.reference(for: .vo2Max, profile: male40), 40.10, tolerance: 1e-12))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.reference(for: .vo2Max, profile: female40), 28.45, tolerance: 1e-12))
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, profile: male40) == 60)
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, profile: female40) == 64)
        #expect(BaselineAgeCalculator.reference(for: .sleepRegularity, profile: male40) == 81)
        #expect(BaselineAgeCalculator.reference(for: .walkingSpeed, profile: male40) == 1.3)

        let overridden = AgeInputs(profile: female40, metrics: [:], sleepRHRReferenceOverride: 58)
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, inputs: overridden) == 58)
        #expect(BaselineAgeCalculator.reference(for: .walkingSpeed, inputs: overridden) == 1.3)
        let plain = AgeInputs(profile: female40, metrics: [:])
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, inputs: plain) == 64)

        // The comparison arithmetic differs in fitness's reference only, the override included.
        #expect(isApproximatelyEqual(BaselineAgeCalculator.Legacy.reference(for: .vo2Max, inputs: overridden), 39.2, tolerance: 1e-12))
        for metric in AgeMetric.allCases where metric != .vo2Max {
            #expect(
                BaselineAgeCalculator.Legacy.reference(for: metric, inputs: overridden)
                    == BaselineAgeCalculator.reference(for: metric, inputs: overridden)
            )
        }
    }

    @Test("按指标截断：区间内原样，区间外取端点")
    func clampedValues() {
        #expect(BaselineAgeCalculator.clampedValue(for: .vo2Max, 10) == 15)
        #expect(BaselineAgeCalculator.clampedValue(for: .vo2Max, 95) == 80)
        #expect(BaselineAgeCalculator.clampedValue(for: .vo2Max, 48.15) == 48.15)
        #expect(BaselineAgeCalculator.clampedValue(for: .sleepRHR, 35) == 40)
        #expect(BaselineAgeCalculator.clampedValue(for: .sleepRHR, 120) == 90)
        #expect(BaselineAgeCalculator.clampedValue(for: .sleepRegularity, 30) == 60)
        #expect(BaselineAgeCalculator.clampedValue(for: .sleepRegularity, 100) == 95)
        #expect(BaselineAgeCalculator.clampedValue(for: .walkingSpeed, 0.2) == 0.8)
        #expect(BaselineAgeCalculator.clampedValue(for: .walkingSpeed, 2.5) == 1.6)
    }

    // MARK: - 贡献与中心值

    @Test("单项贡献公式：RHR 70 bpm 男 → years = r × w × yearsPerUnit × deviation；VO2 的 deviation 先换 MET")
    func contributionFormula() {
        let profile = makeProfile(ageYears: 40)
        let inputs = AgeInputs(profile: profile, metrics: [.sleepRHR: observation(70), .vo2Max: observation(33.10)])
        let contributions = BaselineAgeCalculator.contributions(inputs, b: 0.09, retention: .mid)
        let rhr = contributions[1]
        #expect(rhr.metric == .sleepRHR && !rhr.isGreyed)
        #expect(rhr.deviation == 10 && rhr.weight == 0.9 && rhr.retention == 0.75)
        // 0.75 × 0.9 × 0.125921 × 10 = 0.849965
        #expect(isApproximatelyEqual(rhr.years, 0.849965, tolerance: 1e-5))
        let vo2 = contributions[0]
        // 33.10 − 40.10 = −7 mL/kg/min = −2 MET → 0.9 × 0.8 × (−1.547356) × (−2) = +2.228193
        #expect(isApproximatelyEqual(vo2.deviation, -7, tolerance: 1e-12))
        #expect(isApproximatelyEqual(vo2.years, 2.228193, tolerance: 1e-5))
        // 集合切换只改 r：low 集合 RHR 0.65 → 0.736636
        let low = BaselineAgeCalculator.contributions(inputs, b: 0.09, retention: .low)[1]
        #expect(low.retention == 0.65)
        #expect(isApproximatelyEqual(low.years, 0.65 * 0.9 * 0.1259208 * 10, tolerance: 1e-6))
    }

    @Test("VO2 max 校准偏置加在观测值上再截断：42 + 6 → deviation +7.9；无偏置 → +1.9")
    func vo2CalibrationOffset() {
        let profile = makeProfile(ageYears: 40)
        let calibrated = AgeInputs(profile: profile, metrics: [.vo2Max: observation(42)], vo2MaxCalibrationOffset: 6)
        let raw = AgeInputs(profile: profile, metrics: [.vo2Max: observation(42)])
        let c = BaselineAgeCalculator.contributions(calibrated, b: 0.09, retention: .mid)[0]
        let r = BaselineAgeCalculator.contributions(raw, b: 0.09, retention: .mid)[0]
        #expect(isApproximatelyEqual(c.deviation, 7.9, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c.years, -2.514675, tolerance: 1e-5))
        #expect(isApproximatelyEqual(r.deviation, 1.9, tolerance: 1e-12))
        #expect(isApproximatelyEqual(r.years, -0.604795, tolerance: 1e-5))
        // 偏置把值推出区间时按截断后的值算：78 + 6 = 84 → 80 → deviation 39.90
        let overflow = AgeInputs(profile: profile, metrics: [.vo2Max: observation(78)], vo2MaxCalibrationOffset: 6)
        #expect(isApproximatelyEqual(BaselineAgeCalculator.contributions(overflow, b: 0.09, retention: .mid)[0].deviation, 39.90, tolerance: 1e-12))
    }

    /// Both columns: the same people (one SD better than *their* reference) under 3.8.0, and under the arithmetic of 3.7.1, whose values are
    /// the ones this test pinned until then. More people, with the raw readings held fixed, are in `BodyAgeExpectedValuesTests`.
    @Test("全部指标处于有利 1 SD 时的总偏移：40 岁男 −3.428716，70 岁男 −4.209919（AgeEngine 3.8.0；3.7.1 was −2.449803 and −2.261705）")
    func allMetricsOneSDFavourable() {
        // 有利 1 SD（Correlation.populationSD）：VO2 +7.0、RHR −8、SRI +12、步速 +0.2。mid 集合，b 0.09。
        // 40 岁男（步速 w 0），3.8.0：
        //   VO2  0.90 × 0.8 × (−1.547356) × 2      = −2.228193
        //   RHR  0.75 × 0.9 × 0.125921 × (−8)      = −0.679972
        //   SRI  81 + 12 = 93 在 Q5 中位 89.80 以上（平坦）：0.85 × 0.8 × (ln 0.70 − ln HR(81)) / 0.09 = −0.520550
        //        ln HR(81) = ln 0.75 + (ln 0.72 − ln 0.75) × 0.01 / 4.23
        //   步速 w = 0                             =  0
        //   Σ = −3.428716
        // 70 岁男（步速 w 0.5）：步速 0.55 × 0.5 × (−14.203708) × 0.2 = −0.781204 → Σ = −4.209919
        // 3.7.1 on the same distances from its own reference: −1.671145 − 0.453315 − 0.325344 = −2.449803 at 40;
        // (−2.449803 − 0.781204) × s(70) 0.7 = −2.261705 at 70.
        let sd = AgeParameters.Correlation.populationSD
        func inputs(age: Double, vo2Reference: Double) -> AgeInputs {
            AgeInputs(profile: makeProfile(sex: .male, ageYears: age), metrics: [
                .vo2Max: observation(vo2Reference + sd[0]),
                .sleepRHR: observation(60 - sd[1]),
                .sleepRegularity: observation(AgeParameters.Metric.SleepRegularity.reference + sd[4]),
                .walkingSpeed: observation(1.3 + sd[3]),
            ])
        }
        typealias Friend = AgeParameters.Norms
        for (age, expected) in [(40.0, -3.428716), (70, -4.209919)] {
            let center = BaselineAgeCalculator.center(inputs(age: age, vo2Reference: Friend.vo2Max(sex: .male, ageYears: age)))
            #expect(isApproximatelyEqual(center, expected, tolerance: 1e-5), "\(age): \(center)")
        }
        for (age, expected) in [(40.0, -2.449803), (70, -2.261705)] {
            let center = BaselineAgeCalculator.Legacy.center(inputs(age: age, vo2Reference: Friend.Legacy.vo2Max(sex: .male, ageYears: age)))
            #expect(isApproximatelyEqual(center, expected, tolerance: 1e-5), "3.7.1, \(age): \(center)")
        }
    }

    @Test("总偏移截断 ±10：极端输入两端各钉一次")
    func totalClamp() {
        // 50 岁男全部不利极端（VO2 15、RHR 90、SRI 60、步速 0.8；步速 w 0.3）：
        //   VO2 (15 − 35.20)/3.5 = −5.771 MET → +6.429929；RHR +2.549895；SRI（Q1 以下平坦）+2.174327；步速 +1.171806
        //   Σ = +12.325957 → 10。
        let worst = AgeInputs(profile: makeProfile(ageYears: 50), metrics: [
            .vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60), .walkingSpeed: observation(0.8),
        ])
        #expect(BaselineAgeCalculator.center(worst) == 10)
        // 70 岁女全部有利极端（VO2 80、RHR 40、SRI 95（Q5 以上平坦）、步速 1.6）：
        //   VO2 (80 − 19.15)/3.5 = +17.386 MET → −19.369364；RHR 40 − 64 → −2.039916；SRI −0.520550；步速 −1.171806
        //   Σ = −23.101637 → −10。
        let profile70 = makeProfile(sex: .female, ageYears: 70)
        let best = AgeInputs(profile: profile70, metrics: [
            .vo2Max: observation(80), .sleepRHR: observation(40), .sleepRegularity: observation(95), .walkingSpeed: observation(1.6),
        ])
        #expect(BaselineAgeCalculator.center(best) == -10)
        // 超出截断区间的输入值也先按指标截断：VO2 5 与 15 结果相同
        let below = AgeInputs(profile: profile70, metrics: [.vo2Max: observation(5)])
        let floor = AgeInputs(profile: profile70, metrics: [.vo2Max: observation(15)])
        #expect(BaselineAgeCalculator.center(below) == BaselineAgeCalculator.center(floor))
        // 40 岁男不利极端（步速 w 0）：Σ = 7.989664 + 2.549895 + 2.174327 = 12.713886 → 10
        let worst40 = AgeInputs(profile: makeProfile(ageYears: 40), metrics: [
            .vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60),
        ])
        #expect(BaselineAgeCalculator.center(worst40) == 10)
    }

    /// Until 3.7.1 this place pinned the order "first shrink, then clamp" on a man of 70 (Σ −12.84 × 0.7 = −8.99). There is no factor left
    /// to order; what is left to pin is that the sum is taken as it is.
    @Test("Inside the cap the centre is the plain sum of the terms, at 70 as at 40: −6.342619 for a fit man of 70")
    func centerIsThePlainSum() {
        // 70 岁男，VO2 40（(40 − 26.30)/3.5 = +3.914 MET → −4.360892）+ RHR 52（−0.679972）+ SRI 93（−0.520550）+ 步速 1.5（−0.781204）
        let inputs = AgeInputs(profile: makeProfile(ageYears: 70), metrics: [
            .vo2Max: observation(40), .sleepRHR: observation(52), .sleepRegularity: observation(93), .walkingSpeed: observation(1.5),
        ])
        let contributions = BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
        let center = BaselineAgeCalculator.center(inputs)
        #expect(center == contributions.reduce(0) { $0 + $1.years })
        #expect(isApproximatelyEqual(center, -6.342619, tolerance: 1e-5))
    }

    @Test("缺失与 stale 指标贡献为零且标灰：只给 RHR 时结果等于 RHR 单项")
    func missingAndStaleAreGreyed() {
        let profile = makeProfile(ageYears: 40)
        let onlyRHR = AgeInputs(profile: profile, metrics: [.sleepRHR: observation(70)])
        let contributions = BaselineAgeCalculator.contributions(onlyRHR, b: 0.09, retention: .mid)
        #expect(contributions.count == 4)
        for c in contributions where c.metric != .sleepRHR {
            #expect(c.isGreyed && c.years == 0 && c.deviation == 0, "\(c.metric)")
            // 灰项仍报告本次会用的 w 与 r，Task 4 画灰条用
            #expect(c.weight == BaselineAgeCalculator.weight(for: c.metric, profile: profile))
            #expect(c.retention == BaselineAgeCalculator.retention(for: c.metric, set: .mid))
        }
        #expect(isApproximatelyEqual(BaselineAgeCalculator.center(onlyRHR), 0.849965, tolerance: 1e-5))
        #expect(BaselineAgeCalculator.center(onlyRHR) == contributions[1].years)

        // stale 的 VO2 max：deviation 仍给出，years 0、标灰；中心值不变
        let withStale = AgeInputs(profile: profile, metrics: [.sleepRHR: observation(70), .vo2Max: observation(30, isStale: true)])
        let staleContributions = BaselineAgeCalculator.contributions(withStale, b: 0.09, retention: .mid)
        #expect(staleContributions[0].isGreyed && staleContributions[0].years == 0)
        #expect(isApproximatelyEqual(staleContributions[0].deviation, 30 - 40.10, tolerance: 1e-12))
        #expect(BaselineAgeCalculator.center(withStale) == BaselineAgeCalculator.center(onlyRHR))

        // 什么都没有 → 0
        #expect(BaselineAgeCalculator.center(AgeInputs(profile: profile, metrics: [:])) == 0)
    }

    @Test("contributions 顺序固定为 allCases 顺序，字典输入乱序不影响；同一输入两次逐位相同")
    func contributionsOrderIsStable() {
        let profile = makeProfile(ageYears: 66)
        let forward: [AgeMetric: MetricObservation] = [
            .vo2Max: observation(40), .sleepRHR: observation(58), .sleepRegularity: observation(85),
            .walkingSpeed: observation(1.1),
        ]
        var reversed: [AgeMetric: MetricObservation] = [:]
        for metric in AgeMetric.allCases.reversed() { reversed[metric] = forward[metric] }
        let a = BaselineAgeCalculator.contributions(AgeInputs(profile: profile, metrics: forward), b: 0.09, retention: .mid)
        let b = BaselineAgeCalculator.contributions(AgeInputs(profile: profile, metrics: reversed), b: 0.09, retention: .mid)
        #expect(a.map(\.metric) == AgeMetric.allCases)
        #expect(a == b)
        #expect(a.allSatisfy { !$0.isGreyed })
        #expect(BaselineAgeCalculator.center(AgeInputs(profile: profile, metrics: forward)) == BaselineAgeCalculator.center(AgeInputs(profile: profile, metrics: reversed)))
    }

    @Test("center 的默认参数是 b 0.09、mid 集合；显式传同值结果逐位相同")
    func centerDefaults() {
        let inputs = AgeInputs(profile: makeProfile(sex: .female, ageYears: 52), metrics: [
            .vo2Max: observation(33), .sleepRHR: observation(66), .walkingSpeed: observation(1.2),
        ])
        #expect(BaselineAgeCalculator.center(inputs) == BaselineAgeCalculator.center(inputs, b: 0.09, retention: .mid))
        #expect(BaselineAgeCalculator.center(inputs, b: 0.10) != BaselineAgeCalculator.center(inputs))
        #expect(BaselineAgeCalculator.center(inputs, retention: .high) != BaselineAgeCalculator.center(inputs))
    }

    @Test("center(of:) 由一组现成贡献出中心值，与 center(_:b:retention:) 逐位相同（含截断）")
    func centerOfContributionsIsBitwiseIdentical() {
        let cases: [AgeInputs] = [
            makeTypicalInputs(),
            AgeInputs(profile: makeProfile(sex: .female, ageYears: 52), metrics: [
                .vo2Max: observation(33), .sleepRHR: observation(66), .walkingSpeed: observation(1.2),
            ]),
            // 50 岁极端输入：Σ 12.33 被截到 10
            AgeInputs(profile: makeProfile(ageYears: 50), metrics: [
                .vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60),
                .walkingSpeed: observation(0.8),
            ]),
            // 70 岁女有利极端：Σ −23.10 被截到 −10
            AgeInputs(profile: makeProfile(sex: .female, ageYears: 70), metrics: [
                .vo2Max: observation(80), .sleepRHR: observation(40), .sleepRegularity: observation(95),
                .walkingSpeed: observation(1.6),
            ]),
            AgeInputs(profile: makeProfile(), metrics: [:]),
        ]
        for inputs in cases {
            for b in [0.085, 0.09, 0.10] {
                for set in RetentionSet.allCases {
                    let contributions = BaselineAgeCalculator.contributions(inputs, b: b, retention: set)
                    let fromContributions = BaselineAgeCalculator.center(of: contributions)
                    let direct = BaselineAgeCalculator.center(inputs, b: b, retention: set)
                    #expect(fromContributions.bitPattern == direct.bitPattern)
                }
            }
        }
    }
}
