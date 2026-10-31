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
///   (`RestPoseProvider`), the reading book included, until the illustrator paints them and the rig learns them.
/// - **Moving** (`time` set): one rig per walk, advanced to the request's time (seconds since the reference date, the same
///   clock for every view, so a walk shared by two views is one figure). A new rig starts `FigureRig.warmUpCycles` cycles before
///   its first request, so the figure is already walking, springs settled, when it first shows; a time earlier than the rig's
///   gives the rig's latest pose. The latest pose is kept with its time, so views asking for the same frame share it.
/// - **Still** (`time` nil: widgets, Reduce Motion, the onboarding example): the settled walk at `stillPhase`, computed once per
///   walk and phase.
/// - **Actions** (31 October 2026; the figure-animation handoff, backlog item 4): a moving request with `actions` (a DEBUG
///   preview), or a standing figure once the product's trigger table is on (`triggers`, from `FigurePoseSources.triggers`, nil
///   until Roger decides), is played by a `FigureActionStage` (the action player, or the director over it) whatever the
///   posture: one stage per walk and actions, advanced to the request's time, its pose placed where the player's root is so
///   planted feet do not slide, cut within `stripBudget` (a seated pose at the walk's 3 px costs about twice the walk's strips).
///   Without actions every path above is as it was, bit for bit; a still is a still either way.
/// - The caches keep the `rigCapacity`, `stillCapacity` and `stageCapacity` most recently used entries, behind one lock: the
///   protocol is `Sendable`, and a pose takes a fraction of a millisecond.
final class RigPoseSource: FigurePoseSource {

    /// How far a bending part's strip may stray from the lab's deformation (PSD px). 3 px: about 195 strips a pose for the
    /// normal walk (2 px: about 260; 4 px: about 165), and 3 PSD px is 0.3 pt on Home, a third of the smallest device pixel.
    static let stripTolerance: Double = 3
    /// Actions' strips (`FigureStripBudget`): at the walk's 3 px, unless a pose needs more than 260 strips (the walk's most is
    /// about 220; seated poses 350–630), which is then cut at 6 px (seated: 210–350) until a pose at 6 px needs fewer than 150
    /// (the stand needs about 110 there). Measured with `tools/figure-rig/app-probe/run.sh clips`.
    static let stripBudget = FigureStripBudget(fine: stripTolerance, coarse: 6, high: 260, low: 150)
    /// The gait phase of a still: 0, the near heel striking with the stride at its widest (the walk's contact pose), as the
    /// illustrator drew the figure.
    static let stillPhase: Double = 0
    static let rigCapacity = 4
    static let stillCapacity = 16
    static let stageCapacity = 2
    /// How long a cue (`FigureActionTriggers.Cue`) waits for a standing figure to play it (s).
    static let cueLifetime: Double = 10

    /// The product's trigger table for the standing figure, or nil (none).
    let triggers: FigureActionTriggers?
    private let caches = Mutex(Caches())

    init(triggers: FigureActionTriggers? = nil) {
        self.triggers = triggers
    }

    func pose(for request: FigurePoseRequest) -> FigurePose {
        if let time = request.time, time.isFinite {
            if let triggers {
                let seated: Bool = request.parameters.posture == .reading
                caches.withLock { $0.observe(time: time, focusActive: request.focusActive, seated: seated, triggers: triggers) }
            }
            if let actions = actions(for: request) {
                return caches.withLock { $0.stagePose(Self.parameters(for: request), actions, at: time) }
            }
        }
        guard let walk = Self.walk(for: request) else { return RestPoseProvider.pose }
        if let time = request.time, time.isFinite {
            return caches.withLock { $0.walkingPose(walk, at: time) }
        }
        return caches.withLock { $0.stillPose(walk, phase: Self.stillPhase) }
    }

    /// What a moving request plays: its own actions (a DEBUG preview), else the trigger table while the figure stands; nil, the
    /// walk and the drawn pose.
    func actions(for request: FigurePoseRequest) -> FigureActions? {
        if let actions = request.actions { return actions }
        guard let triggers, request.parameters.posture == .standing else { return nil }
        return FigureActions(program: .triggers(triggers), freezeAt: nil)
    }

    /// The walk for a request, or nil for a posture the skeleton does not walk yet.
    static func walk(for request: FigurePoseRequest) -> WalkParameters? {
        guard request.parameters.posture == .walking else { return nil }
        return parameters(for: request)
    }

    /// The body, spirit and slope a request gives the skeleton, whatever its posture (the walk's, and the actions').
    static func parameters(for request: FigurePoseRequest) -> WalkParameters {
        let parameters: SceneParameters = request.parameters
        let level: BodyShape = .level
        let steady: Spirit = SceneConstants.Scene.SpiritByTier.steady
        return WalkParameters(
            spineCurvature: clamp(parameters.body.spineCurvature, to: 0...1, otherwise: level.spineCurvature),
            strideScale: clamp(parameters.body.strideScale, to: 0.5...1.5, otherwise: level.strideScale),
            headPitchDegrees: clamp(parameters.spirit.headPitchDegrees, to: -15...15, otherwise: steady.headPitchDegrees),
            footLift: clamp(parameters.spirit.footLift, to: 0...1, otherwise: steady.footLift),
            cadenceScale: clamp(parameters.spirit.cadenceScale, to: 0.5...1.5, otherwise: steady.cadenceScale),
            slopeDegrees: clamp(request.slopeDegrees, to: -30...30, otherwise: 0)
        )
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>, otherwise fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    /// The rigs, the stills and the stages, most recently used last.
    struct Caches: Sendable {
        var walks: [Walk] = []
        var stills: [Still] = []
        var stages: [Staged] = []
        /// The trigger table's cues found in the requests (`observe`), waiting for a standing figure to play them.
        var cues: [(cue: FigureActionTriggers.Cue, time: Double)] = []
        var cueDetector: FigureCueDetector?

        mutating func walkingPose(_ parameters: WalkParameters, at time: Double) -> FigurePose {
            var walk: Walk
            if let index = walks.firstIndex(where: { $0.parameters == parameters }) {
                walk = walks.remove(at: index)
            } else {
                walk = Walk(parameters: parameters, firstTime: time)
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

        mutating func stagePose(_ parameters: WalkParameters, _ actions: FigureActions, at time: Double) -> FigurePose {
            var staged: Staged
            if let index = stages.firstIndex(where: { $0.parameters == parameters && $0.actions == actions }) {
                staged = stages.remove(at: index)
            } else {
                staged = Staged(parameters: parameters, actions: actions, firstTime: time)
            }
            if case .triggers = actions.program {
                cues.removeAll { time - $0.time > RigPoseSource.cueLifetime || $0.time > time }
                for (cue, _) in cues { staged.cue(cue) }
                cues = []
            }
            let pose: FigurePose = staged.pose(at: time)
            stages.append(staged)
            if stages.count > RigPoseSource.stageCapacity { stages.removeFirst(stages.count - RigPoseSource.stageCapacity) }
            return pose
        }

        /// Finds the trigger table's cues in a moving request.
        mutating func observe(time: Double, focusActive: Bool, seated: Bool, triggers: FigureActionTriggers) {
            if cueDetector?.longSeatedSeconds != triggers.longSeatedSeconds {
                cueDetector = FigureCueDetector(longSeatedSeconds: triggers.longSeatedSeconds)
            }
            for cue in cueDetector!.observe(time: time, focusActive: focusActive, seated: seated) {
                cues.append((cue, time))
            }
        }
    }

    /// One walk's rig and its latest pose.
    struct Walk: Sendable {
        let parameters: WalkParameters
        private var rig: FigureRig
        private var latest: (time: Double, pose: FigurePose)?

        /// Already walking at `firstTime`: started `FigureRig.warmUpCycles` cycles earlier.
        init(parameters: WalkParameters, firstTime: Double) {
            self.parameters = parameters
            let start: Double = firstTime - Double(FigureRig.warmUpCycles) * parameters.cycleDuration
            rig = FigureRig(parameters: parameters, stripTolerance: RigPoseSource.stripTolerance, time: start)
        }

        mutating func pose(at time: Double) -> FigurePose {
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

    /// One figure's actions (`FigureActionStage`), its strip budget and its latest pose.
    struct Staged: Sendable {
        let parameters: WalkParameters
        let actions: FigureActions
        private(set) var stage: FigureActionStage
        private var budget: FigureStripBudget = RigPoseSource.stripBudget
        private var latest: (time: Double, pose: FigurePose)?

        /// Starting at `firstTime`, with the bundled clips and state table.
        init(parameters: WalkParameters, actions: FigureActions, firstTime: Double) {
            self.parameters = parameters
            self.actions = actions
            stage = FigureActionStage(
                program: actions.program, parameters: parameters, clips: .bundled, states: FigureStates.bundled,
                stripTolerance: RigPoseSource.stripTolerance, time: firstTime, freezeAt: actions.freezeAt
            )
        }

        mutating func cue(_ cue: FigureActionTriggers.Cue) {
            stage.cue(cue)
        }

        mutating func pose(at time: Double) -> FigurePose {
            stage.advance(to: time)
            if let latest, latest.time == stage.time { return latest.pose }
            let now: FigureActionStage = stage
            let pose: FigurePose = budget.pose { now.pose(stripTolerance: $0) }
            latest = (now.time, pose)
            return pose
        }
    }
}
