import Foundation

/// 引擎内全部描述统计与分布函数。纯函数，无状态，同一输入逐位同一输出。
///
/// 约定：
/// - 输入必须是有限数；含 NaN 的数组排序结果未定义，调用方负责在构建特征行时过滤。
/// - 样本不足时返回 nil（不是 0、不是 NaN），与规格 4.4「缺失不插值」一致。
/// - 分布函数对非法参数（df ≤ 0、df 非有限、p ∉ [0,1]、NaN）返回 NaN 不崩溃（裁定 R-2-2）：
///   规格 12 的故障表把 NaN 视为「模型状态损坏」信号，Task 14 负责检测并降级，绝不传播。
///   df = +∞ 也算非法而不取正态极限：引擎里 df 是折扣累积的有限值（稳态 ≤ 50），出现 ∞ 只可能是
///   上游状态损坏，返回 NaN 让 Task 14 抓到，比静默换成 Φ 更安全。
/// - 数值算法的容差与迭代上限在 `EngineParameters.Numerics`（R-1-2 裁定值），本文件不含魔法数字。
public enum DeterministicStats {

    // MARK: - 描述统计

    /// 中位数。偶数个取中间两数的平均。空数组返回 nil。
    public static func median(_ xs: [Double]) -> Double? {
        guard !xs.isEmpty else { return nil }
        let sorted = xs.sorted()
        let n = sorted.count
        if n % 2 == 1 {
            return sorted[n / 2]
        }
        return (sorted[n / 2 - 1] + sorted[n / 2]) / 2
    }

    /// 绝对中位差 median(|x − center|)，**不乘** 1.4826。
    /// 规格 7.1 的 z 分母 1.4826 × MAD 由 RobustBaseline（Task 7）用 `EngineParameters.Baseline.madToSigma` 乘上去，
    /// 典型范围「中位数 ± 2 × MAD」用的是这里的原始 MAD。空数组返回 nil。
    public static func mad(_ xs: [Double], center: Double) -> Double? {
        median(xs.map { abs($0 - center) })
    }

    /// 算术平均，顺序累加 `reduce(0, +) / n`。空数组返回 nil。
    /// 与 Python `functools.reduce(operator.add, xs, 0.0) / n` 逐位一致；Python ≥ 3.12 的内建 `sum()`
    /// 对浮点改用 Neumaier 补偿求和，不逐位等于顺序累加（`sum([0.1]*10) == 1.0` 而顺序累加得 0.9999999999999999），
    /// Task 10 生成参考值不要用它。
    public static func mean(_ xs: [Double]) -> Double? {
        guard !xs.isEmpty else { return nil }
        return xs.reduce(0, +) / Double(xs.count)
    }

    /// 样本标准差（分母 n − 1）。n < 2 返回 nil。
    public static func sampleSD(_ xs: [Double]) -> Double? {
        guard xs.count >= 2, let m = mean(xs) else { return nil }
        let sumOfSquares = xs.reduce(0) { $0 + ($1 - m) * ($1 - m) }
        return (sumOfSquares / Double(xs.count - 1)).squareRoot()
    }

    /// 分位数，p ∈ [0, 1]（不是 0–100），线性插值（R 的 type 7 / NumPy 默认）：
    /// 秩 r = p·(n − 1)，在 sorted[⌊r⌋] 与 sorted[⌈r⌉] 之间按小数部分插值。
    /// 空数组或 p 越界（含 NaN）返回 nil。
    public static func percentile(_ xs: [Double], _ p: Double) -> Double? {
        guard !xs.isEmpty, p >= 0, p <= 1 else { return nil }
        let sorted = xs.sorted()
        let rank = p * Double(sorted.count - 1)
        let lower = Int(rank.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        let fraction = rank - Double(lower)
        return sorted[lower] + fraction * (sorted[upper] - sorted[lower])
    }

    // MARK: - 分布函数

    /// Student-t 分布函数 P(T ≤ x)，自由度 0 < df < ∞（可以非整数，引擎里 n_t 是折扣累积值）。
    /// 经正则化不完全贝塔函数：P = 1 − ½·I_{df/(df+x²)}(df/2, ½)（x ≥ 0），负 x 用对称性。
    /// 来源：Abramowitz & Stegun 26.5.27；Numerical Recipes 3rd ed. §6.14.10。
    /// df ≤ 0、df 非有限（NaN、±∞）或 x 为 NaN 返回 NaN。df = +∞ 不守卫会得到错值而不是 NaN：
    /// 贝塔参数 ∞/∞ = NaN 使 `regularizedIncompleteBeta` 的 `guard x > 0` 为假、返回 0，CDF 恒为 1。
    public static func studentTCDF(_ x: Double, df: Double) -> Double {
        guard df > 0, df.isFinite, !x.isNaN else { return .nan }
        if x == 0 { return 0.5 }
        if x.isInfinite { return x > 0 ? 1 : 0 }
        let betaArgument = df / (df + x * x)
        let tail = 0.5 * regularizedIncompleteBeta(a: df / 2, b: 0.5, x: betaArgument)
        return x > 0 ? 1 - tail : tail
    }

    /// Student-t 分位数：满足 studentTCDF(t, df) = p 的 t（裁定 R-2-3；Task 12 与 Task 14 用它取 90% 可信区间端点）。
    /// 用 studentTCDF 二分反解，确定性；括号上界从 Cauchy 分位数起按 2 倍扩张。
    /// p ∉ [0, 1]（含 NaN）、df ≤ 0 或 df 非有限返回 NaN；p = 0 / 1 返回 ∓∞。
    public static func studentTQuantile(_ p: Double, df: Double) -> Double {
        guard df > 0, df.isFinite, p >= 0, p <= 1 else { return .nan }
        if p == 0 { return -.infinity }
        if p == 1 { return .infinity }
        if p == 0.5 { return 0 }
        if p < 0.5 { return -studentTQuantile(1 - p, df: df) }

        // 上尾：在 [0, hi] 上二分。df ≥ 1 时 Cauchy 分位数已是上界；df < 1 时尾更重，循环扩张。
        var lo = 0.0
        var hi = max(1.0, abs(tan(Double.pi * (p - 0.5))))
        var expansions = 0
        while studentTCDF(hi, df: df) < p, hi.isFinite, expansions < EngineParameters.Numerics.quantileBracketExpansionLimit {
            hi *= 2
            expansions += 1
        }
        for _ in 0..<EngineParameters.Numerics.quantileBisectionLimit {
            let mid = lo + (hi - lo) / 2
            if mid <= lo || mid >= hi { break }   // 已到双精度相邻，再分无意义
            if studentTCDF(mid, df: df) < p {
                lo = mid
            } else {
                hi = mid
            }
        }
        return lo + (hi - lo) / 2
    }

    /// 标准正态分布函数 Φ(x) = ½·erfc(−x/√2)。用 erfc 而不是 ½(1 + erf(x/√2))：后者在下尾（x → −∞，1 + erf → 0）
    /// 发生抵消，Φ(−8) 已差 1.8%，Φ(−10) 直接得 0（正确值 7.6×10⁻²⁴）；测试的 Φ(−10) 一行盯它。
    /// NaN 输入经 erfc 自然传出 NaN。
    public static func normalCDF(_ x: Double) -> Double {
        0.5 * erfc(-x / 2.0.squareRoot())
    }

    // MARK: - 正则化不完全贝塔函数（内部）

    /// I_x(a, b)，Numerical Recipes 3rd ed. §6.4 的 betai：
    /// 前置因子用 lgamma 算，连分数在 x < (a+1)/(a+b+2) 时直接展开，否则用对称式
    /// I_x(a,b) = 1 − I_{1−x}(b,a) 保证收敛快。x ≤ 0 返回 0，x ≥ 1 返回 1。
    static func regularizedIncompleteBeta(a: Double, b: Double, x: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        let logPrefactor = lgamma(a + b) - lgamma(a) - lgamma(b)
            + a * log(x) + b * log(1 - x)
        let prefactor = exp(logPrefactor)
        if x < (a + 1) / (a + b + 2) {
            return prefactor * betaContinuedFraction(a: a, b: b, x: x).value / a
        }
        return 1 - prefactor * betaContinuedFraction(a: b, b: a, x: 1 - x).value / b
    }

    /// NR 的 betacf：修正 Lentz 法求连分数。容差与迭代上限取 `EngineParameters.Numerics`。
    /// 同时返回实际迭代次数（internal，仅供 `@testable` 测试钉住「远低于上限」；到达上限即表示未按判据收敛）。
    /// 实测：df = 10⁶、t = 1.96（a = 5×10⁵、b = ½）37 次；df ∈ [0.1, 10⁸]（每十倍 40 点）× t ∈ [0, 12]
    /// （步长 0.01）粗格点最坏 79 次（df ≈ 3162、t = 1.82），切换点 x ≈ (a+1)/(a+b+2) 附近细采样最坏 98 次
    /// （df ≈ 2884.03、t = 1.7365）。NR 说的 O(√max(a,b)) 是 a、b 同时很大且 x 靠近切换点时的界，
    /// 这里 b 恒为 ½，不适用。
    static func betaContinuedFraction(a: Double, b: Double, x: Double) -> (value: Double, iterations: Int) {
        let epsilon = EngineParameters.Numerics.continuedFractionEpsilon
        let floor = EngineParameters.Numerics.continuedFractionFloor
        let qab = a + b
        let qap = a + 1
        let qam = a - 1
        var c = 1.0
        var d = 1 - qab * x / qap
        if abs(d) < floor { d = floor }
        d = 1 / d
        var h = d
        var iterations = 0
        for m in 1...EngineParameters.Numerics.continuedFractionMaxIterations {
            iterations = m
            let mDouble = Double(m)
            let m2 = 2 * mDouble
            // 偶数项
            var aa = mDouble * (b - mDouble) * x / ((qam + m2) * (a + m2))
            d = 1 + aa * d
            if abs(d) < floor { d = floor }
            c = 1 + aa / c
            if abs(c) < floor { c = floor }
            d = 1 / d
            h *= d * c
            // 奇数项
            aa = -(a + mDouble) * (qab + mDouble) * x / ((a + m2) * (qap + m2))
            d = 1 + aa * d
            if abs(d) < floor { d = floor }
            c = 1 + aa / c
            if abs(c) < floor { c = floor }
            d = 1 / d
            let delta = d * c
            h *= delta
            if abs(delta - 1) < epsilon { break }
        }
        return (h, iterations)
    }
}
