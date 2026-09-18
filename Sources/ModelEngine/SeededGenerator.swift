import Foundation

/// 可播种、可序列化、确定性的伪随机数发生器。
///
/// 算法：xoshiro256**（Blackman & Vigna 2018），
/// 参考实现 https://prng.di.unimi.it/xoshiro256starstar.c 。
/// 种子经 SplitMix64（https://prng.di.unimi.it/splitmix64.c）展开成 4 个状态字，
/// 这是作者推荐的播种方式，保证任何种子（含 0）都不会得到全零状态。
///
/// 规格 11.1：引擎纯值语义、确定性、可重放；全局约束禁止 `SystemRandomNumberGenerator`，
/// 所有随机性走本类型，种子由调用方传入。
/// 状态只有 4 个 UInt64，`Codable` 往返后继续产生同一序列。
public struct SeededGenerator: RandomNumberGenerator, Sendable, Equatable, Codable {

    // 四个状态字。对外不可见，只经 Codable 出入。
    private var s0: UInt64
    private var s1: UInt64
    private var s2: UInt64
    private var s3: UInt64

    /// 用 SplitMix64 把 64 位种子展开为 256 位状态。
    public init(seed: UInt64) {
        var x = seed
        s0 = Self.splitMix64(&x)
        s1 = Self.splitMix64(&x)
        s2 = Self.splitMix64(&x)
        s3 = Self.splitMix64(&x)
    }

    /// 直接给定状态字。仅供测试对拍公开参考向量（rand_xoshiro 的 known-answer test 用 [1,2,3,4]）。
    init(state: (UInt64, UInt64, UInt64, UInt64)) {
        s0 = state.0
        s1 = state.1
        s2 = state.2
        s3 = state.3
    }

    /// xoshiro256** 的一步。与参考 C 实现逐行对应。
    public mutating func next() -> UInt64 {
        let result = Self.rotl(s1 &* 5, 7) &* 9
        let t = s1 << 17
        s2 ^= s0
        s3 ^= s1
        s1 ^= s2
        s0 ^= s3
        s2 ^= t
        s3 = Self.rotl(s3, 45)
        return result
    }

    /// 严格落在开区间 (0, 1) 的均匀数：取高 52 位 k，加 0.5 后乘 2⁻⁵²。
    /// k ≤ 2⁵² − 1 时 k + 0.5 在双精度里恒精确，所以最小值 2⁻⁵³、最大值 1 − 2⁻⁵³：
    /// 永不为 0（`log` 永不取到 −∞），永不为 1。
    /// 不用 53 位（`>> 11`、`0x1p-53`）：k ≥ 2⁵² 时 k + 0.5 需要 54 位有效数字，就近偶数舍入把 0.5 丢掉，
    /// k = 2⁵³ − 1 时舍成 2⁵³，乘 2⁻⁵³ 恰好是 1.0，破坏开区间。
    /// 这一映射是重放契约的一部分：Task 10 的 Python 参考值依赖它（裁定 R-2-3）。
    public mutating func nextUnitOpen() -> Double {
        (Double(next() >> 12) + 0.5) * 0x1p-52
    }

    /// 标准正态，Box-Muller 变换（Box & Muller 1958）。
    /// 每次消耗两个均匀数（u₁、u₂ 连续两个 `nextUnitOpen()`），只返回余弦分量
    /// √(−2 ln u₁)·cos(2π u₂)、丢弃正弦分量：不缓存第二个值，状态就只有 4 个字，
    /// Codable 往返不需要额外字段。
    public mutating func nextGaussian() -> Double {
        let u1 = nextUnitOpen()
        let u2 = nextUnitOpen()
        let radius = (-2.0 * log(u1)).squareRoot()
        let angle = 2.0 * Double.pi * u2
        return radius * cos(angle)
    }

    // MARK: - 内部

    /// SplitMix64 的一步。常量来自 https://prng.di.unimi.it/splitmix64.c 。
    private static func splitMix64(_ x: inout UInt64) -> UInt64 {
        x &+= 0x9E37_79B9_7F4A_7C15
        var z = x
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 循环左移。k 只取 7 与 45，`64 − k` 不会为 0。
    private static func rotl(_ x: UInt64, _ k: UInt64) -> UInt64 {
        (x << k) | (x >> (64 - k))
    }
}
