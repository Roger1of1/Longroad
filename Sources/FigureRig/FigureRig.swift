import Foundation

/// The walking figure: the parts lab's skeleton (`lab/rig.js` on `claude/walk-lab`) ported to Swift. It turns animation time
/// and `WalkParameters` into a `FigurePose`, the illustrator's twenty parts as strips with their maps into figure space.
///
/// Time. The simulation steps at a fixed 240 Hz, as the lab's tools do, so its springs and follow-through come out the
/// same at any frame rate. `advance(to:)` integrates whole steps up to the requested time and `pose()` interpolates the
/// skeleton between the last two steps, so any frame time gets a smooth pose. Nothing in the module reads a clock or a random
/// source: the same parameters and the same sequence of times give the same poses, bit for bit.
///
/// Bodies. The rig walks one body (`FigureBody`): the reference figure by default, exactly as before bodies existed; another
/// body walks the same walk set on its own legs (the set's lengths scaled by its legs over the reference's), stands with its own
/// stand and lean, and is drawn in its own slots (`PartPose.image`). Its own default walk is `FigureBody.walking(_:)`.
///
/// ```swift
/// var rig = FigureRig(parameters: WalkParameters())
/// rig.advance(to: seconds)        // animation time, never decreasing
/// let pose = rig.pose()           // parts back to front, strips in figure space
/// ```
public struct FigureRig: Sendable {
    /// Simulation steps per second.
    public static let stepRate = 240.0
    /// How far (PSD px) a bending part's strip may stray from the lab's smooth deformation before it is split (see
    /// `StripLayout`). Smaller is closer and costs more strips.
    public static let defaultStripTolerance = StripLayout.defaultTolerance
    /// Cycles `settledPose` runs before it samples, so the springs settle into their periodic motion.
    public static let warmUpCycles = 4
    /// The longest stretch (s) that is simulated step by step. A longer gap (the app was away) moves the gait ahead at once
    /// and simulates only this last stretch, which settles the springs.
    public static let maxCatchUp = 2.0

    /// The walk. A change applies from the next step: the slope eases over about a third of a second, as in the lab; a new gait
    /// (the walk turning into the run, `WalkGait.run`, and back) eases in over `WalkSolver.gaitChange` (0.7 s) with the phase
    /// running on and the feet on the ground where they landed; the rest switches at once.
    public var parameters: WalkParameters {
        unsafeAddress { boxedParameters.address }
        unsafeMutableAddress { boxedParameters.uniqueAddress }
    }
    /// The strip tolerance (PSD px).
    public let stripTolerance: Double
    /// The animation time of the current pose (s).
    public private(set) var time: Double
    /// The body that walks.
    public let body: FigureBody

    private let startTime: Double
    private var state: WalkState {
        unsafeAddress { boxedState.address }
        unsafeMutableAddress { boxedState.uniqueAddress }
    }
    /// Steps simulated since `startTime`; `current` holds the joints after them, `previous` the step before.
    private var steps = 0
    private var previous: LabJoints {
        unsafeAddress { boxedPrevious.address }
        unsafeMutableAddress { boxedPrevious.uniqueAddress }
    }
    private var current: LabJoints {
        unsafeAddress { boxedCurrent.address }
        unsafeMutableAddress { boxedCurrent.uniqueAddress }
    }
    let layout: StripLayout

    // Small inline (12 November 2026): the walk's parameters, its state and the last two steps' joints live on the heap, each
    // in a copy-on-write box (`CopyOnWriteBox`) read and written in place through the properties above. At 1,776 bytes inline
    // the rig, and the pose source's walk around it (2,184), were copied into a stack temporary at every call on them in an
    // unoptimized build: some 40 KB in one frame of the focus-end path the Mac's 512 KB worker stack overflowed on. Every value
    // is as before.
    private var boxedParameters: CopyOnWriteBox<WalkParameters>
    private var boxedState: CopyOnWriteBox<WalkState>
    private var boxedPrevious: CopyOnWriteBox<LabJoints>
    private var boxedCurrent: CopyOnWriteBox<LabJoints>

    private static let defaultLayout = StripLayout(tolerance: defaultStripTolerance)
    /// The most steps the rig counts (2⁶², well inside `Int`).
    private static let maxSteps = Double(1 << 62)

    /// A rig of `body` at rest at `time`, about to start walking. `stripTolerance`: see `defaultStripTolerance` (at least
    /// 0.25 px).
    public init(parameters: WalkParameters = WalkParameters(), stripTolerance: Double = FigureRig.defaultStripTolerance, time: Double = 0,
                body: FigureBody = .reference) {
        self.init(parameters: parameters, stripTolerance: stripTolerance, time: time, body: body, keepsCorners: true)
    }

    /// `keepsCorners`: false for a still, which cuts one frame (`StripLayout.keepsCorners`).
    private init(parameters: WalkParameters, stripTolerance: Double, time: Double, body: FigureBody, keepsCorners: Bool) {
        boxedParameters = CopyOnWriteBox(wrappedValue: parameters)
        self.stripTolerance = max(0.25, stripTolerance)
        self.time = time
        self.body = body
        startTime = time
        layout = self.stripTolerance == Self.defaultStripTolerance && body.isReference && keepsCorners
            ? Self.defaultLayout : StripLayout(tolerance: self.stripTolerance, keepsCorners: keepsCorners, body: body)
        let start = WalkState(slopeDegrees: parameters.slopeDegrees)
        boxedState = CopyOnWriteBox(wrappedValue: start)
        var peek = start
        let joints: LabJoints = WalkSolver.step(&peek, parameters: parameters, dt: 0, skeleton: body.skeleton)
        boxedCurrent = CopyOnWriteBox(wrappedValue: joints)
        boxedPrevious = CopyOnWriteBox(wrappedValue: joints)
    }

    /// Moves the animation to `time` (s), integrating from the last time. An earlier time is ignored: the rig never runs
    /// backwards. So is a time the step count cannot hold (some 600 million years after the rig's start).
    public mutating func advance(to time: Double) {
        guard time.isFinite, time > self.time else { return }
        var target = (time - startTime) * Self.stepRate
        guard target.isFinite, target < Self.maxSteps else { return }
        self.time = time
        if abs(target - target.rounded()) < 1e-6 { target = target.rounded() }
        let needed = Int(target.rounded(.up))
        let dt = 1 / Self.stepRate
        let catchUp = Int(Self.maxCatchUp * Self.stepRate)
        if needed - steps > catchUp {
            let skipped = needed - steps - catchUp
            WalkSolver.fastForward(&state, parameters: parameters, steps: skipped, dt: dt, skeleton: body.skeleton)
            steps += skipped
        }
        while steps < needed {
            previous = current
            current = WalkSolver.step(&state, parameters: parameters, dt: dt, skeleton: body.skeleton)
            steps += 1
        }
    }

    /// The figure at the current time: every part once, back to front (another body: its slots, `PartPose.image`).
    public func pose() -> FigurePose {
        layout.pose(FigureSkin(joints: skeleton(), flex: parameters.flex, skeleton: body.skeleton))
    }

    /// The skeleton's joints at the current time, in figure space.
    public func joints() -> FigureJoints {
        FigureJoints(skeleton())
    }

    /// The gait phase at the current time, in [0, 1): 0 when the near heel strikes.
    public var phase: Double { skeleton().phase }

    /// Whether a change of gait is under way, or its feet are still anchored: the figure is not yet on its new gait's own steps.
    public var isChangingGait: Bool { isEasingGait || state.gait.anchored }

    /// Whether a change of gait is still easing the old gait into the new one (`WalkSolver.gaitChange`, 0.7 s from the change),
    /// or a new gait waits for the next step to start one.
    public var isEasingGait: Bool {
        state.gait.k < 1 || (state.gait.set.map { $0 != parameters.walkable.gait } ?? false)
    }

    /// The gait in force and a change of gait under way (tests).
    var gaitChange: WalkSolver.GaitState { state.gait }

    /// How far the figure has walked since the rig started, PSD px along the horizontal. Figure space travels with the hip,
    /// so a scene that keeps the feet planted moves the figure's origin by this much forward and `tan(slope)` times this much
    /// up the hill (or scrolls the ground by it). It grows by `parameters.distancePerCycle` each cycle (another body's:
    /// `body.distancePerCycle(parameters)`).
    public var distanceWalked: Double { skeleton().hip.x * RigSkeleton.unit }

    /// A still frame at gait `phase` (0 = near heel strike), for widgets and Reduce Motion: the walk run from rest for
    /// `warmUpCycles` cycles, so the springs have settled, then sampled.
    public static func settledPose(phase: Double, parameters: WalkParameters, stripTolerance: Double = FigureRig.defaultStripTolerance,
                                   body: FigureBody = .reference) -> FigurePose {
        var rig = FigureRig(parameters: parameters, stripTolerance: stripTolerance, time: 0, body: body, keepsCorners: false)
        rig.advance(to: (Double(warmUpCycles) + phase - phase.rounded(.down)) * parameters.cycleDuration)
        return rig.pose()
    }

    /// The joints at the current time: the last step's, or between the last two steps.
    func skeleton() -> LabJoints {
        guard steps > 0 else { return current }
        let t = (time - startTime) * Self.stepRate - Double(steps - 1)
        if t >= 1 { return current }
        if t <= 0 { return previous }
        return LabJoints.interpolate(previous, current, t)
    }
}

extension FigurePart {
    /// The part's box in the PSD (px). Its image covers exactly this rectangle, so a strip's source rect (part space, at the
    /// PSD's scale) scales to a bundled image by the image's size over `artBox`'s.
    public var artBox: RigRect { FigureRigArt.box(self) }
}
