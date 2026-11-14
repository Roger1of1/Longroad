import Foundation

/// Figure space's origin (`FigurePose`), the one rule every pose source follows: **the point of the ground the figure stands on,
/// straight below its hip.** The renderer puts that point on the scene's ground line (SceneRendering's `FigurePlacement`), so
/// when the source changes (the walk to the drawn pose: a posture change) the hip keeps its place over it and the feet stay on
/// the ground. What still changes is the pose itself.
///
/// - **The walk** (`FigureRig`): the hip is the skeleton's root, the ground the slope its feet are planted on
///   (`LabJoints.toFigure`).
/// - **A pose drawn as in the PSD** (SceneRendering's `RestPoseProvider`: every posture but walking): the hip is the one drawn,
///   `drawnHip`, the skeleton's root at rest; the ground is the line the drawn soles stand on, through a point the caller
///   measures from their ink, tilted by the slope (`drawnMap`). The drawn soles cannot follow a slope, so the line stays
///   balanced between them.
/// - **An action** (`FigureActionPlayer`): the ground under its root (`distance` from where the player started) — the hip while
///   it walks, so a walk handed over to an action starts where the walk's origin was. Once the feet are planted (standing,
///   sitting, a gesture) the origin stays at that ground point while the hip moves over the planted feet, as the lab's player
///   keeps it; `FigureActionStage` places the pose there on the scene's ground, so planted feet do not slide.
///
/// Until 30 October 2026 the drawn pose's origin was midway between its soles, 43 PSD px ahead of its hip: a posture change
/// moved the figure about 4 pt on Home.
public enum FigureOrigin {
    /// The hip as the illustrator drew it, on the PSD canvas (px, y down; the lab's `landmarks.json`): the skeleton's root at rest
    /// (`RigSkeleton.restHip`).
    public static let drawnHip = FigureJoints.Point(x: FigureRigArt.Landmark.hip.x, y: FigureRigArt.Landmark.hip.y)

    /// The PSD canvas to figure space for parts placed as drawn: a move that takes to the origin the point below `drawnHip` of
    /// the ground line through `ground` (PSD px) rising `slopeDegrees` the way the figure faces, so that line is y = −x · tan(slope)
    /// in figure space, as `FigurePose` has the ground. A slope that is not finite counts as level. `hip`: another body's drawn
    /// hip (its landmark `hip`) instead of the reference's.
    public static func drawnMap(ground: FigureJoints.Point, slopeDegrees: Double, hip: FigureJoints.Point = drawnHip) -> RigAffine {
        let tangent: Double = slopeDegrees.isFinite ? tan(slopeDegrees * .pi / 180) : 0
        let originX: Double = hip.x
        let originY: Double = ground.y + (ground.x - originX) * tangent
        return RigAffine(a: 1, b: 0, c: 0, d: 1, tx: -originX, ty: -originY)
    }
}
