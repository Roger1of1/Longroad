import CoreGraphics
import FigureRig
import Foundation
import ImageIO
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// The figure's Metal path (the GPU mesh plan's phase P2, the DEBUG switch `-DVFigureRenderer metal`): which figures it draws,
/// that a frame's request and placement are the `Canvas` path's, that its mesh frames come from the same choices as the strips,
/// and, where the Mac has a Metal device, its pixels against the `Canvas` path's within the plan's tolerances
/// (docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md, "Keeping frames identical in tests": GPU rasterization is not bit-stable,
/// so the tests pin tolerances, not bytes). Each comparison prints its numbers (`[figure-metal]`) for the P3 record; with
/// `LONGROAD_FIGURE_DIFF_DIR` set, it also writes `<pose>-canvas-metal-diff.png` there (the two pictures and, in red, where they
/// differ by more than 8/255), for `docs/ui-screenshots/`.
@Suite("Figure Metal path")
struct FigureMetalRenderingTests {

    private static let t0 = 800_000_000.0

    private static func request(posture: Posture = .walking, time: TimeInterval?, actions: FigureActions? = nil,
                                focusEnd: TimeInterval? = nil) -> FigurePoseRequest {
        FigurePoseRequest(
            parameters: SceneSamples.parameters(posture: posture), slopeDegrees: SlopeTier.steady.degrees, time: time,
            focusEnd: focusEnd, actions: actions
        )
    }

    // MARK: - Which figures it draws

    @Test("Only the moving, opaque, coloured figure without a book, with the switch on and a mesh source; never on the Mac itself")
    @MainActor   // FigureMetalLayer is a View, so its static rules are the main actor's.
    func selection() {
        let source = RigPoseSource()
        let walking = WatercolorFigureStyle(parameters: SceneSamples.parameters())
        #expect(FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: true, style: walking, silhouette: nil, poseSource: source))
        #expect(!FigureMetalLayer.wants(renderer: .canvas, drivesLimbClock: true, style: walking, silhouette: nil, poseSource: source),
                "the default, and all Release has")
        #expect(!FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: false, style: walking, silhouette: nil, poseSource: source),
                "widgets and Reduce Motion: a still")
        #expect(!FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: true, style: walking, silhouette: SceneColor(hex: 0x000000),
                                        poseSource: source), "a silhouette")
        // The book (a drawn reading figure's here; the bundled manifest's reading, seated on the ground, holds it too).
        var drawnReading = FigurePostures.bundled
        drawnReading.figures["young"]?.postures["reading"] = .drawn
        let reading = WatercolorFigureStyle(parameters: SceneSamples.parameters(posture: .reading), postures: drawnReading)
        #expect(!FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: true, style: reading, silhouette: nil, poseSource: source),
                "the book")
        let faded = SceneSamples.parameters(figureOpacity: 0.6)
        #expect(!FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: true, style: WatercolorFigureStyle(parameters: faded),
                                        silhouette: nil, poseSource: source), "a figure drawn see-through")
        let sketch = SceneSamples.parameters(sketch: [.figureSketch])
        #expect(!FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: true, style: WatercolorFigureStyle(parameters: sketch),
                                        silhouette: nil, poseSource: source), "a sketch")
        #expect(!FigureMetalLayer.wants(renderer: .metal, drivesLimbClock: true, style: walking, silhouette: nil,
                                        poseSource: RestPoseProvider()), "a source without mesh frames")
        #expect(!FigureMetalLayer.isAvailable, "the Mac runs SceneRendering's tests only: no UIKit, so the Canvas path")
        #expect(EnvironmentValues().sceneFigureRenderer == .canvas)
        #expect(SceneFigureRenderer(rawValue: "metal") == .metal && SceneFigureRenderer(rawValue: "gpu") == nil)
    }

    // MARK: - The frame's inputs

    @Test("A frame at scene time t is the Canvas path's frame at t: the same request and placement, in a pixel-aligned layer")
    func sceneInputs() throws {
        let parameters = SceneSamples.parameters(position: 0.3)
        let layout = PlaceholderLayout(size: CGSize(width: 386, height: 428), canvas: .appScreen, slope: .steady,
                                       insets: SceneLayoutInsets(top: 22 / 428, leading: 16 / 386, bottom: 16 / 428, trailing: 16 / 386))
        let start = Date(timeIntervalSinceReferenceDate: Self.t0)
        let travel = SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(300), from: 0.3, to: 0.7)
        let end = Date(timeIntervalSinceReferenceDate: Self.t0 - 60)
        let actions = FigureActions(program: .clip("wave"), freezeAt: nil)
        let scene = FigureMetalScene(parameters: parameters, layout: layout, travel: travel, focusEnd: end, actions: actions,
                                     pixelsPerPoint: 3)
        let time = Self.t0 + 150
        let request = scene.request(at: time)
        // (While the segment runs the request says the figure travels, so the walk does not stop: the action pruning's decision
        // 4, `FigurePoseRequest.travels`; once it has ended, not.)
        #expect(request == FigurePoseRequest(parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: time,
                                             focusEnd: end.timeIntervalSinceReferenceDate, travels: true, actions: actions))
        #expect(!scene.request(at: Self.t0 + 300).travels)
        #expect(abs(scene.position(at: time) - 0.5) < 1e-9, "half way along the segment")
        #expect(scene.travels(at: time) && scene.travels(at: Self.t0 - 10), "before and while the segment runs")
        #expect(!scene.travels(at: Self.t0 + 300), "a segment that has ended: the drawn pose may hold")
        // The reach holds every canvas on the segment, grown to whole pixels at @3x.
        let reach = layout.figureReach(at: parameters.position, travel: travel)
        #expect(scene.reach.minX <= reach.minX && scene.reach.minY <= reach.minY && scene.reach.maxX >= reach.maxX
                && scene.reach.maxY >= reach.maxY)
        for edge in [scene.reach.minX, scene.reach.minY, scene.reach.width, scene.reach.height] {
            #expect(abs(edge * 3 - (edge * 3).rounded()) < 1e-6, "on the pixel grid")
        }
        // The placement is the Canvas path's, from the layer's corner; the clip transform puts the layer's corners at ±1.
        let placement = scene.placement(at: time)
        let canvas = FigurePlacement.scene(layout, at: 0.5)
        #expect(abs(Double(placement.origin.x) - Double(canvas.origin.x - scene.reach.minX)) < 1e-9)
        #expect(abs(Double(placement.origin.y) - Double(canvas.origin.y - scene.reach.minY)) < 1e-9)
        #expect(placement.pointsPerUnit == canvas.pointsPerUnit)
        let size = scene.drawableSize(pixelsPerPoint: 3)
        let clip = scene.clipTransform(at: time, width: size.width, height: size.height)
        let unit = placement.pointsPerUnit
        let topLeft = SIMD2<Float>(Float(-Double(placement.origin.x) / unit), Float(-Double(placement.origin.y) / unit))
        let p = clip.apply(topLeft)
        #expect(abs(p.x + 1) < 1e-4 && abs(p.y - 1) < 1e-4)
        // Without a walking segment, the figure stands where the parameters put it.
        let standing = FigureMetalScene(parameters: parameters, layout: layout, travel: nil, focusEnd: nil, actions: nil, pixelsPerPoint: 3)
        #expect(!standing.travels(at: time) && standing.position(at: time) == 0.3 && standing.request(at: time).focusEnd == nil)
        #expect(FigureMetalScene.pixelAligned(CGRect(x: 0.1, y: 0.2, width: 10, height: 10), pixelsPerPoint: 2)
                == CGRect(x: 0, y: 0, width: 10.5, height: 10.5))
    }

    // MARK: - Mesh frames from the same choices

    @Test("Every branch of the pose source gives the same parts, order, attachments and rigid maps as mesh frames as in strips")
    func meshParity() throws {
        // Reading drawn, as until 9 November 2026, so the drawn pose's branch is asked too (no bundled posture draws it now).
        var drawnReading = FigurePostures.bundled
        drawnReading.figures["young"]?.postures["reading"] = .drawn
        let strips = RigPoseSource(postures: drawnReading), meshes = RigPoseSource(postures: drawnReading)
        let end = Self.t0 + 3
        var requests: [FigurePoseRequest] = []
        for k in 0..<30 { requests.append(Self.request(time: Self.t0 + Double(k) / 30)) }
        for k in 0..<130 { requests.append(Self.request(time: end + Double(k) / 30, focusEnd: end)) }
        // Half a second apart, so each is drawn as it is (no posture change's blend).
        for (k, posture) in [Posture.standing, .reading, .resting].enumerated() {
            requests.append(Self.request(posture: posture, time: end + 5 + 0.5 * Double(k)))
        }
        for k in 0..<20 {
            requests.append(Self.request(time: end + 7 + Double(k) / 10, actions: FigureActions(program: .clip("scratch_head"), freezeAt: nil)))
        }
        for request in requests {
            let pose = strips.pose(for: request)
            let mesh = try #require(meshes.meshPose(for: request))
            #expect(mesh.frame.items.map(\.part) == pose.parts.map(\.part))
            #expect(mesh.frame.items.map(\.attachment) == pose.parts.map(\.attachment))
            for (item, part) in zip(mesh.frame.items, pose.parts) {
                guard let map = item.map else { continue }
                let t = try #require(part.strips.first, "\(item.part)")
                let gap = [map.a - t.transform.a, map.b - t.transform.b, map.c - t.transform.c, map.d - t.transform.d,
                           map.tx - t.transform.tx, map.ty - t.transform.ty].map(abs).max() ?? 0
                #expect(part.strips.count == 1 && gap < 1e-9, "\(item.part): \(gap)")
            }
            // The Canvas clock's rule: the drawn pose holds; the walk, actions and a posture's clips (the standing breath) do not.
            #expect(mesh.holds == strips.isSettled(request))
            #expect(mesh.holds == (strips.plan(for: request) == .drawn && request.actions == nil), "\(request.parameters.posture)")
        }
        #expect(meshes.meshPose(for: Self.request(time: nil)) == nil, "stills stay on Canvas")
    }

    // MARK: - Pixels against the Canvas path

    /// Home's scale on a 402-pt iPhone (the figure's height in points over its PSD height), at @3x.
    private static let pointsPerUnit: Double = 0.26 * 354 * 1.2 / 1168
    private static let scale = 3
    /// The figure's canvas (`WatercolorArt.figureCanvas`) in whole points, the origin where the canvas puts it.
    private static let size = CGSize(width: 177, height: 172)
    private static var placement: FigurePlacement {
        FigurePlacement(origin: CGPoint(x: 0.8 * 1168 * pointsPerUnit, y: 1.3 * 1168 * pointsPerUnit), pointsPerUnit: pointsPerUnit)
    }

    /// One comparison's numbers: of the pixels either picture paints (alpha over 8/255), the share whose colour differs by more
    /// than 8/255 in a channel, the share that still differs when the Metal picture may shift by one device pixel (as the P1
    /// reference measured it), the alpha-weighted silhouette IoU, and the mean difference where both are opaque (the colour
    /// check).
    struct Comparison: CustomStringConvertible {
        let painted: Int
        let differing: Double
        let beyondShift: Double
        let iou: Double
        let interior: Double

        var description: String {
            String(format: "painted %d px, differing %.2f %%, beyond a 1-px shift %.2f %%, IoU %.4f, interior mean |Δ| %.2f/255",
                   painted, differing * 100, beyondShift * 100, iou, interior)
        }
    }

    /// The tolerances (generous on purpose: they catch a wrong colour space, orientation, placement, blend or texture mapping;
    /// P3 records the measured numbers, which the P1 CPU reference puts near 10 % differing and 5 % beyond a shift along the
    /// outlines, more at full folds, and tightens these).
    struct Tolerance {
        let beyondShift: Double
        let iou: Double
        let interior: Double

        static let drawn = Tolerance(beyondShift: 0.12, iou: 0.95, interior: 6)
        static let walk = Tolerance(beyondShift: 0.20, iou: 0.92, interior: 6)
        static let folds = Tolerance(beyondShift: 0.25, iou: 0.90, interior: 6)
    }

    @Test("The Metal picture matches the Canvas picture within the plan's tolerances: the drawn pose, the walk, the clips' deepest poses",
          .enabled(if: FigureMetalRenderer.isSupported))
    @MainActor
    func pixels() async throws {
        let prepared: FigureMetalRenderer? = await FigureMetalRenderer.prepared()
        let renderer = try #require(prepared)
        #expect(renderer.art.parts.count == FigurePart.allCases.count, "every part's texture")
        #expect(renderer.art.attachments.count == FigurePartArt.attachmentKeys.count, "every attachment's texture")
        // The drawn pose: no bend, only the filtering differs.
        let drawn = RestPoseProvider.pose(slopeDegrees: SlopeTier.steady.degrees)
        try Self.compare("drawn", drawn, FigureMesh.standard.frame(rigid: drawn), renderer: renderer, within: .drawn)
        // Home's walk at the golden frames (`MeshGoldenTests`): 1, 6 and 22 (the push-offs), 14.
        var rig = FigureRig(parameters: WalkParameters(), stripTolerance: RigPoseSource.stripTolerance)
        for frame in [1, 6, 14, 22] {
            rig.advance(to: 8 + Double(frame) / 30)
            try Self.compare("walk-\(frame)", rig.pose(), rig.meshFrame(), renderer: renderer, within: .walk)
        }
        // The clips on the preview's stage at the golden times: the deepest knee fold, the deepest bend, hands highest.
        for (clip, time) in [("sit_idle", 1.40), ("pick_up", 0.90), ("stretch", 1.73), ("wave", 1.20)] {
            var stage = FigureActionStage(program: .clip(clip), parameters: WalkParameters(), states: FigureStates.bundled,
                                          stripTolerance: RigPoseSource.stripTolerance, time: Self.t0)
            for k in 1...Int((time * 30).rounded()) { stage.advance(to: Self.t0 + Double(k) / 30) }
            try Self.compare(clip, stage.pose(), stage.meshFrame(), renderer: renderer, within: .folds)
        }
    }

    /// Renders `pose` with `Canvas` and `frame` with Metal at Home's scale, compares them and checks `within`.
    @MainActor
    private static func compare(
        _ name: String, _ pose: FigurePose, _ frame: FigureMeshFrame?, renderer: FigureMetalRenderer, within tolerance: Tolerance
    ) throws {
        let frame = try #require(frame, "\(name): a mesh frame")
        let width = Int(size.width) * scale, height = Int(size.height) * scale
        let canvas = try #require(canvasPixels(pose, width: width, height: height), "\(name): the Canvas picture")
        let map = placement.map
        let pixels = RigAffine(a: map.a * Double(scale), b: 0, c: 0, d: map.d * Double(scale), tx: map.tx * Double(scale),
                               ty: map.ty * Double(scale))
        let metal = try renderer.pixels(frame, transform: FigureClipTransform(pixels, width: Double(width), height: Double(height)),
                                        width: width, height: height)
        let result = comparison(canvas, metal, width: width, height: height)
        print("[figure-metal] \(name): \(result)")
        if let directory = ProcessInfo.processInfo.environment["LONGROAD_FIGURE_DIFF_DIR"] {
            writeDiff(canvas, metal, width: width, height: height,
                      to: URL(fileURLWithPath: directory).appendingPathComponent("\(name)-canvas-metal-diff.png"))
        }
        #expect(result.painted > 10_000, "\(name): the figure is drawn (\(result))")
        #expect(result.beyondShift <= tolerance.beyondShift, "\(name): \(result)")
        #expect(result.iou >= tolerance.iou, "\(name): \(result)")
        #expect(result.interior <= tolerance.interior, "\(name): \(result)")
    }

    /// The Canvas path's picture of `pose` (`WatercolorFigure`, as Home draws its moving figure), premultiplied sRGB RGBA.
    @MainActor
    private static func canvasPixels(_ pose: FigurePose, width: Int, height: Int) -> [UInt8]? {
        let view = WatercolorFigure(
            pose: pose, style: WatercolorFigureStyle(parameters: SceneSamples.parameters()), placement: placement, size: size,
            theme: .light, silhouette: nil
        )
        let image = ImageRenderer(content: view)
        image.scale = CGFloat(scale)
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: height - cgImage.height, width: cgImage.width, height: cgImage.height))
            return true
        }
        return drawn ? pixels : nil
    }

    static func comparison(_ a: [UInt8], _ b: [UInt8], width: Int, height: Int) -> Comparison {
        func at(_ image: [UInt8], _ x: Int, _ y: Int) -> Int { (y * width + x) * 4 }
        func gap(_ p: [UInt8], _ i: Int, _ q: [UInt8], _ j: Int) -> Int {
            max(abs(Int(p[i]) - Int(q[j])), abs(Int(p[i + 1]) - Int(q[j + 1])), abs(Int(p[i + 2]) - Int(q[j + 2])),
                abs(Int(p[i + 3]) - Int(q[j + 3])))
        }
        func nearest(_ p: [UInt8], _ x: Int, _ y: Int, in q: [UInt8]) -> Int {
            var best = Int.max
            for dy in -1...1 {
                for dx in -1...1 {
                    let u = x + dx, v = y + dy
                    guard u >= 0, v >= 0, u < width, v < height else { continue }
                    best = min(best, gap(p, at(p, x, y), q, at(q, u, v)))
                }
            }
            return best
        }
        var painted = 0, differing = 0, beyond = 0, interiorCount = 0
        var overlap = 0.0, union = 0.0, interiorSum = 0.0
        for y in 0..<height {
            for x in 0..<width {
                let i = at(a, x, y)
                let alphaA = Int(a[i + 3]), alphaB = Int(b[i + 3])
                overlap += Double(min(alphaA, alphaB))
                union += Double(max(alphaA, alphaB))
                guard alphaA > 8 || alphaB > 8 else { continue }
                painted += 1
                let d = gap(a, i, b, i)
                if d > 8 {
                    differing += 1
                    if nearest(a, x, y, in: b) > 8 { beyond += 1 }
                }
                if alphaA >= 250 && alphaB >= 250 {
                    interiorCount += 1
                    interiorSum += Double(abs(Int(a[i]) - Int(b[i])) + abs(Int(a[i + 1]) - Int(b[i + 1])) + abs(Int(a[i + 2]) - Int(b[i + 2]))) / 3
                }
            }
        }
        let share: (Int) -> Double = { painted > 0 ? Double($0) / Double(painted) : 1 }
        return Comparison(
            painted: painted, differing: share(differing), beyondShift: share(beyond), iou: union > 0 ? overlap / union : 0,
            interior: interiorCount > 0 ? interiorSum / Double(interiorCount) : 255
        )
    }

    @Test("The comparison's numbers: identical pictures agree, a one-pixel shift is forgiven, a missing patch is not")
    func comparisonMeasure() {
        let width = 40, height = 30
        var a = [UInt8](repeating: 0, count: width * height * 4)
        for y in 5..<25 {
            for x in 5..<35 {
                let i = (y * width + x) * 4
                a[i] = 200; a[i + 1] = 120; a[i + 2] = 60; a[i + 3] = 255
            }
        }
        let same = Self.comparison(a, a, width: width, height: height)
        #expect(same.differing == 0 && same.beyondShift == 0 && same.iou == 1 && same.interior == 0)
        var shifted = [UInt8](repeating: 0, count: a.count)
        for y in 0..<height {
            for x in 1..<width {
                for c in 0..<4 { shifted[(y * width + x) * 4 + c] = a[(y * width + x - 1) * 4 + c] }
            }
        }
        let shift = Self.comparison(a, shifted, width: width, height: height)
        #expect(shift.differing > 0 && shift.beyondShift == 0 && shift.iou > 0.9)
        var holed = a
        for y in 8..<18 { for x in 8..<28 { for c in 0..<4 { holed[(y * width + x) * 4 + c] = 0 } } }
        let hole = Self.comparison(a, holed, width: width, height: height)
        #expect(hole.beyondShift > 0.05 && hole.iou < 0.95)
    }

    /// The two pictures side by side over white, and a third panel with, in red, the pixels that differ by more than 8/255.
    private static func writeDiff(_ a: [UInt8], _ b: [UInt8], width: Int, height: Int, to url: URL) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
        var panels = [UInt8](repeating: 255, count: width * 3 * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                for (panel, image) in [(0, a), (1, b)] {
                    let o = (y * width * 3 + panel * width + x) * 4
                    let alpha = Int(image[i + 3])
                    for c in 0..<3 { panels[o + c] = UInt8(min(255, Int(image[i + c]) + 255 - alpha)) }
                }
                let o = (y * width * 3 + 2 * width + x) * 4
                let d = (0..<4).map { abs(Int(a[i + $0]) - Int(b[i + $0])) }.max() ?? 0
                if d > 8 {
                    panels[o] = 220; panels[o + 1] = 30; panels[o + 2] = 30
                } else if max(a[i + 3], b[i + 3]) > 8 {
                    panels[o] = 205; panels[o + 1] = 205; panels[o + 2] = 205
                }
            }
        }
        panels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width * 3, height: height, bitsPerComponent: 8, bytesPerRow: width * 3 * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ), let image = context.makeImage(),
                let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return }
            CGImageDestinationAddImage(destination, image, nil)
            _ = CGImageDestinationFinalize(destination)
        }
    }
}
