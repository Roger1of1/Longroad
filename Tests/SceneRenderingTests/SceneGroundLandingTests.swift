import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn widget's ground under its figure (3 December 2026; Roger: "人在坐着和走路的时候跟地面的接触要自然一点"): the light picture's
/// ground line levelled under the figure (`SceneGroundLanding`), the figure drawn as it is. Level ground keeps its line; on a
/// slope the line is level under the figure's contacts, bends back into the slope without a corner, and keeps the slope's angle
/// past the blend, losing rise, never angle. Foundation only, so it runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("The drawn widget's ground: levelled under the figure on a slope")
struct SceneGroundLandingTests {

    /// The grown-up's walk's landing in the table (figure units): flat 350 behind and 289.6 ahead, eased back over 208.33.
    private static let walk = SceneGroundLanding(behind: 350, ahead: 289.6, blend: 208.33)!
    /// The small widget's reference scale (points a figure unit).
    private static let pointsPerUnit: Double = 0.0524

    private static func layout(_ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: CGSize(width: 170, height: 170), canvas: .systemSmall, slope: slope)
    }

    /// The line's height at x (points), read along its segments.
    private func height(_ line: [CGPoint], at x: Double) -> Double {
        for (a, b) in zip(line, line.dropFirst()) where Double(a.x) <= x && x <= Double(b.x) {
            let span: Double = Double(b.x - a.x)
            return span > 0 ? Double(a.y) + (x - Double(a.x)) / span * Double(b.y - a.y) : Double(a.y)
        }
        return .nan
    }

    @Test("level ground, and a picture without ground, keep their line as it is")
    func levelGround() {
        let flat = Self.layout(.steady)
        let line = Self.walk.polyline(flat, ground: flat.groundPoint(at: 0.5), pointsPerUnit: Self.pointsPerUnit)
        #expect(line == flat.groundPolyline)
        let circular = PlaceholderLayout(size: CGSize(width: 76, height: 76), canvas: .accessoryCircular, slope: .recover)
        #expect(Self.walk.polyline(circular, ground: .zero, pointsPerUnit: Self.pointsPerUnit) == circular.groundPolyline)
    }

    @Test("on every slope the line is level under the figure's contacts, the figure's ground point on it")
    func levelUnderTheFigure() {
        for tier in [SlopeTier.go, .care, .recover] {
            let layout = Self.layout(tier)
            let ground: CGPoint = layout.groundPoint(at: 0.5)
            let line = Self.walk.polyline(layout, ground: ground, pointsPerUnit: Self.pointsPerUnit)
            let k: Double = Self.pointsPerUnit
            for x in stride(from: Double(ground.x) - 350 * k, through: Double(ground.x) + 289.6 * k, by: 0.5) {
                #expect(abs(height(line, at: x) - Double(ground.y)) < 1e-9, "\(tier) at \(x): \(height(line, at: x))")
            }
        }
    }

    @Test("the line bends back into the slope without a corner, and keeps the slope's angle past the blend")
    func bendsWithoutACorner() throws {
        for tier in [SlopeTier.go, .care, .recover] {
            let layout = Self.layout(tier)
            let ground: CGPoint = layout.groundPoint(at: 0.5)
            let line = Self.walk.polyline(layout, ground: ground, pointsPerUnit: Self.pointsPerUnit)
            let road = line.filter { $0.x >= layout.groundStart.x && $0.x <= layout.groundEnd.x }
            var angles: [Double] = []
            for (a, b) in zip(road, road.dropFirst()) where b.x - a.x > 1e-9 {
                angles.append(atan2(Double(a.y - b.y), Double(b.x - a.x)) * 180 / .pi)
            }
            let turns: [Double] = zip(angles, angles.dropFirst()).map { abs($1 - $0) }
            #expect((turns.max() ?? 0) < 3.5, "\(tier): a turn of \(turns.max() ?? 0)° (the slope is \(tier.degrees)°)")
            // Past the blend ahead the line climbs (or falls) at the slope's own angle.
            let k: Double = Self.pointsPerUnit
            let past: Double = Double(ground.x) + (289.6 + 208.33) * k
            if past + 2 < Double(layout.groundEnd.x) {
                let rise: Double = height(line, at: past) - height(line, at: past + 2)
                #expect(abs(rise / 2 - tan(tier.degrees * .pi / 180)) < 1e-6, "\(tier): \(rise / 2)")
            }
        }
    }

    @Test("the hill keeps its angle and loses rise: its far end lower on an uphill by about tan θ × (the flat ahead + half the blend)")
    func losesRise() throws {
        let layout = Self.layout(.recover)
        let ground: CGPoint = layout.groundPoint(at: 0.2)
        let k: Double = Self.pointsPerUnit
        let line = Self.walk.polyline(layout, ground: ground, pointsPerUnit: k)
        let end: CGPoint = try #require(line.last)
        let lost: Double = Double(end.y - layout.groundEnd.y)
        let expected: Double = tan(18 * .pi / 180) * (289.6 + 208.33 / 2) * k
        #expect(lost > 0, "the far end is lower than the slope's")
        #expect(abs(lost - expected) < 0.05 * expected, "lost \(lost) pt, about \(expected) expected")
        #expect(abs(Double(line[0].y) - height(line, at: Double(layout.groundStart.x))) < 1e-9, "the plateau holds the end's height")
    }

    @Test("a landing must have finite widths, none negative, and a blend")
    func validity() {
        #expect(SceneGroundLanding(behind: -1, ahead: 10, blend: 200) == nil)
        #expect(SceneGroundLanding(behind: 10, ahead: .nan, blend: 200) == nil)
        #expect(SceneGroundLanding(behind: 10, ahead: 10, blend: 0) == nil)
        #expect(SceneGroundLanding(behind: 0, ahead: 0, blend: 1) != nil)
    }
}
