import Foundation
import Testing
@testable import FigureRig

/// The Swift rig against the JS parts lab it ports (`lab/rig.js` and `walk-variants.json` on `claude/walk-lab`): the same
/// normal walk from rest, step for step, for walk sets C (the default) and A on 0° and 5° and B on 5°.
@Suite("FigureRig matches the parts lab")
struct LabGoldenTests {
    /// Joints and skinned points may differ from the lab's by this much (PSD px). Both run the same formulas in doubles; what
    /// remains is the libraries' last bits and the fixture's rounding (joints to 1e-6 px, mesh points to 0.01 px).
    static let pointTolerance = 0.01
    static let meshTolerance = 0.02

    static func distance(_ a: FigureJoints.Point, _ b: [Double]) -> Double { hypot(a.x - b[0], a.y - b[1]) }

    @Test("the Swift presets are the lab's walk sets, and C is the default")
    func presets() throws {
        let fixture = try LabFixture.load()
        #expect(fixture.walks["A"] == WalkGait.a)
        #expect(fixture.walks["B"] == WalkGait.b)
        #expect(fixture.walks["C"] == WalkGait.c)
        #expect(WalkParameters().gait == WalkGait.c)
        #expect(WalkParameters() == WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: 5))
    }

    @Test("joints follow the lab for 4 s from rest, within 0.01 px", arguments: 0..<5)
    func joints(_ index: Int) throws {
        let fixture = try LabFixture.load()
        let labCase = fixture.cases[index]
        var rig = FigureRig(parameters: fixture.parameters(labCase))
        #expect(labCase.samples.count == 30)
        // Points in px; the lab's scalars in their own units (degrees, radians, lab units), which the fixture rounds to 1e-6.
        var worstPoint = 0.0, worstScalar = 0.0
        for sample in labCase.samples {
            rig.advance(to: Double(sample.step) / fixture.stepHz)
            let lab = rig.skeleton()
            let j = FigureJoints(lab)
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
        }
        let name = "\(labCase.walk), \(labCase.slopeDegrees)°"
        #expect(worstPoint < Self.pointTolerance, "\(name): largest joint difference \(worstPoint) px")
        #expect(worstScalar < 2e-6, "\(name): largest difference in the lab's scalars \(worstScalar)")
    }

    @Test("the deformation (bones, mesh blending, limb curves) lands every lab mesh point within 0.02 px")
    func mesh() throws {
        let fixture = try LabFixture.load()
        var cases = 0
        for labCase in fixture.cases {
            guard let mesh = labCase.mesh else { continue }
            cases += 1
            var rig = FigureRig(parameters: fixture.parameters(labCase))
            rig.advance(to: Double(mesh.step) / fixture.stepHz)
            let joints = rig.skeleton()
            let skin = FigureSkin(joints: joints, flex: 0.8, skeleton: .reference)
            let pose = rig.pose()
            var worst = 0.0
            for part in FigurePart.allCases {
                let labPart = try #require(mesh.parts[part.rawValue])
                let box = part.artBox
                // The lab's grid: about 22 px cells on a bending part, the four corners on a rigid one.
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
            #expect(worst < Self.meshTolerance, "\(labCase.walk), \(labCase.slopeDegrees)°: largest mesh point difference \(worst) px")
        }
        #expect(cases == 3)
    }
}
