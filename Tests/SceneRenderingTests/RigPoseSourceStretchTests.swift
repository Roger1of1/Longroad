import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The stretch at a focus session's end (Roger, 30 October 2026: "a stretch when a focus session ends, then the figure walks
/// on"): `RigPoseSource` with a request's `focusEnd`. Pure logic; tools/figure-rig/app-probe (`run.sh check`) runs the same
/// checks off the Mac.
@Suite("Rig pose source: the stretch at a focus session's end")
struct RigPoseSourceStretchTests {

    /// The session's end on the renderer's clock.
    private static let end: Double = 800_000_000

    private static func request(
        slope: SlopeTier = .gentle, bodyTier: Int = 0, posture: Posture = .walking, time: TimeInterval?, focusEnd: TimeInterval? = end
    ) -> FigurePoseRequest {
        FigurePoseRequest(
            parameters: SceneSamples.parameters(slope: slope, bodyTier: bodyTier, posture: posture), slopeDegrees: slope.degrees,
            time: time, focusEnd: focusEnd
        )
    }

    private static func walk() throws -> WalkParameters {
        try #require(RigPoseSource.walk(for: request(time: nil)))
    }

    private static func clip() throws -> FigureClip {
        try #require(FigureActionClips.stretch, "the bundled stretch reads")
    }

    /// The clip player as `RigPoseSource.Stretch` scripts it, run on its own to `elapsed` seconds after the end.
    private static func scripted(to elapsed: Double) throws -> FigureActionPlayer {
        var player = RigPoseSource.Stretch.player(try walk(), clip: try clip())
        RigPoseSource.Stretch.run(&player, from: 0, to: elapsed)
        return player
    }

    /// The stretch Roger approved on `main` (30 October 2026) is the lab's stretch before rig v2: its frozen version 1 copy
    /// (`tools/fixtures/clips-v1/stretch.json`, the same file but its `$schema` path). The lab's current stretch (version 2,
    /// retuned) is FigureRig's bundled one; switching the app to it is Roger's call (`claude/animation-main`, 31 October 2026).
    @Test("The bundled clip is the lab's version 1 stretch, the one Roger approved, line for line")
    func bundledClip() throws {
        let lab = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("examples/character-parts-lab/tools/fixtures/clips-v1/stretch.json")
        let bundled = try #require(FigureActionClips.url(named: "stretch"))
        func lines(_ url: URL) throws -> [Substring] {
            try String(decoding: Data(contentsOf: url), as: UTF8.self).split(separator: "\n").filter { !$0.contains("\"$schema\"") }
        }
        #expect(try lines(bundled) == lines(lab), "Resources/figure-clip-stretch.json is the frozen version 1 stretch")
        let clip = try Self.clip()
        #expect(clip.name == "stretch" && clip.track == .body && clip.entry == .stand && clip.version == 1)
        let labClip = try FigureClip(json: Data(contentsOf: lab))
        #expect(clip == labClip)
    }

    @Test("From the session's end the stretch plays, then one step, and the walk blends in where that step lands")
    func stretchThenWalk() throws {
        let walk = try Self.walk()
        let clip = try Self.clip()
        let handover = try #require(RigPoseSource.Handover.find(walk, clip: clip))
        // After the clip (3 s) and one step (0.35–0.8 s), at the far heel's strike (the far foot steps, phase 0.5).
        #expect(handover.elapsed > clip.duration && handover.elapsed < clip.duration + 1, "\(handover.elapsed)")
        #expect(abs(handover.phase - 0.5) < 0.02, "\(handover.phase)")
        let source = RigPoseSource()
        var frame = 1
        while Double(frame) / 30 < handover.elapsed {
            let time: Double = Self.end + Double(frame) / 30
            let pose = source.pose(for: Self.request(time: time))
            if frame % 9 == 0 {
                let scripted: FigureActionPlayer = try Self.scripted(to: time - Self.end)
                #expect(pose == RigPoseSource.Stretch.drawn(scripted.pose()), "frame \(frame): the stretch's")
            }
            frame += 1
        }
        // Mid-stretch the hands are overhead: a stretch, not a stand or a walk; the eyes the clip closes stay open, every part
        // its own art (`stretchAttachments`, as on `main`).
        let overhead = try Self.scripted(to: 1.3)
        let joints = overhead.joints()
        #expect(joints.arms.allSatisfy { $0.hand.y < joints.head.y })
        #expect(overhead.attachments["features"] == "eyesClosed", "the clip closes the eyes")
        #expect(!RigPoseSource.stretchAttachments)
        #expect(source.pose(for: Self.request(time: Self.end + 1.3)).parts.allSatisfy { $0.attachment == nil }, "drawn as on main")
        while Double(frame) / 30 < handover.elapsed + RigPoseSource.Handover.blend + 1.5 {
            _ = source.pose(for: Self.request(time: Self.end + Double(frame) / 30))
            frame += 1
        }
        // After the blend, the walk from the hand-over at the player's phase, carrying the step on.
        let after: Double = Self.end + Double(frame - 1) / 30
        var anchored = RigPoseSource.Walk(
            parameters: walk, firstTime: Self.end + handover.elapsed, phase: handover.phase, anchor: Self.end
        )
        anchored.advance(to: Self.end + handover.elapsed)
        #expect(source.pose(for: Self.request(time: after)) == anchored.pose(at: after))
        let expected: Double = (handover.phase + (after - Self.end - handover.elapsed) / walk.cycleDuration)
            .truncatingRemainder(dividingBy: 1)
        let shown: Double = anchored.phase(at: after)
        #expect(min(abs(shown - expected), 1 - abs(shown - expected)) < 0.01, "\(shown) vs \(expected)")
    }

    @Test("The same pose for the same time, whatever was asked before (strictly through the blend)")
    func deterministic() throws {
        let handover = try #require(RigPoseSource.Handover.find(try Self.walk(), clip: try Self.clip()))
        let blendEnd: Double = handover.elapsed + RigPoseSource.Handover.blend
        let everyFrame = RigPoseSource()
        var frame = 0
        for elapsed in [0.0, 0.7, 2.0, 2.9, handover.elapsed + 0.1, handover.elapsed + 0.45, handover.elapsed + 1.2] {
            while Double(frame) / 30 < elapsed {
                _ = everyFrame.pose(for: Self.request(time: Self.end + Double(frame) / 30))
                frame += 1
            }
            let time: Double = Self.end + elapsed
            let fresh = RigPoseSource().pose(for: Self.request(time: time))
            #expect(everyFrame.pose(for: Self.request(time: time)) == fresh, "\(elapsed) s: as frame by frame")
            // After the blend the walk keeps the walk's rules (a time under a second behind gives its latest pose).
            guard elapsed < blendEnd else { continue }
            let backwards = RigPoseSource()
            _ = backwards.pose(for: Self.request(time: time + 0.3))
            #expect(backwards.pose(for: Self.request(time: time)) == fresh, "\(elapsed) s: after a frame 0.3 s later")
            _ = backwards.pose(for: Self.request(time: Self.end + 5.5))
            #expect(backwards.pose(for: Self.request(time: time)) == fresh, "\(elapsed) s: after the walk's frames")
        }
    }

    @Test("No stretch in stills, before the end, without the clip, or in the other postures")
    func noStretch() throws {
        let walk = try Self.walk()
        let source = RigPoseSource()
        let settled = FigureRig.settledPose(phase: RigPoseSource.stillPhase, parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
        #expect(source.pose(for: Self.request(time: nil)) == settled, "widgets and Reduce Motion: the still")
        #expect(RigPoseSource().pose(for: Self.request(time: Self.end - 0.5))
                == RigPoseSource().pose(for: Self.request(time: Self.end - 0.5, focusEnd: nil)), "before the end: the walk")
        #expect(RigPoseSource(stretch: nil).pose(for: Self.request(time: Self.end + 1))
                == RigPoseSource(stretch: nil).pose(for: Self.request(time: Self.end + 1, focusEnd: nil)), "no clip: the walk")
        // The other postures play as they would without the session (each on a fresh source, so no posture change blends): the
        // drawn ones the drawn pose, the standing breath, the run and the ground seat their own (the trigger table's stretch
        // on a standing figure is FigureActionsRenderingTests'). Only a posture that plays the walk stretches: running runs
        // since 9 November 2026 and does not; a manifest that has running play the walk (as Release's did for a day before
        // the run cycle) stretches as walking does.
        let drawn: FigurePose = RestPoseProvider.pose(slopeDegrees: SlopeTier.gentle.degrees)
        var walkingRun = FigurePostures.bundled
        walkingRun.figures["young"]?.postures["running"] = .walk
        #expect(RigPoseSource(postures: walkingRun).pose(for: Self.request(posture: .running, time: Self.end + 1))
                == RigPoseSource().pose(for: Self.request(time: Self.end + 1)), "a running figure that walks stretches as walking does")
        for posture in [Posture.standing, .running, .reading, .resting] {
            let after = RigPoseSource().pose(for: Self.request(posture: posture, time: Self.end + 1))
            #expect(after == RigPoseSource().pose(for: Self.request(posture: posture, time: Self.end + 1, focusEnd: nil)), "\(posture)")
            if RigPoseSource().plan(for: Self.request(posture: posture, time: Self.end + 1)) == .drawn { #expect(after == drawn, "\(posture)") }
        }
    }

    @Test("The stretch stays inside the figure's canvas on every slope and body")
    func insideTheCanvas() {
        let canvas: RigRect = WatercolorArt.figureCanvas
        for slope in SlopeTier.allCases {
            for tier in [0, 2, 4] {
                let source = RigPoseSource()
                var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
                for frame in 0...Int(5.5 * 30) {
                    let pose = source.pose(for: Self.request(slope: slope, bodyTier: tier, time: Self.end + Double(frame) / 30))
                    for strip in pose.parts.flatMap(\.strips) {
                        let s: RigRect = strip.source
                        for (x, y) in [(s.x, s.y), (s.x + s.width, s.y), (s.x, s.y + s.height), (s.x + s.width, s.y + s.height)] {
                            let p = strip.transform.apply(x: x, y: y)
                            minX = min(minX, p.x)
                            minY = min(minY, p.y)
                            maxX = max(maxX, p.x)
                            maxY = max(maxY, p.y)
                        }
                    }
                }
                #expect(minX >= canvas.x && maxX <= canvas.x + canvas.width, "\(slope) tier \(tier): x \(minX)…\(maxX)")
                #expect(minY >= canvas.y && maxY <= canvas.y + canvas.height, "\(slope) tier \(tier): y \(minY)…\(maxY)")
            }
        }
    }

    @Test("The app screen's context carries the session's end; a widget's has none")
    func context() {
        let ended = Date(timeIntervalSinceReferenceDate: Self.end)
        #expect(SceneRenderContext.appScreen(focusEnd: ended).focusEnd == ended)
        #expect(SceneRenderContext.appScreen(focusEnd: ended).resolved(reduceMotion: true).animatesLimbs == false)
        #expect(SceneRenderContext.widget(.systemSmall).focusEnd == nil)
    }
}
