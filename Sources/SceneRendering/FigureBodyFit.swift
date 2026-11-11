import FigureRig
import Foundation
import Synchronization

/// How tall each body is drawn against the reference, and the scale that keeps every body inside Home's composition (picture 2,
/// 11 November 2026).
///
/// The composition (`SceneLayoutMetrics`: the figure 38 % of the frame's height, the road's ends 21 pt inside the frame, the arm of
/// the stretch 25 pt from the sky's pieces) is set for the reference, the child. The grown-up `middle` is drawn on the same pixel
/// scale and stands 1.19 of the child's height (her long coat, the new `skirt` slot), and the stretch with the arms out and
/// overhead, her highest and furthest frame, rises 1.19 and reaches ahead 1.24 of the child's. At the same scale that stretch touched the sun and left the frame by 4 pt. Each body
/// is therefore placed at `scale(of:)`: by its reach (the larger of the two), so no frame of any posture goes further than the reference's.
/// A body never grows: the older man (0.99 of the child's height, 0.97 up and 0.89 ahead, stooped over his cane) is placed as painted.
///
/// The numbers are measured over every posture's frames (`tools/figure-rig/app-probe/run.sh check` prints them and holds this
/// table to them within 1.5 %), so a new bundled body gets a row. A body without one is read from its own drawing
/// (`FigurePose.drawn`: every part at its box), which overstates a body's reach a little: it errs small, never out of the frame.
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
        "old": Fit(height: 0.992, reach: 0.966),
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

    /// The scale a body is placed at on Home: 1, or less for a body that reaches higher than the reference.
    static func scale(of body: FigureBody?) -> Double {
        let reach: Double = fit(of: body).reach
        return reach > 1 ? 1 / reach : 1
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
