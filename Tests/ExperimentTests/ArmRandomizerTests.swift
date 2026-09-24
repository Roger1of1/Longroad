import Foundation
import Testing
@testable import Experiment

@Suite("计数器式确定性随机化（规格 9.2：各因子独立、p = 0.5 固定、可重放）")
struct ArmRandomizerTests {
    @Test("随机化：同一 (seed, 会话, 对, 因子) 恒同一结果")
    func sameInputsSameDraw() {
        for pair in 0..<ExperimentConstants.pairsPerSession {
            for factor in ExperimentFactor.allCases {
                let first = ArmRandomizer.isHigh(
                    seed: ExperimentFixture.seed, sessionID: ExperimentFixture.sessionID, pairIndex: pair, factor: factor, p: 0.5
                )
                for _ in 0..<100 {
                    #expect(ArmRandomizer.isHigh(
                        seed: ExperimentFixture.seed, sessionID: ExperimentFixture.sessionID, pairIndex: pair, factor: factor, p: 0.5
                    ) == first)
                }
                // 原始 64 位输出也逐位相同（不止比较后的布尔）。
                #expect(ArmRandomizer.draw(seed: ExperimentFixture.seed, sessionID: ExperimentFixture.sessionID, pairIndex: pair, factor: factor)
                    == ArmRandomizer.draw(seed: ExperimentFixture.seed, sessionID: ExperimentFixture.sessionID, pairIndex: pair, factor: factor))
            }
        }
    }

    @Test("p = 1 恒高、p = 0 恒低（固定赢家的记法）")
    func degenerateProbabilities() {
        for counter in 0..<2_000 {
            let id = ExperimentFixture.sessionID(counter)
            for factor in ExperimentFactor.allCases {
                #expect(ArmRandomizer.isHigh(seed: 7, sessionID: id, pairIndex: counter % 6, factor: factor, p: 1))
                #expect(!ArmRandomizer.isHigh(seed: 7, sessionID: id, pairIndex: counter % 6, factor: factor, p: 0))
            }
        }
    }

    /// 样本量 n = 10⁵：比例的标准误 √(0.25 / 10⁵) = 0.00158，3 倍 = 0.0047 < 0.005；
    /// 两因子独立时样本相关 r 的标准误 ≈ 1/√n = 0.0032，3 倍 = 0.0095 < 0.01。
    /// 会话 id 取低熵的顺序计数器（最保守的输入），对序号 = 计数器 mod 6。
    @Test("随机化：10⁵ 次抽样高水平比例 ∈ 0.5 ± 0.005（3 倍标准误 0.0047），两因子相关 |r| < 0.01")
    func proportionAndIndependence() {
        let n = 100_000
        var walk: [Double] = []
        var interval: [Double] = []
        walk.reserveCapacity(n)
        interval.reserveCapacity(n)
        for counter in 0..<n {
            let id = ExperimentFixture.sessionID(counter)
            let pair = counter % ExperimentConstants.pairsPerSession
            walk.append(ArmRandomizer.isHigh(seed: ExperimentFixture.seed, sessionID: id, pairIndex: pair, factor: .walkLength, p: 0.5) ? 1 : 0)
            interval.append(ArmRandomizer.isHigh(seed: ExperimentFixture.seed, sessionID: id, pairIndex: pair, factor: .readingInterval, p: 0.5) ? 1 : 0)
        }
        let meanWalk = walk.reduce(0, +) / Double(n)
        let meanInterval = interval.reduce(0, +) / Double(n)
        #expect(isApproximatelyEqual(meanWalk, 0.5, tolerance: 0.005))
        #expect(isApproximatelyEqual(meanInterval, 0.5, tolerance: 0.005))

        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for (x, y) in zip(walk, interval) {
            sxy += (x - meanWalk) * (y - meanInterval)
            sxx += (x - meanWalk) * (x - meanWalk)
            syy += (y - meanInterval) * (y - meanInterval)
        }
        let r = sxy / (sxx * syy).squareRoot()
        #expect(abs(r) < 0.01)

        // 同一因子相邻两对（k 与 k + 1）也独立：W_k 与 W_{k+1} 的抽样不共用计数器。
        var lagged: [(Double, Double)] = []
        for counter in 0..<n / 2 {
            let id = ExperimentFixture.sessionID(counter)
            let a = ArmRandomizer.isHigh(seed: ExperimentFixture.seed, sessionID: id, pairIndex: 0, factor: .walkLength, p: 0.5) ? 1.0 : 0
            let b = ArmRandomizer.isHigh(seed: ExperimentFixture.seed, sessionID: id, pairIndex: 1, factor: .walkLength, p: 0.5) ? 1.0 : 0
            lagged.append((a, b))
        }
        let meanA = lagged.map(\.0).reduce(0, +) / Double(lagged.count)
        let meanB = lagged.map(\.1).reduce(0, +) / Double(lagged.count)
        var lxy = 0.0, lxx = 0.0, lyy = 0.0
        for (a, b) in lagged {
            lxy += (a - meanA) * (b - meanB)
            lxx += (a - meanA) * (a - meanA)
            lyy += (b - meanB) * (b - meanB)
        }
        // n = 5 × 10⁴：3 / √n = 0.0134。
        #expect(abs(lxy / (lxx * lyy).squareRoot()) < 0.0135)
    }

    /// 参考值：SplitMix64 输出函数取 Vigna splitmix64.c 种子 0 的前三个输出（混合 γ、2γ、3γ）；FNV-1a 64 取官方测试向量；
    /// 整条计数器管线的三组输出由独立的 Python 实现算出（2026-09-24）。任一处改算法、常量或字节序都会红。
    @Test("SplitMix64 黄金值（三组输入的 64 位输出，钉住算法跨版本不变）")
    func goldenValues() {
        #expect(ArmRandomizer.splitMix64(0x9E37_79B9_7F4A_7C15) == 0xE220_A839_7B1D_CDAF)
        #expect(ArmRandomizer.splitMix64(0x3C6E_F372_FE94_F82A) == 0x6E78_9E6A_A1B9_65F4)
        #expect(ArmRandomizer.splitMix64(0xDAA6_6D2C_7DDF_743F) == 0x06C4_5D18_8009_454F)

        #expect(ArmRandomizer.fnv1a64(bytes: []) == 0xCBF2_9CE4_8422_2325)
        #expect(ArmRandomizer.fnv1a64(bytes: Array("a".utf8)) == 0xAF63_DC4C_8601_EC8C)
        #expect(ArmRandomizer.fnv1a64(bytes: Array("foobar".utf8)) == 0x8594_4171_F739_67E8)
        #expect(ArmRandomizer.fnv1a64(ExperimentFixture.sessionID) == 0xC18E_58EC_4D3E_D1A8)

        let zero = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
        let other = UUID(uuidString: "E621E1F8-C36C-495A-93FC-0C247A3E6E5F") ?? zero
        #expect(ArmRandomizer.draw(seed: 0, sessionID: zero, pairIndex: 0, factor: .walkLength) == 0x58AF_BD2C_15F4_16CF)
        #expect(ArmRandomizer.draw(seed: 0x0123_4567_89AB_CDEF, sessionID: ExperimentFixture.sessionID, pairIndex: 3, factor: .readingInterval)
            == 0xD84E_0452_45C3_E6AA)
        #expect(ArmRandomizer.draw(seed: .max, sessionID: other, pairIndex: 5, factor: .walkLength) == 0x0506_BC01_F797_F037)

        // u = (输出 >> 11) · 2⁻⁵³：0.3464… < 0.5 高；0.8449… ≥ 0.5 低；0.0196… < 0.5 高。
        #expect(isApproximatelyEqual(ArmRandomizer.uniform(seed: 0, sessionID: zero, pairIndex: 0, factor: .walkLength), 0.34643156362831484, tolerance: 1e-15))
        #expect(ArmRandomizer.isHigh(seed: 0, sessionID: zero, pairIndex: 0, factor: .walkLength, p: 0.5))
        #expect(!ArmRandomizer.isHigh(seed: 0x0123_4567_89AB_CDEF, sessionID: ExperimentFixture.sessionID, pairIndex: 3, factor: .readingInterval, p: 0.5))
        #expect(ArmRandomizer.isHigh(seed: .max, sessionID: other, pairIndex: 5, factor: .walkLength, p: 0.5))
    }
}
