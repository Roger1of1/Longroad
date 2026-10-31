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
/// - **The stretch at a focus session's end** (Roger, 30 October 2026: "a stretch when a focus session ends, then the figure
///   walks on"): a moving walk whose request carries the session's end (`focusEnd`, the app screen's
///   `SceneRenderContext.focusEnd`) shows, from that moment, the clip player (`FigureActionPlayer`) standing with
///   `FigureActionClips.stretch` queued and the walk asked for after it: the stretch (3 s), then one step into the walk. Where
///   that step lands (`Handover`, about 3.6 s after the end for the normal walk) a rig starts at the player's gait phase and
///   blends in over `Handover.blend` (their bodies agree; the scarf and the follow-through do not), and from then on the
///   figure walks as before. Determinism: these frames are a function of the walk and the time since the session's end alone
///   (`Stretch` runs the player on that time and starts it again from the end for an earlier time; the rig after it starts
///   from the hand-over, `Walk.anchor`, not from when it was first asked for). Only walking stretches: the scene's other
///   postures after a session (standing, reading, resting) keep the drawn pose, which the stretch could not end in without a
///   cut. Widgets and Reduce Motion (stills) never stretch.
/// - **Still** (`time` nil: widgets, Reduce Motion, the onboarding example): the settled walk at `stillPhase`, computed once per
///   walk and phase.
/// - The caches keep the `rigCapacity`, `stretchCapacity` and `stillCapacity` most recently used entries, behind one lock: the
///   protocol is `Sendable`, a walking pose takes a fraction of a millisecond and a stretching one about a millisecond.
final class RigPoseSource: FigurePoseSource {

    /// How far a bending part's strip may stray from the lab's deformation (PSD px). 3 px: about 195 strips a pose for the
    /// normal walk (2 px: about 260; 4 px: about 165), and 3 PSD px is 0.3 pt on Home, a third of the smallest device pixel.
    static let stripTolerance: Double = 3
    /// The gait phase of a still: 0, the near heel striking with the stride at its widest (the walk's contact pose), as the
    /// illustrator drew the figure.
    static let stillPhase: Double = 0
    static let rigCapacity = 4
    static let stretchCapacity = 2
    static let stillCapacity = 16
    /// The seed of the clip player's blinks and breaths: fixed, so every device and view stretches alike.
    static let actionSeed: UInt32 = 1

    /// The clip played at a focus session's end; nil: the figure only walks.
    let stretch: FigureClip?
    private let caches = Mutex(Caches())

    init(stretch: FigureClip? = FigureActionClips.stretch) {
        self.stretch = stretch
    }

    func pose(for request: FigurePoseRequest) -> FigurePose {
        guard let walk = Self.walk(for: request) else { return RestPoseProvider().pose(for: request) }
        if let time = request.time, time.isFinite {
            if let clip = stretch, let end = request.focusEnd, end.isFinite, time >= end {
                return caches.withLock { $0.focusEndPose(walk, end: end, at: time, clip: clip) }
            }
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

    /// The rigs, the stretches and the stills, most recently used last; and when each walk hands over after its stretch.
    struct Caches: Sendable {
        var walks: [Walk] = []
        var stretches: [Stretch] = []
        var stills: [Still] = []
        var handovers: [(parameters: WalkParameters, handover: Handover?)] = []

        mutating func walkingPose(_ parameters: WalkParameters, at time: Double) -> FigurePose {
            var walk: Walk
            if let index = walks.firstIndex(where: { $0.parameters == parameters }) {
                walk = walks.remove(at: index)
            } else {
                // A new body, spirit or slope (a data refresh while Home is open) takes over from the walk shown last at the
                // phase that walk has reached, so the figure walks on instead of snapping back to the contact pose.
                walk = Walk(parameters: parameters, firstTime: time, phase: walks.last?.phase(at: time) ?? 0)
            }
            return show(&walk, at: time)
        }

        /// A walking pose at `time`, on or after a focus session's `end`: the stretch from `end`, the walk blending in from the
        /// hand-over, then the walk.
        mutating func focusEndPose(_ parameters: WalkParameters, end: Double, at time: Double, clip: FigureClip) -> FigurePose {
            let elapsed: Double = time - end
            guard let handover = handover(parameters, clip: clip) else { return walkingPose(parameters, at: time) }
            if elapsed < handover.elapsed {
                return stretching(parameters, end: end, clip: clip) { $0.pose(at: elapsed) }
            }
            let blended: Double = (elapsed - handover.elapsed) / Handover.blend
            // Through the blend the rig must not be ahead of the frame at all (its frames, too, follow from the time alone);
            // after it, the walk's own rule (`Walk.clockSetBack`).
            var walk: Walk
            if let index = walks.firstIndex(where: { $0.parameters == parameters && $0.anchor == end }),
               blended < 1 ? walks[index].rig.time <= time : !walks[index].isAhead(of: time) {
                walk = walks.remove(at: index)
            } else {
                walks.removeAll { $0.parameters == parameters }
                if let last = walks.last, last.anchor == end {
                    // A new body, spirit or slope after the hand-over: walk on at the phase shown, as `walkingPose` does.
                    walk = Walk(parameters: parameters, firstTime: time, phase: last.phase(at: time), anchor: end)
                } else {
                    // The walk the stretch hands over to: from the hand-over, at the phase the player's walk had reached there.
                    // Brought to the hand-over first, so its first seconds are the same whenever it is first asked for.
                    walk = Walk(parameters: parameters, firstTime: end + handover.elapsed, phase: handover.phase, anchor: end)
                    walk.advance(to: end + handover.elapsed)
                }
            }
            guard blended < 1 else { return show(&walk, at: time) }
            walk.advance(to: time)
            let rig: FigureRig = walk.rig
            let pose: FigurePose = stretching(parameters, end: end, clip: clip) {
                $0.pose(at: elapsed, handingOverTo: rig, weight: Handover.ease(blended))
            }
            keep(walk)
            return pose
        }

        /// `body` on the stretch after `end` for `parameters` (made when it is not kept), kept as the most recently used.
        private mutating func stretching(
            _ parameters: WalkParameters, end: Double, clip: FigureClip, _ body: (inout Stretch) -> FigurePose
        ) -> FigurePose {
            var stretch: Stretch
            if let index = stretches.firstIndex(where: { $0.parameters == parameters && $0.end == end }) {
                stretch = stretches.remove(at: index)
            } else {
                stretch = Stretch(parameters: parameters, end: end, clip: clip)
            }
            let pose: FigurePose = body(&stretch)
            stretches.append(stretch)
            if stretches.count > RigPoseSource.stretchCapacity { stretches.removeFirst(stretches.count - RigPoseSource.stretchCapacity) }
            return pose
        }

        /// The pose of `walk` at `time`, keeping it as the most recently used walk.
        private mutating func show(_ walk: inout Walk, at time: Double) -> FigurePose {
            let pose: FigurePose = walk.pose(at: time)
            keep(walk)
            return pose
        }

        private mutating func keep(_ walk: Walk) {
            walks.append(walk)
            if walks.count > RigPoseSource.rigCapacity { walks.removeFirst(walks.count - RigPoseSource.rigCapacity) }
        }

        /// When the walk takes over from the stretch: a function of the walk alone, found once by running the player.
        mutating func handover(_ parameters: WalkParameters, clip: FigureClip) -> Handover? {
            if let known = handovers.first(where: { $0.parameters == parameters }) { return known.handover }
            let found: Handover? = Handover.find(parameters, clip: clip)
            handovers.append((parameters, found))
            if handovers.count > RigPoseSource.rigCapacity { handovers.removeFirst(handovers.count - RigPoseSource.rigCapacity) }
            return found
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
        /// The focus session's end (s) whose stretch this walk follows, or nil for a walk started on its first request.
        let anchor: Double?
        private(set) var rig: FigureRig
        private var latest: (time: Double, pose: FigurePose)?

        /// Already walking at `firstTime`, at gait `phase` (0: the near heel striking): started `FigureRig.warmUpCycles` cycles
        /// and `phase` of one earlier.
        init(parameters: WalkParameters, firstTime: Double, phase: Double = 0, anchor: Double? = nil) {
            self.parameters = parameters
            self.anchor = anchor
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

        /// Whether `time` lies so far before the rig's that the walk would start again (`clockSetBack`).
        func isAhead(of time: Double) -> Bool { time < rig.time - Self.clockSetBack }

        /// Moves the rig to `time`. The rig never runs backwards: a clock set back (by hand, or corrected by the network) would
        /// hold the figure still until it caught up, so the walk starts again where the figure is in its step.
        mutating func advance(to time: Double) {
            if isAhead(of: time) {
                self = Walk(parameters: parameters, firstTime: time, phase: rig.phase)
            }
            rig.advance(to: time)
        }

        mutating func pose(at time: Double) -> FigurePose {
            advance(to: time)
            if let latest, latest.time == rig.time { return latest.pose }
            let pose: FigurePose = rig.pose()
            latest = (rig.time, pose)
            return pose
        }
    }

    /// The stretch after one focus session's end: the clip player standing with the stretch queued and the walk asked for after
    /// it (`player(_:clip:)`), run on the time since the end. Its frames depend on that time alone: the player steps at a fixed
    /// 240 Hz and is advanced at most a second at a time (it pauses over a longer gap, `FigureActionPlayer.maxCatchUp`), and a
    /// time before the one it shows starts it again from the end.
    struct Stretch: Sendable {
        let parameters: WalkParameters
        /// The session's end (s on the renderer's clock).
        let end: Double
        private let start: FigureActionPlayer
        private var player: FigureActionPlayer
        /// The time since the end the player shows.
        private var shown: Double = 0
        private var latest: (elapsed: Double, pose: FigurePose)?

        init(parameters: WalkParameters, end: Double, clip: FigureClip) {
            self.parameters = parameters
            self.end = end
            start = Self.player(parameters, clip: clip)
            player = start
        }

        /// The player at the session's end: standing at the origin with the near foot in front (as a new player stands), the
        /// stretch queued, the walk asked for once it is done (`FigureActionPlayer.walk()`: one step into the walk), its clock at 0.
        static func player(_ parameters: WalkParameters, clip: FigureClip) -> FigureActionPlayer {
            var player = FigureActionPlayer(
                parameters: parameters, clips: [clip], options: .init(seed: RigPoseSource.actionSeed),
                stripTolerance: RigPoseSource.stripTolerance
            )
            player.play(clip.name)
            player.walk()
            player.advance(to: 0)
            return player
        }

        /// Advances `player` from `from` to `to` (s since the end), at most a second a call, and returns the events.
        @discardableResult
        static func run(_ player: inout FigureActionPlayer, from: Double, to: Double) -> [FigureActionPlayer.Event] {
            var events: [FigureActionPlayer.Event] = []
            var time: Double = from
            while time < to {
                time = min(to, time + 1)
                events += player.advance(to: time)
            }
            return events
        }

        /// The figure `elapsed` seconds after the end: figure space's origin under the player's root, which is the hip's ground
        /// point at the end and while it walks (`FigureOrigin`).
        mutating func pose(at elapsed: Double) -> FigurePose {
            pose(at: elapsed) { $0.pose() }
        }

        /// The figure `elapsed` seconds after the end, `weight` of the way to `rig`'s walk (the hand-over).
        mutating func pose(at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> FigurePose {
            pose(at: elapsed) { $0.pose(handingOverTo: rig, weight: weight) }
        }

        /// What `make` draws from the player at `elapsed`; the same time asked again gives the same pose.
        private mutating func pose(at elapsed: Double, _ make: (FigureActionPlayer) -> FigurePose) -> FigurePose {
            if let latest, latest.elapsed == elapsed { return latest.pose }
            if elapsed < shown {
                player = start
                shown = 0
            }
            Self.run(&player, from: shown, to: elapsed)
            shown = elapsed
            let pose: FigurePose = make(player)
            latest = (elapsed, pose)
            return pose
        }
    }

    /// When the walk takes over from the stretch, in seconds after the session's end, and at which gait phase: where the
    /// player's step into the walk lands (its `walking` event), the rig starts at the player's phase and blends in over `blend`.
    /// A function of the walk alone.
    struct Handover: Sendable, Equatable {
        /// How long (s) the rig's walk blends in over the player's: about half a step of the normal walk.
        static let blend: Double = 0.5
        /// The longest the stretch and the step may take (s) before the stretch is given up (a clip that never ends).
        static let longest: Double = 20

        let elapsed: Double
        let phase: Double

        /// Runs the player step by step from the session's end to where its step into the walk lands.
        static func find(_ parameters: WalkParameters, clip: FigureClip) -> Handover? {
            var player = Stretch.player(parameters, clip: clip)
            let rate: Double = FigureActionPlayer.stepRate
            for step in 1...Int(longest * rate) {
                let elapsed: Double = Double(step) / rate
                let events: [FigureActionPlayer.Event] = player.advance(to: elapsed)
                if events.contains(where: { $0.name == "walking" && $0.source == "locomotion" }) {
                    return Handover(elapsed: elapsed, phase: player.joints().phase)
                }
            }
            return nil
        }

        /// The blend's ease: smootherstep, so the hand-over starts and ends at rest.
        static func ease(_ x: Double) -> Double {
            let t: Double = min(max(x, 0), 1)
            return t * t * t * (t * (6 * t - 15) + 10)
        }
    }

    /// A settled still.
    struct Still: Sendable {
        let parameters: WalkParameters
        let phase: Double
        let pose: FigurePose
    }
}
