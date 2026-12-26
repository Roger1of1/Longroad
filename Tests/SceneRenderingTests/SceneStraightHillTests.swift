import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The ground as one straight line across the whole picture (25 December 2026, D-UI-26): the line itself in every family, on every
/// slope and size, what stands on it and over it, and that he stands where he stood before it. On the scene Home he has stood lower and
/// taller since the day after (D-UI-30). Foundation only: this file also runs on Linux (`tools/linux-check/Package.swift.linux`).
@Suite("One straight hill")
struct SceneStraightHillTests {

    /// The pictures with a ground the app draws: the widget families at their reference size and at a smaller one, Home's frame and
    /// the onboarding example's, and the scene Home on four screens.
    enum Picture: String, CaseIterable, Sendable {
        case small170, small148, medium364, medium321, rectangular172, rectangular160, home, example, screen402, screen375, screen390
        case screen440

        var canvas: SceneCanvas {
            switch self {
            case .small170, .small148: .systemSmall
            case .medium364, .medium321, .example: .systemMedium
            case .rectangular172, .rectangular160: .accessoryRectangular
            case .home, .screen402, .screen375, .screen390, .screen440: .appScreen
            }
        }

        var size: CGSize {
            switch self {
            case .small170: CGSize(width: 170, height: 170)
            case .small148: CGSize(width: 148, height: 148)
            case .medium364: CGSize(width: 364, height: 170)
            case .medium321: CGSize(width: 321, height: 148)
            case .rectangular172: CGSize(width: 172, height: 76)
            case .rectangular160: CGSize(width: 160, height: 72)
            case .home: CGSize(width: 386, height: 428)
            case .example: CGSize(width: 386, height: 204)
            case .screen402: CGSize(width: 402, height: 874)
            case .screen375: CGSize(width: 375, height: 667)
            case .screen390: CGSize(width: 390, height: 844)
            case .screen440: CGSize(width: 440, height: 956)
            }
        }

        /// The app's two wash frames lay the scene out 22 pt from the top and 16 pt from the other sides (`WashMasks`).
        var insets: SceneLayoutInsets {
            guard self == .home || self == .example else { return .zero }
            let height = Double(size.height), width = Double(size.width)
            return SceneLayoutInsets(top: 22 / height, leading: 16 / width, bottom: 16 / height, trailing: 16 / width)
        }

        var isFullScreen: Bool { rawValue.hasPrefix("screen") }

        func layout(_ slope: SlopeTier) -> PlaceholderLayout {
            PlaceholderLayout(
                size: size, canvas: canvas, slope: slope, insets: insets, composition: isFullScreen ? .fullScreen : .framed,
                screenBottomInset: isFullScreen ? FullScreenLayoutTests.bottomInset(size) : 0
            )
        }

        /// How tall the child stood before the change (pt); on the scene Home, how tall he has stood since 26 December 2026.
        var heightBefore: Double {
            switch self {
            case .small170, .medium364: 61.2
            case .small148, .medium321: 53.28
            case .rectangular172: 45.6
            case .rectangular160: 43.2
            case .home: 146.556
            case .example: 59.76
            case .screen402: 220
            case .screen375: 167.8947
            case .screen390: 212.4485
            case .screen440: 240.6407
            }
        }
    }

    /// Where the road ran and where he stood on it at u = 0 and u = 1 (pt) while the line lay level beside the road, as commit
    /// 42d8f9a7 drew it (this table passed there). The scene Home's four screens are as its composition of 26 December 2026 puts them, by
    /// its copy in `tools/watercolor-art/scene_picture.py`. Without `feet`, he walked the whole road.
    struct Stand: Sendable {
        let picture: Picture
        let slope: SlopeTier
        let start: CGPoint
        let end: CGPoint
        let first: CGPoint
        let last: CGPoint

        init(
            _ picture: Picture, _ slope: SlopeTier, road start: (Double, Double), _ end: (Double, Double),
            feet first: (Double, Double)? = nil, _ last: (Double, Double)? = nil
        ) {
            self.picture = picture
            self.slope = slope
            self.start = CGPoint(x: start.0, y: start.1)
            self.end = CGPoint(x: end.0, y: end.1)
            self.first = first.map { CGPoint(x: $0.0, y: $0.1) } ?? self.start
            self.last = last.map { CGPoint(x: $0.0, y: $0.1) } ?? self.end
        }

        /// Where a point of the road that lay at `point` lies now: there, but on the flat Lock Screen picture, whose hill is drawn at
        /// 0.55 of its angle since the line runs through the whole picture. There its x stays, and its height over the road's low
        /// end is less by the two tangents.
        func now(_ point: CGPoint) -> CGPoint {
            guard picture.canvas == .accessoryRectangular, slope != .steady else { return point }
            let flatter: Double = tan(slope.degrees * 0.55 * .pi / 180) / tan(slope.degrees * .pi / 180)
            let low: CGFloat = max(start.y, end.y)
            return CGPoint(x: point.x, y: low - (low - point.y) * CGFloat(flatter))
        }
    }

    static let before: [Stand] = [
        Stand(.small170, .go, road: (25.5, 132.6154), (122.4, 142.8)),
        Stand(.small170, .steady, road: (25.5, 142.8), (122.4, 142.8)),
        Stand(.small170, .care, road: (25.5, 142.8), (122.4, 123.9645)),
        Stand(.small170, .recover, road: (25.5, 142.8), (122.4, 111.3153)),
        Stand(.small148, .go, road: (22.2, 115.4534), (106.56, 124.32)),
        Stand(.small148, .steady, road: (22.2, 124.32), (106.56, 124.32)),
        Stand(.small148, .care, road: (22.2, 124.32), (106.56, 107.9221)),
        Stand(.small148, .recover, road: (22.2, 124.32), (106.56, 96.9098)),
        Stand(.medium364, .go, road: (29.12, 115.2543), (291.2, 142.8)),
        Stand(.medium364, .steady, road: (29.12, 142.8), (291.2, 142.8)),
        Stand(.medium364, .care, road: (29.12, 142.8), (191.441, 111.248)),
        Stand(.medium364, .recover, road: (29.12, 142.8), (126.2271, 111.248)),
        Stand(.medium321, .go, road: (25.68, 100.0283), (256.8, 124.32)),
        Stand(.medium321, .steady, road: (25.68, 124.32), (256.8, 124.32)),
        Stand(.medium321, .care, road: (25.68, 124.32), (166.9947, 96.8512)),
        Stand(.medium321, .recover, road: (25.68, 124.32), (110.2203, 96.8512)),
        Stand(.rectangular172, .go, road: (19, 61.864), (81.1859, 68.4)),
        Stand(.rectangular172, .steady, road: (19, 68.4), (127.28, 68.4)),
        Stand(.rectangular172, .care, road: (19, 68.4), (52.6248, 61.864)),
        Stand(.rectangular172, .recover, road: (19, 68.4), (39.1157, 61.864)),
        Stand(.rectangular160, .go, road: (18, 58.608), (76.9129, 64.8)),
        Stand(.rectangular160, .steady, road: (18, 64.8), (118.4, 64.8)),
        Stand(.rectangular160, .care, road: (18, 64.8), (49.8551, 58.608)),
        Stand(.rectangular160, .recover, road: (18, 64.8), (37.057, 58.608)),
        Stand(.home, .go, road: (110.518, 324.4616), (275.482, 341.8)),
        Stand(.home, .steady, road: (110.518, 341.8), (275.482, 341.8)),
        Stand(.home, .care, road: (110.518, 341.8), (275.482, 309.7342)),
        Stand(.home, .recover, road: (110.518, 341.8), (275.482, 288.1999)),
        Stand(.example, .go, road: (44.32, 134.651), (299.2, 161.44)),
        Stand(.example, .steady, road: (44.32, 161.44), (299.2, 161.44)),
        Stand(.example, .care, road: (44.32, 161.44), (202.8217, 130.6304)),
        Stand(.example, .recover, road: (44.32, 161.44), (139.1422, 130.6304)),
        Stand(.screen402, .go, road: (86, 644.436), (316, 668.61), feet: (119.4, 647.9465), (249.6, 661.6311)),
        Stand(.screen402, .steady, road: (86, 668.61), (316, 668.61), feet: (119.4, 668.61), (249.6, 668.61)),
        Stand(.screen402, .care, road: (86, 668.61), (316, 623.9025), feet: (119.4, 662.1177), (249.6, 636.8094)),
        Stand(.screen402, .recover, road: (86, 668.61), (316, 593.8785), feet: (119.4, 657.7577), (249.6, 615.4531)),
        Stand(.screen375, .go, road: (80.2239, 467.4497), (294.7761, 490), feet: (94.9105, 468.9933), (254.9053, 485.8094)),
        Stand(.screen375, .steady, road: (80.2239, 490), (294.7761, 490), feet: (94.9105, 490), (254.9053, 490)),
        Stand(.screen375, .care, road: (80.2239, 490), (294.7761, 448.2953), feet: (94.9105, 487.1452), (254.9053, 456.0454)),
        Stand(.screen375, .recover, road: (80.2239, 490), (223.0495, 443.5932), feet: (94.9105, 485.228), (223.0495, 443.5932)),
        Stand(.screen390, .go, road: (83.4328, 615.5476), (306.5672, 639), feet: (115.8508, 618.9549), (242.2819, 632.2433)),
        Stand(.screen390, .steady, road: (83.4328, 639), (306.5672, 639), feet: (115.8508, 639), (242.2819, 639)),
        Stand(.screen390, .care, road: (83.4328, 639), (306.5672, 595.6271), feet: (115.8508, 632.6986), (242.2819, 608.1229)),
        Stand(.screen390, .recover, road: (83.4328, 639), (306.5672, 566.4993), feet: (115.8508, 628.4668), (242.2819, 587.3868)),
        Stand(.screen440, .go, road: (94.1294, 704.8809), (345.8706, 731.34), feet: (129.1011, 708.5566), (274.8027, 723.8705)),
        Stand(.screen440, .steady, road: (94.1294, 731.34), (345.8706, 731.34), feet: (129.1011, 731.34), (274.8027, 731.34)),
        Stand(.screen440, .care, road: (94.1294, 731.34), (345.8706, 682.4064), feet: (129.1011, 724.5422), (274.8027, 696.2207)),
        Stand(.screen440, .recover, road: (94.1294, 731.34), (345.8706, 649.5443), feet: (129.1011, 719.977), (274.8027, 672.6357)),
    ]

    @Test("He stands where he stood: the road's two ends, his place on it, his size and the bend of his ground are what they were, in every picture and on every slope; on the flat Lock Screen picture only his height on its flatter hill is new, 3 pt at the most")
    func heStandsWhereHeStood() {
        #expect(Self.before.count == Picture.allCases.count * SlopeTier.allCases.count)
        for stand in Self.before {
            let seen = "\(stand.picture) \(stand.slope)"
            let layout = stand.picture.layout(stand.slope)
            let start: CGPoint = stand.now(stand.start)
            let end: CGPoint = stand.now(stand.end)
            #expect(isApproximatelyEqual(layout.groundStart, start, tolerance: 0.001), "\(seen): the road starts at \(layout.groundStart)")
            #expect(isApproximatelyEqual(layout.groundEnd, end, tolerance: 0.001), "\(seen): the road ends at \(layout.groundEnd)")
            for step in 0...4 {
                let u = Double(step) / 4
                let share = CGFloat(u)
                let was = CGPoint(
                    x: stand.first.x + (stand.last.x - stand.first.x) * share, y: stand.first.y + (stand.last.y - stand.first.y) * share
                )
                let foot: CGPoint = layout.groundPoint(at: u)
                #expect(isApproximatelyEqual(foot, stand.now(was), tolerance: 0.001), "\(seen) u = \(u): he stands at \(foot), he stood at \(was)")
                #expect(foot.y - was.y > -0.001 && foot.y - was.y < 3.1, "\(seen) u = \(u)")
                let frame: CGRect = layout.figureFrame(at: u)
                #expect(isApproximatelyEqual(CGPoint(x: frame.midX, y: frame.maxY), foot, tolerance: 1e-9), "\(seen) u = \(u)")
            }
            #expect(isApproximatelyEqual(Double(layout.figureHeight), stand.picture.heightBefore, tolerance: 0.001), "\(seen)")
            let gradient: CGFloat = (end.y - start.y) / (end.x - start.x)
            #expect(isApproximatelyEqual(Double(layout.figureShear), Double(gradient), tolerance: 1e-5), "\(seen): \(layout.figureShear)")
        }
    }

    // MARK: - The line

    /// A picture to hold the line in: its name, its layout and the middle of the rect the scene is laid out in.
    struct Laid {
        let name: String
        let slope: SlopeTier
        let layout: PlaceholderLayout
        let middle: CGFloat
    }

    /// Every picture above and every size of the three widgets with a ground, on every slope.
    static let laid: [Laid] = {
        var all: [Laid] = []
        for slope in SlopeTier.allCases {
            for picture in Picture.allCases {
                let middle: CGFloat = picture.insets.frame(in: picture.size).midX
                all.append(Laid(name: "\(picture) \(slope)", slope: slope, layout: picture.layout(slope), middle: middle))
            }
            let rectangular: [(canvas: SceneCanvas, size: CGSize)] = [
                (.accessoryRectangular, CGSize(width: 157, height: 72)), (.accessoryRectangular, CGSize(width: 170, height: 76)),
            ]
            for (canvas, size) in SceneLineBandTests.sizes + rectangular {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                all.append(Laid(name: "\(canvas) \(Int(size.width)) \(slope)", slope: slope, layout: layout, middle: size.width / 2))
            }
        }
        return all
    }()

    /// How far `point` lies over the line through the two ends of the drawn line, at right angles to it (pt).
    private static func distance(from point: CGPoint, to line: [CGPoint]) -> CGFloat {
        guard let a = line.first, let b = line.last else { return 0 }
        let run: CGFloat = b.x - a.x
        let fall: CGFloat = b.y - a.y
        return ((a.y - point.y) * run + fall * (point.x - a.x)) / hypot(run, fall)
    }

    @Test("One straight line: its two ends on the picture's left and right edge and no other point, inside the picture, the road on it, at the tier's own angle (0.55 of it on the flat Lock Screen picture), in every family, on every slope and size")
    func oneStraightLine() {
        for laid in Self.laid {
            let layout = laid.layout
            let line: [CGPoint] = layout.groundPolyline
            #expect(line.count == 2 && line.first?.x == 0 && line.last?.x == layout.size.width, "\(laid.name): \(line)")
            #expect(line.allSatisfy { $0.y > 0 && $0.y < layout.size.height }, "\(laid.name): \(line)")
            guard let left = line.first, let right = line.last else { continue }
            let degrees: Double = Double(atan2(left.y - right.y, right.x - left.x)) * 180 / .pi
            let drawn: Double = laid.slope.degrees * (layout.canvas == .accessoryRectangular ? 0.55 : 1)
            #expect(isApproximatelyEqual(degrees, drawn, tolerance: 1e-9), "\(laid.name): \(degrees) degrees")
            var road: [CGPoint] = [layout.groundStart, layout.groundEnd]
            for step in 0...10 { road.append(layout.groundPoint(at: Double(step) / 10)) }
            for point in road {
                #expect(abs(Self.distance(from: point, to: line)) < 1e-9, "\(laid.name): \(point) is off the line")
                #expect(isApproximatelyEqual(Double(layout.groundY(at: point.x)), Double(point.y), tolerance: 1e-9), "\(laid.name)")
            }
            #expect(layout.groundLowY == max(left.y, right.y), "\(laid.name)")
        }
    }

    @Test("The bend that stands the drawn widget's figure on the slope is the line's own gradient: minus the tangent of its angle, none on level ground or without a ground")
    func shear() {
        for laid in Self.laid {
            let layout = laid.layout
            let gradient: CGFloat = (layout.groundEnd.y - layout.groundStart.y) / (layout.groundEnd.x - layout.groundStart.x)
            #expect(abs(layout.figureShear - gradient) < 1e-9, "\(laid.name)")
            #expect(abs(Double(layout.figureShear) + tan(layout.slopeRadians)) < 1e-9, "\(laid.name)")
            // y runs down: an uphill rises to the right (the gradient is negative), a downhill falls.
            switch laid.slope {
            case .go: #expect(layout.figureShear > 0, "\(laid.name)")
            case .steady: #expect(layout.figureShear == 0, "\(laid.name)")
            case .care, .recover: #expect(layout.figureShear < 0, "\(laid.name)")
            }
        }
        // The circular family draws only the figure and the weather.
        let circular = PlaceholderLayout(size: CGSize(width: 76, height: 76), canvas: .accessoryCircular, slope: .recover)
        #expect(circular.figureShear == 0)
    }

    // MARK: - What stands over it

    @Test("The sky's piece keeps clear of the line on both sides of every picture: half the sun's sheet and 4 pt, at right angles. Where it has to move it moves just that far, toward the middle and never past it")
    func theSkyKeepsClear() {
        var moved: [String] = []
        for laid in Self.laid {
            let layout = laid.layout
            let clearance: CGFloat = 0.95 * layout.weatherSize + 4
            for side in [CGFloat(1), -1] {
                let place: WeatherPlace = layout.weatherPlace(side: side)
                let own: CGFloat = side > 0 ? layout.weatherCenter.x : 2 * laid.middle - layout.weatherCenter.x
                let gap: CGFloat = Self.distance(from: place.center, to: layout.groundPolyline)
                #expect(place.side == side && place.center.y == layout.weatherCenter.y, "\(laid.name) side \(side)")
                #expect(gap >= clearance - 1e-9, "\(laid.name) side \(side): \(gap) pt from the line, \(clearance) wanted")
                #expect((place.center.x - laid.middle) * side > 0, "\(laid.name) side \(side): \(place.center) is past the middle")
                guard abs(place.center.x - own) > 1e-9 else { continue }
                #expect(gap <= clearance + 1e-9, "\(laid.name) side \(side): moved further than it must, \(gap) pt")
                #expect(side > 0 && place.center.x < own, "\(laid.name) side \(side): from \(own) to \(place.center.x)")
                // Nearer the middle it still keeps clear of him: at the end of his road his furthest reach ahead ends before its paint.
                let reach: CGFloat = CGFloat(SceneLayoutMetrics.FullScreen.reachAhead) * layout.figureHeight
                // Of every sky's pieces, the one that reaches furthest toward him (a cloud is wider than the sun's light, D-UI-32).
                let pieces: [SkyPiece] = Weather.allCases.flatMap { WatercolorSky.pieces($0, in: layout, at: place) }
                let paint: CGFloat = place.center.x - pieces.map(\.paint.minX).min()!
                let between: CGFloat = place.center.x - paint - (layout.groundPoint(at: 1).x + reach)
                #expect(between > 2, "\(laid.name): \(between) pt between him and the sky's piece")
                moved.append(laid.name)
            }
        }
        // The steepest hill climbs into it on the medium widget, the onboarding example and the flat Lock Screen picture (there a hair
        // on the uphill too); on the small widget and on Home it stands where it stood.
        #expect(moved.allSatisfy { $0.hasSuffix("recover") || $0.hasSuffix("care") }, "\(moved)")
        #expect(!moved.contains { $0.contains("small") || $0.contains("Small") || $0.contains("screen") || $0.contains("home") }, "\(moved)")
        #expect(moved.contains("medium364 recover") && moved.contains("example recover") && moved.contains("rectangular172 recover"), "\(moved)")
    }

    @Test("The line passes under the Home Screen widgets' words: it leaves the picture's edge under their band, and where the words end it is 2 pt under them, on the steepest hill of the lowest widget")
    func theWords() throws {
        for (canvas, size) in SceneLineBandTests.sizes {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                let highest: CGFloat = min(layout.groundY(at: 0), layout.groundY(at: size.width))
                #expect(highest >= band.bottom, "\(canvas) \(size) \(slope): the line at \(highest), the words end at \(band.bottom)")
                let words: CGFloat = min(layout.groundY(at: band.inset), layout.groundY(at: size.width - band.inset))
                #expect(words >= band.bottom + 2, "\(canvas) \(size) \(slope): the line at \(words), the words end at \(band.bottom)")
            }
        }
    }

    // MARK: - What lies under it

    /// 34, 33, 33 and 50 pt until 26 December 2026, when he and his road came down into the room of Home's card with the two buttons. The
    /// road's own lower half then lies behind a focus session's card (`SceneNotebookHandle.roadDepth`).
    @Test("On the scene Home the line's lowest point, at the screen's edge on the steepest hill, clears the foot card with a focus session's row in it: 21 pt on 375 x 667, 20 on 390 x 844, 19 on 402 x 874, 36 on 440 x 956")
    func theFootCard() {
        // The session's row on top of the strip whose reach `footTop` counts (Home's row of cells until D-UI-29).
        let row: CGFloat = 52
        let expected: [(Picture, Double)] = [(.screen375, 21), (.screen390, 20), (.screen402, 19.4), (.screen440, 36)]
        for (picture, room) in expected {
            let inset: CGFloat = FullScreenLayoutTests.bottomInset(picture.size)
            let foot: Double = SceneLayoutMetrics.FullScreen.footTop(height: Double(picture.size.height), bottomInset: Double(inset))
            let steepest: CGFloat = picture.layout(.recover).groundLowY
            #expect(isApproximatelyEqual(foot - Double(row) - Double(steepest), room, tolerance: 0.5), "\(picture): the line's low point at \(steepest)")
            for slope in SlopeTier.allCases {
                #expect(picture.layout(slope).groundLowY <= steepest, "\(picture) \(slope)")
            }
        }
    }
}
