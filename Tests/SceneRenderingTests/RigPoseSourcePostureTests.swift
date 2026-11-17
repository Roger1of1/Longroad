import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Postures by data (the postures manifest, `FigurePostures`) and their changes in the pose source: the bundled manifest (the
/// walk, the run for running, the breathing stand, resting and reading seated on the ground, each posture of clips with its own
/// trigger table), a posture change blends, a posture of clips sits down and stands up, resting and reading change over
/// seated, the standing figure's picks keep out of its changes, and the stretch's hand-over can be found ahead.
/// tools/figure-rig/app-probe (`check`, `release-poses`) runs the same off the Mac.
@Suite("Rig pose source: postures")
struct RigPoseSourcePostureTests {
    private static let t0 = 2_000.0

    /// The product's standing table of the requests' cell (the reference with no level at steady energy, at rest).
    static let standingTable: FigureActionTriggers =
        FigurePacks.product.triggers(for: FigurePackCell(age: .young, energy: .steady))!.table(for: "standing")!

    /// The bundled manifest with reading drawn, as until 9 November 2026: a drawn posture's change and hold, which no bundled
    /// posture has any more.
    private static let drawnReading: FigurePostures = {
        var manifest = FigurePostures.bundled
        manifest.figures["young"]?.postures["reading"] = .drawn
        return manifest
    }()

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

    /// The ground seat's postures (9 November 2026).
    static let groundRest = FigurePostures.Clips(enter: "sit_ground_down", hold: "sit_ground_idle", exit: "sit_ground_up",
                                                 stillClip: "sit_ground_idle", stillAt: 0)
    static let groundRead = FigurePostures.Clips(enter: "sit_ground_down", hold: "read_ground_idle", exit: "sit_ground_up",
                                                 stillClip: "read_ground_idle", stillAt: 2)

    @Test("the bundled manifest: the walk for walking, the run for running, the breath for standing, the ground seat for resting and reading, each with its table")
    func bundled() {
        let postures = RigPoseSource().postures
        #expect(postures.plan("walking") == .walk && postures.plan("running") == .run)
        let breath = FigurePostures.Clips(hold: "idle_breathe", stillClip: "idle_breathe", stillAt: 0)
        #expect(postures.plan("standing") == .clips(breath))
        #expect(postures.plan("resting") == .clips(Self.groundRest) && postures.plan("reading") == .clips(Self.groundRead))
        // Each posture of clips plays its own table (9 and 10 November 2026): standing the standing picks; resting and reading,
        // seated, their own of clips that keep the seat. Standing and the seat are different stages; resting and reading are
        // different holds of one seat (`seatChangeOver`).
        let product = RigPoseSource(packs: .product)
        let standing = product.source(for: Self.request(posture: .standing, time: Self.t0))
        let reading = product.source(for: Self.request(posture: .reading, time: Self.t0))
        let resting = product.source(for: Self.request(posture: .resting, time: Self.t0))
        #expect(standing.kind != resting.kind && resting.kind != reading.kind && standing.kind != reading.kind, "posture changes")
        let cell = FigurePacks.product.triggers(for: FigurePackCell(age: .young, energy: .steady))!
        for (source, want) in [(standing, cell.table(for: "standing")), (resting, cell.table(for: "resting")), (reading, cell.table(for: "reading"))] {
            if case .posture(_, let actions) = source, case .posture(_, let table) = actions.program {
                #expect(table == want, "each posture its own table")
            } else {
                Issue.record("a posture of clips plays on a stage")
            }
        }
        // Without a change of posture, blending or not draws the same frames.
        for posture in Posture.allCases {
            #expect(Self.frames(RigPoseSource(), [(posture, 20)]) == Self.frames(RigPoseSource(blendsPostures: false), [(posture, 20)]), "\(posture)")
        }
    }

    @Test("a posture change blends over the hand-over's half second, then draws the new posture as it is")
    func blend() {
        // No bundled posture draws the drawn pose since 9 November 2026 (running runs, reading sits): a manifest that names it.
        let blended = Self.frames(RigPoseSource(postures: Self.drawnReading), [(.walking, 30), (.reading, 30)])
        let cut = Self.frames(RigPoseSource(postures: Self.drawnReading, blendsPostures: false), [(.walking, 30), (.reading, 30)])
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

    /// The torso's centre (the drawn hip's point of its art) in figure space, through the strip that holds it.
    private static func torso(_ pose: FigurePose) -> (x: Double, y: Double)? {
        guard let part = pose.parts.first(where: { $0.part == .torso }) else { return nil }
        let box: RigRect = FigurePart.torso.artBox
        let x: Double = FigureOrigin.drawnHip.x - box.x, y: Double = FigureOrigin.drawnHip.y - box.y
        guard let strip = part.strips.first(where: { $0.source.contains(x: x, y: y) }) ?? part.strips.first else { return nil }
        return strip.transform.apply(x: x, y: y)
    }

    @Test("standing with the table: it blends in from the walk and out to it, breathes, picks soon after the change, never in it")
    func standingAlive() throws {
        let product = RigPoseSource(packs: .product)
        // Walk 1 s, stand 70 s, walk 3 s: no frame moves the torso much further than the walk moves it in a frame, and the stand
        // is not the drawn pose.
        let run = Self.frames(product, [(.walking, 30), (.standing, 2100), (.walking, 90)])
        let walk = Self.frames(RigPoseSource(), [(.walking, 60)])
        func steps(_ frames: [FigurePose]) -> [Double] {
            zip(frames, frames.dropFirst()).compactMap { a, b in
                guard let p = Self.torso(a), let q = Self.torso(b) else { return nil }
                return hypot(q.x - p.x, q.y - p.y)
            }
        }
        let walkStep = try #require(steps(walk).max())
        let worst = try #require(steps(run).max())
        #expect(worst <= 1.5 * walkStep + 1, "the largest step \(worst) px against the walk's \(walkStep) px")
        let drawn = RestPoseProvider().pose(for: Self.request(posture: .standing, time: Self.t0))
        #expect(run[30 + 60] != drawn && run[30 + 61] != run[30 + 60], "standing breathes, frame by frame")
        // The stop on a planted foot (under 1.6 s since 13 November 2026, when the stage takes over the stride) and the first wait's
        // shortest (1 s since 10 November 2026; 2 s on 9 November, 20 s before; the packs' standing tables keep it, 14 November
        // 2026): the breath alone.
        let breath = RigPoseSource(packs: nil)
        let alone = Self.frames(breath, [(.walking, 30), (.standing, 600)])
        let first = Self.standingTable.firstWait ?? Self.standingTable.idleWait
        let quietUntil = 30 + Int(((0.5 + first.lowerBound) * 30).rounded(.down))
        #expect(Array(run[30..<quietUntil]) == Array(alone[30..<quietUntil]), "no pick during the change or before a first wait")
        // A pick plays within 6 s (1–3 s from the stop): the frames leave the breath-only figure's.
        #expect(Array(run[quietUntil..<(30 + 180)]) != Array(alone[quietUntil..<(30 + 180)]), "a pick plays within 6 s")
        // Back to walking (13 November 2026): the figure stands a beat (`FigureActionStage.stepOffBeat`) and takes one step before the walk's rig takes over
        // (a pick still playing is cut, faded out over its own fade), so the walk alone within four seconds of being asked for,
        // from the breath and from the middle of a pick.
        for standing in [1800, 1920] {
            let back = RigPoseSource(packs: .product)
            _ = Self.frames(back, [(.walking, 30), (.standing, standing), (.walking, 120)])
            let walking: Bool = back.caches.withLock { c in c.transition == nil && c.shown?.source.kind == .walk }
            #expect(walking, "the walk alone 4 s after it is asked for, after \(standing / 30) s standing")
        }
    }

    @Test("resting and reading change over seated: no stand-up between them; leaving the seat for the walk, the figure stands up first")
    func seatChangeOver() throws {
        let source = RigPoseSource(packs: .product)
        // Walk 1 s, rest 10 s (sit down, rest), read 8 s, rest 4 s, walk 8 s.
        var clipsSeen: [String] = []
        var k = 0
        func run(_ posture: Posture, _ frames: Int) {
            for _ in 0..<frames {
                _ = source.pose(for: Self.request(posture: posture, time: Self.t0 + Double(k) / 30))
                k += 1
                let tops: [String] = source.caches.withLock { c -> [String] in
                    guard let staged = c.stages.last else { return [] }
                    return staged.stage.engine.playing.map(\.clip)
                }
                for name in tops where clipsSeen.last != name && !clipsSeen.suffix(2).contains(name) { clipsSeen.append(name) }
            }
        }
        run(.walking, 30)
        run(.resting, 300)
        let seatedStages: Int = source.caches.withLock { $0.stages.count }
        run(.reading, 240)
        #expect(source.caches.withLock { $0.stages.count } == seatedStages, "the seat's stage goes on, none made for reading")
        #expect(!clipsSeen.contains("sit_ground_up"), "resting to reading stays seated: \(clipsSeen)")
        #expect(clipsSeen.contains("read_ground_idle"), "the book comes up: \(clipsSeen)")
        run(.resting, 120)
        #expect(!clipsSeen.contains("sit_ground_up"), "reading to resting stays seated: \(clipsSeen)")
        run(.walking, 240)
        #expect(clipsSeen.contains("sit_ground_up"), "the walk only after standing up: \(clipsSeen)")
        let walking: Bool = source.caches.withLock { c in c.transition == nil && c.shown?.source.kind == .walk }
        #expect(walking, "walking again 8 s after it is asked for")
    }

    @Test("a clock set back does not freeze a standing Home; each stage is seeded by the second it starts, a frozen one as before")
    func stageClockAndSeed() {
        // Before 10 November 2026 a request more than a moment before the stage's time drew its last pose until the clock caught
        // up: here a minute of the same frame.
        let product = RigPoseSource(packs: .product)
        let before = Self.frames(product, [(.standing, 150)])
        var after: [FigurePose] = []
        for k in 0..<90 { after.append(product.pose(for: Self.request(posture: .standing, time: Self.t0 + 5 - 60 + Double(k) / 30))) }
        #expect(zip(after, after.dropFirst()).allSatisfy { $0 != $1 }, "every frame after the clock went back moves")
        if let last = before.last, let p = Self.torso(last), let q = Self.torso(after[0]) {
            #expect(hypot(q.x - p.x, q.y - p.y) < 5, "the figure goes on from where it was")
        }
        let offset: Double = product.caches.withLock { $0.stages.last?.offset ?? 0 }
        #expect(abs(offset - 60) < 1, "the stage's clock moved on by the set-back: \(offset) s")
        // Seeds: the second a stage starts; a frozen stage (the UI tests' `-DVFigureAt`) keeps the fixed one.
        #expect(RigPoseSource.Staged.seed(startingAt: Self.t0) == RigPoseSource.Staged.seed(startingAt: Self.t0 + 0.9))
        #expect(RigPoseSource.Staged.seed(startingAt: Self.t0) != RigPoseSource.Staged.seed(startingAt: Self.t0 + 1))
        #expect(RigPoseSource.Staged.seed(startingAt: .nan) == RigPoseSource.actionSeed)
        if case .clips(let clips) = product.plan(for: Self.request(posture: .standing, time: Self.t0)) {
            let moving = RigPoseSource.Staged(
                parameters: WalkParameters(), actions: FigureActions(program: .posture(clips, triggers: Self.standingTable), freezeAt: nil),
                firstTime: Self.t0
            )
            let frozen = RigPoseSource.Staged(
                parameters: WalkParameters(), actions: FigureActions(program: .posture(clips, triggers: Self.standingTable), freezeAt: 0),
                firstTime: Self.t0
            )
            #expect(moving.stage.engine.seed == RigPoseSource.Staged.seed(startingAt: Self.t0))
            #expect(frozen.stage.engine.seed == RigPoseSource.actionSeed)
        } else {
            Issue.record("standing plays clips")
        }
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

    @Test("each picture its own posture state: one picture draws as before, two at once each draw what they draw alone")
    func pictures() {
        let script: [(Posture, Int)] = [(.walking, 45), (.reading, 90), (.walking, 60), (.standing, 90), (.walking, 45)]
        func asked(_ posture: Posture, _ k: Int, _ picture: FigurePicture?) -> FigurePoseRequest {
            var r = Self.request(posture: posture, time: Self.t0 + Double(k) / 30)
            r.picture = picture
            return r
        }
        let shared = Self.frames(RigPoseSource(packs: .product), script)
        let postures: [Posture] = script.flatMap { Array(repeating: $0.0, count: $0.1) }
        let one = RigPoseSource(packs: .product), own = FigurePicture()
        #expect(postures.indices.map { one.pose(for: asked(postures[$0], $0, own)) } == shared, "a picture with its own state")
        let lone = RigPoseSource(packs: .product)
        let reading: [FigurePose] = postures.indices.map { lone.pose(for: asked(.reading, $0, nil)) }
        let two = RigPoseSource(packs: .product), a = FigurePicture(), b = FigurePicture()
        var first: [FigurePose] = [], second: [FigurePose] = []
        for k in postures.indices {
            first.append(two.pose(for: asked(postures[k], k, a)))
            second.append(two.pose(for: asked(.reading, k, b)))
        }
        #expect(first == shared && second == reading, "two pictures at once, each as alone")
    }

    @Test("a hand-over kept is no longer being found, so one evicted from the cache is found in the background again")
    func handoverMarks() throws {
        let clip = try #require(FigureActionClips.stretch)
        var caches = RigPoseSource.Caches()
        let found = RigPoseSource.Handover(elapsed: 3.5, phase: 0.5)
        let walks: [WalkParameters] = (0..<5).map { WalkParameters(slopeDegrees: Double($0)) }
        // Mutating calls are made outside the expectations (a macro's operands are immutable).
        for walk in walks.prefix(4) {
            let first = caches.needsHandover(walk, clip: clip), again = caches.needsHandover(walk, clip: clip)
            #expect(first && !again, "to be found, then being found")
            caches.remember(found, walk, clip: clip)
        }
        #expect(caches.preparing.isEmpty)
        caches.remember(found, walks[4], clip: clip)   // the synchronous fallback, for a walk never marked
        #expect(!caches.handovers.contains { $0.parameters == walks[0] }, "evicted (four are kept)")
        let evicted = caches.needsHandover(walks[0], clip: clip)
        #expect(evicted, "found off the main thread again, not on it at a session's end")
    }
}
