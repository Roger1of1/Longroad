import Foundation
import Testing
@testable import FigureRig

/// The resting seat on every body and tier (14 November 2026, "the seat is broken for the grown-up"): the arms never fold shut.
@Suite("The seat on every body")
struct SeatPoseTests {
    static let bodies = ["reference", "middle", "old"]
    static let slopes: [Double] = [0, 5, 11, 18]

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
}
