import FigureRig
import Foundation
import Synchronization

/// How tall each body is drawn against the reference, and what that asks of Home's composition (picture 2, 11 November 2026).
///
/// **One scale for every bundled body.** Height is the strongest cue of age, and the daily age swaps the body from one morning to
/// the next, so the bodies keep the illustrator's proportions: the child (the reference), the grown-up `middle` (1.19 of the
/// child's height, in her long coat) and the older man `old` (0.99, stooped over his cane) are all drawn at the layout's own scale
/// (`SceneLayoutMetrics.appScreen`). The composition is tuned for the largest body: the grown-up's furthest frame (`maxReach`: the
/// grown-up's stretch after a focus session with the arms out and overhead, 1.19 of the child's up and 1.24 ahead; the older man's cane
/// stays within the body's own reach in every posture, 0.98 ahead since 14 November 2026 (1.08 from 13 November, 1.04 before: the cane planted ahead as he steps off a seat, which the calm figure's change of level added; the new rise, `sit_ground_up`, plants it less far ahead, so the furthest frame is the stretch's): standing behind him when he sits, not lying 1.69 ahead) keeps every clearance (21 pt
/// inside the frame, clear of the sky's pieces, the stretch not touching them), so the smaller bodies keep them with room to spare.
/// `tools/figure-rig/app-probe/run.sh check` holds all three to it, and this table to the frames it measures (within 1.5 %).
///
/// A bundled body gets a row here. A body without one is read from its own drawing (`FigurePose.drawn`: every part at its box),
/// which overstates its reach a little, and is drawn at the scale that brings it to `maxReach`, never larger than the layout's:
/// it errs small, never out of the frame.
enum FigureBodyFit {

    /// A body's drawn height over the reference's (a stand, over the ground line), and its reach (the highest frame of any
    /// posture, up or ahead of the ground point, over the reference's).
    struct Fit: Sendable, Equatable {
        let height: Double
        let reach: Double
    }

    /// The bundled bodies', measured by the probe.
    static let measured: [String: Fit] = [
        "middle": Fit(height: 1.189, reach: 1.240),
        "old": Fit(height: 0.992, reach: 0.983),
    ]

    /// The fit of `body` (the reference and nil: 1, 1).
    static func fit(of body: FigureBody?) -> Fit {
        guard let body, !body.isReference else { return Fit(height: 1, reach: 1) }
        if let known = measured[body.id] { return known }
        let ratio: Double = drawnRatio(of: body)
        return Fit(height: ratio, reach: ratio)
    }

    /// The body's drawn height over the reference's (1 for the reference and for nil): the shadow's rule reads its lengths as
    /// shares of it.
    static func heightRatio(of body: FigureBody?) -> Double { fit(of: body).height }

    /// The furthest any bundled body reaches, over the reference's: what the composition is tuned for.
    static var maxReach: Double { max(1, measured.values.map(\.reach).max() ?? 1) }

    /// The scale a body is placed at on Home, on top of the layout's: 1 for the reference and for every bundled body (one common
    /// scale), less for a body that is not in the table and reaches further than the largest of them.
    static func scale(of body: FigureBody?) -> Double {
        guard let body, !body.isReference, measured[body.id] == nil else { return 1 }
        let reach: Double = fit(of: body).reach
        return reach > maxReach ? maxReach / reach : 1
    }

    /// A body's drawn pose over the reference's, by the height of the highest paint.
    static func drawnRatio(of body: FigureBody) -> Double {
        if let known = cache.withLock({ $0[body.id] }) { return known }
        let own: Double = top(of: FigurePose.drawn(slopeDegrees: 0, body: body))
        let ratio: Double = own > 0 && referenceTop > 0 ? own / referenceTop : 1
        cache.withLock { $0[body.id] = ratio }
        return ratio
    }

    /// The height of the paint of a pose over its ground line (figure units, level ground).
    private static func top(of pose: FigurePose) -> Double {
        var top = 0.0
        for part in pose.parts where !part.isHidden {
            for strip in part.strips {
                let s: RigRect = strip.source
                for corner in [(s.x, s.y), (s.x + s.width, s.y), (s.x + s.width, s.y + s.height), (s.x, s.y + s.height)] {
                    let y: Double = strip.transform.apply(x: corner.0, y: corner.1).y
                    if y.isFinite { top = max(top, -y) }
                }
            }
        }
        return top
    }

    /// The reference's own drawn pose, measured the same way (so the ratio does not depend on what the drawn pose includes).
    private static let referenceTop: Double = top(of: FigurePose.drawn(slopeDegrees: 0, body: .reference))

    private static let cache = Mutex<[String: Double]>([:])
}
