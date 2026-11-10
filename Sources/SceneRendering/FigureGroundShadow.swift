import FigureRig
import Foundation
import SceneEngine

/// The pool of darker ground pigment under the figure (picture 2, 10 November 2026): what sets the figure on the hill instead
/// of in front of it. The renderer draws one sprite for it, made from the hill wash's own pixels
/// (`watercolor-shadow`, tools/watercolor-art/build_scene_art.py), multiplied over the hill under the figure's parts.
///
/// Where the pool lies follows from the pose alone, with no posture named, so a walking, standing, running or seated figure of
/// any body is served by one rule:
/// - **Contact.** Every strip of the pose is near the ground or not: full contact while its lowest corner is at or under
///   `Rule.contactFull` of the body's height above the ground line through the figure's ground point, none from
///   `Rule.contactNone` up, eased between (a planted shoe's lowest corner lies 0.036 of the height under that line, a shoe at
///   the top of the walk's swing 0.01 to 0.03 over it, a hand hanging 0.4 over it).
/// - **Cover.** Along the ground, the pose covers a stretch with the strongest contact over each point (`cover`): a standing
///   figure's two shoes about a fifth of its height, a figure seated on the ground most of its length.
/// - **The pool** is centred on that cover's weight, a little longer than it (`Rule.lengthBase` and `Rule.lengthPerCover`), and
///   is smaller, shallower and lighter as the cover lifts: a foot in the air counts for less, and a figure with both feet off
///   the ground (a run's flight) keeps only a faint small pool under itself.
///
/// The light then moves it (`lit(by:)`): away from the sky's piece by day, longer and softer in the twilight's glow, almost
/// gone at night, lighter and without a direction under cloud and rain.
///
/// Pure arithmetic in figure space (the pose's units, PSD pixels; x the way the figure walks, y down), so it is checked off the
/// Mac and `tools/watercolor-art/scene_picture.py` copies it for the review renders: change both together.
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
    /// of the walk, the stand and the slope tiers (docs/research/2026-11-10-picture-v2.md).
    enum Rule {
        /// A strip is in full contact while its lowest corner is at or under this height over the ground line, in none from
        /// `contactNone` up.
        static let contactFull: Double = -0.010
        static let contactNone: Double = 0.100
        /// The pool's length: `lengthBase`, and `lengthPerCover` of the cover's weight.
        static let lengthBase: Double = 0.26
        static let lengthPerCover: Double = 0.85
        /// Its depth under the line in full contact; `depthLifted` of it with nothing on the ground.
        static let depth: Double = 0.066
        static let depthLifted: Double = 0.75
        /// Its strength with nothing on the ground, as a share of full contact's.
        static let strengthLifted: Double = 0.45
        /// Under this cover (a share of the height) the pool's middle eases back under the figure's ground point: with nothing
        /// on the ground there is no cover to centre it on.
        static let centerCover: Double = 0.05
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

    /// The stretch of ground a pose covers: its weight (the length covered, each point counted by the strongest contact over
    /// it), where that weight is centred, and how much ground is covered at all (figure units).
    struct Cover: Sendable, Equatable {
        var weight: Double
        var center: Double
        var width: Double

        /// The mean contact over the covered ground, 0 with nothing near the ground.
        var contact: Double { width > 0 ? min(max(weight / width, 0), 1) : 0 }
    }

    /// How strongly a strip whose lowest corner lies `height` over the ground line (figure units, negative under it) touches
    /// the ground, for a body `bodyHeight` units tall: 1 to 0, eased.
    static func contact(height: Double, bodyHeight: Double) -> Double {
        guard bodyHeight > 0, height.isFinite else { return 0 }
        let x: Double = (height / bodyHeight - Rule.contactFull) / (Rule.contactNone - Rule.contactFull)
        let t: Double = min(max(x, 0), 1)
        return 1 - t * t * (3 - 2 * t)
    }

    /// The ground a pose covers on a slope of `slopeDegrees` (the ground line through the origin, rising the way the figure
    /// walks), for a body `bodyHeight` units tall. Hidden parts cover nothing.
    static func cover(of pose: FigurePose, slopeDegrees: Double, bodyHeight: Double) -> Cover {
        let tangent: Double = slopeDegrees.isFinite ? tan(slopeDegrees * .pi / 180) : 0
        // Each strip near the ground: the stretch of ground under it and its contact.
        var spans: [(from: Double, to: Double, contact: Double)] = []
        for part in pose.parts where !part.isHidden {
            for strip in part.strips {
                let source: RigRect = strip.source
                var minX = Double.infinity, maxX = -Double.infinity, lowest = Double.infinity
                for (x, y) in [(source.x, source.y), (source.x + source.width, source.y), (source.x, source.y + source.height),
                               (source.x + source.width, source.y + source.height)] {
                    let corner = strip.transform.apply(x: x, y: y)
                    guard corner.x.isFinite, corner.y.isFinite else { continue }
                    minX = min(minX, corner.x)
                    maxX = max(maxX, corner.x)
                    // The corner's height over the ground line (y is down; the line is at −x·tan).
                    lowest = min(lowest, -corner.x * tangent - corner.y)
                }
                let touch: Double = contact(height: lowest, bodyHeight: bodyHeight)
                if touch > 0, maxX > minX { spans.append((minX, maxX, touch)) }
            }
        }
        // The strongest contact over each point: the spans from the strongest down, each counting where no stronger one lies.
        spans.sort { $0.contact != $1.contact ? $0.contact > $1.contact : ($0.from != $1.from ? $0.from < $1.from : $0.to < $1.to) }
        var covered: [(from: Double, to: Double)] = []
        var weight = 0.0, moment = 0.0, width = 0.0
        for span in spans {
            var free: [(from: Double, to: Double)] = [(span.from, span.to)]
            for taken in covered {
                var rest: [(from: Double, to: Double)] = []
                for piece in free {
                    if taken.to <= piece.from || taken.from >= piece.to {
                        rest.append(piece)
                    } else {
                        if taken.from > piece.from { rest.append((piece.from, taken.from)) }
                        if taken.to < piece.to { rest.append((taken.to, piece.to)) }
                    }
                }
                free = rest
            }
            for piece in free {
                let length: Double = piece.to - piece.from
                weight += span.contact * length
                moment += span.contact * length * (piece.from + piece.to) / 2
                width += length
            }
            covered.append((span.from, span.to))
        }
        return Cover(weight: weight, center: weight > 0 ? moment / weight : 0, width: width)
    }

    /// The pool under a pose, before the light moves it: on a slope of `slopeDegrees`, for a body `bodyHeight` figure units
    /// tall (the reference's `FigurePartArt.figureHeight`, another body's by its own scale).
    static func pool(under pose: FigurePose, slopeDegrees: Double, bodyHeight: Double) -> FigureGroundShadow {
        pool(over: cover(of: pose, slopeDegrees: slopeDegrees, bodyHeight: bodyHeight), bodyHeight: bodyHeight)
    }

    /// The pool over a cover.
    static func pool(over cover: Cover, bodyHeight: Double) -> FigureGroundShadow {
        let height: Double = max(bodyHeight, 0)
        let contact: Double = cover.contact
        let share: Double = height > 0 ? cover.weight / height : 0
        return FigureGroundShadow(
            center: cover.center * min(share / Rule.centerCover, 1),
            length: height * (Rule.lengthBase + Rule.lengthPerCover * share),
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

    /// The opacity the sprite is multiplied with.
    var opacity: Double { min(max(strength * Rule.opacity, 0), 1) }
}
