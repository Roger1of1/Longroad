import Foundation
import SceneEngine

/// Where the drawn widget's figure touches the ground (2 December 2026). The widget plays the drawn clips as timer fonts, drawn on
/// level ground, which cannot be bent frame by frame for a slope as the app's frames are (`SceneFrameGround`). Roger: sitting and
/// walking should meet the ground naturally ("坐着和走路的自然的地面接触").
///
/// - **2 to 4 December 2026: a level landing.** On Go's downhill, Care's uphill and Recover's very steep slope (D-UI-24) the
///   figure stood on a level landing in the line, from `behind` to `ahead` figure units of the ground point, the line easing into
///   it over as much again on each side. On the small widget that covered nearly all of the slope's 97 pt (the seated child's
///   landing and joins about 120 pt), so the slope did not show (Roger, 4 December 2026: "坡度完全没有看到").
/// - **Since 4 December 2026: the figure bent to the slope.** The whole figure takes a vertical shear about its ground point at
///   the road's gradient (`PlaceholderLayout.figureShear`; `SceneDrawnLightView`): what is drawn on the ground stays on the line,
///   uprights stay upright, and the line keeps its slope. The app bends only the low body (`SceneFrameGround`); a font is one
///   picture, so the widget bends all of it, which tilts the shoulders and the head's lines by the slope's angle (at most 18°, on a
///   head about 10 pt wide in the small widget). The landing now only straightens the line under the figure where the road turns
///   (near either end of the slope), so every part on the ground lies on it there too.
///
/// The numbers are where each age's clips for a posture touch level ground, from the ground point, over all their frames (the
/// drawn Home's frames, the same drawings: tools/drawn-home), the widest of them, with a tenth more on each side. The figure faces
/// right, so `behind` is to the left: the seated child's hand on the ground behind him, the older man's stick ahead of him.
public struct SceneDrawnLanding: Sendable, Equatable {
    /// Figure units to the left of the ground point.
    public let behind: Double
    /// Figure units to the right of the ground point.
    public let ahead: Double

    public init(behind: Double, ahead: Double) {
        self.behind = max(behind, 0)
        self.ahead = max(ahead, 0)
    }

    /// The landing for the drawings of `age` in `posture`.
    public static func landing(posture: Posture, age: SceneFrameAge) -> SceneDrawnLanding {
        switch (posture, age) {
        case (.resting, .child), (.reading, .child): return SceneDrawnLanding(behind: 420, ahead: 335)
        case (.resting, .middle), (.reading, .middle): return SceneDrawnLanding(behind: 370, ahead: 435)
        case (.resting, .old), (.reading, .old): return SceneDrawnLanding(behind: 70, ahead: 700)
        case (.standing, .child): return SceneDrawnLanding(behind: 75, ahead: 150)
        case (.standing, .middle): return SceneDrawnLanding(behind: 30, ahead: 90)
        case (.standing, .old): return SceneDrawnLanding(behind: 50, ahead: 140)
        case (.walking, .child): return SceneDrawnLanding(behind: 260, ahead: 330)
        case (.walking, .middle): return SceneDrawnLanding(behind: 325, ahead: 225)
        case (.walking, .old), (.running, .old): return SceneDrawnLanding(behind: 170, ahead: 350)
        case (.running, .child): return SceneDrawnLanding(behind: 130, ahead: 245)
        case (.running, .middle): return SceneDrawnLanding(behind: 240, ahead: 290)
        }
    }
}

extension PlaceholderLayout {
    /// The road's gradient (dy/dx, y down: negative up an uphill, positive down a downhill, 0 on level ground or where there is
    /// no ground): the vertical shear that stands the drawn widget's level-ground frames on the slope (`SceneDrawnLightView`,
    /// 4 December 2026). The slope's straight part has it whatever its length (a slope too long for the picture is shortened at
    /// its angle).
    var figureShear: CGFloat {
        guard showsGround else { return 0 }
        let gradient: Double = -tan(slopeRadians)
        return gradient.isFinite ? CGFloat(gradient) : 0
    }

    /// The ground line under a figure standing at `position` with `landing`, `pointsPerUnit` points to a figure unit (the figure's
    /// scale, `FigurePlacement.scene`): from `behind` to `ahead` units of its ground point the straight line through it at the
    /// road's gradient (`figureShear`), easing into the line over as much again on each side
    /// (`groundPolyline(landingAt:from:to:join:slope:step:)`). On the slope's straight part that is the line itself; it differs
    /// only where the road turns under the figure, near either end of the slope. The line as laid out without a landing, where
    /// there is no ground, or for a scale that is not a positive number.
    func groundPolyline(landing: SceneDrawnLanding?, at position: Double, pointsPerUnit: Double) -> [CGPoint] {
        guard let landing, showsGround, pointsPerUnit.isFinite, pointsPerUnit > 0 else { return groundPolyline }
        let unit: CGFloat = CGFloat(pointsPerUnit)
        let point: CGPoint = groundPoint(at: position)
        let from: CGFloat = point.x - CGFloat(landing.behind) * unit
        let to: CGFloat = point.x + CGFloat(landing.ahead) * unit
        return groundPolyline(landingAt: point, from: from, to: to, join: to - from, slope: figureShear)
    }
}
