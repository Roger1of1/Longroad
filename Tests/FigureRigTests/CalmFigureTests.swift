import Foundation
import Testing
@testable import FigureRig

/// A calm figure (Roger, 13 November 2026, after using the app: "这个人物得去掉有一些莫名其妙的动作，比如说走着走着突然蹲下来，
/// 就是非常不自然"): nothing the figure does may look unmotivated, and it must still never look frozen. The standing table's four
/// calm gestures and their pace (R4), a stage that comes in off the walk stops on a planted foot and stands a beat before it
/// lowers itself, and a seat is left by rising, standing a beat and stepping off (R1, R2), and a stage made when the picture comes
/// into sight is already in its posture (R3). The pose source's side of the same rules (a posture change on Home, the picture
/// out of sight) is SceneRenderingTests' `RigPoseSourceCalmTests`, run by the probe's `check` off the Mac. Since the merge of
/// 17 November 2026 the tables are the action pruning's packs (`FigurePacks`, `PacksTests`: what plays when is the pruning's,
/// 14 November 2026); these tests hold the calm figure's rules over them.
@Suite("A calm figure")
struct CalmFigureTests {
    static let t0 = 800_000_000.0
    static let rest = PostureManifestTests.groundRest
    static let read = PostureManifestTests.groundRead
    static let breathing = PostureManifestTests.breathing
    /// Home's slope tiers (D-UI-24, 2 December 2026: Go's downhill, Steady's flat ground, Care's uphill, Recover's very steep slope).
    static let slopes: [Double] = [-6, 0, 11, 18]

    /// The stage advanced at 30 fps to `seconds` after `t0` (it may start before: a settled stage), `visit` called with the time
    /// since `t0` and the stage at every frame.
    static func advance(_ stage: inout FigureActionStage, to seconds: Double, _ visit: (Double, FigureActionStage) -> Void = { _, _ in }) {
        var k = Int(((stage.time - t0) * 30).rounded())
        while Double(k) / 30 < seconds - 1e-9 {
            k += 1
            stage.advance(to: t0 + Double(k) / 30)
            visit(Double(k) / 30, stage)
        }
    }

    /// The points that must not jump: the hip, both ankles and both hands (PSD px, figure space).
    static func points(_ j: FigureJoints) -> [FigureJoints.Point] {
        [j.hip] + j.legs.map(\.ankle) + j.arms.map(\.hand)
    }

    static func points(_ stage: FigureActionStage) -> [FigureJoints.Point] {
        points(stage.engineNow().joints())
    }

    static func step(_ a: [FigureJoints.Point], _ b: [FigureJoints.Point]) -> Double {
        zip(a, b).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0
    }

    /// The largest step of those points in one frame (30 fps) while the player walks in place for four seconds, at `slope`: what a
    /// stride moves them anyway, the measure of a seam.
    static func walkStep(slope: Double) -> Double {
        var player = FigureActionPlayer(parameters: WalkParameters(slopeDegrees: slope), time: t0)
        player.placeWalking(at: 0, phase: 0)
        var last = Self.points(player.joints()), worst = 0.0
        for k in 1...120 {
            _ = player.advance(to: t0 + Double(k) / 30)
            let now = Self.points(player.joints())
            worst = max(worst, Self.step(last, now))
            last = now
        }
        return worst
    }

    /// The largest step of those points in one frame while the player stands and takes its first step into the walk (the lab's
    /// start step: the back foot pushes off and swings through faster than the stride's average), at `slope`.
    static func startStep(slope: Double) -> Double {
        var player = FigureActionPlayer(parameters: WalkParameters(slopeDegrees: slope), time: t0)
        player.startWalking()
        var last = Self.points(player.joints()), worst = 0.0
        for k in 1...120 {
            _ = player.advance(to: t0 + Double(k) / 30)
            let now = Self.points(player.joints())
            worst = max(worst, Self.step(last, now))
            last = now
        }
        return worst
    }

    // MARK: Idle

    @Test("the packs' standing tables: nothing without a cause, the first pick 1-3 s after the figure comes into sight")
    func tables() {
        // 13 November 2026 ("莫名其妙的动作") took the gestures with no visible cause out of the standing tables; the action pruning
        // (14 November 2026) keeps them out and plays only actions that show the body's state (`FigurePacks.bodyStateClips`).
        for cell in FigurePackCell.all {
            let table = FigurePacks.product.triggers(for: cell)!.table(for: "standing")!
            for gone in ["kick_stone", "shrug", "scratch_head", "shade_eyes", "nod", "look_around", "look_up_sky"] {
                #expect(!table.idle.contains { $0.clip == gone }, "\(cell): \(gone), no cause")
            }
            #expect(table.idle.allSatisfy { FigurePacks.bodyStateClips.contains($0.clip) }, "\(cell): \(table.idle.map(\.clip))")
            #expect(table.firstWait == 1...3)
            #expect(table.missingClips(in: .bundled).isEmpty)
        }
        // The stretch at a focus session's end has a cause; the older body breathes deeper there instead.
        #expect(PacksTests.standing.cues[.focusEnded] == "stretch" && PacksTests.table("standing", age: .old).cues[.focusEnded] == "deep_breath")
    }

    @Test("the seats' common pick is a deep breath of the chest, which keeps the seat; the stretch of the legs does not, so no table plays it")
    func seatedBreath() {
        let seat = FigureClipLibrary.bundled["sit_ground_idle"]!
        #expect(FigureActionStage.keepsSeat(FigureClipLibrary.bundled["seat_deep_breath"]!, over: seat))
        for slope in Self.slopes {
            let m = GroundSitTests.layered("seat_deep_breath", over: Self.rest, slope: slope, settled: 9)
            #expect(m.hips < 0.6 && m.feet < 0.5 && m.elbows.high < -20, "\(slope)°: the hips \(m.hips) px, the feet \(m.feet) px")
        }
        // sit_stretch_legs is a stretch of the legs: over the ground seat it moves the feet (or the hips), which the seat's checks forbid.
        let m = GroundSitTests.layered("sit_stretch_legs", over: Self.rest, slope: 5, settled: 9)
        #expect(m.hips >= 0.6 || m.feet >= 0.5, "sit_stretch_legs over the seat: the hips \(m.hips) px, the feet \(m.feet) px")
        #expect(!FigurePacks.product.clips.contains("sit_stretch_legs"))
    }

    /// The clips that come on top of a stage's tracks other than its own chain, with the times they start and end (s from `t0`).
    static func picks(_ stage: inout FigureActionStage, until seconds: Double, own: Set<String>) -> [(clip: String, start: Double, end: Double)] {
        var out: [(clip: String, start: Double, end: Double)] = []
        var open: [String: Int] = [:]
        advance(&stage, to: seconds) { t, s in
            let on = Set(s.engine.playing.map(\.clip)).subtracting(own)
            for name in on where open[name] == nil {
                open[name] = out.count
                out.append((name, t, t))
            }
            for (name, index) in open {
                if on.contains(name) { out[index].end = t } else { open[name] = nil }
            }
        }
        return out
    }

    @Test("the idle pace over the packs' standing tables: a pick 1-3 s after coming into sight, then every idle wait of the hold, never the same clip twice, only the table's picks")
    func idlePace() {
        for table in [PacksTests.standing, PacksTests.table("standing", age: .old)] {
            let wait: ClosedRange<Double> = table.idleWait
            var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), parameters: WalkParameters(slopeDegrees: 5),
                                          seed: 7, time: Self.t0)
            let picks = Self.picks(&stage, until: 400, own: ["idle_breathe"])
            #expect(picks.count >= 20, "\(picks.count) picks in 400 s")
            #expect(picks.allSatisfy { table.idle.map(\.clip).contains($0.clip) }, "\(picks.map(\.clip))")
            if let first = picks.first { #expect(first.start >= 1 && first.start <= 3 + 0.1, "first at \(first.start)") }
            for (a, b) in zip(picks, picks.dropFirst()) {
                #expect(a.clip != b.clip, "\(a.clip) twice in a row")
                // The wait counts from the end of the last gesture (the hold alone again), one frame of slack either way.
                let gap = b.start - a.end
                #expect(gap >= wait.lowerBound - 0.1 && gap <= wait.upperBound + 0.2, "\(gap) s between \(a.clip) and \(b.clip)")
            }
        }
    }

    // MARK: Walking in and out (R1, R2)

    @Test("a stage that comes in off the walk stops on a planted foot, stands a beat, and only then lowers itself: nothing plays before, nothing is cut")
    func walkToSeat() {
        for slope in Self.slopes {
            let walking = Self.walkStep(slope: slope)
            for phase in [0.0, 0.2, 0.5, 0.8] {
                for (clips, table) in [(Self.rest, PacksTests.resting), (Self.read, PacksTests.reading)] {
                    let label = "\(clips.hold) on \(slope)° from phase \(phase)"
                    var stage = FigureActionStage(program: .posture(clips, triggers: table), parameters: WalkParameters(slopeDegrees: slope),
                                                  time: Self.t0, entry: .walking(phase: phase))
                    #expect(stage.engine.locomotion == .walking && stage.engine.playing.isEmpty, "\(label): it walks at first")
                    // A focus session's end arriving now waits as well: nothing is cued during the stop.
                    stage.cue(.focusEnded)
                    var stoodAt: Double?, lowersAt: Double?, last = Self.points(stage), worst = 0.0, playedWhileMoving = false
                    Self.advance(&stage, to: 9) { t, s in
                        let now = Self.points(s)
                        worst = max(worst, Self.step(last, now))
                        last = now
                        if s.engine.locomotion != .standing, !s.engine.playing.isEmpty { playedWhileMoving = true }
                        if stoodAt == nil, s.engine.locomotion == .standing { stoodAt = t }
                        if lowersAt == nil, s.engine.playing.contains(where: { $0.clip == "sit_ground_down" }) { lowersAt = t }
                    }
                    #expect(!playedWhileMoving, "\(label): no clip over a stride")
                    guard let stoodAt, let lowersAt else {
                        Issue.record("\(label): it stopped at \(String(describing: stoodAt)) and lowered itself at \(String(describing: lowersAt))")
                        continue
                    }
                    #expect(stoodAt <= 1.5, "\(label): the stride finishes and stops within \(stoodAt) s")
                    // (14 November 2026: the beat moved into the clip, which opens with the weight arriving, the eyes going down and the back
                    // foot stepping up; what stands still before it is `standBeat`, a tick or two)
                    #expect(lowersAt - stoodAt >= FigureActionStage.standBeat - 0.05 && lowersAt - stoodAt <= 0.3, "\(label): stands \(lowersAt - stoodAt) s, then lowers")
                    #expect(worst <= 1.25 * walking + 2, "\(label): the largest step \(worst) px against the stride's own \(walking) px")
                }
            }
        }
    }

    @Test("a standing stage coming off the walk stops and stands in its hold; its first pick waits for a first wait from there")
    func walkToStand() {
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: PacksTests.standing), parameters: WalkParameters(slopeDegrees: 5),
                                      time: Self.t0, entry: .walking(phase: 0.3))
        var stoodAt: Double?, firstPick: Double?
        Self.advance(&stage, to: 12) { t, s in
            if stoodAt == nil, s.engine.locomotion == .standing { stoodAt = t }
            if firstPick == nil, s.engine.playing.contains(where: { $0.clip != "idle_breathe" }), s.engine.locomotion == .standing { firstPick = t }
        }
        #expect(stoodAt != nil && firstPick != nil)
        if let stoodAt, let firstPick {
            #expect(firstPick - stoodAt >= 1 - 0.1 && firstPick - stoodAt <= 3 + 0.3, "the first pick \(firstPick - stoodAt) s after it stands")
        }
    }

    @Test("a seat is left by rising, standing a beat and stepping off; the walk's rig takes over at the step's phase")
    func seatToWalk() {
        for slope in Self.slopes {
            let walking = max(Self.walkStep(slope: slope), Self.startStep(slope: slope))
            for clips in [Self.rest, Self.read] {
                let label = "\(clips.hold) on \(slope)°"
                var stage = FigureActionStage(program: .posture(clips, triggers: clips == Self.rest ? PacksTests.resting : PacksTests.reading),
                                              parameters: WalkParameters(slopeDegrees: slope), time: Self.t0, entry: .settled)
                stage.leave()
                stage.stepOff()
                var leftAt: Double?, startsAt: Double?, walksAt: Double?, last = Self.points(stage), worst = 0.0
                Self.advance(&stage, to: 14) { t, s in
                    let now = Self.points(s)
                    worst = max(worst, Self.step(last, now))
                    last = now
                    if leftAt == nil, s.hasLeft { leftAt = t }
                    if startsAt == nil, s.engine.locomotion == .starting { startsAt = t }
                    if walksAt == nil, s.isWalkingOff { walksAt = t }
                }
                guard let leftAt, let startsAt, let walksAt else {
                    Issue.record("\(label): rose \(String(describing: leftAt)), stepped off \(String(describing: startsAt)), walks \(String(describing: walksAt))")
                    continue
                }
                // (14 November 2026: the rise ends in the balance, so the beat before the step is `stepOffBeat`, 0.3 s)
                #expect(startsAt - leftAt >= FigureActionStage.stepOffBeat - 0.05 && startsAt - leftAt <= FigureActionStage.stepOffBeat + 0.15, "\(label): stands \(startsAt - leftAt) s, then steps")
                #expect(walksAt > startsAt && walksAt - startsAt < 1.2, "\(label): the first step lands in the walk after \(walksAt - startsAt) s")
                #expect(worst <= 1.25 * walking + 2, "\(label): the largest step \(worst) px against the stride's own \(walking) px")
                let phase = stage.walkPhase
                #expect(phase >= 0 && phase < 1)
            }
        }
    }

    @Test("a standing stage asked to leave while it is still stopping finishes the stop and plays nothing")
    func leftWhileStopping() {
        var stage = FigureActionStage(program: .posture(Self.rest, triggers: PacksTests.resting), parameters: WalkParameters(slopeDegrees: 5),
                                      time: Self.t0, entry: .walking(phase: 0.1))
        Self.advance(&stage, to: 0.2)
        stage.leave()
        var played = false
        Self.advance(&stage, to: 4) { _, s in if !s.engine.playing.isEmpty { played = true } }
        #expect(!played && stage.hasLeft, "it stands and plays no sit-down it would have to undo")
    }

    // MARK: Coming into sight (R3)

    @Test("a stage made when the picture comes into sight is already in its posture, somewhere in its loop, and picks 2-5 s later; a frozen one begins as before")
    func settled() {
        for (clips, table, name) in [(Self.rest, PacksTests.resting, "resting"), (Self.read, PacksTests.reading, "reading"),
                                     (Self.breathing, PacksTests.standing, "standing")] {
            var holds: Set<Double> = []
            for slope in Self.slopes {
                for seed: UInt32 in [1, 2, 3, 4, 5] {
                    let label = "\(name) on \(slope)° seed \(seed)"
                    var stage = FigureActionStage(program: .posture(clips, triggers: table), parameters: WalkParameters(slopeDegrees: slope),
                                                  seed: seed, time: Self.t0, entry: .settled)
                    #expect(stage.time == Self.t0, "\(label): its first frame is the time asked for")
                    let on = stage.engine.playing
                    #expect(on.count == 1 && on[0].clip == clips.hold && on[0].held, "\(label): the hold alone at the first frame: \(on.map(\.clip))")
                    holds.insert((on.first?.time ?? 0) * 1000)
                    if clips.hold != "idle_breathe" {
                        let hip = GroundSitTests.hipHeight(stage.engineNow().joints(), slope: slope)
                        #expect(abs(hip - GroundSitTests.seated) < 4, "\(label): seated at once (the hip \(hip) px above the ground)")
                    }
                    var played: Set<String> = [], firstPick: Double?
                    Self.advance(&stage, to: 8) { t, s in
                        for p in s.engine.playing { played.insert(p.clip) }
                        if firstPick == nil, s.engine.playing.contains(where: { $0.clip != clips.hold }) { firstPick = t }
                    }
                    #expect(played.isDisjoint(with: ["sit_ground_down", "sit_ground_up"]), "\(label): no sit-down: \(played.sorted())")
                    let wait = table.firstWait ?? table.idleWait
                    if let firstPick {
                        #expect(firstPick >= wait.lowerBound - 0.1 && firstPick <= wait.upperBound + 0.3, "\(label): the first pick at \(firstPick) s")
                    } else if table.firstWait != nil {
                        Issue.record("\(label): no pick within 8 s")
                    }
                }
            }
            #expect(holds.count > 1, "\(name): the hold's loop is not at the same point every time: \(holds.sorted())")
        }
        // A DEBUG freeze counts from the start (the UI tests' stills): it still sits down.
        let frozen = FigureActionStage(program: .posture(Self.rest, triggers: PacksTests.resting), parameters: WalkParameters(slopeDegrees: 5),
                                       time: Self.t0, freezeAt: 1, entry: .settled)
        #expect(frozen.startTime == Self.t0 && frozen.engine.playing.isEmpty, "a frozen stage begins fresh: \(frozen.engine.playing.map(\.clip))")
        // And a fresh one sits down as before.
        var fresh = FigureActionStage(program: .posture(Self.rest, triggers: PacksTests.resting), parameters: WalkParameters(slopeDegrees: 5), time: Self.t0)
        var sat = false
        Self.advance(&fresh, to: 1) { _, s in if s.engine.playing.contains(where: { $0.clip == "sit_ground_down" }) { sat = true } }
        #expect(sat, "a posture change the person watched is acted out")
    }
}
