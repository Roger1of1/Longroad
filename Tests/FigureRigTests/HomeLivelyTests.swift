import Foundation
import Testing
@testable import FigureRig

/// Home's figure visibly alive and never stuck (Roger, 9 November 2026, on TestFlight 1594.2: "不够在手机里活动度，感觉有时候卡住了也
/// 不确定"): the standing hold's deeper breath and breeze between picks, the picks' pace and variety, and no pop where a pick starts
/// or ends over the hold; and the same measure for the figure seated on the ground, resting and reading (10 November 2026).
/// Home draws about 0.095 pt per PSD px (`RestPoseProvider`'s note), so 1 pt is about 10.5 PSD px.
@Suite("Home's figure alive")
struct HomeLivelyTests {
    static let fps = 30.0
    static let t0 = 800_000_000.0
    /// 1 pt on Home, in PSD px.
    static let point = 10.5
    static let breathing = ActionStageTests.breathing

    typealias Frame = (t: Double, points: [FigureJoints.Point], tops: [String], playing: [String])

    /// Indices into `points(_:)`.
    static let shoulderNear = 5, handNear = 8, handFar = 12, scarfTip = 20

    /// The joints of the stage's figure at its latest time, in PSD px, placed on the ground where the stage puts it: the hip, the
    /// spine, the neck, the head's base and top, the near then the far shoulder, elbow, wrist and hand, the near then the far knee
    /// and ankle, and the scarf's knot, two joints and tip.
    static func points(_ stage: FigureActionStage) -> [FigureJoints.Point] {
        let j = stage.engineNow().joints(), dx = stage.groundDistance
        var out: [FigureJoints.Point] = [j.hip, j.spineMid, j.neck, j.headBase, j.head]
        for arm in j.arms { out += [arm.shoulder, arm.elbow, arm.wrist, arm.hand] }
        for leg in j.legs { out += [leg.knee, leg.ankle] }
        out += j.scarf
        return out.map { FigureJoints.Point(x: $0.x + dx, y: $0.y) }
    }

    /// The frames of `stage` at 30 fps for `seconds` from its latest time: the time since its start, the joints, the clips on top
    /// of their tracks and every clip playing.
    static func frames(_ stage: inout FigureActionStage, seconds: Double) -> [Frame] {
        var out: [Frame] = []
        ActionStageTests.play(&stage, seconds: seconds) { t, s in
            out.append((t, points(s), ActionStageTests.tops(s), s.engine.playing.map(\.clip)))
        }
        return out
    }

    /// The largest change of a joint's step from one frame to the next (PSD px), and when: a pop of J px in one frame shows as
    /// about J, a fast but smooth move as far less.
    static func largestKick(_ frames: [Frame], joints: Range<Int>? = nil) -> (px: Double, t: Double) {
        var best = (px: 0.0, t: 0.0)
        guard frames.count >= 3 else { return best }
        for k in 1..<(frames.count - 1) {
            for j in joints ?? frames[k].points.indices {
                let a = frames[k - 1].points[j], b = frames[k].points[j], c = frames[k + 1].points[j]
                let kick = hypot(c.x - 2 * b.x + a.x, c.y - 2 * b.y + a.y)
                if kick > best.px { best = (kick, frames[k].t) }
            }
        }
        return best
    }

    /// How far joint `j` ranges over `frames` (the diagonal of its box, PSD px).
    static func range(_ frames: ArraySlice<Frame>, _ j: Int) -> Double {
        let xs = frames.map { $0.points[j].x }, ys = frames.map { $0.points[j].y }
        return hypot(xs.max()! - xs.min()!, ys.max()! - ys.min()!)
    }

    // MARK: - No pop

    @Test("shift_weight over the held breath: the breath goes on under it and nothing pops (before: about 57 PSD px in one frame)")
    func additiveOverTheHold() {
        // The player alone: the breath held, then the additive shift of weight over it on the same track.
        var player = FigureActionPlayer(options: .init(idle: 1))
        player.play(clip: "idle_breathe")
        var frames: [Frame] = []
        var breathKept = true
        for k in 1...Int(9 * Self.fps) {
            let t = Double(k) / Self.fps
            if k == Int(2 * Self.fps) { player.play(clip: "shift_weight") }
            player.advance(to: t)
            let j = player.joints()
            var pts: [FigureJoints.Point] = [j.hip, j.spineMid, j.neck, j.headBase, j.head]
            for arm in j.arms { pts += [arm.shoulder, arm.elbow, arm.wrist, arm.hand] }
            let playing = player.playing.map(\.clip)
            if playing.contains("shift_weight") { breathKept = breathKept && playing.first == "idle_breathe" }
            frames.append((t, pts, [], playing))
        }
        #expect(frames.contains { $0.playing.contains("shift_weight") })
        #expect(breathKept, "the held breath stays under the additive clip")
        #expect(frames.last?.playing == ["idle_breathe"], "the breath alone again: \(frames.last?.playing ?? [])")
        let kick = Self.largestKick(frames)
        #expect(kick.px < 3, "the largest kick \(kick.px) px at \(kick.t) s")
    }

    @Test("every standing pick starts and ends over Home's hold without a pop: no frame kicks more than the clip itself does")
    func picksOverTheHold() {
        // Every standing pick of every cell of the packs (the yawn and the brow wipe among them since 14 November 2026).
        let picks = Set(FigurePackCell.all.flatMap { FigurePacks.product.triggers(for: $0)!.table(for: "standing")!.idle.map(\.clip) }).sorted()
        for name in picks {
            guard let clip = FigureClipLibrary.bundled[name] else {
                Issue.record("\(name) is not bundled yet (lane A's standing clips)")
                continue
            }
            let table = FigureActionTriggers(idleWait: 3...3, idle: [.init(name)])
            var over = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
            let played = Self.frames(&over, seconds: 3.5 + clip.duration + 1.5)
            #expect(played.contains { $0.tops.contains(name) }, "\(name) played")
            var own = FigureActionStage(program: .clip(name), time: Self.t0)
            let alone = Self.frames(&own, seconds: clip.duration + 0.5)
            let a = Self.largestKick(played), b = Self.largestKick(alone)
            // The hold's breath, idle and breeze add well under 1 px; a pop where a pick starts or ends over it adds its size.
            #expect(a.px <= b.px + 3, "\(name): \(a.px) px at \(a.t) s over the hold, \(b.px) px on its own")
            // The calm hands (10 November 2026, Roger: "可以"): no pick changes a joint's step by more than about 2 pt in one frame
            // on its own (before: shade_eyes 51.6, wipe_sweat 74.5, yawn 42.6, stretch 32.0, scratch_head 22.1 PSD px).
            #expect(b.px <= 2 * Self.point, "\(name): \(b.px) px at \(b.t) s on its own")
            // The feet stand where they stood before the pick (a kick's foot comes back).
            for ankle in [14, 16] {
                let before = played[0].points[ankle], after = played[played.count - 1].points[ankle]
                #expect(hypot(after.x - before.x, after.y - before.y) < 2, "\(name): an ankle moved \(after.x - before.x), \(after.y - before.y) px")
            }
            print(String(format: "HOMELIVELY %@: largest kick over the hold %.1f px, on its own %.1f px", name, a.px, b.px))
        }
    }

    // MARK: - Alive between picks

    @Test("Home's standing hold plays the deeper breath and the breeze, and so does a seated hold (without the layered idle); the other programs do not")
    func holdOptions() {
        let standing = FigureActionStage(program: .posture(Self.breathing, triggers: PacksTests.standing), time: Self.t0).engine.options
        #expect(standing.idle == FigureActionStage.standingIdle && standing.breath == FigureActionStage.standingBreath
                && standing.breeze == FigureActionStage.standingBreeze)
        #expect(FigureActionStage.standingBreath == 2 && FigureActionStage.standingBreeze == 1)
        for clips in [PostureManifestTests.sitting, GroundSitTests.rest, GroundSitTests.read] {
            let seated = FigureActionStage(program: .posture(clips), time: Self.t0).engine.options
            #expect(seated.breath == FigureActionStage.seatedBreath && seated.breeze == FigureActionStage.seatedBreeze && seated.idle == 0)
        }
        #expect(FigureActionStage.seatedBreath == 2 && FigureActionStage.seatedBreeze == 1)
        let clip = FigureActionStage(program: .clip("wave"), time: Self.t0).engine.options
        #expect(clip.breath == 1 && clip.breeze == 0 && clip.idle == 0)
        // The options' defaults are the lab's: no breeze, the lab's breath (the goldens hold the rest).
        #expect(FigureActionPlayer.Options().breath == 1 && FigureActionPlayer.Options().breeze == 0)
        #expect(FigureActionPlayer.Options(breath: .nan, breeze: -1) == FigureActionPlayer.Options())
    }

    /// The never-stuck measure of a hold alone over `frames` (PSD px): how far the scarf's tip moves in its stillest second and on
    /// average, how far the near shoulder moves in its stillest breath (4 s), how far the scarf's tip, averaged over 2 s, moves
    /// across the frames (the gust coming and going), and the largest kick.
    static func liveliness(_ frames: [Frame]) -> (scarfLeast: Double, scarfMean: Double, shoulderLeast: Double, gust: Double, kick: (px: Double, t: Double)) {
        var scarfLeast = Double.infinity, shoulderLeast = Double.infinity
        for start in stride(from: 0, to: frames.count - Int(4 * fps), by: 5) {
            scarfLeast = min(scarfLeast, range(frames[start..<(start + Int(fps))], scarfTip))
            shoulderLeast = min(shoulderLeast, range(frames[start..<(start + Int(4 * fps))], shoulderNear))
        }
        // Plain loops with explicit types: the chained form timed out in the Mac compiler's type checker (Xcode 26.3).
        var lean: [Double] = []
        for start in stride(from: 0, to: frames.count - 60, by: 30) {
            var sum: Double = 0
            for frame in frames[start..<(start + 60)] {
                sum += frame.points[scarfTip].y
            }
            lean.append(sum / 60)
        }
        var seconds: [Double] = []
        for start in stride(from: 0, to: frames.count - 30, by: 5) {
            let window: ArraySlice<Frame> = frames[start..<(start + 30)]
            seconds.append(range(window, scarfTip))
        }
        let scarfMean: Double = seconds.reduce(0, +) / Double(max(seconds.count, 1))
        let gust: Double = (lean.max() ?? 0) - (lean.min() ?? 0)
        return (scarfLeast, scarfMean, shoulderLeast, gust, largestKick(frames))
    }

    @Test("between picks the figure is never still: the breath lifts the shoulders, the breeze moves the scarf every second")
    func aliveBetweenPicks() {
        var hold = FigureActionStage(program: .posture(Self.breathing), time: Self.t0)
        let m = Self.liveliness(Array(Self.frames(&hold, seconds: 60).dropFirst(Int(Self.fps))))
        // The scarf's tip moves at least 1 pt in every second (about 1.5 pt at the least, over 3 pt on average); the near shoulder
        // at least 1 pt in every breath (about 4 s). The breath's own share: the lab's breath, half as deep, about 0.7 pt.
        #expect(m.scarfLeast >= Self.point, "the scarf's tip: \(m.scarfLeast) px in the stillest second")
        #expect(m.shoulderLeast >= Self.point, "the near shoulder: \(m.shoulderLeast) px in the stillest breath")
        // Calm, not jittery: no joint kicks more than 3 px from one frame to the next.
        #expect(m.kick.px < 3, "the hold's largest kick: \(m.kick.px) px at \(m.kick.t) s")
        // The gust comes and goes: the scarf's tip, averaged over 2 s, moves by over 1 pt across the minute.
        #expect(m.gust >= Self.point, "the gust: \(m.gust) px")
        print(String(format: "HOMELIVELY hold: the scarf's tip %.1f px in the stillest second (mean %.1f), the near shoulder %.1f px in the stillest breath, the gust %.1f px, largest kick %.2f px",
                     m.scarfLeast, m.scarfMean, m.shoulderLeast, m.gust, m.kick.px))
    }

    @Test("Home's standing figure: a pick within 1–3 s, then one after every 3–8 s of the hold, never the same twice in a row, all of them in time")
    func picksPaceAndVariety() {
        let table = PacksTests.standing
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        let frames = Self.frames(&stage, seconds: 600)
        var picks: [(start: Double, clip: String)] = []
        // How long the hold played alone before each pick after the first.
        var waits: [Double] = []
        var aloneSince: Double?
        var lastTops: [String] = []
        for f in frames {
            if f.playing == ["idle_breathe"], aloneSince == nil { aloneSince = f.t }
            for name in f.tops where !lastTops.contains(name) && name != "idle_breathe" {
                if !picks.isEmpty, let since = aloneSince { waits.append(f.t - since) }
                picks.append((f.t, name))
            }
            if f.playing != ["idle_breathe"] { aloneSince = nil }
            lastTops = f.tops
        }
        #expect(picks.first.map { $0.start >= 1 && $0.start <= 3.1 } == true, "the first pick: \(picks.first.map { "\($0)" } ?? "none")")
        for (a, b) in zip(picks, picks.dropFirst()) { #expect(a.clip != b.clip, "\(a.clip) twice in a row at \(b.start) s") }
        #expect(Set(picks.map(\.clip)) == Set(table.idle.map(\.clip)), "every pick in ten minutes: \(Set(picks.map(\.clip)).sorted())")
        // Each pick after the first follows 3–8 s of the hold alone (a tick's slack), so the figure is never long without one.
        #expect(waits.count >= picks.count - 2, "\(waits.count) waits for \(picks.count) picks")
        for wait in waits {
            #expect(wait >= table.idleWait.lowerBound - 0.1 && wait <= table.idleWait.upperBound + 0.1, "the hold alone for \(wait) s")
        }
        // (The pruned picks are longer, 3.6–6 s, than the looks and nods they replaced, so about one every 11 s.)
        #expect(picks.count >= 45, "\(picks.count) picks in ten minutes")
    }

    // MARK: - Seated on the ground (resting and reading, 10 November 2026)

    /// The seated postures: the manifest's clips and the product's table.
    static let seats: [(name: String, clips: FigurePostures.Clips, table: FigureActionTriggers)] = [
        ("resting", GroundSitTests.rest, PacksTests.resting), ("reading", GroundSitTests.read, PacksTests.reading),
    ]

    /// A stage of a seated posture on Home's gentle slope, advanced until its hold is first held alone (the figure has sat down;
    /// reading: the book is up), which is where its table's first wait starts.
    static func seated(_ clips: FigurePostures.Clips, triggers: FigureActionTriggers? = nil) -> FigureActionStage {
        var stage = FigureActionStage(program: .posture(clips, triggers: triggers), parameters: WalkParameters(slopeDegrees: 5), time: t0)
        var frame = 0
        while !(stage.engine.playing.count == 1 && stage.engine.playing[0].clip == clips.hold && stage.engine.playing[0].held), frame < 600 {
            frame += 1
            stage.advance(to: t0 + Double(frame) / fps)
        }
        return stage
    }

    @Test("seated, between picks the figure is never still either: the breath lifts the shoulders, the breeze moves the scarf every second")
    func aliveOnTheSeat() {
        for seat in Self.seats {
            var hold = Self.seated(seat.clips)
            // (the seat's own loop settles for a few seconds after the sit-down hands over)
            let frames = Array(Self.frames(&hold, seconds: 64).dropFirst(Int(4 * Self.fps)))
            let m = Self.liveliness(frames)
            #expect(m.scarfLeast >= Self.point, "\(seat.name): the scarf's tip \(m.scarfLeast) px in the stillest second")
            #expect(m.shoulderLeast >= Self.point, "\(seat.name): the near shoulder \(m.shoulderLeast) px in the stillest breath")
            // Calm, not jittery, as the standing hold: no joint kicks more than 3 px from one frame to the next. The near arm
            // below the shoulder is the seat's own loop's (the reader's hand turns a page, the resting hand slides on its knee):
            // a gesture inside the hold, held to half a point.
            let body = max(Self.largestKick(frames, joints: 0..<6).px, Self.largestKick(frames, joints: 9..<21).px)
            let hand = Self.largestKick(frames, joints: 6..<9)
            #expect(body < 3, "\(seat.name): the hold's largest kick but the near arm's \(body) px")
            #expect(hand.px <= Self.point / 2, "\(seat.name): the near arm's largest kick \(hand.px) px at \(hand.t) s")
            #expect(m.gust >= Self.point, "\(seat.name): the gust \(m.gust) px")
            print(String(format: "HOMELIVELY %@ seat: the scarf's tip %.1f px in the stillest second (mean %.1f), the near shoulder %.1f px in the stillest breath, the gust %.1f px, largest kick %.2f px (the near arm's %.2f px)",
                         seat.name, m.scarfLeast, m.scarfMean, m.shoulderLeast, m.gust, body, hand.px))
        }
    }

    @Test("every seated pick starts and ends over its seat without a pop: no joint's step changes by more than about 2 pt in a frame, and the seat holds")
    func picksOverTheSeat() {
        for seat in Self.seats {
            for name in Set(seat.table.idle.map(\.clip)).sorted() {
                let clip = FigureClipLibrary.bundled[name]!
                var over = Self.seated(seat.clips, triggers: FigureActionTriggers(idleWait: 3...3, idle: [.init(name)]))
                let played = Self.frames(&over, seconds: 3.5 + clip.duration + 1.5)
                #expect(played.contains { $0.playing.contains(name) }, "\(name) played over \(seat.name)")
                #expect(played.last?.playing == [seat.clips.hold], "\(seat.name) alone again after \(name): \(played.last?.playing ?? [])")
                let kick = Self.largestKick(played)
                #expect(kick.px <= 2 * Self.point, "\(name) over \(seat.name): \(kick.px) px at \(kick.t) s")
                // The hips and the feet are where the seat holds them (the hip, the near and the far ankle).
                for joint in [0, 14, 16] {
                    let before = played[0].points[joint]
                    let moved = played.map { hypot($0.points[joint].x - before.x, $0.points[joint].y - before.y) }.max() ?? 0
                    #expect(moved < 3, "\(name) over \(seat.name): joint \(joint) moved \(moved) px")
                }
                print(String(format: "HOMELIVELY %@ over the %@ seat: largest kick %.1f px", name, seat.name, kick.px))
            }
        }
    }

    @Test("the seated figures: a pick within 2–5 s of the seat, then one after every 5–12 s of the seat alone, never the same twice in a row")
    func seatedPicksPace() {
        let own: Set<String> = ["sit_ground_down", "sit_ground_idle", "read_ground_idle", "sit_ground_up"]
        for seat in Self.seats {
            let table = seat.table
            var stage = FigureActionStage(program: .posture(seat.clips, triggers: table), parameters: WalkParameters(slopeDegrees: 5), time: Self.t0)
            let frames = Self.frames(&stage, seconds: 600)
            var picks: [(start: Double, clip: String)] = []
            // How long the seat's hold played alone before each pick.
            var waits: [Double] = []
            var aloneSince: Double?
            var last: Set<String> = []
            for f in frames {
                let alone = f.playing == [seat.clips.hold]
                if alone, aloneSince == nil { aloneSince = f.t }
                let now = Set(f.playing).subtracting(own)
                for name in now.subtracting(last).sorted() {
                    if let since = aloneSince { waits.append(f.t - since) }
                    picks.append((f.t, name))
                }
                if !alone { aloneSince = nil }
                last = now
            }
            let first = table.firstWait ?? table.idleWait
            #expect(waits.first.map { $0 >= first.lowerBound - 0.1 && $0 <= first.upperBound + 0.2 } == true,
                    "\(seat.name): the first pick after \(waits.first ?? -1) s of the seat")
            #expect(waits.count >= picks.count - 1, "\(seat.name): \(waits.count) waits for \(picks.count) picks")
            for wait in waits.dropFirst() {
                #expect(wait >= table.idleWait.lowerBound - 0.1 && wait <= table.idleWait.upperBound + 0.1, "\(seat.name): the seat alone for \(wait) s")
            }
            let clips = Set(table.idle.map(\.clip))
            #expect(picks.allSatisfy { clips.contains($0.clip) }, "\(seat.name): only the table's picks")
            if clips.count > 1 {
                for (a, b) in zip(picks, picks.dropFirst()) { #expect(a.clip != b.clip, "\(seat.name): \(a.clip) twice in a row at \(b.start) s") }
                #expect(Set(picks.map(\.clip)) == clips, "\(seat.name): variety in ten minutes: \(Set(picks.map(\.clip)).sorted())")
            }
            #expect(picks.count >= 30, "\(seat.name): \(picks.count) picks in ten minutes")
        }
    }
}
