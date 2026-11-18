import CoreGraphics
import FigureRig
import Foundation
import SceneEngine
import SwiftUI
import Testing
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
        SceneSamples.parameters(slope: .uphill, position: 0.4, weather: .clear, posture: posture)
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

    private static func moving() throws -> SceneDrawnFigure {
        var figure: SceneDrawnFigure = try drawn()
        let side: CGFloat = motionSide, origin: CGPoint = motionOrigin, mark = CGFloat(markSide)
        let motion: SceneDrawnFigure.Motion = try #require(SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: side, height: side), pixelsPerUnit: pixelsPerUnit, originPixel: origin
        ) { size in
            let k: CGFloat = size.width / side
            return AnyView(
                Rectangle()
                    .fill(Color(red: 0.1, green: 0.8, blue: 0.2))
                    .frame(width: 2 * mark * k, height: mark * k)
                    .position(x: origin.x * k, y: origin.y * k)
                    .frame(width: size.width, height: size.height)
            )
        })
        figure.motion = motion
        return figure
    }

    @Test(
        "a moving picture is drawn instead of the still, its origin pixel where the rig figure's origin lands: in colour as it is, in one ink inked, in a sketch colourless (since the night of 18 November 2026: the tinted Home Screen moves too)",
        arguments: [SceneCanvas.systemSmall, .systemMedium]
    )
    func motionDrawsAtTheStillsPlace(canvas: SceneCanvas) throws {
        let figure: SceneDrawnFigure = try Self.moving()
        let size: CGSize = canvas.referenceSize
        // (parameters, monochrome, drawn green): the moving picture in every case; green only in colour.
        let cases: [(SceneParameters, Bool, Bool)] = [
            (Self.parameters(), false, true),
            (Self.parameters(), true, false),
            (SceneSamples.parameters(slope: .uphill, position: 0.4, weather: .clear, posture: .standing, sketch: [.figureSketch]), false, false),
        ]
        for (parameters, monochrome, inColour) in cases {
            let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
            let expected: CGPoint = FigurePlacement.scene(layout, at: parameters.position).origin
            let view = SceneView(parameters: parameters, context: .widget(canvas, monochrome: monochrome, layers: .figure))
                .frame(width: size.width, height: size.height)
                .environment(\.sceneDrawnFigure, figure)
            let renderer = ImageRenderer(content: view)
            renderer.scale = Self.scale
            let image: CGImage = try #require(renderer.cgImage)
            let seen = "\(canvas) monochrome \(monochrome) sketch \(parameters.sketch.rawValue)"
            let mark: CGPoint = try #require(Self.alphaCentroid(of: image), "\(seen): nothing drawn")
            #expect(isApproximatelyEqual(mark, expected, tolerance: 0.5), "\(seen): \(mark) vs \(expected)")
            let green: Bool = try #require(Self.mostlyGreen(image) as Bool?, "\(seen): nothing drawn")
            #expect(green == inColour, "\(seen): drawn green \(green), expected \(inColour)")
            // The moving picture's mark is twice as wide as high, the still's square: the moving one is drawn in every case.
            let aspect: Double = try #require(Self.alphaAspect(of: image), "\(seen): nothing drawn")
            #expect(aspect > 1.5 && aspect < 2.5, "\(seen): the mark drawn is \(aspect) times as wide as high: the still, not the loop")
        }
        // Without its moving picture the same figure draws its square still in every case.
        let still: SceneDrawnFigure = try Self.drawn()
        for (parameters, monochrome, _) in cases {
            let view = SceneView(parameters: parameters, context: .widget(canvas, monochrome: monochrome, layers: .figure))
                .frame(width: size.width, height: size.height)
                .environment(\.sceneDrawnFigure, still)
            let renderer = ImageRenderer(content: view)
            renderer.scale = Self.scale
            let image: CGImage = try #require(renderer.cgImage)
            let aspect: Double = try #require(Self.alphaAspect(of: image), "\(canvas) monochrome \(monochrome): nothing drawn")
            #expect(aspect > 0.7 && aspect < 1.4, "\(canvas) monochrome \(monochrome): the still's mark is \(aspect) times as wide as high")
        }
    }

    @Test(
        "the light picture (18 November 2026: the painted scene and the loop together drew a black box on Roger's phone): its loop's origin pixel lands where the rig figure's origin lands, its corner on whole device pixels, in colour; its backdrop fills the canvas with no figure",
        arguments: [SceneCanvas.systemSmall, .systemMedium]
    )
    func lightPictureDrawsTheLoopAtTheStillsPlace(canvas: SceneCanvas) throws {
        let motion: SceneDrawnFigure.Motion = try #require(try Self.moving().motion)
        let size: CGSize = canvas.referenceSize
        let parameters: SceneParameters = Self.parameters()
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
