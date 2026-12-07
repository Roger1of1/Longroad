import Foundation
import Testing
@testable import FigureRig

/// The resting seat on every body and tier (14 November 2026, "the seat is broken for the grown-up"): the arms never fold shut.
@Suite("The seat on every body")
struct SeatPoseTests {
    static let bodies = ["reference", "middle", "old"]
    static let slopes: [Double] = [-6, 0, 11, 18]

    static func body(_ id: String) -> FigureBody { id == "reference" ? .reference : FigureBody.bundled(id)! }

    /// Per arm: the share of its length the wrist lies from the shoulder, the elbow's interior angle (degrees), and the elbow's and the
    /// wrist's offsets from the shoulder (figure px, y down).
    static func arms(_ id: String, slope: Double, at seconds: Double = 2, entry: FigureActionStage.Entry = .settled) -> [(reach: Double, angle: Double, elbow: Vec, wrist: Vec)] {
        var stage = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: slope),
                                      time: 0, body: body(id), entry: entry)
        stage.advance(to: seconds)
        let j = stage.engineNow().joints()
        return j.arms.map { a in
            let up = hypot(a.elbow.x - a.shoulder.x, a.elbow.y - a.shoulder.y), fo = hypot(a.wrist.x - a.elbow.x, a.wrist.y - a.elbow.y)
            let u = (x: a.shoulder.x - a.elbow.x, y: a.shoulder.y - a.elbow.y), f = (x: a.wrist.x - a.elbow.x, y: a.wrist.y - a.elbow.y)
            let angle = acos(max(-1, min(1, (u.x * f.x + u.y * f.y) / (up * fo)))) * 180 / .pi
            return (hypot(a.wrist.x - a.shoulder.x, a.wrist.y - a.shoulder.y) / (up + fo), angle,
                    Vec(x: a.elbow.x - a.shoulder.x, y: a.elbow.y - a.shoulder.y), Vec(x: a.wrist.x - a.shoulder.x, y: a.wrist.y - a.shoulder.y))
        }
    }

    struct Vec { var x: Double; var y: Double }

    /// No arm of a resting figure is thrown back or folded shut: the elbow no further back of straight down than the limit (a degree
    /// over for rounding) and no sharper than the limit, on all three bodies at 0, 5, 11 and 18 degrees, as it stands at 2 s.
    @Test("the resting arms stay open on every body and tier", arguments: bodies, slopes)
    func armsStayOpen(id: String, slope: Double) {
        for (i, a) in Self.arms(id, slope: slope).enumerated() {
            let back = atan2(-a.elbow.x, a.elbow.y) * 180 / .pi   // y down: positive y is below the shoulder
            #expect(a.elbow.y > 0, "\(id) \(slope) arm \(i): the elbow is level with the shoulder or above it")
            #expect(back <= ClipKinematics.maxElbowBack + 1, "\(id) \(slope) arm \(i): the elbow \(Int(back)) degrees back of down")
            #expect(a.angle >= ClipKinematics.minElbowAngle - 1, "\(id) \(slope) arm \(i): the elbow folded to \(Int(a.angle)) degrees")
        }
    }

    /// The rise and the lowering keep the arms open too: `sit_ground_up` from the settled seat, its first 0.7 s (the back leans forward
    /// while the far hand is still on its knee: the older man's far arm fanned out at 40 degrees of elbow), on every body and tier.
    @Test("the arms stay open as the figure rises", arguments: bodies, slopes)
    func armsStayOpenRising(id: String, slope: Double) {
        var stage = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: slope),
                                      time: 0, body: Self.body(id), entry: .settled)
        stage.advance(to: 2)
        stage.leave()
        for k in 0...14 {
            let seconds = Double(k) * 0.05
            stage.advance(to: 2 + seconds)
            let j = stage.engineNow().joints()
            for (i, a) in j.arms.enumerated() where (i == 1 && seconds <= 0.35) || (i == 0 && seconds <= 0.1) {   // while the hand is still held on its knee
                let upper = (x: a.shoulder.x - a.elbow.x, y: a.shoulder.y - a.elbow.y), fore = (x: a.wrist.x - a.elbow.x, y: a.wrist.y - a.elbow.y)
                let cosine = (upper.x * fore.x + upper.y * fore.y) / (hypot(upper.x, upper.y) * hypot(fore.x, fore.y))
                let angle = acos(max(-1, min(1, cosine))) * 180 / .pi
                #expect(angle >= ClipKinematics.minElbowAngle - 4, "\(id) \(slope) arm \(i) at +\(seconds) s: the elbow folded to \(Int(angle)) degrees")
            }
        }
    }

    /// A seated hip's height follows the body's pelvis, a standing one the leg (the grown-up's seat hung 0.4 units over the ground,
    /// the coat's hem in the air, when it followed the leg's ratio, 1.36 against his pelvis's 0.76), and the two meet smoothly:
    /// the seat's key at 0.31 scales by the pelvis's ratio, a standing key (1.7 and over) by the hip's.
    @Test("a seated hip's height follows the pelvis, a standing one the leg", arguments: ["middle", "old"])
    func seatedHipHeight(id: String) throws {
        let body = Self.body(id)
        let r = ClipRetarget(body: body.skeleton, parameters: WalkParameters(slopeDegrees: 0))
        let idle = try #require(FigureClipLibrary.bundled["sit_ground_idle"])
        let key = try #require(idle.ik[.hip]?.y?.first?.v)
        let moved = try #require(r.clip(idle).ik[.hip]?.y?.first?.v)
        let pelvis = r.space[.pelvis]!, expected = r.hipY > ClipRetarget.longLeg * pelvis ? pelvis : r.hipY
        #expect(abs(moved - key * expected) < 1e-9, "\(id): the seat's hip height is the pelvis's ratio of the authored 0.31 for a leg long against it, the stand's otherwise")
        let down = try #require(FigureClipLibrary.bundled["sit_ground_down"])
        let start = try #require(down.ik[.hip]?.y?.first?.v)   // the stand's height
        let high = try #require(r.clip(down).ik[.hip]?.y?.first?.v)
        #expect(start >= 1.7 ? abs(high - start * r.hipY) < 1e-9 : true, "\(id): a standing hip keeps the leg's ratio")
    }

    /// A hand below the shoulder keeps its elbow below it: the lowering from the stand, on every body, never throws an elbow level
    /// with the shoulder or above it while the wrist is below (the grown-up's near arm did at 2.5 to 3.0 s: a slab above the shoulder).
    @Test("in the lowering the elbow stays below the shoulder while the hand is", arguments: bodies)
    func elbowsInTheLowering(id: String) {
        var stage = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: 5),
                                      time: 0, body: Self.body(id), entry: .fresh)
        for k in 0...40 {
            stage.advance(to: Double(k) * 0.1)
            for (i, a) in stage.engineNow().joints().arms.enumerated() where a.wrist.y > a.shoulder.y {   // y down: the wrist below
                #expect(a.elbow.y - a.shoulder.y > -5, "\(id) arm \(i) at \(Double(k) / 10) s: the elbow \(a.shoulder.y - a.elbow.y) px above the shoulder")
            }
        }
    }
}
