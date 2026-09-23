import Foundation
import Testing
@testable import VitalsCore

@Suite("PiecewiseLinear")
struct PiecewiseLinearTests {

    private let xs: [Double] = [4_000, 6_000, 8_000, 10_000]
    private let ys: [Double] = [2.2, 0, -1.7, -2.8]

    @Test("两端封顶、节点逐位取值、段内线性")
    func clampsKnotsAndSegments() {
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 0) == 2.2)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 4_000) == 2.2)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 6_000) == 0)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 8_000) == -1.7)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 10_000) == -2.8)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 25_000) == -2.8)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 5_000) == 1.1)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 9_000) == -2.25)
        // 单节点：任何 x 都取唯一值。
        #expect(PiecewiseLinear.interpolate(xs: [3], ys: [7], at: -1) == 7)
        #expect(PiecewiseLinear.interpolate(xs: [3], ys: [7], at: 99) == 7)
    }

    @Test("非有限 x：NaN 与 −∞ 取首值，+∞ 取末值")
    func nonFiniteInputs() {
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: .nan) == 2.2)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: -.infinity) == 2.2)
        #expect(PiecewiseLinear.interpolate(xs: xs, ys: ys, at: .infinity) == -2.8)
    }

    @Test("舍入顺序钉死为 y0 + (y1 − y0) × ((x − x0) / (x1 − x0))")
    func roundingOrderIsFractionForm() {
        // 5 999.75 步：fraction 形式得 0.00027500000000024727；旧的 (y1 − y0) × (x − x0) / (x1 − x0)
        // 得 0.0002749999999998032（绝对差 4.4e-16）。这条逐位断言防止有人把舍入顺序改回去。
        let value = PiecewiseLinear.interpolate(xs: xs, ys: ys, at: 5_999.75)
        #expect(value == 0.00027500000000024727)
        #expect(value != 0.0002749999999998032)
    }
}
