import Foundation
import Testing
@testable import FigureRig

@Suite("FigureRig")
struct FigureRigTests {

    /// Irregular frame times, as a display link might deliver them.
    static let frameTimes: [Double] = (1...90).map { (frame: Int) -> Double in
        let late: Double = frame % 7 == 0 ? 0.004 : 0
        return Double(frame) / 60 + late
    }

    @Test("every part appears exactly once per pose, back to front as the lab draws them; rigid parts are one strip")
    func everyPartOnce() {
        var rig = FigureRig()
        for t in [0.0, 0.31, 1.0, 2.47, 3.9] {
            rig.advance(to: t)
            let pose = rig.pose()
            #expect(pose.parts.map(\.part) == FigureSkin.drawOrder)
            #expect(Set(pose.parts.map(\.part)) == Set(FigurePart.allCases))
            for part in pose.parts {
                #expect(!part.strips.isEmpty, "\(part.part) at \(t)")
                if !FigureSkin.bends(part.part) { #expect(part.strips.count == 1, "\(part.part)") }
                let box = part.part.artBox
                for strip in part.strips {
                    let s = strip.source, m = strip.transform
                    #expect(s.x >= 0 && s.y >= 0 && s.width > 0 && s.height > 0, "\(part.part) \(s)")
                    #expect(s.x + s.width <= box.width + 1e-9 && s.y + s.height <= box.height + 1e-9, "\(part.part) \(s)")
                    let finite = [m.a, m.b, m.c, m.d, m.tx, m.ty].allSatisfy { $0.isFinite }
                    #expect(finite, "\(part.part)")
                }
            }
        }
    }

    @Test("the draw order is the lab's (rig.js, CLIP_PARTS); the head's parts are in the PSD's order, the eye white under the features")
    func drawOrder() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let rig = try String(contentsOf: root.appendingPathComponent("examples/character-parts-lab/lab/rig.js"), encoding: .utf8)
        let start = try #require(rig.range(of: "const CLIP_PARTS = ["))
        let end = try #require(rig.range(of: "];", range: start.upperBound..<rig.endIndex))
        let names: [String] = rig[start.upperBound..<end.lowerBound].split(separator: ",").map {
            $0.trimmingCharacters(in: CharacterSet(charactersIn: " \n'"))
        }
        #expect(names == FigureSkin.drawOrder.map(\.rawValue))
        let head: [FigurePart] = [.face, .eyeHighlight, .features, .hair]
        #expect(FigureSkin.drawOrder.filter(head.contains) == head)
    }

    @Test("deterministic: the same parameters and times give the same poses, bit for bit")
    func deterministic() {
        var a = FigureRig(parameters: WalkParameters(slopeDegrees: 11))
        var b = FigureRig(parameters: WalkParameters(slopeDegrees: 11))
        for t in Self.frameTimes {
            a.advance(to: t)
            b.advance(to: t)
            #expect(a.pose() == b.pose())
        }
        #expect(FigureRig.settledPose(phase: 0.37, parameters: WalkParameters()) == FigureRig.settledPose(phase: 0.37, parameters: WalkParameters()))
    }

    @Test("fixed steps: one jump and many frames reach the same pose")
    func fixedSteps() {
        var jump = FigureRig(), frames = FigureRig()
        jump.advance(to: 1.5)
        for t in Self.frameTimes where t < 1.5 { frames.advance(to: t) }
        frames.advance(to: 1.5)
        #expect(jump.pose() == frames.pose())
    }

    @Test("between steps the skeleton is interpolated; an earlier time is ignored")
    func time() {
        var rig = FigureRig()
        rig.advance(to: 100.0 / FigureRig.stepRate)
        let before = rig.joints()
        var mid = rig
        mid.advance(to: 100.5 / FigureRig.stepRate)
        var after = rig
        after.advance(to: 101.0 / FigureRig.stepRate)
        let expected = (before.hip.y + after.joints().hip.y) / 2
        #expect(abs(mid.joints().hip.y - expected) < 1e-9)
        #expect(abs(mid.joints().legs[0].ankle.x - (before.legs[0].ankle.x + after.joints().legs[0].ankle.x) / 2) < 1e-9)
        let pose = after.pose()
        after.advance(to: 0.1)
        #expect(after.pose() == pose)
        #expect(after.time == 101.0 / FigureRig.stepRate)
    }

    @Test("a value that is not a number poses without crashing: its strips are not finite, so nothing of them is drawn")
    func notANumber() {
        // A limb curve through a joint that is not finite has no point (it used to trap converting NaN to an index).
        let curve = LimbCurve(rest: ChainID.legNear.rest(.reference), posed: (Vec2(x: .nan, y: 0), Vec2(x: 0, y: -1), Vec2(x: 0, y: -2)), bow: 0)
        #expect(curve.point(segment: 0, along: 0.3, offset: 0.1).x.isNaN)
        #expect(curve.point(segment: 1, along: .infinity, offset: 0).x.isNaN)
        var rig = FigureRig(parameters: WalkParameters(spineCurvature: .nan, slopeDegrees: .nan))
        rig.advance(to: 0.5)
        let pose = rig.pose()
        #expect(pose.parts.count == 20)
        #expect(pose.parts.contains { part in part.strips.contains { !$0.transform.tx.isFinite } })
        // Times the step count cannot hold leave the rig where it was.
        var early = FigureRig(time: -.infinity)
        early.advance(to: 1)
        #expect(early.time == -.infinity)
        var late = FigureRig()
        late.advance(to: 1e300)
        #expect(late.time == 0 && late.pose() == FigureRig().pose())
    }

    @Test("a long gap moves the gait ahead without simulating it all, and stays in step with the clock")
    func catchUp() {
        var rig = FigureRig()
        rig.advance(to: 3600)
        let cycle = WalkParameters().cycleDuration
        let expected = (3600 / cycle).truncatingRemainder(dividingBy: 1)
        #expect(abs(rig.phase - expected) < 1e-6)
        #expect(rig.pose().parts.count == 20)
        var again = FigureRig()
        again.advance(to: 3600)
        #expect(again.pose() == rig.pose())
    }

    @Test("a settled pose is the walk at the requested phase", arguments: [0.0, 0.25, 0.6, 0.99])
    func settled(_ phase: Double) {
        let walk = WalkParameters()
        var rig = FigureRig(parameters: walk)
        rig.advance(to: (Double(FigureRig.warmUpCycles) + phase) * walk.cycleDuration)
        #expect(abs(rig.phase - phase) < 1e-6 || abs(rig.phase - phase) > 1 - 1e-6)
        #expect(FigureRig.settledPose(phase: phase, parameters: walk) == rig.pose())
        #expect(FigureRig.settledPose(phase: phase + 2, parameters: walk) == rig.pose())
    }

    @Test("figure space: origin on the ground under the hip, y down, the slope tilting the ground")
    func figureSpace() {
        for slope in [0.0, 5, 18] {
            var rig = FigureRig(parameters: WalkParameters(slopeDegrees: slope))
            rig.advance(to: 3)
            let j = rig.joints()
            #expect(abs(j.hip.x) < 1e-9)
            #expect(j.hip.y < -400 && j.head.y < j.hip.y)
            // Each ankle sits about the ankle's height above the tilted ground line y = −x·tan(slope), or higher in swing.
            let tangent = tan(slope * .pi / 180)
            let lowest = j.legs.map { -($0.ankle.y + $0.ankle.x * tangent) * cos(slope * .pi / 180) }.min()!
            #expect(abs(lowest - RigSkeleton.reference.ankleHeight * RigSkeleton.unit) < 12, "slope \(slope): \(lowest)")
        }
    }
}

/// Blending two walks (`FigureRigFrame`, SceneRendering's change of body, spirit or slope while the figure walks).
@Suite("FigureRig frames")
struct FigureRigFrameTests {

    @Test("a rig's own frame is its skeleton (about its origin); a blend runs from one frame to the other, joint by joint")
    func blend() {
        var a = FigureRig(parameters: WalkParameters(), time: 0)
        var b = FigureRig(parameters: WalkParameters(labBody: 2, labSpirit: 2, slopeDegrees: 11), time: 0.3)
        a.advance(to: 5)
        b.advance(to: 5)
        // The same joints in figure space (the shift to the origin rounds in the last bits, so a tile on the edge of its split
        // tolerance may be cut otherwise: the frame draws the same skeleton, not always the same strips).
        let own = a.frame().figureJoints, joints = a.joints()
        #expect(abs(own.head.x - joints.head.x) < 1e-9 && abs(own.head.y - joints.head.y) < 1e-9)
        #expect(abs(own.legs[1].ankle.x - joints.legs[1].ankle.x) < 1e-9 && abs(own.arms[0].hand.y - joints.arms[0].hand.y) < 1e-9)
        #expect(a.pose(a.frame()).parts.map(\.part) == a.pose().parts.map(\.part))
        let start = a.frame(), end = b.frame()
        #expect(start.blended(to: end, weight: 0) == start)
        #expect(abs(start.blended(to: end, weight: 1).figureJoints.head.x - end.figureJoints.head.x) < 1e-9)
        #expect(start.blended(to: end, weight: .nan) == start.blended(to: end, weight: 1))
        let half = start.blended(to: end, weight: 0.5).figureJoints
        #expect(abs(half.hip.y - (start.figureJoints.hip.y + end.figureJoints.hip.y) / 2) < 1e-9)
    }
}
