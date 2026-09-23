import Foundation

/// 引擎内全部描述统计（中位数、MAD、均值、样本标准差、分位数）。纯函数，无状态，同一输入逐位同一输出。
/// ModelEngine、AgeEngine、SceneEngine、FocusSession、Ingestion、AppCore 共用这一份，不各自手写；
/// Student-t / 正态分布函数依赖 `EngineParameters.Numerics`，留在 ModelEngine 的 `extension DeterministicStats`。
///
/// 约定：
/// - 输入必须是有限数；含 NaN 的数组排序结果未定义，调用方负责在构建特征行时过滤。
/// - 样本不足时返回 nil（不是 0、不是 NaN），与规格 4.4「缺失不插值」一致。
/// - 求和一律顺序累加（见 `mean`），换成补偿求和会改变末位，与 Python 参考值不再逐位一致。
public enum DeterministicStats {

    // MARK: - 描述统计

    /// 中位数。偶数个取中间两数的平均。空数组返回 nil。
    public static func median(_ xs: [Double]) -> Double? {
        medianOfSorted(xs.sorted())
    }

    /// 已升序排好的数组的中位数，与 `median` 同式：奇数取中间，偶数取 `(a + b) / 2`（不是防溢出写法 `a + (b − a) / 2`，两者末位可能不同）。
    /// 空数组返回 nil。给已经维护着有序窗的调用方（皮温 60 日趋势的滑动窗）省一次拷贝与排序；不检查是否有序。
    public static func medianOfSorted(_ sorted: [Double]) -> Double? {
        guard !sorted.isEmpty else { return nil }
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

    /// 算术平均，从 0 起按迭代顺序（数组与切片即下标顺序）累加 `reduce(0, +) / n`。空集合返回 nil。
    /// 与 Python `functools.reduce(operator.add, xs, 0.0) / n` 逐位一致；Python ≥ 3.12 的内建 `sum()`
    /// 对浮点改用 Neumaier 补偿求和，不逐位等于顺序累加（`sum([0.1]*10) == 1.0` 而顺序累加得 0.9999999999999999），
    /// Task 10 生成参考值不要用它。
    ///
    /// 收任意 `Collection<Double>`：切片（`ArraySlice`）直接传，不必先 `Array(...)` 拷一份；同一串值不论装在数组还是切片里，
    /// 累加顺序相同、结果逐位相同。`@inlinable` 让调用方按具体类型特化，不走见证表。
    @inlinable
    public static func mean(_ xs: some Collection<Double>) -> Double? {
        guard !xs.isEmpty else { return nil }
        return xs.reduce(0, +) / Double(xs.count)
    }

    /// 样本标准差（分母 n − 1）。n < 2 返回 nil。等于 `sampleSD(xs, mean: mean(xs))`。
    @inlinable
    public static func sampleSD(_ xs: some Collection<Double>) -> Double? {
        guard xs.count >= 2, let m = mean(xs) else { return nil }
        return sampleSD(xs, mean: m)
    }

    /// 样本标准差（分母 n − 1），均值由调用方给：已经为别的用途算过 `mean(xs)` 的调用方不必再算一遍。
    /// 平方和从 0 起按迭代顺序累加 `(x − m)²`；`m` 取 `mean(xs)` 时与 `sampleSD(xs)` 逐位相同。n < 2 返回 nil。
    @inlinable
    public static func sampleSD(_ xs: some Collection<Double>, mean m: Double) -> Double? {
        guard xs.count >= 2 else { return nil }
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
}
