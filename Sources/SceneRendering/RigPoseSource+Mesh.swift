import FigureRig
import Foundation

/// A moving frame for the Metal path (the GPU mesh plan, phase P2; `FigureMetalView`): the figure as a mesh frame
/// (`FigureMeshFrame`, FigureRig), and whether it holds: the pose is the same at every later time, so the display link can stop
/// after drawing it. The rule is the `Canvas` clock's, read with the frame (`RigPoseSource.isSettled`, through
/// `RigPoseSource.movingFrame(for:at:)`: the drawn pose, or a posture's clips past a DEBUG freeze, with no posture change under
/// way; or a DEBUG preview past its `freezeAt`). The figure layer adds the travel (`FigureHold`).
struct FigureMeshPose: Sendable, Equatable {
    var frame: FigureMeshFrame
    var holds: Bool
}

/// A pose source that can also give a moving frame as a mesh frame, from the same choices it makes for the strips.
protocol FigureMeshPoseSource: FigurePoseSource {
    /// The moving frame `request` asks for, as a mesh frame: what `pose(for:)` draws in strips. Nil for a still (`time` nil):
    /// stills stay on `Canvas`.
    func meshPose(for request: FigurePoseRequest) -> FigureMeshPose?
}

/// What `RigPoseSource`'s caches turn a frame into: strips for `Canvas` (`FigurePose`) or a mesh frame for Metal
/// (`FigureMeshFrame`). The caches choose the walk, the stretch, its hand-over, the posture, a posture change's blend and the stage
/// the same way for both; only the last step differs (FigureRig's `pose()` or `meshFrame()` on the same skeleton).
protocol FigureRendition: Sendable {
    static func of(_ walk: inout RigPoseSource.Walk, at time: Double) -> Self
    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double) -> Self
    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> Self
    static func of(_ staged: inout RigPoseSource.Staged, at time: Double) -> Self
    /// A posture change's blend of two skeletons (every part its own art, in the rig's order).
    static func of(blend: FigureRigFrame) -> Self
    /// The drawn pose on a ground of `slopeDegrees`: the PSD's, or another body's own drawing.
    static func drawn(slopeDegrees: Double, body: FigureBody) -> Self
}

extension FigurePose: FigureRendition {
    static func of(_ walk: inout RigPoseSource.Walk, at time: Double) -> FigurePose {
        walk.pose(at: time)
    }

    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double) -> FigurePose {
        stretch.pose(at: elapsed)
    }

    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> FigurePose {
        stretch.pose(at: elapsed, handingOverTo: rig, weight: weight)
    }

    static func of(_ staged: inout RigPoseSource.Staged, at time: Double) -> FigurePose {
        staged.pose(at: time)
    }

    static func of(blend: FigureRigFrame) -> FigurePose {
        blend.pose(stripTolerance: RigPoseSource.stripTolerance)
    }

    static func drawn(slopeDegrees: Double, body: FigureBody) -> FigurePose {
        guard !body.isReference else { return RestPoseProvider.pose(slopeDegrees: slopeDegrees) }
        // Another body as it is drawn: every slot at its box (its rest skeleton), its origin under its drawn hip on its soles' line.
        let ground = body.drawnGround ?? FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
        return FigureRigFrame.drawn(ground: ground, slopeDegrees: slopeDegrees, body: body).pose(stripTolerance: RigPoseSource.stripTolerance)
    }
}

extension FigureMeshFrame: FigureRendition {
    static func of(_ walk: inout RigPoseSource.Walk, at time: Double) -> FigureMeshFrame {
        walk.meshFrame(at: time)
    }

    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double) -> FigureMeshFrame {
        stretch.meshFrame(at: elapsed)
    }

    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> FigureMeshFrame {
        stretch.meshFrame(at: elapsed, handingOverTo: rig, weight: weight)
    }

    static func of(_ staged: inout RigPoseSource.Staged, at time: Double) -> FigureMeshFrame {
        staged.meshFrame(at: time)
    }

    static func of(blend: FigureRigFrame) -> FigureMeshFrame {
        blend.meshFrame()
    }

    /// The drawn pose reads only the slope. (A drawn pose that is not one strip a part, never with the bundled art, would be an
    /// empty frame.) The Metal path draws the reference only (`body` is not read).
    static func drawn(slopeDegrees: Double, body: FigureBody) -> FigureMeshFrame {
        let mesh = FigureMesh.standard
        return mesh.frame(rigid: RestPoseProvider.pose(slopeDegrees: slopeDegrees))
            ?? FigureMeshFrame(positions: [SIMD2<Float>](repeating: .zero, count: mesh.vertexCount), items: [])
    }
}

extension RigPoseSource.Caches {
    /// The walk's frame at `time` in strips (`walkingFrame`).
    mutating func walkingPose(_ parameters: WalkParameters, at time: Double) -> FigurePose {
        walkingFrame(parameters, at: time)
    }

    /// A walking frame after a focus session's end in strips (`focusEndFrame`).
    mutating func focusEndPose(_ parameters: WalkParameters, end: Double, at time: Double, clip: FigureClip) -> FigurePose {
        focusEndFrame(parameters, end: end, at: time, clip: clip)
    }

    /// A moving request's frame from `source` in strips (`movingFrame`).
    mutating func movingPose(_ source: RigPoseSource.Source, at time: Double, blends: Bool, resumes: Bool = false) -> FigurePose {
        movingFrame(source, at: time, blends: blends, resumes: resumes)
    }

    /// The source's own frame at `time` in strips (`drawFrame`).
    mutating func draw(_ source: RigPoseSource.Source, at time: Double) -> FigurePose {
        drawFrame(source, at: time)
    }

    /// The stage's frame at `time` in strips (`stageFrame`).
    mutating func stagePose(_ parameters: WalkParameters, _ actions: FigureActions, at time: Double, anyParameters: Bool = false) -> FigurePose {
        stageFrame(parameters, actions, at: time, anyParameters: anyParameters)
    }
}

extension RigPoseSource: FigureMeshPoseSource {

    /// `pose(for:)`'s moving frames as mesh frames: the same dispatch (`movingFrame(for:at:)`: the trigger table's cues, the
    /// actions, then the posture's source, the walk with its stretch after a focus session, the drawn pose, a posture's stage and a
    /// posture change's blend) through the same caches, and whether the frame holds, read under the frame's own lock by the
    /// `Canvas` clock's rule (`isSettled`). `FigureMetalRenderingTests.meshParity` (SceneRenderingTests) and
    /// `tools/figure-rig/app-probe/run.sh check` hold every branch's mesh frame to the strips' pose (the same parts in the same
    /// order with the same attachments, every part placed by one map its strip's). The Metal path asks only while the figure
    /// moves; a still stays on `Canvas`.
    func meshPose(for request: FigurePoseRequest) -> FigureMeshPose? {
        guard let time = request.time, time.isFinite else { return nil }
        let moving: (frame: FigureMeshFrame, settled: Bool) = movingFrame(for: request, at: time)
        return FigureMeshPose(frame: moving.frame, holds: moving.settled)
    }
}
