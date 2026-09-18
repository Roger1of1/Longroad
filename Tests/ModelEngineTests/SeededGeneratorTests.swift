import Foundation
import Testing
@testable import ModelEngine

@Suite("可播种发生器")
struct SeededGeneratorTests {

    @Test("SplitMix64 展开种子 42 后的前 5 个 xoshiro256** 输出与 Python 参考实现逐位相等")
    func matchesPythonReference() {
        // 参考值算法：把 https://prng.di.unimi.it/splitmix64.c 与 xoshiro256starstar.c
        // 逐行翻译成 Python（64 位算术每步 & 0xFFFF_FFFF_FFFF_FFFF 截断），
        // seed = 42 经 4 次 SplitMix64 得状态
        //   [0xBDD732262FEB6E95, 0x28EFE333B266F103, 0x47526757130F9F52, 0x581CE1FF0E4AE394]，
        // 再连续调用 next() 5 次。Python 脚本原文见文件末尾注释。
        var g = SeededGenerator(seed: 42)
        let expected: [UInt64] = [
            0x15780B2E0C2EC716, 0x6104D9866D113A7E, 0xAE17533239E499A1,
            0xECB8AD4703B360A1, 0xFDE6DC7FE2EC5E64,
        ]
        let actual = (0..<5).map { _ in g.next() }
        #expect(actual == expected)
    }

    @Test("直接给定状态 [1,2,3,4] 时复现 rand_xoshiro 的公开 known-answer 向量")
    func matchesPublishedKnownAnswerVector() {
        // 来源：Rust crate rand_xoshiro，src/xoshiro256starstar.rs 里的 `#[test] fn reference`，
        // 该向量由 crate 作者用 Vigna 的参考 C 实现生成；文件末尾的 Python 脚本用状态 [1,2,3,4] 也得到同一列。
        // 它绕过 SplitMix64，单独锁定核心步进。
        var g = SeededGenerator(state: (1, 2, 3, 4))
        let expected: [UInt64] = [
            11520, 0, 1509978240, 1215971899390074240, 1216172134540287360,
            607988272756665600, 16172922978634559625, 8476171486693032832,
            10595114339597558777, 2904607092377533576,
        ]
        let actual = (0..<10).map { _ in g.next() }
        #expect(actual == expected)
    }

    @Test("种子 0 不会得到全零状态，首个输出与参考值相等且非零")
    func zeroSeedIsNotDegenerate() {
        // 若把种子直接当状态用，xoshiro 的全零状态会永远输出 0。参考值来自文件末尾脚本 seed_state(0)。
        var g = SeededGenerator(seed: 0)
        #expect(g.next() == 0x99EC5F36CB75F2B4)
    }

    @Test("同一种子两次构造产生相同序列，不同种子产生不同序列")
    func seedDeterminesSequence() {
        var a = SeededGenerator(seed: 2026)
        var b = SeededGenerator(seed: 2026)
        var c = SeededGenerator(seed: 2027)
        let fromA = (0..<100).map { _ in a.next() }
        let fromB = (0..<100).map { _ in b.next() }
        let fromC = (0..<100).map { _ in c.next() }
        #expect(fromA == fromB)
        #expect(fromA != fromC)
    }

    @Test("Codable 往返后状态相等且继续产生同一序列")
    func codableRoundTripContinuesSequence() throws {
        var original = SeededGenerator(seed: 99)
        for _ in 0..<37 { _ = original.next() }   // 走到序列中间再序列化，确保存的是当前状态而不是种子
        let data = try JSONEncoder().encode(original)
        var restored = try JSONDecoder().decode(SeededGenerator.self, from: data)
        #expect(restored == original)
        let fromOriginal = (0..<20).map { _ in original.next() }
        let fromRestored = (0..<20).map { _ in restored.next() }
        #expect(fromOriginal == fromRestored)
    }

    @Test("作为 RandomNumberGenerator 驱动标准库洗牌是确定性的")
    func drivesStandardLibraryDeterministically() {
        var a = SeededGenerator(seed: 5)
        var b = SeededGenerator(seed: 5)
        let items = Array(0..<50)
        let shuffledByA = items.shuffled(using: &a)
        let shuffledByB = items.shuffled(using: &b)
        #expect(shuffledByA == shuffledByB)
        #expect(shuffledByA != items)
    }

    @Test("开区间均匀数严格落在 (0,1)，前两个与参考值逐位相等")
    func unitOpenMatchesReference() {
        // 参考值 = ((next() >> 12) + 0.5) * 2⁻⁵²，用上面种子 42 的前两个 UInt64 在 Python 里算出。
        // 纯整数运算加一次精确的浮点缩放，跨平台逐位相等，所以用 ==。
        // 53 位版本（>> 11、2⁻⁵³）会得到 0.08386297105988222 / 0.37898025066266866，末位不同，这里会红。
        var g = SeededGenerator(seed: 42)
        #expect(g.nextUnitOpen() == 0.08386297105988227)
        #expect(g.nextUnitOpen() == 0.3789802506626686)

        var h = SeededGenerator(seed: 1)
        let samples = (0..<10_000).map { _ in h.nextUnitOpen() }
        #expect(samples.allSatisfy { $0 > 0 && $0 < 1 })
    }

    @Test("开区间端点：全 1 输出给 1 − 2⁻⁵³、全零状态给 2⁻⁵³，永不触到 0 或 1")
    func unitOpenEndpointsStayStrictlyInside() {
        // 上面 10⁴ 个样本对概率 2⁻⁵² 的端点事件没有牙齿，这里直接构造端点状态、走公开 API。
        // s1 = 0x99B0_5B05_B05B_05B0 使 next() = rotl(s1·5, 7)·9 = 0xFFFF_FFFF_FFFF_F800（高 52 位全 1）：
        // 53 位映射下 Double(2⁵³ − 1) + 0.5 需要 54 位有效数字，就近偶数舍入到 2⁵³，乘 2⁻⁵³ 恰好是 1.0，此断言会红；
        // 52 位映射下 2⁵² − 1 + 0.5 精确，得 1 − 2⁻⁵³ = 0.9999999999999999。
        var top = SeededGenerator(state: (0, 0x99B0_5B05_B05B_05B0, 0, 0))
        #expect(top.nextUnitOpen() == 1 - 0x1p-53)
        // 全零状态 next() 恒为 0（xoshiro 的退化不动点，公开 init 经 SplitMix64 永远到不了它），映射给最小值 2⁻⁵³。
        var bottom = SeededGenerator(state: (0, 0, 0, 0))
        #expect(bottom.nextUnitOpen() == 0x1p-53)
    }

    @Test("Box-Muller 前三个正态数与 Python 参考值一致")
    func gaussianMatchesReference() {
        // Python：u1, u2 = 连续两个开区间均匀数；z = sqrt(-2·log(u1)) · cos(2π·u2)。
        // 容差 1e-12 而不是逐位：log / cos 走各自平台的 libm，允许最后几位不同。
        // 若返回正弦分量、或 u1/u2 次序对调，第一个值就会偏离远超容差。
        var g = SeededGenerator(seed: 42)
        let expected = [-1.6132237513849157, 0.7816920450573493, 0.015871293375985075]
        for e in expected {
            let z = g.nextGaussian()
            #expect(abs(z - e) <= 1e-12, "期望 \(e)，实际 \(z)")
        }
    }

    @Test("两万个正态样本的均值、方差与 |z|<1 占比落在理论值附近")
    func gaussianSampleMoments() {
        var g = SeededGenerator(seed: 7)
        let n = 20_000
        let zs = (0..<n).map { _ in g.nextGaussian() }
        let mean = zs.reduce(0, +) / Double(n)
        let variance = zs.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(n - 1)
        let withinOne = Double(zs.filter { abs($0) < 1 }.count) / Double(n)
        // 均值标准误 1/√n ≈ 0.007，取 4 倍；方差标准误 √(2/n) ≈ 0.01，取 5 倍；
        // 占比标准误 √(0.68·0.32/n) ≈ 0.0033，取 4.5 倍。
        // 若返回均匀数（方差 1/12）或漏掉 sqrt(-2 log u)，方差断言立即失败。
        #expect(abs(mean) <= 0.03)
        #expect(abs(variance - 1) <= 0.05)
        #expect(abs(withinOne - 0.6827) <= 0.015)
    }
}

// 参考值生成脚本（Python 3，无第三方依赖）：
//
// MASK = (1 << 64) - 1
// def splitmix64(x):
//     x = (x + 0x9E3779B97F4A7C15) & MASK
//     z = x
//     z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
//     z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
//     return z ^ (z >> 31), x
// def rotl(x, k): return ((x << k) | (x >> (64 - k))) & MASK
// def seed_state(seed):
//     s, x = [], seed
//     for _ in range(4):
//         out, x = splitmix64(x); s.append(out)
//     return s
// def next(s):
//     result = (rotl((s[1] * 5) & MASK, 7) * 9) & MASK
//     t = (s[1] << 17) & MASK
//     s[2] ^= s[0]; s[3] ^= s[1]; s[1] ^= s[2]; s[0] ^= s[3]
//     s[2] ^= t; s[3] = rotl(s[3], 45)
//     return result
// def unit_open(s): return ((next(s) >> 12) + 0.5) * 2.0 ** -52
// def gaussian(s):
//     import math
//     u1, u2 = unit_open(s), unit_open(s)
//     return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2)
//
// s = seed_state(42); [hex(next(s)) for _ in range(5)]        → 前 5 个 UInt64
// s = seed_state(0);  hex(next(s))                            → 种子 0 的首个输出
// s = [1, 2, 3, 4];   [next(s) for _ in range(10)]            → known-answer 向量
// s = seed_state(42); unit_open(s), unit_open(s)              → 前两个开区间均匀数
// s = seed_state(42); [gaussian(s) for _ in range(3)]         → 前三个正态数
