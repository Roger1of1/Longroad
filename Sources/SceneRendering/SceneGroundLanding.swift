import Foundation

/// The drawn widget's ground under its figure (3 December 2026; Roger, 2 December 2026: "人在坐着和走路的时候跟地面的接触要自然一点",
/// on the four slopes of D-UI-24). The widget draws its figure as drawn: its timer lanes are never transformed or resampled (a
/// transform resamples their binary-alpha tiles, and a late timer then shows the soft-edge flicker the 23 November dither took
/// away). It levels the light picture's ground line under the figure instead: flat from `behind` figure units behind the
/// figure's ground point to `ahead` units ahead (the clip's contacts with the ground plus a margin, measured on its frames by
/// tools/widget-bake/ground_contact.py: the clip's `landing` in drawn-loops.json), then eased back into the slope over `blend`
/// units on each side, the line's angle following a smoothstep from level to the slope's, so it bends without a corner ("cut and
/// fill"). Past the blends the hill keeps its angle, lowered on the climbing side and raised on the other: it loses some of its
/// rise, never its angle. Level ground and a picture without ground keep their line as it is.
public struct SceneGroundLanding: Sendable, Equatable {
    public let behind: Double
    public let ahead: Double
    public let blend: Double

    /// The landing, or nil when a width is not a finite number or is negative, or the blend is not wider than 0.
    public init?(behind: Double, ahead: Double, blend: Double) {
        guard [behind, ahead, blend].allSatisfy(\.isFinite), behind >= 0, ahead >= 0, blend > 0 else { return nil }
        self.behind = behind
        self.ahead = ahead
        self.blend = blend
    }

    /// Steps of the blend's integral (the rise is tabulated at this many points and read between them).
    static let steps: Int = 128

    /// How far the ground has risen (points, + up on an uphill) `distance` points past the end of the flat part, with a blend of
    /// `blend` points and the slope's tangent `tangent`: 0 on the flat part; over the blend, blend × ∫₀^{d/blend} tan(θ s(u)) du,
    /// s the smoothstep; past it, the blend's rise and the slope's. `table` is the blend's rise at `steps` + 1 even points.
    static func rise(_ distance: Double, blend: Double, tangent: Double, table: [Double]) -> Double {
        guard distance > 0 else { return 0 }
        guard distance < blend else { return (table.last ?? 0) + tangent * (distance - blend) }
        let position: Double = distance / blend * Double(steps)
        let index: Int = min(Int(position), steps - 1)
        let fraction: Double = position - Double(index)
        return table[index] + (table[index + 1] - table[index]) * fraction
    }

    /// The blend's rise at `steps` + 1 even points from its start to its end (points), by the trapezoid rule.
    static func riseTable(blend: Double, radians: Double) -> [Double] {
        var table: [Double] = [0]
        table.reserveCapacity(steps + 1)
        let du: Double = 1 / Double(steps)
        var previous: Double = 0
        for step in 1...steps {
            let u: Double = Double(step) * du
            let eased: Double = u * u * (3 - 2 * u)
            let slope: Double = tan(radians * eased)
            table.append(table[step - 1] + 0.5 * (previous + slope) * du * blend)
            previous = slope
        }
        return table
    }

    /// The ground line of `layout` with the landing under a figure whose ground point is `ground` (points), drawn at
    /// `pointsPerUnit`: over the road, sampled every point where it bends; the two plateaus at the height its ends now have.
    /// The layout's own line where it is level or has no ground, or a number is not finite.
    func polyline(_ layout: PlaceholderLayout, ground: CGPoint, pointsPerUnit: Double) -> [CGPoint] {
        let radians: Double = layout.slopeRadians
        let start: Double = Double(layout.groundStart.x)
        let end: Double = Double(layout.groundEnd.x)
        let gx: Double = Double(ground.x)
        let gy: Double = Double(ground.y)
        guard layout.showsGround, radians != 0, radians.isFinite, pointsPerUnit.isFinite, pointsPerUnit > 0, gx.isFinite, gy.isFinite,
              end > start
        else { return layout.groundPolyline }
        let flatBehind: Double = gx - behind * pointsPerUnit
        let flatAhead: Double = gx + ahead * pointsPerUnit
        let width: Double = blend * pointsPerUnit
        let tangent: Double = tan(radians)
        let table: [Double] = Self.riseTable(blend: width, radians: radians)
        func y(_ x: Double) -> Double {
            gy - Self.rise(x - flatAhead, blend: width, tangent: tangent, table: table)
                + Self.rise(flatBehind - x, blend: width, tangent: tangent, table: table)
        }
        // The road's x where the line bends or ends: its two ends, the flat part's, the blends' (every point between).
        var xs: [Double] = [start, end, flatBehind, flatAhead, flatBehind - width, flatAhead + width]
        for edge in [flatBehind - width, flatAhead] {
            var x: Double = edge.rounded(.up)
            while x < edge + width {
                xs.append(x)
                x += 1
            }
        }
        let road: [Double] = Array(Set(xs.filter { $0 >= start && $0 <= end })).sorted()
        var points: [CGPoint] = [CGPoint(x: 0, y: y(start))]
        points += road.map { CGPoint(x: $0, y: y($0)) }
        points.append(CGPoint(x: Double(layout.size.width), y: y(end)))
        return points
    }
}
