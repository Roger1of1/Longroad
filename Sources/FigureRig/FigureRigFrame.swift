import Foundation

/// A walk's skeleton at one moment, for blending two walks (SceneRendering's `RigPoseSource`, when a new body, spirit or slope
/// takes over from the walk shown: the smooth-player research, item 4): each rig's joints about its own figure-space origin
/// (`LabJoints.aboutOrigin`), so two rigs from different simulations blend joint by joint, as the stretch's hand-over blends the
/// player into the walk (`FigureActionPlayer.pose(handingOverTo:weight:)`). `FigureRig.pose(_:)` draws one.
public struct FigureRigFrame: Sendable, Equatable {
    let joints: LabJoints
    /// The torso's flex (`WalkParameters.flex`).
    let flex: Double

    /// The joints in figure space.
    public var figureJoints: FigureJoints { FigureJoints(joints) }

    /// The gait phase, in [0, 1).
    public var phase: Double { joints.phase }

    /// `weight` of the way from this frame to `other` (0: this one, 1: `other`), joint by joint; a weight that is not finite
    /// counts as 1. The ease is the caller's.
    public func blended(to other: FigureRigFrame, weight: Double) -> FigureRigFrame {
        let w = weight.isFinite ? min(max(weight, 0), 1) : 1
        return FigureRigFrame(joints: LabJoints.interpolate(joints, other.joints, w), flex: RigMath.lerp(flex, other.flex, w))
    }
}

extension FigureRig {
    /// The skeleton at the current time, for a blend.
    public func frame() -> FigureRigFrame {
        FigureRigFrame(joints: skeleton().aboutOrigin, flex: parameters.flex)
    }

    /// `frame` drawn with this rig's strips (its layout). The rig's own `frame()` is its skeleton moved to the origin: the same
    /// joints, rounded in the last bits, so a tile on the edge of its split tolerance may be cut otherwise than in `pose()`.
    public func pose(_ frame: FigureRigFrame) -> FigurePose {
        layout.pose(FigureSkin(joints: frame.joints, flex: frame.flex))
    }
}
