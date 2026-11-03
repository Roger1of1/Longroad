import FigureRig
import Foundation

/// A moving frame for the Metal path (the GPU mesh plan, phase P2; `FigureMetalView`): the figure as a mesh frame
/// (`FigureMeshFrame`, FigureRig), and whether it holds: the pose is the same at every later time (the PSD's drawn pose, a stage
/// past its `freezeAt`), so the display link can stop after drawing it.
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
/// (`FigureMeshPose`). The caches choose the walk, the stretch, its hand-over and the stage the same way for both; only the last
/// step differs (FigureRig's `pose()` or `meshFrame()` on the same skeleton).
protocol FigureRendition: Sendable {
    static func of(_ walk: inout RigPoseSource.Walk, at time: Double) -> Self
    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double) -> Self
    static func of(_ stretch: inout RigPoseSource.Stretch, at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> Self
    static func of(_ staged: inout RigPoseSource.Staged, at time: Double) -> Self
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

    /// The stage's frame at `time` in strips (`stageFrame`).
    mutating func stagePose(_ parameters: WalkParameters, _ actions: FigureActions, at time: Double) -> FigurePose {
        stageFrame(parameters, actions, at: time)
    }
}

extension RigPoseSource: FigureMeshPoseSource {

    /// `pose(for:)`'s moving frames as mesh frames, branch by branch (the trigger table's cues, the actions, the drawn pose for a
    /// posture the skeleton does not walk, the stretch after a focus session with its hand-over, the walk), through the same caches.
    /// Keep the two dispatches alike: `RigPoseSourceMeshTests` (SceneRenderingTests) and `tools/figure-rig/app-probe/run.sh check`
    /// hold every branch's mesh frame to the strips' pose (the same parts in the same order with the same attachments, every
    /// rigid part's map its strip's). The Metal path asks only while the figure moves; a still stays on `Canvas`.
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
        guard let walk = Self.walk(for: request) else { return Self.drawnMesh(for: request) }
        if let clip = stretch, let end = request.focusEnd, end.isFinite, time >= end {
            return caches.withLock { $0.focusEndFrame(walk, end: end, at: time, clip: clip) }
        }
        return caches.withLock { $0.walkingFrame(walk, at: time) }
    }

    /// The PSD's drawn pose (`RestPoseProvider`) as a mesh frame, holding: it reads only the request's slope.
    static func drawnMesh(for request: FigurePoseRequest) -> FigureMeshPose? {
        FigureMesh.standard.frame(rigid: RestPoseProvider().pose(for: request)).map { FigureMeshPose(frame: $0, holds: true) }
    }
}
