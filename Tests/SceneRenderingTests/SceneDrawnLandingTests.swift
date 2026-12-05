import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn widget's landing (2 December 2026, `SceneDrawnLanding`): its timer fonts' frames are drawn on level ground and
/// cannot bend for a slope, so the ground lies level under the figure, easing into the line on each side. Foundation only, so
/// it runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("Drawn widget: the ground lies level under the figure")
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

    @Test("on every slope the landing is level at the figure's ground point, the line as laid out beyond its joins, and x only rises")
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

    @Test("the light picture's ground: the layout's line without a landing, level under the figure at its scale with one")
    func lightGround() {
        let layout: PlaceholderLayout = Self.layout(.care)
        let unit: Double = Double(layout.figureHeight) / 1168
        #expect(layout.groundPolyline(landing: nil, at: 0.5, pointsPerUnit: unit) == layout.groundPolyline)
        let landing = SceneDrawnLanding(behind: 260, ahead: 330)
        #expect(layout.groundPolyline(landing: landing, at: 0.5, pointsPerUnit: .nan) == layout.groundPolyline)
        let line: [CGPoint] = layout.groundPolyline(landing: landing, at: 0.5, pointsPerUnit: unit)
        let point: CGPoint = layout.groundPoint(at: 0.5)
        #expect(abs(Self.height(line, at: point.x - 259 * CGFloat(unit)) - point.y) < 1e-6)
        #expect(abs(Self.height(line, at: point.x + 329 * CGFloat(unit)) - point.y) < 1e-6)
        #expect(abs(Self.height(line, at: point.x + 331 * CGFloat(unit)) - point.y) < 0.05)
    }
}
