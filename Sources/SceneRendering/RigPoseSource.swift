import FigureRig
import Foundation
import SceneEngine
import Synchronization

/// The walking figure's poses from the skeleton (`FigureRig`, the parts lab ported; walk set C, Roger's choice of 28 October
/// 2026): the app's `FigurePoseSources.current`.
///
/// - **Mapping** (`walk(for:)`, pure): the postures the manifest walks (walking; running takes the same mapping with the run's
///   gait). Body and spirit go to the rig by the spec's own quantities, which are the rig's: κ (the spine's lean as a share of
///   `SceneConstants.Scene.Body.spineMaxDegrees`, 40°) and σ (the stride) from `BodyShape`; head pitch, foot lift and cadence from `Spirit`, the same values the lab's `BODY` and `SPIRIT` rows hold.
///   The slope is the layout's screen angle. Every value is clamped to a range the walk is made for, and a value that is not
///   finite takes the level body's or Steady's. The five-piece figure carried κ as one lean of the whole upper body
///   (`SceneTheme.Placeholder.leanPerSpineDegree`) and spirit as a head turn, a bob and a breath; the rig spreads κ over hip,
///   mid-spine and neck and walks the spirit in its gait, so none of those placeholder factors applies.
/// - **Postures, by data** (`postures`, FigureRig's `FigurePostures`: the postures manifest, `Resources/postures.json`, 3 November
///   2026): each of the scene's postures plays the walk, the PSD's drawn pose (`RestPoseProvider`, the reading book included),
///   or clips on a stage (`FigureActionStage`'s `posture` program: an enter clip, a held loop, an exit clip; its still from a
///   clip). Since 4 November 2026 (Roger: "全面开干") the bundled manifest has standing breathe (the cyclic `idle_breathe`, with
///   the layered idle); since 9 November 2026 resting and reading sit on the ground (`sit_ground_down`, then `sit_ground_idle`
///   or `read_ground_idle` with the book, then `sit_ground_up`), the hips on the slope behind the feet, and each posture of
///   clips plays its own trigger table over its hold (`triggers`; Roger: "现在首页还是没在动，你尝试让它动起来我看看"). No bundled
///   posture draws the drawn pose any more; a manifest that names it gets the PSD's pose, whose origin is the walk's, the ground
///   under the hip (`FigureOrigin`). New postures are clip files and a manifest entry.
/// - **Running** (9 November 2026, Roger: "全面开干", "继续优化"; the manifest's `run`): the procedural run, FigureRig's walk with
///   `WalkGait.run`, on the same rigs and caches as the walk. A change between walking and running while the figure is on screen
///   is a change of gait on the rig shown (`Walk.changeGait(to:at:)`): the old gait eases into the new one over
///   `WalkSolver.gaitChange` (0.7 s), the phase running on and the feet on the ground where they landed, instead of a second rig
///   blended in over it. Leaving the run for another posture first slows it to the walk on its own rig, then blends as the walk
///   does (`Transition`); coming into the run from another posture blends into a walk that speeds up into the run. Stills draw
///   the settled run mid-flight (`runStillPhase`). (A manifest may still have running play the walk, `FigurePostures
///   .walkingPostures`, as Release's did for a day before the run cycle; it then walks and stretches as walking does.)
/// - **Posture changes blend** (`blendsPostures`, 3 November 2026): when the posture a moving request plays changes while the
///   old one is on screen, the old one is first let go (a posture's stage releases its hold and plays its exit clip, until the
///   figure stands), then the two skeletons are mixed joint by joint over `Handover.blend` with `Handover.ease`
///   (`FigureRigFrame.blended`; the drawn pose as a skeleton, `FigureRigFrame.drawn`), as the stretch's hand-over and a walk's
///   change of body are; the cut it replaces moved the hip 16–48 PSD px (1.5–4.5 pt) in one frame. A blend draws every part's
///   own art; a change into or out of the stretch at a focus session's end still cuts. Stills never blend.
/// - **Level changes are bridged, and a change nobody watched is not acted out** (13 November 2026, Roger: "走着走着突然蹲下来，就是
///   非常不自然"): a walk (or a run, slowed to the walk first) changing to a posture of clips hands the stride to the posture's stage,
///   which starts walking in place at the rig's phase and stops on a planted foot before it stands a beat and lowers itself
///   (`FigureActionStage.Entry.walking`); a posture of clips changing to the walk rises, stands a beat, takes one step
///   (`Caches.stepsOff`) and the rig takes over at that step's phase (`Caches.seedWalk`), blended over `Handover.blend`. When no frame
///   was asked for within `Walk.showing` (a cold launch, the app back from the background, a sheet closing over the picture), a
///   stage made now begins in its posture (`FigureActionStage.Entry.settled`) and a change under way is over.
/// - **Settled** (`isSettled(_:)`, 3 November 2026): a moving drawn pose with no posture change under way does not move, so the
///   clock holds its frame instead of asking 30 times a second (`SceneAnimationHold`). The first request after the hold says so
///   (`resumesHold`), and the drawn pose then counts as shown until that request. So a posture change that follows the hold
///   blends from it, as one did when every frame was asked for. The `Canvas` path and the Metal path share the dispatch and
///   this rule (`movingFrame(for:at:)`, 8 November 2026).
/// - **Moving** (`time` set): one rig per walk, advanced to the request's time (seconds since the reference date, the same
///   clock for every view, so a walk shared by two views is one figure). A new rig starts `FigureRig.warmUpCycles` cycles before
///   its first request, so the figure is already walking, springs settled, when it first shows, at the phase the walk shown
///   last had reached (a new body, spirit or slope does not restart the step). Such a new walk blends in over the walk shown
///   for `Walk.blend` seconds when that walk was being drawn (`Walk.blend(from:at:)`; the smooth-player research, item 4,
///   1 November 2026): both rigs advance from the same phase and are mixed joint by joint with smootherstep, as the stretch's
///   hand-over mixes the player into the walk, instead of the cut of 13–28 PSD px it was. A time a little earlier than the
///   rig's gives the rig's latest pose; a clock set back by more than `Walk.clockSetBack` starts the walk again at the phase
///   it was at. The latest pose is kept with its time, so views asking for the same frame share it.
/// - **The stretch at a focus session's end** (Roger, 30 October 2026: "a stretch when a focus session ends, then the figure
///   walks on"): a moving walk whose request carries the session's end (`focusEnd`, the app screen's
///   `SceneRenderContext.focusEnd`) shows, from that moment, the clip player (`FigureActionPlayer`) standing with
///   `FigureActionClips.stretch` queued and the walk asked for after it: the stretch (3 s), then one step into the walk. Where
///   that step lands (`Handover`, about 3.6 s after the end for the normal walk) a rig starts at the player's gait phase and
///   blends in over `Handover.blend` (their bodies agree; the scarf and the follow-through do not), and from then on the
///   figure walks as before. Determinism: these frames are a function of the walk and the time since the session's end alone
///   (`Stretch` runs the player on that time and starts it again from the end for an earlier time; the rig after it starts
///   from the hand-over, `Walk.anchor`, not from when it was first asked for). Only a posture that plays the walk stretches this
///   way (walking; not the run): a session that ends while the figure stands is the trigger table's `focusEnded` cue instead,
///   and one that ends while it sits or runs plays nothing (a stretch starts from the stand). Widgets and Reduce Motion (stills)
///   never stretch. The stretch draws every part's own art (`stretchAttachments`).
/// - **Resting and reading change over seated, and a new table plays on in place** (`Caches.reseats`, 9 and 14 November 2026):
///   two postures of the same seat (the same enter and exit clips: the ground seat's `sit_ground_down` and `sit_ground_up`) do
///   not blend through a stand: the stage drawn goes on with the other posture's hold and table
///   (`FigureActionStage.change(to:triggers:)`), so the figure brings the book up from the resting seat, or lowers it, without
///   standing up; and a new cell's table on the same clips (the energy, the age or the recovery changed while the figure stands
///   or sits) is taken by the stage drawn, which plays on.
/// - **Still** (`time` nil: widgets, Reduce Motion, the onboarding example): the settled walk at `stillPhase`, computed once per
///   walk and phase.
/// - **Actions** (31 October 2026; the figure-animation handoff, backlog item 4): a moving request with `actions` (a DEBUG
///   preview) is played by a `FigureActionStage` (the action player, or the director over it) whatever the posture: one stage
///   per walk and actions, advanced to the request's time, its pose placed where the player's root is so planted feet do not
///   slide, cut within `stripBudget` (a seated pose at the walk's 3 px costs about twice the walk's strips). A posture's clips
///   play on such a stage too, through the posture changes above.
/// - **The packs** (`packs`, from `FigurePoseSources.packs`; trigger tables on since 4 November 2026, one per posture of clips
///   since 9 November 2026, by cell since 14 November 2026, FigureRig's `FigurePacks`): the request's cell (`cell(_:body:)`: the
///   body drawn and the day's level, `SceneParameters.figureAge`; the energy band, `SceneParameters.spiritReading`, else the band
///   nearest the spirit drawn, steady when unknown; and `SceneParameters.recovering`) picks each posture's table, and a posture's
///   stage plays it over its hold (`FigureActionStage.Program.posture(_:triggers:)`): idle picks while the figure idles (the
///   first soon after the stage starts or the figure comes back into sight), and the cues it accepts, found in the requests
///   (`FigureCueDetector`) and handed to the stage only while it is drawn on its own (never during a posture change's blend,
///   never once it is being left). The `focusEnded` cue reads the same `focusEnd` and defers to the stretch above: a session
///   that ends while the figure walks is the walk's stretch, never the stage's too. The `energyReported` cue reads the reported
///   reading's `observedAt` (`energyReport(_:)`, within `energyReportWindow`): the check-in's tell, once. The tired column
///   blinks heavily (`blinkProfile(_:)`: every stage drawn takes `FigureActionPlayer.BlinkProfile.heavy` when the band crosses
///   from fine to tired, `.normal` back; only the reference's painted lids show it), and the reference walks the child day's
///   walk on a child day (`walkParameters(for:)`, `WalkGait.childDay`; C with no level and on other days). Standing plays the
///   standing table; resting and reading, seated on the ground since 9 November 2026, each their own, of clips that keep the
///   seat (no standing clip plays over a seat: `FigureActionStage.keepsSeat(_:over:)`). A still is a still either way.
/// - **Walking stops** (14 November 2026, `walkStops(for:cell:)`, `Caches.stopping`): a walk whose cell stops
///   (`FigurePacks.walkBreaks`: the child when tired, the grown-up with a hand on his back, the older man on his cane and sitting
///   on the ground) is drawn now and then as a temporary posture instead: the standing posture's stage with the stop's gesture as
///   its first pick (`FigureWalkBreaks.standTable`), or the resting posture's seat, through the posture changes above (a blend
///   in, the seat's sit-down; its exit and a blend out), when the seeded schedule says (`FigureBreakSchedule`, seeded by the
///   second the walk began showing). Home starting on the walk (the first frame, or after the picture was away) joins the
///   schedule at a random phase, so a glance sometimes finds the older man already sitting down; after another posture the walk
///   walks first. Never while a focus session's walk moves the figure (`FigurePoseRequest.travels`), during the stretch at a
///   session's end, in a run, a still or a DEBUG freeze.
/// - The caches keep the `rigCapacity`, `stretchCapacity`, `stillCapacity` and `stageCapacity` most recently used entries,
///   behind one lock: the protocol is `Sendable`, a walking pose takes a fraction of a millisecond and a stretching one about a
///   millisecond.
/// - **Per picture** (`FigurePoseRequest.picture`, 8 November 2026): a moving request of a picture that has its own
///   (`FigurePicture`, Home's) goes through that picture's own caches (`withCaches(for:)`, the `pictureCapacity` most recently
///   used pictures kept), so its posture state is its own; one without, through the shared caches, as every picture did before.
///   Stills always use the shared caches (a still is a function of its request).
/// - **A body** (`body`; FigureRig's `FigureBody`, 10 November 2026): one source per body. The reference (the default, the app's
///   `FigurePoseSources.current`) plays exactly as before. Another body (DEBUG only until the choice of body is wired:
///   `FigurePoseSources.source(for:)`) walks its own walk on its legs, plays every clip retargeted onto it and is drawn in its own
///   slots (`PartPose.image`); its drawn pose is its own drawing. The Metal path draws only the reference.
final class RigPoseSource: FigurePoseSource {

    /// How far a bending part's strip may stray from the lab's deformation (PSD px). 3 px: about 195 strips a pose for the
    /// normal walk (2 px: about 260; 4 px: about 165), and 3 PSD px is 0.3 pt on Home, a third of the smallest device pixel.
    static let stripTolerance: Double = 3
    /// Actions' strips (`FigureStripBudget`): at the walk's 3 px, unless a pose needs more than 300 strips there (the walk's
    /// most is about 220, the standing gestures' 250–275; seated poses 350–630), which is then cut at 6 px (seated: 210–350)
    /// until a pose needs fewer than 220 at 3 px again, at least half a second in each state, decided every 0.1 s of the stage's
    /// clock. A sitting chain switches once on the way down and once on the way up, at any frame rate; no standing gesture
    /// switches (with 260, `cheer`, `scratch_head` and `yawn` went coarse for half a second). Measured with
    /// `tools/figure-rig/app-probe/run.sh clips --adaptive` and `shimmer` (the smooth-render notes, 1 November 2026).
    static let stripBudget = FigureStripBudget(fine: stripTolerance, coarse: 6, high: 300, low: 220, dwell: 0.5, every: 0.1)
    /// The gait phase of a still: 0, the near heel striking with the stride at its widest (the walk's contact pose), as the
    /// illustrator drew the figure.
    static let stillPhase: Double = 0
    /// The run's still phase: mid-flight after the near foot pushes off, both feet in the air, the near leg trailing and the far
    /// knee driving forward: a still that reads as running (the contact pose reads as a walk).
    static let runStillPhase: Double = 0.42
    /// The reference body's walk (set C), what its run slows to before another posture and starts from after one; another body's
    /// is its own walk (`Caches.walkGait`).
    static let walkGait: WalkGait = WalkParameters.defaultGait
    /// The reference's walk on a child day (`SceneParameters.figureAge` child; walk-variants.json `childDay`, the action pruning's
    /// section 5): C halfway to the lab's child walk, livelier on the reference's adult legs. With no level, and on any other day,
    /// the reference walks C.
    static let childDayGait: WalkGait = .childDay
    /// The run's gait (`WalkGait.run`), on every body: its lengths go on the body's legs in the solver, as the walk's do.
    static let runGait: WalkGait = .run

    /// Whether `parameters` run (the run's gait) rather than walk.
    static func isRun(_ parameters: WalkParameters) -> Bool { parameters.gait == runGait }

    /// `parameters` with the run's gait (the body, the spirit and the slope as given).
    static func running(_ parameters: WalkParameters) -> WalkParameters {
        var running: WalkParameters = parameters
        running.gait = runGait
        return running
    }
    static let rigCapacity = 4
    static let stretchCapacity = 2
    static let stillCapacity = 16
    static let stageCapacity = 2
    /// The seed of the clip player's blinks and breaths: fixed, so every device and view stretches alike; also a DEBUG preview's
    /// and a frozen posture's stage. A posture's moving stage is seeded by the second it starts (`Staged.seed(startingAt:)`).
    static let actionSeed: UInt32 = 1
    /// How long a cue (`FigureActionTriggers.Cue`) waits for a standing figure to play it (s); a session's end seen later than
    /// this after it is not cued (`FigureCueDetector.focusEndWindow`).
    static let cueLifetime: Double = FigureCueDetector.defaultFocusEndWindow
    /// How long after a check-in's report (s) the picture still cues its tell (`FigureCueDetector.energyReportWindow`): the check-in's
    /// refresh has to compose and store the new snapshot before Home draws the reading, so it is longer than a session's end.
    static let energyReportWindow: Double = FigureCueDetector.defaultEnergyReportWindow
    /// A moving picture that drew nothing for longer than this (s) was away (the app in the background, the picture out of sight):
    /// a walk it shows again joins its stops at a random phase (`Caches.stopping`), as Home showing a walk for the first time does.
    /// Not `Walk.showing` (0.25 s), which asks another question: whether the frame before was on screen a moment ago, so a change
    /// blends (and a stage made now begins in its posture otherwise); a gap between the two blends nothing and keeps the stops'
    /// schedule (20 November 2026, the outside review's F-25: two thresholds, two questions, each named where the other is).
    static let awayGap: Double = FigureActionPlayer.maxCatchUp
    /// Whether the stretch at a focus session's end draws the clip player's attachments: the clip's closed eyes at its height
    /// and the player's blinks, from the stand-ins `build_figure_parts.py` bundles. False: every part draws its own art, as the
    /// stretch Roger approved on `main` (30 October 2026) looked, the eyes open throughout. Turning it on is Roger's call
    /// (`claude/animation-main`, 31 October 2026); the DEBUG previews and the trigger table draw attachments either way.
    static let stretchAttachments = false

    /// The clip played at a focus session's end; nil: the figure only walks.
    let stretch: FigureClip?
    /// The product's packs (`FigurePacks`: each cell's trigger table for each posture of clips, and its walking stops), or nil
    /// (none: each posture only holds its loop and the walk walks on).
    let packs: FigurePacks?
    /// What each posture plays (the postures manifest).
    let postures: FigurePostures
    /// Whether a posture change blends (false: it cuts, as before 3 November 2026).
    let blendsPostures: Bool
    /// The body it poses.
    let body: FigureBody
    /// Behind one lock; the Metal path's mesh frames (`RigPoseSource+Mesh.swift`) go through the same caches. The shared caches:
    /// every still, and the moving frames of a picture without its own (`FigurePoseRequest.picture` nil).
    let caches: Mutex<Caches>
    /// The moving frames' caches of each picture that has its own, the most recently used last.
    let pictures = Mutex<[(picture: FigurePicture, caches: Caches)]>([])
    /// How many pictures' caches are kept.
    static let pictureCapacity = 4

    init(stretch: FigureClip? = FigureActionClips.stretch, packs: FigurePacks? = nil,
         postures: FigurePostures = .bundled, blendsPostures: Bool = true, body: FigureBody = .reference) {
        self.stretch = stretch
        self.packs = packs
        self.postures = postures
        self.blendsPostures = blendsPostures
        self.body = body
        caches = Mutex(Caches(body: body))
    }

    /// Finds the stretch's hand-over for `parameters` (`Handover.find`, about 860 player steps) and keeps it in `picture`'s caches,
    /// so the first frame after a focus session's end finds it cached. The pose source calls it off the main thread on the first
    /// moving frame of a walk; the result is the same wherever it is found, so the frames are too.
    func prepareHandover(_ parameters: WalkParameters, clip: FigureClip, picture: FigurePicture? = nil) {
        let found: Handover? = Handover.find(parameters, clip: clip, body: body)
        withCaches(for: picture) { $0.remember(found, parameters, clip: clip) }
    }

    /// `body` on the caches of `picture`'s moving frames, under their lock: the shared caches for nil, else that picture's own,
    /// made empty when it first asks (as the shared ones were when the source was made); the `pictureCapacity` most recently used
    /// pictures are kept.
    func withCaches<Output: Sendable>(for picture: FigurePicture?, _ body: (inout Caches) -> Output) -> Output {
        guard let picture else { return caches.withLock { c -> Output in body(&c) } }
        let figure: FigureBody = self.body
        return pictures.withLock { list -> Output in
            let index: Int
            if let found = list.firstIndex(where: { $0.picture == picture }) {
                index = found
            } else {
                list.append((picture, Caches(body: figure)))
                index = list.count - 1
            }
            let result: Output = body(&list[index].caches)
            if index != list.count - 1 { list.append(list.remove(at: index)) }
            if list.count > Self.pictureCapacity { list.removeFirst(list.count - Self.pictureCapacity) }
            return result
        }
    }

    /// Whether the hand-over for `parameters` and `clip` is known (tests).
    func knowsHandover(_ parameters: WalkParameters, clip: FigureClip) -> Bool {
        caches.withLock { c in c.handovers.contains { $0.parameters == parameters && $0.clip == clip } }
    }

    /// What a request's posture plays (the manifest's plan).
    func plan(for request: FigurePoseRequest) -> FigurePostures.Plan {
        postures.plan(request.parameters.posture.rawValue)
    }

    func pose(for request: FigurePoseRequest) -> FigurePose {
        if let time = request.time, time.isFinite {
            let moving: (frame: FigurePose, settled: Bool) = movingFrame(for: request, at: time)
            return moving.frame
        }
        switch plan(for: request) {
        case .walk:
            return caches.withLock { $0.stillPose(walkParameters(for: request), phase: Self.stillPhase) }
        case .run:
            return caches.withLock { $0.stillPose(Self.running(walkParameters(for: request)), phase: Self.runStillPhase) }
        case .drawn:
            return body.isReference ? RestPoseProvider().pose(for: request) : FigurePose.drawn(slopeDegrees: Self.slopeDegrees(for: request), body: body)
        case .clips(let clips):
            return caches.withLock { $0.postureStill(walkParameters(for: request), clips) }
        }
    }

    /// Whether the moving pose just drawn for `request` stays as it is while the request does: the drawn pose, or a posture's
    /// clips stopped by `FigurePoseRequest.postureFreezeAt` (DEBUG: UI tests), with no posture change under way; or a DEBUG
    /// preview's actions stopped at their `freezeAt`. The clock then holds the frame (`SceneAnimationHold`), and the Metal path's
    /// display link stops by the same rule (`movingFrame(for:at:)` reads it with the frame; `FigureHold`). The walk, a stretch,
    /// a blend, a posture's moving clips and moving actions always move (a walk's stops among them). A drawn reading figure holds
    /// with the packs on too: no cue counts time over a hold.
    func isSettled(_ request: FigurePoseRequest) -> Bool {
        guard let time = request.time, time.isFinite else { return false }
        if let actions = actions(for: request) { return withCaches(for: request.picture) { $0.isFrozen(actions) } }
        let source: Source = source(for: request)
        return withCaches(for: request.picture) { $0.settles(source) }
    }

    /// A moving request's frame at `time`, as strips (`FigurePose`, the `Canvas` path) or as a mesh frame (`FigureMeshFrame`, the
    /// Metal path), and whether it is settled (`isSettled`'s rule, read under the frame's own lock): the one dispatch both paths
    /// go through, so they cannot drift (the integration review's F4, 8 November 2026). In order: the packs' cues, the actions (a
    /// DEBUG preview), then the posture's source (the walk with its stretch after a focus session or one of its stops, the drawn
    /// pose, a posture's stage, and a posture change's blend); a walk whose stretch's hand-over is not known yet starts finding it
    /// off the main thread.
    func movingFrame<Frame: FigureRendition>(for request: FigurePoseRequest, at time: Double) -> (frame: Frame, settled: Bool) {
        if packs != nil {
            // A session that ends while the figure walks (a posture that plays the walk) is the walk's stretch below, not a cue
            // for a stage too.
            let walkStretches: Bool = stretch != nil && plan(for: request) == .walk
            let report: Double? = Self.energyReport(request.parameters)
            withCaches(for: request.picture) {
                $0.observe(time: time, focusEnd: request.focusEnd, energyReport: report, walkStretches: walkStretches)
            }
        }
        let walk: WalkParameters = walkParameters(for: request), picture: FigurePicture? = request.picture
        let blinks: FigureActionPlayer.BlinkProfile = blinkProfile(request), childDay: Bool = Self.isChildDay(request.parameters)
        if let actions = actions(for: request) {
            return withCaches(for: picture) { c -> (frame: Frame, settled: Bool) in
                c.blinkProfile = blinks
                c.childDay = childDay
                let frame: Frame = c.stageFrame(walk, actions, at: time)
                return (frame, c.isFrozen(actions))
            }
        }
        let plain: Source = source(for: request)
        let stops: WalkStops? = walkStops(for: request, cell: cell(request))
        let clip: FigureClip? = stretch, blends: Bool = blendsPostures, resumes: Bool = request.resumesHold
        let (frame, settled, prepare) = withCaches(for: picture) { c -> (Frame, Bool, Bool) in
            c.blinkProfile = blinks
            c.childDay = childDay
            let source: Source = c.stopping(plain, stops: stops, at: time)
            let frame: Frame = c.movingFrame(source, at: time, blends: blends, resumes: resumes)
            let prepare: Bool = clip.map { c.needsHandover(walk, clip: $0) } ?? false
            return (frame, c.settles(source), prepare)
        }
        if prepare, let clip {
            // The stretch's hand-over, found off the main thread long before the session ends (backlog: about 860 player
            // steps at once on the first focus-end frame otherwise).
            Task.detached(priority: .utility) { [self] in self.prepareHandover(walk, clip: clip, picture: picture) }
        }
        return (frame, settled)
    }

    /// What a moving request's posture draws (`Source`): a posture's clips go with its cell's table (`FigurePacks`); a walk's stops
    /// are drawn on top (`Caches.stopping`).
    func source(for request: FigurePoseRequest) -> Source {
        let table: FigureActionTriggers? = triggers(for: request)?.table(for: request.parameters.posture.rawValue)
        return Source(plan(for: request), request: request, stretch: stretch, triggers: table, parameters: walkParameters(for: request))
    }

    /// The request's cell of the packs on this source's body (`cell(_:body:)`).
    func cell(_ request: FigurePoseRequest) -> FigurePackCell {
        Self.cell(request.parameters, body: body)
    }

    /// The tables the request's cell plays, by posture, or nil without packs.
    func triggers(for request: FigurePoseRequest) -> FigurePostureTriggers? {
        packs?.triggers(for: cell(request))
    }

    /// The cell of the packs `parameters` fall in on `body` (the action pruning's section 10): the pack of the body drawn and the
    /// day's level (`FigurePackCell.age(body:level:)`; the level's raw value is FigureRig's age of the same name), the energy band
    /// (`energy(_:)`) and whether the body is recovering from a workout (`SceneParameters.recovering`).
    static func cell(_ parameters: SceneParameters, body: FigureBody) -> FigurePackCell {
        let level: FigureAge? = parameters.figureAge.map { FigureAge(level: $0) }
        return FigurePackCell(age: FigurePackCell.age(body: body, level: level), energy: energy(parameters), recovering: parameters.recovering)
    }

    /// The energy band the figure is drawn at: the reading's band (LP4 Step C), steady when the reading is unknown (as the picture
    /// draws the Steady vector); without a reading (`.morningTier` snapshots, illustrations) the band whose vector is the spirit
    /// drawn, else the nearest by eye brightness (as `SceneVocabulary` names it).
    static func energy(_ parameters: SceneParameters) -> FigureEnergy {
        let band: SpiritBand
        if let reading = parameters.spiritReading {
            band = reading.band ?? .steady
        } else if let exact = SpiritBand.allCases.first(where: { $0.spirit == parameters.spirit }) {
            band = exact
        } else {
            let brightness: Double = parameters.spirit.eyeBrightness
            var nearest: SpiritBand = .steady
            var gap: Double = .infinity
            for candidate in SpiritBand.allCases {
                let d: Double = abs(candidate.spirit.eyeBrightness - brightness)
                if d < gap {
                    gap = d
                    nearest = candidate
                }
            }
            band = nearest
        }
        switch band {
        case .high: return .high
        case .steady: return .steady
        case .low: return .low
        case .drained: return .drained
        }
    }

    /// When the energy report the picture draws was made (s on the renderer's clock): the reading's `observedAt` when it is a
    /// report (`SpiritReading.Source.reported`), else nil. The `energyReported` cue reads it.
    static func energyReport(_ parameters: SceneParameters) -> Double? {
        guard let reading = parameters.spiritReading, reading.source == .reported, let at = reading.observedAt else { return nil }
        return at.timeIntervalSinceReferenceDate
    }

    /// What a walking request's stops draw (`WalkStops`), or nil when the walk does not stop: no packs, a still, a DEBUG preview or
    /// freeze, a focus session's walk that moves the figure (`FigurePoseRequest.travels`), a posture that does not walk, a cell
    /// without stops, or a manifest whose standing posture is not clips.
    func walkStops(for request: FigurePoseRequest, cell: FigurePackCell) -> WalkStops? {
        guard let packs, request.time != nil, request.actions == nil, request.postureFreezeAt == nil, !request.travels,
              plan(for: request) == .walk, let breaks = packs.walkBreaks(for: cell),
              case .clips(let stand) = postures.plan(Posture.standing.rawValue) else { return nil }
        var seat: FigurePostures.Clips? = nil
        if case .clips(let resting) = postures.plan(Posture.resting.rawValue), resting.enter != nil { seat = resting }
        let cues: [FigureActionTriggers.Cue: String] = packs.triggers(for: cell)?.table(for: Posture.standing.rawValue)?.cues ?? [:]
        // From the walk's last frame to the stop's first clip: the posture change's blend and the stand table's first wait.
        let lead: Double = Handover.blend + FigureWalkBreaks.standFirstWait.upperBound + FigureActionStage.tick
        let lengths = FigureBreakSchedule.Lengths(lead: lead, breaks: breaks, library: .bundled, body: body)
        return WalkStops(breaks: breaks, stand: stand, standCues: cues, seat: seat, lengths: lengths)
    }

    /// A walk's stops as a request gives them (`walkStops(for:cell:)`): the cell's `FigureWalkBreaks`, the standing posture's
    /// clips and the cell's standing cues (a stand stop's stage), the resting posture's clips (a sit stop's seat; nil when the
    /// manifest's resting is not a seat with an enter clip: no sit stop), and the stops' lengths on the body.
    struct WalkStops: Sendable, Equatable {
        let breaks: FigureWalkBreaks
        let stand: FigurePostures.Clips
        let standCues: [FigureActionTriggers.Cue: String]
        let seat: FigurePostures.Clips?
        let lengths: FigureBreakSchedule.Lengths
    }

    /// The walk a request gives this source's body (`parameters(for:)`): the reference's as it is, on the child day's gait on a
    /// child day (`childDayGait`); another body walks its own walk (`FigureBody.walking`), its lengths on its legs.
    func walkParameters(for request: FigurePoseRequest) -> WalkParameters {
        guard body.isReference else { return body.walking(Self.parameters(for: request)) }
        var walk: WalkParameters = Self.parameters(for: request)
        if Self.isChildDay(request.parameters) { walk.gait = Self.childDayGait }
        return walk
    }

    /// Whether `parameters` are of a child day (the day's age, `SceneParameters.figureAge`, is FigureRig's `child`).
    static func isChildDay(_ parameters: SceneParameters) -> Bool {
        parameters.figureAge.map { FigureAge(level: $0) } == .child
    }

    /// The blinks a request's stages play: the tired column's heavy ones (`FigureActionPlayer.BlinkProfile.heavy`), else the
    /// normal ones; normal without packs.
    func blinkProfile(_ request: FigurePoseRequest) -> FigureActionPlayer.BlinkProfile {
        packs != nil && cell(request).energy.isTired ? .heavy : .normal
    }

    /// What a moving request draws: the walk (with its stretch after a focus session), the drawn pose, or a posture's stage (its
    /// program, `.posture`, with the posture's trigger table, and the DEBUG freeze).
    ///
    /// Indirect (12 November 2026): inline it was 664 bytes, and the caches hold it in `shown` and in a posture change
    /// (`Transition.from`), so an unoptimized build copied it, the transition and the caches themselves into dozens of stack
    /// temporaries in one frame of `Caches.movingFrame` (65 KB), on the focus-end path the Mac's 512 KB worker stack overflowed on.
    indirect enum Source: Sendable, Equatable {
        case walk(WalkParameters, focusEnd: Double?, stretch: FigureClip?)
        case drawn(slopeDegrees: Double)
        case posture(WalkParameters, FigureActions)

        /// `triggers`: the table a posture's clips play with (`FigureActionStage`'s posture program), or nil. `parameters`: the
        /// walk the request gives the source's body (`walkParameters(for:)`), or nil: the reference's (`parameters(for:)`).
        init(_ plan: FigurePostures.Plan, request: FigurePoseRequest, stretch: FigureClip?, triggers: FigureActionTriggers? = nil,
             parameters: WalkParameters? = nil) {
            let walk: WalkParameters = parameters ?? RigPoseSource.parameters(for: request)
            switch plan {
            case .walk: self = .walk(walk, focusEnd: request.focusEnd, stretch: stretch)
            // Running: the walk's source with the run's gait (on the source's body: the run's lengths go on its legs as the
            // walk's do); only a posture that plays the walk stretches after a focus session.
            case .run: self = .walk(RigPoseSource.running(walk), focusEnd: nil, stretch: nil)
            case .drawn: self = .drawn(slopeDegrees: RigPoseSource.slopeDegrees(for: request))
            case .clips(let clips):
                let actions = FigureActions(program: .posture(clips, triggers: triggers), freezeAt: request.postureFreezeAt)
                self = .posture(walk, actions)
            }
        }

        /// What a posture change is between: the walk, the drawn pose, or one posture's stage (a new body, spirit or slope is
        /// not a posture change: the walk blends its own, the drawn pose and a stage take it as it is). Two postures with the
        /// same clips share a stage only with the same table (none of the bundled manifest's do since 10 November 2026); two of
        /// the same seat (resting and reading on the ground), and the same clips with a new cell's table, change over on one
        /// stage (`Caches.reseats`).
        var kind: Kind {
            switch self {
            case .walk: .walk
            case .drawn: .drawn
            case .posture(_, let actions): .posture(actions)
            }
        }

        enum Kind: Sendable, Equatable {
            case walk, drawn
            case posture(FigureActions)
        }

    }

    /// What a moving request plays instead of its posture: its own actions (a DEBUG preview), or nil: the posture (the walk with
    /// its stretch after a focus session, the drawn pose, or the posture's clips, the standing figure's with the trigger table).
    func actions(for request: FigurePoseRequest) -> FigureActions? {
        request.actions
    }

    /// The walk for a request, or nil for a posture the bundled manifest does not walk (walking walks; running runs, on the
    /// walk's rigs with the run's gait: `parameters(for:gait:)`).
    static func walk(for request: FigurePoseRequest) -> WalkParameters? {
        guard FigurePostures.bundled.plan(request.parameters.posture.rawValue) == .walk else { return nil }
        return parameters(for: request)
    }

    /// The body, spirit and slope a request gives the reference's skeleton with `gait` (the run's for running, `WalkGait.run`).
    static func parameters(for request: FigurePoseRequest, gait: WalkGait) -> WalkParameters {
        var parameters: WalkParameters = Self.parameters(for: request)
        parameters.gait = gait
        return parameters
    }

    /// The drained walk's floor (Roger's decision 2 of the action pruning, approved on 20 November 2026; the outside review's F-7;
    /// `docs/research/2026-11-14-action-pruning.md`): the figure reads tired, not sad, so its head is drawn no lower than -4
    /// degrees and its feet lift no less than 0.55 of the walk's lift, on the walk and on every stage (both read
    /// `parameters(for:)`). SceneEngine's vectors are unchanged: the Recover vector (-8 degrees, 0.4) is drawn at the floor, Care
    /// (-3 degrees, 0.6) and above as they are.
    static let tiredFloor: (headPitchDegrees: Double, footLift: Double) = (-4, 0.55)

    /// The body, spirit and slope a request gives the skeleton, whatever its posture (the walk's, and the actions'): each clamped to
    /// the range the rig is made for, the head and the feet no lower than `tiredFloor`.
    static func parameters(for request: FigurePoseRequest) -> WalkParameters {
        let parameters: SceneParameters = request.parameters
        let level: BodyShape = .level
        let steady: Spirit = SceneConstants.Scene.SpiritByTier.steady
        return WalkParameters(
            spineCurvature: clamp(parameters.body.spineCurvature, to: 0...1, otherwise: level.spineCurvature),
            strideScale: clamp(parameters.body.strideScale, to: 0.5...1.5, otherwise: level.strideScale),
            headPitchDegrees: clamp(parameters.spirit.headPitchDegrees, to: Self.tiredFloor.headPitchDegrees...15, otherwise: steady.headPitchDegrees),
            footLift: clamp(parameters.spirit.footLift, to: Self.tiredFloor.footLift...1, otherwise: steady.footLift),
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

    /// The rigs, the stretches, the stills and the stages, most recently used last; and when each walk hands over after its
    /// stretch. A moving frame comes out as strips (`FigurePose`, the `Canvas` path) or as a mesh frame (`FigureMeshFrame`, the
    /// Metal path), whichever the caller asks for (`FigureRendition`; the tests' and the probe's `walkingPose` and `focusEndPose`
    /// ask for strips): the choices made on the way are the same for both.
    struct Caches: Sendable {
        /// The body every walk, stretch, still and stage here poses.
        let body: FigureBody
        var walks: [Walk] = []
        var stretches: [Stretch] = []
        var stills: [Still] = []
        var handovers: [(parameters: WalkParameters, clip: FigureClip, handover: Handover?)] = []
        var stages: [Staged] = []
        var postureStills: [(parameters: WalkParameters, clips: FigurePostures.Clips, pose: FigurePose)] = []
        /// The source drawn last for a moving request, and when.
        var shown: (source: Source, time: Double)?
        /// A posture change in progress.
        var transition: Transition?
        /// The hand-overs being found off the main thread.
        var preparing: [(parameters: WalkParameters, clip: FigureClip)] = []
        /// The packs' cues found in the requests (`observe`), waiting for a stage that plays them.
        var cues: [(cue: FigureActionTriggers.Cue, time: Double)] = []
        var cueDetector: FigureCueDetector?
        /// The walk's stops while a walking request may stop (`stopping`): what they draw, their schedule, and when the walk was
        /// last asked for.
        var walkStops: (stops: WalkStops, schedule: FigureBreakSchedule, seen: Double)?
        /// How a posture's stage made now begins (13 November 2026): `movingFrame` sets it for the frame (`settled` when the picture
        /// just came into sight, `walking` for the stage that takes over from the walk) and `stageIndex` reads it when it makes a
        /// stage; the stages already made keep going whatever it says.
        var entry: FigureActionStage.Entry = .fresh

        /// The blinks every stage drawn plays from now (`RigPoseSource.blinkProfile(_:)`, set by each moving request): a stage takes
        /// a new one when it is drawn (`Staged.setBlinkProfile`), so the profile changes only when the band crosses fine and tired.
        var blinkProfile: FigureActionPlayer.BlinkProfile = .normal
        /// Whether the moving requests are of a child day (the reference walks `RigPoseSource.childDayGait`).
        var childDay = false

        /// The walk the caches' body walks: what its run slows to before another posture and starts from after one (the
        /// reference's on a child day: the child day's walk).
        var walkGait: WalkGait {
            guard body.isReference else { return body.gait }
            return childDay ? RigPoseSource.childDayGait : RigPoseSource.walkGait
        }

        init(body: FigureBody = .reference) {
            self.body = body
        }

        mutating func walkingFrame<Frame: FigureRendition>(_ parameters: WalkParameters, at time: Double) -> Frame {
            let index: Int = walkIndex(parameters, at: time, blendsIn: true)
            let pose: Frame = Frame.of(&walks[index], at: time)
            useWalk(at: index)
            return pose
        }

        /// Where the walk for `parameters` is kept, used in place (`walks[index]`, then `useWalk(at:)`): no walk is copied out of
        /// the cache and back on a frame. A new body, spirit or slope (a data refresh while Home is open) takes over from the walk
        /// shown last at the phase that walk has reached, so the figure walks on instead of snapping back to the contact pose, and
        /// (`blendsIn`) blends in over it while that walk was on screen; it is kept last.
        ///
        /// A change of gait alone (walking to running and back, the body, spirit and slope the same) on the walk shown is that walk's
        /// rig taking the new gait (`Walk.changeGait(to:at:)`): it eases into it with its feet planted. A run asked for inside a
        /// posture change's blend (`blendsIn` false: coming from standing, resting or reading) starts as the walk at the phase shown
        /// and speeds up into the run from `time`.
        private mutating func walkIndex(_ parameters: WalkParameters, at time: Double, blendsIn: Bool) -> Int {
            if let index = walks.firstIndex(where: { $0.parameters == parameters }) { return index }
            if let last = walks.indices.last, walks[last].isShowing(at: time) || !blendsIn,
               walks[last].changesGaitOnly(to: parameters), !walks[last].isAhead(of: time) {
                return changeGait(at: last, to: parameters, time: time)
            }
            let phase: Double = walks.last?.phase(at: time) ?? 0
            var walk: Walk
            if !blendsIn, RigPoseSource.isRun(parameters) {
                var walking: WalkParameters = parameters
                walking.gait = walkGait
                walk = Walk(parameters: walking, firstTime: time, phase: phase, body: body)
                walk.changeGait(to: parameters, at: time)
            } else {
                walk = Walk(parameters: parameters, firstTime: time, phase: phase, body: body)
            }
            if blendsIn, let shown = walks.last, shown.isShowing(at: time) { walk.blend(from: shown, at: time) }
            walks.append(walk)
            return walks.count - 1
        }

        /// The walk at `index` takes the gait of `parameters` from `time` (`Walk.changeGait(to:at:)`); a walk kept for those
        /// parameters already (an older rig) is dropped, so the changed one is the walk found for them. Returns its index.
        private mutating func changeGait(at index: Int, to parameters: WalkParameters, time: Double) -> Int {
            walks[index].changeGait(to: parameters, at: time)
            let changed: Walk = walks.remove(at: index)
            walks.removeAll { $0.parameters == parameters }
            walks.append(changed)
            return walks.count - 1
        }

        /// A run leaving for another posture: the rig of `running` slows to `walking` (its gait changes on the same rig, the
        /// feet planted), once.
        mutating func slowToWalk(_ running: WalkParameters, walking: WalkParameters, at time: Double) {
            guard let index = walks.firstIndex(where: { $0.parameters == running }) else { return }
            _ = changeGait(at: index, to: walking, time: time)
        }

        /// Whether the walk of `walking` has eased into its gait (or `Transition.longest` has passed since `since`): the run has
        /// slowed, and the posture change's blend may start from the walk.
        mutating func hasSlowed(_ walking: WalkParameters, at time: Double, since: Double) -> Bool {
            guard let index = walks.firstIndex(where: { $0.parameters == walking }) else { return true }
            walks[index].advance(to: time)
            return !walks[index].rig.isEasingGait || time - since >= Transition.longest
        }

        /// Makes the walk at `index` the most recently used (the last), keeping the `rigCapacity` most recently used.
        private mutating func useWalk(at index: Int) {
            if index != walks.count - 1 { walks.append(walks.remove(at: index)) }
            if walks.count > RigPoseSource.rigCapacity { walks.removeFirst(walks.count - RigPoseSource.rigCapacity) }
        }

        /// A walking pose at `time`, on or after a focus session's `end`: the stretch from `end`, the walk blending in from the
        /// hand-over, then the walk.
        mutating func focusEndFrame<Frame: FigureRendition>(
            _ parameters: WalkParameters, end: Double, at time: Double, clip: FigureClip
        ) -> Frame {
            let elapsed: Double = time - end
            guard let handover = handover(parameters, clip: clip) else { return walkingFrame(parameters, at: time) }
            if elapsed < handover.elapsed {
                return stretching(parameters, end: end, clip: clip) { Frame.of(&$0, at: elapsed) }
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
                    // A new body, spirit or slope after the hand-over: walk on at the phase shown and blend in, as `walkingPose`
                    // does (from the walk's own frames: during the hand-over itself, the stretch's blend draws the new rig).
                    walk = Walk(parameters: parameters, firstTime: time, phase: last.phase(at: time), anchor: end, body: body)
                    if last.isShowing(at: time) { walk.blend(from: last, at: time) }
                } else {
                    // The walk the stretch hands over to: from the hand-over, at the phase the player's walk had reached there.
                    // Brought to the hand-over first, so its first seconds are the same whenever it is first asked for.
                    walk = Walk(parameters: parameters, firstTime: end + handover.elapsed, phase: handover.phase, anchor: end, body: body)
                    walk.advance(to: end + handover.elapsed)
                }
            }
            guard blended < 1 else { return show(&walk, at: time) }
            walk.advance(to: time)
            let rig: FigureRig = walk.rig
            let pose: Frame = stretching(parameters, end: end, clip: clip) {
                Frame.of(&$0, at: elapsed, handingOverTo: rig, weight: Handover.ease(blended))
            }
            keep(walk)
            return pose
        }

        /// `body` on the stretch after `end` for `parameters` (made when it is not kept), kept as the most recently used.
        private mutating func stretching<Frame: FigureRendition>(
            _ parameters: WalkParameters, end: Double, clip: FigureClip, _ body: (inout Stretch) -> Frame
        ) -> Frame {
            // In place, as the stages are: no stretch (two players) is copied out of the cache and back on a frame.
            let index: Int
            if let found = stretches.firstIndex(where: { $0.parameters == parameters && $0.end == end }) {
                index = found
            } else {
                stretches.append(Stretch(parameters: parameters, end: end, clip: clip, body: self.body))
                index = stretches.count - 1
            }
            let pose: Frame = body(&stretches[index])
            if index != stretches.count - 1 { stretches.append(stretches.remove(at: index)) }
            if stretches.count > RigPoseSource.stretchCapacity { stretches.removeFirst(stretches.count - RigPoseSource.stretchCapacity) }
            return pose
        }

        /// The pose of `walk` at `time`, keeping it as the most recently used walk.
        private mutating func show<Frame: FigureRendition>(_ walk: inout Walk, at time: Double) -> Frame {
            let pose: Frame = Frame.of(&walk, at: time)
            keep(walk)
            return pose
        }

        private mutating func keep(_ walk: Walk) {
            walks.append(walk)
            if walks.count > RigPoseSource.rigCapacity { walks.removeFirst(walks.count - RigPoseSource.rigCapacity) }
        }

        /// When the walk takes over from the stretch: a function of the walk alone, found once by running the player (or given
        /// by `RigPoseSource.prepareHandover`, which finds it off the main thread before the session ends).
        mutating func handover(_ parameters: WalkParameters, clip: FigureClip) -> Handover? {
            if let known = handovers.first(where: { $0.parameters == parameters && $0.clip == clip }) { return known.handover }
            let found: Handover? = Handover.find(parameters, clip: clip, body: body)
            remember(found, parameters, clip: clip)
            return found
        }

        /// Keeps a hand-over found for `parameters` and `clip`, the most recently found last, and no longer marks it as being found
        /// (`preparing`), whether it came from the background search or from the synchronous fallback (`handover`): once evicted
        /// from the cache it is found off the main thread again (`needsHandover`), not on it at the session's end.
        mutating func remember(_ handover: Handover?, _ parameters: WalkParameters, clip: FigureClip) {
            preparing.removeAll { $0.parameters == parameters && $0.clip == clip }
            guard !handovers.contains(where: { $0.parameters == parameters && $0.clip == clip }) else { return }
            handovers.append((parameters, clip, handover))
            if handovers.count > RigPoseSource.rigCapacity { handovers.removeFirst(handovers.count - RigPoseSource.rigCapacity) }
        }

        // MARK: Postures

        /// A moving request's pose from `source`: as the source draws it, or, while the posture changes, the old source let go
        /// and then blended into the new one. `resumes`: the source drawn last stayed on screen until now, held by the clock
        /// (`FigurePoseRequest.resumesHold`), so it counts as shown at `time`.
        mutating func movingFrame<Frame: FigureRendition>(_ source: Source, at time: Double, blends: Bool, resumes: Bool = false) -> Frame {
            if resumes, let last = shown, last.time <= time { shown = (last.source, time) }
            defer {
                shown = (source, time)
                entry = .fresh
            }
            // The picture came into sight (a cold launch, the app back from the background, a sheet closing over it: no frame was
            // asked for a moment, `Walk.showing`): a posture change that happened while nobody watched is not acted out. A stage made
            // now begins in its posture, somewhere in its loop (`FigureActionStage.Entry.settled`); a change under way when the
            // picture went out of sight is over, and the stage it left is dropped (13 November 2026).
            if shown.map({ time >= $0.time && time - $0.time > Walk.showing }) ?? true {
                entry = .settled
                if let t = transition {
                    if case .posture(_, let actions) = t.from, t.from.kind != source.kind { forget(actions) }
                    transition = nil
                }
                if let last = shown, last.source.kind != source.kind, case .posture(_, let actions) = last.source { forget(actions) }
            } else {
                entry = .fresh
            }
            if blends, let last = shown, last.source.kind != source.kind, time >= last.time, time - last.time <= Walk.showing,
               !stretches(last.source, at: time), !stretches(source, at: time), !reseats(from: last.source, to: source) {
                transition = Transition(from: last.source, start: time)
            }
            if var t = transition {
                // A change back to the posture it came from, or a stretch starting, ends it.
                if t.from.kind == source.kind || stretches(source, at: time) || time < t.start {
                    transition = nil
                    if case .posture(_, let actions) = t.from, t.from.kind != source.kind { forget(actions) }
                    // Back to the walk before the stage that took over from it was done: that stage (stopping, or lowering) is
                    // dropped, so the next change into the posture starts from the walk again.
                    if case .walk = t.from, t.from.kind == source.kind { stages.removeAll() }
                    return drawFrame(source, at: time)
                }
                // First let the old posture go: its stage releases its hold and plays its exit, until the figure stands; a run
                // slows to the walk on its own rig, and the blend starts from the walk.
                if t.blendStart == nil {
                    if case .posture(let parameters, let actions) = t.from {
                        // (Once the figure has risen, the stage walks off: it has left, and is not asked again.)
                        if !t.rose {
                            if !leftPosture(parameters, actions, at: time, since: t.start) {
                                transition = t
                                return drawFrame(t.from, at: time)
                            }
                            t.rose = true
                        }
                        // A seat to the walk (13 November 2026): the figure has risen; it stands a beat, then steps off, and the
                        // walk's rig takes over at the phase of that step, never from the stand mid-stride.
                        if case .walk(let target, _, _) = source {
                            let step: (done: Bool, phase: Double?) = stepsOff(actions, at: time, since: t.start)
                            guard step.done else {
                                transition = t
                                return drawFrame(t.from, at: time)
                            }
                            if let phase = step.phase { seedWalk(target, phase: phase, at: time) }
                        }
                    }
                    if case .walk(let parameters, _, _) = t.from, RigPoseSource.isRun(parameters) {
                        var walking: WalkParameters = parameters
                        walking.gait = walkGait
                        slowToWalk(parameters, walking: walking, at: time)
                        t.from = .walk(walking, focusEnd: nil, stretch: nil)
                        t.slowing = true
                    }
                    if t.slowing, case .walk(let walking, _, _) = t.from, !hasSlowed(walking, at: time, since: t.start) {
                        transition = t
                        return drawFrame(t.from, at: time)
                    }
                    t.blendStart = time
                }
                // (Set just above when it was not: never nil here.)
                let blendStart: Double = t.blendStart ?? time
                let share = (time - blendStart) / Handover.blend
                if share >= 1 {
                    transition = nil
                    if case .posture(_, let actions) = t.from { forget(actions) }
                    return drawFrame(source, at: time)
                }
                transition = t
                // The walk to a posture of clips (13 November 2026): the stage that takes over starts walking in place at the
                // rig's gait phase and stops on a planted foot, instead of the stride being blended into the stand.
                if case .walk(let walking, _, _) = t.from, case .posture = source,
                   let rig = walks.last(where: { $0.parameters == walking }) {
                    entry = .walking(phase: rig.phase(at: time))
                }
                let old = frame(t.from, at: time), new = frame(source, at: time)
                return Frame.of(blend: old.blended(to: new, weight: Handover.ease(share)))
            }
            return drawFrame(source, at: time)
        }

        /// A change between two postures of the same seat (resting and reading on the ground: the same enter and exit clips), or to
        /// a new table on the same clips (a new cell of the packs), with no other change under way (see
        /// `FigureActionStage.change(to:triggers:)`): the stage drawn goes on, seated or standing, with the new posture's hold or
        /// table, instead of standing up and sitting down again or starting over; it is kept under the new posture's actions.
        /// False when the change is not one of those (it then blends as any other).
        mutating func reseats(from old: Source, to new: Source) -> Bool {
            guard transition == nil, case .posture(_, let from) = old, case .posture(_, let to) = new,
                  case .posture(let clips, let triggers) = to.program, from.freezeAt == to.freezeAt,
                  let index = stages.firstIndex(where: { $0.actions == from }) else { return false }
            return stages[index].change(to: to, clips: clips, triggers: triggers)
        }

        /// Whether `source` is the walk stretching after a focus session's end at `time` (from the end to the hand-over's
        /// blend's end; while the hand-over is not known yet, `Handover.longest` after the end): a posture change then cuts.
        func stretches(_ source: Source, at time: Double) -> Bool {
            guard case .walk(let parameters, let end?, let clip?) = source, end.isFinite, time >= end else { return false }
            if let known = handovers.first(where: { $0.parameters == parameters && $0.clip == clip }) {
                return known.handover.map { time - end < $0.elapsed + Handover.blend } ?? false
            }
            return time - end < Handover.longest + Handover.blend
        }

        /// Whether the hand-over for `parameters` and `clip` is neither known nor being found; marks it as being found.
        mutating func needsHandover(_ parameters: WalkParameters, clip: FigureClip) -> Bool {
            guard !handovers.contains(where: { $0.parameters == parameters && $0.clip == clip }),
                  !preparing.contains(where: { $0.parameters == parameters && $0.clip == clip }) else { return false }
            preparing.append((parameters, clip))
            if preparing.count > RigPoseSource.rigCapacity { preparing.removeFirst(preparing.count - RigPoseSource.rigCapacity) }
            return true
        }

        /// The source's own pose at `time`.
        mutating func drawFrame<Frame: FigureRendition>(_ source: Source, at time: Double) -> Frame {
            switch source {
            case .walk(let parameters, let end, let clip):
                if let clip, let end, end.isFinite, time >= end { return focusEndFrame(parameters, end: end, at: time, clip: clip) }
                return walkingFrame(parameters, at: time)
            case .drawn(let slope):
                return Frame.drawn(slopeDegrees: slope, body: body)
            case .posture(let parameters, let actions):
                return stageFrame(parameters, actions, at: time, anyParameters: true)
            }
        }

        /// The source's skeleton at `time`, for a blend.
        mutating func frame(_ source: Source, at time: Double) -> FigureRigFrame {
            switch source {
            case .walk(let parameters, _, _):
                let index: Int = walkIndex(parameters, at: time, blendsIn: false)
                let frame: FigureRigFrame = walks[index].frame(at: time)
                useWalk(at: index)
                return frame
            case .drawn(let slope):
                let ground = body.drawnGround ?? FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
                return FigureRigFrame.drawn(ground: ground, slopeDegrees: slope, body: body)
            case .posture(let parameters, let actions):
                let index: Int = stageIndex(parameters, actions, at: time, anyParameters: true)
                // A blend draws this stage: its trigger table picks nothing and plays no cue until the change is over.
                stages[index].quiet(until: time)
                stages[index].setBlinkProfile(blinkProfile)
                let frame: FigureRigFrame = stages[index].frame(at: time)
                useStage(at: index)
                return frame
            }
        }

        /// Whether the posture's stage, asked to leave at `since`, has let the figure stand (or has tried for `Transition.longest`).
        mutating func leftPosture(_ parameters: WalkParameters, _ actions: FigureActions, at time: Double, since: Double) -> Bool {
            guard let index = stages.firstIndex(where: { $0.actions == actions }) else { return true }
            if !stages[index].stage.isLeaving { stages[index].leave() }
            _ = stages[index].frame(at: time)
            let done: Bool = stages[index].stage.hasLeft || time - since >= Transition.longest
            useStage(at: index)
            return done
        }

        /// A seat left for the walk (13 November 2026): asks the stage to step off once it stands, and says when the step has landed
        /// in the walk (`phase`: the gait phase the walk's rig takes over at) or the wait is given up (`done` without a phase).
        mutating func stepsOff(_ actions: FigureActions, at time: Double, since: Double) -> (done: Bool, phase: Double?) {
            guard let index = stages.firstIndex(where: { $0.actions == actions }) else { return (true, nil) }
            stages[index].stepOff()
            _ = stages[index].frame(at: time)
            let walking: Bool = stages[index].stage.isWalkingOff
            let phase: Double? = walking ? stages[index].stage.walkPhase : nil
            useStage(at: index)
            return (walking || time - since >= 2 * Transition.longest, phase)
        }

        /// The walk for `parameters` starts at gait `phase` from `time`, for a rig that takes over from a stage walking at that phase
        /// (a run starts as the walk and speeds up into the run): any rig kept for them is dropped, so the one found for them is new.
        mutating func seedWalk(_ parameters: WalkParameters, phase: Double, at time: Double) {
            walks.removeAll { $0.parameters == parameters }
            var walk: Walk
            if RigPoseSource.isRun(parameters) {
                var walking: WalkParameters = parameters
                walking.gait = walkGait
                walk = Walk(parameters: walking, firstTime: time, phase: phase, body: body)
                walk.changeGait(to: parameters, at: time)
            } else {
                walk = Walk(parameters: parameters, firstTime: time, phase: phase, body: body)
            }
            keep(walk)
        }

        /// Drops a posture's stage once it has been left, so the posture starts afresh when it comes back.
        mutating func forget(_ actions: FigureActions) {
            stages.removeAll { $0.actions == actions }
        }

        /// Whether the frame just drawn from `source` stays the same at every later time while the request does (`isSettled`, and
        /// the Metal path's `holds` through `movingFrame(for:at:)`): the drawn pose, or a posture's clips stopped at their DEBUG
        /// freeze, with no posture change under way. The walk, a stretch, a blend and moving clips move.
        func settles(_ source: Source) -> Bool {
            switch source {
            case .drawn:
                return transition == nil && shown?.source == source
            case .posture(_, let actions) where actions.freezeAt != nil:
                return transition == nil && shown?.source == source && isFrozen(actions)
            case .walk, .posture:
                return false
            }
        }

        /// Whether the stage kept for `actions` has stopped at its `freezeAt` (DEBUG: the UI tests' stills of a posture's clips, and
        /// a preview's `-DVFigureAt`): its pose and its strips' tolerance no longer change (the strip budget decides nothing past
        /// the freeze either).
        func isFrozen(_ actions: FigureActions) -> Bool {
            guard let freezeAt = actions.freezeAt, let staged = stages.last(where: { $0.actions == actions }) else { return false }
            return staged.stage.time >= staged.stage.startTime + freezeAt
        }

        /// A posture's still (widgets, Reduce Motion): its still clip at its time, as `FigureActionPlayer.still(of:at:)` poses it.
        mutating func postureStill(_ parameters: WalkParameters, _ clips: FigurePostures.Clips) -> FigurePose {
            if let known = postureStills.first(where: { $0.parameters == parameters && $0.clips == clips }) { return known.pose }
            let pose: FigurePose
            if let clip = FigureClipLibrary.bundled[clips.stillClip] {
                pose = FigureActionPlayer.still(of: clip, at: clips.stillAt, parameters: parameters,
                                                stripTolerance: RigPoseSource.stripTolerance, body: body).pose
            } else {
                pose = FigurePose.drawn(slopeDegrees: parameters.slopeDegrees, body: body)
            }
            postureStills.append((parameters, clips, pose))
            if postureStills.count > RigPoseSource.stillCapacity { postureStills.removeFirst(postureStills.count - RigPoseSource.stillCapacity) }
            return pose
        }

        mutating func stillPose(_ parameters: WalkParameters, phase: Double) -> FigurePose {
            let still: Still
            if let index = stills.firstIndex(where: { $0.parameters == parameters && $0.phase == phase }) {
                still = stills.remove(at: index)
            } else {
                let pose = FigureRig.settledPose(phase: phase, parameters: parameters, stripTolerance: RigPoseSource.stripTolerance, body: body)
                still = Still(parameters: parameters, phase: phase, pose: pose)
            }
            stills.append(still)
            if stills.count > RigPoseSource.stillCapacity { stills.removeFirst(stills.count - RigPoseSource.stillCapacity) }
            return still.pose
        }

        /// Where the stage for `actions` is kept (made at `time` with `parameters` and kept last when there is none); `anyParameters`:
        /// a posture's stage is kept through a new body, spirit or slope, so a data refresh does not sit the figure down again. The
        /// stage is used in place (`stages[index]`), then made the most recently used (`useStage(at:)`): no stage is copied out of
        /// the cache and back on a frame.
        mutating func stageIndex(_ parameters: WalkParameters, _ actions: FigureActions, at time: Double, anyParameters: Bool = false) -> Int {
            if let index = stages.firstIndex(where: { (anyParameters || $0.parameters == parameters) && $0.actions == actions }) {
                return index
            }
            stages.append(Staged(parameters: parameters, actions: actions, firstTime: time, body: body, entry: entry))
            return stages.count - 1
        }

        /// Makes the stage at `index` the most recently used (the last), keeping the `stageCapacity` most recently used.
        mutating func useStage(at index: Int) {
            if index != stages.count - 1 { stages.append(stages.remove(at: index)) }
            if stages.count > RigPoseSource.stageCapacity { stages.removeFirst(stages.count - RigPoseSource.stageCapacity) }
        }

        mutating func stageFrame<Frame: FigureRendition>(
            _ parameters: WalkParameters, _ actions: FigureActions, at time: Double, anyParameters: Bool = false
        ) -> Frame {
            let index: Int = stageIndex(parameters, actions, at: time, anyParameters: anyParameters)
            stages[index].setBlinkProfile(blinkProfile)
            // The trigger table's cues go to a stage that plays them now (the DEBUG triggers program, or a posture
            // with the table until it is left: `FigureActionStage.accepts`); the others wait out their lifetime for one.
            cues.removeAll { time - $0.time > RigPoseSource.cueLifetime || $0.time > time }
            let taken: [FigureActionTriggers.Cue] = cues.map(\.cue).filter { stages[index].stage.accepts($0) }
            for cue in taken { stages[index].cue(cue) }
            cues.removeAll { taken.contains($0.cue) }
            let pose: Frame = Frame.of(&stages[index], at: time)
            useStage(at: index)
            return pose
        }

        /// Finds the packs' cues in a moving request. A session's end that the walk stretches for (`walkStretches`) is not cued:
        /// one stretch per session.
        mutating func observe(time: Double, focusEnd: Double?, energyReport: Double?, walkStretches: Bool) {
            var detector: FigureCueDetector = cueDetector ?? FigureCueDetector(
                focusEndWindow: RigPoseSource.cueLifetime, energyReportWindow: RigPoseSource.energyReportWindow
            )
            let found: [FigureActionTriggers.Cue] = detector.observe(time: time, focusEnd: focusEnd, energyReport: energyReport)
            cueDetector = detector
            for cue in found where !(cue == .focusEnded && walkStretches) {
                cues.append((cue, time))
            }
        }

        /// What a moving request draws at `time` once its walk's stops are applied: `plain` itself, or, while the schedule
        /// (`FigureBreakSchedule`) has the walk stopped, the stop as a temporary posture: a stand stop the standing posture's
        /// stage with the gesture first (`FigureWalkBreaks.standTable`), a sit stop the resting posture's seat with the stops'
        /// seat table. The schedule starts when Home shows the walk: at a random phase when nothing was drawn just before (the
        /// first frame, or after the picture was away for `RigPoseSource.awayGap`), else (after another posture) walking first;
        /// it takes a new cell's stops as the energy or the age changes (`FigureBreakSchedule.change(to:at:)`), and is dropped
        /// whenever the request may not stop (`stops` nil: see `RigPoseSource.walkStops(for:cell:)`) or the walk stretches after
        /// a session's end.
        mutating func stopping(_ plain: Source, stops: WalkStops?, at time: Double) -> Source {
            guard let stops, case .walk(let parameters, _, _) = plain, !RigPoseSource.isRun(parameters), !stretches(plain, at: time) else {
                walkStops = nil
                return plain
            }
            let away: Bool = shown.map { time < $0.time || time - $0.time > RigPoseSource.awayGap } ?? true
            if var state = walkStops, !away, state.seen <= time {
                if state.stops.breaks != stops.breaks { state.schedule.change(to: stops.breaks, at: time) }
                state.stops = stops
                state.seen = time
                walkStops = state
            } else {
                let schedule = FigureBreakSchedule(
                    breaks: stops.breaks, seed: Staged.seed(startingAt: time), time: time, joining: away, lengths: stops.lengths
                )
                walkStops = (stops, schedule, time)
            }
            guard var state = walkStops else { return plain }
            let found: FigureBreakSchedule.Stop? = state.schedule.stop(at: time)
            walkStops = state
            guard let stop = found else { return plain }
            switch stop.stop {
            case .stand(let clip):
                let table: FigureActionTriggers = FigureWalkBreaks.standTable(clip, cues: stops.standCues)
                return .posture(parameters, FigureActions(program: .posture(stops.stand, triggers: table), freezeAt: nil))
            case .sit:
                guard let seat = stops.seat else { return plain }
                return .posture(parameters, FigureActions(program: .posture(seat, triggers: stops.breaks.seatTable), freezeAt: nil))
            }
        }
    }

    /// One walk's rig and its latest pose; while it takes over from another walk, that walk too.
    struct Walk: Sendable {
        /// How far (s) the clock may go back before the walk starts again: a request a frame or two behind gets the latest pose.
        static let clockSetBack: Double = 1
        /// How long (s) a new walk blends in over the walk shown before it: the stretch's hand-over's half second, about half a
        /// step of the normal walk.
        static let blend: Double = Handover.blend
        /// A walk drawn this recently (s) is on screen, and a new walk blends in over it; one drawn longer ago is not (the
        /// picture was held or away), and the new walk starts at once, as before.
        static let showing: Double = 0.25

        /// The walk's parameters (a change of gait gives the rig and the walk new ones: `changeGait(to:at:)`).
        private(set) var parameters: WalkParameters
        /// The focus session's end (s) whose stretch this walk follows, or nil for a walk started on its first request.
        let anchor: Double?
        private(set) var rig: FigureRig
        private var latest: (time: Double, pose: FigurePose)?
        /// The latest mesh frame (the Metal path, `meshFrame(at:)`) with its time, kept as `latest` is.
        private var latestMesh: (time: Double, frame: FigureMeshFrame)?
        /// The walk this one blends in over (one at most; it may itself still be blending), and when the blend started.
        private var outgoing: [Walk] = []
        private(set) var blendStart: Double = -.infinity

        /// Already walking at `firstTime`, at gait `phase` (0: the near heel striking): started `FigureRig.warmUpCycles` cycles
        /// and `phase` of one earlier. `body`: who walks.
        init(parameters: WalkParameters, firstTime: Double, phase: Double = 0, anchor: Double? = nil, body: FigureBody = .reference) {
            self.parameters = parameters
            self.anchor = anchor
            let cycles: Double = Double(FigureRig.warmUpCycles) + (phase.isFinite ? phase : 0)
            let start: Double = firstTime - cycles * parameters.cycleDuration
            rig = FigureRig(parameters: parameters, stripTolerance: RigPoseSource.stripTolerance, time: start, body: body)
        }

        /// The gait phase the walk shows at `time`, in [0, 1): the rig's, moved on at the walk's cadence to a later time.
        func phase(at time: Double) -> Double {
            let ahead: Double = max(time - rig.time, 0) / parameters.cycleDuration
            let phase: Double = (rig.phase + ahead).truncatingRemainder(dividingBy: 1)
            return phase.isFinite ? phase : 0
        }

        /// Whether `time` lies so far before the rig's that the walk would start again (`clockSetBack`).
        func isAhead(of time: Double) -> Bool { time < rig.time - Self.clockSetBack }

        /// Whether `other` differs from this walk's parameters by the gait alone (walking and running: the same body, spirit and
        /// slope).
        func changesGaitOnly(to other: WalkParameters) -> Bool {
            guard other.gait != parameters.gait else { return false }
            var same: WalkParameters = other
            same.gait = parameters.gait
            return same == parameters
        }

        /// Gives the rig a new gait from `time` (FigureRig eases into it over `WalkSolver.gaitChange` with the feet planted): the
        /// rig is first brought to `time` on the old one. No change when the gait is the walk's already.
        mutating func changeGait(to other: WalkParameters, at time: Double) {
            guard other != parameters else { return }
            advance(to: time)
            parameters = other
            rig.parameters = other
            latest = nil
            latestMesh = nil
        }

        /// Whether the walk was drawn within `showing` seconds before `time` (so it is on screen).
        func isShowing(at time: Double) -> Bool {
            guard let shown = [latest?.time, latestMesh?.time].compactMap({ $0 }).max() else { return false }
            return shown <= time && time - shown <= Self.showing
        }

        /// Blends this walk in over `walk` (the walk shown) from `time` for `blend` seconds: both advance, from the same phase
        /// (this walk starts where `walk` is in its step), and the frames mix joint by joint, smootherstep (`Handover.ease`),
        /// each rig about its own origin. A frame of the blend depends on the time and on when the blend started.
        mutating func blend(from walk: Walk, at time: Double) {
            outgoing = [walk]
            blendStart = time
            latest = nil
            latestMesh = nil
        }

        /// How far the blend has gone at `time`, in [0, 1), or nil when there is none (or it is over).
        func blendWeight(at time: Double) -> Double? {
            guard !outgoing.isEmpty else { return nil }
            let share: Double = (time - blendStart) / Self.blend
            return share < 1 ? max(0, share) : nil
        }

        /// The skeleton shown at `time` (the rigs advanced to it): this rig's, or, while blending in, the outgoing walk's mixed
        /// toward it.
        mutating func frame(at time: Double) -> FigureRigFrame {
            advance(to: time)
            let own: FigureRigFrame = rig.frame()
            guard let weight = blendWeight(at: rig.time) else {
                outgoing = []
                return own
            }
            let at: Double = rig.time
            let old: FigureRigFrame = outgoing[0].frame(at: at)
            return old.blended(to: own, weight: Handover.ease(weight))
        }

        /// Moves the rig to `time`. The rig never runs backwards: a clock set back (by hand, or corrected by the network) would
        /// hold the figure still until it caught up, so the walk starts again where the figure is in its step.
        mutating func advance(to time: Double) {
            if isAhead(of: time) {
                self = Walk(parameters: parameters, firstTime: time, phase: rig.phase, body: rig.body)
            }
            rig.advance(to: time)
        }

        mutating func pose(at time: Double) -> FigurePose {
            advance(to: time)
            if let latest, latest.time == rig.time { return latest.pose }
            // Outside a blend, the rig's own pose, as before.
            let pose: FigurePose = blendWeight(at: rig.time) == nil ? rig.pose() : rig.pose(frame(at: rig.time))
            if blendWeight(at: rig.time) == nil { outgoing = [] }
            latest = (rig.time, pose)
            return pose
        }

        /// `pose(at:)`'s frame as a mesh frame (the Metal path): the same rig, blend and time.
        mutating func meshFrame(at time: Double) -> FigureMeshFrame {
            advance(to: time)
            if let latestMesh, latestMesh.time == rig.time { return latestMesh.frame }
            let mesh: FigureMeshFrame = blendWeight(at: rig.time) == nil ? rig.meshFrame() : rig.meshFrame(frame(at: rig.time))
            if blendWeight(at: rig.time) == nil { outgoing = [] }
            latestMesh = (rig.time, mesh)
            return mesh
        }
    }

    /// The stretch after one focus session's end: the clip player standing with the stretch queued and the walk asked for after
    /// it (`player(_:clip:)`), run on the time since the end. Its frames depend on that time alone: the player steps at a fixed
    /// 240 Hz and is advanced at most a second at a time (it skips the rest of a longer gap, `FigureActionPlayer.maxCatchUp`),
    /// and a time before the one it shows starts it again from the end.
    struct Stretch: Sendable {
        let parameters: WalkParameters
        /// The session's end (s on the renderer's clock).
        let end: Double
        private let start: FigureActionPlayer
        private var player: FigureActionPlayer
        /// The time since the end the player shows.
        private var shown: Double = 0
        private var latest: (elapsed: Double, pose: FigurePose)?
        /// The latest mesh frame (the Metal path), kept as `latest` is.
        private var latestMesh: (elapsed: Double, frame: FigureMeshFrame)?

        init(parameters: WalkParameters, end: Double, clip: FigureClip, body: FigureBody = .reference) {
            self.parameters = parameters
            self.end = end
            start = Self.player(parameters, clip: clip, body: body)
            player = start
        }

        /// The player at the session's end: standing at the origin with the near foot in front (as a new player stands), the
        /// stretch queued, the walk asked for once it is done (`FigureActionPlayer.startWalking()`: one step into the walk), its
        /// clock at 0.
        static func player(_ parameters: WalkParameters, clip: FigureClip, body: FigureBody = .reference) -> FigureActionPlayer {
            var player = FigureActionPlayer(
                parameters: parameters, clips: FigureClipLibrary([clip]), seed: RigPoseSource.actionSeed,
                stripTolerance: RigPoseSource.stripTolerance, body: body
            )
            player.play(clip: clip.name)
            player.startWalking()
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

        /// What `make` draws from the player at `elapsed`, its attachments dropped unless `RigPoseSource.stretchAttachments`;
        /// the same time asked again gives the same pose.
        private mutating func pose(at elapsed: Double, _ make: (FigureActionPlayer) -> FigurePose) -> FigurePose {
            if let latest, latest.elapsed == elapsed { return latest.pose }
            run(to: elapsed)
            let pose: FigurePose = Self.drawn(make(player))
            latest = (elapsed, pose)
            return pose
        }

        /// A pose of the player as the stretch draws it: without its attachments unless `RigPoseSource.stretchAttachments` (a body
        /// drawn in its own slots keeps the images its player picked).
        static func drawn(_ pose: FigurePose) -> FigurePose {
            guard !RigPoseSource.stretchAttachments else { return pose }
            var pose = pose
            for k in pose.parts.indices where pose.parts[k].image == nil { pose.parts[k].attachment = nil }
            return pose
        }

        /// Brings the player to `elapsed`: from the end again for an earlier time.
        private mutating func run(to elapsed: Double) {
            if elapsed < shown {
                player = start
                shown = 0
            }
            Self.run(&player, from: shown, to: elapsed)
            shown = elapsed
        }

        /// `pose(at:)` as a mesh frame (the Metal path).
        mutating func meshFrame(at elapsed: Double) -> FigureMeshFrame {
            meshFrame(at: elapsed) { $0.meshFrame() }
        }

        /// `pose(at:handingOverTo:weight:)` as a mesh frame (the Metal path).
        mutating func meshFrame(at elapsed: Double, handingOverTo rig: FigureRig, weight: Double) -> FigureMeshFrame {
            meshFrame(at: elapsed) { $0.meshFrame(handingOverTo: rig, weight: weight) }
        }

        private mutating func meshFrame(at elapsed: Double, _ make: (FigureActionPlayer) -> FigureMeshFrame) -> FigureMeshFrame {
            if let latestMesh, latestMesh.elapsed == elapsed { return latestMesh.frame }
            run(to: elapsed)
            let frame: FigureMeshFrame = Self.drawn(make(player))
            latestMesh = (elapsed, frame)
            return frame
        }

        /// A mesh frame of the player as the stretch draws it (`drawn(_:)`'s rule).
        static func drawn(_ frame: FigureMeshFrame) -> FigureMeshFrame {
            guard !RigPoseSource.stretchAttachments else { return frame }
            var frame = frame
            for k in frame.items.indices { frame.items[k].attachment = nil }
            return frame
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

        /// Runs the player step by step from the session's end to where its step into the walk lands (a `hand-over`
        /// signpost, `FigureSignposts`).
        static func find(_ parameters: WalkParameters, clip: FigureClip, body: FigureBody = .reference) -> Handover? {
            FigureSignposts.handover { () -> Handover? in
                var player = Stretch.player(parameters, clip: clip, body: body)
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
        }

        /// The blend's ease: smootherstep, so the hand-over starts and ends at rest.
        static func ease(_ x: Double) -> Double {
            let t: Double = min(max(x, 0), 1)
            return t * t * t * (t * (6 * t - 15) + 10)
        }
    }

    /// A posture change: from the source drawn before; while that is a posture, its stage is let go first (`blendStart` nil),
    /// then the blend runs from `blendStart` for `Handover.blend`.
    struct Transition: Sendable {
        /// The longest a posture's exit may take (s) before the blend starts anyway.
        static let longest: Double = 8

        /// The source left (a run: the walk it slows to, from the first frame of the change).
        var from: Source
        let start: Double
        var blendStart: Double?
        /// The source left was a run, slowing to the walk before the blend.
        var slowing = false
        /// The posture left has let the figure stand (a seat risen from): it stands a beat and steps off before a walk's blend.
        var rose = false

        init(from: Source, start: Double) {
            self.from = from
            self.start = start
            switch from {
            case .posture: blendStart = nil
            case .walk(let parameters, _, _) where RigPoseSource.isRun(parameters): blendStart = nil   // a run slows first
            default: blendStart = start
            }
        }
    }

    /// A settled still.
    struct Still: Sendable {
        let parameters: WalkParameters
        let phase: Double
        let pose: FigurePose
    }

    /// One figure's actions (`FigureActionStage`), its strip budget and its latest pose.
    ///
    /// - **Seed** (10 November 2026): a posture's stage that plays on (no DEBUG freeze) is seeded from the second it starts
    ///   (`seed(startingAt:)`), so its picks, waits, blinks and breeze differ from one stage to the next instead of repeating the
    ///   same order on every launch; the frames stay a function of the times asked for. A frozen stage (the UI tests' stills) and
    ///   a DEBUG preview keep `RigPoseSource.actionSeed`.
    /// - **A clock set back** (10 November 2026): the stage's clock never runs backwards, so before, a request more than a moment
    ///   earlier than the stage's time (the device's clock set back by hand or by the network) drew the stage's last pose until
    ///   the clock caught up: a figure frozen for as long as the clock went back. Now such a request moves the stage's clock
    ///   on by the gap (`offset`), and the figure goes on from where it was (`clockSetBack`).
    struct Staged: Sendable {
        /// How far (s) a request may lie before the stage's time and still draw the latest pose (a frame or two late); further
        /// back, the stage goes on from where it was.
        static let clockSetBack: Double = 0.25

        let parameters: WalkParameters
        private(set) var actions: FigureActions
        private(set) var stage: FigureActionStage
        private(set) var budget: FigureStripBudget = RigPoseSource.stripBudget
        /// Added to a request's time to give the stage's: 0 until the clock is set back by more than `clockSetBack`.
        private(set) var offset: Double = 0
        private var latest: (time: Double, pose: FigurePose)?
        /// The latest mesh frame (the Metal path), kept as `latest` is.
        private var latestMesh: (time: Double, frame: FigureMeshFrame)?

        /// Starting at `firstTime`, with the bundled clips and state table, on `body`.
        init(parameters: WalkParameters, actions: FigureActions, firstTime: Double, body: FigureBody = .reference,
             entry: FigureActionStage.Entry = .fresh) {
            self.parameters = parameters
            self.actions = actions
            let seed: UInt32
            if case .posture = actions.program, actions.freezeAt == nil {
                seed = Self.seed(startingAt: firstTime)
            } else {
                seed = RigPoseSource.actionSeed
            }
            stage = FigureActionStage(
                program: actions.program, parameters: parameters, clips: .bundled, states: FigureStates.bundled, seed: seed,
                stripTolerance: RigPoseSource.stripTolerance, time: firstTime, freezeAt: actions.freezeAt, body: body, entry: entry
            )
        }

        /// A posture's seed for a stage starting at `time` (s on the renderer's clock): the whole second, mixed (Knuth's
        /// multiplicative hash), never 0.
        static func seed(startingAt time: Double) -> UInt32 {
            guard time.isFinite, abs(time) < 1e15 else { return RigPoseSource.actionSeed }
            let second = UInt32(truncatingIfNeeded: Int64(time.rounded(.down)))
            let mixed = second &* 2_654_435_761
            return mixed == 0 ? RigPoseSource.actionSeed : mixed
        }

        mutating func cue(_ cue: FigureActionTriggers.Cue) {
            stage.cue(cue)
        }

        /// The stage's trigger table stays quiet up to `time` (`FigureActionStage.quiet(until:)`).
        mutating func quiet(until time: Double) {
            stage.quiet(until: time + offset)
        }

        /// The stage's blinks from now (`FigureActionStage.setBlinkProfile(_:)`), changed only when they differ: the next blink to
        /// start takes them.
        mutating func setBlinkProfile(_ profile: FigureActionPlayer.BlinkProfile) {
            guard stage.blinkProfile != profile else { return }
            stage.setBlinkProfile(profile)
        }

        /// The posture program: ends the posture.
        mutating func leave() {
            stage.leave()
        }

        /// The posture program: once left, stands a beat and steps off into the walk (`FigureActionStage.stepOff()`).
        mutating func stepOff() {
            stage.stepOff()
        }

        /// The posture program: goes on as `actions`, another posture of the same seat (`FigureActionStage.change(to:triggers:)`);
        /// false, changing nothing, when the stage cannot.
        mutating func change(to actions: FigureActions, clips: FigurePostures.Clips, triggers: FigureActionTriggers?) -> Bool {
            guard stage.change(to: clips, triggers: triggers) else { return false }
            self.actions = actions
            return true
        }

        /// The stage's time for a request at `time`: `time` moved by `offset`; a time more than `clockSetBack` before the stage's
        /// moves the offset on, so the stage takes it as now.
        private mutating func stageTime(_ time: Double) -> Double {
            let t: Double = time + offset
            if t.isFinite, t < stage.time - Self.clockSetBack {
                offset += stage.time - t
                return stage.time
            }
            return t
        }

        /// The stage's skeleton at `time` (advanced as `pose(at:)` advances it), for a blend.
        mutating func frame(at time: Double) -> FigureRigFrame {
            budget.advance(&stage, to: stageTime(time))
            return stage.frame()
        }

        /// The stage at `time`, cut at the tolerance the budget's decisions on its grid up to then put in force.
        mutating func pose(at time: Double) -> FigurePose {
            budget.advance(&stage, to: stageTime(time))
            if let latest, latest.time == stage.time { return latest.pose }
            let pose: FigurePose = stage.pose(stripTolerance: budget.tolerance)
            latest = (stage.time, pose)
            return pose
        }

        /// `pose(at:)` as a mesh frame (the Metal path; the budget's decisions are taken as for the strips, so the stage keeps
        /// the same grid).
        mutating func meshFrame(at time: Double) -> FigureMeshFrame {
            budget.advance(&stage, to: stageTime(time))
            if let latestMesh, latestMesh.time == stage.time { return latestMesh.frame }
            let frame: FigureMeshFrame = stage.meshFrame()
            latestMesh = (stage.time, frame)
            return frame
        }
    }
}
