import Foundation
import Testing
@testable import FigureRig

/// The Swift rig against the JS parts lab it ports: the same normal walk from rest, step for step.
@Suite("FigureRig matches the parts lab")
struct LabGoldenTests {
    /// Joints and skinned points may differ from the lab's by this much (PSD px). Both run the same formulas in doubles; what
    /// remains is the libraries' last bits and the fixture's rounding (joints to 1e-6 px, mesh points to 0.01 px).
    static let pointTolerance = 0.01
    static let meshTolerance = 0.02

    static func distance(_ a: FigureJoints.Point, _ b: [Double]) -> Double { hypot(a.x - b[0], a.y - b[1]) }

    @Test("joints follow the lab for 4 s from rest on 0° and 5°, within 0.01 px")
    func joints() throws {
        let fixture = try LabFixture.load()
        #expect(fixture.cases.map(\.slopeDegrees) == [0, 5])
        // Points in px; the lab's scalars in their own units (degrees, radians, lab units), which the fixture rounds to 1e-6.
        var worstPoint = 0.0, worstScalar = 0.0
        for labCase in fixture.cases {
            var rig = FigureRig(parameters: WalkParameters(slopeDegrees: labCase.slopeDegrees))
            #expect(labCase.samples.count == 60)
            for sample in labCase.samples {
                rig.advance(to: Double(sample.step) / fixture.stepHz)
                let lab = rig.skeleton()
                let j = FigureJoints(lab)
                var points = [
                    Self.distance(j.hip, sample.hip), Self.distance(j.spineMid, sample.spineMid), Self.distance(j.neck, sample.neck),
                    Self.distance(j.headBase, sample.headBase), Self.distance(j.head, sample.head),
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
        }
        #expect(worstPoint < Self.pointTolerance, "largest joint difference \(worstPoint) px")
        #expect(worstScalar < 2e-6, "largest difference in the lab's scalars \(worstScalar)")
    }

    @Test("the deformation (bones, mesh blending, limb curves) lands every lab mesh point within 0.02 px")
    func mesh() throws {
        let fixture = try LabFixture.load()
        var worst = 0.0
        for labCase in fixture.cases {
            var rig = FigureRig(parameters: WalkParameters(slopeDegrees: labCase.slopeDegrees))
            rig.advance(to: Double(labCase.mesh.step) / fixture.stepHz)
            let joints = rig.skeleton()
            let skin = FigureSkin(joints: joints, flex: 0.8)
            let pose = rig.pose()
            for part in FigurePart.allCases {
                let labPart = try #require(labCase.mesh.parts[part.rawValue])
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
                            placed = joints.toFigure.apply(skin.deform(rest, FigureSkin.binding(part, at: rest)))
                        } else {
                            placed = rigid.apply(local)
                        }
                        worst = max(worst, hypot(placed.x - labPart.positions[2 * k], placed.y - labPart.positions[2 * k + 1]))
                    }
                }
            }
        }
        #expect(worst < Self.meshTolerance, "largest mesh point difference \(worst) px")
    }
}
