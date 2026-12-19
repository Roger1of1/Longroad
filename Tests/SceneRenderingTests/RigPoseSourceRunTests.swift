import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Running (9 November 2026, Roger: "全面开干", "继续优化"; the postures manifest's `run`): the procedural run, FigureRig's walk with
/// `WalkGait.run`. Its still is the settled run mid-flight; it never holds a frame; walking to running and back on screen is a
/// change of gait on the rig shown, the phase running on; leaving the run for another posture slows it to the walk on the same rig
/// before the blend; coming into it from standing blends into a walk that speeds up into the run.
/// tools/figure-rig/app-probe (`check`'s `checkRun`, `release-poses`) runs the same off the Mac.
@Suite("Rig pose source: running")
struct RigPoseSourceRunTests {
    private static let t0 = 3_000.0

    private static func request(posture: Posture = .running, time: TimeInterval? = nil) -> FigurePoseRequest {
        FigurePoseRequest(parameters: SceneSamples.parameters(slope: .steady, bodyTier: 0, posture: posture), slopeDegrees: SlopeTier.steady.degrees,
                          time: time)
    }

    @Test("running plays the run: the young body's run on a Steady day; its still mid-flight; it never holds a frame")
    func plays() {
        let source = RigPoseSource()
        #expect(source.plan(for: Self.request()) == .run)
        let run: WalkParameters = RigPoseSource.parameters(for: Self.request(), gait: .run)
        var expected = WalkParameters(slopeDegrees: SlopeTier.steady.degrees)
        expected.gait = .run
        #expect(run == expected)
        #expect(RigPoseSource.walk(for: Self.request()) == nil, "running is not the walk")
        let still: FigurePose = FigureRig.settledPose(phase: RigPoseSource.runStillPhase, parameters: run, stripTolerance: RigPoseSource.stripTolerance)
        #expect(source.pose(for: Self.request()) == still)
        #expect(source.pose(for: Self.request()) != source.pose(for: Self.request(posture: .walking)), "the run's still is not the walk's")
        for k in 0..<10 {
            let r = Self.request(time: Self.t0 + Double(k) / 30)
            _ = source.pose(for: r)
            #expect(!source.isSettled(r), "the run moves")
        }
    }

    @Test("walking to running and back on screen changes the gait of the walk shown: one rig, the phase running on")
    func changeOfGait() throws {
        var caches = RigPoseSource.Caches()
        let walk = WalkParameters()
        var run = walk
        run.gait = .run
        _ = caches.walkingPose(walk, at: Self.t0)
        _ = caches.walkingPose(walk, at: Self.t0 + 1.0 / 30)
        let phase: Double = caches.walks.last!.phase(at: Self.t0 + 2.0 / 30)
        _ = caches.walkingPose(run, at: Self.t0 + 2.0 / 30)
        #expect(caches.walks.count == 1 && caches.walks[0].parameters == run)
        #expect(abs(caches.walks[0].phase(at: Self.t0 + 2.0 / 30) - phase) < 1e-9)
        _ = caches.walkingPose(run, at: Self.t0 + 3.0 / 30)
        #expect(caches.walks[0].rig.isEasingGait, "the run eases in")
        _ = caches.walkingPose(run, at: Self.t0 + 1)
        #expect(!caches.walks[0].rig.isEasingGait, "in after 0.7 s")
        _ = caches.walkingPose(walk, at: Self.t0 + 1 + 1.0 / 30)
        #expect(caches.walks.count == 1 && caches.walks[0].parameters == walk, "and back")
        // A walk not on screen (the picture held or away) is not changed: the run starts on its own rig.
        var away = RigPoseSource.Caches()
        _ = away.walkingPose(walk, at: Self.t0)
        _ = away.walkingPose(run, at: Self.t0 + 5)
        #expect(away.walks.count == 2 && away.walks.last!.parameters == run && !away.walks.last!.rig.isEasingGait)
    }

    @Test("running to standing slows to the walk on the same rig before the blend; standing to running speeds up from the walk")
    func toAndFromStanding() {
        let source = RigPoseSource()
        var frames: [FigurePose] = []
        for k in 0..<30 { frames.append(source.pose(for: Self.request(time: Self.t0 + Double(k) / 30))) }
        let leave: Double = Self.t0 + 1
        frames.append(source.pose(for: Self.request(posture: .standing, time: leave)))
        let slowing: Bool = source.caches.withLock { c in
            guard let t = c.transition, t.slowing, t.blendStart == nil, case .walk(let p, _, _) = t.from else { return false }
            return p.gait == RigPoseSource.walkGait
        }
        #expect(slowing, "the run slows to the walk first")
        for k in 1..<90 { frames.append(source.pose(for: Self.request(posture: .standing, time: leave + Double(k) / 30))) }
        let blended: Bool = source.caches.withLock { c in c.transition == nil }
        #expect(blended, "the blend is over within three seconds")
        // and back: the run's rig starts as the walk and eases into the run
        // (the standing figure stands a beat and takes a step first, 13 November 2026: the walk's rig starts within 4 s)
        let back: Double = leave + 3
        for k in 0..<120 { _ = source.pose(for: Self.request(time: back + Double(k) / 30)) }
        let running: Bool = source.caches.withLock { c in c.walks.last?.parameters.gait == .run }
        #expect(running)
    }
}
