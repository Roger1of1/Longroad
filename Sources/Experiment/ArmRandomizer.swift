import Foundation

/// 计数器式确定性随机化（规格 9.2「各自独立随机化，p = 0.5，固定」；阶段 4 计划 Global Constraints「确定性」）。
///
/// 每个 (种子, 会话, 对, 因子) 是一个独立的计数器位置，不维护任何生成器状态：
///
///     x = seed ⊕ fnv1a64(sessionID 的 16 字节) ⊕ ((pairIndex · 2 + factorIndex + 1) · γ)   （γ = 0x9E3779B97F4A7C15，乘法模 2⁶⁴）
///     u = (splitmix64(x) >> 11) · 2⁻⁵³ ∈ [0, 1)
///     high ⇔ u < p
///
/// - `splitmix64` 是 Vigna splitmix64.c 的输出函数（Stafford 变体 13 混合），不含状态自增——自增已由计数器项的 γ 倍数给出。
/// - 同一会话两个因子占不同的计数器位（factorIndex：walkLength 0、readingInterval 1），同一因子不同对也不同位，所以
///   各位的输出互不相关；种子（`EngineSeed`，装机时生成一次）让不同设备的序列不同。
/// - 不用系统随机源与 `Hasher`（进程间种子不同）：同一输入跨进程、跨版本恒同一结果，任何一场会话的臂都能事后重放核对。
///   算法、常量、UUID 字节序由 `ArmRandomizerTests` 的黄金值钉住。
public enum ArmRandomizer {
    /// 黄金比例增量 γ = ⌊2⁶⁴ / φ⌋（SplitMix64 的状态步长）。
    static let gamma: UInt64 = 0x9E37_79B9_7F4A_7C15
    /// FNV-1a 64 位的初值与素数（Fowler–Noll–Vo 官方参数）。
    static let fnvOffsetBasis: UInt64 = 0xCBF2_9CE4_8422_2325
    static let fnvPrime: UInt64 = 0x0000_0100_0000_01B3

    /// 第 `pairIndex` 对（0 起）的 `factor` 是否取高水平。`p` 应在 [0, 1]：p = 1 恒高、p = 0 恒低（u < 1 恒成立、u < 0 恒不成立）。
    public static func isHigh(seed: UInt64, sessionID: UUID, pairIndex: Int, factor: ExperimentFactor, p: Double) -> Bool {
        uniform(seed: seed, sessionID: sessionID, pairIndex: pairIndex, factor: factor) < p
    }

    /// 该计数器位置的均匀数 u = (输出 >> 11) · 2⁻⁵³（取高 53 位，[0, 1) 上等距的 2⁵³ 个值之一）。
    static func uniform(seed: UInt64, sessionID: UUID, pairIndex: Int, factor: ExperimentFactor) -> Double {
        Double(draw(seed: seed, sessionID: sessionID, pairIndex: pairIndex, factor: factor) >> 11) * 0x1p-53
    }

    /// 该计数器位置的 64 位输出。`pairIndex` 必须 ≥ 0（违反是调用方编程错误）。
    static func draw(seed: UInt64, sessionID: UUID, pairIndex: Int, factor: ExperimentFactor) -> UInt64 {
        precondition(pairIndex >= 0, "对序号必须 ≥ 0")
        let counter = UInt64(pairIndex) &* 2 &+ factor.counterIndex &+ 1
        return splitMix64(seed ^ fnv1a64(sessionID) ^ (counter &* gamma))
    }

    // MARK: - 提示流（阶段 7 Task 8，裁定 R-P7-9）

    /// 提示流的计数器位：最高位为 1。臂流的计数器是 pairIndex · 2 + factorIndex + 1（实际 ≤ 2 · 6 + 2，远小于 2⁶³），
    /// 提示流取 2⁶³ + readingIndex，两条流的计数器位置永不重合，经 SplitMix64 混合后输出互不相关——提示与臂在设计上独立。
    static let promptStreamBit: UInt64 = 1 << 63

    /// 读段 `readingIndex`（0 起）走动段开始时的提示均匀数 u ∈ [0, 1)：x = seed ⊕ fnv1a64(sessionID) ⊕ ((2⁶³ + k) · γ)，
    /// u = (splitmix64(x) >> 11) · 2⁻⁵³。只看种子、会话号与读段号，不看任何臂（`SegmentPromptPolicy`）。`readingIndex` 必须 ≥ 0。
    public static func promptUniform(seed: UInt64, sessionID: UUID, readingIndex: Int) -> Double {
        precondition(readingIndex >= 0, "读段序号必须 ≥ 0")
        let counter = promptStreamBit | UInt64(readingIndex)
        return Double(splitMix64(seed ^ fnv1a64(sessionID) ^ (counter &* gamma)) >> 11) * 0x1p-53
    }

    /// SplitMix64 的输出函数：z ← (z ⊕ z≫30)·0xBF58476D1CE4E5B9；z ← (z ⊕ z≫27)·0x94D049BB133111EB；z ⊕ z≫31。
    static func splitMix64(_ x: UInt64) -> UInt64 {
        var z = x
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 会话 id 的 16 字节（RFC 4122 字节序，即 `uuidString` 从左到右）的 FNV-1a 64。
    static func fnv1a64(_ id: UUID) -> UInt64 {
        let b = id.uuid
        return fnv1a64(bytes: [b.0, b.1, b.2, b.3, b.4, b.5, b.6, b.7, b.8, b.9, b.10, b.11, b.12, b.13, b.14, b.15])
    }

    /// FNV-1a 64：h ← (h ⊕ byte) · prime，逐字节。
    static func fnv1a64(bytes: [UInt8]) -> UInt64 {
        bytes.reduce(fnvOffsetBasis) { hash, byte in (hash ^ UInt64(byte)) &* fnvPrime }
    }
}
