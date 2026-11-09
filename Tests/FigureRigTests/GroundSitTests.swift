import Foundation
import Testing
@testable import FigureRig

/// Sitting on the ground (9 November 2026): the ground seat's clips (`sit_ground_down`, `sit_ground_idle`, `read_ground_idle`,
/// `sit_ground_up`), the stage's posture program over them (the hold played over the seat the enter clip settles in, a seat
/// reached after the posture was left released, resting and reading changing over without standing up), the trigger table on a
/// seated hold, and the contacts on every slope tier: the hips on the ground at their own x, the feet planted.
@Suite("Sitting on the ground")
struct GroundSitTests {
    static let rest = PostureManifestTests.groundRest
    static let read = PostureManifestTests.groundRead
    /// Home's slope tiers (SceneEngine's SlopeTier: flat, gentle, uphill, steep).
    static let slopes: [Double] = [0, 5, 11, 18]
    /// The hip joint's height above the ground at its own x when the hips rest on it (the clips' hip target, 0.31 units).
    static let seated = 0.31 * 240

    static func stage(_ clips: FigurePostures.Clips, slope: Double = 5, triggers: FigureActionTriggers? = nil) -> FigureActionStage {
        FigureActionStage(program: .posture(clips, triggers: triggers), parameters: WalkParameters(slopeDegrees: slope), time: 0)
    }

    /// Advances `stage` at 30 fps to `seconds` after its start, calling `visit` with the time and the stage at every frame.
    static func advance(_ stage: inout FigureActionStage, to seconds: Double, _ visit: (Double, FigureActionStage) -> Void = { _, _ in }) {
        var k = Int(((stage.time - stage.startTime) * 30).rounded())
        while Double(k) / 30 < seconds - 1e-9 {
            k += 1
            stage.advance(to: stage.startTime + Double(k) / 30)
            visit(Double(k) / 30, stage)
        }
    }

    /// The clips in the order they first came on top of the body track.
    static func order(_ stage: inout FigureActionStage, to seconds: Double) -> [(clip: String, at: Double)] {
        var out: [(String, Double)] = []
        advance(&stage, to: seconds) { t, s in
            if let top = s.engine.playing.last(where: { $0.track == .body })?.clip, out.last?.0 != top { out.append((top, t)) }
        }
        return out
    }

    /// The hip's height above the ground under it (figure space: PSD px, y down, the ground through the origin rising with the slope).
    static func hipHeight(_ j: FigureJoints, slope: Double) -> Double {
        -j.hip.x * tan(slope * .pi / 180) - j.hip.y
    }

    static func ankles(_ s: FigureActionStage) -> [FigureJoints.Point] {
        let j = s.engineNow().joints()
        return j.legs.map(\.ankle)
    }

    static func apart(_ a: [FigureJoints.Point], _ b: [FigureJoints.Point]) -> Double {
        zip(a, b).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0
    }

    @Test("the ground seat's clips: bundled, no stage seat, seated holds that loop without a seam, the chain from the stand to the stand")
    func clips() throws {
        let lib = FigureClipLibrary.bundled
        let down = try #require(lib["sit_ground_down"]), idle = try #require(lib["sit_ground_idle"])
        let reading = try #require(lib["read_ground_idle"]), up = try #require(lib["sit_ground_up"])
        for clip in [down, idle, reading, up] {
            #expect(clip.stageSeat == nil, "\(clip.name): sits on the ground, not on a seat")
            #expect(clip.ik[.hip]?.space == .ground, "\(clip.name): the hips' target is on the ground at their own x")
            let chain = FigureActionStage.seatChain(of: clip)
            #expect(chain.sitDown == FigureActionStage.groundSitDown && chain.sitIdle == FigureActionStage.groundSitIdle, "\(clip.name)")
        }
        #expect(down.entryPosture == .stand && down.exitPosture == .seated && down.next == "sit_ground_idle")
        #expect(idle.entryPosture == .seated && idle.next == "sit_ground_up" && idle.loop?.cyclic == true)
        #expect(reading.entryPosture == .seated && reading.next == "sit_ground_up" && reading.loop?.cyclic == true)
        #expect(up.entryPosture == .seated && up.exitPosture == .stand && up.next == nil)
        let stone = FigureActionStage.seatChain(of: try #require(lib["sit_idle"]))
        #expect(stone.sitDown == FigureActionStage.sitDown && stone.sitIdle == FigureActionStage.sitIdle)
    }

    @Test("reading sits down on the ground, rests a moment, brings the book up; left, it stands up and stands")
    func readingPosture() {
        var stage = Self.stage(Self.read)
        let seen = Self.order(&stage, to: 10)
        #expect(seen.map(\.clip) == ["sit_ground_down", "sit_ground_idle", "read_ground_idle"], "\(seen)")
        if seen.count == 3 {
            let rested = seen[2].at - seen[1].at
            #expect(rested >= FigureActionStage.sitBeforeClip && rested < FigureActionStage.sitBeforeClip + 0.5, "rests \(rested) s first")
        }
        #expect(stage.engine.locomotion == .standing && !stage.hasLeft)
        stage.leave()
        var stoodUp = false
        Self.advance(&stage, to: 18) { _, s in stoodUp = stoodUp || s.engine.playing.contains { $0.clip == "sit_ground_up" } }
        #expect(stoodUp && stage.hasLeft, "stood up and left")
        #expect(abs(stage.groundDistance) < 1, "where it sat down: \(stage.groundDistance) px")
    }

    @Test("left while still sitting down, the figure stands up as soon as it sits: the seat is released, the book never comes up")
    func leftWhileSittingDown() {
        var stage = Self.stage(Self.read)
        Self.advance(&stage, to: 1)
        stage.leave()
        var seen: [String] = []
        Self.advance(&stage, to: 12) { _, s in
            for p in s.engine.playing where !seen.contains(p.clip) { seen.append(p.clip) }
        }
        #expect(seen.contains("sit_ground_up") && !seen.contains("read_ground_idle"), "\(seen)")
        #expect(stage.hasLeft, "left within 11 s")
    }

    @Test("resting and reading change over seated: the new hold over the old one, no stand-up, the hips and feet where they are")
    func changeOver() {
        var stage = Self.stage(Self.rest)
        Self.advance(&stage, to: 8)
        #expect(stage.engine.playing.last?.clip == "sit_ground_idle")
        let hip = stage.engineNow().joints().hip, feet = Self.ankles(stage)
        // (mutating calls outside the expectations: a macro's operands are immutable)
        let toReading = stage.change(to: Self.read, triggers: nil)
        #expect(toReading, "resting to reading")
        var stoodUp = false, moved = 0.0
        Self.advance(&stage, to: 14) { _, s in
            stoodUp = stoodUp || s.engine.playing.contains { $0.clip == "sit_ground_up" }
            let j = s.engineNow().joints()
            moved = max(moved, hypot(j.hip.x - hip.x, j.hip.y - hip.y), Self.apart(Self.ankles(s), feet))
        }
        #expect(stage.engine.playing.last?.clip == "read_ground_idle" && !stoodUp, "\(stage.engine.playing.map(\.clip))")
        #expect(moved < 0.5, "the hips and the feet stay: \(moved) px")
        #expect(stage.program == .posture(Self.read, triggers: nil))
        let back = stage.change(to: Self.rest, triggers: nil)
        #expect(back, "and back")
        Self.advance(&stage, to: 18)
        #expect(stage.engine.playing.last?.clip == "sit_ground_idle")
        // Not between postures of different seats, nor once left.
        let toStanding = stage.change(to: PostureManifestTests.breathing, triggers: nil)
        let toStone = stage.change(to: PostureManifestTests.sitting, triggers: nil)
        #expect(!toStanding && !toStone)
        stage.leave()
        let afterLeaving = stage.change(to: Self.read, triggers: nil)
        #expect(!afterLeaving)
        var standing = FigureActionStage(program: .posture(PostureManifestTests.breathing), time: 0)
        let fromStanding = standing.change(to: Self.rest, triggers: nil)
        #expect(!fromStanding)
    }

    @Test("on every slope tier the hips rest on the ground at their own x and the feet stay planted, resting and reading")
    func contacts() {
        for slope in Self.slopes {
            var stage = Self.stage(Self.rest, slope: slope)
            Self.advance(&stage, to: 5)
            let feet = Self.ankles(stage)
            var low = Double.infinity, high = -Double.infinity, slip = 0.0
            let check: (Double, FigureActionStage) -> Void = { _, s in
                let h = Self.hipHeight(s.engineNow().joints(), slope: slope)
                low = min(low, h)
                high = max(high, h)
                slip = max(slip, Self.apart(Self.ankles(s), feet))
            }
            Self.advance(&stage, to: 16, check)
            _ = stage.change(to: Self.read, triggers: nil)
            Self.advance(&stage, to: 32, check)
            #expect(low > Self.seated - 0.6 && high < Self.seated + 0.6, "\(slope)°: the hip \(low)…\(high) px above the ground, \(Self.seated) seated")
            #expect(slip < 0.5, "\(slope)°: the feet slip \(slip) px")
            // Standing up, it stands where it sat down.
            stage.leave()
            Self.advance(&stage, to: 42)
            #expect(stage.hasLeft && abs(stage.groundDistance) < 1, "\(slope)°: stood up where it sat (\(stage.groundDistance) px)")
        }
    }

    @Test("a seated hold with the trigger table: no idle picks (they are standing clips), the long seat's head scratch over the seat")
    func seatedTable() {
        let table = FigureActionTriggers.recommended
        var stage = Self.stage(Self.rest, triggers: table)
        #expect(stage.engine.options.idle == 0, "no layered idle on a seated hold")
        var picked: Set<String> = []
        Self.advance(&stage, to: 120) { _, s in for p in s.engine.playing { picked.insert(p.clip) } }
        #expect(picked.isDisjoint(with: table.idle.map(\.clip)), "no standing pick on the seat: \(picked)")
        #expect(stage.accepts(.longSeated) && !stage.accepts(.focusEnded))
        let before = Self.hipHeight(stage.engineNow().joints(), slope: 5), feet = Self.ankles(stage)
        stage.cue(.longSeated)
        var scratched = false, slip = 0.0, drift = 0.0
        Self.advance(&stage, to: 126) { _, s in
            scratched = scratched || s.engine.playing.contains { $0.clip == "scratch_head" }
            slip = max(slip, Self.apart(Self.ankles(s), feet))
            drift = max(drift, abs(Self.hipHeight(s.engineNow().joints(), slope: 5) - before))
        }
        #expect(scratched, "the long seat's scratch")
        #expect(slip < 0.5 && drift < 0.6, "the seat holds while it scratches: feet \(slip) px, hips \(drift) px")
    }

    @Test("the clip program sits a ground clip down on the ground first (a DEBUG preview of read_ground_idle)")
    func clipProgram() {
        var stage = FigureActionStage(program: .clip("read_ground_idle"), time: 0)
        let seen = Self.order(&stage, to: 8).map(\.clip)
        #expect(Array(seen.prefix(3)) == ["sit_ground_down", "sit_ground_idle", "read_ground_idle"], "\(seen)")
    }
}
