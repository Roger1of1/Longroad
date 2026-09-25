import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 规格 13「换算金标准测试」与「版本化常量回归测试」：HR 表 → 年数的每一步与发表值对拍。
@Suite("BaselineAgeCalculator")
struct BaselineAgeCalculatorTests {

    // MARK: - 换算金标准

    @Test("换算列黄金值（b = 0.09）：VO2 −1.5474/MET、RHR +0.12592/bpm、步速 −14.204/(m/s)、SBP +0.18693/mmHg（SRI 3.4.0 起是曲线，没有每分常数）")
    func yearsPerUnitGoldenValues() {
        // 推导（b = 0.09）：
        // VO2   ln(0.87) / 0.09        = −0.139262 / 0.09        = −1.547356 岁/MET
        // RHR   ln(1.12) / 0.09 / 10   = 0.113329 / 0.09 / 10    = +0.125921 岁/bpm（+1.2592 岁/10 bpm，规格 6.3 写 +1.3）
        // 步速  ln(0.88) / 0.09 / 0.1  = −0.127833 / 0.09 / 0.1  = −14.203708 岁/(m/s)（−1.42 岁/0.1 m/s，规格写 −1.4）
        // SBP   ln(1.4) / 0.09 / 20    = 0.336472 / 0.09 / 20    = +0.186929 岁/mmHg（+3.74 岁/20 mmHg，规格写 +3.7）
        let b = AgeParameters.Gompertz.b
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .vo2Max, b: b), -1.5474, tolerance: 1e-3))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .sleepRHR, b: b), 0.12592, tolerance: 1e-3))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .walkingSpeed, b: b), -14.204, tolerance: 1e-3))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.yearsPerUnit(for: .systolicBP, b: b), 0.18693, tolerance: 1e-3))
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

    // MARK: - 收缩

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

    @Test("Pang & Hanley 上界性质：同一 HR 在 70 岁的年数是 40 岁的 0.7 倍（收缩作用在总和上）")
    func pangHanleyUpperBound() {
        // 只给睡眠 RHR（权重不随年龄变、参照同性别不随年龄变），70 bpm 男：deviation +10 →
        // years = 0.75 × 0.6 × 0.125921 × 10 = 0.566643；40 岁 s = 1.0 → 0.566643；70 岁 s = 0.7 → 0.396650。
        let metrics: [AgeMetric: MetricObservation] = [.sleepRHR: observation(70)]
        let at40 = BaselineAgeCalculator.center(AgeInputs(profile: makeProfile(ageYears: 40), metrics: metrics))
        let at70 = BaselineAgeCalculator.center(AgeInputs(profile: makeProfile(ageYears: 70), metrics: metrics))
        #expect(isApproximatelyEqual(at40, 0.566643, tolerance: 1e-5))
        #expect(isApproximatelyEqual(at70, 0.7 * at40, tolerance: 1e-12))
        // 单项贡献本身不收缩：两个年龄的 contributions.years 相同
        let years40 = BaselineAgeCalculator.contributions(AgeInputs(profile: makeProfile(ageYears: 40), metrics: metrics), b: 0.09, retention: .mid)
        let years70 = BaselineAgeCalculator.contributions(AgeInputs(profile: makeProfile(ageYears: 70), metrics: metrics), b: 0.09, retention: .mid)
        #expect(years40.map(\.years) == years70.map(\.years))
    }

    // MARK: - 保留比、权重、参照、截断

    @Test("保留比三集合逐值回归：五指标 × 三集合 15 个数")
    func retentionSets() {
        let expected: [AgeMetric: (low: Double, mid: Double, high: Double)] = [
            .vo2Max: (0.85, 0.90, 1.0),
            .sleepRHR: (0.65, 0.75, 1.0),
            .sleepRegularity: (0.80, 0.85, 0.90),
            .walkingSpeed: (0.50, 0.55, 0.70),
            .systolicBP: (1.0, 1.0, 1.0),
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

    @Test("SBP 在 ≥60 岁乘 0.75：59 → 0.5、60 → 0.375；其余三项权重与年龄无关")
    func systolicBPSeniorWeight() {
        #expect(BaselineAgeCalculator.weight(for: .systolicBP, profile: makeProfile(ageYears: 59)) == 0.5)
        #expect(BaselineAgeCalculator.weight(for: .systolicBP, profile: makeProfile(ageYears: 59.99)) == 0.5)
        #expect(BaselineAgeCalculator.weight(for: .systolicBP, profile: makeProfile(ageYears: 60)) == 0.375)
        #expect(BaselineAgeCalculator.weight(for: .systolicBP, profile: makeProfile(ageYears: 85)) == 0.375)
        for age in [20.0, 59, 60, 65, 80] {
            #expect(BaselineAgeCalculator.weight(for: .vo2Max, profile: makeProfile(ageYears: age)) == 0.6)
            #expect(BaselineAgeCalculator.weight(for: .sleepRHR, profile: makeProfile(ageYears: age)) == 0.6)
            #expect(BaselineAgeCalculator.weight(for: .sleepRegularity, profile: makeProfile(ageYears: age)) == 0.5)
        }
    }

    @Test("参照点：VO2 max 取 HUNT 同龄同性别、RHR 按性别 60/64、SRI 81（3.4.0 起队列中位）、步速 1.3、SBP 120；RHR 覆盖只影响 RHR")
    func references() {
        let male40 = makeProfile(sex: .male, ageYears: 40)
        let female40 = makeProfile(sex: .female, ageYears: 40)
        #expect(isApproximatelyEqual(BaselineAgeCalculator.reference(for: .vo2Max, profile: male40), 48.15, tolerance: 1e-12))
        #expect(isApproximatelyEqual(BaselineAgeCalculator.reference(for: .vo2Max, profile: female40), 39.2, tolerance: 1e-12))
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, profile: male40) == 60)
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, profile: female40) == 64)
        #expect(BaselineAgeCalculator.reference(for: .sleepRegularity, profile: male40) == 81)
        #expect(BaselineAgeCalculator.reference(for: .walkingSpeed, profile: male40) == 1.3)
        #expect(BaselineAgeCalculator.reference(for: .systolicBP, profile: male40) == 120)

        let overridden = AgeInputs(profile: female40, metrics: [:], sleepRHRReferenceOverride: 58)
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, inputs: overridden) == 58)
        #expect(BaselineAgeCalculator.reference(for: .systolicBP, inputs: overridden) == 120)
        let plain = AgeInputs(profile: female40, metrics: [:])
        #expect(BaselineAgeCalculator.reference(for: .sleepRHR, inputs: plain) == 64)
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
        #expect(BaselineAgeCalculator.clampedValue(for: .systolicBP, 70) == 90)
        #expect(BaselineAgeCalculator.clampedValue(for: .systolicBP, 260) == 200)
    }

    // MARK: - 贡献与中心值

    @Test("单项贡献公式：RHR 70 bpm 男 → years = r × w × yearsPerUnit × deviation；VO2 的 deviation 先换 MET")
    func contributionFormula() {
        let profile = makeProfile(ageYears: 40)
        let inputs = AgeInputs(profile: profile, metrics: [.sleepRHR: observation(70), .vo2Max: observation(41.15)])
        let contributions = BaselineAgeCalculator.contributions(inputs, b: 0.09, retention: .mid)
        let rhr = contributions[1]
        #expect(rhr.metric == .sleepRHR && !rhr.isGreyed)
        #expect(rhr.deviation == 10 && rhr.weight == 0.6 && rhr.retention == 0.75)
        // 0.75 × 0.6 × 0.125921 × 10 = 0.566643
        #expect(isApproximatelyEqual(rhr.years, 0.566643, tolerance: 1e-5))
        let vo2 = contributions[0]
        // 41.15 − 48.15 = −7 mL/kg/min = −2 MET → 0.9 × 0.6 × (−1.547356) × (−2) = +1.671145
        #expect(isApproximatelyEqual(vo2.deviation, -7, tolerance: 1e-12))
        #expect(isApproximatelyEqual(vo2.years, 1.671145, tolerance: 1e-5))
        // 集合切换只改 r：low 集合 RHR 0.65 → 0.491091
        let low = BaselineAgeCalculator.contributions(inputs, b: 0.09, retention: .low)[1]
        #expect(low.retention == 0.65)
        #expect(isApproximatelyEqual(low.years, 0.65 * 0.6 * 0.1259208 * 10, tolerance: 1e-6))
    }

    @Test("VO2 max 校准偏置加在观测值上再截断：42 + 6 → deviation −0.15；无偏置 → −6.15")
    func vo2CalibrationOffset() {
        let profile = makeProfile(ageYears: 40)
        let calibrated = AgeInputs(profile: profile, metrics: [.vo2Max: observation(42)], vo2MaxCalibrationOffset: 6)
        let raw = AgeInputs(profile: profile, metrics: [.vo2Max: observation(42)])
        let c = BaselineAgeCalculator.contributions(calibrated, b: 0.09, retention: .mid)[0]
        let r = BaselineAgeCalculator.contributions(raw, b: 0.09, retention: .mid)[0]
        #expect(isApproximatelyEqual(c.deviation, -0.15, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c.years, 0.035810, tolerance: 1e-5))
        #expect(isApproximatelyEqual(r.deviation, -6.15, tolerance: 1e-12))
        #expect(isApproximatelyEqual(r.years, 1.468220, tolerance: 1e-5))
        // 偏置把值推出区间时按截断后的值算：78 + 6 = 84 → 80 → deviation 31.85
        let overflow = AgeInputs(profile: profile, metrics: [.vo2Max: observation(78)], vo2MaxCalibrationOffset: 6)
        #expect(isApproximatelyEqual(BaselineAgeCalculator.contributions(overflow, b: 0.09, retention: .mid)[0].deviation, 31.85, tolerance: 1e-12))
    }

    @Test("全部指标处于有利 1 SD 时总偏移落在预先计算的区间：40 岁男 [−3.90, −3.80]，70 岁男 [−3.05, −2.95]（AgeEngine 3.4.0）")
    func allMetricsOneSDFavourable() {
        // 有利 1 SD（Correlation.populationSD；SBP 裁定 15 mmHg）：VO2 +7.0、RHR −8、SRI +12、步速 +0.2、SBP −15。
        // 40 岁男（s 1.0、步速 w 0、SBP w 0.5），mid 集合，b 0.09：
        //   VO2  0.90 × 0.6 × (−1.547356) × 2      = −1.671145
        //   RHR  0.75 × 0.6 × 0.125921 × (−8)      = −0.453315
        //   SRI  81 + 12 = 93 在 Q5 中位 89.80 以上（平坦）：0.85 × 0.5 × (ln 0.70 − ln HR(81)) / 0.09 = −0.325344
        //        ln HR(81) = ln 0.75 + (ln 0.72 − ln 0.75) × 0.01 / 4.23（3.3.0 的线性给 −0.789152）
        //   步速 w = 0                             =  0
        //   SBP  1.0 × 0.5 × 0.186929 × (−15)      = −1.401968
        //   Σ = −3.851772；× s(40) 1.0 = −3.8518
        // 70 岁男（s 0.7、步速 w 0.5、SBP w 0.375）：
        //   步速 0.55 × 0.5 × (−14.203708) × 0.2   = −0.781204
        //   SBP  1.0 × 0.375 × 0.186929 × (−15)    = −1.051476
        //   Σ = −4.282484；× 0.7 = −2.9977
        let sd = AgeParameters.Correlation.populationSD
        let sbpSD = 15.0
        func inputs(age: Double) -> AgeInputs {
            let profile = makeProfile(sex: .male, ageYears: age)
            let vo2Reference = BaselineAgeCalculator.reference(for: .vo2Max, profile: profile)
            return AgeInputs(profile: profile, metrics: [
                .vo2Max: observation(vo2Reference + sd[0]),
                .sleepRHR: observation(60 - sd[1]),
                .sleepRegularity: observation(AgeParameters.Metric.SleepRegularity.reference + sd[4]),
                .walkingSpeed: observation(1.3 + sd[3]),
                .systolicBP: observation(120 - sbpSD),
            ])
        }
        let at40 = BaselineAgeCalculator.center(inputs(age: 40))
        #expect((-3.90...(-3.80)).contains(at40), "\(at40)")
        #expect(isApproximatelyEqual(at40, -3.851772, tolerance: 1e-5))
        let at70 = BaselineAgeCalculator.center(inputs(age: 70))
        #expect((-3.05...(-2.95)).contains(at70), "\(at70)")
        #expect(isApproximatelyEqual(at70, -2.997739, tolerance: 1e-5))
    }

    @Test("总偏移截断 ±10：极端输入两端各钉一次；收缩在截断之前")
    func totalClamp() {
        // 70 岁男全部不利极端（VO2 15、RHR 90、SRI 60、步速 0.8、SBP 200）：
        //   VO2 (15 − 37.25)/3.5 = −6.357 MET → +5.311853；RHR +1.699930；SRI（Q1 以下平坦）+1.358954；步速 +1.953010；SBP +5.607871
        //   Σ = +15.931618；× 0.7 = 11.15 → 截断 10。若先截断再收缩会得到 7.0。
        let profile70 = makeProfile(ageYears: 70)
        let worst = AgeInputs(profile: profile70, metrics: [
            .vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60),
            .walkingSpeed: observation(0.8), .systolicBP: observation(200),
        ])
        #expect(BaselineAgeCalculator.center(worst) == 10)
        // 全部有利极端（VO2 80、RHR 40、SRI 95（Q5 以上平坦 −0.325344）、步速 1.6、SBP 90）：Σ = −14.939308；× 0.7 = −10.46 → −10
        let best = AgeInputs(profile: profile70, metrics: [
            .vo2Max: observation(80), .sleepRHR: observation(40), .sleepRegularity: observation(95),
            .walkingSpeed: observation(1.6), .systolicBP: observation(90),
        ])
        #expect(BaselineAgeCalculator.center(best) == -10)
        // 超出截断区间的输入值也先按指标截断：VO2 5 与 15 结果相同
        let below = AgeInputs(profile: profile70, metrics: [.vo2Max: observation(5)])
        let floor = AgeInputs(profile: profile70, metrics: [.vo2Max: observation(15)])
        #expect(BaselineAgeCalculator.center(below) == BaselineAgeCalculator.center(floor))
        // 40 岁男不利极端（s = 1.0，步速 w 0）：Σ = 8.797 + 1.700 + 1.359 + 7.477 = 19.333 → 10
        let worst40 = AgeInputs(profile: makeProfile(ageYears: 40), metrics: [
            .vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60), .systolicBP: observation(200),
        ])
        #expect(BaselineAgeCalculator.center(worst40) == 10)
    }

    @Test("Σ 超过 10 但收缩后在区间内时不截断：70 岁 Σ 12.62 × 0.7 = 8.83")
    func shrinkThenClampOrder() {
        // VO2 15（+5.311853）+ SBP 200（+5.607871）+ RHR 90（+1.699930）= 12.619654；× 0.7 = 8.833758。
        // 先截断再收缩会得到 7.0；只收缩不截断也是 8.83 —— 与 `totalClamp` 一起把顺序钉死。
        let inputs = AgeInputs(profile: makeProfile(ageYears: 70), metrics: [
            .vo2Max: observation(15), .systolicBP: observation(200), .sleepRHR: observation(90),
        ])
        #expect(isApproximatelyEqual(BaselineAgeCalculator.center(inputs), 8.833758, tolerance: 1e-5))
    }

    @Test("缺失与 stale 指标贡献为零且标灰：只给 RHR 时结果等于 RHR 单项")
    func missingAndStaleAreGreyed() {
        let profile = makeProfile(ageYears: 40)
        let onlyRHR = AgeInputs(profile: profile, metrics: [.sleepRHR: observation(70)])
        let contributions = BaselineAgeCalculator.contributions(onlyRHR, b: 0.09, retention: .mid)
        #expect(contributions.count == 5)
        for c in contributions where c.metric != .sleepRHR {
            #expect(c.isGreyed && c.years == 0 && c.deviation == 0, "\(c.metric)")
            // 灰项仍报告本次会用的 w 与 r，Task 4 画灰条用
            #expect(c.weight == BaselineAgeCalculator.weight(for: c.metric, profile: profile))
            #expect(c.retention == BaselineAgeCalculator.retention(for: c.metric, set: .mid))
        }
        #expect(isApproximatelyEqual(BaselineAgeCalculator.center(onlyRHR), 0.566643, tolerance: 1e-5))
        #expect(BaselineAgeCalculator.center(onlyRHR) == contributions[1].years)

        // stale 的 VO2 max：deviation 仍给出，years 0、标灰；中心值不变
        let withStale = AgeInputs(profile: profile, metrics: [.sleepRHR: observation(70), .vo2Max: observation(30, isStale: true)])
        let staleContributions = BaselineAgeCalculator.contributions(withStale, b: 0.09, retention: .mid)
        #expect(staleContributions[0].isGreyed && staleContributions[0].years == 0)
        #expect(isApproximatelyEqual(staleContributions[0].deviation, 30 - 48.15, tolerance: 1e-12))
        #expect(BaselineAgeCalculator.center(withStale) == BaselineAgeCalculator.center(onlyRHR))

        // 什么都没有 → 0
        #expect(BaselineAgeCalculator.center(AgeInputs(profile: profile, metrics: [:])) == 0)
    }

    @Test("contributions 顺序固定为 allCases 顺序，字典输入乱序不影响；同一输入两次逐位相同")
    func contributionsOrderIsStable() {
        let profile = makeProfile(ageYears: 66)
        let forward: [AgeMetric: MetricObservation] = [
            .vo2Max: observation(40), .sleepRHR: observation(58), .sleepRegularity: observation(85),
            .walkingSpeed: observation(1.1), .systolicBP: observation(135),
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

    @Test("center(of:ageYears:) 由一组现成贡献出中心值，与 center(_:b:retention:) 逐位相同（含收缩与截断）")
    func centerOfContributionsIsBitwiseIdentical() {
        let cases: [AgeInputs] = [
            makeTypicalInputs(),
            AgeInputs(profile: makeProfile(sex: .female, ageYears: 52), metrics: [
                .vo2Max: observation(33), .sleepRHR: observation(66), .walkingSpeed: observation(1.2),
            ]),
            // 70 岁极端输入：Σ 远超 10，收缩后仍被截到 10
            AgeInputs(profile: makeProfile(ageYears: 70), metrics: [
                .vo2Max: observation(15), .sleepRHR: observation(90), .sleepRegularity: observation(60),
                .walkingSpeed: observation(0.8), .systolicBP: observation(200),
            ]),
            AgeInputs(profile: makeProfile(), metrics: [:]),
        ]
        for inputs in cases {
            for b in [0.085, 0.09, 0.10] {
                for set in RetentionSet.allCases {
                    let contributions = BaselineAgeCalculator.contributions(inputs, b: b, retention: set)
                    let fromContributions = BaselineAgeCalculator.center(of: contributions, ageYears: inputs.profile.ageYears)
                    let direct = BaselineAgeCalculator.center(inputs, b: b, retention: set)
                    #expect(fromContributions.bitPattern == direct.bitPattern)
                }
            }
        }
    }
}
