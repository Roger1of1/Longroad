import Foundation
import Testing
@testable import VitalsCore

/// 描述统计的泛型入口（任意 `Collection<Double>`）、给定均值的样本 SD、已排序数组的中位数：与改前的实现逐位相同。
///
/// 改前的三个实现原样抄在下面当参照（`legacy*`）：新入口换了参数类型、`median` 改为转调 `medianOfSorted`，
/// 断言比的是 `bitPattern`，末位差一点也算错。
@Suite("确定性统计：泛型入口与有序中位数")
struct DeterministicStatsEntryTests {

    // MARK: - 改前的实现（参照）

    private static func legacyMedian(_ xs: [Double]) -> Double? {
        guard !xs.isEmpty else { return nil }
        let sorted = xs.sorted()
        let n = sorted.count
        if n % 2 == 1 {
            return sorted[n / 2]
        }
        return (sorted[n / 2 - 1] + sorted[n / 2]) / 2
    }

    private static func legacyMean(_ xs: [Double]) -> Double? {
        guard !xs.isEmpty else { return nil }
        return xs.reduce(0, +) / Double(xs.count)
    }

    private static func legacySampleSD(_ xs: [Double]) -> Double? {
        guard xs.count >= 2, let m = legacyMean(xs) else { return nil }
        let sumOfSquares = xs.reduce(0) { $0 + ($1 - m) * ($1 - m) }
        return (sumOfSquares / Double(xs.count - 1)).squareRoot()
    }

    // MARK: - 随机数组

    /// SplitMix64：测试内自带的确定性生成器（VitalsCore 测试不依赖 ModelEngine 的 `SeededGenerator`）。
    private struct SplitMix64: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// 400 个长度 0…40 的数组，逐个元素随机取量级（1e-3 … 1e4）与正负、带重复值——奇偶长度、相等值与末位舍入都覆盖到。
    /// 量级逐元素混着取是为了让中间两数常常相差悬殊或异号：两数相近时 `(a + b) / 2` 与 `a + (b − a) / 2` 恰好逐位相同
    ///（`b − a` 无舍入），只有相差悬殊时才分得开公式。
    private static let arrays: [[Double]] = {
        var generator = SplitMix64(state: 20_260_922)
        let scales = [1e-3, 1, 36.5, 1e4]
        return (0..<400).map { _ in
            let count = Int.random(in: 0...40, using: &generator)
            var values = (0..<count).map { _ in
                Double.random(in: -1...1, using: &generator) * scales[Int.random(in: 0..<scales.count, using: &generator)]
            }
            if count > 3 {
                values[count - 1] = values[0]   // 相等值
            }
            return values
        }
    }()

    private static func sameBits(_ a: Double?, _ b: Double?) -> Bool {
        a?.bitPattern == b?.bitPattern
    }

    // MARK: - 中位数

    @Test("medianOfSorted：奇数取中、偶数取中间两数之和 / 2、空数组 nil")
    func medianOfSortedBasics() {
        #expect(DeterministicStats.medianOfSorted([1, 3, 5]) == 3)
        #expect(DeterministicStats.medianOfSorted([1, 2, 3, 4]) == 2.5)
        #expect(DeterministicStats.medianOfSorted([7]) == 7)
        #expect(DeterministicStats.medianOfSorted([]) == nil)
    }

    @Test("随机数组：medianOfSorted(排好序) 与 median(原数组) 逐位相等，也与改前的 median 逐位相等")
    func medianOfSortedMatchesMedianBitwise() {
        var mismatches = 0
        for xs in Self.arrays {
            let legacy = Self.legacyMedian(xs)
            if !Self.sameBits(DeterministicStats.medianOfSorted(xs.sorted()), DeterministicStats.median(xs)) { mismatches += 1 }
            if !Self.sameBits(DeterministicStats.median(xs), legacy) { mismatches += 1 }
        }
        #expect(mismatches == 0)
    }

    // MARK: - 均值与样本 SD

    @Test("随机数组：泛型入口收数组或切片，均值与样本 SD 都与改前逐位相等")
    func genericEntriesMatchLegacyBitwise() {
        var mismatches = 0
        for xs in Self.arrays {
            if !Self.sameBits(DeterministicStats.mean(xs), Self.legacyMean(xs)) { mismatches += 1 }
            if !Self.sameBits(DeterministicStats.sampleSD(xs), Self.legacySampleSD(xs)) { mismatches += 1 }
            // 切片：同一串值、同一顺序，不先拷成数组。
            let slice = xs.dropFirst(xs.count / 3)
            if !Self.sameBits(DeterministicStats.mean(slice), Self.legacyMean(Array(slice))) { mismatches += 1 }
            if !Self.sameBits(DeterministicStats.sampleSD(slice), Self.legacySampleSD(Array(slice))) { mismatches += 1 }
            // 给定均值：传 mean(xs) 时与 sampleSD(xs) 逐位相同。
            if let m = DeterministicStats.mean(slice),
               !Self.sameBits(DeterministicStats.sampleSD(slice, mean: m), Self.legacySampleSD(Array(slice))) {
                mismatches += 1
            }
        }
        #expect(mismatches == 0)
    }

    @Test("sampleSD(_:mean:)：n < 2 返回 nil；用的是传入的均值（不自己重算）")
    func sampleSDWithGivenMean() throws {
        #expect(DeterministicStats.sampleSD([1], mean: 1) == nil)
        #expect(DeterministicStats.sampleSD([Double](), mean: 0) == nil)
        // [1, 3] 的均值是 2，SD = √2；传 0 当均值则平方和 = 1 + 9 = 10，SD = √10。
        let given = try #require(DeterministicStats.sampleSD([1, 3], mean: 0))
        #expect(given == 10.0.squareRoot())
        #expect(DeterministicStats.sampleSD([1, 3], mean: 2) == 2.0.squareRoot())
    }
}
