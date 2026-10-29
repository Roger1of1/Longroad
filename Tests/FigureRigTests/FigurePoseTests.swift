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

    @Test("a strip's area scale is its map's determinant: 1 for a rigid part, negative where a shoe folds at push-off")
    func areaScale() {
        let square = RigRect(x: 0, y: 0, width: 8, height: 8)
        #expect(StripPose(source: square, transform: RigAffine(a: 0, b: 1, c: -1, d: 0, tx: 3, ty: 4)).areaScale == 1)
        #expect(StripPose(source: square, transform: RigAffine(a: -1, b: 0, c: 0, d: 2, tx: 0, ty: 0)).areaScale == -2)
        let walk = WalkParameters()
        var rig = FigureRig(parameters: walk, stripTolerance: 3)
        var folded: Set<FigurePart> = []
        for frame in 0..<33 {
            rig.advance(to: Double(FigureRig.warmUpCycles) * walk.cycleDuration + Double(frame) / 30)
            for part in rig.pose().parts {
                if !FigureSkin.bends(part.part) { #expect(abs(part.strips[0].areaScale - 1) < 1e-6, "\(part.part)") }
                if part.strips.contains(where: { $0.areaScale < 0 }) { folded.insert(part.part) }
            }
        }
        // The lab's crease turns the shoe inside out for a few tiles (tools/figure-rig/README.md, "Folds"): what the renderer
        // splits a part's layer at (FigureDrawing.joinedLayers).
        #expect(folded == [.shoeNear, .shoeFar])
    }
}
