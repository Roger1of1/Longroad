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

    @Test("对称化后逐位对称，对已对称矩阵是恒等")
    func symmetrizeIsIdempotentOnSymmetric() {
        let m = Matrix(rows: 2, cols: 2, storage: [1, 0.1, 0.3, 2]).symmetrized()
        #expect(m[0, 1] == m[1, 0])
        #expect(abs(m[0, 1] - 0.2) <= 1e-15)   // (0.1 + 0.3)/2，容差 1 ulp 量级
        let symmetric = Matrix(rows: 2, cols: 2, storage: [1, 0.30000000000000004, 0.30000000000000004, 2])
        #expect(symmetric.symmetrized() == symmetric)
    }
}
