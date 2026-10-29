import CoreGraphics
import FigureRig
import Foundation
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// The watercolor figure (D-UI-13, the parts lab): what it takes from the parameters besides its pose.
@Suite("Watercolor figure")
struct WatercolorFigureStyleTests {

    @Test("A sketch fades to the placeholder's sketch opacity; otherwise the parameters' opacity")
    func sketchAndOpacity() {
        let sketch = WatercolorFigureStyle(parameters: SceneSamples.parameters(sketch: .figureSketch, figureOpacity: 0.8))
        #expect(sketch.isSketch)
        #expect(sketch.layerOpacity == SceneTheme.Placeholder.sketchFigureOpacity)
        let plain = WatercolorFigureStyle(parameters: SceneSamples.parameters(figureOpacity: 0.8))
        #expect(!plain.isSketch)
        #expect(plain.layerOpacity == 0.8)
    }

    @Test("Reading holds a book; walking does not")
    func book() {
        #expect(WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: .reading)).holdsBook)
        #expect(!WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: .walking)).holdsBook)
    }
}

/// The figure's art: the 20 part images in the package, matching their generated table (`FigurePartArt`,
/// tools/watercolor-art/build_figure_parts.py), and the scene art beside them.
@Suite("Watercolor art")
@MainActor
struct WatercolorArtTests {

    @Test("Every part image is in the package, decodes, and has its table's pixel size")
    func partImages() throws {
        #expect(WatercolorArt.isAvailable, "the watercolor art is missing from the package's resources")
        for part in FigurePart.allCases {
            let image = try #require(WatercolorArt.image(part), "\(part)")
            let entry = FigurePartArt.entry(part)
            #expect(image.width == entry.image.width, "\(part)")
            #expect(image.height == entry.image.height, "\(part)")
        }
    }

    @Test("The layer order holds each of the 20 parts once; each image covers its part's box at the table's scale")
    func table() {
        #expect(FigurePartArt.layerOrder.count == FigurePart.allCases.count)
        #expect(Set(FigurePartArt.layerOrder) == Set(FigurePart.allCases))
        for part in FigurePart.allCases {
            let box = FigurePartArt.entry(part).box
            let image = FigurePartArt.imageRect(part)
            #expect(image.x <= 0 && image.y <= 0, "\(part)")
            #expect(image.x + image.width >= box.width && image.y + image.height >= box.height, "\(part)")
            // The grid's rounding and the transparent pixel all round reach at most 2 image pixels past the box.
            let slack: Double = 2 / FigurePartArt.imageScale + 1e-9
            #expect(-image.x <= slack && image.x + image.width - box.width <= slack, "\(part)")
        }
        // The drawn figure: hair to soles, its ground point between the soles.
        #expect(FigurePartArt.restBounds.height == FigurePartArt.figureHeight)
        #expect(FigurePartArt.restBounds.y < -FigurePartArt.figureHeight * 0.95)
        #expect(FigurePartArt.restBounds.y + FigurePartArt.restBounds.height >= 0)
    }

    @Test("Every piece of scene art is in the package and decodes, light and dark")
    func sceneArt() {
        for name in WatercolorArt.sceneArtNames {
            #expect(WatercolorArt.image(name) != nil, "\(name)")
            #expect(WatercolorArt.image(name, dark: true) != nil, "\(name) dark")
        }
    }
}

/// The PSD's drawn pose (`RestPoseProvider`), until the skeleton lands.
@Suite("Rest pose")
struct RestPoseTests {

    @Test("Every part as drawn: in the PSD's layer order, one strip over the whole part, at its box less the ground point")
    func restPose() {
        let pose = RestPoseProvider().pose(for: Self.request(time: nil))
        #expect(pose.parts.map(\.part) == FigurePartArt.layerOrder)
        for part in pose.parts {
            let box = FigurePartArt.entry(part.part).box
            #expect(part.strips.count == 1, "\(part.part)")
            let strip = part.strips[0]
            #expect(strip.source == RigRect(x: 0, y: 0, width: box.width, height: box.height), "\(part.part)")
            let corner = strip.transform.apply(x: 0, y: 0)
            #expect(corner.x == box.x - FigurePartArt.groundX && corner.y == box.y - FigurePartArt.groundY, "\(part.part)")
            #expect(strip.transform.linearScale == 1, "\(part.part)")
        }
    }

    @Test("The drawn pose is the same for every request: a still, a walking frame, any slope")
    func ignoresTheRequest() {
        let source = RestPoseProvider()
        let still = source.pose(for: Self.request(time: nil))
        #expect(source.pose(for: Self.request(time: 1_000.4, slope: 18)) == still)
        #expect(source.pose(for: Self.request(time: 7.25, posture: .reading)) == still)
    }

    private static func request(time: TimeInterval?, slope: Double = 5, posture: Posture = .walking) -> FigurePoseRequest {
        FigurePoseRequest(parameters: SceneSamples.parameters(posture: posture), slopeDegrees: slope, time: time)
    }
}

/// Figure space to points (`FigurePlacement`): a uniform scale and a move that puts the ground point on the line at u, upright on
/// every slope.
@Suite("Figure placement")
struct FigurePlacementTests {

    @Test("Composition follows CGAffineTransform: self.followed(by: next) == self.concatenating(next)")
    func composition() {
        let first = RigAffine(a: 0.8, b: 0.6, c: -0.6, d: 0.8, tx: 12, ty: -7)
        let next = RigAffine(a: 0.25, b: 0, c: 0, d: 0.25, tx: 100, ty: 200)
        let ours = first.followed(by: next)
        let theirs = CGAffineTransform(first).concatenating(CGAffineTransform(next))
        let pairs: [(Double, CGFloat)] = [
            (ours.a, theirs.a), (ours.b, theirs.b), (ours.c, theirs.c), (ours.d, theirs.d), (ours.tx, theirs.tx), (ours.ty, theirs.ty),
        ]
        for (a, b) in pairs {
            #expect(isApproximatelyEqual(a, Double(b), tolerance: 1e-12))
        }
        let point = ours.apply(x: 3, y: 4)
        let mapped = CGPoint(x: 3, y: 4).applying(theirs)
        #expect(isApproximatelyEqual(CGPoint(x: point.x, y: point.y), mapped, tolerance: 1e-9))
        #expect(isApproximatelyEqual(first.linearScale, 1, tolerance: 1e-12), "a turn keeps lengths")
        #expect(isApproximatelyEqual(ours.linearScale, 0.25, tolerance: 1e-12))
    }

    @Test("The origin lands on the ground point; figure units scale uniformly; rectangles and offsets follow")
    func mapping() {
        let placement = FigurePlacement(ground: CGPoint(x: 120, y: 300), heightPoints: 116.8, heightUnits: 1168)
        #expect(isApproximatelyEqual(placement.pointsPerUnit, 0.1, tolerance: 1e-15))
        #expect(placement.point(x: 0, y: 0) == CGPoint(x: 120, y: 300))
        #expect(isApproximatelyEqual(placement.point(x: -50, y: -1000), CGPoint(x: 115, y: 200), tolerance: 1e-9))
        let rect = placement.rect(RigRect(x: -100, y: -1000, width: 200, height: 1000))
        #expect(isApproximatelyEqual(rect.minX, 110, tolerance: 1e-9) && isApproximatelyEqual(rect.minY, 200, tolerance: 1e-9))
        #expect(isApproximatelyEqual(rect.width, 20, tolerance: 1e-9) && isApproximatelyEqual(rect.height, 100, tolerance: 1e-9))
        let local = placement.relative(to: CGPoint(x: 100, y: 180))
        #expect(local.point(x: 0, y: 0) == CGPoint(x: 20, y: 120))
        // A strip's part space goes through its own map, then the placement.
        let strip = StripPose(
            source: RigRect(x: 0, y: 0, width: 10, height: 10), transform: RigAffine(a: 1, b: 0, c: 0, d: 1, tx: 30, ty: -40)
        )
        let corner = placement.map(strip).apply(x: 0, y: 0)
        #expect(isApproximatelyEqual(corner.x, 123, tolerance: 1e-9) && isApproximatelyEqual(corner.y, 296, tolerance: 1e-9))
        #expect(FigurePlacement(ground: .zero, heightPoints: 100, heightUnits: 0).pointsPerUnit == 0)
    }

    @Test("A slice reaches seamOverlap points past its edges, in its own units; nothing for a collapsed map")
    func reach() {
        let map = RigAffine(a: 0.1, b: 0, c: 0, d: 0.1, tx: 0, ty: 0)
        #expect(isApproximatelyEqual(FigurePlacement.reach(points: 0.5, under: map), 5, tolerance: 1e-9))
        let flat = RigAffine(a: 1, b: 0, c: 0, d: 0, tx: 0, ty: 0)
        #expect(FigurePlacement.reach(points: 0.5, under: flat) == 0)
        #expect(!flat.isDrawable)
        #expect(map.isDrawable)
        #expect(RigRect(x: 0, y: 0, width: 10, height: 4).expanded(by: 1) == RigRect(x: -1, y: -1, width: 12, height: 6))
    }

    @Test("On every slope the ground point sits on the line at u and the figure stands upright, 1.2 of the figure box tall")
    func onTheSlope() {
        for slope in SlopeTier.allCases {
            let layout = PlaceholderLayout(size: CGSize(width: 354, height: 390), canvas: .appScreen, slope: slope)
            #expect(isApproximatelyEqual(layout.figureSlopeDegrees, slope.degrees, tolerance: 1e-9), "\(slope)")
            for u in [0.0, 0.4, 1.0] {
                let placement = FigurePlacement.scene(layout, at: u)
                #expect(isApproximatelyEqual(placement.origin, layout.groundPoint(at: u), tolerance: 1e-9), "\(slope) \(u)")
                let head = placement.point(x: 0, y: -FigurePartArt.figureHeight)
                #expect(isApproximatelyEqual(head.x, placement.origin.x, tolerance: 1e-9), "upright on \(slope)")
                let drawn = Double(placement.origin.y - head.y)
                #expect(isApproximatelyEqual(drawn, Double(layout.figureSize * WatercolorArt.figureHeightShare), tolerance: 1e-9))
            }
        }
    }

    @Test("Without ground (the circular family) the drawn figure is centred in the figure box, on the level")
    func circular() {
        let layout = PlaceholderLayout(size: CGSize(width: 76, height: 76), canvas: .accessoryCircular, slope: .steep)
        #expect(layout.figureSlopeDegrees == 0)
        let placement = FigurePlacement.scene(layout, at: 0.9)
        let bounds = placement.rect(FigurePartArt.restBounds)
        let box = layout.figureFrame(at: 0.9)
        #expect(isApproximatelyEqual(CGPoint(x: bounds.midX, y: bounds.midY), CGPoint(x: box.midX, y: box.midY), tolerance: 1e-9))
    }
}

/// Seams: the drawn pose cut into slices draws as the whole parts do (`FigureDrawing.seamOverlap`); no background shows through
/// between neighbouring strips.
@Suite("Figure strips")
@MainActor
struct FigureStripTests {

    /// Largest amount by which a channel of the sliced picture may be lighter than the whole one: a seam on white is lighter.
    private static let seamTolerance = 16
    /// Largest amount by which it may be darker. An outline laid down twice where strips overlap is darker by far more: about
    /// +48 % alpha on the dark outline, roughly 90 of 255, and up to 120 in the simulation that led to `FigureDrawing` joining a
    /// part's strips in a layer, each replacing what lies under it. The Mac round of 29 October 2026 measured 18 with that fix,
    /// the resampling and compositing noise of drawing through a layer, so the bound sits between the two.
    private static let doubledOutlineTolerance = 32

    @Test("Cut into four slices per part, the figure draws as the whole parts: no seam, no outline drawn twice")
    func noSeams() throws {
        let whole = try #require(Self.render(RestPoseProvider.pose))
        let sliced = try #require(Self.render(Self.sliced(RestPoseProvider.pose, into: 4)))
        #expect(whole.width == sliced.width && whole.height == sliced.height && whole.bytesPerRow == sliced.bytesPerRow)
        let lhs = try #require(whole.dataProvider?.data as Data?)
        let rhs = try #require(sliced.dataProvider?.data as Data?)
        #expect(lhs.count == rhs.count)
        let inked = lhs.filter { $0 < 200 }.count
        #expect(inked > lhs.count / 50, "the figure is drawn")
        let lightening = zip(lhs, rhs).reduce(0) { max($0, Int($1.1) - Int($1.0)) }
        #expect(lightening <= Self.seamTolerance, "a seam: the sliced figure is lighter by \(lightening)")
        let darkening = zip(lhs, rhs).reduce(0) { max($0, Int($1.0) - Int($1.1)) }
        let darkened = zip(lhs, rhs).filter { Int($0.0) - Int($0.1) > Self.seamTolerance }.count
        #expect(
            darkening <= Self.doubledOutlineTolerance,
            "an outline drawn twice: the sliced figure is darker by \(darkening) (\(darkened) channels over \(Self.seamTolerance))"
        )
    }

    @Test("The walk's still, in the rig's strips, is drawn")
    func walkDraws() throws {
        let request = FigurePoseRequest(parameters: SceneSamples.parameters(bodyTier: 0), slopeDegrees: 5, time: nil)
        let still = RigPoseSource().pose(for: request)
        #expect(still.parts.contains { $0.strips.count > 1 }, "bending parts in several strips")
        let image = try #require(Self.render(still))
        let bytes = try #require(image.dataProvider?.data as Data?)
        #expect(bytes.filter { $0 < 200 }.count > bytes.count / 50)
    }

    private static func render(_ pose: FigurePose) -> CGImage? {
        let placement = FigurePlacement(origin: CGPoint(x: 150, y: 300), pointsPerUnit: 0.25)
        let view = WatercolorFigure(
            pose: pose, style: WatercolorFigureStyle(parameters: SceneSamples.parameters()), placement: placement,
            size: CGSize(width: 300, height: 330), theme: .light, silhouette: nil
        )
        .background(Color.white)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.cgImage
    }

    /// Every strip cut into `count` horizontal slices with the strip's own map.
    private static func sliced(_ pose: FigurePose, into count: Int) -> FigurePose {
        FigurePose(parts: pose.parts.map { part in
            PartPose(part: part.part, strips: part.strips.flatMap { strip in
                (0..<count).map { index in
                    let height = strip.source.height / Double(count)
                    let source = RigRect(
                        x: strip.source.x, y: strip.source.y + height * Double(index), width: strip.source.width, height: height
                    )
                    return StripPose(source: source, transform: strip.transform)
                }
            })
        })
    }
}
