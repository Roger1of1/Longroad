import Foundation
import Testing
@testable import FigureRig

/// The run (9 November 2026) against the JS parts lab it ports: `lab/rig.js` with the run in `walk-variants.json` `runs`, step for
/// step, on four slopes, three bodies and four spirits, and the walk changing into the run and back (once settled, once in the
/// middle of a change), a change of gait being a new `parameters.gait` on a running rig (`tools/figure-rig/fixtures/lab-run-poses.json`,
/// written by `tools/figure-rig/export_lab_run.js`).
@Suite("FigureRig runs as the parts lab does")
struct RunGoldenTests {
    struct Fixture: Decodable {
        struct Change: Decodable {
            let step: Int
            let posture: String
        }

        struct Sample: Decodable {
            let step: Int
            let phase: Double
            let distance: Double
            let gaitK: Double
            let anchored: Bool
            let hip: [Double]
            let spineMid: [Double]
            let neck: [Double]
            let headBase: [Double]
            let head: [Double]
            let headAngleDeg: Double
            let legs: [LabFixture.Leg]
            let arms: [LabFixture.Arm]
            let tail: [[Double]]
            let tailAngRad: [Double]
        }

        struct Case: Decodable {
            let name: String
            let body: Int
            let spirit: Int
            let slopeDegrees: Double
            let changes: [Change]
            let samples: [Sample]
            let mesh: LabFixture.Mesh?
        }

        let stepHz: Double
        let walk: String
        let runs: [String: WalkGait]
        let chosenRun: String
        let cases: [Case]

        static func load() throws -> Fixture {
            let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            let url = root.appendingPathComponent("tools/figure-rig/fixtures/lab-run-poses.json")
            return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        }

        /// The case's parameters for a posture: the lab's body and spirit rows, walk set C or the run.
        func parameters(_ c: Case, _ posture: String) -> WalkParameters {
            WalkParameters(labBody: c.body, labSpirit: c.spirit, gait: posture == "running" ? .run : .c, slopeDegrees: c.slopeDegrees)
        }
    }

    static func distance(_ a: FigureJoints.Point, _ b: [Double]) -> Double { hypot(a.x - b[0], a.y - b[1]) }

    /// The rig run as the lab ran the case: the first change sets the start, each later one a new gait before its step.
    static func rig(_ fixture: Fixture, _ c: Fixture.Case, to step: Int) -> FigureRig {
        var rig = FigureRig(parameters: fixture.parameters(c, c.changes[0].posture))
        for change in c.changes.dropFirst() where change.step <= step {
            rig.advance(to: Double(change.step - 1) / fixture.stepHz)
            rig.parameters = fixture.parameters(c, change.posture)
        }
        rig.advance(to: Double(step) / fixture.stepHz)
        return rig
    }

    @Test("the Swift preset is the lab's run, the one it plays")
    func preset() throws {
        let fixture = try Fixture.load()
        #expect(fixture.chosenRun == "run")
        #expect(fixture.runs["run"] == WalkGait.run)
        #expect(fixture.walk == "C")
        #expect(WalkGait.preset(named: "run") == .run)
    }

    @Test("joints follow the lab through the run and the changes of gait, within 0.01 px", arguments: 0..<6)
    func joints(_ index: Int) throws {
        let fixture = try Fixture.load()
        let c = fixture.cases[index]
        var rig = FigureRig(parameters: fixture.parameters(c, c.changes[0].posture))
        var changes = Array(c.changes.dropFirst())
        var worstPoint = 0.0, worstScalar = 0.0, sawChange = false
        for sample in c.samples {
            // A change before this sample's step: advance to the step before it, then the new gait (it applies from that step).
            while let next = changes.first, next.step <= sample.step {
                rig.advance(to: Double(next.step - 1) / fixture.stepHz)
                rig.parameters = fixture.parameters(c, next.posture)
                changes.removeFirst()
            }
            rig.advance(to: Double(sample.step) / fixture.stepHz)
            let lab = rig.skeleton()
            let j = FigureJoints(lab)
            sawChange = sawChange || sample.anchored
            var points = [
                Self.distance(j.hip, sample.hip), Self.distance(j.spineMid, sample.spineMid), Self.distance(j.neck, sample.neck),
                Self.distance(j.headBase, sample.headBase), Self.distance(j.head, sample.head),
                abs(rig.distanceWalked - sample.distance),
            ]
            var scalars = [abs(lab.headAngle - sample.headAngleDeg), abs(lab.phase - sample.phase)]
            for side in 0...1 {
                let leg = sample.legs[side], arm = j.arms[side], labArm = sample.arms[side]
                points += [Self.distance(j.legs[side].knee, leg.knee), Self.distance(j.legs[side].ankle, leg.ankle),
                           Self.distance(arm.shoulder, labArm.shoulder), Self.distance(arm.elbow, labArm.elbow),
                           Self.distance(arm.wrist, labArm.wrist), Self.distance(arm.hand, labArm.hand)]
                scalars += [abs(lab.legs[side].pitch - leg.pitchDeg), abs(lab.legs[side].toe - leg.toeDeg),
                            abs(lab.legs[side].miss - leg.missUnits), abs(lab.arms[side].bow - labArm.bowUnits)]
            }
            points += zip(j.scarf, sample.tail).map { Self.distance($0, $1) }
            scalars += zip(lab.tailAngles, sample.tailAngRad).map { abs($0 - $1) }
            worstPoint = max(worstPoint, points.max() ?? 0)
            worstScalar = max(worstScalar, scalars.max() ?? 0)
            #expect(rig.gaitChange.anchored == sample.anchored, "\(c.name), step \(sample.step): anchored")
            #expect(abs(rig.gaitChange.k - sample.gaitK) < 1e-6, "\(c.name), step \(sample.step): the change's progress (the fixture rounds to 1e-6)")
        }
        #expect(worstPoint < LabGoldenTests.pointTolerance, "\(c.name): largest joint difference \(worstPoint) px")
        #expect(worstScalar < 2e-6, "\(c.name): largest difference in the lab's scalars \(worstScalar)")
        #expect(sawChange == (c.changes.count > 1), "\(c.name): the feet were anchored through its changes")
    }

    @Test("the run's parts (and a change of gait's) land every lab mesh point within 0.02 px")
    func mesh() throws {
        let fixture = try Fixture.load()
        var cases = 0
        for c in fixture.cases {
            guard let mesh = c.mesh else { continue }
            cases += 1
            let rig = Self.rig(fixture, c, to: mesh.step)
            let joints = rig.skeleton()
            let skin = FigureSkin(joints: joints, flex: 0.8, skeleton: .reference)
            let pose = rig.pose()
            var worst = 0.0
            for part in FigurePart.allCases {
                let labPart = try #require(mesh.parts[part.rawValue])
                let box = part.artBox
                let nx = FigureSkin.bends(part) ? max(2, min(28, Int((box.width / 22).rounded(.up)))) : 1
                let ny = FigureSkin.bends(part) ? max(2, min(28, Int((box.height / 22).rounded(.up)))) : 1
                #expect(labPart.vertices == (nx + 1) * (ny + 1), "\(part)")
                let rigid = pose.parts.first { $0.part == part }!.strips[0].transform
                for row in 0...ny {
                    for column in 0...nx {
                        let k = row * (nx + 1) + column
                        let local = Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny))
                        let placed: Vec2
                        if FigureSkin.bends(part) {
                            let rest = StripLayout.rest(local, box: box)
                            placed = joints.toFigure.apply(skin.deform(rest, FigureSkin.binding(part, at: rest, .reference)))
                        } else {
                            placed = rigid.apply(local)
                        }
                        worst = max(worst, hypot(placed.x - labPart.positions[2 * k], placed.y - labPart.positions[2 * k + 1]))
                    }
                }
            }
            #expect(worst < LabGoldenTests.meshTolerance, "\(c.name): largest mesh point difference \(worst) px")
        }
        #expect(cases == 2)
    }
}
