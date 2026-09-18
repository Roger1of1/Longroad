import Foundation
import Testing
@testable import ModelEngine

@Suite("确定性统计")
struct DeterministicStatsTests {

    /// 全局约束：浮点断言用 abs(a−b) <= tol，容差在每条断言处说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    // MARK: - 描述统计

    @Test("中位数：奇数取中、偶数取中间两数平均、乱序输入、空数组 nil")
    func medianHandlesParityOrderAndEmpty() {
        #expect(DeterministicStats.median([5, 1, 3]) == 3)
        #expect(DeterministicStats.median([4, 1, 3, 2]) == 2.5)
        #expect(DeterministicStats.median([7]) == 7)
        #expect(DeterministicStats.median([]) == nil)
    }

    @Test("MAD 是绝对偏差的中位数，不乘 1.4826，空数组 nil")
    func madIsUnscaled() {
        // 偏差 [2,1,0,1,97] 的中位数是 1；若乘了 1.4826 会得到 1.4826。
        #expect(DeterministicStats.mad([1, 2, 3, 4, 100], center: 3) == 1)
        #expect(DeterministicStats.mad([2, 2, 2], center: 2) == 0)
        #expect(DeterministicStats.mad([], center: 0) == nil)
    }

    @Test("均值：普通数组与空数组")
    func meanHandlesEmpty() {
        #expect(DeterministicStats.mean([1, 2, 3, 4]) == 2.5)
        #expect(DeterministicStats.mean([]) == nil)
    }

    @Test("样本标准差用 n−1 分母，n<2 返回 nil")
    func sampleSDUsesBesselCorrection() throws {
        // [2,4,4,4,5,5,7,9]：总体 SD 恰为 2，样本 SD = √(32/7) = 2.138089935299395。
        // 若误用 n 分母会得到 2.0，差 0.138，远大于容差 1e-12（√ 与除法的舍入量级）。
        let sd = try #require(DeterministicStats.sampleSD([2, 4, 4, 4, 5, 5, 7, 9]))
        #expect(isApproximatelyEqual(sd, 2.138089935299395, tolerance: 1e-12))
        #expect(DeterministicStats.sampleSD([3, 3, 3]) == 0)
        #expect(DeterministicStats.sampleSD([1]) == nil)
        #expect(DeterministicStats.sampleSD([]) == nil)
    }

    @Test("分位数按 p·(n−1) 秩线性插值，p 取 [0,1]，端点与越界")
    func percentileInterpolatesLinearly() {
        let xs: [Double] = [30, 10, 40, 20]
        #expect(DeterministicStats.percentile(xs, 0) == 10)
        #expect(DeterministicStats.percentile(xs, 1) == 40)
        #expect(DeterministicStats.percentile(xs, 0.5) == 25)
        // 秩 0.25·3 = 0.75 → 10 + 0.75·(20−10) = 17.5。最近邻法会给 20，可区分。
        #expect(DeterministicStats.percentile(xs, 0.25) == 17.5)
        // 秩 0.9·3 = 2.7 → 30 + 0.7·10 = 37：若 p 被当成 0–100 解释，0.9 会落在最小值附近。
        #expect(DeterministicStats.percentile(xs, 0.9) == 37)
        #expect(DeterministicStats.percentile([9], 0.3) == 9)
        #expect(DeterministicStats.percentile([], 0.5) == nil)
        #expect(DeterministicStats.percentile([1, 2], 1.1) == nil)
        #expect(DeterministicStats.percentile([1, 2], -0.1) == nil)
        #expect(DeterministicStats.percentile([1, 2], .nan) == nil)
    }

    // MARK: - 不完全贝塔函数（内部，@testable）

    @Test("正则化不完全贝塔函数与三个闭式对拍，覆盖直接分支与对称分支")
    func regularizedIncompleteBetaMatchesClosedForms() {
        // 闭式：I_x(a,1) = x^a；I_x(1,b) = 1 − (1−x)^b；I_x(2,2) = x²(3−2x)。
        // x = 0.7 时 0.7 > (2+1)/(2+2+2) = 0.5，走对称分支 1 − I_{0.3}(2,2)；x = 0.2 走直接分支。
        // 容差 1e-14：lgamma/exp 前置因子的相对误差量级。
        let tolerance = 1e-14
        #expect(isApproximatelyEqual(DeterministicStats.regularizedIncompleteBeta(a: 2.5, b: 1, x: 0.3), 0.049295030175464945, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.regularizedIncompleteBeta(a: 1, b: 2.5, x: 0.3), 0.5900365869983031, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.regularizedIncompleteBeta(a: 2, b: 2, x: 0.7), 0.784, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.regularizedIncompleteBeta(a: 2, b: 2, x: 0.2), 0.104, tolerance: tolerance))
        #expect(DeterministicStats.regularizedIncompleteBeta(a: 2, b: 2, x: 0) == 0)
        #expect(DeterministicStats.regularizedIncompleteBeta(a: 2, b: 2, x: 1) == 1)
    }

    // MARK: - Student-t

    @Test("Student-t 分布函数与 df=1,2,3,4 的闭式值对拍")
    func studentTCDFMatchesClosedForms() {
        // 闭式（Abramowitz & Stegun 26.7）：
        //   df=1：½ + atan(t)/π（Cauchy）；df=2：½ + t/(2√(t²+2))；
        //   df=3：½ + [atan(t/√3) + t√3/(t²+3)]/π；
        //   df=4：½ + t/(2√(t²+4))·[1 + ½·4/(t²+4)]。
        // 参考值用 Python math 按上式算出。容差 1e-12：连分数收敛判据 1e-15，
        // 前置因子经 lgamma/exp 有约 1e-14 的相对误差。
        // 控制者给的表值 t(2.0, df=4) 的 CDF = 0.9419 是第一条的四位截断。
        let tolerance = 1e-12
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(2.0, df: 4), 0.9419417382415922, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(2.0, df: 3), 0.9303370157205785, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(1.0, df: 1), 0.75, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(1.5, df: 2), 0.8638034375544994, tolerance: tolerance))
        // t=0.5, df=4 落在 x > (a+1)/(a+b+2) 的对称分支 I_x(a,b) = 1 − I_{1−x}(b,a)。
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(0.5, df: 4), 0.6783350184090684, tolerance: tolerance))
    }

    @Test("Student-t 分布函数的对称性、零点、无穷与非法自由度")
    func studentTCDFSymmetryAndEdges() {
        #expect(DeterministicStats.studentTCDF(0, df: 4) == 0.5)
        let upper = DeterministicStats.studentTCDF(2.0, df: 4)
        let lower = DeterministicStats.studentTCDF(-2.0, df: 4)
        // 对称性 F(−t) = 1 − F(t)：两边走同一条尾概率路径，只差一次减法，容差 1e-15。
        #expect(isApproximatelyEqual(lower, 1 - upper, tolerance: 1e-15))
        #expect(isApproximatelyEqual(lower, 0.058058261758407836, tolerance: 1e-12))
        #expect(DeterministicStats.studentTCDF(.infinity, df: 4) == 1)
        #expect(DeterministicStats.studentTCDF(-.infinity, df: 4) == 0)
        #expect(DeterministicStats.studentTCDF(1, df: 0).isNaN)
        #expect(DeterministicStats.studentTCDF(1, df: -3).isNaN)
        #expect(DeterministicStats.studentTCDF(1, df: .nan).isNaN)
        #expect(DeterministicStats.studentTCDF(.nan, df: 4).isNaN)
        // df = +∞ 满足 df > 0 却不合法：不守卫 isFinite 时贝塔参数 ∞/∞ = NaN，尾概率静默变 0，这里会得到 1.0 而不是 NaN。
        #expect(DeterministicStats.studentTCDF(1, df: .infinity).isNaN)
        #expect(DeterministicStats.studentTCDF(1, df: -.infinity).isNaN)
    }

    @Test("自由度 10⁶ 时 Student-t 逼近正态")
    func studentTCDFApproachesNormalForLargeDF() {
        // 理论差 ≈ (t³+t)·φ(t)/(4·df) = 9.49×0.0584/(4×10⁶) ≈ 1.39×10⁻⁷，取容差 1e-6。
        // 这条只验证大自由度的精度；连分数的迭代数由下一条单独钉住（这里 a = 5×10⁵ 实测只需 37 次）。
        let t = DeterministicStats.studentTCDF(1.96, df: 1_000_000)
        #expect(isApproximatelyEqual(t, DeterministicStats.normalCDF(1.96), tolerance: 1e-6))
    }

    @Test("Lentz 连分数在 df = 10⁶ 与切换点附近的最坏样本都远低于迭代上限")
    func continuedFractionConvergesFarBelowLimit() {
        // 迭代数只用 + − × ÷（IEEE 精确），跨平台确定。实测（Swift 6.2.4）：
        //   df = 10⁶、t = 1.96：a = 5×10⁵、x = 0.99999616 < 切换点 0.99999700，直接分支，37 次；
        //   df ∈ [0.1, 10⁸]（每十倍 40 点）× t ∈ [0, 12]（步长 0.01）粗格点最坏 79 次（df ≈ 3162、t = 1.82）；
        //   切换点 x ≈ (a+1)/(a+b+2) 附近细采样最坏 98 次（df ≈ 2884.03、t = 1.7365）。
        // 断言取约 1.5 倍余量。把 continuedFractionEpsilon 改成 0（永不按判据收敛）会跑满上限，两处都红；
        // 把上限改到低于实际迭代数，「< 上限」会红。
        let limit = EngineParameters.Numerics.continuedFractionMaxIterations
        let large = DeterministicStats.betaContinuedFraction(a: 500_000, b: 0.5, x: 1_000_000 / (1_000_000 + 1.96 * 1.96))
        #expect(large.iterations <= 60)
        #expect(large.iterations < limit)
        let df = 2884.031503126541, t = 1.7365
        let nearSwitch = DeterministicStats.betaContinuedFraction(a: df / 2, b: 0.5, x: df / (df + t * t))
        #expect(nearSwitch.iterations <= 150)
        #expect(nearSwitch.iterations < limit)
    }

    @Test("Student-t 分位数反解出闭式分位数与表值")
    func studentTQuantileMatchesReference() {
        // df=1：tan(π(p−½))；df=2：q√(2/(1−q²))，q = 2p−1；df=4：对闭式 CDF 二分反解（Python）。
        // 二分到双精度相邻，误差由 CDF 的 1e-14 误差除以尾部密度（≈0.05）放大，实测与闭式差 ≤ 1e-14。
        // 容差 1e-11 留 3 个量级余量；quantileBisectionLimit 不足以把括号收到 1e-11 时这里翻红（变异见文末表）。
        let tolerance = 1e-11
        #expect(isApproximatelyEqual(DeterministicStats.studentTQuantile(0.95, df: 1), 6.313751514675031, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.studentTQuantile(0.975, df: 2), 4.302652729749463, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.studentTQuantile(0.95, df: 4), 2.1318467863266495, tolerance: tolerance))   // 表值 2.132
        #expect(isApproximatelyEqual(DeterministicStats.studentTQuantile(0.975, df: 4), 2.7764451051977934, tolerance: tolerance))  // 表值 2.776
        #expect(isApproximatelyEqual(DeterministicStats.studentTQuantile(0.05, df: 4), -2.1318467863266495, tolerance: tolerance))
    }

    @Test("Student-t 分位数的端点、非法输入与非整数自由度的往返")
    func studentTQuantileEdgesAndRoundTrip() {
        #expect(DeterministicStats.studentTQuantile(0.5, df: 4) == 0)
        #expect(DeterministicStats.studentTQuantile(1, df: 4) == .infinity)
        #expect(DeterministicStats.studentTQuantile(0, df: 4) == -.infinity)
        #expect(DeterministicStats.studentTQuantile(1.2, df: 4).isNaN)
        #expect(DeterministicStats.studentTQuantile(-0.1, df: 4).isNaN)
        #expect(DeterministicStats.studentTQuantile(.nan, df: 4).isNaN)
        #expect(DeterministicStats.studentTQuantile(0.9, df: 0).isNaN)
        // df = +∞：不守卫 isFinite 时 CDF 恒为 1，二分一路向左，得到 ≈ 1.5×10⁻⁹⁰ 而不是 NaN。
        #expect(DeterministicStats.studentTQuantile(0.9, df: .infinity).isNaN)
        // 引擎里 df 是折扣累积的非整数（如 n_t = 3.5）：CDF(quantile(p)) 应回到 p。
        let q = DeterministicStats.studentTQuantile(0.9, df: 3.5)
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(q, df: 3.5), 0.9, tolerance: 1e-10))
        // df < 1 时尾比 Cauchy 重，括号必须扩张才能包住分位数。
        let heavy = DeterministicStats.studentTQuantile(0.99, df: 0.5)
        #expect(heavy > 31.82)   // 31.82 是 df=1 的 0.99 分位数；df=0.5 的必须更大
        #expect(isApproximatelyEqual(DeterministicStats.studentTCDF(heavy, df: 0.5), 0.99, tolerance: 1e-10))
    }

    // MARK: - 正态

    @Test("正态分布函数与表值对拍")
    func normalCDFMatchesTables() {
        // 参考值 = 0.5·erfc(−x/√2) 用 Python math.erfc 算出；Φ(2.5758…) 是 99.5% 分位的定义值。
        // 控制者给的表值 Φ(1.96) = 0.9750 是第一条的四位截断。
        // 容差 1e-12：erfc 在 Darwin libm 里误差 ≤ 1 ulp，值域 ~1 时 ulp ≈ 2e-16。
        // 深下尾 Φ(−10) = 7.619853024160593e-24 单独一行：½(1 + erf(x/√2)) 形式在这里抵消成 0，
        // Φ(−1.96)、Φ(−40) 都区分不了两种写法（前者误差 ~1e-17，后者两种都恰好是 0）。
        // 容差 1e-35 对 7.6e-24 是 1.3e-12 的相对误差，erfc 的 1 ulp ≈ 1.7e-39，余量充足。
        let tolerance = 1e-12
        #expect(DeterministicStats.normalCDF(0) == 0.5)
        #expect(isApproximatelyEqual(DeterministicStats.normalCDF(1.96), 0.9750021048517795, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.normalCDF(-1.96), 0.02499789514822043, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.normalCDF(1.0), 0.8413447460685429, tolerance: tolerance))
        #expect(isApproximatelyEqual(DeterministicStats.normalCDF(2.5758293035489), 0.995, tolerance: 1e-10))
        #expect(isApproximatelyEqual(DeterministicStats.normalCDF(-10), 7.619853024160593e-24, tolerance: 1e-35))
        #expect(DeterministicStats.normalCDF(-40) == 0)
        #expect(DeterministicStats.normalCDF(40) == 1)
        #expect(DeterministicStats.normalCDF(.nan).isNaN)
    }
}
