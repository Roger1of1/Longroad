import Foundation

/// Qn 刻度估计（Rousseeuw & Croux 1993，JASA 88:1273–1283；有限样本修正 Croux & Rousseeuw 1992）。阶段 7 Task 10，裁定 R-P7-12。
///
/// Qn = d_n · c · {|x_i − x_j|; i < j} 的第 k 个次序统计量，k = C(h, 2)，h = ⌊n/2⌋ + 1，c = 2.2219（高斯下的渐近一致性常数）。
/// 高斯效率 82%，崩溃点 50%，不需要位置估计——急性基线的 15 夜 MAD 只有 37% 的效率（审计第 2 项），换成更长干净窗的 Qn 才让 z 的
/// 分母不再是噪声的主要来源。
///
/// 有限样本修正 d_n（经典版：Croux & Rousseeuw 1992 的表与近似式，robustbase ≤ 0.92 与原作者 Fortran 同值）：n ≤ 9 查表，
/// 否则 n 奇 n/(n + 1.4)、n 偶 n/(n + 3.8)。robustbase 0.93 起改了常数（2.21914）与修正式，两者在 n ≥ 30 时相差 < 1%；
/// 这里按计划 Task 10 的规则取经典版（裁定 R-P7-C2）。
///
/// 确定性：先升序排序（`sorted()`，与输入顺序无关），差值 x_j − x_i（j > i）在 IEEE 754 下恰等于 |x_i − x_j|；
/// n ≤ 61 时把全部 C(n, 2) 个差值排序后直接取第 k 个（计划：「n ≤ 61，O(n²) 直接算」）；n > 61（校准残差的经验方差）按值二分：
/// 在非负双精度的位模式上二分找最小的 d 使「差值 ≤ d 的对数」≥ k——双指针数对数，取到的恰是第 k 个差值本身，与直接排序逐位相同
///（`QnScaleTests` 在随机样本上对拍）。
public enum QnScale {

    /// 高斯下的渐近一致性常数 1 / (√2 · Φ⁻¹(5/8)) ≈ 2.2219（Rousseeuw & Croux 1993，式 2.3 之后）。
    public static let consistencyConstant = 2.2219

    /// n ≤ 9 的有限样本修正（Croux & Rousseeuw 1992，表 1）。
    static let smallSampleCorrections: [Double] = [0.399, 0.994, 0.512, 0.844, 0.611, 0.857, 0.669, 0.872]   // n = 2…9

    /// 直接排序的上限：急性刻度的干净窗 t−67…t−7 至多 61 夜（计划 Task 10）。
    static let directLimit = 61

    /// Qn；n < 2、含非有限值、或第 k 个差值为 0（常数序列、或过半数的值相同）时 nil——没有尺度，调用方退回别的刻度。
    public static func qn(_ values: [Double]) -> Double? {
        let n = values.count
        guard n >= 2, values.allSatisfy(\.isFinite) else { return nil }
        let sorted = values.sorted()
        let h = n / 2 + 1
        let k = h * (h - 1) / 2
        let statistic = n <= directLimit
            ? kthDifferenceDirect(sorted: sorted, k: k)
            : kthDifferenceBySelection(sorted: sorted, k: k)
        guard statistic > 0 else { return nil }
        return correction(n) * consistencyConstant * statistic
    }

    /// d_n。
    static func correction(_ n: Int) -> Double {
        if n <= 9 {
            return smallSampleCorrections[n - 2]
        }
        let size = Double(n)
        return n % 2 == 1 ? size / (size + 1.4) : size / (size + 3.8)
    }

    /// 全部 C(n, 2) 个差值排序后的第 k 个（k 从 1 计）。`sorted` 升序。
    static func kthDifferenceDirect(sorted: [Double], k: Int) -> Double {
        var differences: [Double] = []
        differences.reserveCapacity(sorted.count * (sorted.count - 1) / 2)
        for j in 1..<sorted.count {
            for i in 0..<j {
                differences.append(sorted[j] - sorted[i])
            }
        }
        differences.sort()
        return differences[k - 1]
    }

    /// 同一个第 k 个差值，按值二分：非负双精度的大小顺序与其位模式（UInt64）的顺序一致，在 [0, 最大差] 的位模式上二分，
    /// 找最小的 d 使 `count(≤ d) ≥ k`。计数是阶梯函数、只在实际出现的差值上跳，所以 d 恰是第 k 个差值。O(64 · n)。
    static func kthDifferenceBySelection(sorted: [Double], k: Int) -> Double {
        guard let first = sorted.first, let last = sorted.last else { return 0 }
        var low: UInt64 = 0                       // 0.0 的位模式
        var high = (last - first).bitPattern      // 最大差：count = C(n, 2) ≥ k
        while low < high {
            let middle = low + (high - low) / 2
            if countDifferences(sorted: sorted, atMost: Double(bitPattern: middle)) >= k {
                high = middle
            } else {
                low = middle + 1
            }
        }
        return Double(bitPattern: low)
    }

    /// 差值 x_j − x_i（i < j）≤ d 的对数。对固定的 j，fl(x_j − x_i) 随 x_i 增大单调不增；j 增大时满足条件的最小 i 单调不减，
    /// 所以双指针一趟 O(n)（浮点减法对单调输入保持单调，结论在舍入下照样成立）。
    static func countDifferences(sorted: [Double], atMost d: Double) -> Int {
        var count = 0
        var i = 0
        for j in 1..<sorted.count {
            while sorted[j] - sorted[i] > d {
                i += 1
            }
            count += j - i
        }
        return count
    }
}
