import Foundation

/// Benjamini–Hochberg 的 q 值（计划 Task 25，裁定 R-P7-31）：一次运行里全部可评估的（行为，结局）对一起调整。纯函数、确定性。
///
/// 按 p 升序（并列按输入下标）排出秩 i = 1…m，q_(i) = min_{j ≥ i} min(1, m · p_(j) / j)（阶梯上的累积最小，保证单调）；
/// 按输入顺序返回。BH 在正相关的检验之间（同一天的行为、同一夜的结局）仍控制 FDR（PRDS，Benjamini & Yekutieli 2001）。
/// p 非有限或不在 [0, 1] 里按 1 处理（不会因为一个坏值让别的对被报出）。
public enum BenjaminiHochberg {

    public static func qValues(_ pValues: [Double]) -> [Double] {
        let m = pValues.count
        guard m > 0 else { return [] }
        let p = pValues.map { $0.isFinite && $0 >= 0 && $0 <= 1 ? $0 : 1 }
        let order = p.indices.sorted { (p[$0], $0) < (p[$1], $1) }
        var q = [Double](repeating: 1, count: m)
        var running = 1.0
        for rank in stride(from: m, through: 1, by: -1) {
            let index = order[rank - 1]
            running = min(running, p[index] * Double(m) / Double(rank))
            q[index] = min(running, 1)
        }
        return q
    }
}
