import Foundation
import Testing
@testable import ModelEngine

@Suite("引擎内部矩阵")
struct MatrixTests {

    @Test("乘法、转置、矩阵乘向量与内积对拍手算")
    func multiplyTransposeAndDot() {
        let a = Matrix(rows: 2, cols: 3, storage: [1, 2, 3, 4, 5, 6])
        let b = Matrix(rows: 3, cols: 2, storage: [7, 8, 9, 10, 11, 12])
        // [1·7+2·9+3·11, 1·8+2·10+3·12; 4·7+5·9+6·11, 4·8+5·10+6·12]
        #expect((a * b).storage == [58, 64, 139, 154])
        #expect(a.transposed().storage == [1, 4, 2, 5, 3, 6])
        #expect(a.multiplied(by: [1, 0, -1]) == [-2, -2])
        #expect(Matrix.dot([1, 2, 3], [4, 5, 6]) == 32)
        #expect((a - a).storage == [0, 0, 0, 0, 0, 0])
        #expect((a + a).storage == [2, 4, 6, 8, 10, 12])
        #expect(a.scaled(by: 0.5).storage == [0.5, 1, 1.5, 2, 2.5, 3])
    }

    @Test("块对角拼接、单位阵与外积")
    func blockDiagonalIdentityAndOuter() {
        let m = Matrix.blockDiagonal([Matrix.identity(1), Matrix(rows: 2, cols: 2, storage: [1, 2, 3, 4])])
        #expect(m.rows == 3 && m.cols == 3)
        #expect(m.storage == [1, 0, 0, 0, 1, 2, 0, 3, 4])
        #expect(Matrix.identity(2).storage == [1, 0, 0, 1])
        #expect(Matrix.outer([1, 2], [3, 4]).storage == [3, 4, 6, 8])
    }

    @Test("子矩阵读出与写回")
    func submatrixRoundTrip() {
        var m = Matrix(rows: 3, cols: 3, storage: [1, 2, 3, 4, 5, 6, 7, 8, 9])
        let sub = m.submatrix(rows: [0, 2], cols: [0, 2])
        #expect(sub.storage == [1, 3, 7, 9])
        m.setSubmatrix(Matrix(rows: 2, cols: 2, storage: [10, 30, 70, 90]), rows: [0, 2], cols: [0, 2])
        #expect(m.storage == [10, 2, 30, 4, 5, 6, 70, 8, 90])
    }

    /// 随机 n×n（元素 ±[0, 10)，含正负零之外的一般值），供组合运算与逐个算子的比特对拍。
    private static func randomMatrix(_ n: Int, generator: inout SeededGenerator) -> Matrix {
        Matrix(rows: n, cols: n, storage: (0..<(n * n)).map { _ in (generator.nextUnitOpen() - 0.5) * 20 })
    }

    private static func bits(_ m: Matrix) -> [UInt64] {
        m.storage.map(\.bitPattern)
    }

    @Test("DLM 每步用的组合运算与逐个算子逐位相同：夹心乘、I − u vᵀ、原地加缩放外积、原地缩放、行列缩放、原地对称化（1…9 维随机矩阵）")
    func fusedOperationsMatchComposedOperators() {
        var generator = SeededGenerator(seed: 2_026_0922)
        for n in 1...9 {
            for _ in 0..<20 {
                let m = Self.randomMatrix(n, generator: &generator)
                let r = Self.randomMatrix(n, generator: &generator)
                let u = (0..<n).map { _ in generator.nextUnitOpen() - 0.5 }
                let v = (0..<n).map { _ in generator.nextUnitOpen() * 3 }
                let factor = generator.nextUnitOpen() * 2
                let factors = (0..<n).map { _ in 1 / (0.9 + generator.nextUnitOpen() * 0.1).squareRoot() }

                #expect(Self.bits(Matrix.sandwich(m, r)) == Self.bits(m * r * m.transposed()))
                #expect(Self.bits(Matrix.identityMinusOuter(u, v)) == Self.bits(Matrix.identity(n) - Matrix.outer(u, v)))

                var added = r
                added.addScaledOuter(u, by: factor)
                #expect(Self.bits(added) == Self.bits(r + Matrix.outer(u, u).scaled(by: factor)))

                var scaled = r
                scaled.scale(by: factor)
                #expect(Self.bits(scaled) == Self.bits(r.scaled(by: factor)))

                var rescaled = r
                rescaled.scaleRowsAndColumns(by: factors)
                var expected = Matrix(rows: n, cols: n)
                for i in 0..<n {
                    for j in 0..<n {
                        expected[i, j] = r[i, j] * factors[i] * factors[j]
                    }
                }
                #expect(Self.bits(rescaled) == Self.bits(expected))

                var symmetric = r
                symmetric.symmetrize()
                #expect(Self.bits(symmetric) == Self.bits(r.symmetrized()))
            }
        }
    }

    @Test("对称化后逐位对称，对已对称矩阵是恒等")
    func symmetrizeIsIdempotentOnSymmetric() {
        let m = Matrix(rows: 2, cols: 2, storage: [1, 0.1, 0.3, 2]).symmetrized()
        #expect(m[0, 1] == m[1, 0])
        #expect(abs(m[0, 1] - 0.2) <= 1e-15)   // (0.1 + 0.3)/2，容差 1 ulp 量级
        let symmetric = Matrix(rows: 2, cols: 2, storage: [1, 0.30000000000000004, 0.30000000000000004, 2])
        #expect(symmetric.symmetrized() == symmetric)
    }
}
