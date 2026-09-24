import Foundation
import ModelEngine

/// 实验室用的抽样原语。全部只经 `nextUnitOpen()` / `nextGaussian()` 取数（ModelEngine 的重放契约映射，R-2-3），
/// 不用标准库的 `random(in:using:)`：它的取数算法不在 Swift 的稳定性承诺里，换工具链可能改变序列，回放就不可重现了。
extension SeededGenerator {

    /// [lower, upper) 上的均匀数。
    mutating func uniform(_ lower: Double, _ upper: Double) -> Double {
        lower + (upper - lower) * nextUnitOpen()
    }

    /// 以概率 `probability` 为真。每次恰好消耗一个均匀数（无论结果），调用方据此保持取数次数固定。
    mutating func bernoulli(_ probability: Double) -> Bool {
        nextUnitOpen() < probability
    }

    /// [lower, upper] 闭区间上的等概率整数。`upper < lower` 是调用方编程错误。
    mutating func integer(_ lower: Int, _ upper: Int) -> Int {
        precondition(upper >= lower, "integer(\(lower), \(upper))：上界小于下界")
        let span = Double(upper - lower + 1)
        let offset = Int((nextUnitOpen() * span).rounded(.down))
        return lower + min(offset, upper - lower)
    }

    /// 正态数。
    mutating func normal(mean: Double, sd: Double) -> Double {
        mean + sd * nextGaussian()
    }

    /// Poisson(λ)，Knuth 乘积法（本实验室里 λ ≤ 30，逐个乘足够）。λ ≤ 0 返回 0、不取数。
    mutating func poisson(_ lambda: Double) -> Int {
        guard lambda > 0 else { return 0 }
        let limit = exp(-lambda)
        var product = nextUnitOpen()
        var count = 0
        while product > limit {
            product *= nextUnitOpen()
            count += 1
        }
        return count
    }

    /// 从非空数组里等概率取一个。空数组是调用方编程错误。
    mutating func pick<Element>(_ options: [Element]) -> Element {
        precondition(!options.isEmpty, "pick：候选为空")
        return options[integer(0, options.count - 1)]
    }
}
