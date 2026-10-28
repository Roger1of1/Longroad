import Foundation
import Testing
@testable import FigureRig

/// The walk's motion: no kinks (the lab's `tools/check_motion.js`) and a settled walk that repeats every cycle.
@Suite("FigureRig walk motion")
struct WalkMotionTests {

    /// The lab's motion check: two cycles (600 steps of 1/240 s) after 4 s of warm-up; per joint, the largest velocity jump
    /// between steps over the median one, and the largest soft-IK foot miss (PSD px).
    static func motionCheck(_ parameters: WalkParameters) -> (hipY: Double, kneeX: Double, ankleY: Double, footMiss: Double) {
        let dt = 1 / FigureRig.stepRate
        var rig = FigureRig(parameters: parameters)
        rig.advance(to: 960 * dt)
        var hipY: [Double] = [], kneeX: [Double] = [], ankleY: [Double] = []
        var miss = 0.0
        for step in 961...1560 {
            rig.advance(to: Double(step) * dt)
            let j = rig.skeleton()
            hipY.append(j.hip.y)
            kneeX.append(j.legs.near.knee.x - j.hip.x)
            ankleY.append(j.legs.near.ankle.y)
            miss = max(miss, j.legs.near.miss, j.legs.far.miss)
        }
        func kink(_ series: [Double]) -> Double {
            let velocity = zip(series.dropFirst(), series).map { ($0 - $1) / dt }
            let jumps = zip(velocity.dropFirst(), velocity).map { abs($0 - $1) }.sorted()
            return jumps[jumps.count - 1] / (jumps[jumps.count >> 1] + 1e-9)
        }
        return (kink(hipY), kink(kneeX), kink(ankleY), miss * RigSkeleton.unit)
    }

    /// The lab README's measured values (version 5) for its three cases, with a 25 % margin (the foot miss: 0.5 px).
    static let cases: [(name: String, parameters: WalkParameters, hipY: Double, kneeX: Double, ankleY: Double, footMiss: Double)] = [
        ("level body, Steady, 5°", WalkParameters(labBody: 2, labSpirit: 1, slopeDegrees: 5), 8.4, 4.4, 6.7, 0.2),
        ("young, Go, 0°", WalkParameters(labBody: 0, labSpirit: 0, slopeDegrees: 0), 9.6, 4.9, 16.1, 7.9),
        ("old, Recover, 18°", WalkParameters(labBody: 4, labSpirit: 3, slopeDegrees: 18), 1.4, 8.7, 4.4, 0),
    ]

    @Test("no kinks: velocity jumps stay within the lab's measured ratios (+25 %)", arguments: 0..<3)
    func noKinks(_ index: Int) {
        let c = Self.cases[index]
        let measured = Self.motionCheck(c.parameters)
        #expect(measured.hipY <= c.hipY * 1.25, "\(c.name): hip y \(measured.hipY)")
        #expect(measured.kneeX <= c.kneeX * 1.25, "\(c.name): knee x \(measured.kneeX)")
        #expect(measured.ankleY <= c.ankleY * 1.25, "\(c.name): ankle y \(measured.ankleY)")
        #expect(measured.footMiss <= c.footMiss + 0.5, "\(c.name): foot miss \(measured.footMiss) px")
    }

    static func distance(_ a: FigureJoints.Point, _ b: FigureJoints.Point) -> Double { hypot(a.x - b.x, a.y - b.y) }

    static func points(_ j: FigureJoints, legsOnly: Bool) -> [FigureJoints.Point] {
        let legs = j.legs.flatMap { [$0.knee, $0.ankle] } + [j.hip, j.spineMid]
        if legsOnly { return legs }
        return legs + [j.neck, j.headBase, j.head] + j.arms.flatMap { [$0.shoulder, $0.elbow, $0.wrist, $0.hand] } + j.scarf
    }

    @Test("a widget loop repeats: after ten loops, every joint at t and t + 1 s agrees within 0.01 px")
    func loopRepeats() {
        var rig = FigureRig(parameters: WalkParameters(loopSeconds: 1))
        for t in stride(from: 10.0, to: 11.0, by: 1.0 / 30) {
            rig.advance(to: t)
            let now = Self.points(rig.joints(), legsOnly: false)
            var later = rig
            later.advance(to: t + 1)
            let next = Self.points(later.joints(), legsOnly: false)
            let worst = zip(now, next).map { Self.distance($0, $1) }.max()!
            #expect(worst < 0.01, "t = \(t): \(worst) px")
        }
    }

    @Test("the settled walk repeats every cycle: legs, hip and spine at t and t + one cycle agree within 0.05 px")
    func cycleRepeats() {
        // Breathing (3.6 s) and the scarf's flutter (1.4 Hz) do not divide the cycle, so only the lower body repeats exactly.
        let walk = WalkParameters()
        var rig = FigureRig(parameters: walk)
        let start = Double(FigureRig.warmUpCycles) * walk.cycleDuration
        for k in 0..<24 {
            let t = start + Double(k) / 24 * walk.cycleDuration
            rig.advance(to: t)
            var later = rig
            later.advance(to: t + walk.cycleDuration)
            let worst = zip(Self.points(rig.joints(), legsOnly: true), Self.points(later.joints(), legsOnly: true))
                .map { Self.distance($0, $1) }.max()!
            #expect(worst < 0.05, "phase \(k)/24: \(worst) px")
            #expect(abs(rig.phase - later.phase) < 1e-6)
        }
    }
}
