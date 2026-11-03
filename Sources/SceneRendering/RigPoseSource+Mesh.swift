import FigureRig
import Foundation

/// A moving frame for the Metal path (the GPU mesh plan, phase P2; `FigureMetalView`): the figure as a mesh frame
/// (`FigureMeshFrame`, FigureRig), and whether it holds: the pose is the same at every later time, so the display link can stop
/// after drawing it. The rule is the `Canvas` clock's (`RigPoseSource.isSettled`: the drawn pose with no posture change under way,
/// no actions, the trigger table not counting a seated figure); the Metal path also holds a DEBUG preview past its `freezeAt`,
/// whose mesh, unlike its strips, does not depend on the strip budget.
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
/// (`FigureMeshPose`). The caches choose the walk, the stretch, its hand-over, the posture, a posture change's blend and the stage
/// the same way for both; only the last step differs (FigureRig's `pose()` or `meshFrame()` on the same skeleton).
protocol FigureRendition: Sendable {
    static func of(_ walk: inout RigPoseSource.Walk, at time: Double) -> Self
    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double) -> Self
    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> Self
    static func of(_ staged: inout RigPoseSource.Staged, at time: Double) -> Self
    /// A posture change's blend of two skeletons (every part its own art, in the rig's order).
    static func of(blend: FigureRigFrame) -> Self
    /// The PSD's drawn pose on a ground of `slopeDegrees`.
    static func drawn(slopeDegrees: Double) -> Self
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

    static func drawn(slopeDegrees: Double) -> FigurePose {
        RestPoseProvider.pose(slopeDegrees: slopeDegrees)
    }
}

extension FigureMeshPose: FigureRendition {
    static func of(_ walk: inout RigPoseSource.Walk, at time: Double) -> FigureMeshPose {
        FigureMeshPose(frame: walk.meshFrame(at: time), holds: false)
    }

    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double) -> FigureMeshPose {
        FigureMeshPose(frame: stretch.meshFrame(at: elapsed), holds: false)
    }

    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> FigureMeshPose {
        FigureMeshPose(frame: stretch.meshFrame(at: elapsed, handingOverTo: rig, weight: weight), holds: false)
    }

    static func of(_ staged: inout RigPoseSource.Staged, at time: Double) -> FigureMeshPose {
        staged.meshPose(at: time)
    }

    static func of(blend: FigureRigFrame) -> FigureMeshPose {
        FigureMeshPose(frame: blend.meshFrame(), holds: false)
    }

    /// Holding: the drawn pose reads only the slope. (A drawn pose that is not one strip a part, never with the bundled art,
    /// would be an empty frame.)
    static func drawn(slopeDegrees: Double) -> FigureMeshPose {
        let mesh = FigureMesh.standard
        let frame = mesh.frame(rigid: RestPoseProvider.pose(slopeDegrees: slopeDegrees))
            ?? FigureMeshFrame(positions: [SIMD2<Float>](repeating: .zero, count: mesh.vertexCount), items: [])
        return FigureMeshPose(frame: frame, holds: true)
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

    /// `pose(for:)`'s moving frames as mesh frames, branch by branch (the trigger table's cues, the actions, then the posture's
    /// source: the walk with its stretch after a focus session, the drawn pose, a posture's stage, and a posture change's blend),
    /// through the same caches. Keep the two dispatches alike: `FigureMetalRenderingTests.meshParity` (SceneRenderingTests) and
    /// `tools/figure-rig/app-probe/run.sh check` hold every branch's mesh frame to the strips' pose (the same parts in the same
    /// order with the same attachments, every part placed by one map its strip's). The Metal path asks only while the figure
    /// moves; a still stays on `Canvas`.
    func meshPose(for request: FigurePoseRequest) -> FigureMeshPose? {
        guard let time = request.time, time.isFinite else { return nil }
        if let triggers {
            let seated: Bool = request.parameters.posture == .reading
            let walkStretches: Bool = stretch != nil && request.parameters.posture == .walking
            caches.withLock {
                $0.observe(time: time, focusEnd: request.focusEnd, seated: seated, walkStretches: walkStretches, triggers: triggers)
            }
        }
        if let actions = actions(for: request) {
            return caches.withLock { $0.stageFrame(Self.parameters(for: request), actions, at: time) }
        }
        let source = Source(plan(for: request), request: request, stretch: stretch)
        let walk: WalkParameters = Self.parameters(for: request), clip: FigureClip? = stretch, blends: Bool = blendsPostures
        let resumes: Bool = request.resumesHold
        let (pose, prepare) = caches.withLock { c -> (FigureMeshPose, Bool) in
            let pose: FigureMeshPose = c.movingFrame(source, at: time, blends: blends, resumes: resumes)
            return (pose, clip.map { c.needsHandover(walk, clip: $0) } ?? false)
        }
        if prepare, let clip {
            Task.detached(priority: .utility) { [self] in self.prepareHandover(walk, clip: clip) }
        }
        // The `Canvas` clock's rule (`isSettled`): the drawn pose holds once a posture change is over, unless the trigger table
        // counts a seated figure's frames.
        return FigureMeshPose(frame: pose.frame, holds: isSettled(request))
    }
}
