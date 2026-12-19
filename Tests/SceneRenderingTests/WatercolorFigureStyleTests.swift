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

    @Test("Reading holds a book seated on the ground (the bundled manifest) or drawn; reading that stands and breathes, and every other posture, do not")
    func book() {
        #expect(WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: .reading)).holdsBook, "the ground seat brings the book up")
        var drawn = FigurePostures.bundled
        drawn.figures["young"]?.postures["reading"] = .drawn
        #expect(WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: .reading), postures: drawn).holdsBook)
        // Reading as Release played it for a day (9 November 2026): the standing breath, the far hand behind the near arm.
        var standing = FigurePostures.bundled
        standing.figures["young"]?.postures["reading"] = .clips(FigurePostures.Clips(hold: "idle_breathe"))
        #expect(!WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: .reading), postures: standing).holdsBook, "the stand hides the far hand")
        for posture in Posture.allCases where posture != .reading {
            #expect(!WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: posture)).holdsBook, "\(posture): the book only while reading")
        }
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
        // The drawn figure: hair to soles, its ground point under the hip, on the ground between the soles.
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

    @Test("The sky's sheets are the sizes the layout places them by (SkyPiece.Art.sheet), day and night")
    func skySheets() throws {
        for art in SkyPiece.Art.allCases {
            for dark in [false, true] {
                let image = try #require(WatercolorArt.image(art.rawValue, dark: dark), "\(art)")
                #expect(CGFloat(image.width) == art.sheet.width && CGFloat(image.height) == art.sheet.height, "\(art) dark \(dark)")
            }
        }
    }
}

/// The PSD's drawn pose (`RestPoseProvider`), until the skeleton lands.
@Suite("Rest pose")
struct RestPoseTests {

    @Test("Every part as drawn: in the PSD's layer order, one strip over the whole part, at its box less the ground under the hip")
    func restPose() {
        let pose = RestPoseProvider().pose(for: Self.request(time: nil, slope: 0))
        #expect(pose == RestPoseProvider.pose)
        #expect(pose.parts.map(\.part) == FigurePartArt.layerOrder)
        for part in pose.parts {
            let box = FigurePartArt.entry(part.part).box
            #expect(part.strips.count == 1, "\(part.part)")
            let strip = part.strips[0]
            #expect(strip.source == RigRect(x: 0, y: 0, width: box.width, height: box.height), "\(part.part)")
            let corner = strip.transform.apply(x: 0, y: 0)
            #expect(corner.x == box.x - FigureOrigin.drawnHip.x && corner.y == box.y - FigurePartArt.groundY, "\(part.part)")
            #expect(strip.transform.linearScale == 1, "\(part.part)")
        }
    }

    @Test("On a slope the soles' line tilts through the ground point under the hip; the hip stays over it")
    func onASlope() {
        for slope in [5.0, 11, 18, -7] {
            let pose = RestPoseProvider().pose(for: Self.request(time: nil, slope: slope))
            let shoe: RigRect = FigurePartArt.entry(.shoeNear).box
            let torso: RigRect = FigurePartArt.entry(.torso).box
            let shoeMap: RigAffine = pose.parts.first { $0.part == .shoeNear }?.strips.first?.transform ?? .identity
            let torsoMap: RigAffine = pose.parts.first { $0.part == .torso }?.strips.first?.transform ?? .identity
            let soles = shoeMap.apply(x: FigurePartArt.groundX - shoe.x, y: FigurePartArt.groundY - shoe.y)
            let hip = torsoMap.apply(x: FigureOrigin.drawnHip.x - torso.x, y: FigureOrigin.drawnHip.y - torso.y)
            let tangent: Double = tan(slope * .pi / 180)
            #expect(isApproximatelyEqual(soles.y, -soles.x * tangent, tolerance: 1e-9), "\(slope)")
            #expect(isApproximatelyEqual(hip.x, 0, tolerance: 1e-9), "\(slope)")
        }
    }

    @Test("The drawn pose reads only the slope, clamped as the walk's: the same for a still, a walking frame and every posture")
    func readsOnlyTheSlope() {
        let source = RestPoseProvider()
        let still = source.pose(for: Self.request(time: nil))
        #expect(still == RestPoseProvider.pose(slopeDegrees: 5))
        #expect(source.pose(for: Self.request(time: 1_000.4)) == still)
        #expect(source.pose(for: Self.request(time: 7.25, posture: .reading)) == still)
        #expect(source.pose(for: Self.request(time: nil, slope: 18)) != still)
        #expect(source.pose(for: Self.request(time: nil, slope: .nan)) == RestPoseProvider.pose)
        #expect(source.pose(for: Self.request(time: nil, slope: 80)) == RestPoseProvider.pose(slopeDegrees: 30))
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
                #expect(isApproximatelyEqual(drawn, Double(layout.figureHeight), tolerance: 1e-9))
                #expect(isApproximatelyEqual(drawn, Double(layout.figureSize) * SceneLayoutMetrics.figureHeight, tolerance: 1e-9))
            }
        }
    }

    @Test("Without ground (the circular family) the drawn figure is centred in the figure box, on the level")
    func circular() {
        let layout = PlaceholderLayout(size: CGSize(width: 76, height: 76), canvas: .accessoryCircular, slope: .recover)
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

    @Test("A part joins its strips in one layer, or in two from its first strip squeezed under the crease's share of its area")
    func joinedLayers() {
        func strip(_ area: Double) -> StripPose {
            StripPose(source: RigRect(x: 0, y: 0, width: 8, height: 8), transform: RigAffine(a: area, b: 0, c: 0, d: 1, tx: 0, ty: 0))
        }
        let plain: [StripPose] = [strip(1), strip(0.9), strip(0.5)]
        #expect(FigureDrawing.joinedLayers(plain) == [plain])
        let folding: [StripPose] = [strip(1), strip(0.9), strip(-0.8), strip(0.2), strip(1)]
        #expect(FigureDrawing.joinedLayers(folding) == [Array(folding[..<2]), Array(folding[2...])])
        let first: [StripPose] = [strip(0.1), strip(1)]
        #expect(FigureDrawing.joinedLayers(first) == [first])
    }

    /// The device pixels inside a part's paint its drawing may leave under half alpha: a pixel or two of resampling at the edge
    /// of a fold. With one layer per part, walk C's shoe lost up to 26 at its push-off fold on about 4 of 33 frames per shoe
    /// (tools/watercolor-art/check_figure_seams.py, which checks the same off the Mac with Pillow's resampling, finds none).
    private static let holeTolerance = 2

    @Test("Over a settled cycle of the walk, no part in several strips leaves a hole in its paint (the shoe's fold included)")
    func noHolesAcrossTheWalk() throws {
        let walk = WalkParameters()
        var rig = FigureRig(parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
        let cycle: Double = walk.cycleDuration
        let frames = Int((cycle * 30).rounded(.up))
        var worst: (holes: Int, at: String) = (0, "")
        for frame in 0..<frames {
            rig.advance(to: Double(FigureRig.warmUpCycles) * cycle + Double(frame) / 30)
            let pose: FigurePose = rig.pose()
            for part in pose.parts where part.strips.count > 1 {
                let drawn = try #require(Self.alpha(of: part, joined: true), "\(part.part)")
                let reference = try #require(Self.alpha(of: part, joined: false), "\(part.part)")
                #expect(drawn.width == reference.width && drawn.alpha.count == reference.alpha.count)
                let holes: Int = Self.holes(in: drawn.alpha, inside: reference.alpha, width: drawn.width)
                if holes > worst.holes { worst = (holes, "\(part.part.rawValue), frame \(frame)") }
            }
        }
        #expect(worst.holes <= Self.holeTolerance, "a hole of \(worst.holes) px in \(worst.at)")
    }

    /// One part alone at Home's scale on a 402-pt iPhone, @3x, cropped to its strips: its alpha, row by row. `joined`: as the
    /// figure draws it; otherwise each strip on its own, composited normally (the reference).
    private static func alpha(of part: PartPose, joined: Bool) -> (alpha: [UInt8], width: Int)? {
        let pointsPerUnit: Double = 0.26 * 354 * 1.2 / 1168
        let unplaced = FigurePlacement(origin: .zero, pointsPerUnit: pointsPerUnit)
        guard let bounds = FigurePlacement.bounds(of: part.strips, under: unplaced, reachPoints: 2) else { return nil }
        let placement = FigurePlacement(origin: CGPoint(x: -bounds.minX, y: -bounds.minY), pointsPerUnit: pointsPerUnit)
        let separate: [PartPose] = part.strips.map { PartPose(part: part.part, strips: [$0]) }
        let view = WatercolorFigure(
            pose: FigurePose(parts: joined ? [part] : separate), style: WatercolorFigureStyle(parameters: SceneSamples.parameters()),
            placement: placement, size: bounds.size, theme: .light, silhouette: nil
        )
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        guard let image = renderer.cgImage else { return nil }
        let width: Int = image.width, height: Int = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        let alpha: [UInt8] = stride(from: 3, to: pixels.count, by: 4).map { pixels[$0] }
        return (alpha, width)
    }

    /// Pixels the reference paints opaquely within 2 px all round that the drawing leaves under half alpha.
    private static func holes(in drawn: [UInt8], inside reference: [UInt8], width: Int) -> Int {
        let height: Int = drawn.count / max(width, 1)
        guard width > 4, height > 4, reference.count == drawn.count else { return 0 }
        var count = 0
        for y in 2..<(height - 2) {
            for x in 2..<(width - 2) where drawn[y * width + x] < 128 {
                var inside = true
                for dy in -2...2 where inside {
                    for dx in -2...2 where reference[(y + dy) * width + x + dx] < 250 {
                        inside = false
                        break
                    }
                }
                if inside { count += 1 }
            }
        }
        return count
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
