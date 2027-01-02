import CoreGraphics
import FigureRig
import Foundation
import SceneEngine
import SwiftUI
import Testing
import VitalsCore
@testable import SceneRendering

/// A drawn still in place of the figure's still (`SceneDrawnFigure`, the environment's `sceneDrawnFigure`; D-UI-21, the
/// drawn-figure widget prototype of 17 November 2026): its origin pixel lands where the rig figure's origin lands
/// (`FigurePlacement.scene`, the ground point at u), in the arithmetic and in a render of the widget's figure layer, in colour
/// and in monochrome.
@MainActor
@Suite("Drawn figure: a drawn still in place of the figure's still")
struct SceneDrawnFigureTests {

    /// The test picture: transparent, with an opaque square of `markSide` pixels centred on `origin`, the pixel at figure space's
    /// origin. At 0.1 pixel per figure unit it is 600 × 1200 units, about the reference's height (1168).
    private static let pictureSize = (width: 60, height: 120)
    private static let origin = CGPoint(x: 30, y: 110)
    private static let markSide = 6
    private static let pixelsPerUnit = 0.1
    private static let scale: CGFloat = 2

    @Test("The place a touch finds him at measures the drawn people as the figures do: the child's height is one number in both")
    func theChildsHeight() {
        #expect(SceneTouchPlace.childUnits == FigurePartArt.figureHeight)
    }

    private static func picture() throws -> CGImage {
        let width: Int = pictureSize.width, height: Int = pictureSize.height
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(red: 0.8, green: 0.3, blue: 0.2, alpha: 1))
        // The context's y runs up from the bottom; the origin pixel's y is counted down from the top.
        let half: CGFloat = CGFloat(markSide) / 2
        let rect = CGRect(
            x: origin.x - half, y: CGFloat(height) - origin.y - half, width: CGFloat(markSide), height: CGFloat(markSide)
        )
        context.fill(rect)
        return try #require(context.makeImage())
    }

    private static func drawn() throws -> SceneDrawnFigure {
        try #require(SceneDrawnFigure(image: try picture(), pixelsPerUnit: pixelsPerUnit, originPixel: origin))
    }

    private static func parameters(posture: Posture = .standing) -> SceneParameters {
        SceneSamples.parameters(slope: .care, position: 0.4, weather: .clear, posture: posture)
    }

    @Test("the arithmetic: the picture's origin pixel lands on the rig figure's origin, the ground point at u where there is ground")
    func originLandsOnTheRigFiguresOrigin() throws {
        let drawn: SceneDrawnFigure = try Self.drawn()
        let canvases: [SceneCanvas] = [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .appScreen]
        for canvas in canvases {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: slope)
                for u in [0.0, 0.4, 1.0] {
                    // The rig's still is placed at the reference's scale (`FigureBodyFit.scale(of: nil)` is 1).
                    let rig: FigurePlacement = FigurePlacement.scene(layout, at: u, bodyScale: FigureBodyFit.scale(of: nil))
                    let box: CGRect = rig.rect(drawn.figureRect)
                    let k: Double = rig.pointsPerUnit / Self.pixelsPerUnit
                    let landed = CGPoint(x: Double(box.minX) + Double(Self.origin.x) * k, y: Double(box.minY) + Double(Self.origin.y) * k)
                    #expect(isApproximatelyEqual(landed, rig.origin, tolerance: 1e-9), "\(canvas) \(slope) u \(u): \(landed) vs \(rig.origin)")
                    #expect(isApproximatelyEqual(Double(box.width), Double(Self.pictureSize.width) * k, tolerance: 1e-9))
                    #expect(isApproximatelyEqual(Double(box.height), Double(Self.pictureSize.height) * k, tolerance: 1e-9))
                    if layout.showsGround {
                        #expect(isApproximatelyEqual(rig.origin, layout.groundPoint(at: u), tolerance: 1e-9), "\(canvas) \(slope) u \(u)")
                    }
                }
            }
        }
    }

    @Test(
        "the render: the widget's figure layer draws the picture's origin pixel where the rig figure's origin lands, in colour and in one ink",
        arguments: [SceneCanvas.systemSmall, .systemMedium, .accessoryCircular]
    )
    func renderPutsTheOriginOnTheRigFiguresOrigin(canvas: SceneCanvas) throws {
        let drawn: SceneDrawnFigure = try Self.drawn()
        let parameters: SceneParameters = Self.parameters()
        let size: CGSize = canvas.referenceSize
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
        let expected: CGPoint = FigurePlacement.scene(layout, at: parameters.position).origin
        for monochrome in [false, true] {
            let view = SceneView(parameters: parameters, context: .widget(canvas, monochrome: monochrome, layers: .figure))
                .frame(width: size.width, height: size.height)
                .environment(\.sceneDrawnFigure, drawn)
            let renderer = ImageRenderer(content: view)
            renderer.scale = Self.scale
            let image: CGImage = try #require(renderer.cgImage)
            let mark: CGPoint = try #require(Self.alphaCentroid(of: image), "\(canvas) monochrome \(monochrome): nothing drawn")
            // The square is a few points wide: its centre lands within half a point of the rig figure's origin.
            #expect(isApproximatelyEqual(mark, expected, tolerance: 0.5), "\(canvas) monochrome \(monochrome): \(mark) vs \(expected)")
        }
    }

    /// A moving picture for the test (`SceneDrawnFigure.Motion`, 18 November 2026): a square picture of 40 pixels, its origin
    /// pixel (20, 36), drawn by its content as a green mark twice as wide as it is high (`markSide` high) centred on that pixel,
    /// at the still's scale: so the render tells it from the still's square mark in one ink, where both are one colour.
    private static let motionSide: CGFloat = 40
    private static let motionOrigin = CGPoint(x: 20, y: 36)

    /// `tall`: how high he stands whose picture it is; `up`: how far over the origin pixel the mark is drawn (pixels).
    private static func moving(tall: Double? = nil, up: CGFloat = 0) throws -> SceneDrawnFigure {
        var figure: SceneDrawnFigure = try drawn()
        let side: CGFloat = motionSide, origin: CGPoint = motionOrigin, mark = CGFloat(markSide)
        let motion: SceneDrawnFigure.Motion = try #require(SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: side, height: side), pixelsPerUnit: pixelsPerUnit, originPixel: origin, tall: tall
        ) { size in
            let k: CGFloat = size.width / side
            return AnyView(
                Rectangle()
                    .fill(Color(red: 0.1, green: 0.8, blue: 0.2))
                    .frame(width: 2 * mark * k, height: mark * k)
                    .position(x: origin.x * k, y: (origin.y - up) * k)
                    .frame(width: size.width, height: size.height)
            )
        })
        figure.motion = motion
        return figure
    }

    @Test(
        "the painted scene draws the still whether or not the figure carries a moving picture (20 November 2026, the review's W-9: the light picture draws the moving one), in colour, in one ink and in a sketch",
        arguments: [SceneCanvas.systemSmall, .systemMedium]
    )
    func paintedSceneDrawsTheStill(canvas: SceneCanvas) throws {
        let size: CGSize = canvas.referenceSize
        let cases: [(SceneParameters, Bool)] = [
            (Self.parameters(), false),
            (Self.parameters(), true),
            (SceneSamples.parameters(slope: .care, position: 0.4, weather: .clear, posture: .standing, sketch: [.figureSketch]), false),
        ]
        for figure in [try Self.moving(), try Self.drawn()] {
            for (parameters, monochrome) in cases {
                let view = SceneView(parameters: parameters, context: .widget(canvas, monochrome: monochrome, layers: .figure))
                    .frame(width: size.width, height: size.height)
                    .environment(\.sceneDrawnFigure, figure)
                let renderer = ImageRenderer(content: view)
                renderer.scale = Self.scale
                let image: CGImage = try #require(renderer.cgImage)
                let seen = "\(canvas) monochrome \(monochrome) sketch \(parameters.sketch.rawValue) moving \(figure.motion != nil)"
                let aspect: Double = try #require(Self.alphaAspect(of: image), "\(seen): nothing drawn")
                #expect(aspect > 0.7 && aspect < 1.4, "\(seen): the still's mark is \(aspect) times as wide as high")
            }
        }
    }

    @Test(
        "the light picture draws its moving figure bare, with nothing over it (20 November 2026: the prototype's flicker on TestFlight 2056.2 under a group effect over its timers; 7 December 2026: the veil of the backdrop that faded it showed as a pale box on Roger's phone): faded or sketched, in one ink and in full colour, its figure layer draws the loop's mark alone, as it comes",
        arguments: [SceneCanvas.systemSmall, .systemMedium]
    )
    func lightPictureDrawsTheMovingFigureBare(canvas: SceneCanvas) throws {
        let motion: SceneDrawnFigure.Motion = try #require(try Self.moving().motion)
        let size: CGSize = canvas.referenceSize
        // On level ground, where the mark keeps its shape: on a slope the figure is bent (`lightPictureBendsTheFigureToTheSlope`).
        let sketched: SceneParameters = SceneSamples.parameters(
            slope: .steady, position: 0.4, weather: .clear, posture: .standing, sketch: [.figureSketch]
        )
        let faded: SceneParameters = SceneSamples.parameters(
            slope: .steady, position: 0.4, weather: .clear, posture: .standing, figureOpacity: 0.8
        )
        for (name, parameters) in [("sketched", sketched), ("faded", faded)] {
            for monochrome in [true, false] {
                let seen = "\(canvas) \(name) monochrome \(monochrome)"
                let figure = SceneDrawnLightView(
                    parameters: parameters, context: .widget(canvas, monochrome: monochrome, layers: .figure), motion: motion
                )
                .frame(width: size.width, height: size.height)
                let renderer = ImageRenderer(content: figure)
                renderer.scale = Self.scale
                let image: CGImage = try #require(renderer.cgImage)
                #expect(Self.mostlyGreen(image) == true, "\(seen): the moving figure is not drawn as it comes (a veil? a group effect?)")
                let aspect: Double = try #require(Self.alphaAspect(of: image), "\(seen): nothing drawn")
                #expect(aspect > 1.5 && aspect < 2.5, "\(seen): what is drawn is \(aspect) times as wide as high: not the loop's mark alone")
            }
        }
    }

    @Test("the light picture's pool of shadow is the painted scene's under a drawn figure (7 December 2026; Roger: \"小人坐着的时候，他没有影子\"): the rig's still of the body named, on the layout's slope, lit by the picture's light, at the figure's ground point; longer seated; none in one ink, on a dashed ground or under a sketched figure")
    func lightPicturesPoolIsThePaintedScenes() throws {
        let canvas: SceneCanvas = .systemSmall
        let size: CGSize = canvas.referenceSize
        func shadow(_ parameters: SceneParameters, monochrome: Bool = false, body: FigureBody? = nil) -> SceneDrawnLightShadow? {
            let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
            let picture: SceneTheme = SceneTheme.picture(.light, parameters: parameters, monochrome: monochrome, daylight: .day)
            let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: monochrome)
            return SceneDrawnLightView.shadow(parameters: parameters, layout: layout, palette: palette, daylight: .day, body: body)
        }
        for slope in [SlopeTier.care, .recover, .go, .steady] {
            for posture in [Posture.standing, .walking, .resting] {
                let parameters: SceneParameters = SceneSamples.parameters(slope: slope, position: 0.4, weather: .clear, posture: posture)
                let seen = "\(slope) \(posture)"
                let laid: SceneDrawnLightShadow = try #require(shadow(parameters), "\(seen): no pool")
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                let picture: SceneTheme = SceneTheme.picture(.light, parameters: parameters, monochrome: false, daylight: .day)
                let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: false)
                let side: Double = Double(layout.weatherPlace(figureAt: parameters.position).side)
                let light: FigureGroundShadow.Light = try #require(WatercolorSceneView.ground(
                    parameters: parameters, layout: layout, palette: palette, daylight: .day, placeBlend: side
                ))
                let pose: FigurePose = FigurePoseSources.current.pose(
                    for: FigurePoseRequest(parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: nil)
                )
                let painted: FigureGroundShadow = FigureGroundShadow
                    .pool(under: pose, slopeDegrees: layout.figureSlopeDegrees, bodyHeight: FigureGroundShadow.bodyHeight(of: nil))
                    .lit(by: light)
                #expect(laid.pool == painted, "\(seen): \(laid.pool) vs the painted scene's \(painted)")
                #expect(laid.placement == FigurePlacement.scene(layout, at: parameters.position), "\(seen): not at the ground point")
                #expect(laid.pool.opacity > 0.5, "\(seen): a pool of \(laid.pool.opacity) in daylight")
            }
        }
        let standing: SceneParameters = SceneSamples.parameters(slope: .steady, position: 0.4, weather: .clear, posture: .standing)
        let seated: SceneParameters = SceneSamples.parameters(slope: .steady, position: 0.4, weather: .clear, posture: .resting)
        let standingPool: SceneDrawnLightShadow = try #require(shadow(standing))
        let seatedPool: SceneDrawnLightShadow = try #require(shadow(seated))
        #expect(seatedPool.pool.length > standingPool.pool.length, "seated \(seatedPool.pool.length), standing \(standingPool.pool.length)")
        // The older man seated: his own still's pool, not the reference's.
        let old: SceneFigureBody = try #require(SceneFigureBody.resolved(family: SceneFigureBody.defaultFamily, level: .old))
        let oldPool: SceneDrawnLightShadow = try #require(shadow(seated, body: old.body))
        #expect(oldPool != seatedPool, "the older man's pool is the reference's")
        // None where the painted scene lays none.
        #expect(shadow(seated, monochrome: true) == nil, "a pool in one ink")
        let dashed: SceneParameters = SceneSamples.parameters(
            slope: .steady, position: 0.4, weather: .clear, posture: .resting, sketch: [.dashedGround]
        )
        #expect(shadow(dashed) == nil, "a pool on a dashed ground")
        let sketched: SceneParameters = SceneSamples.parameters(
            slope: .steady, position: 0.4, weather: .clear, posture: .resting, sketch: [.figureSketch]
        )
        #expect(shadow(sketched) == nil, "a pool under a sketched figure")
    }

    @Test("in the living widget one pool lies under whoever lives there, whatever they do (1 January 2027): between the walk's and the seat's, so it stays as it is where one entry ends seated and the next begins so")
    func livingPoolIsOneForEverything() throws {
        let canvas: SceneCanvas = .systemSmall
        for level in FigureAgeLevel.allCases {
            let body: FigureBody? = SceneFigureBody.resolved(family: SceneFigureBody.defaultFamily, level: level).flatMap { $0.isComplete ? $0.body : nil }
            for slope in SlopeTier.allCases {
                func length(_ posture: Posture, _ composition: SceneComposition) throws -> Double {
                    let parameters: SceneParameters = SceneSamples.parameters(slope: slope, position: 0.4, weather: .clear, posture: posture)
                    let layout = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: slope, composition: composition)
                    let picture: SceneTheme = SceneTheme.picture(.light, parameters: parameters, monochrome: false, daylight: .day)
                    let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: false)
                    let laid: SceneDrawnLightShadow? = SceneDrawnLightView.shadow(
                        parameters: parameters, layout: layout, palette: palette, daylight: .day, body: body
                    )
                    return try #require(laid).pool.length
                }
                let walks: Double = try length(.walking, .living), sits: Double = try length(.resting, .living)
                #expect(walks == sits, "\(level) \(slope): \(walks) under the walk, \(sits) under the seat")
                let under: Double = try length(.walking, .framed), seated: Double = try length(.resting, .framed)
                #expect(walks > under && walks < seated, "\(level) \(slope): \(walks), not between \(under) and \(seated)")
            }
        }
    }

    @Test("the light picture's pool takes the hill's colour from its tint (`WatercolorArt.Shadow.hillTint`), the hill wash's mean by day and by night within a level and a half: a repainted hill needs a new one")
    func hillTintIsTheWashsMean() throws {
        for dark in [false, true] {
            let image: CGImage = try #require(WatercolorArt.image("hill", dark: dark))
            let mean: (red: Double, green: Double, blue: Double) = try #require(Self.meanColor(of: image))
            let tint: SceneColor = WatercolorArt.Shadow.hillTint(dark: dark)
            let channels: [(String, Double, Double)] = [
                ("red", mean.red, tint.red), ("green", mean.green, tint.green), ("blue", mean.blue, tint.blue),
            ]
            for (name, measured, set) in channels {
                #expect(abs(measured - set * 255) <= 1.5, "\(dark ? "night" : "day") \(name): the wash's mean \(measured), the tint \(set * 255)")
            }
        }
    }

    @Test(
        "the light picture's backdrop lays the pool on the hill under the figure (7 December 2026): darker just under the figure's ground point, nothing above the line and nothing anywhere else changed",
        arguments: [SceneCanvas.systemSmall, .systemMedium], [Posture.standing, .resting]
    )
    func lightPictureLaysThePool(canvas: SceneCanvas, posture: Posture) throws {
        let size: CGSize = canvas.referenceSize
        let parameters: SceneParameters = SceneSamples.parameters(slope: .steady, position: 0.4, weather: .clear, posture: posture)
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
        let picture: SceneTheme = SceneTheme.picture(.light, parameters: parameters, monochrome: false, daylight: .day)
        let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: false)
        let laid: SceneDrawnLightShadow = try #require(SceneDrawnLightView.shadow(
            parameters: parameters, layout: layout, palette: palette, daylight: .day, body: nil
        ))
        var renders: [[UInt8]] = []
        for shadow in [laid, nil] as [SceneDrawnLightShadow?] {
            let backdrop = SceneDrawnLightBackdrop(
                layout: layout, palette: palette, paper: picture.paper, parameters: parameters, daylight: .day, dark: false,
                shadow: shadow
            )
            .frame(width: size.width, height: size.height)
            let renderer = ImageRenderer(content: backdrop)
            renderer.scale = Self.scale
            let image: CGImage = try #require(renderer.cgImage)
            renders.append(try #require(Self.pixels(of: image)))
        }
        let (pooled, bare) = (renders[0], renders[1])
        let width: Int = Int((size.width * Self.scale).rounded())
        let height: Int = Int((size.height * Self.scale).rounded())
        try #require(pooled.count == width * height * 4 && bare.count == pooled.count)
        let frame: CGRect = WatercolorGroundShadow.frame(of: laid.pool, placement: laid.placement, layout: layout).insetBy(dx: -1, dy: -1)
        // Level ground: the line runs through the pool's middle at its height.
        let line: CGFloat = WatercolorGroundShadow.anchor(of: laid.pool, placement: laid.placement, layout: layout).y
        var changedOutside = 0, changedAbove = 0, darkened = 0, darkest = 0.0
        for row in 0..<height {
            for column in 0..<width {
                let index: Int = (row * width + column) * 4
                let red: Int = abs(Int(pooled[index]) - Int(bare[index]))
                let green: Int = abs(Int(pooled[index + 1]) - Int(bare[index + 1]))
                let blue: Int = abs(Int(pooled[index + 2]) - Int(bare[index + 2]))
                let difference: Int = max(red, green, blue)
                let x: CGFloat = (CGFloat(column) + 0.5) / Self.scale
                let y: CGFloat = (CGFloat(row) + 0.5) / Self.scale
                let point = CGPoint(x: x, y: y)
                if !frame.contains(point) {
                    if difference > 2 { changedOutside += 1 }
                } else if point.y < line - 1 {
                    if difference > 2 { changedAbove += 1 }
                } else {
                    let drop: Double = Self.luminance(bare, at: index) - Self.luminance(pooled, at: index)
                    darkest = max(darkest, drop)
                    if drop >= 12 { darkened += 1 }
                }
            }
        }
        let seen = "\(canvas) \(posture)"
        #expect(changedOutside == 0, "\(seen): the pool changed \(changedOutside) pixels outside its frame")
        #expect(changedAbove == 0, "\(seen): the pool changed \(changedAbove) pixels above the line")
        // The pool's length by its depth under the line, in pixels.
        let pixelsPerUnit: Double = laid.placement.pointsPerUnit * Double(Self.scale)
        let lengthPixels: Double = laid.pool.length * pixelsPerUnit
        let depthPixels: Double = laid.pool.depth * pixelsPerUnit
        let under: Double = lengthPixels * depthPixels
        #expect(under > 0, "\(seen): an empty pool")
        #expect(darkest >= 30, "\(seen): the pool darkens the hill by \(darkest) levels at most")
        #expect(Double(darkened) >= 0.2 * under, "\(seen): \(darkened) pixels darkened, of about \(under) under the line")
    }

    @Test(
        "the light picture (18 November 2026: the painted scene and the loop together drew a black box on Roger's phone): its loop's origin pixel lands where the rig figure's origin lands, its corner on whole device pixels, in colour; its backdrop fills the canvas with no figure",
        arguments: [SceneCanvas.systemSmall, .systemMedium]
    )
    func lightPictureDrawsTheLoopAtTheStillsPlace(canvas: SceneCanvas) throws {
        let motion: SceneDrawnFigure.Motion = try #require(try Self.moving().motion)
        let size: CGSize = canvas.referenceSize
        // On level ground, where the mark keeps its shape: on a slope the figure is bent (`lightPictureBendsTheFigureToTheSlope`).
        let parameters: SceneParameters = SceneSamples.parameters(slope: .steady, position: 0.4, weather: .clear, posture: .standing)
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: parameters.position)
        // The arithmetic: the still's placement, moved by at most half a device pixel onto the pixel grid, its size kept.
        let placed: CGRect = placement.rect(motion.figureRect)
        for displayScale in [2.0, 3.0] {
            let box: CGRect = SceneDrawnLightView.box(
                motion: motion, layout: layout, position: parameters.position, displayScale: displayScale
            )
            #expect(box.size == placed.size, "\(canvas) at \(displayScale)x")
            for (moved, was) in [(box.minX, placed.minX), (box.minY, placed.minY)] {
                let pixels: Double = Double(moved) * displayScale
                #expect(abs(pixels - pixels.rounded()) < 1e-6, "\(canvas) at \(displayScale)x: \(moved) is not on the grid")
                #expect(abs(Double(moved - was)) <= 0.5 / displayScale + 1e-9, "\(canvas) at \(displayScale)x: moved \(moved - was)")
            }
        }
        #expect(SceneDrawnLightView.box(motion: motion, layout: layout, position: parameters.position, displayScale: 0) == placed)
        // Somebody further along the road, or before him on it: as far in his own pictures' pixels, his sole on the line.
        for along in [Double(-90), 45] {
            let person = SceneDrawnPerson(motion, along: along)
            let box: CGRect = SceneDrawnLightView.box(of: person, layout: layout, position: parameters.position, displayScale: 0)
            let away: CGFloat = CGFloat(along) * placed.width / motion.pixelSize.width
            #expect(box.size == placed.size && abs(box.minX - placed.minX - away) < 1e-6, "\(along)")
            #expect(abs(box.minY - placed.minY - layout.figureShear * away) < 1e-6, "\(along)")
            let stand: FigurePlacement = SceneDrawnLightView.placement(of: person, layout: layout, position: parameters.position)
            #expect(abs(stand.origin.y - layout.groundY(at: stand.origin.x)) < 1e-6, "\(along)")
        }
        // The render: the figure layer alone draws the loop (the moving test picture's green mark, twice as wide as high) with its
        // origin pixel on the rig figure's origin.
        let figure = SceneDrawnLightView(parameters: parameters, context: .widget(canvas, layers: .figure), motion: motion)
            .frame(width: size.width, height: size.height)
        let figureRenderer = ImageRenderer(content: figure)
        figureRenderer.scale = Self.scale
        let figureImage: CGImage = try #require(figureRenderer.cgImage)
        let expected: CGPoint = placement.origin
        let mark: CGPoint = try #require(Self.alphaCentroid(of: figureImage), "\(canvas): nothing drawn")
        #expect(isApproximatelyEqual(mark, expected, tolerance: 0.75), "\(canvas): \(mark) vs \(expected)")
        #expect(Self.mostlyGreen(figureImage) == true, "\(canvas): the loop is drawn as it is, in colour")
        let aspect: Double = try #require(Self.alphaAspect(of: figureImage), "\(canvas): nothing drawn")
        #expect(aspect > 1.5 && aspect < 2.5, "\(canvas): the mark drawn is \(aspect) times as wide as high")
        // The backdrop alone: the sky and the ground over the whole canvas, nothing green.
        let backdrop = SceneDrawnLightView(parameters: parameters, context: .widget(canvas, layers: .backdrop), motion: motion)
            .frame(width: size.width, height: size.height)
        let backdropRenderer = ImageRenderer(content: backdrop)
        backdropRenderer.scale = Self.scale
        let backdropImage: CGImage = try #require(backdropRenderer.cgImage)
        let filled: Double = try #require(Self.alphaAspect(of: backdropImage), "\(canvas): no backdrop")
        #expect(abs(filled - Double(size.width / size.height)) < 0.02, "\(canvas): the backdrop covers \(filled), not the canvas")
        #expect(Self.mostlyGreen(backdropImage) == false, "\(canvas): the backdrop draws a figure")
    }

    @Test(
        "the light picture bends the figure to the slope (4 December 2026, Roger: \"坡度完全没有看到\"): its ground point stays where it was, and what is drawn on level ground lies at the line's gradient through it; at the height of his face it is level (28 December, D-UI-33); no bend on level ground",
        arguments: [SlopeTier.care, .recover, .go, .steady]
    )
    func lightPictureBendsTheFigureToTheSlope(slope: SlopeTier) throws {
        let canvas: SceneCanvas = .systemSmall
        let size: CGSize = canvas.referenceSize
        let parameters: SceneParameters = SceneSamples.parameters(slope: slope, position: 0.4, weather: .clear, posture: .standing)
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: parameters.position)
        let shear = Double(layout.figureShear)
        // The mark where the slope has gone out of him who is so tall (`SceneFigureBend`), 28 of the picture's pixels over the ground.
        let up: CGFloat = 28
        let tall: Double = Double(up) / SceneFigureBend.share / Self.pixelsPerUnit
        // At his soles the whole slope, whoever he is; since 28 December 2026 (D-UI-33) none where his face is; slanted all the way up
        // where nobody says how tall he is.
        let cases: [(tall: Double?, up: CGFloat, slope: Double)] = [(nil, 0, shear), (tall, 0, shear), (tall, up, 0), (nil, up, shear)]
        for one in cases {
            let what = "\(slope), \(one.tall == nil ? "slanted" : "his face straight"), \(one.up) px up"
            let motion: SceneDrawnFigure.Motion = try #require(try Self.moving(tall: one.tall, up: one.up).motion)
            let figure = SceneDrawnLightView(parameters: parameters, context: .widget(canvas, layers: .figure), motion: motion)
                .frame(width: size.width, height: size.height)
            let renderer = ImageRenderer(content: figure)
            renderer.scale = Self.scale
            let image: CGImage = try #require(renderer.cgImage)
            // The test picture's mark (twice as wide as high) is centred over the figure's origin, its ground point: bent about that
            // point it keeps its centre, and its right half rises over its left by the gradient there (y down).
            let over: Double = Double(one.up) / Self.pixelsPerUnit * placement.pointsPerUnit
            let expected = CGPoint(x: Double(placement.origin.x), y: Double(placement.origin.y) - over)
            let mark: CGPoint = try #require(Self.alphaCentroid(of: image), "\(what): nothing drawn")
            #expect(isApproximatelyEqual(mark, expected, tolerance: 0.75), "\(what): \(mark) vs \(expected)")
            let halves: (left: CGPoint, right: CGPoint) = try #require(Self.halfCentroids(of: image, splitAt: expected.x))
            let run: Double = Double(halves.right.x - halves.left.x)
            #expect(run > 1, "\(what): the halves lie \(run) pt apart")
            let gradient: Double = Double(halves.right.y - halves.left.y) / run
            #expect(abs(gradient - one.slope) < 0.08, "\(what): drawn at \(gradient), not \(one.slope)")
            #expect(Self.mostlyGreen(image) == true, "\(what): the loop is drawn as it is, in colour")
        }
    }

    @Test("a moving picture with no size, no scale or an origin that is not a number is refused; it lies in figure space as a still of its size")
    func motionRefusesWhatCannotBePlaced() {
        let content: @MainActor @Sendable (CGSize) -> AnyView = { _ in AnyView(Color.clear) }
        let origin = CGPoint(x: 20, y: 36)
        #expect(SceneDrawnFigure.Motion(pixelSize: .zero, pixelsPerUnit: 0.1, originPixel: origin, content: content) == nil)
        #expect(SceneDrawnFigure.Motion(pixelSize: CGSize(width: 40, height: 40), pixelsPerUnit: 0, originPixel: origin, content: content) == nil)
        #expect(
            SceneDrawnFigure.Motion(
                pixelSize: CGSize(width: 40, height: 40), pixelsPerUnit: 0.1, originPixel: CGPoint(x: Double.nan, y: 1), content: content
            ) == nil
        )
        let motion = SceneDrawnFigure.Motion(pixelSize: CGSize(width: 40, height: 40), pixelsPerUnit: 0.5, originPixel: origin, content: content)
        #expect(motion?.figureRect == RigRect(x: -40, y: -72, width: 80, height: 80))
    }

    @Test("nil by default; a picture with no scale, a negative or unbounded one, or an origin that is not a number is refused")
    func refusesWhatCannotBePlaced() throws {
        #expect(EnvironmentValues().sceneDrawnFigure == nil)
        let picture: CGImage = try Self.picture()
        #expect(SceneDrawnFigure(image: picture, pixelsPerUnit: 0, originPixel: Self.origin) == nil)
        #expect(SceneDrawnFigure(image: picture, pixelsPerUnit: -0.5, originPixel: Self.origin) == nil)
        #expect(SceneDrawnFigure(image: picture, pixelsPerUnit: .infinity, originPixel: Self.origin) == nil)
        #expect(SceneDrawnFigure(image: picture, pixelsPerUnit: 0.5, originPixel: CGPoint(x: Double.nan, y: 1)) == nil)
        let figure = try #require(SceneDrawnFigure(image: picture, pixelsPerUnit: 0.5, originPixel: Self.origin))
        #expect(figure.figureRect == RigRect(x: -60, y: -220, width: 120, height: 240))
    }

    @Test("figureEnergyBand names the band whose vector the spirit drawn is, as the packs read it")
    func energyBand() {
        for band in SpiritBand.allCases {
            let parameters: SceneParameters = SceneSamples.parameters(spirit: band.spirit, posture: .standing)
            #expect(parameters.figureEnergyBand == band, "\(band)")
        }
    }

    /// The render's pixels, RGBA, premultiplied, row by row from the top; nil when it cannot be read.
    private static func pixels(of image: CGImage) -> [UInt8]? {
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
        return drawn ? pixels : nil
    }

    /// The mean colour (0...255 a channel) of an opaque picture, drawn in its own colour space so that nothing converts its
    /// pixels (the hill's files are untagged RGB: a context in another space, sRGB or the device's, may colour-match them on a
    /// Mac); nil when it cannot be read.
    private static func meanColor(of image: CGImage) -> (red: Double, green: Double, blue: Double)? {
        let width: Int = image.width, height: Int = image.height
        guard width > 0, height > 0, let space = image.colorSpace, space.model == .rgb else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var red: Double = 0, green: Double = 0, blue: Double = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            red += Double(pixels[index])
            green += Double(pixels[index + 1])
            blue += Double(pixels[index + 2])
        }
        let count = Double(width * height)
        return (red / count, green / count, blue / count)
    }

    /// The luma (0...255) of the pixel at `index` of `pixels`.
    private static func luminance(_ pixels: [UInt8], at index: Int) -> Double {
        0.2126 * Double(pixels[index]) + 0.7152 * Double(pixels[index + 1]) + 0.0722 * Double(pixels[index + 2])
    }

    /// Whether what the render paints is mostly the moving test picture's green (its alpha-weighted mean green above both its
    /// red and its blue); nil when it paints nothing.
    private static func mostlyGreen(_ image: CGImage) -> Bool? {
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
        var red: Double = 0, green: Double = 0, blue: Double = 0, total: Double = 0
        for index in stride(from: 0, to: pixels.count, by: 4) where pixels[index + 3] > 0 {
            red += Double(pixels[index])
            green += Double(pixels[index + 1])
            blue += Double(pixels[index + 2])
            total += Double(pixels[index + 3])
        }
        guard total > 0 else { return nil }
        return green > red && green > blue
    }

    /// The width over the height of the box round every pixel the render paints; nil when it paints nothing.
    private static func alphaAspect(of image: CGImage) -> Double? {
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
        var minX: Int = width, maxX: Int = -1, minY: Int = height, maxY: Int = -1
        for row in 0..<height {
            for column in 0..<width where pixels[(row * width + column) * 4 + 3] > 0 {
                minX = min(minX, column)
                maxX = max(maxX, column)
                minY = min(minY, row)
                maxY = max(maxY, row)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return Double(maxX - minX + 1) / Double(maxY - minY + 1)
    }

    /// The alpha-weighted centres (points, from the top left) of what the render paints left and right of x = `split` (points);
    /// nil when either side paints nothing.
    private static func halfCentroids(of image: CGImage, splitAt split: CGFloat) -> (left: CGPoint, right: CGPoint)? {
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
        let scale = Double(Self.scale)
        let splitColumn: Double = Double(split) * scale
        var sums: [(total: Double, x: Double, y: Double)] = [(0, 0, 0), (0, 0, 0)]
        for row in 0..<height {
            for column in 0..<width {
                let alpha: Double = Double(pixels[(row * width + column) * 4 + 3])
                guard alpha > 0 else { continue }
                let x: Double = Double(column) + 0.5
                let side: Int = x < splitColumn ? 0 : 1
                sums[side].total += alpha
                sums[side].x += alpha * x
                sums[side].y += alpha * (Double(row) + 0.5)
            }
        }
        guard sums[0].total > 0, sums[1].total > 0 else { return nil }
        let left = CGPoint(x: sums[0].x / sums[0].total / scale, y: sums[0].y / sums[0].total / scale)
        let right = CGPoint(x: sums[1].x / sums[1].total / scale, y: sums[1].y / sums[1].total / scale)
        return (left, right)
    }

    /// The alpha-weighted centre of what the render paints (points, from the top left); nil when it paints nothing.
    private static func alphaCentroid(of image: CGImage) -> CGPoint? {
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
        var total: Double = 0, sumX: Double = 0, sumY: Double = 0
        for row in 0..<height {
            for column in 0..<width {
                let alpha: Double = Double(pixels[(row * width + column) * 4 + 3])
                guard alpha > 0 else { continue }
                total += alpha
                sumX += alpha * (Double(column) + 0.5)
                sumY += alpha * (Double(row) + 0.5)
            }
        }
        guard total > 0 else { return nil }
        let scale = Double(Self.scale)
        return CGPoint(x: sumX / total / scale, y: sumY / total / scale)
    }
}
