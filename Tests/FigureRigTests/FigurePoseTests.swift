import Testing
@testable import FigureRig

@Suite("FigurePose")
struct FigurePoseTests {

    @Test("the parts are the PSD's twenty, by file name")
    func partNames() {
        #expect(FigurePart.allCases.count == 20)
        #expect(Set(FigurePart.allCases.map(\.rawValue)).count == 20)
        #expect(FigurePart.forearmNear.rawValue == "farm_near")
    }

    @Test("an affine map follows the CGAffineTransform convention")
    func affine() {
        let map = RigAffine(a: 0, b: 1, c: -1, d: 0, tx: 10, ty: 20)
        let point = map.apply(x: 2, y: 3)
        #expect(point.x == 7)
        #expect(point.y == 22)
        #expect(RigAffine.identity.apply(x: 4, y: 5) == (x: 4, y: 5))
    }
}
