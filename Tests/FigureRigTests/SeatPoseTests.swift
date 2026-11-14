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

    @Test("print")
    func dump() {
        for id in Self.bodies {
            for slope in Self.slopes {
                var line = String(format: "SEAT %@ %2.0f", id, slope)
                for (i, a) in Self.arms(id, slope: slope).enumerated() {
                    line += String(format: " | a%d reach %.2f elbow %.0f° el(%.0f,%.0f) wr(%.0f,%.0f)", i, a.reach, a.angle, a.elbow.x, a.elbow.y, a.wrist.x, a.wrist.y)
                }
                print(line)
            }
        }
    }
}
