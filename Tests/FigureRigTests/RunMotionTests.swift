import Foundation
import Testing
@testable import FigureRig

/// The run's motion in Swift (9 November 2026; the lab's `tools/run_metrics.js` and `tools/test_run.js` hold the same checks on
/// lab/rig.js): contacts that do not slide, no sole in the ground, a flight with both feet clear, knees and elbows within the
/// rig's limits and never bent backwards, a seamless loop, and the walk changing into the run and back with the feet planted and
/// no velocity jump above the gaits' own.
@Suite("FigureRig run motion")
struct RunMotionTests {
    static let dt = 1 / FigureRig.stepRate

    static func run(body: Int, spirit: Int, slope: Double, loop: Double? = nil) -> WalkParameters {
        var p = WalkParameters(labBody: body, labSpirit: spirit, gait: .run, slopeDegrees: slope)
        p.loopSeconds = loop
        return p
    }

    /// The sole's points of a leg in lab space (heel, ball, toe tip), as the lab's `solePoints` takes them.
    static func soles(_ leg: LabJoints.Leg) -> [Vec2] {
        typealias K = RigSkeleton
        let heel = leg.ankle - RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), leg.pitch)
        let ball = leg.ankle + RigMath.rotate(Vec2(x: K.ball, y: -K.ankleHeight), leg.pitch)
        let toe = ball + RigMath.rotate(Vec2(x: 0.25 * K.footLength, y: 0), leg.pitch + leg.toe)
        return [heel, ball, toe]
    }

    /// Knee and elbow flexion (degrees; 0 straight, negative: bent backwards), as the lab measures them.
    static func flexion(_ j: LabJoints) -> (knees: [Double], elbows: [Double]) {
        func fromDown(_ a: Vec2, _ b: Vec2) -> Double { atan2(b.x - a.x, a.y - b.y) / RigMath.degree }
        let knees = [j.legs.near, j.legs.far].map { fromDown(j.hip, $0.knee) - fromDown($0.knee, $0.ankle) }
        let elbows = [j.arms.near, j.arms.far].map { fromDown($0.elbow, $0.wrist) - fromDown($0.shoulder, $0.elbow) }
        return (knees, elbows)
    }

    struct Contacts {
        var skate = 0.0
        var penetration = 0.0
        var clearance = Double.infinity
    }

    /// Over the steps (lab space): a heel or ball within 0.1 px of the ground for 12 steps is planted, its skate how far it moves
    /// from where it planted (px); the deepest sole point in the ground (px); at the middle of each flight (both feet off the
    /// ground for at least 6 steps) the lowest sole point above it (px).
    static func contacts(_ steps: [LabJoints], slope: Double) -> Contacts {
        let tangent = tan(slope * RigMath.degree), u = RigSkeleton.unit
        func height(_ p: Vec2) -> Double { (p.y - p.x * tangent) * u }
        var c = Contacts()
        for side in 0...1 {
            for which in 0...1 {
                var start: Int?
                func close(_ k: Int) {
                    if let s = start, k - s >= 12 {
                        let p0 = soles(steps[s].legs[side])[which]
                        for q in s..<k { c.skate = max(c.skate, (soles(steps[q].legs[side])[which] - p0).length * u) }
                    }
                    start = nil
                }
                for (k, j) in steps.enumerated() {
                    if height(soles(j.legs[side])[which]) <= 0.1 { start = start ?? k } else { close(k) }
                }
                close(steps.count)
            }
        }
        func down(_ j: LabJoints, _ side: Int) -> Bool { soles(j.legs[side]).contains { height($0) <= 0.1 } }
        var start: Int?
        for (k, j) in steps.enumerated() {
            for side in 0...1 { for p in soles(j.legs[side]) { c.penetration = max(c.penetration, -height(p)) } }
            let air = !down(j, 0) && !down(j, 1)
            if air { start = start ?? k; continue }
            if let s = start, s > 0, k - s >= 6 {
                let mid = steps[(s + k - 1) / 2]
                for side in 0...1 { for p in soles(mid.legs[side]) { c.clearance = min(c.clearance, height(p)) } }
            }
            start = nil
        }
        return c
    }

    /// Every joint's largest velocity change between two steps (PSD px/s), about the hip's ground point.
    static func velocityJump(_ steps: [LabJoints], slope: Double) -> Double {
        let tangent = tan(slope * RigMath.degree)
        func points(_ j: LabJoints) -> [Vec2] {
            let o = Vec2(x: j.hip.x, y: j.hip.x * tangent)
            return ([j.hip, j.spineMid, j.neck, j.head, j.legs.near.knee, j.legs.near.ankle, j.legs.far.knee, j.legs.far.ankle]
                + [j.arms.near, j.arms.far].flatMap { [$0.elbow, $0.wrist, $0.hand] }).map { $0 - o }
        }
        var worst = 0.0
        for k in 2..<steps.count {
            let a = points(steps[k - 2]), b = points(steps[k - 1]), c = points(steps[k])
            for i in a.indices { worst = max(worst, (c[i] - b[i] * 2 + a[i]).length * RigSkeleton.unit / dt) }
        }
        return worst
    }

    /// The rig after `settle` seconds, then `seconds` of steps; `change`: a new gait at that many seconds into the steps.
    static func steps(_ p: WalkParameters, settle: Double = 6, seconds: Double, changes: [(Double, WalkGait)] = []) -> [LabJoints] {
        var rig = FigureRig(parameters: p)
        rig.advance(to: settle)
        var out: [LabJoints] = [], pending = changes
        let n = Int((seconds * FigureRig.stepRate).rounded())
        for k in 1...n {
            let t = settle + Double(k) * dt
            if let next = pending.first, Double(k) * dt >= next.0 {
                rig.parameters.gait = next.1
                pending.removeFirst()
            }
            rig.advance(to: t)
            out.append(rig.skeleton())
        }
        return out
    }

    @Test("contacts hold, no sole in the ground, a flight every step with both feet clear", arguments: [0.0, 5, 11, 18])
    func contacts(_ slope: Double) {
        for (body, spirit) in [(0, 0), (0, 1), (2, 2), (4, 3)] {
            let c = Self.contacts(Self.steps(Self.run(body: body, spirit: spirit, slope: slope), seconds: 1.5), slope: slope)
            #expect(c.skate < 1, "body \(body) spirit \(spirit) \(slope)°: a planted heel or ball slides \(c.skate) px")
            #expect(c.penetration < 4, "body \(body) spirit \(spirit) \(slope)°: a sole \(c.penetration) px in the ground")
            #expect(c.clearance >= 3 && c.clearance.isFinite, "body \(body) spirit \(spirit) \(slope)°: mid-flight clearance \(c.clearance) px")
        }
    }

    @Test("knees and elbows within the rig's limits, never bent backwards", arguments: [0.0, 5, 11, 18])
    func jointLimits(_ slope: Double) {
        for (body, spirit) in [(0, 0), (0, 1), (2, 2), (4, 3)] {
            let all = Self.steps(Self.run(body: body, spirit: spirit, slope: slope), seconds: 1).map(Self.flexion)
            let knees = all.flatMap(\.knees), elbows = all.flatMap(\.elbows)
            #expect(knees.min()! >= 10 && knees.max()! <= 130, "body \(body) \(slope)°: knees \(knees.min()!)–\(knees.max()!)")
            #expect(elbows.min()! >= 60 && elbows.max()! <= 110, "body \(body) \(slope)°: elbows \(elbows.min()!)–\(elbows.max()!)")
        }
    }

    @Test("a seamless loop: in the widget's loop mode the pose a cycle later is the same, every joint and the scarf")
    func seam() {
        let cycle = (WalkParameters(gait: .run).cycleDuration * FigureRig.stepRate).rounded() / FigureRig.stepRate
        let p = Self.run(body: 0, spirit: 1, slope: 5, loop: cycle)
        var rig = FigureRig(parameters: p)
        var worst = 0.0
        for k in 0..<24 {
            let t = 8 + Double(k) / 24 * cycle
            rig.advance(to: t)
            let a = FigureJoints(rig.skeleton())
            var later = rig
            later.advance(to: t + cycle)
            let b = FigureJoints(later.skeleton())
            for (x, y) in zip(WalkMotionTests.points(a, legsOnly: false), WalkMotionTests.points(b, legsOnly: false)) {
                worst = max(worst, WalkMotionTests.distance(x, y))
            }
        }
        #expect(worst < 0.01, "a cycle later: \(worst) px")
    }

    @Test("the walk changing into the run and back: feet planted, no velocity jump above the gaits' own, the phase running on",
          arguments: [0.0, 5, 11, 18])
    func change(_ slope: Double) {
        for (body, spirit) in [(0, 1), (1, 0), (2, 2), (3, 3)] {
            let walk = WalkParameters(labBody: body, labSpirit: spirit, gait: .c, slopeDegrees: slope)
            let changed = Self.steps(walk, seconds: 4, changes: [(1, .run), (2.5, .c)])
            let c = Self.contacts(changed, slope: slope)
            #expect(c.skate < 1, "body \(body) \(slope)°: a planted foot slides \(c.skate) px through the change")
            var run = walk
            run.gait = .run
            let own = max(Self.velocityJump(Self.steps(walk, seconds: 2), slope: slope), Self.velocityJump(Self.steps(run, seconds: 2), slope: slope))
            let jump = Self.velocityJump(changed, slope: slope)
            #expect(jump <= max(800, own * 1.25), "body \(body) \(slope)°: a velocity jump of \(jump) px/s (the gaits' own \(own))")
            let phases = changed.map(\.phase)
            let advance = zip(phases.dropFirst(), phases).map { ($0 - $1 + 1).truncatingRemainder(dividingBy: 1) }
            #expect(advance.min()! > 0 && advance.max()! < 0.01, "body \(body) \(slope)°: the phase steps \(advance.min()!)–\(advance.max()!)")
            #expect(changed.allSatisfy { j in Self.flexion(j).knees.allSatisfy { $0 >= 0 } }, "body \(body) \(slope)°: a knee bent backwards")
        }
    }

    @Test("a long gap ends a change of gait at once; a rig that never changes gait walks as before")
    func gap() {
        var rig = FigureRig(parameters: WalkParameters())
        rig.advance(to: 3)
        rig.parameters.gait = .run
        rig.advance(to: 3 + 1.0 / 240)
        #expect(rig.isEasingGait && rig.isChangingGait)
        rig.advance(to: 60)
        #expect(!rig.isChangingGait, "after a long gap the run is on its own steps")
        var plain = FigureRig(parameters: WalkParameters())
        plain.advance(to: 3)
        #expect(!plain.isChangingGait && plain.gaitChange.k == 1 && plain.gaitChange.set == WalkGait.c)
    }
}
