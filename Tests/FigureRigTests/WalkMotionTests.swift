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

    typealias Case = (name: String, parameters: WalkParameters, hipY: Double, kneeX: Double, ankleY: Double, footMiss: Double)

    static func walk(_ gait: WalkGait, _ body: Int, _ spirit: Int, _ slope: Double) -> WalkParameters {
        WalkParameters(labBody: body, labSpirit: spirit, gait: gait, slopeDegrees: slope)
    }

    /// The lab README's motion check on `claude/walk-lab` (hip y / knee x / ankle y, foot miss in px) for every walk set and
    /// its five cases; checked with a 25 % margin (the foot miss: 0.5 px).
    static let cases: [Case] = [
        ("C: young, Steady, 5°", walk(.c, 0, 1, 5), 8.5, 5.8, 5.9, 0),
        ("C: young, Steady, 0°", walk(.c, 0, 1, 0), 8.5, 6.6, 5.7, 0),
        ("C: level body, Steady, 5°", walk(.c, 2, 1, 5), 9.7, 4.9, 5.7, 0),
        ("C: young, Go, 0°", walk(.c, 0, 0, 0), 9.2, 11.4, 8.2, 0.2),
        ("C: old, Recover, 18°", walk(.c, 4, 3, 18), 1.5, 3.9, 5.3, 0),
        ("B: young, Steady, 5°", walk(.b, 0, 1, 5), 8.8, 7.1, 7.8, 0.1),
        ("B: young, Steady, 0°", walk(.b, 0, 1, 0), 9.7, 9.0, 8.2, 0.2),
        ("B: level body, Steady, 5°", walk(.b, 2, 1, 5), 11.5, 5.1, 7.5, 0),
        ("B: young, Go, 0°", walk(.b, 0, 0, 0), 11.5, 11.9, 7.5, 0.5),
        ("B: old, Recover, 18°", walk(.b, 4, 3, 18), 2.8, 2.8, 5.0, 0),
        ("A: young, Steady, 5°", walk(.a, 0, 1, 5), 9.5, 4.7, 10.5, 1.4),
        ("A: young, Steady, 0°", walk(.a, 0, 1, 0), 10.2, 5.7, 18.0, 6.6),
        ("A: level body, Steady, 5°", walk(.a, 2, 1, 5), 8.4, 4.4, 6.7, 0.2),
        ("A: young, Go, 0°", walk(.a, 0, 0, 0), 9.6, 4.9, 16.1, 7.9),
        ("A: old, Recover, 18°", walk(.a, 4, 3, 18), 1.4, 8.7, 4.4, 0),
    ]

    @Test("no kinks: velocity jumps stay within the lab's measured ratios (+25 %)", arguments: 0..<15)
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
