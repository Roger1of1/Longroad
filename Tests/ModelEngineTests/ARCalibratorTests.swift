import Foundation
import Testing
@testable import ModelEngine

@Suite("ARCalibrator AR(1) 阈值校准")
struct ARCalibratorTests {

    // MARK: - 夹具与常量

    /// 全局约束：浮点断言用 abs(a − b) <= tol，容差在每条断言处说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// 规格 7.1：CUSUM 参考值 k = 0.5（= `EngineParameters.CUSUM.k`，常量归 Task 1；本任务经参数传入）。
    private let k = 0.5
    /// 规格 7.1：目标 ARL0 = 120 天（= `EngineParameters.CUSUM.targetARL0Days`）。
    private let targetARL0 = 120.0
    /// 裁定 R-2-4：测试用 2000 条路径、长度 480（= 4 × 120），单次校准在调试构建下约 0.3 秒。
    /// 生产用 `EngineParameters.CUSUM.calibrationSimulations` = 10⁴ 条（规格 7.1）。
    private let testSimulations = 2000
    private let testMaxLength = 480

    /// 合成 AR(1)：x₁ ~ N(0, 1)，x_t = φ·x_{t−1} + √(1 − φ²)·z_t。
    /// 与 ARCalibrator 内部同一起点约定，也与文件末尾 Python 脚本的 synthetic_ar1 同序取数。
    private static func syntheticAR1(phi: Double, count: Int, seed: UInt64) -> [Double] {
        guard count > 0 else { return [] }
        var generator = SeededGenerator(seed: seed)
        let innovationSD = (1 - phi * phi).squareRoot()
        var series: [Double] = []
        series.reserveCapacity(count)
        var x = generator.nextGaussian()
        series.append(x)
        for _ in 1..<count {
            x = phi * x + innovationSD * generator.nextGaussian()
            series.append(x)
        }
        return series
    }

    /// 周期序列 [1, 1, −1, −1] × 10（n = 40）：均值恰为 0，手算 φ̂ = 1/40。
    private static let fourPeriodicPattern: [Double] = (0..<40).map { ($0 % 4) < 2 ? 1.0 : -1.0 }

    /// `runLengthProfileMatchesHandComputation` 的手算轮廓：k = 0.5，残差 [1, 1, −3, 2, 2, 0, −0.5, 1.5, 1]。
    private static func handComputedProfile() -> ARCalibrator.RunLengthProfile {
        var profile = ARCalibrator.RunLengthProfile()
        for residual in [1.0, 1.0, -3.0, 2.0, 2.0, 0.0, -0.5, 1.5, 1.0] {
            profile.observe(residual, k: 0.5)
        }
        return profile
    }

    // MARK: - estimatePhi

    @Test("φ = 0.6 的合成序列（n = 500）估计值落在 [0.5, 0.7]，且与 Python 参考值一致")
    func estimatesPhiOnSyntheticAR1() throws {
        let series = Self.syntheticAR1(phi: 0.6, count: 500, seed: 42)
        let phi = try #require(ARCalibrator.estimatePhi(residuals: series))
        // 理论标准误 √((1 − φ²)/n) ≈ 0.036，[0.5, 0.7] 是 ±2.8 倍标准误；固定种子下结果确定。
        // Python 参考值（脚本见文件末尾，52 位映射 + functools.reduce 顺序累加，2026-09-18 重生成）。
        // 容差 1e-12：正态数经 log / cos 走平台 libm，允许末几位差异。
        // 旧映射（>> 11、2⁻⁵³）+ 顺序累加得 0.589807449413725，+ 内建 sum() 得 0.5898074494137248，差都在 1e-15 量级。
        #expect(phi >= 0.5 && phi <= 0.7)
        #expect(isApproximatelyEqual(phi, 0.5898074494137251, tolerance: 1e-12))
    }

    @Test("白噪声（n = 500）的估计值接近 0")
    func estimatesNearZeroOnWhiteNoise() throws {
        var generator = SeededGenerator(seed: 42)
        let noise = (0..<500).map { _ in generator.nextGaussian() }
        let phi = try #require(ARCalibrator.estimatePhi(residuals: noise))
        // 标准误 1/√500 ≈ 0.045，0.15 ≈ 3.3 倍；种子 42 的 Python 参考值为 −0.05832108093181011。
        // 若分子误用滞后 0（Σc_t²）会得到 1，本条立即失败。
        #expect(abs(phi) <= 0.15)
    }

    @Test("周期序列 [1,1,−1,−1]×10 的 φ̂ 恰为 1/40；加常数偏移 100 后不变（验证去均值，且分母取全部 n 项）")
    func matchesHandComputedYuleWalker() throws {
        // 相邻乘积 x_t·x_{t−1}（t = 1…39）为 +1, −1, +1, … 共 39 项，和为 +1；Σx² = 40。φ̂ = 1/40 = 0.025。
        // 若分母只取 n−1 项会得到 1/39；若分子按滞后 0 会得到 1。±1 的整数累加与一次除法只有一次舍入，容差 1e-15。
        let phi = try #require(ARCalibrator.estimatePhi(residuals: Self.fourPeriodicPattern))
        #expect(isApproximatelyEqual(phi, 0.025, tolerance: 1e-15))
        // 加 100 后均值恰为 100（和 4000 / 40），去均值后与原序列逐位相同；若忘记去均值，φ̂ ≈ 1。
        let shifted = Self.fourPeriodicPattern.map { $0 + 100 }
        let shiftedPhi = try #require(ARCalibrator.estimatePhi(residuals: shifted))
        #expect(isApproximatelyEqual(shiftedPhi, 0.025, tolerance: 1e-15))
    }

    @Test("样本数 29 返回 nil，30 返回估计值，空数组返回 nil")
    func requiresAtLeastThirtyResiduals() {
        #expect(ARCalibrator.estimatePhi(residuals: Array(Self.fourPeriodicPattern.prefix(29))) == nil)
        #expect(ARCalibrator.estimatePhi(residuals: Array(Self.fourPeriodicPattern.prefix(30))) != nil)
        #expect(ARCalibrator.estimatePhi(residuals: []) == nil)
    }

    @Test("严格交替序列的 φ̂ = −0.975 被裁到 −0.95")
    func clampsPhiToBound() throws {
        // [1, −1, 1, −1, …]×20：均值 0，39 个相邻乘积全为 −1，Σx² = 40，未裁剪 φ̂ = −39/40 = −0.975。
        let alternating: [Double] = (0..<40).map { $0 % 2 == 0 ? 1.0 : -1.0 }
        let phi = try #require(ARCalibrator.estimatePhi(residuals: alternating))
        #expect(phi == -0.95)
    }

    @Test("常数序列与含非有限值的序列返回 nil")
    func rejectsDegenerateInput() {
        // 常数序列去均值后平方和为 0，自相关无定义；若不守卫会得到 NaN 而不是 nil。
        #expect(ARCalibrator.estimatePhi(residuals: Array(repeating: 5.0, count: 40)) == nil)
        var withNaN: [Double] = (0..<40).map { Double($0 % 3) }
        withNaN[10] = .nan
        #expect(ARCalibrator.estimatePhi(residuals: withNaN) == nil)
        var withInfinity: [Double] = (0..<40).map { Double($0 % 3) }
        withInfinity[5] = .infinity
        #expect(ARCalibrator.estimatePhi(residuals: withInfinity) == nil)
    }

    // MARK: - RunLengthProfile（内部：CUSUM 递推、运行最大值记录、首次越阈时刻）

    @Test("手算序列：CUSUM 递推、运行最大值记录与首次越阈时刻（严格大于），未越阈记 maxLength")
    func runLengthProfileMatchesHandComputation() {
        // k = 0.5，残差 [1, 1, −3, 2, 2, 0, −0.5, 1.5, 1]：
        //   S = [0.5, 1.0, 0, 1.5, 3.0, 2.5, 1.5, 2.5, 3.0]（S₃ = max(0, 1.0 − 3 − 0.5) = 0 体现归零）。
        // 运行最大值刷新：t=1 → 0.5，t=2 → 1.0，t=4 → 1.5，t=5 → 3.0；t=9 的 3.0 不大于 3.0，不刷新。
        // 全部是 2 的幂次分数，递推逐步精确，可用 == 断言。
        let profile = Self.handComputedProfile()
        #expect(profile.recordTimes == [1, 2, 4, 5])
        #expect(profile.recordStatistics == [0.5, 1.0, 1.5, 3.0])
        #expect(profile.firstPassageTime(threshold: 0.4, maxLength: 9) == 1)
        // 严格大于：S₁ = 0.5 不越 h = 0.5，S₂ = 1.0 才越。
        #expect(profile.firstPassageTime(threshold: 0.5, maxLength: 9) == 2)
        #expect(profile.firstPassageTime(threshold: 1.2, maxLength: 9) == 4)
        #expect(profile.firstPassageTime(threshold: 2.99, maxLength: 9) == 5)
        // 从未越阈：记 maxLength（截断）。
        #expect(profile.firstPassageTime(threshold: 3.0, maxLength: 9) == 9)
        #expect(profile.firstPassageTime(threshold: 20, maxLength: 9) == 9)
    }

    @Test("二分恰好评估 bisectionIterations 次，并列时取先访问的中点")
    func bisectionEvaluatesExactlyConfiguredIterations() {
        // 三条相同的手算轮廓：对任何 h，ARL0 只取 {1, 2, 4, 5, 9}，目标 20 下最接近的是 9（h > 3.0 时）。
        // 首轮中点 10.5 已给出 ARL0 = 9，之后每轮都是并列（距离同为 11），按「并列取先访问」必回 10.5。
        // 循环边界变异成 19 轮 / 21 轮时 evaluations 断言变红——金标准测试的最优中点在第 12–15 轮就已访问到，锁不住轮数。
        let profiles = Array(repeating: Self.handComputedProfile(), count: 3)
        let result = ARCalibrator.bisectThreshold(profiles: profiles, targetARL0: 20, maxLength: 9)
        #expect(result.evaluations == EngineParameters.Calibration.bisectionIterations)
        #expect(result.threshold == 10.5)
        #expect(result.achievedARL0 == 9)
    }

    // MARK: - calibrate

    @Test("φ = 0、k = 0.5、目标 120：h 落在 Siegmund 预期区间 [2.7, 3.5]，达到的 ARL0 与目标差 ≤ 2 天")
    func iidThresholdMatchesSiegmund() {
        let result = ARCalibrator.calibrate(
            phi: 0, targetARL0: targetARL0, k: k,
            simulations: testSimulations, maxLength: testMaxLength, seed: 42)
        // Siegmund 1985 近似：ARL0 ≈ (e^{2kb} − 2kb − 1) / (2k²)，b = h + 1.166。
        // k = 0.5、ARL0 = 120 ⇒ h ≈ 3.01（裁定 R-9-2：起始阈值 3.0；「h ≈ 3.4」按同一公式对应 ARL0 ≈ 181，
        // 是 180 天旧目标的值）。Hawkins & Olwell 1998 表：k = 0.5、h = 3 时 ARL0 = 117.6，一致。
        // 模拟修正：截断（P(T > 480) ≈ 1.7%）把 ARL0 低估约 2%，h 上抬约 0.02；2000 条时 ARL0 均值的标准误
        // ≈ 120/√2000 ≈ 2.7 天，折成 h 约 ±0.03。区间 [2.7, 3.5] ≈ ±10 倍标准误（裁定 R-10-1）。
        // 能抓住的错误：漏掉 max(0, ·) 归零（S 漂向 −∞，h 掉到 1 附近）；漏掉 −k 漂移（反射随机游走，h ≈ 11）；
        // 二分方向反了（h 落到区间端点）。
        // Python 参考值（52 位映射，2026-09-18 重生成）：种子 42 的 h = 3.0277；种子 1 / 7 / 2026 为 3.050 / 3.042 / 3.013。
        #expect(result.threshold >= 2.7 && result.threshold <= 3.5)
        // 裁定 R-10-1：|ARL0 − 120| ≤ 2。二分收敛后，达到值与目标只差阶梯量化：
        // 一条路径改变运行长度最多改 ARL0 480/2000 = 0.24 天。种子 42 参考值 120.016。
        #expect(isApproximatelyEqual(result.achievedARL0, targetARL0, tolerance: 2.0))
        #expect(result.phi == 0)
        #expect(result.simulations == testSimulations)
    }

    @Test("φ = 0 与 φ = 0.5 的校准结果与 Python 独立实现逐位一致")
    func matchesPythonReference() {
        // 参考值由文件末尾的 Python 脚本算出（同一 xoshiro256** / 52 位开区间映射 / Box-Muller / 取数顺序 / 二分），
        // 2026-09-18 用 Python 3.14.3 重生成：`python3 ar_calibrator_reference.py`，约 13 秒。
        // h 是 [1, 20] 二分 20 次的中点，为二进分数，可精确表示；ARL0 = 整数和 / 2000。
        // 容差 1e-9：macOS 上 Swift 与 Python 共用系统 libm，实测逐位相同。若换平台 libm 使某条路径的越阈时刻改变，
        // ARL0 最多变 0.24、h 随之变 ~1e-5——那时用脚本重新生成参考值，不要放宽容差。
        // 注：52 位与旧 53 位映射只差均匀数末位，2000 条路径的整数越阈时刻无一改变，所以这四个值与旧映射下相同；
        // 这是实测巧合而非设计保证，映射再改仍须重跑脚本。
        let iid = ARCalibrator.calibrate(
            phi: 0, targetARL0: targetARL0, k: k,
            simulations: testSimulations, maxLength: testMaxLength, seed: 42)
        #expect(isApproximatelyEqual(iid.threshold, 3.027679443359375, tolerance: 1e-9))
        #expect(isApproximatelyEqual(iid.achievedARL0, 120.016, tolerance: 1e-9))

        let correlated = ARCalibrator.calibrate(
            phi: 0.5, targetARL0: targetARL0, k: k,
            simulations: testSimulations, maxLength: testMaxLength, seed: 42)
        #expect(isApproximatelyEqual(correlated.threshold, 5.37310791015625, tolerance: 1e-9))
        #expect(isApproximatelyEqual(correlated.achievedARL0, 120.0325, tolerance: 1e-9))
        #expect(correlated.phi == 0.5)
    }

    @Test("规格 13 检出延迟：AR(1) φ = 0.5 残差从第 1 天注入 +1.0σ 阶跃，在校准 h 下平均检出延迟 ≈ 12 天（Python 参考 12.3425），且 ≤ 20 天")
    func detectionDelayUnderInjectedShift() {
        // 规格 13：「用合成序列与注入式偏移验证急性层 CUSUM 在 AR(1) 残差下的 ARL0 与检出延迟」。
        let calibrated = ARCalibrator.calibrate(
            phi: 0.5, targetARL0: targetARL0, k: k,
            simulations: testSimulations, maxLength: testMaxLength, seed: 42)
        var generator = SeededGenerator(seed: 42)
        let innovationSD = (1 - 0.5 * 0.5).squareRoot()
        var total = 0
        for _ in 0..<testSimulations {
            var profile = ARCalibrator.RunLengthProfile()
            var x = generator.nextGaussian()
            for _ in 1...testMaxLength {
                profile.observe(x + 1.0, k: k)          // 阶跃只加在 CUSUM 输入上，路径取数顺序与校准相同
                x = 0.5 * x + innovationSD * generator.nextGaussian()
            }
            total += profile.firstPassageTime(threshold: calibrated.threshold, maxLength: testMaxLength)
        }
        let arl1 = Double(total) / Double(testSimulations)
        // 参考值由脚本 detection_delay(0.5, 5.37310791015625, 0.5, 2000, 480, 42, 1.0) 算出（52 位映射，2026-09-18）；
        // k = 0.5 时净漂移 +0.5/天，h ≈ 5.37 ⇒ 量级 ≈ 11–13 天。同脚本 φ = 0、h = 3.0277 下为 6.5 天。
        // 若模拟忘记 AR 递推或噪声 SD 未按 √(1 − φ²) 缩小，校准 h 与这里的延迟一起偏离。
        #expect(isApproximatelyEqual(arl1, 12.3425, tolerance: 1e-9))
        #expect(arl1 <= 20)
    }

    @Test("同种子两次 calibrate 逐位相等；不同种子的 achievedARL0 不同")
    func sameSeedIsBitwiseReproducible() {
        // 500 条就够验证确定性；φ = 0.3 走 AR 递推与 √(1 − φ²) 噪声两条路径。
        let first = ARCalibrator.calibrate(
            phi: 0.3, targetARL0: targetARL0, k: k, simulations: 500, maxLength: testMaxLength, seed: 42)
        let second = ARCalibrator.calibrate(
            phi: 0.3, targetARL0: targetARL0, k: k, simulations: 500, maxLength: testMaxLength, seed: 42)
        #expect(first == second)
        // 不同种子走不同路径。ARL0 = 整数和 / 500，两个种子撞上同一个和的概率约 1e-4。
        // Python 参考值（52 位映射）：种子 42 → h = 4.2146、ARL0 = 120.084；种子 43 → h = 4.2053、ARL0 = 120.356。
        let other = ARCalibrator.calibrate(
            phi: 0.3, targetARL0: targetARL0, k: k, simulations: 500, maxLength: testMaxLength, seed: 43)
        #expect(first.achievedARL0 != other.achievedARL0)
    }

    @Test("φ = 0.5 校准出的 h 高于 φ = 0 至少 1.0（正自相关放大 CUSUM 累积，需要更高阈值）")
    func positiveAutocorrelationRaisesThreshold() {
        let iid = ARCalibrator.calibrate(
            phi: 0, targetARL0: targetARL0, k: k,
            simulations: testSimulations, maxLength: testMaxLength, seed: 7)
        let correlated = ARCalibrator.calibrate(
            phi: 0.5, targetARL0: targetARL0, k: k,
            simulations: testSimulations, maxLength: testMaxLength, seed: 7)
        // 种子 7 的 Python 参考值（52 位映射）：3.042 与 5.402，差 2.36，远大于蒙特卡洛噪声（各 ±0.03）。
        // 若模拟忘记按 φ 递推（每天独立取数），两者相等，本条失败；若噪声方差没按 1 − φ² 缩小，差会更大，由金标准测试抓。
        #expect(correlated.threshold - iid.threshold >= 1.0)
        #expect(isApproximatelyEqual(correlated.achievedARL0, targetARL0, tolerance: 2.0))
    }

    @Test("φ 超出 ±0.95 被裁剪、非有限按 0 处理并记入结果；simulations 与 maxLength 下限为 1，maxLength = 1 时 ARL0 恒为 1")
    func clampsInputsAndSurvivesDegenerateSizes() {
        // 不裁剪时 1 − φ² < 0，噪声标准差为 NaN；结果里的 phi 必须是实际使用的 0.95。
        let high = ARCalibrator.calibrate(phi: 1.2, targetARL0: 20, k: k, simulations: 50, maxLength: 40, seed: 1)
        #expect(high.phi == 0.95)
        #expect(high.threshold.isFinite && high.achievedARL0.isFinite)
        let low = ARCalibrator.calibrate(phi: -3, targetARL0: 20, k: k, simulations: 50, maxLength: 40, seed: 1)
        #expect(low.phi == -0.95)
        // 非有限 φ 按 iid 处理（裁定 R-10-3 的精神：拿不到 φ 就用 0）。
        // 若只做 min/max 裁剪，Swift 的 max(−0.95, NaN) 返回 −0.95，结果会静默变成 −0.95。
        let nonFinite = ARCalibrator.calibrate(phi: .nan, targetARL0: 20, k: k, simulations: 50, maxLength: 40, seed: 1)
        #expect(nonFinite.phi == 0)
        let iid = ARCalibrator.calibrate(phi: 0, targetARL0: 20, k: k, simulations: 50, maxLength: 40, seed: 1)
        #expect(nonFinite == iid)
        // ±∞ 也按 0：守卫若弱化成只判 NaN，+∞ 经 min/max 裁剪会静默变成 0.95、−∞ 变成 −0.95。
        #expect(ARCalibrator.calibrate(phi: .infinity, targetARL0: 20, k: k, simulations: 50, maxLength: 40, seed: 1).phi == 0)
        #expect(ARCalibrator.calibrate(phi: -.infinity, targetARL0: 20, k: k, simulations: 50, maxLength: 40, seed: 1).phi == 0)
        // simulations 0 → 1 条；maxLength 0 → 1 步：每条路径的运行长度都是 1（越阈记 1，未越阈截断也记 1）。
        // Python 参考值：calibrate(0.0, 20, 0.5, 1, 1, 1) = (10.5, 1.0)。
        let degenerate = ARCalibrator.calibrate(phi: 0, targetARL0: 20, k: k, simulations: 0, maxLength: 0, seed: 1)
        #expect(degenerate.simulations == 1)
        #expect(degenerate.achievedARL0 == 1)
    }

    @Test("ARCalibrationResult Codable 往返后相等")
    func resultCodableRoundTrip() throws {
        let original = ARCalibrationResult(phi: 0.42, threshold: 3.25, achievedARL0: 119.5, simulations: 10_000)
        let data = try JSONEncoder().encode(original)
        let restored = try JSONDecoder().decode(ARCalibrationResult.self, from: data)
        #expect(restored == original)
    }

    // MARK: - 常量

    @Test("校准常量与规格 7.1、契约及裁定 R-2-4 一致，生产路径长度 = 4 × 目标 ARL0")
    func parametersMatchSpec() {
        // 规格给了数值的常量归 Task 1（裁定 R-1-2），这里只核对本任务消费它们的方式。
        #expect(EngineParameters.CUSUM.k == 0.5)                                  // 规格 7.1
        #expect(EngineParameters.CUSUM.targetARL0Days == 120)                     // 规格 7.1
        #expect(EngineParameters.CUSUM.calibrationSimulations == 10_000)          // 规格 7.1「10⁴ 条」
        // 本任务裁定的常量（`EngineParameters.Calibration`）。
        #expect(EngineParameters.Calibration.minimumResidualCount == 30)          // 契约 estimatePhi n<30 → nil
        #expect(EngineParameters.Calibration.lengthMultiplier == 4)               // 裁定：截断偏差 ≈ e⁻⁴
        #expect(EngineParameters.Calibration.productionSimulationLength == 480)   // 裁定 R-2-4：4 × 120
        #expect(EngineParameters.Calibration.productionSimulationLength
            == EngineParameters.Calibration.lengthMultiplier * Int(EngineParameters.CUSUM.targetARL0Days))
        #expect(EngineParameters.Calibration.phiBound == 0.95)
        #expect(EngineParameters.Calibration.thresholdLowerBound == 1)
        #expect(EngineParameters.Calibration.thresholdUpperBound == 20)
        #expect(EngineParameters.Calibration.bisectionIterations == 20)           // 裁定 R-2-4
    }
}

// 参考值生成脚本（Python 3，无第三方依赖；2026-09-18 用 Python 3.14.3 重生成，约 13 秒跑完）。
// 发生器部分与 SeededGeneratorTests.swift 末尾的脚本相同：**52 位映射**（`>> 12`、`2⁻⁵²`），与 Swift
// `SeededGenerator.nextUnitOpen()` 逐位一致（Task 2 按审查发现从 53 位改来，53 位在 k = 2⁵³ − 1 时会得到 1.0）。
// 均值与平方和用 `functools.reduce` 顺序累加，对应 Swift `reduce(0, +)`；Python ≥ 3.12 的内建 `sum()` 对浮点
// 是 Neumaier 补偿求和，与 Swift 不逐位。`calibrate` 里的 `sum(first_passage …)` 是整数和，不受影响。
//
// import math, functools, operator
// MASK = (1 << 64) - 1
// def splitmix64(x):
//     x = (x + 0x9E3779B97F4A7C15) & MASK
//     z = x
//     z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
//     z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
//     return z ^ (z >> 31), x
// def rotl(x, k): return ((x << k) | (x >> (64 - k))) & MASK
// class Gen:
//     def __init__(self, seed):
//         s, x = [], seed
//         for _ in range(4):
//             out, x = splitmix64(x); s.append(out)
//         self.s = s
//     def next(self):
//         s = self.s
//         result = (rotl((s[1] * 5) & MASK, 7) * 9) & MASK
//         t = (s[1] << 17) & MASK
//         s[2] ^= s[0]; s[3] ^= s[1]; s[1] ^= s[2]; s[0] ^= s[3]
//         s[2] ^= t; s[3] = rotl(s[3], 45)
//         return result
//     def unit_open(self): return ((self.next() >> 12) + 0.5) * 2.0 ** -52
//     def gaussian(self):
//         u1 = self.unit_open(); u2 = self.unit_open()
//         return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2)
//
// def clamp_phi(p): return min(0.95, max(-0.95, p))
//
// def estimate_phi(xs, minimum=30):
//     n = len(xs)
//     if n < minimum or any(not math.isfinite(v) for v in xs): return None
//     m = functools.reduce(operator.add, xs, 0.0) / n
//     c = [v - m for v in xs]
//     den = functools.reduce(operator.add, (v * v for v in c), 0.0)
//     if den == 0: return None
//     num = 0.0
//     for t in range(1, n): num += c[t] * c[t - 1]
//     return clamp_phi(num / den)
//
// def synthetic_ar1(phi, count, seed):
//     g = Gen(seed); sigma = math.sqrt(1 - phi * phi)
//     x = g.gaussian(); xs = [x]
//     for _ in range(count - 1):
//         x = phi * x + sigma * g.gaussian(); xs.append(x)
//     return xs
//
// def simulate_profile(g, phi, sigma, k, max_length, shift=0.0):
//     x = g.gaussian(); s = 0.0; running_max = 0.0; times = []; stats = []
//     for t in range(1, max_length + 1):
//         s = max(0.0, s + (x + shift) - k)
//         if s > running_max:
//             running_max = s; times.append(t); stats.append(s)
//         x = phi * x + sigma * g.gaussian()
//     return times, stats
//
// def first_passage(profile, h, max_length):
//     for t, s in zip(*profile):
//         if s > h: return t
//     return max_length
//
// def calibrate(phi, target, k, sims, max_length, seed):
//     phi = clamp_phi(phi); sigma = math.sqrt(1.0 - phi * phi)
//     g = Gen(seed)
//     profiles = [simulate_profile(g, phi, sigma, k, max_length) for _ in range(sims)]
//     lower, upper, best = 1.0, 20.0, None
//     for _ in range(20):
//         mid = (lower + upper) / 2.0
//         arl0 = sum(first_passage(p, mid, max_length) for p in profiles) / len(profiles)
//         if best is None or abs(arl0 - target) < abs(best[1] - target): best = (mid, arl0)
//         if arl0 < target: lower = mid
//         else: upper = mid
//     return best
//
// def detection_delay(phi, h, k, sims, max_length, seed, shift):
//     sigma = math.sqrt(1.0 - phi * phi); g = Gen(seed)   # 同一个 Gen 实例顺序生成 sims 条
//     return sum(first_passage(simulate_profile(g, phi, sigma, k, max_length, shift), h, max_length)
//                for _ in range(sims)) / sims
//
// print(repr(estimate_phi(synthetic_ar1(0.6, 500, 42))))       # 0.5898074494137251
// g = Gen(42); print(repr(estimate_phi([g.gaussian() for _ in range(500)])))  # -0.05832108093181011
// print(calibrate(0.0, 120.0, 0.5, 2000, 480, 42))              # (3.027679443359375, 120.016)
// print(calibrate(0.5, 120.0, 0.5, 2000, 480, 42))              # (5.37310791015625, 120.0325)
// print(calibrate(0.0, 120.0, 0.5, 2000, 480, 7))               # (3.04217529296875, 120.0465)
// print(calibrate(0.5, 120.0, 0.5, 2000, 480, 7))               # (5.402099609375, 119.98)
// print(calibrate(0.3, 120.0, 0.5, 500, 480, 42))               # (4.214599609375, 120.084)
// print(calibrate(0.3, 120.0, 0.5, 500, 480, 43))               # (4.205322265625, 120.356)
// print(calibrate(0.0, 20.0, 0.5, 1, 1, 1))                     # (10.5, 1.0)   退化尺寸：ARL0 恒为 1
// for seed in (1, 7, 42, 2026):                                 # 3.050 / 3.042 / 3.028 / 3.013
//     print(seed, calibrate(0.0, 120.0, 0.5, 2000, 480, seed))
// print(detection_delay(0.5, 5.37310791015625, 0.5, 2000, 480, 42, 1.0))   # 12.3425
// print(detection_delay(0.0, 3.027679443359375, 0.5, 2000, 480, 42, 1.0))  # 6.5
