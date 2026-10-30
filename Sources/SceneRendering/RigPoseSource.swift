import FigureRig
import Foundation
import SceneEngine
import Synchronization

/// The walking figure's poses from the skeleton (`FigureRig`, the parts lab ported; walk set C, Roger's choice of 28 October
/// 2026): the app's `FigurePoseSources.current`.
///
/// - **Mapping** (`walk(for:)`, pure): only walking is walked. Body and spirit go to the rig by the spec's own quantities, which
///   are the rig's: κ (the spine's lean as a share of `SceneConstants.Scene.Body.spineMaxDegrees`, 40°) and σ (the stride)
///   from `BodyShape`; head pitch, foot lift and cadence from `Spirit`, the same values the lab's `BODY` and `SPIRIT` rows hold.
///   The slope is the layout's screen angle. Every value is clamped to a range the walk is made for, and a value that is not
///   finite takes the level body's or Steady's. The five-piece figure carried κ as one lean of the whole upper body
///   (`SceneTheme.Placeholder.leanPerSpineDegree`) and spirit as a head turn, a bob and a breath; the rig spreads κ over hip,
///   mid-spine and neck and walks the spirit in its gait, so none of those placeholder factors applies.
/// - **Other postures** (standing, running, reading, resting): the skeleton walks only, so they keep the PSD's drawn pose
///   (`RestPoseProvider`), the reading book included, until the illustrator paints them and the rig learns them. Its origin is
///   the walk's, the ground under the hip (`FigureOrigin`), so a posture change does not move the figure along the ground.
/// - **Moving** (`time` set): one rig per walk, advanced to the request's time (seconds since the reference date, the same
///   clock for every view, so a walk shared by two views is one figure). A new rig starts `FigureRig.warmUpCycles` cycles before
///   its first request, so the figure is already walking, springs settled, when it first shows, at the phase the walk shown
///   last had reached (a new body, spirit or slope does not restart the step). A time a little earlier than the rig's gives
///   the rig's latest pose; a clock set back by more than `Walk.clockSetBack` starts the walk again at the phase it was at.
///   The latest pose is kept with its time, so views asking for the same frame share it.
/// - **Still** (`time` nil: widgets, Reduce Motion, the onboarding example): the settled walk at `stillPhase`, computed once per
///   walk and phase.
/// - The caches keep the `rigCapacity` and `stillCapacity` most recently used entries, behind one lock: the protocol is
///   `Sendable`, and a pose takes a fraction of a millisecond.
final class RigPoseSource: FigurePoseSource {

    /// How far a bending part's strip may stray from the lab's deformation (PSD px). 3 px: about 195 strips a pose for the
    /// normal walk (2 px: about 260; 4 px: about 165), and 3 PSD px is 0.3 pt on Home, a third of the smallest device pixel.
    static let stripTolerance: Double = 3
    /// The gait phase of a still: 0, the near heel striking with the stride at its widest (the walk's contact pose), as the
    /// illustrator drew the figure.
    static let stillPhase: Double = 0
    static let rigCapacity = 4
    static let stillCapacity = 16

    private let caches = Mutex(Caches())

    func pose(for request: FigurePoseRequest) -> FigurePose {
        guard let walk = Self.walk(for: request) else { return RestPoseProvider().pose(for: request) }
        if let time = request.time, time.isFinite {
            return caches.withLock { $0.walkingPose(walk, at: time) }
        }
        return caches.withLock { $0.stillPose(walk, phase: Self.stillPhase) }
    }

    /// The walk for a request, or nil for a posture the skeleton does not walk yet.
    static func walk(for request: FigurePoseRequest) -> WalkParameters? {
        let parameters: SceneParameters = request.parameters
        guard parameters.posture == .walking else { return nil }
        let level: BodyShape = .level
        let steady: Spirit = SceneConstants.Scene.SpiritByTier.steady
        return WalkParameters(
            spineCurvature: clamp(parameters.body.spineCurvature, to: 0...1, otherwise: level.spineCurvature),
            strideScale: clamp(parameters.body.strideScale, to: 0.5...1.5, otherwise: level.strideScale),
            headPitchDegrees: clamp(parameters.spirit.headPitchDegrees, to: -15...15, otherwise: steady.headPitchDegrees),
            footLift: clamp(parameters.spirit.footLift, to: 0...1, otherwise: steady.footLift),
            cadenceScale: clamp(parameters.spirit.cadenceScale, to: 0.5...1.5, otherwise: steady.cadenceScale),
            slopeDegrees: slopeDegrees(for: request)
        )
    }

    /// The ground's slope a pose stands on (degrees): the layout's, clamped to a range the walk is made for, level when it is not
    /// finite. The drawn pose reads it too (`RestPoseProvider`), so both stand on the same ground.
    static func slopeDegrees(for request: FigurePoseRequest) -> Double {
        clamp(request.slopeDegrees, to: -30...30, otherwise: 0)
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>, otherwise fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    /// The rigs and the stills, most recently used last.
    struct Caches: Sendable {
        var walks: [Walk] = []
        var stills: [Still] = []

        mutating func walkingPose(_ parameters: WalkParameters, at time: Double) -> FigurePose {
            var walk: Walk
            if let index = walks.firstIndex(where: { $0.parameters == parameters }) {
                walk = walks.remove(at: index)
            } else {
                // A new body, spirit or slope (a data refresh while Home is open) takes over from the walk shown last at the
                // phase that walk has reached, so the figure walks on instead of snapping back to the contact pose.
                walk = Walk(parameters: parameters, firstTime: time, phase: walks.last?.phase(at: time) ?? 0)
            }
            let pose: FigurePose = walk.pose(at: time)
            walks.append(walk)
            if walks.count > RigPoseSource.rigCapacity { walks.removeFirst(walks.count - RigPoseSource.rigCapacity) }
            return pose
        }

        mutating func stillPose(_ parameters: WalkParameters, phase: Double) -> FigurePose {
            let still: Still
            if let index = stills.firstIndex(where: { $0.parameters == parameters && $0.phase == phase }) {
                still = stills.remove(at: index)
            } else {
                let pose = FigureRig.settledPose(phase: phase, parameters: parameters, stripTolerance: RigPoseSource.stripTolerance)
                still = Still(parameters: parameters, phase: phase, pose: pose)
            }
            stills.append(still)
            if stills.count > RigPoseSource.stillCapacity { stills.removeFirst(stills.count - RigPoseSource.stillCapacity) }
            return still.pose
        }
    }

    /// One walk's rig and its latest pose.
    struct Walk: Sendable {
        /// How far (s) the clock may go back before the walk starts again: a request a frame or two behind gets the latest pose.
        static let clockSetBack: Double = 1

        let parameters: WalkParameters
        private var rig: FigureRig
        private var latest: (time: Double, pose: FigurePose)?

        /// Already walking at `firstTime`, at gait `phase` (0: the near heel striking): started `FigureRig.warmUpCycles` cycles
        /// and `phase` of one earlier.
        init(parameters: WalkParameters, firstTime: Double, phase: Double = 0) {
            self.parameters = parameters
            let cycles: Double = Double(FigureRig.warmUpCycles) + (phase.isFinite ? phase : 0)
            let start: Double = firstTime - cycles * parameters.cycleDuration
            rig = FigureRig(parameters: parameters, stripTolerance: RigPoseSource.stripTolerance, time: start)
        }

        /// The gait phase the walk shows at `time`, in [0, 1): the rig's, moved on at the walk's cadence to a later time.
        func phase(at time: Double) -> Double {
            let ahead: Double = max(time - rig.time, 0) / parameters.cycleDuration
            let phase: Double = (rig.phase + ahead).truncatingRemainder(dividingBy: 1)
            return phase.isFinite ? phase : 0
        }

        mutating func pose(at time: Double) -> FigurePose {
            // The rig never runs backwards: a clock set back (by hand, or corrected by the network) would hold the figure
            // still until it caught up. Start again where the figure is in its step.
            if time < rig.time - Self.clockSetBack {
                self = Walk(parameters: parameters, firstTime: time, phase: rig.phase)
            }
            rig.advance(to: time)
            if let latest, latest.time == rig.time { return latest.pose }
            let pose: FigurePose = rig.pose()
            latest = (rig.time, pose)
            return pose
        }
    }

    /// A settled still.
    struct Still: Sendable {
        let parameters: WalkParameters
        let phase: Double
        let pose: FigurePose
    }
}
