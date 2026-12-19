import Foundation
import Testing
@testable import FigureRig

/// The scarf and the hair (9 November 2026, Roger: the scarf moved unnaturally, the hair need not move;
/// docs/research/2026-11-09-scarf-hair.md), on the paths the app draws: the walk and the run (`FigureRig`) and the change between
/// them, the action player's stop, the stage's postures as Release plays them (standing, resting and reading on every slope tier,
/// sitting down and standing up), and the stills. The lab's `tools/test_scarf.js` holds the same checks over the lab's rig; the
/// goldens (`LabGoldenTests`, `RunGoldenTests`, `ClipGoldenTests`) hold the two equal.
///
/// The reference for "natural": a knitted tail of about 0.3–0.6 m swings like a damped pendulum of 0.9–1.3 s; a swing of 10°
/// then peaks near 60°/s. A tail swinging free stays under 60°/s; one resting on the back turns with the back (no more than
/// 20°/s faster than it). Resting on the back, it moves with the chest (the breath, a lean): its sway and its settling are
/// measured against the chest's axis.
@Suite("The scarf and the hair")
struct ScarfHairTests {
    static let slopes: [Double] = [-6, 0, 11, 18]

    /// Each tail segment's trail angle: degrees from straight down, + towards the back (figure space: PSD px, y down).
    static func trails(_ j: FigureJoints) -> [Double] {
        (0..<3).map { i in
            let p = j.scarf[i], q = j.scarf[i + 1]
            return atan2(-(q.x - p.x), q.y - p.y) / .pi * 180
        }
    }

    /// The chest's axis (spine middle to neck) from straight up, degrees (+ leaning forward).
    static func chest(_ j: FigureJoints) -> Double { atan2(j.neck.x - j.spineMid.x, j.spineMid.y - j.neck.y) / .pi * 180 }

    /// How far (px) the tail's centre line and the ribbon's edges (26 px either side) keep behind the chest's axis: the face
    /// and the book are in front of it.
    static func clearance(_ j: FigureJoints) -> Double {
        let ex = j.neck.x - j.spineMid.x, ey = j.neck.y - j.spineMid.y, n = hypot(ex, ey)
        func behind(_ x: Double, _ y: Double) -> Double { ((x - j.spineMid.x) * ey - (y - j.spineMid.y) * ex) / n }
        var worst = Double.infinity
        for i in 0..<j.scarf.count {
            let p = j.scarf[i]
            worst = min(worst, behind(p.x, p.y))
            guard i > 0 else { continue }
            let q = j.scarf[i - 1], dx = p.x - q.x, dy = p.y - q.y, l = hypot(dx, dy)
            for s in [-26.0, 26] { worst = min(worst, behind(p.x - dy / l * s, p.y + dx / l * s)) }
        }
        return worst
    }

    /// The largest turn of any segment between two frames `dt` apart, degrees per second, and of the chest.
    static func rates(_ a: FigureJoints, _ b: FigureJoints, dt: Double) -> (tail: Double, chest: Double) {
        let tail = zip(trails(a), trails(b)).map { abs($1 - $0) / dt }.max()!
        return (tail, abs(chest(b) - chest(a)) / dt)
    }

    struct NotClips: Error {}

    static func stage(_ posture: String, slope: Double) throws -> FigureActionStage {
        guard case .clips(let clips) = FigurePostures.bundled.plan(posture) else { throw NotClips() }
        return FigureActionStage(program: .posture(clips, triggers: nil), parameters: WalkParameters(slopeDegrees: slope), time: 0)
    }

    /// A player holding a posture's loop as the posture program plays it (the standing breath; the ground seat; the book up
    /// after 5 s of the seat), without the stage's breeze: the hanging scarf alone. Advanced at 30 fps to `seconds`.
    static func holding(_ posture: String, slope: Double, to seconds: Double, _ visit: (Double, FigureJoints) -> Void) {
        var player = FigureActionPlayer(parameters: WalkParameters(slopeDegrees: slope), options: .init(idle: posture == "standing" ? 1 : 0))
        player.play(clip: posture == "standing" ? "idle_breathe" : "sit_ground_down")
        for k in 1...Int((seconds * 30).rounded()) {
            if posture == "reading", k == 150 { player.play(clip: "read_ground_idle") }
            player.advance(to: Double(k) / 30)
            visit(Double(k) / 30, player.joints())
        }
    }

    @Test("at rest, without a breeze, the tail rests on the back: standing, resting and reading on every slope tier; calm, no flap", arguments: slopes)
    func atRest(slope: Double) throws {
        for (posture, from) in [("standing", 2.0), ("resting", 8.0), ("reading", 10.0)] {
            var previous: FigureJoints?
            var lo = [Double](repeating: 90, count: 3), hi = [Double](repeating: -90, count: 3), fastest = 0.0
            var relLo = lo, relHi = hi
            Self.holding(posture, slope: slope, to: 30) { t, j in
                defer { previous = j }
                guard t >= from, let p = previous else { return }
                let d = Self.trails(j), c = Self.chest(j)
                for i in 0..<3 {
                    lo[i] = min(lo[i], d[i]); hi[i] = max(hi[i], d[i])
                    relLo[i] = min(relLo[i], d[i] - c); relHi[i] = max(relHi[i], d[i] - c)
                }
                fastest = max(fastest, Self.rates(p, j, dt: 1.0 / 30).tail)
            }
            for i in 0..<3 {
                #expect(lo[i] >= 0 && hi[i] <= 35, "\(posture) \(slope)°: segment \(i) hangs \(lo[i])…\(hi[i])° from straight down")
                #expect(relHi[i] - relLo[i] <= 6, "\(posture) \(slope)°: segment \(i) sways over \(relHi[i] - relLo[i])° against the back")
            }
            #expect(fastest <= 6, "\(posture) \(slope)°: \(fastest)°/s at rest")
        }
    }

    @Test("in Home's breeze the tail lifts off the back and sways slowly: never in front of the back, within the breeze's lift, a sway and not a flap",
          arguments: slopes)
    func inTheBreeze(slope: Double) throws {
        // The breeze's largest lift at the tip's segment (degrees): the lean at a full gust and twice the sway.
        let lift = Breeze.scarfLean + 2 * Breeze.scarfWave
        for (posture, from) in [("standing", 2.0), ("resting", 8.0), ("reading", 10.0)] {
            var stage = try Self.stage(posture, slope: slope)
            #expect(stage.engine.options.breeze == 1, "\(posture): the product's breeze")
            var previous: FigureJoints?
            var lo = [Double](repeating: 90, count: 3), hi = [Double](repeating: -90, count: 3), fastest = 0.0
            var relLo = lo, relHi = hi
            var clear = Double.infinity, turns = 0, direction = 0.0
            GroundSitTests.advance(&stage, to: 40) { t, s in
                let j = s.engineNow().joints()
                defer { previous = j }
                guard t >= from, let p = previous else { return }
                let d = Self.trails(j), c = Self.chest(j)
                for i in 0..<3 {
                    lo[i] = min(lo[i], d[i]); hi[i] = max(hi[i], d[i])
                    relLo[i] = min(relLo[i], d[i] - c); relHi[i] = max(relHi[i], d[i] - c)
                }
                fastest = max(fastest, Self.rates(p, j, dt: 1.0 / 30).tail)
                clear = min(clear, Self.clearance(j))
                // The tip's segment turning back: a sway turns about 1.2 times a second (0.6 Hz), the old flap 2.8 times.
                let step = d[2] - Self.trails(p)[2]
                if abs(step) > 0.01 {
                    if direction != 0, (step > 0) != (direction > 0) { turns += 1 }
                    direction = step
                }
            }
            for i in 0..<3 {
                let share = lift * Double(i + 1) / 3
                #expect(lo[i] >= 0 && hi[i] <= 35 + share, "\(posture) \(slope)°: segment \(i) hangs \(lo[i])…\(hi[i])° from straight down")
                #expect(relHi[i] - relLo[i] <= 6 + share, "\(posture) \(slope)°: segment \(i) sways over \(relHi[i] - relLo[i])° against the back")
            }
            #expect(clear >= 40, "\(posture) \(slope)°: the ribbon \(clear) px behind the chest's axis")
            #expect(fastest <= 30, "\(posture) \(slope)°: \(fastest)°/s in the breeze")
            #expect(Double(turns) <= 1.5 * (40 - from), "\(posture) \(slope)°: the tip turns back \(turns) times in \(40 - from) s")
        }
    }

    @Test("sitting down and standing up: the tail turns no faster than the back it rests on, never past 120°/s, and keeps behind",
          arguments: slopes)
    func seat(slope: Double) throws {
        for posture in ["resting", "reading"] {
            var stage = try Self.stage(posture, slope: slope)
            var previous: FigureJoints?
            var worst = 0.0, excess = -Double.infinity, clear = Double.infinity
            func visit(_ s: FigureActionStage) {
                let j = s.engineNow().joints()
                if let p = previous {
                    let r = Self.rates(p, j, dt: 1.0 / 30)
                    worst = max(worst, r.tail)
                    excess = max(excess, r.tail - max(60, r.chest + 20))
                }
                clear = min(clear, Self.clearance(j))
                previous = j
            }
            GroundSitTests.advance(&stage, to: 16) { _, s in visit(s) }
            stage.leave()
            GroundSitTests.advance(&stage, to: 24) { _, s in visit(s) }
            #expect(worst <= 120 && excess <= 0, "\(posture) \(slope)°: \(worst)°/s (\(excess)°/s past the back's own turn + 20)")
            #expect(clear >= 40, "\(posture) \(slope)°: the ribbon \(clear) px behind the chest's axis")
        }
    }

    @Test("walking the tail rests on the back; running it trails back; the change between them eases, under 60°/s", arguments: slopes)
    func walkAndRun(slope: Double) {
        func steady(_ gait: WalkGait) -> (lo: Double, hi: Double, fastest: Double) {
            var rig = FigureRig(parameters: WalkParameters(gait: gait, slopeDegrees: slope))
            rig.advance(to: 2)
            var previous = rig.joints(), lo = 90.0, hi = -90.0, fastest = 0.0
            for k in 1...60 {
                rig.advance(to: 2 + Double(k) / 30)
                let j = rig.joints()
                lo = min(lo, Self.trails(j)[2])
                hi = max(hi, Self.trails(j)[2])
                fastest = max(fastest, Self.rates(previous, j, dt: 1.0 / 30).tail)
                #expect(Self.clearance(j) >= 40)
                previous = j
            }
            return (lo, hi, fastest)
        }
        let walk = steady(.c), run = steady(.run)
        #expect(walk.hi <= 35 && walk.fastest <= 8, "\(slope)°: walking the tip trails \(walk.lo)…\(walk.hi)°, \(walk.fastest)°/s")
        #expect(run.lo >= 20 && run.hi <= 55 && run.fastest <= 20, "\(slope)°: running the tip trails \(run.lo)…\(run.hi)°, \(run.fastest)°/s")
        #expect(run.lo > walk.hi + 8, "\(slope)°: the run trails \(run.lo)° against the walk's \(walk.hi)°")
        // The walk into the run and back: the trail grows and falls back without a swing past 60°/s
        var rig = FigureRig(parameters: WalkParameters(gait: .c, slopeDegrees: slope))
        rig.advance(to: 2)
        var previous = rig.joints(), fastest = 0.0
        for k in 1...240 {
            if k == 30 { rig.parameters.gait = .run }
            if k == 150 { rig.parameters.gait = .c }
            rig.advance(to: 2 + Double(k) / 30)
            let j = rig.joints()
            fastest = max(fastest, Self.rates(previous, j, dt: 1.0 / 30).tail)
            previous = j
        }
        #expect(fastest <= 60, "\(slope)°: \(fastest)°/s through the change of gait")
    }

    @Test("a stop settles: within 1.5 s of the hip stopping every segment rests within 1° of where it ends against the back",
          arguments: slopes)
    func stopSettles(slope: Double) {
        var player = FigureActionPlayer(parameters: ActionPlayerTests.walk(slope), seed: 3)
        player.placeWalking()
        player.advance(to: 3)
        player.stopWalking()
        var frames: [(t: Double, trails: [Double], standing: Bool)] = []
        for k in 1...(30 * 6) {
            let t = 3 + Double(k) / 30
            player.advance(to: t)
            let j = player.joints(), c = Self.chest(j)
            frames.append((t, Self.trails(j).map { $0 - c }, player.locomotion == .standing))
        }
        guard let stopped = frames.first(where: \.standing)?.t, let end = frames.last?.trails else {
            Issue.record("\(slope)°: the walk did not stop")
            return
        }
        let moving = frames.filter { f in zip(f.trails, end).contains { abs($0 - $1) > 1 } }.map(\.t).max() ?? stopped
        #expect(moving - stopped <= 1.5, "\(slope)°: settles \(moving - stopped) s after the stop")
    }

    @Test("the hair moves rigidly with the head: never turned, one strip, its bone the head's, through every posture")
    func hairRigid() throws {
        for posture in ["standing", "resting", "reading"] {
            var stage = try Self.stage(posture, slope: 5)
            GroundSitTests.advance(&stage, to: 14) { _, s in
                let p = s.engineNow()
                #expect(p.hairRotation == 0 && p.tuftRotation.back == 0 && p.tuftRotation.front == 0, "\(posture)")
                let skin = FigureSkin(joints: p.current.joints, flex: p.parameters.flex, hairRotation: p.hairRotation, skeleton: .reference)
                #expect(skin.bones[BoneID.hair.rawValue] == skin.bones[BoneID.head.rawValue], "\(posture): the hair bone is the head's")
                #expect(s.pose().parts.first { $0.part == .hair }!.strips.count == 1, "\(posture): the hair in one strip")
            }
        }
    }

    @Test("stills hang as the moving figure settles: the stand, the ground seat and the reading seat; the run's still trails")
    func stills() throws {
        for (name, t) in [("idle_breathe", 0.0), ("sit_ground_idle", 0), ("read_ground_idle", 2)] {
            let clip = try #require(FigureClipLibrary.bundled[name])
            let still = FigureActionPlayer.still(of: clip, at: t, parameters: WalkParameters(slopeDegrees: 5))
            for d in Self.trails(still.joints) { #expect(d >= 0 && d <= 35, "\(name): \(d)°") }
            #expect(Self.clearance(still.joints) >= 40, "\(name)")
        }
        var rig = FigureRig(parameters: WalkParameters(gait: .run))
        rig.advance(to: FigureRig.maxCatchUp)
        #expect(Self.trails(rig.joints())[2] >= 20, "the run trails from its first steps (the scarf starts from the run's speed)")
    }
}
