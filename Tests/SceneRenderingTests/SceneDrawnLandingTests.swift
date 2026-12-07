import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn widget's ground contact (`SceneDrawnLanding`): its timer fonts' frames are drawn on level ground. From 2 to 4
/// December 2026 the ground lay level under the figure, easing into the line on each side, which on the small widget flattened
/// nearly all of the slope; since 4 December 2026 the figure is bent to the slope (`PlaceholderLayout.figureShear`) and the line
/// runs straight at the road's gradient under it, which changes the line only where the road turns. Foundation only, so it runs
/// on Linux (tools/linux-check/Package.swift.linux).
@Suite("Drawn widget: the figure bent to the slope, the line straight under it")
struct SceneDrawnLandingTests {

    private static func layout(_ slope: SlopeTier, canvas: SceneCanvas = .systemSmall) -> PlaceholderLayout {
        let size = CGSize(width: canvas == .systemMedium ? 364 : 170, height: 170)
        return PlaceholderLayout(size: size, canvas: canvas, slope: slope)
    }

    /// The polyline's height at `x` (linear between its points).
    private static func height(_ line: [CGPoint], at x: CGFloat) -> CGFloat {
        for (a, b) in zip(line, line.dropFirst()) where x >= a.x && x <= b.x {
            return b.x > a.x ? a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x) : b.y
        }
        return x < (line.first?.x ?? 0) ? line.first?.y ?? 0 : line.last?.y ?? 0
    }

    @Test("on every slope a level landing is level at the figure's ground point, the line as laid out beyond its joins, and x only rises")
    func landing() {
        for slope in SlopeTier.allCases {
            for canvas in [SceneCanvas.systemSmall, .systemMedium] {
                let layout: PlaceholderLayout = Self.layout(slope, canvas: canvas)
                let point: CGPoint = layout.groundPoint(at: 0.5)
                let from: CGFloat = point.x - 12
                let to: CGFloat = point.x + 16
                let line: [CGPoint] = layout.groundPolyline(landingAt: point, from: from, to: to, join: 28)
                for x in stride(from: from, through: to, by: 2) {
                    #expect(abs(Self.height(line, at: x) - point.y) < 1e-6, "\(slope) \(canvas) at \(x)")
                }
                for x in [CGFloat(0), from - 29, to + 29, layout.size.width] where x >= 0 && x <= layout.size.width {
                    let original: CGFloat = Self.height(layout.groundPolyline, at: x)
                    #expect(abs(Self.height(line, at: x) - original) < 1e-6, "\(slope) \(canvas) beyond the joins at \(x)")
                }
                #expect(zip(line, line.dropFirst()).allSatisfy { $0.x < $1.x }, "\(slope) \(canvas)")
                #expect(line.first?.x == 0 && line.last?.x == layout.size.width, "\(slope) \(canvas): edge to edge")
            }
        }
    }

    @Test("the joins ease: no corner where the line meets the landing, and on level ground nothing moves")
    func joins() {
        let steep: PlaceholderLayout = Self.layout(.recover)
        let point: CGPoint = steep.groundPoint(at: 0.5)
        let line: [CGPoint] = steep.groundPolyline(landingAt: point, from: point.x - 10, to: point.x + 10, join: 20, step: 0.5)
        // Just off the landing the line is as good as level (a smoothstep starts flat).
        for x in [point.x - 10.5, point.x + 10.5] {
            #expect(abs(Self.height(line, at: x) - point.y) < 0.05, "at \(x)")
        }
        let flat: PlaceholderLayout = Self.layout(.steady)
        let level: [CGPoint] = flat.groundPolyline(landingAt: flat.groundPoint(at: 0.3), from: 40, to: 70, join: 30)
        #expect(level.allSatisfy { abs($0.y - flat.groundStart.y) < 1e-6 })
    }

    @Test("the landings cover where each age's drawings touch level ground: the seated child's hand behind, the older man's stick ahead")
    func spans() {
        let seated: SceneDrawnLanding = SceneDrawnLanding.landing(posture: .resting, age: .child)
        #expect(seated.behind >= 379 && seated.ahead >= 302)
        let oldSeat: SceneDrawnLanding = SceneDrawnLanding.landing(posture: .reading, age: .old)
        #expect(oldSeat.ahead >= 633)
        let oldStand: SceneDrawnLanding = SceneDrawnLanding.landing(posture: .standing, age: .old)
        #expect(oldStand.ahead >= 127)
        let walk: SceneDrawnLanding = SceneDrawnLanding.landing(posture: .walking, age: .middle)
        #expect(walk.behind >= 294 && walk.ahead >= 204)
        // The older man has no run: he walks, on the walk's landing.
        #expect(SceneDrawnLanding.landing(posture: .running, age: .old) == SceneDrawnLanding.landing(posture: .walking, age: .old))
        for posture in Posture.allCases {
            for age in SceneFrameAge.allCases {
                let landing: SceneDrawnLanding = SceneDrawnLanding.landing(posture: posture, age: age)
                #expect(landing.behind + landing.ahead > 0 && landing.behind + landing.ahead < 1200, "\(posture) \(age)")
            }
        }
    }

    @Test("the figure's bend is the road's own gradient: the line's rise over its run, minus the tangent of its angle, none on level ground")
    func shear() {
        for slope in SlopeTier.allCases {
            for canvas in [SceneCanvas.systemSmall, .systemMedium] {
                let layout: PlaceholderLayout = Self.layout(slope, canvas: canvas)
                let run: CGFloat = layout.groundEnd.x - layout.groundStart.x
                #expect(run > 0, "\(slope) \(canvas)")
                let gradient: CGFloat = (layout.groundEnd.y - layout.groundStart.y) / run
                #expect(abs(layout.figureShear - gradient) < 1e-9, "\(slope) \(canvas)")
                #expect(abs(Double(layout.figureShear) + tan(slope.degrees * .pi / 180)) < 1e-9, "\(slope) \(canvas)")
            }
        }
        #expect(Self.layout(.steady).figureShear == 0)
        // y runs down: an uphill rises to the right (the gradient is negative), a downhill falls.
        #expect(Self.layout(.care).figureShear < 0 && Self.layout(.recover).figureShear < Self.layout(.care).figureShear)
        #expect(Self.layout(.go).figureShear > 0)
        // No ground (the circular family draws only the figure and the weather): no bend.
        let circular = PlaceholderLayout(size: CGSize(width: 76, height: 76), canvas: .accessoryCircular, slope: .recover)
        #expect(circular.figureShear == 0)
    }

    @Test("at the road's gradient a landing on the slope's straight part is the line itself; at a turn it carries the slope on under the figure")
    func slopedLanding() {
        for slope in [SlopeTier.go, .care, .recover] {
            for canvas in [SceneCanvas.systemSmall, .systemMedium] {
                let layout: PlaceholderLayout = Self.layout(slope, canvas: canvas)
                let shear: CGFloat = layout.figureShear
                let middle: CGPoint = layout.groundPoint(at: 0.5)
                let straight: [CGPoint] = layout.groundPolyline(
                    landingAt: middle, from: middle.x - 8, to: middle.x + 8, join: 16, slope: shear
                )
                for x in stride(from: CGFloat(0), through: layout.size.width, by: 1) {
                    let laid: CGFloat = Self.height(layout.groundPolyline, at: x)
                    #expect(abs(Self.height(straight, at: x) - laid) < 1e-6, "\(slope) \(canvas) mid-slope at \(x)")
                }
                // Where the road turns (its left end, u = 0): under the figure the straight line at the road's gradient, behind the
                // corner too, and the line as laid out beyond the join.
                let corner: CGPoint = layout.groundPoint(at: 0)
                let turned: [CGPoint] = layout.groundPolyline(
                    landingAt: corner, from: corner.x - 10, to: corner.x + 10, join: 8, slope: shear
                )
                for x in stride(from: corner.x - 10, through: corner.x + 10, by: 1) {
                    let along: CGFloat = corner.y + shear * (x - corner.x)
                    #expect(abs(Self.height(turned, at: x) - along) < 1e-6, "\(slope) \(canvas) at the turn, \(x)")
                }
                let beyond: CGFloat = corner.x - 19
                if beyond >= 0 {
                    #expect(abs(Self.height(turned, at: beyond) - corner.y) < 1e-6, "\(slope) \(canvas) beyond the join")
                }
                #expect(zip(turned, turned.dropFirst()).allSatisfy { $0.x < $1.x }, "\(slope) \(canvas)")
            }
        }
    }

    @Test("the light picture's ground: the layout's line without a landing; with one, the slope whole mid-slope and carried on at a turn")
    func lightGround() {
        let layout: PlaceholderLayout = Self.layout(.care)
        let unit: Double = Double(layout.figureHeight) / 1168
        #expect(layout.groundPolyline(landing: nil, at: 0.5, pointsPerUnit: unit) == layout.groundPolyline)
        let walk: SceneDrawnLanding = SceneDrawnLanding.landing(posture: .walking, age: .middle)
        #expect(layout.groundPolyline(landing: walk, at: 0.5, pointsPerUnit: .nan) == layout.groundPolyline)
        // The walk in the middle of the small widget's uphill: its landing and joins lie on the slope's straight part, so the slope
        // shows whole (Roger, 4 December 2026: "坡度完全没有看到", when the landing lay level).
        let line: [CGPoint] = layout.groundPolyline(landing: walk, at: 0.5, pointsPerUnit: unit)
        for x in stride(from: CGFloat(0), through: layout.size.width, by: 1) {
            #expect(abs(Self.height(line, at: x) - Self.height(layout.groundPolyline, at: x)) < 1e-6, "at \(x)")
        }
        // The seated child at the slope's foot (u = 0): his hand on the ground behind him lies where the slope carried on would
        // be, below the level ground the line laid out there.
        let seated: SceneDrawnLanding = SceneDrawnLanding.landing(posture: .resting, age: .child)
        let foot: CGPoint = layout.groundPoint(at: 0)
        let under: [CGPoint] = layout.groundPolyline(landing: seated, at: 0, pointsPerUnit: unit)
        let hand: CGFloat = foot.x - CGFloat(seated.behind * unit) + 1
        #expect(hand > 0 && hand < layout.groundStart.x)
        #expect(abs(Self.height(under, at: hand) - (foot.y + layout.figureShear * (hand - foot.x))) < 1e-6)
        #expect(Self.height(under, at: hand) > Self.height(layout.groundPolyline, at: hand) + 1)
    }
}
