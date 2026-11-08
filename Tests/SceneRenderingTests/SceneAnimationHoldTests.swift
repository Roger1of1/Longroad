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

    @Test("every frame drawn is the frame drawn before; every frame left out is the frame on screen; most drawn-pose frames are left out")
    func replayMatches() {
        let product = Self.replay { RigPoseSource() }
        #expect(product.mismatches.isEmpty, "\(product.mismatches.prefix(5))")
        // The postures that draw the drawn pose (reading, resting); standing breathes since 4 November 2026.
        let drawn = RigPoseSource().postures
        let staticFrames: Int = Self.script.filter { !$0.hidden && !$0.travels && drawn.plan($0.posture.rawValue) == .drawn }
            .reduce(0) { $0 + max(0, $1.frames - 20) }
        #expect(product.skipped >= staticFrames, "\(product.skipped) left out, at least \(staticFrames) expected")
        let prompt = Self.replay({ RigPoseSource() }, stale: 1)
        #expect(prompt.mismatches.isEmpty && prompt.skipped == product.skipped)
    }

    @Test("without resumesHold the walk after a held pose would cut instead of blending")
    func flagIsNeeded() {
        #expect(!Self.replay({ RigPoseSource() }, stale: 0).mismatches.isEmpty)
    }

    @Test("with the trigger table on or a posture of clips the replay matches, and those figures keep their frames")
    func otherSources() {
        let product = Self.replay { RigPoseSource() }
        let triggered = Self.replay { RigPoseSource(triggers: .recommended) }
        #expect(triggered.mismatches.isEmpty, "\(triggered.mismatches.prefix(5))")
        // The table plays over the standing figure's breath, which moves with it or without it, and a drawn reading figure
        // holds either way (its long-seated cue waits for a seated hold): the same frames left out.
        #expect(triggered.skipped > 0 && triggered.skipped == product.skipped)
        let clips = FigurePostures.Clips(enter: "sit_down", hold: "sit_idle", exit: "stand_up", stillClip: "sit_idle", stillAt: 1)
        var manifest = FigurePostures.builtIn
        manifest.figures["young"]?.postures["reading"] = .clips(clips)
        let seated = manifest.checked(against: .bundled)
        let sitting = Self.replay { RigPoseSource(postures: seated) }
        #expect(sitting.mismatches.isEmpty, "\(sitting.mismatches.prefix(5))")
        #expect(sitting.skipped < product.skipped)
    }

    @Test("the Metal path's display link stops by the same rule: the same frames left out, every drawn mesh frame as before")
    func meshHold() throws {
        let every = RigPoseSource(), held = RigPoseSource()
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
    }

    @Test("what settles: the drawn pose once its posture change is over, a posture's clips at a DEBUG freeze; never the walk, actions or moving clips")
    func settles() {
        let source = RigPoseSource()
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
        let tabled = RigPoseSource(triggers: .recommended)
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
