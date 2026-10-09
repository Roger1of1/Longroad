import Foundation

/// 数值算法常量（R-1-2 意义上的裁定值，由本任务 Task 2 认领）。
///
/// 规格没有给这些数：11.1 只要求引擎确定性、可重放。它们决定 `DeterministicStats` 里
/// Lentz 连分数与二分反解**何时停**，不改变任何结果到 1e-12 以上；写在这里而不是散落在
/// 算法文件里，是为了满足全局约束「常量集中在 EngineParameters」。
/// 来源：Numerical Recipes 3rd ed. §6.4（EPS / FPMIN / MAXIT）与本包的二分实现。裁定日期 2026-09-18。
///
/// 不在这里的：SplitMix64 / xoshiro256** 的乘数、移位量、`>> 12` 与 `0x1p-52` 是算法定义，
/// 改了就不是那个算法，留在 `SeededGenerator.swift` 并注明出处。
extension EngineParameters {
    public enum Numerics {
        /// 连分数收敛判据：相邻两次迭代的乘子与 1 的差小于此值即停。
        // 裁定值，规格未给：NR §6.4 的 EPS，取双精度机器 ε（2.2×10⁻¹⁶）的量级；再小会因舍入永不满足而跑到上限。
        public static let continuedFractionEpsilon: Double = 1e-15
        /// 避免除零的下限（NR 的 FPMIN）。
        // 裁定值，规格未给：NR §6.4 的 FPMIN；远小于任何正常量级、又远大于最小正规数 2.2×10⁻³⁰⁸。
        public static let continuedFractionFloor: Double = 1e-300
        /// 连分数最大迭代次数，只是防死循环的保险。
        // 裁定值，规格未给：实测 df = 10⁶、t = 1.96 需 37 次收敛；df ∈ [0.1, 10⁸]（每十倍 40 点）
        // × t ∈ [0, 12]（步长 0.01）粗格点最坏 79 次（df ≈ 3162、t = 1.82），切换点附近细采样最坏 98 次
        // （df ≈ 2884.03、t = 1.7365）；测试「Lentz 连分数…」钉住这两点分别 ≤ 60 / ≤ 150 且严格小于此上限。
        public static let continuedFractionMaxIterations: Int = 10_000
        /// Student-t 分位数括号扩张上限。
        // 裁定值，规格未给：2^2000 远超 Double 值域，循环必因 hi 变为 ∞ 而先停；这个数只保证循环有界。
        public static let quantileBracketExpansionLimit: Int = 2000
        /// Student-t 分位数二分步数上限。
        // 裁定值，规格未给：Double 从 2^1024 到 2^-1074 相邻只需约 2100 步；实际括号 ≤ 2^11 时约 65 步就到相邻双精度，
        // 300 足够；测试「Student-t 分位数反解…」的 1e-11 容差在步数不足时翻红。
        public static let quantileBisectionLimit: Int = 300
    }
}
