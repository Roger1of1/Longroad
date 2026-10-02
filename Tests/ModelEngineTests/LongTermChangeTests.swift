import Foundation
import Testing
@testable import ModelEngine

@Suite("LongTermChangeTest 长期层")
struct LongTermChangeTests {

    // MARK: - 夹具

    /// 全局约束：浮点断言用 abs(a − b) <= tol，容差在每条断言处说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// vo2Max / walkingSpeed 的规格布局（Task 4）：单个趋势块，2 维 [level, slope]。
    private static let trendOnlySpec = DLMSpec(
        blocks: [.trend(discount: 0.97)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3)

    /// sleepRHR 的规格布局（无月经项）：趋势块 + 3 个回归项，5 维 [level, slope, β1, β2, β3]。
    private static let rhrSpec = DLMSpec(
        blocks: [.trend(discount: 0.97), .regression(count: 3, discount: 0.995)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3)

    /// 非趋势布局（lnRMSSD 类）：水平块 + 3 个回归项，4 维 [level, β1, β2, β3]。
    private static let levelSpec = DLMSpec(
        blocks: [.level(discount: 0.97), .regression(count: 3, discount: 0.995)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3)

    /// 2 维趋势状态：mean = [level, slope]，协方差对角 [1, slopeVariance]（观测尺度，R-3-8）。
    private static func trendState(level: Double, slope: Double, slopeVariance: Double, df: Double) -> DLMState {
        DLMState(
            prior: [level, slope],
            covariance: [1.0, 0.0,
                         0.0, slopeVariance],
            degreesOfFreedom: df, scale: 1.0)
    }

    /// 5 维 sleepRHR 状态。斜率方差在正确下标 6（= 1·5 + 1）。
    /// 下标 3 / 15（level–β₂ 协方差，对称）放 0.15：若实现误按 2 维布局取 covariance[3]，
    /// SD_Δ = 56 × √0.15 ≈ 21.7，区间必含 0，测试翻红。矩阵仍半正定（4 × 0.01 − 0.15² > 0）。
    private static func rhrState(slope: Double, slopeVariance: Double, df: Double) -> DLMState {
        let covariance: [Double] = [
            4.0,  0.0,           0.0,  0.15, 0.0,
            0.0,  slopeVariance, 0.0,  0.0,  0.0,
            0.0,  0.0,           0.01, 0.0,  0.0,
            0.15, 0.0,           0.0,  0.01, 0.0,
            0.0,  0.0,           0.0,  0.0,  0.01,
        ]
        return DLMState(
            prior: [60.0, slope, 0.0, 0.0, 0.0],
            covariance: covariance,
            degreesOfFreedom: df, scale: 4.0)
    }

    // MARK: - 通过判定

    @Test("vo2Max 斜率 0.02/天、方差 1e-6、56 天 72 样本（每周 9）：Δ̂ = 1.12 > MDC_week 1.1 与 MCID 1.0，CrI 不含 0，返回好转发现")
    func vo2MaxImprovementPassesAllGates() throws {
        let state = Self.trendState(level: 42, slope: 0.02, slopeVariance: 1e-6, df: 20)
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196))
        #expect(finding.key == .vo2Max)
        #expect(finding.evaluatedAtDay == 196)
        // Δ̂ = 56 × 0.02 = 1.12；容差 1e-12：只有一次浮点乘法的舍入。
        #expect(isApproximatelyEqual(finding.cumulativeChange, 1.12, tolerance: 1e-12))
        // SD_Δ = 56 × √1e-6 = 0.056；t₀.₉₅(20) = 1.724718242920786；半宽 0.09658422160356402。
        // 容差 1e-8：Task 2 保证分位数误差 ≤ 1e-8，乘 SD ≤ 0.56 后 ≤ 5.6e-9。
        #expect(isApproximatelyEqual(finding.credibleInterval.lowerBound, 1.0234157783964362, tolerance: 1e-8))
        #expect(isApproximatelyEqual(finding.credibleInterval.upperBound, 1.216584221603564, tolerance: 1e-8))
        #expect(finding.isImprovement)
        #expect(finding.exceedsMDC)
        #expect(finding.exceedsMCID)
    }

    @Test("vo2Max 斜率 −0.02/天：门用 |Δ̂| 判定，返回恶化发现（isImprovement false）")
    func vo2MaxDeclineIsReportedAsWorsening() throws {
        let state = Self.trendState(level: 42, slope: -0.02, slopeVariance: 1e-6, df: 20)
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196))
        #expect(isApproximatelyEqual(finding.cumulativeChange, -1.12, tolerance: 1e-12))
        #expect(isApproximatelyEqual(finding.credibleInterval.lowerBound, -1.216584221603564, tolerance: 1e-8))
        #expect(isApproximatelyEqual(finding.credibleInterval.upperBound, -1.0234157783964362, tolerance: 1e-8))
        #expect(!finding.isImprovement)
        #expect(finding.exceedsMDC)
        #expect(finding.exceedsMCID)
    }

    @Test("sleepRHR 5 维布局、斜率 −0.06/天、56 天 56 样本（每周 7）：Δ̂ = −3.36，斜率方差从下标 6 取，RHR 下降记为好转")
    func sleepRHRNegativeSlopeIsImprovement() throws {
        let state = Self.rhrState(slope: -0.06, slopeVariance: 1e-4, df: 20)
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 56, dayIndex: 224))
        #expect(finding.key == .sleepRHR)
        #expect(finding.evaluatedAtDay == 224)
        #expect(isApproximatelyEqual(finding.cumulativeChange, -3.36, tolerance: 1e-12))
        // SD_Δ = 56 × √1e-4 = 0.56；半宽 = 1.724718242920786 × 0.56 = 0.9658422160356402。
        #expect(isApproximatelyEqual(finding.credibleInterval.lowerBound, -4.32584221603564, tolerance: 1e-8))
        #expect(isApproximatelyEqual(finding.credibleInterval.upperBound, -2.3941577839643595, tolerance: 1e-8))
        #expect(finding.isImprovement)
        #expect(finding.exceedsMDC)    // MDC_week = 4.7/√7 = 1.776 < 3.36
        #expect(finding.exceedsMCID)   // MCID 2.0 < 3.36
    }

    @Test("sleepRHR 斜率 +0.06/天：RHR 上升记为恶化（isImprovement false）")
    func sleepRHRPositiveSlopeIsWorsening() throws {
        let state = Self.rhrState(slope: 0.06, slopeVariance: 1e-4, df: 20)
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 56, dayIndex: 224))
        #expect(isApproximatelyEqual(finding.cumulativeChange, 3.36, tolerance: 1e-12))
        #expect(isApproximatelyEqual(finding.credibleInterval.lowerBound, 2.3941577839643595, tolerance: 1e-8))
        #expect(isApproximatelyEqual(finding.credibleInterval.upperBound, 4.32584221603564, tolerance: 1e-8))
        #expect(!finding.isImprovement)
    }

    @Test("walkingSpeed 斜率 0.0015/天、56 天 200 样本（每周 25）：Δ̂ = 0.084 > MDC_week 0.044 与 MCID 0.05，用步速自己的表")
    func walkingSpeedUsesItsOwnThresholds() throws {
        // 若误用 vo2Max 的 MCID 1.0，Δ̂ = 0.084 过不了门，#require 抛出。
        let state = Self.trendState(level: 1.3, slope: 0.0015, slopeVariance: 1e-8, df: 20)
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .walkingSpeed, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 200, dayIndex: 196))
        #expect(finding.key == .walkingSpeed)
        #expect(isApproximatelyEqual(finding.cumulativeChange, 0.084, tolerance: 1e-12))
        // SD_Δ = 56 × √1e-8 = 0.0056；半宽 0.009658422160356402。
        #expect(isApproximatelyEqual(finding.credibleInterval.lowerBound, 0.0743415778396436, tolerance: 1e-8))
        #expect(isApproximatelyEqual(finding.credibleInterval.upperBound, 0.09365842216035641, tolerance: 1e-8))
        #expect(finding.isImprovement)
    }

    @Test("可信区间用 Student-t 分位数：df = 4 时半宽 = 2.1318 × SD，而不是正态的 1.645 × SD")
    func credibleIntervalUsesStudentTQuantile() throws {
        let state = Self.trendState(level: 42, slope: 0.02, slopeVariance: 1e-6, df: 4)
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196))
        // 半宽 = t₀.₉₅(4) × 0.056 = 2.1318467863266495 × 0.056 = 0.11938342003429238。
        // 正态 1.6448536 × 0.056 = 0.0921 会给 [1.0279, 1.2121]，与期望差 2.7e-2，容差 1e-8 一定分得开。
        #expect(isApproximatelyEqual(finding.credibleInterval.lowerBound, 1.0006165799657076, tolerance: 1e-8))
        #expect(isApproximatelyEqual(finding.credibleInterval.upperBound, 1.2393834200342926, tolerance: 1e-8))
    }

    @Test("R-3-8：covariance 已是观测尺度，scale 不参与——scale 1 与 4 给出逐位相同的发现")
    func scaleDoesNotEnterTheInterval() throws {
        let unit = Self.trendState(level: 42, slope: 0.02, slopeVariance: 1e-6, df: 20)
        var scaled = unit
        scaled.scale = 4.0
        let a = try #require(LongTermChangeTest.evaluate(
            key: .vo2Max, state: unit, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196))
        let b = try #require(LongTermChangeTest.evaluate(
            key: .vo2Max, state: scaled, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196))
        // 若实现再乘 scale，b 的半宽是 a 的 2 倍，== 翻红。
        #expect(a == b)
    }

    // MARK: - 三道门各自拦截

    @Test("vo2Max 斜率 0.005/天：Δ̂ = 0.28 < MCID 1.0，返回 nil")
    func smallChangeBelowMCIDReturnsNil() {
        let state = Self.trendState(level: 42, slope: 0.005, slopeVariance: 1e-8, df: 20)
        // CrI = 0.28 ± 0.0097 = [0.2703, 0.2897]，不含 0；MDC_week 1.1 与 MCID 1.0 都没过。
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196) == nil)
    }

    @Test("sleepRHR Δ̂ = −1.9：已超 MDC_week 1.776 但未超 MCID 2.0，返回 nil")
    func exceedsMDCButNotMCIDReturnsNil() {
        let state = Self.rhrState(slope: -1.9 / 56.0, slopeVariance: 1e-4, df: 20)
        // CrI = −1.9 ± 0.966 = [−2.866, −0.934]，不含 0；MDC_week = 4.7/√7 = 1.776 < 1.9；唯一没过的门是 MCID。
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 56, dayIndex: 224) == nil)
    }

    @Test("MDC_week 随实数 n_week 缩放：vo2Max Δ̂ = 1.12 在 69 样本（n_week 8.625 → 1.1237）nil，70 样本（8.75 → 1.1156）与 72 样本（9 → 1.1）返回发现")
    func mdcWeekScalesWithRealValuedWeeklyCount() {
        let state = Self.trendState(level: 42, slope: 0.02, slopeVariance: 1e-6, df: 20)
        // CrI = [1.023, 1.217] 不含 0，MCID 1.0 < 1.12：nil 只能来自 MDC 门。
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 69, dayIndex: 196) == nil)
        // 整除会把 70/8 折成 8（MDC 1.167 > 1.12 → nil）；实数除给 8.75（MDC 1.1156 < 1.12 → 发现）。
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 70, dayIndex: 196) != nil)
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196) != nil)
    }

    @Test("vo2Max Δ̂ = 1.12 但斜率方差 4e-4：CrI = [−0.81, 3.05] 含 0，返回 nil")
    func wideCredibleIntervalReturnsNil() {
        let state = Self.trendState(level: 42, slope: 0.02, slopeVariance: 4e-4, df: 20)
        // SD_Δ = 56 × 0.02 = 1.12，半宽 1.9317；两道幅度门（1.1、1.0）都过，只有 CrI 门不过。
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196) == nil)
    }

    @Test("sleepRHR Δ̂ 恰等于 MCID 2.0：严格大于才过，返回 nil")
    func exactlyAtMCIDReturnsNil() {
        // 56 × (2.0 / 56.0) 在 double 里恰为 2.0。MDC_week = 4.7/√7 = 1.776 < 2.0 已过；
        // CrI = 2.0 ± 0.966 = [1.034, 2.966] 不含 0；唯一拦住的是 |Δ̂| == MCID（不是严格大于）。
        let state = Self.rhrState(slope: 2.0 / 56.0, slopeVariance: 1e-4, df: 20)
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 56, dayIndex: 224) == nil)
    }

    @Test("sleepRHR Δ̂ 恰等于 MDC_week 2.35（n = 32）：严格大于才过，返回 nil")
    func exactlyAtMDCWeekReturnsNil() {
        // n_week = 32/8 = 4，MDC_week = 2.77 × (4.7/2.77) / √4 = 4.7/2 = 2.35 精确；
        // 56 × (2.35 / 56.0) 在 double 里恰为 2.35。MCID 2.0 < 2.35 已过；
        // CrI = 2.35 ± 0.966 = [1.384, 3.316] 不含 0；唯一拦住的是 |Δ̂| == MDC_week。
        let state = Self.rhrState(slope: 2.35 / 56.0, slopeVariance: 1e-4, df: 20)
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 32, dayIndex: 224) == nil)
    }

    // MARK: - 样本门槛按特征（R-12-1）

    @Test("vo2Max 放宽门槛：总样本 3 → nil；4 → n_week 取下限 1、MDC_week = MDC_single 3.3，Δ̂ = 3.92 返回发现")
    func vo2MaxUsesTotalSampleGateWithWeeklyFloor() throws {
        let state = Self.trendState(level: 42, slope: 0.07, slopeVariance: 1e-4, df: 20)
        // Δ̂ = 3.92，CrI = 3.92 ± 0.966 = [2.954, 4.886] 不含 0，MCID 1.0 远低于 3.92。
        // n = 3：MDC_week = 3.3 < 3.92 本应过门，nil 只能来自「总样本 ≥ 4」。
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 3, dayIndex: 196) == nil)
        // n = 4：n_week = 0.5，若没有 max(1, ·) 下限，MDC_week = 3.3/√0.5 = 4.667 > 3.92 会给 nil。
        let finding = try #require(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 4, dayIndex: 196))
        #expect(isApproximatelyEqual(finding.cumulativeChange, 3.92, tolerance: 1e-12))
        #expect(finding.exceedsMDC)
    }

    @Test("walkingSpeed 用规格门槛 n_week ≥ 4：31 样本（3.875）nil，32 样本返回发现——没有走 vo2Max 的放宽路径")
    func walkingSpeedRequiresFourPerWeek() {
        let state = Self.trendState(level: 1.3, slope: 0.005, slopeVariance: 1e-8, df: 20)
        // Δ̂ = 0.28，CrI = [0.2703, 0.2897]；n = 31 时 MDC_week = 0.22/√3.875 = 0.112 < 0.28、MCID 0.05 < 0.28，
        // 若走 vo2Max 的「总样本 ≥ 4」路径会返回发现，nil 只能来自「n_week ≥ 4」。
        #expect(LongTermChangeTest.evaluate(
            key: .walkingSpeed, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 31, dayIndex: 196) == nil)
        #expect(LongTermChangeTest.evaluate(
            key: .walkingSpeed, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 32, dayIndex: 196) != nil)
    }

    @Test("sleepRHR 用规格门槛 n_week ≥ 4：31 样本 nil，32 样本返回发现（Δ̂ = −3.36 > MDC_week 2.35）")
    func sleepRHRRequiresFourPerWeek() {
        let state = Self.rhrState(slope: -0.06, slopeVariance: 1e-4, df: 20)
        // n = 31 时 MDC_week = 4.7/√3.875 = 2.388 < 3.36 本应过门，nil 只能来自「n_week ≥ 4」。
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 31, dayIndex: 224) == nil)
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 32, dayIndex: 224) != nil)
    }

    @Test("周样本折算表：vo2Max 3 → nil、4 → 1、12 → 1.5、72 → 9；walkingSpeed 31 → nil、32 → 4；sleepRHR 70 → 8.75；lnRMSSD 同 sleepRHR（R-F2）；非长期层特征 → nil")
    func effectiveWeeklySampleCountPerFeature() {
        typealias T = LongTermChangeTest
        #expect(T.effectiveWeeklySampleCount(key: .vo2Max, sampleCount56Days: 3) == nil)
        #expect(T.effectiveWeeklySampleCount(key: .vo2Max, sampleCount56Days: 4) == 1)
        #expect(T.effectiveWeeklySampleCount(key: .vo2Max, sampleCount56Days: 12) == 1.5)
        #expect(T.effectiveWeeklySampleCount(key: .vo2Max, sampleCount56Days: 72) == 9)
        #expect(T.effectiveWeeklySampleCount(key: .walkingSpeed, sampleCount56Days: 31) == nil)
        #expect(T.effectiveWeeklySampleCount(key: .walkingSpeed, sampleCount56Days: 32) == 4)
        #expect(T.effectiveWeeklySampleCount(key: .sleepRHR, sampleCount56Days: 70) == 8.75)
        #expect(T.effectiveWeeklySampleCount(key: .lnRMSSD, sampleCount56Days: 31) == nil)
        #expect(T.effectiveWeeklySampleCount(key: .lnRMSSD, sampleCount56Days: 56) == 7)
        #expect(T.effectiveWeeklySampleCount(key: .steps, sampleCount56Days: 400) == nil)
    }

    // MARK: - 只对趋势特征

    @Test("spec 首块是 level 而非 trend：即使 mean[1] 很大也返回 nil")
    func nonTrendSpecReturnsNil() {
        // 4 维 [level, β1, β2, β3]，mean[1] = 0.5 若被当成斜率会给 Δ̂ = 28。
        let state = DLMState(
            prior: [4.0, 0.5, 0.0, 0.0],
            covariance: [1e-6, 0, 0, 0,
                         0, 1e-6, 0, 0,
                         0, 0, 1e-6, 0,
                         0, 0, 0, 1e-6],
            degreesOfFreedom: 20, scale: 1.0)
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.levelSpec, sampleCount56Days: 72, dayIndex: 196) == nil)
    }

    @Test("趋势布局但特征不是长期层对象：返回 nil",
          arguments: [FeatureKey.respiratoryRate, .steps, .skinTemp])
    func featureWithoutThresholdTableReturnsNil(key: FeatureKey) {
        // Δ̂ = 56 × 0.5 = 28，方差极小，任何幅度门都能过；nil 只能来自表查询。
        // respiratoryRate 在 MDC95 单次表里但没有 MCID 与方向；steps、skinTemp 三张表都没有。
        // lnRMSSD 自 2.11.0（R-F2）起是长期层对象，见本文件「ln rMSSD」两条与 `LongTermHRVTests`。
        let state = Self.trendState(level: 4.0, slope: 0.5, slopeVariance: 1e-6, df: 20)
        #expect(LongTermChangeTest.evaluate(
            key: key, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 400, dayIndex: 196) == nil)
    }

    // MARK: - ln rMSSD（裁定 R-F2，ModelEngine 2.11.0）

    /// ln rMSSD 专用趋势滤波器的状态（男性布局 trend + regression(3)，与 `rhrSpec` 同形）：水平 4.0、斜率方差在下标 6。
    private static func lnRMSSDState(slope: Double, slopeVariance: Double) -> DLMState {
        var covariance = [Double](repeating: 0, count: 25)
        for index in 0..<5 { covariance[index * 5 + index] = 1e-4 }
        covariance[6] = slopeVariance
        return DLMState(prior: [4.0, slope, 0, 0, 0], covariance: covariance, degreesOfFreedom: 60, scale: 0.0225)
    }

    @Test("ln rMSSD 斜率 −0.0025/天、56 样本：Δ̂ = −0.14 过 MDC_week 0.0869 与 MCID 0.075，记恶化（升高为好）；+0.0025 记好转")
    func lnRMSSDDirection() throws {
        let decline = try #require(LongTermChangeTest.evaluate(
            key: .lnRMSSD, state: Self.lnRMSSDState(slope: -0.0025, slopeVariance: 1e-8), spec: Self.rhrSpec,
            sampleCount56Days: 56, dayIndex: 238))
        #expect(!decline.isImprovement)
        #expect(isApproximatelyEqual(decline.cumulativeChange, -0.14, tolerance: 1e-12))
        #expect(decline.exceedsMDC && decline.exceedsMCID)
        let rise = try #require(LongTermChangeTest.evaluate(
            key: .lnRMSSD, state: Self.lnRMSSDState(slope: 0.0025, slopeVariance: 1e-8), spec: Self.rhrSpec,
            sampleCount56Days: 56, dayIndex: 238))
        #expect(rise.isImprovement)
    }

    @Test("ln rMSSD 的幅度门由 MDC 决定：Δ̂ = −0.095 在 56 样本（n_week 7，MDC_week 0.0869）报，40 样本（n_week 5，MDC_week 0.1029）不报；31 样本不过样本门槛")
    func lnRMSSDMagnitudeGateIsMDC() {
        // 斜率 −0.095 / 56；斜率方差极小，可信区间门必过——nil 只能来自幅度门或样本门槛。MCID 0.075 < 0.095 恒过。
        let state = Self.lnRMSSDState(slope: -0.095 / 56, slopeVariance: 1e-10)
        #expect(LongTermChangeTest.evaluate(key: .lnRMSSD, state: state, spec: Self.rhrSpec, sampleCount56Days: 56, dayIndex: 238) != nil)
        #expect(LongTermChangeTest.evaluate(key: .lnRMSSD, state: state, spec: Self.rhrSpec, sampleCount56Days: 40, dayIndex: 238) == nil)
        #expect(LongTermChangeTest.evaluate(key: .lnRMSSD, state: state, spec: Self.rhrSpec, sampleCount56Days: 31, dayIndex: 238) == nil)
    }

    @Test("ln rMSSD 的日常布局（首块水平）不评估：长期层只从专用趋势滤波器读斜率")
    func lnRMSSDDailyLayoutReturnsNil() {
        let state = DLMState(
            prior: [4.0, -0.5, 0, 0], covariance: [1e-6, 0, 0, 0, 0, 1e-6, 0, 0, 0, 0, 1e-6, 0, 0, 0, 0, 1e-6],
            degreesOfFreedom: 20, scale: 0.0225)
        #expect(LongTermChangeTest.evaluate(key: .lnRMSSD, state: state, spec: Self.levelSpec, sampleCount56Days: 56, dayIndex: 238) == nil)
    }

    // MARK: - 防御：状态损坏不崩溃

    @Test("状态维度与 spec 不符（2 维状态配 5 维 spec）：返回 nil 不崩溃")
    func dimensionMismatchReturnsNil() {
        let state = Self.trendState(level: 60, slope: -0.06, slopeVariance: 1e-4, df: 20)
        #expect(LongTermChangeTest.evaluate(
            key: .sleepRHR, state: state, spec: Self.rhrSpec, sampleCount56Days: 56, dayIndex: 224) == nil)
    }

    @Test("自由度 0（构造后改 var）：studentTQuantile 无定义，返回 nil 不崩溃")
    func zeroDegreesOfFreedomReturnsNil() {
        // DLMState.init 的 precondition 要求 df > 0，所以先合法构造再改成 0，模拟损坏的快照。
        var state = Self.trendState(level: 42, slope: 0.02, slopeVariance: 1e-6, df: 20)
        state.degreesOfFreedom = 0
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196) == nil)
    }

    @Test("斜率方差为负（协方差损坏）：返回 nil 不崩溃")
    func negativeSlopeVarianceReturnsNil() {
        let state = Self.trendState(level: 42, slope: 0.02, slopeVariance: -1e-6, df: 20)
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196) == nil)
    }

    @Test("斜率为 NaN：返回 nil 不崩溃（ClosedRange 的 lower ≤ upper 前置条件不能被 NaN 触发）")
    func nanSlopeReturnsNil() {
        let state = Self.trendState(level: 42, slope: .nan, slopeVariance: 1e-6, df: 20)
        #expect(LongTermChangeTest.evaluate(
            key: .vo2Max, state: state, spec: Self.trendOnlySpec, sampleCount56Days: 72, dayIndex: 196) == nil)
    }

    // MARK: - 常量与编解码

    @Test("裁定值与派生量：方向表四键（2.11.0 加 ln rMSSD，升高为好）、vo2Max 总样本门槛 4、56/7 = 8 周、上尾 0.95；方向表 ⊆ MCID 表 ⊆ MDC95 表")
    func longTermParametersAreConsistent() throws {
        typealias P = EngineParameters.LongTerm
        #expect(P.higherIsBetter(for: .vo2Max) == true)
        #expect(P.higherIsBetter(for: .walkingSpeed) == true)
        #expect(P.higherIsBetter(for: .sleepRHR) == false)
        #expect(P.higherIsBetter(for: .lnRMSSD) == true)
        // 阶段 7 Task 18：步行心率低为好、心率恢复高为好。
        #expect(P.higherIsBetter(for: .walkingHeartRate) == false)
        #expect(P.higherIsBetter(for: .heartRateRecovery) == true)
        for key in FeatureKey.allCases where ![.vo2Max, .walkingSpeed, .sleepRHR, .lnRMSSD, .walkingHeartRate, .heartRateRecovery].contains(key) {
            #expect(P.higherIsBetter(for: key) == nil, "\(key) 不是长期层对象")
        }
        #expect(P.vo2MaxMinimumSampleCount56Days == 4)
        #expect(P.weeksInCumulativeWindow == 8)
        #expect(P.credibleUpperTailProbability == 0.95)
        // 长期层对象必须三张表齐全：删掉 Task 1 表里任一键，这里翻红。
        for key in FeatureKey.allCases where P.higherIsBetter(for: key) != nil {
            let mcid = try #require(P.mcid[key], "\(key) 缺 MCID")
            let mdc = try #require(P.mdc95Single[key], "\(key) 缺 MDC95 单次")
            #expect(mcid < mdc, "\(key) 的 MCID 应小于单次 MDC95")
        }
    }

    @Test("LongTermFinding JSON 往返后相等")
    func findingCodableRoundTrip() throws {
        let finding = LongTermFinding(
            key: .sleepRHR,
            cumulativeChange: -3.36,
            credibleInterval: (-4.32584221603564)...(-2.3941577839643595),
            isImprovement: true,
            exceedsMDC: true,
            exceedsMCID: true,
            evaluatedAtDay: 224)
        let data = try JSONEncoder().encode(finding)
        let decoded = try JSONDecoder().decode(LongTermFinding.self, from: data)
        #expect(decoded == finding)
        #expect(decoded.credibleInterval.lowerBound == finding.credibleInterval.lowerBound)
        #expect(decoded.credibleInterval.upperBound == finding.credibleInterval.upperBound)
    }
}
