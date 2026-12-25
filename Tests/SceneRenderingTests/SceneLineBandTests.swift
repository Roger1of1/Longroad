import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The Home Screen widgets' line of words and the picture under it (25 December 2026, D-UI-25): the words stand in a band along the
/// top, the sky's piece under them, whole, on either side of the picture. Foundation only: this file also runs on Linux
/// (`tools/linux-check/Package.swift.linux`).
@Suite("The Home Screen widgets' line of words")
struct SceneLineBandTests {

    /// The Home Screen widgets' sizes on every iPhone Longroad runs on (Apple's Human Interface Guidelines, "Widgets").
    static let sizes: [(canvas: SceneCanvas, size: CGSize)] = {
        let small: [CGFloat] = [170, 169, 159, 158, 155, 148, 141]
        let medium: [(CGFloat, CGFloat)] = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]
        return small.map { (.systemSmall, CGSize(width: $0, height: $0)) }
            + medium.map { (.systemMedium, CGSize(width: $0.0, height: $0.1)) }
    }()

    @Test("10 to 28 pt of a small widget with words of 14 pt, 10 to 30 pt of a medium one with words of 16 pt, in proportion on every size")
    func theBand() throws {
        let small = try #require(SceneLineBand(canvas: .systemSmall, size: CGSize(width: 170, height: 170)))
        #expect(isApproximatelyEqual(Double(small.top), 10, tolerance: 1e-9))
        #expect(isApproximatelyEqual(Double(small.bottom), 28, tolerance: 1e-9))
        #expect(small.textSize == 14 && small.inset == 10)
        let medium = try #require(SceneLineBand(canvas: .systemMedium, size: CGSize(width: 364, height: 170)))
        #expect(isApproximatelyEqual(Double(medium.top), 10, tolerance: 1e-9))
        #expect(isApproximatelyEqual(Double(medium.bottom), 30, tolerance: 1e-9))
        #expect(medium.textSize == 16 && medium.inset == 10)
        for (canvas, size) in Self.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            // The words' height with its ascenders and descenders is under 0.95 of their size: the band holds it on every size.
            #expect(band.height >= band.textSize * 0.95, "\(canvas) \(size): a band \(band.height) pt high")
            #expect(band.top >= 8 && band.bottom < size.height / 5, "\(canvas) \(size)")
        }
        #expect(SceneLineBand(canvas: .systemSmall, size: CGSize(width: 10, height: -5))?.height == 0)
        for canvas in [SceneCanvas.accessoryRectangular, .accessoryCircular, .appScreen] {
            #expect(SceneLineBand(canvas: canvas, size: canvas.referenceSize) == nil, "\(canvas) has no line in its sky")
        }
    }

    @Test("The sky's piece is whole, under the words and clear of the ground, at its own place and at its mirror image, in every weather, on every slope and size")
    func theSkysPiece() throws {
        for (canvas, size) in Self.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                for side in [CGFloat(1), -1] {
                    let place = layout.weatherPlace(side: side)
                    for weather in Weather.allCases {
                        for piece in WatercolorSky.pieces(weather, in: layout, at: place) {
                            let seen = "\(canvas) \(size) \(slope) side \(side) \(weather) \(piece.art)"
                            let paint: CGRect = Self.paint(of: piece)
                            #expect(paint.minX >= 0 && paint.maxX <= size.width, "\(seen): cut at the edge, \(paint)")
                            #expect(paint.minY >= band.bottom, "\(seen): \(paint.minY) pt, the words end at \(band.bottom)")
                            let gap: CGFloat = Self.gap(under: piece, over: layout.groundPolyline)
                            #expect(gap > 2, "\(seen): \(gap) pt over the ground")
                        }
                    }
                }
            }
        }
    }

    @Test("His head stays under the words, on every slope, at every place on the road and size")
    func hisHead() throws {
        for (canvas, size) in Self.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                // The tallest body's hair at the top of a step.
                let reach: CGFloat = layout.figureHeight * CGFloat(SceneLayoutMetrics.figureHeadroom)
                for step in 0...20 {
                    let u = Double(step) / 20
                    let hair: CGFloat = layout.groundPoint(at: u).y - reach
                    #expect(hair >= band.bottom, "\(canvas) \(size) \(slope) u = \(u): the hair at \(hair), the words end at \(band.bottom)")
                }
            }
        }
    }

    /// The part of the piece's sheet that holds its paint: the sun's and the moon's disc with its rays (`WatercolorSky.lightReach`),
    /// the cloud's and the rain's own box.
    private static func paint(of piece: SkyPiece) -> CGRect {
        guard piece.art == .sun || piece.art == .moon else { return piece.paintRect }
        let reach: CGFloat = piece.rect.width * WatercolorSky.lightReach
        return CGRect(x: piece.rect.midX - reach, y: piece.rect.midY - reach, width: 2 * reach, height: 2 * reach)
    }

    /// How far the piece's paint stays over the ground line, at the narrowest (pt).
    private static func gap(under piece: SkyPiece, over line: [CGPoint]) -> CGFloat {
        let paint: CGRect = Self.paint(of: piece)
        let round: Bool = piece.art == .sun || piece.art == .moon
        var least = CGFloat.infinity
        for step in 0...40 {
            let x: CGFloat = paint.minX + paint.width * CGFloat(step) / 40
            let across: CGFloat = x - paint.midX
            let drop: CGFloat = round ? max(paint.width * paint.width / 4 - across * across, 0).squareRoot() : paint.height / 2
            least = min(least, height(of: line, at: x) - (paint.midY + drop))
        }
        return least
    }

    private static func height(of line: [CGPoint], at x: CGFloat) -> CGFloat {
        for (a, b) in zip(line, line.dropFirst()) where x <= b.x {
            return b.x > a.x ? a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x) : b.y
        }
        return line.last?.y ?? 0
    }
}
