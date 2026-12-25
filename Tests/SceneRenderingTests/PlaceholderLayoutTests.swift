import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// 占位几何：坡度按真实屏幕角度、位置沿坡线、投影终点在 û、一切都在画布里。
@Suite("占位几何")
struct PlaceholderLayoutTests {

    private static let slopedCanvases = SceneCanvas.allCases.filter { $0 != .accessoryCircular }

    private static func layout(_ canvas: SceneCanvas, _ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: slope)
    }

    @Test("The road's angle is its tier's own (a road too long for the picture is shortened, not tilted down), 0.55 of it on the flat Lock Screen picture; the four tiers are told apart by 3 degrees and more")
    func slopeAngleIsHonest() {
        for canvas in Self.slopedCanvases {
            // Since the line runs through the whole picture (25 December 2026, D-UI-26) the flat Lock Screen family draws every hill
            // flatter: at its own angle the steepest would climb into the sky's piece.
            let scale: Double = canvas == .accessoryRectangular ? 0.55 : 1
            var angles: [Double] = []
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, slope)
                let dx = layout.groundEnd.x - layout.groundStart.x
                let rise = layout.groundStart.y - layout.groundEnd.y
                let degrees = atan2(rise, dx) * 180 / .pi
                #expect(isApproximatelyEqual(degrees, slope.degrees * scale, tolerance: 1e-9), "\(canvas) \(slope)")
                #expect(dx > 0)
                angles.append(degrees)
            }
            #expect(angles.count == SlopeTier.allCases.count)
            for (flatter, steeper) in zip(angles, angles.dropFirst()) {
                #expect(steeper - flatter > 3, "\(canvas): \(flatter) and \(steeper) degrees")
            }
        }
    }

    @Test("位置沿坡线单调，u = 0 / 1 落在坡两端，越界钳住；小人脚踩在坡上")
    func positionFollowsSlope() {
        for canvas in Self.slopedCanvases {
            let layout = Self.layout(canvas, .care)
            #expect(isApproximatelyEqual(layout.groundPoint(at: 0), layout.groundStart, tolerance: 1e-9))
            #expect(isApproximatelyEqual(layout.groundPoint(at: 1), layout.groundEnd, tolerance: 1e-9))
            #expect(layout.groundPoint(at: -0.5) == layout.groundPoint(at: 0))
            #expect(layout.groundPoint(at: 1.5) == layout.groundPoint(at: 1))
            let xs = stride(from: 0.0, through: 1.0, by: 0.1).map { layout.groundPoint(at: $0).x }
            #expect(xs == xs.sorted())
            let frame = layout.figureFrame(at: 0.37)
            let foot = layout.groundPoint(at: 0.37)
            #expect(isApproximatelyEqual(CGPoint(x: frame.midX, y: frame.maxY), foot, tolerance: 1e-9))
        }
    }

    @Test("任何尺寸族、任何坡度，小人与天气在 u 两端都不出画布")
    func everythingFitsTheCanvas() {
        for canvas in SceneCanvas.allCases {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, slope)
                let bounds = CGRect(origin: .zero, size: canvas.referenceSize).insetBy(dx: -0.5, dy: -0.5)
                for u in [0.0, 1.0] {
                    #expect(bounds.contains(layout.figureFrame(at: u)), "\(canvas) \(slope) u=\(u)")
                }
                let half = layout.weatherSize / 2
                let weather = CGRect(x: layout.weatherCenter.x - half, y: layout.weatherCenter.y - half, width: half * 2, height: half * 2)
                #expect(bounds.contains(weather), "\(canvas) 天气")
            }
        }
    }

    @Test("投影虚线从 u 到 û，平行抬离坡线")
    func projectionEndsAtProjectedPosition() {
        let layout = Self.layout(.systemMedium, .recover)
        let segment = layout.projectionSegment(from: 0.3, to: 0.72)
        let lift = CGPoint(x: segment.start.x - layout.groundPoint(at: 0.3).x, y: segment.start.y - layout.groundPoint(at: 0.3).y)
        let end = CGPoint(x: segment.end.x - lift.x, y: segment.end.y - lift.y)
        #expect(isApproximatelyEqual(end, layout.groundPoint(at: 0.72), tolerance: 1e-9))
        #expect(lift.y < 0)
    }

    @Test("计时细线：走得短也有最短长度，走得长就是整段路，终点不越过坡顶")
    func timerTrack() {
        let layout = Self.layout(.systemSmall, .steady)
        let minimum = layout.figureSize * SceneLayoutMetrics.trackMinLengthFraction
        let short = layout.trackSegment(from: 0.4, to: 0.41)
        #expect(isApproximatelyEqual(hypot(short.end.x - short.start.x, short.end.y - short.start.y), minimum, tolerance: 1e-9))

        let long = layout.trackSegment(from: 0.1, to: 0.9)
        let a = layout.groundPoint(at: 0.1)
        let b = layout.groundPoint(at: 0.9)
        #expect(isApproximatelyEqual(hypot(long.end.x - long.start.x, long.end.y - long.start.y), hypot(b.x - a.x, b.y - a.y), tolerance: 1e-9))

        let atTop = layout.trackSegment(from: 1, to: 1)
        #expect(atTop.end.x <= layout.groundEnd.x + layout.figureSize)
        #expect(atTop.start.x < layout.groundEnd.x)
    }

    @Test("Layout insets (D-UI-14 P1): the scene laid out in the inset rect, the canvas and the ground line whole; zero changes nothing")
    func layoutInsets() {
        let size = CGSize(width: 386, height: 428)
        let plain = PlaceholderLayout(size: size, canvas: .appScreen, slope: .steady)
        #expect(PlaceholderLayout(size: size, canvas: .appScreen, slope: .steady, insets: .zero) == plain)

        let insets = SceneLayoutInsets(top: 22.0 / 428, leading: 16.0 / 386, bottom: 16.0 / 428, trailing: 16.0 / 386)
        let layout = PlaceholderLayout(size: size, canvas: .appScreen, slope: .steady, insets: insets)
        let rect = CGRect(x: 16, y: 22, width: 354, height: 390)
        // The same scene as on a 354 x 390 canvas, moved to (16, 22).
        let inner = PlaceholderLayout(size: rect.size, canvas: .appScreen, slope: .steady)
        func moved(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x + rect.minX, y: point.y + rect.minY) }
        #expect(layout.size == size)
        #expect(isApproximatelyEqual(layout.groundStart, moved(inner.groundStart), tolerance: 1e-6))
        #expect(isApproximatelyEqual(layout.groundEnd, moved(inner.groundEnd), tolerance: 1e-6))
        #expect(isApproximatelyEqual(layout.weatherCenter, moved(inner.weatherCenter), tolerance: 1e-6))
        #expect(isApproximatelyEqual(Double(layout.figureSize), Double(inner.figureSize), tolerance: 1e-6))
        #expect(isApproximatelyEqual(Double(layout.figureHeight), Double(inner.figureHeight), tolerance: 1e-6))
        #expect(isApproximatelyEqual(Double(layout.weatherSize), Double(inner.weatherSize), tolerance: 1e-6))
        for u in [0.0, 0.5, 1.0] {
            #expect(rect.insetBy(dx: -1e-6, dy: -1e-6).contains(layout.figureFrame(at: u)), "the figure stays in the inset rect at u = \(u)")
        }
        // The ground line still runs to both edges of the whole canvas (the wash edge cuts its ends).
        #expect(layout.groundPolyline.first?.x == 0 && layout.groundPolyline.last?.x == size.width)
    }

    // MARK: - Picture 2 (10 November 2026)

    /// Home's frame and where the scene is laid out in it (`WashMasks.home` in the app: 386 x 428 pt, 22 pt from the top and
    /// 16 pt from the other sides).
    private static let homeSize = CGSize(width: 386, height: 428)
    private static let homeInsets = SceneLayoutInsets(top: 22.0 / 428, leading: 16.0 / 386, bottom: 16.0 / 428, trailing: 16.0 / 386)

    private static func home(_ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: homeSize, canvas: .appScreen, slope: slope, insets: homeInsets)
    }

    @Test("On Home the figure is the subject: 34 % of the frame's height, its feet a fifth of the way up, the road centred")
    func homeComposition() {
        for slope in SlopeTier.allCases {
            let layout = Self.home(slope)
            let share = Double(layout.figureHeight / Self.homeSize.height)
            #expect(isApproximatelyEqual(share, 0.342, tolerance: 0.002), "\(slope): the figure's share \(share)")
            #expect(isApproximatelyEqual(Double(layout.figureHeight), Double(layout.figureSize) * SceneLayoutMetrics.figureHeight, tolerance: 1e-9))
            // The road's low end is a fifth of the way up the frame (0.82 of the scene's rect): its start on an uphill or level
            // road, its end on Go's downhill. The ground line runs on down from there (since 25 December 2026, D-UI-26).
            let low: CGFloat = max(layout.groundStart.y, layout.groundEnd.y)
            #expect(isApproximatelyEqual(Double(low / Self.homeSize.height), 0.8, tolerance: 0.005), "\(slope)")
            // The road keeps its whole length on every tier (nothing is shortened for the head on Home): the middle 57 % of the
            // scene, so u = 0.5 is the picture's middle.
            #expect(isApproximatelyEqual(Double(layout.groundEnd.x - layout.groundStart.x), 0.466 * 354, tolerance: 1e-6), "\(slope)")
            #expect(isApproximatelyEqual(Double(layout.groundPoint(at: 0.5).x), Double(Self.homeSize.width) / 2, tolerance: 1e-6), "\(slope)")
        }
    }

    @Test("The head's room: at the top of every slope the drawn figure, to the top of its hair, stays under the top margin")
    func headStaysInThePicture() {
        for canvas in Self.slopedCanvases {
            let metrics = SceneLayoutMetrics.metrics(for: canvas)
            for (size, insets) in [(canvas.referenceSize, SceneLayoutInsets.zero), (Self.homeSize, Self.homeInsets)] {
                let rect: CGRect = insets.frame(in: size)
                for slope in SlopeTier.allCases {
                    let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, insets: insets)
                    let reach = layout.figureHeight * CGFloat(SceneLayoutMetrics.figureHeadroom)
                    for u in [0.0, 0.5, 1.0] {
                        let top = layout.groundPoint(at: u).y - reach
                        let margin = rect.minY + rect.height * CGFloat(metrics.topMarginY)
                        // A level road cannot be shortened; every family leaves the room there too.
                        #expect(top >= margin - 1e-6, "\(canvas) \(slope) u = \(u): the hair at \(top), the margin at \(margin)")
                    }
                }
            }
        }
    }

    @Test("The sky's piece keeps to the half the figure is not in: mirrored once the figure has passed the middle")
    func weatherKeepsClearOfTheFigure() {
        for canvas in Self.slopedCanvases {
            for (size, insets) in [(canvas.referenceSize, SceneLayoutInsets.zero), (Self.homeSize, Self.homeInsets)] {
                let rect: CGRect = insets.frame(in: size)
                for slope in SlopeTier.allCases {
                    let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, insets: insets)
                    // Its own place on the right, or a little nearer the middle where the hill climbs into it (since 25 December
                    // 2026, D-UI-26; `SceneStraightHillTests` holds the rule).
                    #expect(layout.weatherPlace(figureAt: 0) == layout.weatherPlace(side: 1), "\(canvas) \(slope)")
                    for step in 0...40 {
                        let u = Double(step) / 40
                        let figure = layout.groundPoint(at: u)
                        let place = layout.weatherPlace(figureAt: u)
                        #expect(place.center.y == layout.weatherCenter.y)
                        if figure.x - rect.midX > 1e-6 {
                            #expect(place.side == -1 && place.center.x < rect.midX, "\(canvas) \(slope) u = \(u)")
                            #expect(isApproximatelyEqual(Double(place.center.x + layout.weatherCenter.x), Double(2 * rect.midX), tolerance: 1e-9))
                        } else {
                            #expect(place.side == 1 && place.center.x > rect.midX, "\(canvas) \(slope) u = \(u)")
                        }
                        // The piece's centre and the figure are never in the same half, so at least the piece's own distance
                        // from the middle lies between them.
                        let apart = abs(place.center.x - figure.x)
                        #expect(apart >= abs(place.center.x - rect.midX) - 1e-6, "\(canvas) \(slope) u = \(u): \(apart) pt apart")
                    }
                }
            }
        }
        // On Home the piece changes side as the figure passes u = 0.5; on the middle itself it has not passed.
        let home = Self.home(.steady)
        #expect(home.weatherPlace(figureAt: 0.5).side == 1)
        #expect(home.weatherPlace(figureAt: 0.51).side == -1)
        // Without a ground (the circular family) the figure does not move and the piece stays.
        let circular = PlaceholderLayout(size: SceneCanvas.accessoryCircular.referenceSize, canvas: .accessoryCircular, slope: .recover)
        #expect(circular.weatherPlace(figureAt: 1) == WeatherPlace(center: circular.weatherCenter, side: 1))
    }

    @Test("Go's downhill (SceneEngine 3.14.0): the road falls to the right, its low end (u = 1) where the level road lies, in every family; the line runs on, down to the picture's right edge")
    func downhill() {
        for canvas in Self.slopedCanvases {
            for (size, insets) in [(canvas.referenceSize, SceneLayoutInsets.zero), (Self.homeSize, Self.homeInsets)] {
                let down = PlaceholderLayout(size: size, canvas: canvas, slope: .go, insets: insets)
                let flat = PlaceholderLayout(size: size, canvas: canvas, slope: .steady, insets: insets)
                let up = PlaceholderLayout(size: size, canvas: canvas, slope: .care, insets: insets)
                // One baseline for every tier: the level road, the uphill road's left end and the downhill road's right end.
                #expect(flat.groundStart.y == flat.groundEnd.y, "\(canvas)")
                #expect(down.groundEnd.y == flat.groundStart.y && up.groundStart.y == flat.groundStart.y, "\(canvas)")
                // The line's own lowest point is at the picture's edge (since 25 December 2026, D-UI-26; until then it lay level
                // past the road's ends): the right edge on a downhill, the left one on an uphill.
                #expect(down.groundLowY == down.groundPolyline.last?.y && up.groundLowY == up.groundPolyline.first?.y, "\(canvas)")
                #expect(down.groundLowY > flat.groundLowY && up.groundLowY > flat.groundLowY, "\(canvas)")
                // It falls from the left to the right, at its angle; u = 0 is the high end.
                #expect(down.groundStart.y < down.groundEnd.y, "\(canvas)")
                let degrees = atan2(Double(down.groundStart.y - down.groundEnd.y), Double(down.groundEnd.x - down.groundStart.x)) * 180 / .pi
                #expect(isApproximatelyEqual(degrees, canvas == .accessoryRectangular ? -3.3 : -6, tolerance: 1e-9), "\(canvas): \(degrees)")
                #expect(isApproximatelyEqual(down.groundPoint(at: 0), down.groundStart, tolerance: 1e-9))
                #expect(isApproximatelyEqual(down.groundPoint(at: 1), down.groundEnd, tolerance: 1e-9))
                // One straight line, edge to edge, over the road's high end on the left and under its low end on the right.
                #expect(down.groundPolyline == [
                    CGPoint(x: 0, y: down.groundY(at: 0)), CGPoint(x: size.width, y: down.groundY(at: size.width)),
                ])
                #expect(down.groundY(at: 0) < down.groundStart.y && down.groundY(at: size.width) > down.groundEnd.y, "\(canvas)")
                // Shortened, if at all, as an uphill of the same size would be: never longer than the level road.
                #expect(down.groundStart.x == flat.groundStart.x && down.groundEnd.x <= flat.groundEnd.x + 1e-9, "\(canvas)")
            }
        }
        // On Home's frame the road keeps its whole length on the downhill too.
        #expect(Self.home(.go).groundEnd.x == Self.home(.steady).groundEnd.x)
    }

    @Test("零尺寸容器不产生 NaN")
    func degenerateSize() {
        let layout = PlaceholderLayout(size: .zero, canvas: .systemSmall, slope: .recover)
        let point = layout.groundPoint(at: 0.5)
        #expect(point.x.isFinite && point.y.isFinite)
        #expect(layout.figureFrame(at: 0.5).width == 0)
    }
}
