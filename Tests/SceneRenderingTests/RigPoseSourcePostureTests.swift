import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Postures by data (the postures manifest, `FigurePostures`) and their changes in the pose source: today's manifest plays what
/// the app played before it, a posture change blends, a posture of clips sits down and stands up, and the stretch's hand-over
/// can be found ahead. tools/figure-rig/app-probe (`check`, `release-poses`) runs the same off the Mac.
@Suite("Rig pose source: postures")
struct RigPoseSourcePostureTests {
    private static let t0 = 2_000.0

    private static func request(posture: Posture = .walking, time: TimeInterval? = nil) -> FigurePoseRequest {
        FigurePoseRequest(parameters: SceneSamples.parameters(slope: .gentle, bodyTier: 0, posture: posture), slopeDegrees: SlopeTier.gentle.degrees,
                          time: time)
    }

    /// A sequence of postures at 30 fps from `t0`, each for its count of frames.
    private static func frames(_ source: RigPoseSource, _ postures: [(Posture, Int)]) -> [FigurePose] {
        var out: [FigurePose] = []
        for (posture, count) in postures {
            for _ in 0..<count { out.append(source.pose(for: request(posture: posture, time: t0 + Double(out.count) / 30))) }
        }
        return out
    }

    @Test("the bundled manifest plays what the app played before it: the walk for walking, the drawn pose for the rest")
    func bundled() {
        let postures = RigPoseSource().postures
        #expect(postures.plan("walking") == .walk)
        for posture in Posture.allCases where posture != .walking { #expect(postures.plan(posture.rawValue) == .drawn, "\(posture)") }
        // Without a change of posture, blending or not draws the same frames.
        for posture in Posture.allCases {
            #expect(Self.frames(RigPoseSource(), [(posture, 20)]) == Self.frames(RigPoseSource(blendsPostures: false), [(posture, 20)]), "\(posture)")
        }
    }

    @Test("a posture change blends over the hand-over's half second, then draws the new posture as it is")
    func blend() {
        let blended = Self.frames(RigPoseSource(), [(.walking, 30), (.reading, 30)])
        let cut = Self.frames(RigPoseSource(blendsPostures: false), [(.walking, 30), (.reading, 30)])
        let drawn = RestPoseProvider().pose(for: Self.request(posture: .reading, time: Self.t0))
        #expect(cut[30] == drawn, "the cut draws the drawn pose at once")
        #expect(blended[30] != drawn && blended[31] != drawn, "the blend starts from the walk")
        #expect(blended[30 + 16] == drawn && blended.last == drawn, "after 0.5 s the drawn pose itself")
        #expect(blended[..<30] == cut[..<30], "the walk before the change is the same")
    }

    @Test("a posture of clips: it sits down, holds, and stands up before the walk takes over; its still is its clip's")
    func clips() {
        let clips = FigurePostures.Clips(enter: "sit_down", hold: "sit_idle", exit: "stand_up", stillClip: "sit_idle", stillAt: 1)
        var manifest = FigurePostures.builtIn
        manifest.figures["young"]?.postures["reading"] = .clips(clips)
        let source = RigPoseSource(postures: manifest.checked(against: .bundled))
        #expect(source.plan(for: Self.request(posture: .reading)) == .clips(clips))
        let run = Self.frames(source, [(.walking, 30), (.reading, 240), (.walking, 240)])
        let walk = Self.frames(RigPoseSource(), [(.walking, 510)])
        #expect(run[30 + 200] != RestPoseProvider().pose(for: Self.request(posture: .reading, time: 0)), "seated, not drawn")
        #expect(run[270 + 15] != walk[270 + 15], "standing up after the walk is asked for")
        let still = Self.request(posture: .reading)
        let expected = FigureActionPlayer.still(of: FigureClipLibrary.bundled["sit_idle"]!, at: 1, parameters: RigPoseSource.parameters(for: still),
                                                stripTolerance: RigPoseSource.stripTolerance).pose
        #expect(source.pose(for: still) == expected)
        // A manifest naming a clip the bundle lacks keeps the drawn pose.
        manifest.figures["young"]?.postures["reading"] = .clips(FigurePostures.Clips(hold: "no_such_clip"))
        #expect(manifest.checked(against: .bundled).plan("reading") == .drawn)
    }

    @Test("the stretch's hand-over found ahead gives the frames one found on the first focus-end frame gives")
    func handoverAhead() throws {
        let clip = try #require(FigureActionClips.stretch)
        let walk = RigPoseSource.parameters(for: Self.request(time: Self.t0))
        let ahead = RigPoseSource(), late = RigPoseSource()
        ahead.prepareHandover(walk, clip: clip)
        #expect(ahead.knowsHandover(walk, clip: clip))
        for frame in 0..<150 {
            var r = Self.request(time: Self.t0 + Double(frame) / 30)
            r.focusEnd = Self.t0 + 0.2
            #expect(ahead.pose(for: r) == late.pose(for: r), "frame \(frame)")
        }
    }
}
