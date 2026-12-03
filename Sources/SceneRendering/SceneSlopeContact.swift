import Foundation

// The drawn figure on sloped ground (3 December 2026). Roger, 2 December 2026: "人在坐着和走路的时候跟地面的接触要自然一点" (when the
// figure sits and walks, its contact with the ground must look natural), on the four slopes of D-UI-24. The drawn frames stand on
// level ground; placed with their origin on the slope, one foot sank and the other floated, and a seat's bottom and feet did not
// follow the hill. The scene Home now bends each frame's low body to the slope with the Metal function `standOnSlope`
// (App/Home/Scene/StandOnSlope.metal) as a SwiftUI distortion (`SceneStandOnSlope`); the widget levels the ground under its figure
// instead (`SceneGroundLanding`). This file is the pure part of the app's: a clip's contact with the ground as the packer measured
// it on its frames (tools/drawn-home/pack.py by the rules of tools/widget-bake/ground_contact.py, each clip's "ground" in
// drawn-home.json), and the function's arguments for a slope, a scale and a place.

/// How a drawn clip stands on a slope (`SceneFrameTable.Clip.ground`), in figure units from its origin (x ahead, heights over the
/// drawn ground): the low body is sheared so that what lies low follows the slope, by a weight w that is 0 at `rampTop` and 1 at
/// `rampBottom` and below (a smoothstep, or linear), and for a seat also 1 over its legs (`Legs`); the shear is zero on the
/// vertical through the anchor (`anchorX`: the origin, or a seat's contact), so the head and the torso stay as drawn. A walk or
/// run of the child and the grown-up also leans into the climb, `leanPerDegree` degrees a degree of slope. `padding` and
/// `maxSampleOffset` say how far the slopes of `slopes` move paint out of the frame's box and how far a pixel moves at most.
public struct SceneSlopeContact: Sendable, Equatable {
    /// A seat's legs, sheared whole: w rises from 0 at `x0` to 1 at `x1` (from the anchor, a smoothstep), and from 0 at the
    /// height `top` to 1 at `bottom` and below; the larger of it and the ramp's w counts.
    public struct Legs: Sendable, Equatable {
        public let x0: Double
        public let x1: Double
        public let top: Double
        public let bottom: Double

        public init(x0: Double, x1: Double, top: Double, bottom: Double) {
            self.x0 = x0
            self.x1 = x1
            self.top = top
            self.bottom = bottom
        }
    }

    /// Room round the frame's box: above, below, behind (the leading side: the figure faces and walks to the right) and ahead.
    public struct Padding: Sendable, Equatable {
        public let top: Double
        public let bottom: Double
        public let behind: Double
        public let ahead: Double

        public init(top: Double, bottom: Double, behind: Double, ahead: Double) {
            self.top = top
            self.bottom = bottom
            self.behind = behind
            self.ahead = ahead
        }

        func scaled(by factor: Double) -> Padding {
            Padding(top: top * factor, bottom: bottom * factor, behind: behind * factor, ahead: ahead * factor)
        }
    }

    public let anchorX: Double
    public let rampTop: Double
    public let rampBottom: Double
    public let rampLinear: Bool
    public let legs: Legs?
    public let leanPerDegree: Double
    public let padding: Padding
    public let maxSampleOffset: Double
    /// The slopes (degrees, + rising to the right) the padding and the largest offset were measured over.
    public let slopes: ClosedRange<Double>

    /// The parameters, or nil when one is not a finite number, the ramp does not fall from its top to its bottom, a seat's box
    /// is empty, the room is negative or the slopes' range is reversed.
    public init?(
        anchorX: Double, rampTop: Double, rampBottom: Double, rampLinear: Bool, legs: Legs?, leanPerDegree: Double,
        padding: Padding, maxSampleOffset: Double, slopes: (Double, Double)
    ) {
        let numbers: [Double] = [anchorX, rampTop, rampBottom, leanPerDegree, padding.top, padding.bottom, padding.behind,
                                 padding.ahead, maxSampleOffset, slopes.0, slopes.1]
            + (legs.map { [$0.x0, $0.x1, $0.top, $0.bottom] } ?? [])
        guard numbers.allSatisfy(\.isFinite), rampTop > rampBottom, rampBottom >= 0, slopes.0 <= slopes.1,
              [padding.top, padding.bottom, padding.behind, padding.ahead, maxSampleOffset].allSatisfy({ $0 >= 0 })
        else { return nil }
        if let legs, !(legs.x1 > legs.x0 && legs.top > legs.bottom) { return nil }
        self.anchorX = anchorX
        self.rampTop = rampTop
        self.rampBottom = rampBottom
        self.rampLinear = rampLinear
        self.legs = legs
        self.leanPerDegree = leanPerDegree
        self.padding = padding
        self.maxSampleOffset = maxSampleOffset
        self.slopes = slopes.0...slopes.1
    }

    /// The Metal function's arguments for one frame and what its view needs, in the view's points (y down).
    public struct Arguments: Sendable, Equatable {
        /// Where the shear is zero, in the padded view (the frame's box grown by `padding`).
        public let anchor: CGPoint
        /// The shear's tangent: tan((1 + lean a degree) × slope).
        public let tanSlope: Double
        /// The lean into the climb (radians).
        public let lean: Double
        /// Where the slope ends behind and ahead of the anchor, in the drawing's x before the lean (points): past them the
        /// ground is level (the ground line's plateaus), and the soles stay on it.
        public let slopeBehind: Double
        public let slopeAhead: Double
        /// w's heights over the drawn ground (points): 0 at `rampTop`, 1 at `rampBottom` and below.
        public let rampTop: Double
        public let rampBottom: Double
        public let rampLinear: Bool
        /// A seat's legs (points: x from the anchor, heights over the drawn ground).
        public let legs: Legs?
        /// How far the view moves down (points, + down): a seat's contact onto the ground line.
        public let move: Double
        /// The room the view is padded by (points) so that no moved paint is cut at the box's edge.
        public let padding: Padding
        /// The largest distance (points) between a pixel and the point of the drawing it shows.
        public let maxSampleOffset: Double
    }

    /// A slope's end that is not there (the drawing's x, points either way).
    static let noEnd: Double = 1.0e6

    /// The arguments for a frame drawn at `pointsPerUnit`, its origin pixel `origin` points from its box's top-left corner,
    /// standing on ground of `slopeDegrees` (+ rising to the right) whose slope ends `ends` points behind and ahead of the
    /// figure's ground point (the ground line's corners; nil, no end). Nil on level ground, where the frame is drawn as it is,
    /// pixel for pixel, and for a scale or slope that is not a finite number.
    ///
    /// A slope steeper than the measured `slopes` moves paint further, so the padding and the offset grow with the slope's
    /// tangent there.
    public func arguments(slopeDegrees: Double, pointsPerUnit: Double, origin: CGPoint, ends: ClosedRange<Double>?) -> Arguments? {
        guard slopeDegrees.isFinite, slopeDegrees != 0, pointsPerUnit.isFinite, pointsPerUnit > 0,
              Double(origin.x).isFinite, Double(origin.y).isFinite
        else { return nil }
        let k: Double = pointsPerUnit
        let radians: Double = slopeDegrees * .pi / 180
        let lean: Double = leanPerDegree * radians
        let tanSlope: Double = tan((1 + leanPerDegree) * radians)
        let anchorPoints: Double = anchorX * k
        // A sole at x from the anchor (before the lean) is drawn (cos λ + t sin λ) x ahead of it: the slope's ends in that x.
        let reach: Double = cos(lean) + tanSlope * sin(lean)
        var behind: Double = -Self.noEnd
        var ahead: Double = Self.noEnd
        var moveX: Double = anchorPoints
        if let ends, reach > 0 {
            behind = (ends.lowerBound - anchorPoints) / reach
            ahead = (ends.upperBound - anchorPoints) / reach
            moveX = min(max(anchorPoints, ends.lowerBound), ends.upperBound)
        }
        let room: Double = Self.growth(slopeDegrees: slopeDegrees, measured: slopes)
        let pad: Padding = padding.scaled(by: k * room)
        return Arguments(
            anchor: CGPoint(x: pad.behind + Double(origin.x) + anchorPoints, y: pad.top + Double(origin.y)),
            tanSlope: tanSlope, lean: lean, slopeBehind: behind, slopeAhead: ahead,
            rampTop: rampTop * k, rampBottom: rampBottom * k, rampLinear: rampLinear,
            legs: legs.map { Legs(x0: $0.x0 * k, x1: $0.x1 * k, top: $0.top * k, bottom: $0.bottom * k) },
            move: -tan(radians) * moveX, padding: pad, maxSampleOffset: maxSampleOffset * k * room
        )
    }

    /// How much more room than measured a slope needs: 1 inside the measured range; past it, the slope's tangent over the
    /// tangent of the range's end on that side (the moves grow with it); twice the room where the range has no slope on that
    /// side to scale from.
    static func growth(slopeDegrees: Double, measured: ClosedRange<Double>) -> Double {
        if measured.contains(slopeDegrees) { return 1 }
        let end: Double = slopeDegrees < 0 ? measured.lowerBound : measured.upperBound
        guard end != 0, (end < 0) == (slopeDegrees < 0) else { return 2 }
        return max(1, abs(tan(slopeDegrees * .pi / 180)) / abs(tan(end * .pi / 180)))
    }
}

extension SceneSlopeContact {
    /// The table's "ground" for a clip (tools/drawn-home/pack.py), as decoded.
    struct Raw: Decodable {
        struct Room: Decodable {
            let top: Double
            let bottom: Double
            let behind: Double
            let ahead: Double
        }

        let anchorX: Double
        let ramp: [Double]
        let rampLinear: Bool
        let legs: [Double]?
        let leanPerDegree: Double
        let padding: Room
        let maxSampleOffset: Double
        let slopes: [Double]

        /// The parameters, or nil when the shapes or the numbers are not ones `SceneSlopeContact` takes.
        var contact: SceneSlopeContact? {
            guard ramp.count == 2, slopes.count == 2 else { return nil }
            var box: Legs?
            if let legs {
                guard legs.count == 4 else { return nil }
                box = Legs(x0: legs[0], x1: legs[1], top: legs[2], bottom: legs[3])
            }
            return SceneSlopeContact(
                anchorX: anchorX, rampTop: ramp[0], rampBottom: ramp[1], rampLinear: rampLinear, legs: box,
                leanPerDegree: leanPerDegree,
                padding: Padding(top: padding.top, bottom: padding.bottom, behind: padding.behind, ahead: padding.ahead),
                maxSampleOffset: maxSampleOffset, slopes: (slopes[0], slopes[1])
            )
        }
    }
}
