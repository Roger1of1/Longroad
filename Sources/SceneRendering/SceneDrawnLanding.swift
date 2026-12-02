import Foundation
import SceneEngine

/// Where the drawn widget's ground lies level under the figure (2 December 2026). The widget plays the drawn clips as timer fonts,
/// which cannot be bent for a slope as the app's frames are (`SceneFrameGround`), so on Go's downhill, Care's uphill and
/// Recover's very steep slope (D-UI-24) its figure stands on a short level landing in the line instead: level from `behind` to
/// `ahead` figure units of the ground point, the line easing into it on each side (`PlaceholderLayout.groundPolyline(landingAt:)`).
/// Roger: sitting and walking should meet the ground naturally ("坐着和走路的自然的地面接触").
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
    /// The ground line with `landing` level under a figure standing at `position`, `pointsPerUnit` points to a figure unit (the
    /// figure's scale, `FigurePlacement.scene`): level from `behind` to `ahead` units of its ground point, easing into the line over
    /// as much again on each side (`groundPolyline(landingAt:from:to:join:step:)`); the line as laid out without a landing, where
    /// there is no ground, or for a scale that is not a positive number.
    func groundPolyline(landing: SceneDrawnLanding?, at position: Double, pointsPerUnit: Double) -> [CGPoint] {
        guard let landing, showsGround, pointsPerUnit.isFinite, pointsPerUnit > 0 else { return groundPolyline }
        let unit: CGFloat = CGFloat(pointsPerUnit)
        let point: CGPoint = groundPoint(at: position)
        let from: CGFloat = point.x - CGFloat(landing.behind) * unit
        let to: CGFloat = point.x + CGFloat(landing.ahead) * unit
        return groundPolyline(landingAt: point, from: from, to: to, join: to - from)
    }
}
