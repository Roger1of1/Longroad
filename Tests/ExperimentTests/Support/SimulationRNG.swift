import Foundation
@testable import Experiment

/// 测试用的确定性伪随机源：SplitMix64 顺序生成（状态每次 + γ，输出经 `ArmRandomizer.splitMix64` 混合）。
/// 不用系统随机源：同一种子跨进程逐位同一序列，模拟测试可重放。
struct SimulationRNG {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= ArmRandomizer.gamma
        return ArmRandomizer.splitMix64(state)
    }

    /// [0, 1) 上的均匀数（高 53 位）。
    mutating func uniform() -> Double {
        Double(next() >> 11) * 0x1p-53
    }

    /// 标准正态（Box–Muller 的余弦支；u₁ ∈ (0, 1] 避开 ln 0）。
    mutating func gaussian() -> Double {
        let u1 = 1 - uniform()
        let u2 = uniform()
        return (-2 * log(u1)).squareRoot() * cos(2 * Double.pi * u2)
    }

    /// {0, …, upperBound − 1} 上的均匀整数（取模偏差 < 2⁻⁵⁰，测试里可忽略）。
    mutating func integer(below upperBound: Int) -> Int {
        precondition(upperBound > 0)
        return Int(next() % UInt64(upperBound))
    }

    /// Fisher–Yates 洗牌。
    mutating func shuffled<Element>(_ values: [Element]) -> [Element] {
        var result = values
        guard result.count > 1 else { return result }
        for i in stride(from: result.count - 1, to: 0, by: -1) {
            result.swapAt(i, integer(below: i + 1))
        }
        return result
    }
}
