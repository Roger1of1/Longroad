import Foundation
import Testing
@testable import ModelEngine

/// `QnScale`（阶段 7 Task 10，裁定 R-P7-12）：参考值、退化输入、稳健性、两种算法逐位一致。
@Suite("QnScale：Rousseeuw–Croux Qn（阶段 7 Task 10）")
struct QnScaleTests {

    /// 固定样本（前 5 / 10 / 31 / 61 个）。
    static let sample: [Double] = [
        50.0, 53.975, 51.233, 47.723, 52.982, 52.395, 48.9, 50.146, 53.077, 52.69, 47.116, 50.553, 54.999, 50.174, 48.585,
        51.077, 53.638, 50.243, 48.315, 53.82, 51.587, 48.271, 51.116, 53.457, 51.622, 47.012, 51.648, 54.821, 49.125, 49.033,
        52.011, 52.949, 49.487, 49.199, 54.348, 50.567, 48.006, 52.204, 53.442, 50.538, 47.306, 52.657, 54.267, 48.259, 49.81,
        52.676, 52.0, 49.066, 50.256, 54.497, 49.472, 48.14, 53.265, 53.034, 49.582, 47.96, 53.444, 53.41, 47.692, 50.813,
        52.984,
    ]

    /// 参考值是独立的 Python 蛮力实现（全部 C(n, 2) 个差值排序取第 C(⌊n/2⌋ + 1, 2) 个 × 经典 d_n × 2.2219）算出后钉住的；
    /// robustbase ≤ 0.92 的 `Qn(x)` 同一定义（0.93 起换了常数与修正，见 `QnScale` 说明、裁定 R-P7-C2）。
    @Test("已知样本对拍参考值（经典 d_n 与 2.2219；n = 5、10、31、61）")
    func referenceValues() throws {
        let expected: [(n: Int, qn: Double)] = [
            (5, 3.2798710164000044), (10, 2.0061502898550763), (31, 2.5149302067901234), (61, 2.3392975048076887),
        ]
        for (n, value) in expected {
            let qn = try #require(QnScale.qn(Array(Self.sample.prefix(n))))
            #expect(abs(qn - value) <= 1e-12 * value, "n = \(n)：\(qn) vs \(value)")
        }
    }

    @Test("有限样本修正：n ≤ 9 查表，n 奇 n/(n + 1.4)、n 偶 n/(n + 3.8)")
    func finiteSampleCorrection() {
        #expect(QnScale.correction(2) == 0.399)
        #expect(QnScale.correction(9) == 0.872)
        #expect(QnScale.correction(31) == 31 / 32.4)
        #expect(QnScale.correction(60) == 60 / 63.8)
    }

    @Test("常数序列、过半数相同、n < 2、含非有限值 → nil")
    func degenerateInputs() {
        #expect(QnScale.qn(Array(repeating: 52, count: 30)) == nil)
        #expect(QnScale.qn(Array(repeating: 52, count: 20) + [53, 54, 55, 56, 57]) == nil)
        #expect(QnScale.qn([1]) == nil)
        #expect(QnScale.qn([]) == nil)
        #expect(QnScale.qn([1, 2, .nan, 4]) == nil)
        #expect(QnScale.qn([1, 2, .infinity, 4]) == nil)
    }

    @Test("单个离群值影响有界：n = 31 里一个值换成 10⁶，Qn 变化不到 30%")
    func singleOutlierIsBounded() throws {
        let clean = Array(Self.sample.prefix(31))
        var contaminated = clean
        contaminated[7] = 1_000_000
        let before = try #require(QnScale.qn(clean))
        let after = try #require(QnScale.qn(contaminated))
        #expect(abs(after - before) / before < 0.3)
    }

    @Test("与输入顺序无关（先排序）")
    func orderInvariant() {
        let values = Array(Self.sample.prefix(31))
        #expect(QnScale.qn(values) == QnScale.qn(values.reversed()))
    }

    @Test("n > 61 的按值二分与直接排序取到同一个差值（随机样本，含并列）")
    func selectionMatchesDirectSort() {
        var generator = SeededGenerator(seed: 20_260_925)
        for n in [2, 3, 10, 61, 62, 97, 150, 333] {
            // 取到 0.25 的倍数制造并列，考验阶梯函数的端点。
            let values = (0..<n).map { _ in (generator.nextGaussian() * 8).rounded() / 4 }.sorted()
            let h = n / 2 + 1
            let k = h * (h - 1) / 2
            let direct = QnScale.kthDifferenceDirect(sorted: values, k: k)
            let selected = QnScale.kthDifferenceBySelection(sorted: values, k: k)
            #expect(direct.bitPattern == selected.bitPattern, "n = \(n)")
        }
    }

    @Test("高斯样本上 Qn ≈ σ（n = 2,000，σ = 1.3，误差 < 5%）")
    func consistentForGaussian() throws {
        var generator = SeededGenerator(seed: 7)
        let values = (0..<2_000).map { _ in 1.3 * generator.nextGaussian() }
        let qn = try #require(QnScale.qn(values))
        #expect(abs(qn - 1.3) / 1.3 < 0.05)
    }
}
