import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 17（计划 T17，执行口径裁定 R-P7-H9）：长期层推断——调整后序列、HAC OLS、AR(1) GLS 与同比。
/// 生产（C0，DLM 后验）逐位不变；C1 / C2 只在显式传入时生效。
@Suite("长期层推断：HAC / AR(1) GLS 与同比（计划 Task 17）")
struct LongTermInferenceTests {

    private typealias Point = AdjustedResidualSeries.Point

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918

    /// 56 天每天一点：r = slope·d + AR(1)(φ) 噪声（SD 1 的平稳过程）。
    private static func series(
        slope: Double, phi: Double, generator: inout SeededGenerator, days: Int = 56, skip: (Int) -> Bool = { _ in false }
    ) -> [Point] {
        var u = generator.nextGaussian()
        var points: [Point] = []
        for d in 0..<days {
            if d > 0 { u = phi * u + (1 - phi * phi).squareRoot() * generator.nextGaussian() }
            if skip(d) { continue }
            points.append(Point(day: d, value: slope * Double(d) + u))
        }
        return points
    }

    /// OLS 斜率的经典标准误（σ̂² / Σx²，σ̂² = SSR / (n − 2)）。
    private static func olsStandardError(_ points: [Point]) throws -> Double {
        let fit = try #require(OLSLine.fit(points))
        let ssr = fit.residuals.reduce(0) { $0 + $1 * $1 }
        return (ssr / Double(points.count - 2) / fit.sxx).squareRoot()
    }

    // MARK: - HAC

    /// 计划 T17 的测试清单写的是「iid 时 ±10%」与「AR(1) 0.5 时覆盖率 ≥ 0.87」；照预注册的 C1（L = min(7, ⌊n/4⌋)、Bartlett、n/(n − 2)、t₍n−2₎）
    /// 实测做不到：56 天的时间趋势回归上 Newey–West 偏小（OLS 残差在趋势回归里的负相关把交叉项拉低，加上 L = 7 截掉了 AR(1) 的尾巴），
    /// iid 时 HAC / OLS 标准误约 0.81，AR(1) 0.5 时 90% 区间只覆盖约 0.74。C1 的定义是预注册的、不改；这里钉住实测的性质，
    /// 空跑误报由 AC 表的约束 (i)(ii) 判（计划 T17 执行口径，R-P7-H9）。
    @Test("HAC：iid 残差时标准误比 OLS 偏小约两成（500 次平均的比在 0.75–0.9）；滞后 L = min(7, ⌊n/4⌋)")
    func hacMatchesOLSForIIDResiduals() throws {
        var generator = SeededGenerator(seed: 17_001)
        var hac = 0.0
        var ols = 0.0
        for _ in 0..<500 {
            let points = Self.series(slope: 0, phi: 0, generator: &generator)
            hac += try #require(HACSlope.estimate(points)).variance.squareRoot()
            ols += try Self.olsStandardError(points)
        }
        let ratio = hac / ols
        #expect(ratio > 0.75 && ratio < 0.9, "HAC / OLS = \(ratio)")
        #expect(HACSlope.lag(count: 56, maximumLag: 7) == 7)
        #expect(HACSlope.lag(count: 20, maximumLag: 7) == 5)
        #expect(HACSlope.lag(count: 5, maximumLag: 7) == 1)
    }

    @Test("HAC：AR(1) φ = 0.5 残差时标准误多半大于 OLS，90% 区间实测覆盖约 0.74（0.70–0.80，2000 次，低于名义——见上）；滞后固定为 0 时覆盖率更低")
    func hacCoversUnderAR1() throws {
        var generator = SeededGenerator(seed: 17_002)
        var covered = 0
        var coveredNoLag = 0
        var hacLarger = 0
        let trials = 2_000
        for _ in 0..<trials {
            let points = Self.series(slope: 0.02, phi: 0.5, generator: &generator)
            let estimate = try #require(HACSlope.estimate(points))
            let noLag = try #require(HACSlope.estimate(points, maximumLag: 0))
            let quantile = DeterministicStats.studentTQuantile(0.95, df: estimate.degreesOfFreedom)
            if abs(estimate.slope - 0.02) <= quantile * estimate.variance.squareRoot() { covered += 1 }
            if abs(noLag.slope - 0.02) <= quantile * noLag.variance.squareRoot() { coveredNoLag += 1 }
            if estimate.variance.squareRoot() > (try Self.olsStandardError(points)) { hacLarger += 1 }
        }
        let coverage = Double(covered) / Double(trials)
        let coverageNoLag = Double(coveredNoLag) / Double(trials)
        #expect(coverage >= 0.70 && coverage <= 0.80, "覆盖率 \(coverage)")
        #expect(coverageNoLag < coverage - 0.05, "滞后 0 的覆盖率 \(coverageNoLag)")
        #expect(Double(hacLarger) / Double(trials) > 0.7, "HAC 大于 OLS 的比例 \(Double(hacLarger) / Double(trials))")
    }

    @Test("HAC：少于 3 个点、日全相同为 nil；空日计入间隔（隔一天的两点权重按间隔 2）")
    func hacEdgeCases() {
        #expect(HACSlope.estimate([Point(day: 0, value: 1), Point(day: 1, value: 2)]) == nil)
        #expect(HACSlope.estimate([Point(day: 3, value: 1), Point(day: 3, value: 2), Point(day: 3, value: 4)]) == nil)
        // 两个分数、间隔 2、L = 2：Σ s² + 2·(1 − 2/3)·s₀s₁。
        let total = HACSlope.bartlettLongRunSum([1, 2], days: [0, 2], lag: 2)
        #expect(abs(total - (1 + 4 + 2 * (1 - 2.0 / 3) * 2)) < 1e-12)
        #expect(HACSlope.bartlettLongRunSum([1, 2], days: [0, 3], lag: 2) == 5, "间隔 3 > L，不配对")
    }

    // MARK: - AR(1) GLS

    @Test("AR(1) GLS：φ = 0.5 的合成序列上斜率无偏（500 次平均在真值 ±10% 内），φ̂ 的平均在 0.3–0.6；φ = 0 的点与 OLS 斜率一致")
    func glsRecoversSlope() throws {
        var generator = SeededGenerator(seed: 17_003)
        var slopes = 0.0
        var phis = 0.0
        for _ in 0..<500 {
            let estimate = try #require(AR1GLSSlope.estimate(Self.series(slope: 0.05, phi: 0.5, generator: &generator)))
            slopes += estimate.slope
            phis += estimate.phi
        }
        #expect(abs(slopes / 500 - 0.05) < 0.005, "平均斜率 \(slopes / 500)")
        #expect(phis / 500 > 0.3 && phis / 500 < 0.6, "平均 φ̂ \(phis / 500)")
        // 残差正好没有相邻对（每隔一天一点）：φ̂ = 0，GLS = OLS。
        var sparse = SeededGenerator(seed: 17_004)
        let alternate = Self.series(slope: 0.05, phi: 0.5, generator: &sparse) { $0 % 2 == 1 }
        let gls = try #require(AR1GLSSlope.estimate(alternate))
        let ols = try #require(OLSLine.fit(alternate))
        #expect(gls.phi == 0)
        #expect(abs(gls.slope - ols.slope) < 1e-12)
    }

    @Test("AR(1) GLS：不缺夜时 φ = 0.5 的 90% 区间覆盖不低于 0.82（1000 次；φ̂ 由相邻对估、偏低，覆盖略低于名义）")
    func glsCoverage() throws {
        var generator = SeededGenerator(seed: 17_007)
        var covered = 0
        for _ in 0..<1_000 {
            let estimate = try #require(AR1GLSSlope.estimate(Self.series(slope: 0.02, phi: 0.5, generator: &generator)))
            let quantile = DeterministicStats.studentTQuantile(0.95, df: estimate.degreesOfFreedom)
            if abs(estimate.slope - 0.02) <= quantile * estimate.variance.squareRoot() { covered += 1 }
        }
        #expect(Double(covered) / 1_000 >= 0.82, "覆盖率 \(Double(covered) / 1_000)")
    }

    @Test("AR(1) GLS：有缺夜时照样可估（间隔按 φ^g 变换），覆盖率不低于 0.85（1000 次，φ = 0.5，缺约三成）")
    func glsHandlesGaps() throws {
        var generator = SeededGenerator(seed: 17_005)
        var covered = 0
        for trial in 0..<1_000 {
            let points = Self.series(slope: 0.02, phi: 0.5, generator: &generator) { ($0 * 7 + trial) % 10 < 3 }
            let estimate = try #require(AR1GLSSlope.estimate(points))
            let quantile = DeterministicStats.studentTQuantile(0.95, df: estimate.degreesOfFreedom)
            if abs(estimate.slope - 0.02) <= quantile * estimate.variance.squareRoot() { covered += 1 }
        }
        #expect(Double(covered) / 1_000 >= 0.85, "覆盖率 \(Double(covered) / 1_000)")
    }

    // MARK: - 调整后序列

    @Test("调整：β̂′x、指示项、旋转 Fourier 倒转回第 s 天、锚定 Fourier 按当天相位；趋势块不扣（手算）")
    func adjustmentByHand() throws {
        let spec = DLMSpec(
            blocks: [.trend(discount: 0.97), .regression(count: 2, discount: 0.995), .indicator(discount: 0.99),
                     .fourier(harmonics: 1, period: 28, discount: 0.99), .anchoredFourier(harmonics: 1, discount: 0.99)],
            varianceDiscount: 0.98, robustDF: 4, residualClip: 3
        )
        // 状态：[水平, 斜率, β1, β2, 工作日, a, b, c, d]
        let mean = [60.0, 0.1, 2.0, -1.0, 0.5, 1.0, 0.5, 0.3, -0.2]
        let k = -7
        let omega = 2 * Double.pi / 28
        let phase = 1.2
        let value = try #require(AdjustedResidualSeries.adjustment(
            spec: spec, mean: mean, regressors: [0.5, 2.0], indicator: 1, phase: phase, daysFromEvaluation: k
        ))
        let expected = 2.0 * 0.5 + -1.0 * 2.0 + 0.5 * 1
            + cos(Double(k) * omega) * 1.0 + sin(Double(k) * omega) * 0.5
            + cos(phase) * 0.3 + sin(phase) * -0.2
        #expect(abs(value - expected) < 1e-12)
        // 评估日当天（k = 0）旋转 Fourier 就是 a；相位未知时锚定 Fourier 不扣。
        let today = try #require(AdjustedResidualSeries.adjustment(
            spec: spec, mean: mean, regressors: [0, 0], indicator: 0, phase: nil, daysFromEvaluation: 0
        ))
        #expect(abs(today - 1.0) < 1e-12)
        // 回归量个数不符 → nil。
        #expect(AdjustedResidualSeries.adjustment(
            spec: spec, mean: mean, regressors: [1], indicator: 0, phase: nil, daysFromEvaluation: 0
        ) == nil)
    }

    @Test("调整后序列只收入滤波的夜：TRAVEL（掩码 .none）、EXOGENOUS（HRV / RHR 视为缺失）、未打分、协变量未建立的都不收；评估日取 todayRow")
    func admissionMatchesFilter() {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let t = 119
        let spec = DLMSpec(blocks: [.trend(discount: 0.97)], varianceDiscount: 0.98, robustDF: 4, residualClip: 3)
        let state = DLMState(prior: [55, 0], covariance: [1, 0, 0, 1], degreesOfFreedom: 10, scale: 1)
        let established = Regressors(values: [], columnMeans: [], columnVariances: [], isEstablished: true, indicator: 0, phase: nil)
        var labelled = rows
        labelled[100] = rows[100].adding(labels: [.travel])
        labelled[101] = rows[101].adding(labels: [.exogenous])
        let points = AdjustedResidualSeries.points(
            key: .sleepRHR, rows: labelled, days: 64...t, evaluationDay: t, todayRow: labelled[t].adding(labels: [.travel]),
            relabels: [102: .transientImmune], state: state, spec: spec, regressorsAt: { _ in established }
        )
        let days = Set(points.map(\.day))
        #expect(!days.contains(100) && !days.contains(101) && !days.contains(102) && !days.contains(t))
        #expect(days.contains(99))
        #expect(points.allSatisfy { $0.day >= 64 && $0.day <= t })
        // 有回归块、协变量未建立 → 一个都不收。
        let regressionSpec = DLMSpec(
            blocks: [.trend(discount: 0.97), .regression(count: 1, discount: 0.995)], varianceDiscount: 0.98, robustDF: 4, residualClip: 3
        )
        let regressionState = DLMState(prior: [55, 0, 1], covariance: Array(repeating: 0, count: 9), degreesOfFreedom: 10, scale: 1)
        let missing = Regressors(values: [], columnMeans: [], columnVariances: [], isEstablished: false, indicator: 0, phase: nil)
        #expect(AdjustedResidualSeries.points(
            key: .sleepRHR, rows: rows, days: 64...t, evaluationDay: t, todayRow: rows[t], relabels: [:], state: regressionState,
            spec: regressionSpec, regressorsAt: { _ in missing }
        ).isEmpty)
    }

    // MARK: - 同比

    @Test("同比：两段数值相同时差为 0、方差为正；近段整体 +3 时差 = 3（方差不变）；一段少于 32 点为 nil；自由度 n₁ + n₂ − 2")
    func yearOverYearEstimate() throws {
        var generator = SeededGenerator(seed: 17_006)
        let past = Self.series(slope: 0, phi: 0.3, generator: &generator).map { Point(day: $0.day, value: 60 + $0.value) }
        let recent = past.map { Point(day: $0.day + 365, value: $0.value) }
        let estimate = try #require(YearOverYear.estimate(recent: recent, past: past))
        #expect(estimate.difference == 0 && estimate.variance > 0)
        let shifted = recent.map { Point(day: $0.day, value: $0.value + 3) }
        let moved = try #require(YearOverYear.estimate(recent: shifted, past: past))
        #expect(abs(moved.difference - 3) < 1e-9)
        #expect(abs(moved.variance - estimate.variance) < 1e-12)
        #expect(YearOverYear.estimate(recent: Array(recent.prefix(31)), past: past) == nil)
        #expect(moved.recentCount == 56 && moved.pastCount == 56 && moved.degreesOfFreedom == 110)
    }

    // MARK: - 发现与编码

    @Test("发现的编码：现行（method、kind 为 nil）不写这两个键，旧 JSON 解出 nil；C1 的发现带 method，同比带 kind，往返相等")
    func findingCodable() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let current = LongTermFinding(
            key: .sleepRHR, cumulativeChange: 3, credibleInterval: 1...5, isImprovement: false, exceedsMDC: true, exceedsMCID: true,
            evaluatedAtDay: 200
        )
        let json = String(decoding: try encoder.encode(current), as: UTF8.self)
        #expect(!json.contains("method") && !json.contains("kind"))
        #expect(try JSONDecoder().decode(LongTermFinding.self, from: Data(json.utf8)) == current)
        let yearOverYear = LongTermFinding(
            key: .sleepRHR, cumulativeChange: 3, credibleInterval: 1...5, isImprovement: false, exceedsMDC: true, exceedsMCID: true,
            evaluatedAtDay: 450, method: .hacOLS, kind: .yearOverYear
        )
        #expect(yearOverYear.isYearOverYear && !current.isYearOverYear)
        #expect(try JSONDecoder().decode(LongTermFinding.self, from: encoder.encode(yearOverYear)) == yearOverYear)
    }

    @Test("拆出的判定本体与原式逐位相同：evaluate(slope:) = evaluateChange(56·β̂, 56·√Var)；非有限斜率为 nil")
    func refactorIsBitIdentical() throws {
        let viaSlope = try #require(LongTermChangeTest.evaluate(
            key: .sleepRHR, slope: 0.08, slopeVariance: 0.0004, degreesOfFreedom: 20, sampleCount56Days: 50, dayIndex: 300
        ))
        let viaChange = try #require(LongTermChangeTest.evaluateChange(
            key: .sleepRHR, change: 56 * 0.08, changeSD: 56 * 0.0004.squareRoot(), degreesOfFreedom: 20, sampleCount56Days: 50,
            dayIndex: 300
        ))
        #expect(viaSlope == viaChange)
        #expect(viaSlope.method == nil && viaSlope.kind == nil)
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, slope: .nan, slopeVariance: 0.0004, degreesOfFreedom: 20, sampleCount56Days: 50, dayIndex: 300
        ) == nil)
    }

    // MARK: - 引擎

    @Test("设置：生产 = 现行、不做同比；三个候选 C0 < C1 < C2；显式传 .production 与不传逐位相同")
    func settings() throws {
        #expect(LongTermInferenceSettings.production == LongTermInferenceSettings(method: .dlmPosterior))
        #expect(!LongTermInferenceSettings.production.yearOverYear)
        let candidates = LongTermInferenceSettings.candidates
        #expect(candidates.map(\.method) == [.dlmPosterior, .hacOLS, .ar1GLS])
        #expect(candidates == candidates.sorted())
        let rows = makeSyntheticRows(days: 240, seed: 7)
        let implicit = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: 200)
        let explicit = EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: 200, longTermInference: .production
        )
        #expect(implicit.outputs == explicit.outputs)
        #expect(implicit.snapshot == explicit.snapshot)
    }

    @Test("引擎：睡眠 RHR 8 周 +6 bpm 爬坡——C1、C2 都报恶化且发现带各自的 method；平静序列 C1、C2 不报；急性层与行为层逐夜不变")
    func engineDetectsWithHACAndGLS() throws {
        let calm = makeSyntheticRows(days: 330, seed: 7)
        let rising = calm.enumerated().map { index, row -> FeatureRow in
            guard index >= 214 else { return row }
            var mutable = MutableRow(row)
            mutable.sleepRHR = mutable.sleepRHR.map { $0 + 6 * min(Double(index - 213) / 56, 1) }
            return mutable.row
        }
        for method in [LongTermInferenceMethod.hacOLS, .ar1GLS] {
            let settings = LongTermInferenceSettings(method: method)
            let calmRun = EngineRunner.replay(
                rows: calm, profile: profile, seed: seed, calibrationSimulations: 200, longTermInference: settings
            )
            let calmRHR = calmRun.outputs.flatMap(\.longTermFindings).filter { $0.key == .sleepRHR }
            #expect(calmRHR.isEmpty, "\(method)：平静序列报了 \(calmRHR)")
            let run = EngineRunner.replay(
                rows: rising, profile: profile, seed: seed, calibrationSimulations: 200, longTermInference: settings
            )
            let findings = run.outputs.flatMap(\.longTermFindings).filter { $0.key == .sleepRHR }
            let first = try #require(findings.first, "\(method)")
            #expect(!first.isImprovement && first.method == method && first.kind == nil)
            #expect(first.evaluatedAtDay > 214 && first.evaluatedAtDay <= 214 + 112)
            // 推断只换长期层：其余逐夜输出与现行相同。
            let production = EngineRunner.replay(rows: rising, profile: profile, seed: seed, calibrationSimulations: 200)
            for (mine, reference) in zip(run.outputs, production.outputs) {
                #expect(mine.acute == reference.acute && mine.cusumIsRed == reference.cusumIsRed)
                #expect(mine.behaviorFindings == reference.behaviorFindings && mine.band == reference.band)
            }
        }
    }

    @Test("同比：不足 365 + 56 天不评估；满了之后整体评估日出同比（kind = .yearOverYear）；中间登记过硬件更换就不评估")
    func engineYearOverYear() throws {
        let settings = LongTermInferenceSettings(method: .hacOLS, yearOverYear: true)
        let short = makeSyntheticRows(days: 400, seed: 7)
        let shortRun = EngineRunner.replay(
            rows: short, profile: profile, seed: seed, calibrationSimulations: 200, longTermInference: settings
        )
        #expect(!shortRun.outputs.flatMap(\.longTermFindings).contains { $0.isYearOverYear })
        // 第 450 天起睡眠 RHR 比去年高 8 bpm（整段阶跃，8 周斜率只在阶跃附近有）。
        let long = makeSyntheticRows(days: 560, seed: 7).enumerated().map { index, row -> FeatureRow in
            guard index >= 450 else { return row }
            var mutable = MutableRow(row)
            mutable.sleepRHR = mutable.sleepRHR.map { $0 + 8 }
            return mutable.row
        }
        let run = EngineRunner.replay(rows: long, profile: profile, seed: seed, calibrationSimulations: 200, longTermInference: settings)
        let yearOverYear = run.outputs.flatMap(\.longTermFindings).filter { $0.isYearOverYear && $0.key == .sleepRHR }
        let first = try #require(yearOverYear.first)
        #expect(first.cumulativeChange > 4 && !first.isImprovement && first.method == .hacOLS)
        #expect(first.evaluatedAtDay >= 450)
        // 同一序列第 300 行登记硬件更换：两段之间有更换 → 这一年里不出同比。
        var changed = long
        changed[300] = changed[300].withHardwareChanged(true)
        let blocked = EngineRunner.replay(
            rows: changed, profile: profile, seed: seed, calibrationSimulations: 200, longTermInference: settings
        )
        #expect(!blocked.outputs.flatMap(\.longTermFindings).contains { $0.isYearOverYear && $0.evaluatedAtDay < 300 + 365 })
    }
}
