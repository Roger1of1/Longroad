import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// A calm figure in the pose source (Roger, 13 November 2026: "走着走着突然蹲下来，就是非常不自然"): a posture change the person
/// watches is bridged (the stride finishes and stops on a planted foot, the figure stands a beat, then lowers itself; a seat is left by
/// rising, standing a beat and stepping off), and a change nobody watched (a cold launch, the app back from the background, a sheet
/// closing over the picture) is not acted out. FigureRigTests' `CalmFigureTests` holds the stage's side; tools/figure-rig/app-probe
/// (`check`, `checkCalm`) runs the same off the Mac. Since the merge of 17 November 2026 the source plays the action pruning's
/// packs (`FigurePacks.product`); the requests here are of the young figure, whose walk at these tiers' bands does not stop on the
/// way at the first seconds of these scripts (`FigureWalkBreaks.first`, 3-8 s).
@Suite("Rig pose source: a calm figure")
struct RigPoseSourceCalmTests {
    private static let t0 = 2_000.0

    private static func request(slope: SlopeTier = .gentle, tier: Int = 0, posture: Posture, time: TimeInterval) -> FigurePoseRequest {
        FigurePoseRequest(parameters: SceneSamples.parameters(slope: slope, bodyTier: tier, posture: posture), slopeDegrees: slope.degrees, time: time)
    }

    /// The torso's centre (the drawn hip's point of its art) in figure space, through the strip that holds it.
    private static func torso(_ pose: FigurePose) -> (x: Double, y: Double)? {
        guard let part = pose.parts.first(where: { $0.part == .torso }) else { return nil }
        let box: RigRect = FigurePart.torso.artBox
        let x: Double = FigureOrigin.drawnHip.x - box.x, y: Double = FigureOrigin.drawnHip.y - box.y
        guard let strip = part.strips.first(where: { $0.source.contains(x: x, y: y) }) ?? part.strips.first else { return nil }
        return strip.transform.apply(x: x, y: y)
    }

    /// One frame of `play`: the posture asked for, what the stage drawn plays (empty while the walk's rig draws), its locomotion (nil
    /// while the rig draws), whether it has left its posture, and the torso's step since the frame before.
    struct Frame {
        var t: Double
        var posture: Posture
        var clips: [String]
        var locomotion: FigureActionPlayer.Locomotion?
        var hasLeft: Bool
        var step: Double
    }

    /// A script of (posture, seconds) from `t0` at 30 fps; a nil posture is the picture out of sight for that long (no frame asked for).
    private static func play(_ source: RigPoseSource, _ script: [(Posture?, Double)], slope: SlopeTier = .gentle, tier: Int = 0) -> [Frame] {
        var frames: [Frame] = []
        var k = 0
        var last: (x: Double, y: Double)?
        for (posture, seconds) in script {
            guard let posture else {
                k += Int((seconds * 30).rounded())
                last = nil
                continue
            }
            for _ in 0..<Int((seconds * 30).rounded()) {
                let t: Double = Double(k) / 30
                let pose: FigurePose = source.pose(for: request(slope: slope, tier: tier, posture: posture, time: t0 + t))
                let centre = torso(pose)
                let state: (clips: [String], locomotion: FigureActionPlayer.Locomotion, hasLeft: Bool)? = source.caches.withLock { c in
                    c.stages.last.map { ($0.stage.engine.playing.map(\.clip), $0.stage.engine.locomotion, $0.stage.hasLeft) }
                }
                let byStage: Bool = source.caches.withLock { c in !(c.transition == nil && c.shown?.source.kind == .walk) }
                var step = 0.0
                if let centre, let last { step = hypot(centre.x - last.x, centre.y - last.y) }
                frames.append(Frame(t: t, posture: posture, clips: byStage ? (state?.clips ?? []) : [], locomotion: byStage ? state?.locomotion : nil,
                                    hasLeft: state?.hasLeft ?? false, step: step))
                last = centre
                k += 1
            }
        }
        return frames
    }

    private static func first(_ frames: [Frame], from: Double = 0, _ test: (Frame) -> Bool) -> Double? {
        frames.first { $0.t >= from && test($0) }?.t
    }

    /// The torso's largest step in a frame while the walk walks.
    private static func walkStep() -> Double {
        let frames = play(RigPoseSource(), [(.walking, 3)])
        return frames.map(\.step).max() ?? 0
    }

    @Test("walking to a seat, watched: the stride stops on a planted foot, the figure stands its beat, then lowers itself, nothing played over a stride")
    func walkToSeat() throws {
        let walkStep: Double = Self.walkStep()
        let down = try #require(FigureClipLibrary.bundled["sit_ground_down"])
        #expect(down.duration >= 2.5, "the lowering is unhurried")
        for (slope, tier) in [(SlopeTier.flat, 0), (.gentle, 0), (.uphill, 1), (.steep, 2)] {
            for posture in [Posture.resting, .reading] {
                let label = "\(posture.rawValue) on \(slope.rawValue), body \(tier)"
                let run = Self.play(RigPoseSource(packs: .product), [(.walking, 1), (posture, 9)], slope: slope, tier: tier)
                let stood = Self.first(run, from: 1) { $0.locomotion == .standing }
                let lowers = Self.first(run, from: 1) { $0.clips.contains("sit_ground_down") }
                let both = try #require(stood.flatMap { s in lowers.map { (s, $0) } }, "\(label): it stops and lowers itself")
                #expect(both.0 - 1 <= 1.6, "\(label): the stride stops within \(both.0 - 1) s")
                // (14 November 2026, the motion lane: the beat moved into `sit_ground_down`, so only a tick or two stand between the
                // stop and the lowering, `FigureActionStage.standBeat`; 0.8 s on 13 November)
                #expect(both.1 - both.0 >= FigureActionStage.standBeat - 0.05 && both.1 - both.0 <= 0.3, "\(label): stands \(both.1 - both.0) s before it lowers itself")
                #expect(run.filter { $0.t >= 1 && $0.t < both.1 && $0.locomotion != .standing }.allSatisfy { $0.clips.isEmpty }, "\(label): no clip over a stride")
                let worst: Double = run.filter { $0.t >= 1 && $0.t < both.1 + 0.1 }.map(\.step).max() ?? 0
                #expect(worst <= 1.5 * walkStep + 1, "\(label): the torso moves \(worst) px a frame (the walk's \(walkStep))")
            }
        }
        // Standing: the stride stops on a planted foot too.
        let run = Self.play(RigPoseSource(packs: .product), [(.walking, 1), (.standing, 6)])
        let stood = Self.first(run, from: 1) { $0.locomotion == .standing }
        #expect(stood.map { $0 - 1 <= 1.6 } == true)
        #expect(run.filter { $0.t >= 1 && $0.t < (stood ?? 99) && $0.locomotion != .standing }.allSatisfy { $0.clips.isEmpty })
        #expect((run.filter { $0.t >= 1 }.map(\.step).max() ?? 0) <= 1.5 * walkStep + 1)
    }

    @Test("a seat to the walk, watched: the figure rises, stands a beat, steps off, and only then does the walk's rig draw")
    func seatToWalk() throws {
        let walkStep: Double = Self.walkStep()
        for (slope, tier) in [(SlopeTier.flat, 0), (.steep, 2)] {
            let label = "on \(slope.rawValue), body \(tier)"
            let run = Self.play(RigPoseSource(packs: .product), [(.walking, 1), (.resting, 12), (.walking, 9)], slope: slope, tier: tier)
            let rose = Self.first(run, from: 13) { $0.clips.contains("sit_ground_up") }
            let left = Self.first(run, from: 13) { $0.hasLeft && $0.locomotion == .standing }
            let steps = Self.first(run, from: 13) { $0.locomotion == .starting }
            let walks = Self.first(run, from: 13) { $0.locomotion == nil && $0.posture == .walking }
            #expect(rose != nil && walks != nil, "\(label): rose \(String(describing: rose)), walks \(String(describing: walks))")
            let both = try #require(left.flatMap { l in steps.map { (l, $0) } }, "\(label): stood and stepped")
            // (14 November 2026: the rise ends in its balance, so the beat before the step is `FigureActionStage.stepOffBeat`)
            #expect(both.1 - both.0 >= FigureActionStage.stepOffBeat - 0.05 && both.1 - both.0 <= FigureActionStage.stepOffBeat + 0.2,
                    "\(label): stands \(both.1 - both.0) s before the first step")
            let worst: Double = run.filter { $0.t >= both.0 }.map(\.step).max() ?? 0
            #expect(worst <= 1.5 * walkStep + 1, "\(label): the torso moves \(worst) px a frame from the stand to the stride (the walk's \(walkStep))")
        }
    }

    @Test("coming into sight: a cold launch, the app back from the background and a sheet closing over the picture find the figure in its posture, not acting it out")
    func comingIntoSight() {
        for posture in [Posture.resting, .reading, .standing] {
            let hold: String = posture == .resting ? "sit_ground_idle" : posture == .reading ? "read_ground_idle" : "idle_breathe"
            let launch = Self.play(RigPoseSource(packs: .product), [(posture, 12)])
            #expect(launch[0].clips == [hold], "\(posture.rawValue): the hold at the first frame of a cold launch: \(launch[0].clips)")
            #expect(launch.allSatisfy { !$0.clips.contains("sit_ground_down") }, "\(posture.rawValue): a cold launch never sits down")
            // Away (30 s with no frame asked for), the posture changed meanwhile.
            let away = Self.play(RigPoseSource(packs: .product), [(.walking, 3), (nil, 30), (posture, 12)])
            #expect(away.first { $0.t >= 33 }.map { $0.clips == [hold] } == true, "\(posture.rawValue): the hold at once after 30 s away")
            #expect(away.filter { $0.t >= 33 }.allSatisfy { !$0.clips.contains("sit_ground_down") && $0.locomotion != .stopping && $0.locomotion != .starting })
            guard posture != .standing else { continue }
            // Seated and away, the posture changes to walking meanwhile: no stand-up for a change nobody watched.
            let walkAfter = Self.play(RigPoseSource(packs: .product), [(posture, 12), (nil, 30), (.walking, 3)])
            #expect(walkAfter.filter { $0.t >= 42 }.allSatisfy { !$0.clips.contains("sit_ground_up") && $0.locomotion == nil })
            // The same posture before and after the gap: the stage goes on.
            let same = RigPoseSource(packs: .product)
            _ = Self.play(same, [(posture, 12)])
            let stagesBefore: Int = same.caches.withLock { $0.stages.count }
            let again = Self.play(same, [(nil, 42), (posture, 3)])
            #expect(again.allSatisfy { !$0.clips.contains("sit_ground_down") && !$0.clips.contains("sit_ground_up") }, "\(posture.rawValue): the seat is kept")
            #expect(same.caches.withLock { $0.stages.count } == stagesBefore, "\(posture.rawValue): the same stage")
        }
        let sheet = Self.play(RigPoseSource(packs: .product), [(.walking, 3), (nil, 20), (.resting, 8)])
        #expect(sheet.filter { $0.t >= 23 }.allSatisfy { !$0.clips.contains("sit_ground_down") }, "a sheet over the walk, resting beneath: already seated")
    }
}
