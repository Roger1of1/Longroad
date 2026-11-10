import CoreGraphics
import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The app screen's clock stops while nothing moves (`SceneAnimationHold`, 3 November 2026). A scripted Home is replayed twice:
/// once with every frame asked for, as the clock asked before, and once with the frames the hold lets through, called in the
/// order `SceneAnimationClock` calls it. Every frame drawn must be the frame drawn before, and every frame left out must be the
/// frame on screen. tools/figure-rig/app-probe (`check`) runs the same replay off the Mac.
@Suite("Scene animation hold")
struct SceneAnimationHoldTests {

    /// One stretch of the script: the figure asked for `frames` frames at 30 fps.
    struct Step {
        var posture: Posture
        var slope: SlopeTier = .gentle
        var bodyTier: Int = 0
        var frames: Int
        /// The picture out of sight (the app not active, a sheet over Home, scrolled away).
        var hidden = false
        /// When the focus session shown last ended, in seconds after the start.
        var focusEnd: Double? = nil
        /// The figure travels along the line.
        var travels = false
    }

    struct Replay {
        var drawn = 0, skipped = 0
        var mismatches: [String] = []
    }

    private struct Subject: Equatable {
        let request: FigurePoseRequest
        let travels: Bool
    }

    private static let t0 = 3_000.0

    private static func request(_ step: Step, time: Double) -> FigurePoseRequest {
        var request = FigurePoseRequest(
            parameters: SceneSamples.parameters(slope: step.slope, bodyTier: step.bodyTier, posture: step.posture),
            slopeDegrees: step.slope.degrees, time: time
        )
        request.focusEnd = step.focusEnd.map { t0 + $0 }
        return request
    }

    /// 60 + 300 + 90 + 120 + 60 + 45 + 60 + 30 + 90 + 60 + 60 frames before the session's end at 32.5 s.
    static let script: [Step] = [
        Step(posture: .walking, frames: 60),
        Step(posture: .reading, frames: 300),
        Step(posture: .walking, frames: 90),
        Step(posture: .standing, frames: 120),
        Step(posture: .standing, slope: .uphill, frames: 60),
        Step(posture: .standing, slope: .uphill, frames: 45, hidden: true),
        Step(posture: .standing, slope: .uphill, frames: 60),
        Step(posture: .walking, slope: .uphill, frames: 30, hidden: true),
        Step(posture: .walking, slope: .uphill, frames: 90),
        Step(posture: .resting, frames: 60, travels: true),
        Step(posture: .resting, frames: 60),
        Step(posture: .walking, frames: 150, focusEnd: 32.5),
        Step(posture: .reading, frames: 90, focusEnd: 32.5),
        Step(posture: .walking, bodyTier: 2, frames: 60, focusEnd: 32.5),
    ]

    /// Replays `steps` through `every` (every frame in sight) and `held` (the frames the hold lets through; `resumesHold` on the
    /// first `stale` frames after a hold, since the clock reads the flag when its body runs). Both have their hand-overs found
    /// first, so no background task finds one during the replay.
    static func replay(_ make: () -> RigPoseSource, steps: [Step] = script, stale: Int = 2) -> Replay {
        let every = make(), held = make()
        for source in [every, held] {
            guard let clip = source.stretch else { continue }
            for step in steps { source.prepareHandover(RigPoseSource.parameters(for: request(step, time: t0)), clip: clip) }
        }
        var out = Replay()
        var hold = SceneAnimationHold<Subject>()
        var onScreen: FigurePose?
        var wasHidden = false
        var resumesLeft = 0
        var k = 0
        for (index, step) in steps.enumerated() {
            for _ in 0..<step.frames {
                let time: Double = t0 + Double(k) / 30
                k += 1
                let asked: FigurePoseRequest = request(step, time: time)
                var key = asked
                key.time = nil
                let subject = Subject(request: key, travels: step.travels)
                if step.hidden {
                    if !wasHidden { hold.release() }
                    wasHidden = true
                    continue
                }
                wasHidden = false
                let before: FigurePose = every.pose(for: asked)
                if hold.heldDate(for: subject) != nil {
                    out.skipped += 1
                    if before != onScreen { out.mismatches.append("step \(index), frame \(k): left out but not the frame on screen") }
                    continue
                }
                if hold.resumes(subject) { resumesLeft = stale }
                var resumed = asked
                resumed.resumesHold = resumesLeft > 0
                resumesLeft = max(0, resumesLeft - 1)
                let now: FigurePose = held.pose(for: resumed)
                out.drawn += 1
                if now != before { out.mismatches.append("step \(index), frame \(k): drawn differently") }
                onScreen = now
                let settled: Bool = !step.travels && held.isSettled(asked)
                hold.drew(settled: settled ? subject : nil, at: Date(timeIntervalSinceReferenceDate: time))
                if let date = hold.heldDate(for: subject) {
                    var again = asked
                    again.time = date.timeIntervalSinceReferenceDate
                    if held.pose(for: again) != now { out.mismatches.append("step \(index), frame \(k): the held frame drawn again differs") }
                }
            }
        }
        return out
    }

    /// The bundled manifest with reading and resting drawing the drawn pose, as before 9 November 2026 (they sit on the ground
    /// since): the script's held frames. The hold is for a posture that does not move, and no posture of the bundled manifest
    /// is one any more (`releaseNeverHolds`).
    static let drawnSeats: FigurePostures = {
        var manifest = FigurePostures.bundled
        manifest.figures["young"]?.postures["reading"] = .drawn
        manifest.figures["young"]?.postures["resting"] = .drawn
        return manifest
    }()

    @Test("every frame drawn is the frame drawn before; every frame left out is the frame on screen; most drawn-pose frames are left out")
    func replayMatches() {
        let product = Self.replay { RigPoseSource(postures: Self.drawnSeats) }
        #expect(product.mismatches.isEmpty, "\(product.mismatches.prefix(5))")
        // The postures that draw the drawn pose (here reading and resting); standing breathes since 4 November 2026.
        let staticFrames: Int = Self.script.filter { !$0.hidden && !$0.travels && Self.drawnSeats.plan($0.posture.rawValue) == .drawn }
            .reduce(0) { $0 + max(0, $1.frames - 20) }
        #expect(product.skipped >= staticFrames, "\(product.skipped) left out, at least \(staticFrames) expected")
        let prompt = Self.replay({ RigPoseSource(postures: Self.drawnSeats) }, stale: 1)
        #expect(prompt.mismatches.isEmpty && prompt.skipped == product.skipped)
        // The bundled manifest: every posture in the script moves (the seats on the ground too), and every frame matches.
        let bundled = Self.replay { RigPoseSource() }
        #expect(bundled.mismatches.isEmpty && bundled.skipped == 0, "\(bundled.mismatches.prefix(5)), \(bundled.skipped) left out")
    }

    @Test("Release since 9 November 2026: every posture moves, so the clock leaves nothing out and draws every frame as before")
    func releaseNeverHolds() {
        let release = Self.replay { RigPoseSource(triggers: FigurePoseSources.triggers) }
        #expect(release.mismatches.isEmpty && release.skipped == 0, "\(release.skipped) left out")
    }

    @Test("without resumesHold the walk after a held pose would cut instead of blending")
    func flagIsNeeded() {
        #expect(!Self.replay({ RigPoseSource(postures: Self.drawnSeats) }, stale: 0).mismatches.isEmpty)
    }

    @Test("with the trigger table on or a posture of clips the replay matches, and those figures keep their frames")
    func otherSources() {
        let product = Self.replay { RigPoseSource(postures: Self.drawnSeats) }
        let triggered = Self.replay { RigPoseSource(triggers: .recommended, postures: Self.drawnSeats) }
        #expect(triggered.mismatches.isEmpty, "\(triggered.mismatches.prefix(5))")
        // The table plays over the standing figure's breath, which moves with it or without it, and a drawn reading figure
        // holds either way (its long-seated cue waits for a seated hold): the same frames left out.
        #expect(triggered.skipped > 0 && triggered.skipped == product.skipped)
        let clips = FigurePostures.Clips(enter: "sit_down", hold: "sit_idle", exit: "stand_up", stillClip: "sit_idle", stillAt: 1)
        var manifest = Self.drawnSeats
        manifest.figures["young"]?.postures["reading"] = .clips(clips)
        let seated = manifest.checked(against: .bundled)
        let sitting = Self.replay { RigPoseSource(postures: seated) }
        #expect(sitting.mismatches.isEmpty, "\(sitting.mismatches.prefix(5))")
        #expect(sitting.skipped < product.skipped)
    }

    @Test("the Metal path's display link stops by the same rule: the same frames left out, every drawn mesh frame as before")
    func meshHold() throws {
        let every = RigPoseSource(postures: Self.drawnSeats), held = RigPoseSource(postures: Self.drawnSeats)
        for source in [every, held] {
            guard let clip = source.stretch else { continue }
            for step in Self.script { source.prepareHandover(RigPoseSource.parameters(for: Self.request(step, time: Self.t0)), clip: clip) }
        }
        var heldKey: FigurePoseRequest?
        var shown: FigureMeshPose?
        var wasHidden = false
        var skipped = 0
        var k = 0
        for step in Self.script {
            for _ in 0..<step.frames {
                let time: Double = Self.t0 + Double(k) / 30
                k += 1
                let asked: FigurePoseRequest = Self.request(step, time: time)
                var key = asked
                key.time = nil
                if step.hidden {
                    if !wasHidden { heldKey = nil }
                    wasHidden = true
                    continue
                }
                wasHidden = false
                let before = try #require(every.meshPose(for: asked))
                if heldKey == key {
                    skipped += 1
                    #expect(before.frame == shown?.frame, "frame \(k): left out but not the frame on screen")
                    continue
                }
                var resumed = asked
                resumed.resumesHold = heldKey != nil
                let now = try #require(held.meshPose(for: resumed))
                #expect(now.frame == before.frame, "frame \(k): drawn differently")
                #expect(now.holds == held.isSettled(asked), "frame \(k): holds by the Canvas clock's rule")
                shown = now
                heldKey = now.holds && !step.travels ? key : nil
            }
        }
        #expect(skipped == Self.replay { RigPoseSource() }.skipped)
        // (with the bundled manifest nothing in the script holds; the drawn seats' replay holds the drawn frames, as before)
    }

    @Test("what settles: the drawn pose once its posture change is over, a posture's clips or a preview at a DEBUG freeze; never the walk, moving actions or moving clips")
    func settles() {
        #expect(skipped == Self.replay { RigPoseSource(postures: Self.drawnSeats) }.skipped)
        let reading = Self.request(Step(posture: .reading, frames: 1), time: Self.t0)
        _ = source.pose(for: reading)
        #expect(source.isSettled(reading), "the drawn pose, no posture change")
        let walking = Self.request(Step(posture: .walking, frames: 1), time: Self.t0 + 1)
        _ = source.pose(for: walking)
        #expect(!source.isSettled(walking), "the walk moves")
        let back = Self.request(Step(posture: .reading, frames: 1), time: Self.t0 + 1 + 1.0 / 30)
        _ = source.pose(for: back)
        #expect(!source.isSettled(back), "blending into the drawn pose")
        var still = reading
        still.time = nil
        #expect(!source.isSettled(still), "a still is not a frame of the clock")
        var acting = reading
        acting.actions = FigureActions(program: .clip("wave"), freezeAt: nil)
        _ = source.pose(for: acting)
        #expect(!source.isSettled(acting), "actions move")
        // A preview stopped at its freeze holds: the Metal path held it before 8 November 2026, the Canvas clock now too (one
        // rule; past the freeze neither the stage nor its strip budget changes).
        var stopped = reading
        stopped.actions = FigureActions(program: .clip("wave"), freezeAt: 1)
        let early = source.pose(for: stopped)
        #expect(!source.isSettled(stopped), "a preview before its freeze moves")
        stopped.time = Self.t0 + 2
        let stoppedPose = source.pose(for: stopped)
        #expect(source.isSettled(stopped), "a preview past its freeze holds")
        stopped.time = Self.t0 + 6
        #expect(source.pose(for: stopped) == stoppedPose && stoppedPose != early, "and shows the frozen frame later on")
        let tabled = RigPoseSource(triggers: .recommended, postures: Self.drawnSeats)
        _ = tabled.pose(for: reading)
        #expect(tabled.isSettled(reading), "a drawn reading figure holds with the table on: its long-seated cue waits for a seated hold")
        #expect(!RestPoseProvider().isSettled(reading), "the protocol's default: every frame is asked for")
        // The standing figure breathes; stopped at a DEBUG freeze (the UI tests' pin), it holds once its stage has stopped.
        let standing = Self.request(Step(posture: .standing, frames: 1), time: Self.t0)
        _ = tabled.pose(for: standing)
        #expect(!tabled.isSettled(standing), "standing breathes")
        let pinned = RigPoseSource(triggers: .recommended)
        var frozen = standing
        frozen.postureFreezeAt = 0
        _ = pinned.pose(for: frozen)
        #expect(pinned.isSettled(frozen), "a posture's clips stopped at their first frame")
        frozen.time = Self.t0 + 5
        #expect(pinned.pose(for: frozen) == pinned.pose(for: standing.with(time: Self.t0, freezeAt: 0)), "the same frame later")
    }

    @Test("the hold's rules: held while the subject stays, resumed by a new one, released out of sight")
    func rules() {
        var hold = SceneAnimationHold<Int>()
        let t = Date(timeIntervalSinceReferenceDate: 5)
        #expect(hold.heldDate(for: 1) == nil && !hold.resumes(1))
        hold.drew(settled: nil, at: t)
        #expect(hold.heldDate(for: 1) == nil)
        hold.drew(settled: 1, at: t)
        #expect(hold.heldDate(for: 1) == t && !hold.resumes(1))
        #expect(hold.heldDate(for: 2) == nil && hold.resumes(2))
        hold.release()
        #expect(hold.heldDate(for: 1) == nil && !hold.resumes(2))
    }

    @Test("a travelling segment moves before and while it runs, not after it, and not when it goes nowhere")
    func travelMoves() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let travel = SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(60), from: 0.2, to: 0.6)
        #expect(travel.moves(after: start.addingTimeInterval(-5)))
        #expect(travel.moves(after: start.addingTimeInterval(30)))
        #expect(!travel.moves(after: start.addingTimeInterval(60)))
        #expect(!SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(60), from: 0.4, to: 0.4).moves(after: start))
    }

    @Test("one rule for both paths (FigureHold): a settled frame holds unless the figure travels, and travelling asks nothing")
    func oneRule() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let travel = SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(60), from: 0.2, to: 0.6)
        #expect(FigureHold.travels(showsGround: true, travel: travel, at: start))
        #expect(!FigureHold.travels(showsGround: false, travel: travel, at: start), "no ground line, no travel")
        #expect(!FigureHold.travels(showsGround: true, travel: nil, at: start))
        var asked = 0
        func settled() -> Bool {
            asked += 1
            return true
        }
        // Asked outside the expectations: a macro would evaluate `settled()` before the rule could skip it.
        let travelling = FigureHold.mayStop(settled: settled(), showsGround: true, travel: travel, at: start)
        #expect(!travelling)
        #expect(asked == 0, "the pose source is not asked while the figure travels")
        let ended = FigureHold.mayStop(settled: settled(), showsGround: true, travel: travel, at: start.addingTimeInterval(60))
        #expect(ended && asked == 1)
        #expect(!FigureHold.mayStop(settled: false, showsGround: true, travel: nil, at: start))
        // The Metal scene asks the same rule.
        let layout = PlaceholderLayout(size: CGSize(width: 386, height: 428), canvas: .appScreen, slope: .gentle,
                                       insets: SceneLayoutInsets(top: 22 / 428, leading: 16 / 386, bottom: 16 / 428, trailing: 16 / 386))
        let scene = FigureMetalScene(
            parameters: SceneSamples.parameters(position: 0.3), layout: layout, travel: travel, focusEnd: nil, actions: nil,
            pixelsPerPoint: 3
        )
        for time in [start.addingTimeInterval(-5), start.addingTimeInterval(30), start.addingTimeInterval(60)] {
            let t = time.timeIntervalSinceReferenceDate
            #expect(scene.travels(at: t) == FigureHold.travels(showsGround: layout.showsGround, travel: travel, at: time))
            #expect(scene.mayStop(settled: true, at: t) == FigureHold.mayStop(settled: true, showsGround: layout.showsGround, travel: travel, at: time))
        }
    }
}

private extension FigurePoseRequest {
    /// This request at `time`, its posture's clips stopped `freezeAt` seconds after they start.
    func with(time: Double, freezeAt: Double?) -> FigurePoseRequest {
        var request = self
        request.time = time
        request.postureFreezeAt = freezeAt
        return request
    }
}
