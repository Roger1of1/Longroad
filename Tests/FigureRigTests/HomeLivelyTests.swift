import Foundation
import Testing
@testable import FigureRig

/// Home's figure visibly alive and never stuck (Roger, 9 November 2026, on TestFlight 1594.2: "不够在手机里活动度，感觉有时候卡住了也
/// 不确定"): the standing hold's deeper breath and breeze between picks, the picks' pace and variety, and no pop where a pick starts
/// or ends over the hold. Home draws about 0.095 pt per PSD px (`RestPoseProvider`'s note), so 1 pt is about 10.5 PSD px.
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

    @Test("every product pick starts and ends over Home's hold without a pop: no frame kicks more than the clip itself does")
    func picksOverTheHold() {
        let picks = Set(FigureActionTriggers.recommended.idle.map(\.clip) + FigureActionTriggers.resting.idle.map(\.clip)).sorted()
        for name in picks {
            let clip = FigureClipLibrary.bundled[name]!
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

    @Test("Home's standing hold plays the deeper breath and the breeze; a seated hold and the other programs do not")
    func holdOptions() {
        let standing = FigureActionStage(program: .posture(Self.breathing, triggers: .recommended), time: Self.t0).engine.options
        #expect(standing.idle == FigureActionStage.standingIdle && standing.breath == FigureActionStage.standingBreath
                && standing.breeze == FigureActionStage.standingBreeze)
        #expect(FigureActionStage.standingBreath == 2 && FigureActionStage.standingBreeze == 1)
        let seated = FigureActionStage(program: .posture(PostureManifestTests.sitting), time: Self.t0).engine.options
        let clip = FigureActionStage(program: .clip("wave"), time: Self.t0).engine.options
        for options in [seated, clip] { #expect(options.breath == 1 && options.breeze == 0 && options.idle == 0) }
        // The options' defaults are the lab's: no breeze, the lab's breath (the goldens hold the rest).
        #expect(FigureActionPlayer.Options().breath == 1 && FigureActionPlayer.Options().breeze == 0)
        #expect(FigureActionPlayer.Options(breath: .nan, breeze: -1) == FigureActionPlayer.Options())
    }

    @Test("between picks the figure is never still: the breath lifts the shoulders, the breeze moves the scarf every second")
    func aliveBetweenPicks() {
        var hold = FigureActionStage(program: .posture(Self.breathing), time: Self.t0)
        let frames = Self.frames(&hold, seconds: 60)
        let settled = frames.dropFirst(Int(Self.fps))
        var scarfLeast = Double.infinity, shoulderLeast = Double.infinity
        for start in stride(from: settled.startIndex, to: settled.endIndex - Int(4 * Self.fps), by: 5) {
            scarfLeast = min(scarfLeast, Self.range(frames[start..<(start + Int(Self.fps))], Self.scarfTip))
            shoulderLeast = min(shoulderLeast, Self.range(frames[start..<(start + Int(4 * Self.fps))], Self.shoulderNear))
        }
        // The scarf's tip moves at least 1 pt in every second (about 1.5 pt at the least, over 3 pt on average); the near shoulder
        // at least 1 pt in every breath (about 4 s). The breath's own share: the lab's breath, half as deep, about 0.7 pt.
        #expect(scarfLeast >= Self.point, "the scarf's tip: \(scarfLeast) px in the stillest second")
        #expect(shoulderLeast >= Self.point, "the near shoulder: \(shoulderLeast) px in the stillest breath")
        // Calm, not jittery: no joint kicks more than 3 px from one frame to the next.
        let kick = Self.largestKick(Array(settled))
        #expect(kick.px < 3, "the hold's largest kick: \(kick.px) px at \(kick.t) s")
        // The gust comes and goes: the scarf's tip, averaged over 2 s, moves by over 1 pt across the minute.
        let lean: [Double] = stride(from: settled.startIndex, to: settled.endIndex - 60, by: 30).map { start in
            frames[start..<(start + 60)].map { $0.points[Self.scarfTip].y }.reduce(0, +) / 60
        }
        #expect(lean.max()! - lean.min()! >= Self.point, "the gust: \(lean.max()! - lean.min()!) px")
        let scarfMean: Double = stride(from: settled.startIndex, to: settled.endIndex - 30, by: 5)
            .map { Self.range(frames[$0..<($0 + 30)], Self.scarfTip) }.reduce(0, +) / Double((settled.count - 30 + 4) / 5)
        print(String(format: "HOMELIVELY hold: the scarf's tip %.1f px in the stillest second (mean %.1f), the near shoulder %.1f px in the stillest breath, the gust %.1f px, largest kick %.2f px",
                     scarfLeast, scarfMean, shoulderLeast, lean.max()! - lean.min()!, kick.px))
    }

    @Test("Home's standing figure: a pick within 1–3 s, then one after every 3–8 s of the hold, never the same twice in a row, all of them in time")
    func picksPaceAndVariety() {
        let table = FigureActionTriggers.recommended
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
        #expect(Set(picks.map(\.clip)).count >= 8, "variety in ten minutes: \(Set(picks.map(\.clip)).sorted())")
        // Each pick after the first follows 3–8 s of the hold alone (a tick's slack), so the figure is never long without one.
        #expect(waits.count >= picks.count - 2, "\(waits.count) waits for \(picks.count) picks")
        for wait in waits {
            #expect(wait >= table.idleWait.lowerBound - 0.1 && wait <= table.idleWait.upperBound + 0.1, "the hold alone for \(wait) s")
        }
        #expect(picks.count >= 50, "\(picks.count) picks in ten minutes")
    }
}
