import FigureRig
import Foundation
import SceneEngine

/// The pool of darker ground pigment under the figure (picture 2, 10 November 2026): what sets the figure on the hill instead
/// of in front of it. The renderer draws one sprite for it, made from the hill wash's own pixels
/// (`watercolor-shadow`, tools/watercolor-art/build_scene_art.py), multiplied over the hill under the figure's parts.
///
/// Where the pool lies follows from the pose alone, with no posture and no part named, so a walking, standing, running or
/// seated figure of any body is served by one rule (`cover`, then `pool`):
/// - **Its middle** is the middle of the figure's painted area, each strip counted the more the lower it is
///   (`Rule.centerLowness`): the feet and the legs lead, the head hardly counts. Through a stride the two legs swing against
///   each other, so this middle stays within 0.02 of the height while the planted foot travels 0.4: the pool lies still under
///   a walk and a run, and does not slide back with the planted foot and jump to the next. On a steep hill it follows the
///   legs forward, under a seated figure it lies under the seat and the legs.
/// - **Its length** is one length (`Rule.lengthBase`) through a stand, a walk and a run, and longer only where more ground
///   is in contact than under a stride (`Rule.lengthMargin` longer than the ground in contact: a figure seated on the
///   ground). Contact is read from the pose's lowest point over each point of the ground: full at or under
///   `Rule.contactFull` of the body's height over the ground line through the figure's ground point, none from
///   `Rule.contactNone` up, eased between (a planted shoe's lowest corner lies 0.036 of the height under the line; the walk's
///   swinging shoe passes 0.03 over it, the run's 0.10).
/// - **Its darkness and depth** follow the strongest contact anywhere: whole while anything is planted, and lighter,
///   shallower and smaller as the last foot leaves the ground (a leap keeps only a faint small pool under the figure).
///
/// Every value is continuous in the pose (a strip coming down into the contact band adds nothing at first), so the pool never
/// jumps between frames, and none depends on how a part is cut into strips (the middle, to within the strips' own sizes).
///
/// The light then moves it (`lit(by:)`): away from the sky's piece by day, longer and softer in the twilight's glow, almost
/// gone at night, lighter and without a direction under cloud and rain.
///
/// On the hill it hangs under the line he walks on, where the painted ground begins. The coast's path goes on above that line, so there
/// it lies flat on the path instead, round his shoes (`onPath`, 25 December 2026).
///
/// Pure arithmetic in figure space (the pose's units, PSD pixels; x the way the figure walks, y down), so it is checked off the
/// Mac and `tools/watercolor-art/scene_picture.py` copies it for the review renders, operation for operation
/// (`tools/figure-rig/app-probe/run.sh check` holds the two together): change both together.
struct FigureGroundShadow: Sendable, Equatable {
    /// The pool's middle along the ground, from the figure's ground point (figure units, positive the way the figure walks).
    var center: Double
    /// Its length along the ground (figure units).
    var length: Double
    /// How far it hangs under the ground line at its deepest (figure units).
    var depth: Double
    /// How much of the sprite's pigment shows, 0...1.
    var strength: Double

    /// The rule's numbers, as shares of the body's height where they are lengths. Ruled values, chosen from close-up renders
    /// of the walk, the run, the stand, the ground seat and the slope tiers (docs/research/2026-11-10-picture-v2.md).
    enum Rule {
        /// A point of the pose is in full contact at or under this height over the ground line, in none from `contactNone`
        /// up.
        static let contactFull: Double = -0.010
        static let contactNone: Double = 0.100
        /// The contact is read at steps of this share of the height along the ground (0.6 pt under Home's figure), no further
        /// than `coverMostSteps` of them from the figure's ground point (a strip that reaches further is no part of a figure
        /// and counts for nothing).
        static let coverStep: Double = 1.0 / 256
        static let coverMostSteps: Int = 2048
        /// The pool's middle counts each strip's area by this power of how low it is (1 on the ground, 0 a body's height
        /// over it). 0 would be the whole figure's middle, which on a steep hill lies behind the feet; a high power follows
        /// the planted foot. At 5 the pool holds every planted shoe on all four slopes and moves a third as far as the feet's
        /// own middle.
        static let centerLowness: Int = 5
        /// The pool's length: `lengthBase`, or `lengthMargin` more than the ground in contact where that is longer;
        /// `lengthLifted` of it with nothing on the ground.
        static let lengthBase: Double = 0.44
        static let lengthMargin: Double = 0.16
        static let lengthLifted: Double = 0.7
        /// Seated on the ground, the contact span that the pool must cover (the hips are on the ground when the pelvis or the
        /// torso's contact is at least `seatedContact`), and how far beyond the span the pool reaches when it grows to it.
        static let seatedContact: Double = 0.5
        static let spanContact: Double = 0.25
        static let spanMargin: Double = 0.08
        /// Its depth under the line in full contact; `depthLifted` of it with nothing on the ground.
        static let depth: Double = 0.066
        static let depthLifted: Double = 0.75
        /// Its strength with nothing on the ground, as a share of full contact's.
        static let strengthLifted: Double = 0.45
        /// The sprite's pigment at full strength (the multiply's opacity): a glaze, not a hole.
        static let opacity: Double = 0.9
        /// By day the pool lies this share of its length away from the light.
        static let dayShift: Double = 0.10
        /// At the glow's height the pool is this much longer, all of it away from the light, and this much lighter.
        static let glowStretch: Double = 0.8
        static let glowSoftening: Double = 0.3
        /// What is left of it at night.
        static let nightStrength: Double = 0.25
        /// Under cloud the light is spread: this share of the strength and of the direction. Under rain there is no direction.
        static let cloudyStrength: Double = 0.8
        static let cloudyDirection: Double = 0.5
        static let rainStrength: Double = 0.65
        /// Without a forecast the sky is blank: no direction.
        static let blankStrength: Double = 0.9
        /// Lying on a path (`onPath`): this much longer, because its ends fade away; this share of its length deep, half of it on
        /// either side of the line; and only this share of its way from his ground point, so that it stays under the shoe he stands on
        /// from the heel's touch to the toe's.
        static let pathReach: Double = 1.15
        static let pathDepth: Double = 0.12
        static let pathShift: Double = 0.5
    }

    /// The light the pool is seen in.
    struct Light: Sendable, Equatable {
        /// Which side of the figure the sky's piece is on (`WeatherPlace.side`): 1 ahead (the pool lies behind), −1 behind.
        var side: Double
        /// The time of day's shares (`SceneDaylight.glow`, `.night`).
        var glow: Double
        var night: Double
        /// The sky's weather; nil for a blank sky.
        var weather: Weather?
    }

    /// What a pose puts on the ground (figure units): the length of ground in contact (`weight`: each point of the ground
    /// counted by the contact of the pose's lowest point over it), the middle of the figure's area counted towards the ground
    /// (`center`), and the strongest contact anywhere (0 with nothing near the ground).
    struct Cover: Sendable, Equatable {
        var weight: Double
        var center: Double
        var contact: Double
        /// Seated on the ground (the hips are on it): the span of ground from the hips to the feet that touches it, where the
        /// contact is at least `Rule.spanContact` (both 0 otherwise). The pool covers it (`pool(over:bodyHeight:)`): sat with the
        /// legs out, the feet and the cane's tip by them lie further from the middle than the standing pool reaches.
        var low: Double = 0
        var high: Double = 0
    }

    /// How strongly a point of the pose `height` over the ground line (figure units, negative under it) touches the ground,
    /// for a body `bodyHeight` units tall: 1 to 0, eased.
    static func contact(height: Double, bodyHeight: Double) -> Double {
        guard bodyHeight > 0, height.isFinite else { return 0 }
        let x: Double = (height / bodyHeight - Rule.contactFull) / (Rule.contactNone - Rule.contactFull)
        let t: Double = min(max(x, 0), 1)
        return 1 - t * t * (3 - 2 * t)
    }

    /// Whether a part of the pose touches the ground as the body does: the feet, and the hips, legs and body seated. Not what hangs
    /// from the body or is put down: the grown-up's coat (`skirt`: its hem rests on the ground when she sits, on purpose) and the
    /// older man's cane (`cane`: its tip is planted in the walk, inside the feet's pool anyway, and it lies on the ground beside
    /// him when he sits). A hem is cloth and a cane a thin stick: each would stretch the pool into a second shadow, and the
    /// cane's none at all (the faintest would still be a blob under a line).
    static func bearsOnGround(_ part: PartPose) -> Bool {
        guard let image = part.image else { return true }
        for name in ["skirt", "cane"] where image == name || image.hasPrefix(name + ".") { return false }
        return true
    }

    /// What a pose puts on a slope of `slopeDegrees` (the ground line through the origin, rising the way the figure walks; falling
    /// for a negative angle, a downhill),
    /// for a body `bodyHeight` units tall. Hidden parts count for nothing.
    ///
    /// The pose's lowest point over each point of the ground is read at steps of `Rule.coverStep` of the height, from the
    /// strips' own outlines, so the contact does not change with how a part is cut into strips.
    static func cover(of pose: FigurePose, slopeDegrees: Double, bodyHeight: Double) -> Cover {
        guard bodyHeight > 0, bodyHeight.isFinite else { return Cover(weight: 0, center: 0, contact: 0) }
        let tangent: Double = slopeDegrees.isFinite ? tan(slopeDegrees * .pi / 180) : 0
        let step: Double = bodyHeight * Rule.coverStep
        let top: Double = bodyHeight * Rule.contactNone
        let reach: Double = step * Double(Rule.coverMostSteps)
        // The strips with a corner inside the contact band: their outlines and the steps whose middles they lie over.
        var outlines: [(outline: Outline, first: Int, last: Int)] = []
        var lowest = Double.infinity, firstStep = Int.max, lastStep = Int.min
        var mass = 0.0, massMoment = 0.0
        var hipsLowest = Double.infinity
        for part in pose.parts where !part.isHidden && Self.bearsOnGround(part) {
            let isHips = ["pelvis", "torso"].contains { part.image == $0 || part.image?.hasPrefix($0 + ".") == true }
            if isHips {
                for strip in part.strips { if let outline = Outline(strip, tangent: tangent) { hipsLowest = min(hipsLowest, outline.lowest) } }
            }
            for strip in part.strips {
                guard let outline = Outline(strip, tangent: tangent), outline.minX > -reach, outline.maxX < reach else { continue }
                // The strip's painted area, the heavier the lower its middle is.
                let low: Double = max(1 - max((outline.h.0 + outline.h.1 + outline.h.2 + outline.h.3) / 4, 0) / bodyHeight, 0)
                var heavy: Double = abs(strip.areaScale * (strip.source.width * strip.source.height))
                for _ in 0..<Rule.centerLowness { heavy *= low }
                mass += heavy
                massMoment += heavy * ((outline.x.0 + outline.x.1 + outline.x.2 + outline.x.3) / 4)
                guard outline.lowest < top else { continue }
                lowest = min(lowest, outline.lowest)
                let first = Int((outline.minX / step - 0.5).rounded(.up)), last = Int((outline.maxX / step - 0.5).rounded(.down))
                guard first <= last else { continue }
                firstStep = min(firstStep, first)
                lastStep = max(lastStep, last)
                outlines.append((outline, first, last))
            }
        }
        let center: Double = mass > 0 ? massMoment / mass : 0
        let strongest: Double = contact(height: lowest, bodyHeight: bodyHeight)
        guard firstStep <= lastStep else { return Cover(weight: 0, center: center, contact: strongest) }
        // The lowest height over each step's middle, then its contact.
        var heights = [Double](repeating: .infinity, count: lastStep - firstStep + 1)
        for (outline, first, last) in outlines {
            for index in first...last {
                let height: Double = outline.height(at: (Double(index) + 0.5) * step)
                if height < heights[index - firstStep] { heights[index - firstStep] = height }
            }
        }
        var weight = 0.0
        var low = Double.infinity, high = -Double.infinity
        let seated: Bool = contact(height: hipsLowest, bodyHeight: bodyHeight) >= Rule.seatedContact
        for (index, height) in heights.enumerated() {
            let touching: Double = contact(height: height, bodyHeight: bodyHeight)
            weight += touching * step
            if seated && touching >= Rule.spanContact {
                low = min(low, Double(firstStep + index) * step)
                high = max(high, Double(firstStep + index + 1) * step)
            }
        }
        return Cover(weight: weight, center: center, contact: strongest, low: low.isFinite ? low : 0, high: high.isFinite ? high : 0)
    }

    /// A strip's outline over the ground: its four corners in order round it, each as x along the ground and the height over
    /// the ground line (y is down; the line is at −x·tan).
    private struct Outline {
        var x: (Double, Double, Double, Double)
        var h: (Double, Double, Double, Double)
        var minX: Double
        var maxX: Double
        var lowest: Double

        /// Nil for a strip with a corner that is not finite.
        init?(_ strip: StripPose, tangent: Double) {
            let source: RigRect = strip.source
            let a = strip.transform.apply(x: source.x, y: source.y)
            let b = strip.transform.apply(x: source.x + source.width, y: source.y)
            let c = strip.transform.apply(x: source.x + source.width, y: source.y + source.height)
            let d = strip.transform.apply(x: source.x, y: source.y + source.height)
            guard a.x.isFinite, a.y.isFinite, b.x.isFinite, b.y.isFinite, c.x.isFinite, c.y.isFinite, d.x.isFinite, d.y.isFinite
            else { return nil }
            x = (a.x, b.x, c.x, d.x)
            h = (-a.x * tangent - a.y, -b.x * tangent - b.y, -c.x * tangent - c.y, -d.x * tangent - d.y)
            minX = min(a.x, b.x, c.x, d.x)
            maxX = max(a.x, b.x, c.x, d.x)
            lowest = min(h.0, h.1, h.2, h.3)
        }

        /// The outline's lowest height over `at` (infinite where the strip does not lie over it).
        func height(at position: Double) -> Double {
            min(
                Self.edge(x.0, h.0, x.1, h.1, at: position), Self.edge(x.1, h.1, x.2, h.2, at: position),
                Self.edge(x.2, h.2, x.3, h.3, at: position), Self.edge(x.3, h.3, x.0, h.0, at: position)
            )
        }

        /// The height of the edge from (x0, h0) to (x1, h1) over `at`; infinite where it does not lie over it.
        private static func edge(_ x0: Double, _ h0: Double, _ x1: Double, _ h1: Double, at position: Double) -> Double {
            if x0 == x1 { return position == x0 ? min(h0, h1) : .infinity }
            let t: Double = (position - x0) / (x1 - x0)
            return t >= 0 && t <= 1 ? h0 + (h1 - h0) * t : .infinity
        }
    }

    /// The pool under a pose, before the light moves it: on a slope of `slopeDegrees`, for a body `bodyHeight` figure units
    /// tall (the reference's `FigurePartArt.figureHeight`, another body's by its own scale).
    static func pool(under pose: FigurePose, slopeDegrees: Double, bodyHeight: Double) -> FigureGroundShadow {
        pool(over: cover(of: pose, slopeDegrees: slopeDegrees, bodyHeight: bodyHeight), bodyHeight: bodyHeight)
    }

    /// The pool over a cover.
    static func pool(over cover: Cover, bodyHeight: Double) -> FigureGroundShadow {
        let height: Double = max(bodyHeight, 0)
        let contact: Double = min(max(cover.contact, 0), 1)
        let share: Double = height > 0 ? max(cover.weight, 0) / height : 0
        var center: Double = cover.center
        var length: Double = height * max(Rule.lengthBase, share + Rule.lengthMargin) * (Rule.lengthLifted + (1 - Rule.lengthLifted) * contact)
        // Seated, the pool reaches out to what touches the ground (the feet), as far as the span needs.
        if cover.high > cover.low {
            let start: Double = center - length / 2, end: Double = center + length / 2
            if cover.low < start || cover.high > end {
                let margin: Double = height * Rule.spanMargin
                let from: Double = min(start, cover.low - margin), to: Double = max(end, cover.high + margin)
                center = (from + to) / 2
                length = to - from
            }
        }
        return FigureGroundShadow(
            center: center,
            length: length,
            depth: height * Rule.depth * (Rule.depthLifted + (1 - Rule.depthLifted) * contact),
            strength: Rule.strengthLifted + (1 - Rule.strengthLifted) * contact
        )
    }

    /// The pool as `light` shows it: moved away from the light, longer and softer in the glow, almost gone at night, lighter
    /// and without a direction under cloud and rain.
    func lit(by light: Light) -> FigureGroundShadow {
        let direction: Double
        let weatherStrength: Double
        switch light.weather {
        case .clear: (direction, weatherStrength) = (1, 1)
        case .cloudy: (direction, weatherStrength) = (Rule.cloudyDirection, Rule.cloudyStrength)
        case .rain: (direction, weatherStrength) = (0, Rule.rainStrength)
        case nil: (direction, weatherStrength) = (0, Rule.blankStrength)
        }
        let glow: Double = min(max(light.glow, 0), 1), night: Double = min(max(light.night, 0), 1)
        let away: Double = -light.side * direction * (1 - night)
        let stretched: Double = length * (1 + Rule.glowStretch * glow * direction * (1 - night))
        return FigureGroundShadow(
            center: center + away * (Rule.dayShift * length + (stretched - length) / 2),
            length: stretched,
            depth: depth,
            strength: strength * weatherStrength * (1 - Rule.glowSoftening * glow) * (1 - (1 - Rule.nightStrength) * night)
        )
    }

    /// The pool halfway between this one and another (`SceneLivingShadow`).
    func halfway(to other: FigureGroundShadow) -> FigureGroundShadow {
        FigureGroundShadow(
            center: (center + other.center) / 2, length: (length + other.length) / 2, depth: (depth + other.depth) / 2,
            strength: (strength + other.strength) / 2
        )
    }

    /// The same pool lying on a path that is seen a little from above, as the coast's is (`WatercolorPathShadow`): `depth` is then its
    /// whole depth, across the line he walks on.
    var onPath: FigureGroundShadow {
        FigureGroundShadow(
            center: center * Rule.pathShift, length: length * Rule.pathReach, depth: length * Rule.pathReach * Rule.pathDepth,
            strength: strength
        )
    }

    /// The opacity the sprite is multiplied with.
    var opacity: Double { min(max(strength * Rule.opacity, 0), 1) }
}
