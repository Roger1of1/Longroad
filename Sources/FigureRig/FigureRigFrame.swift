import Foundation

/// A walk's skeleton at one moment, for blending two walks (SceneRendering's `RigPoseSource`, when a new body, spirit or slope
/// takes over from the walk shown: the smooth-player research, item 4): each rig's joints about its own figure-space origin
/// (`LabJoints.aboutOrigin`), so two rigs from different simulations blend joint by joint, as the stretch's hand-over blends the
/// player into the walk (`FigureActionPlayer.pose(handingOverTo:weight:)`). `FigureRig.pose(_:)` draws one.
public struct FigureRigFrame: Sendable, Equatable {
    let joints: LabJoints
    /// The torso's flex (`WalkParameters.flex`).
    let flex: Double
    /// Whose skeleton it is (two frames blend only on one body; the blend keeps the first's).
    let body: FigureBody

    init(joints: LabJoints, flex: Double, body: FigureBody) {
        self.joints = joints
        self.flex = flex
        self.body = body
    }

    /// The joints in figure space.
    public var figureJoints: FigureJoints { FigureJoints(joints) }

    /// The gait phase, in [0, 1).
    public var phase: Double { joints.phase }

    /// `weight` of the way from this frame to `other` (0: this one, 1: `other`), joint by joint; a weight that is not finite
    /// counts as 1. The ease is the caller's.
    public func blended(to other: FigureRigFrame, weight: Double) -> FigureRigFrame {
        let w = weight.isFinite ? min(max(weight, 0), 1) : 1
        return FigureRigFrame(joints: LabJoints.interpolate(joints, other.joints, w), flex: RigMath.lerp(flex, other.flex, w), body: body)
    }

    /// The pose as the illustrator drew it, as a skeleton (for a posture change that blends the drawn pose with the walk or
    /// an action; SceneRendering's `RigPoseSource`): every joint where the PSD has it (`RigSkeleton`'s rest joints) and no
    /// flex, so every bone is the identity and `pose(stripTolerance:)` puts every part at its box, as SceneRendering's
    /// `RestPoseProvider` does; its origin under the drawn hip on the ground line through `ground` (PSD px) rising
    /// `slopeDegrees` (`FigureOrigin.drawnMap`). Another body: its own drawing (`FigureBody`), its hip `drawnHip`.
    public static func drawn(ground: FigureJoints.Point, slopeDegrees: Double, body: FigureBody = .reference) -> FigureRigFrame {
        let K = body.skeleton
        let hip = K.landmark("hip")
        let map = FigureOrigin.drawnMap(ground: ground, slopeDegrees: slopeDegrees, hip: FigureJoints.Point(x: hip.x, y: hip.y))
        let legs = Sides(0, 1).map { side in
            LabJoints.Leg(knee: K.restKnees[side], ankle: K.restAnkles[side], pitch: K.restFootAngle[side], toe: 0, miss: 0)
        }
        let arms = Sides(0, 1).map { side -> LabJoints.Arm in
            let a = K.arms[side]
            return LabJoints.Arm(shoulder: a.shoulder, elbow: a.elbow, wrist: a.wrist, hand: a.wrist + (a.wrist - a.elbow), bow: 0)
        }
        let tailAngle = atan2(K.restTailDirection.y, K.restTailDirection.x)
        let joints = LabJoints(
            hip: K.restHip, spineMid: K.restMid, neck: K.restNeck, headBase: K.restHeadBase,
            head: K.restHeadBase + RigMath.up(K.restHeadAngle, K.headLength), headAngle: K.restHeadAngle, legs: legs, arms: arms,
            tail: K.restTailPoints, tailAngles: [tailAngle, tailAngle, tailAngle],
            groundY: map.ty / RigSkeleton.unit, phase: 0, originX: -map.tx / RigSkeleton.unit
        )
        return FigureRigFrame(joints: joints.aboutOrigin, flex: 0, body: body)
    }

    /// The frame moved by (`x`, `y`) in figure space (PSD px, y down).
    func moved(x: Double, y: Double) -> FigureRigFrame {
        var j = joints
        j.originX -= x / RigSkeleton.unit
        j.groundY += y / RigSkeleton.unit
        return FigureRigFrame(joints: j.aboutOrigin, flex: flex, body: body)
    }

    /// The frame in strips at `stripTolerance` (PSD px), the hair rigid, every part its own art in the rig's order (a blend
    /// between two poses draws neither's attachments).
    public func pose(stripTolerance: Double = FigureRig.defaultStripTolerance) -> FigurePose {
        let layout = stripTolerance == FigureRig.defaultStripTolerance && body.isReference
            ? Self.layout : StripLayout(tolerance: stripTolerance, body: body)
        return layout.pose(FigureSkin(joints: joints, flex: flex, skeleton: body.skeleton))
    }

    private static let layout = StripLayout(tolerance: FigureRig.defaultStripTolerance)
}

extension FigureActionPlayer {
    /// The skeleton now, for a blend (`FigureRigFrame.blended`): its joints about figure space's origin, the walk's flex.
    public func frame() -> FigureRigFrame {
        FigureRigFrame(joints: interpolated().joints.aboutOrigin, flex: parameters.flex, body: body)
    }
}

extension FigureActionStage {
    /// The skeleton at the latest time, placed on the ground as `pose()` places its strips, for a blend.
    public func frame() -> FigureRigFrame {
        withEngineNow { (p: FigureActionPlayer) -> FigureRigFrame in
            let at: (x: Double, y: Double) = FigureGround.point(along: offset(of: p), slopeDegrees: p.slopeDegrees)
            return p.frame().moved(x: at.x, y: at.y)
        }
    }
}

extension FigureRig {
    /// The skeleton at the current time, for a blend.
    public func frame() -> FigureRigFrame {
        FigureRigFrame(joints: skeleton().aboutOrigin, flex: parameters.flex, body: body)
    }

    /// `frame` drawn with this rig's strips (its layout). The rig's own `frame()` is its skeleton moved to the origin: the same
    /// joints, rounded in the last bits, so a tile on the edge of its split tolerance may be cut otherwise than in `pose()`.
    public func pose(_ frame: FigureRigFrame) -> FigurePose {
        layout.pose(FigureSkin(joints: frame.joints, flex: frame.flex, skeleton: body.skeleton))
    }
}
