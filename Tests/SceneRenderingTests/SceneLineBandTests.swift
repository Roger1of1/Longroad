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
                            let paint: CGRect = piece.paint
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

    // MARK: - The words' size

    @Test("The words grow with the text size as far as the band is high, and the small second line as far as its own room")
    func theWordsSize() throws {
        for (canvas, size) in Self.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            #expect(band.wordsSize(scale: 1) == band.textSize, "\(canvas) \(size): the default text size is not cut down")
            #expect(band.wordsSize(scale: 1.05) == band.textSize * 1.05)
            let largest: CGFloat = band.wordsSize(scale: 3)
            #expect(largest > band.textSize && largest * SceneLineBand.inkHeight <= band.height + 1e-9, "\(canvas) \(size): \(largest) pt")
            #expect(band.hintSize(scale: 1) == SceneLineBand.hintSize, "\(canvas) \(size): 12 pt on the smallest iPhone too")
            #expect(band.hintSize(scale: 3) * SceneLineBand.inkHeight <= band.hintHeight + 1e-9, "\(canvas) \(size)")
        }
    }

    // MARK: - The places over a picture

    @Test("A finger's place over him is his column, wide and tall enough, whole inside the picture, under the line and down to his feet")
    func hisColumn() throws {
        for (canvas, size) in Self.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                for step in 0...20 {
                    let u = Double(step) / 20
                    let parameters = SceneLinePlacesTests.picture(slope: slope, position: u)
                    let places = try #require(SceneLinePlaces(parameters: parameters, canvas: canvas, size: size))
                    let seen = "\(canvas) \(size) \(slope) u = \(u)"
                    let foot: CGPoint = layout.groundPoint(at: u)
                    #expect(places.figure.width >= 64 && places.figure.height >= 44, "\(seen): \(places.figure)")
                    #expect(places.figure.minX >= 0 && places.figure.maxX <= size.width && places.figure.maxY <= size.height, "\(seen)")
                    #expect(abs(places.figure.minY - band.bottom) < 1e-9, "\(seen)")
                    #expect(places.figure.contains(CGPoint(x: foot.x, y: foot.y)), "\(seen): his feet at \(foot)")
                    let hair: CGFloat = foot.y - layout.figureHeight * CGFloat(SceneLayoutMetrics.figureHeadroom)
                    #expect(places.figure.contains(CGPoint(x: foot.x, y: hair + 1)), "\(seen): his hair")
                }
            }
        }
        for canvas in [SceneCanvas.accessoryRectangular, .accessoryCircular, .appScreen] {
            let parameters = SceneLinePlacesTests.picture(slope: .steady, position: 0)
            #expect(SceneLinePlaces(parameters: parameters, canvas: canvas, size: canvas.referenceSize) == nil)
        }
    }

    @Test("The small widget's second line is there where its room is free, and gone where his head stands in it")
    func theSecondLine() throws {
        for (canvas, size) in Self.sizes where canvas == .systemSmall {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            let room: CGRect = SceneLinePlaces.under(band)
            #expect(room.minY == band.bottom && room.minX == band.inset && room.maxX < size.width)
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                for weather in [Weather.clear, .cloudy, .rain, nil] {
                    for step in 0...20 {
                        let u = Double(step) / 20
                        let parameters = SceneLinePlacesTests.picture(slope: slope, position: u, weather: weather)
                        let places = try #require(SceneLinePlaces(parameters: parameters, canvas: canvas, size: size))
                        // The sky's piece stands lower, on either side (`SceneSkyClearanceTests`).
                        #expect(!SceneLinePlaces.sky(of: parameters, in: layout).contains { $0.paint.intersects(room) })
                        let isTaken: Bool = SceneFigureRoom(in: layout, at: u, isRunning: false).meets(room)
                        #expect(places.hint == (isTaken ? nil : .under), "\(size) \(slope) \(String(describing: weather)) u = \(u)")
                        #expect(!isTaken || slope == .recover, "\(size) \(slope) u = \(u): only the steepest hill lifts his head into it")
                    }
                }
                // In the morning, at the start of the road, it is there: that is when the widget is new to a person.
                let start = SceneLinePlacesTests.picture(slope: slope, position: 0.1)
                let morning = try #require(SceneLinePlaces(parameters: start, canvas: canvas, size: size))
                #expect(morning.hint == .under, "\(size) \(slope)")
            }
        }
        // Once he has passed the middle the sun is over the hint's end of the picture, and lower than the hint.
        let small = CGSize(width: 170, height: 170)
        for sketch in [SketchFlags(), .emptySky] {
            let evening = SceneLinePlacesTests.picture(slope: .steady, position: 0.9, sketch: sketch)
            #expect(SceneLinePlaces(parameters: evening, canvas: .systemSmall, size: small)?.hint == .under)
        }
    }

    @Test("The medium widget's second line stands at the end of the first, whatever the picture; a touch on the words is one on their strip")
    func besideTheLine() throws {
        for (canvas, size) in Self.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    let parameters = SceneLinePlacesTests.picture(slope: slope, position: Double(step) / 20)
                    let places = try #require(SceneLinePlaces(parameters: parameters, canvas: canvas, size: size))
                    if canvas == .systemMedium { #expect(places.hint == .beside) }
                    let plain: CGRect = places.strip(showsHint: false)
                    #expect(plain.origin == .zero && plain.width == size.width, "\(canvas) \(size)")
                    #expect(abs(plain.height - band.bottom) < 1e-9, "\(canvas) \(size): from the top down to the line's end")
                    let second: CGFloat = places.hint == .under ? band.hintHeight : 0
                    #expect(places.strip(showsHint: true).height == plain.height + second)
                }
            }
        }
    }

    /// How far the piece's paint stays over the ground line, at the narrowest (pt).
    private static func gap(under piece: SkyPiece, over line: [CGPoint]) -> CGFloat {
        let paint: CGRect = piece.paint
        let corner: CGFloat = piece.paintCorner
        var least = CGFloat.infinity
        for step in 0...40 {
            let x: CGFloat = paint.minX + paint.width * CGFloat(step) / 40
            // How far into the round corner this is, and how far the paint comes down there (`SkyPiece.paintCorner`).
            let across: CGFloat = max(abs(x - paint.midX) - (paint.width / 2 - corner), 0)
            let foot: CGFloat = paint.maxY - corner + max(corner * corner - across * across, 0).squareRoot()
            least = min(least, height(of: line, at: x) - foot)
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
