import Foundation

/// 分段线性插值的唯一实现：寿命表查表、FRIEND 与 HUNT 的 VO2 max 常模、步数当量（结算版与画面版阶梯）共用。
/// 放在 VitalsCore 是因为画面版阶梯 `MicrolifeLadder` 在 widget 进程里插值，而 widget 不链接 AgeEngine。
public enum PiecewiseLinear {

    /// 节点 `(xs[i], ys[i])` 间线性插值，两端封顶：x ≤ 首节点取首值，x ≥ 末节点取末值，不外推。
    ///
    /// - `xs` 严格升序、有限，与 `ys` 等长且非空（调用方的类型在构造时已校验；这里只守等长非空）。
    /// - 恰在内部节点 xs[i] 上取以它为左端的段、fraction = 0，返回 ys[i] 本身。
    /// - 段内 `y0 + (y1 − y0) × fraction`，`fraction = (x − x0) / (x1 − x0)`：先算比例再乘差，舍入顺序固定，
    ///   改顺序会动末位（`MicrolifeConverter` 旧写法 `(y1 − y0) × (x − x0) / (x1 − x0)` 在步数当量表上与此绝对差
    ///   ≤ 4.4 × 10⁻¹⁶，即 |y| ≈ 2 处的 1 ulp；节点与两端逐位相同）。
    /// - x 为 NaN 时两道比较都为假，落到首值；+∞ 取末值、−∞ 取首值。
    public static func interpolate(xs: [Double], ys: [Double], at x: Double) -> Double {
        precondition(!xs.isEmpty && xs.count == ys.count, "插值节点必须非空且 xs、ys 等长")
        let count = xs.count
        guard x > xs[0] else { return ys[0] }
        guard x < xs[count - 1] else { return ys[count - 1] }
        var index = 0
        while index + 1 < count - 1, x >= xs[index + 1] {
            index += 1
        }
        let x0 = xs[index], x1 = xs[index + 1]
        let y0 = ys[index], y1 = ys[index + 1]
        let fraction = (x - x0) / (x1 - x0)
        return y0 + (y1 - y0) * fraction
    }
}
