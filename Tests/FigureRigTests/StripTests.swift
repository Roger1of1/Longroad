import Foundation
import Testing
@testable import FigureRig

/// The strips against the lab's own deformation (`FigureSkin.deform`, matched to the lab by `LabGoldenTests`), over a settled
/// cycle of seven walks (`StripMeasure.walks`): the normal walk (set C) on 0° and 5°, young and going hard on the level, old
/// and recovering on 18°, the round-3 arm swing, and sets A and B.
@Suite("FigureRig strips")
struct StripTests {

    @Test("the default strips stay within 4 px of the lab's deformation, leave no seam open and number about 260 a pose")
    func followTheLab() {
        // Measured on Linux: at most 3.7 px off (the lab's own 22-px mesh strays up to 5 px from it), every seam covered with
        // at least 0.2 px to spare (0.8 px before a creasing shoe's tiles met without the overlap, 4 November 2026), 272 strips
        // a pose on average and 406 at most (262 and 389 before; the normal walk alone: 190–295). At B's and C's 60° push-off
        // the lab's foot-and-toe blend folds the shoe's crease over, and a fully bent knee squeezes the back of the thigh;
        // there is no seam to cover in a fold.
        let result = StripMeasure.worst(samples: 8, cellStep: 2)
        #expect(result.parts.count == 12)
        for (part, m) in result.parts {
            #expect(m.fitError < 4, "\(part): \(m.fitError) px off the lab's deformation")
            #expect(m.gap <= 0, "\(part): a seam opens \(m.gap) px")
            // Folds only where the lab's deformation folds: the shoe's crease, and the back of a fully bent knee. A creasing
            // shoe is cut down to 4-px tiles (`StripLayout.creaseUnit`, 4 November 2026), so its fold holds up to four times as
            // many tiles as the 8-px cut's 6: 12 at most, measured on Linux.
            let shoe = part == .shoeNear || part == .shoeFar
            let leg = [FigurePart.thighNear, .thighFar, .shinNear, .shinFar].contains(part)
            #expect(m.folded <= (shoe ? 16 : leg ? 2 : 0), "\(part): \(m.folded) tiles folded")
        }
        #expect(result.meanStrips > 150 && result.meanStrips < 350, "\(result.meanStrips) strips a pose")
        #expect(result.maxStrips < 450)
    }

    @Test("a coarser tolerance costs fewer strips and still leaves no seam open")
    func coarser() {
        var rig = FigureRig(parameters: WalkParameters(labBody: 0, labSpirit: 0, slopeDegrees: 0))
        rig.advance(to: 4.3)
        let skin = FigureSkin(joints: rig.skeleton(), flex: 0.8, skeleton: .reference)
        let fine = StripLayout(), coarse = StripLayout(tolerance: 4)
        #expect(coarse.overlap == 4 && fine.overlap == StripLayout.minimumOverlap)
        let count = { (layout: StripLayout) in layout.pose(skin).parts.reduce(0) { $0 + $1.strips.count } }
        #expect(count(coarse) < count(fine))
        for part in coarse.parts where part.bends {
            let m = StripMeasure.measure(part, coarse.strips(for: part, skin).strips, coarse.leaves(for: part, skin), skin)
            #expect(m.gap <= 0, "\(part.part!): \(m.gap)")
            #expect(m.fitError < 8, "\(part.part!): \(m.fitError)")
        }
    }

    @Test("a frame's tiles draw its pose; another frame's tiles draw the same skeleton cut differently (FigureTiling)")
    func tiling() {
        var rig = FigureRig()
        rig.advance(to: 4.3)
        let own = rig.tiling()
        #expect(rig.pose(tiling: own) == rig.pose())
        #expect(own.tileCount + 8 == rig.pose().stripCount, "the bending parts' tiles and the eight rigid parts")
        rig.advance(to: 4.3 + 1.0 / 30)
        #expect(!own.changedParts(from: rig.tiling()).isEmpty, "the walk re-cuts some part between two frames")
        let previous = rig.pose(tiling: own)
        #expect(previous != rig.pose() && previous.stripCount == own.tileCount + 8)
        // The action player and the stage, at their own tolerance and another.
        var stage = FigureActionStage(program: .clip("sit_idle"), stripTolerance: 3, time: 0)
        stage.advance(to: 3.5)
        for tolerance in [3.0, 6.0] {
            #expect(stage.pose(tiling: stage.tiling(stripTolerance: tolerance)) == stage.pose(stripTolerance: tolerance), "\(tolerance)")
        }
        #expect(stage.tiling(stripTolerance: 6).tileCount < stage.tiling(stripTolerance: 3).tileCount)
    }

    @Test("tiles split where the limb bends: a bent knee gets small tiles, the straight torso top keeps large ones")
    func adaptive() {
        let walk = WalkParameters()
        var rig = FigureRig(parameters: walk)
        rig.advance(to: 4.75 * walk.cycleDuration)   // the near leg in mid-swing, its knee bent about 70°
        let skin = FigureSkin(joints: rig.skeleton(), flex: walk.flex, skeleton: .reference)
        let layout = StripLayout()
        let shin = layout.parts.first { $0.part == .shinNear }!
        let torso = layout.parts.first { $0.part == .torso }!
        // In px: a limb's lattice steps 4 px since 9 November 2026 (its folds are cut finer), 8 px for the torso.
        #expect(layout.leaves(for: shin, skin).contains { Double($0.size) * shin.unit <= 16 })
        #expect(layout.leaves(for: torso, skin).contains { $0.size == 1 << StripLayout.defaultLevels })
    }
}

@Suite("FigureRig performance")
struct FigureRigPerformanceTests {

    @Test("a pose with its strips takes under 5 ms in a debug build, 0.5 ms optimized")
    func pose() {
        // Measured on Linux (x86-64), the normal walk (set C, about 250 strips): 1.5 ms debug, 0.3 ms release.
        var rig = FigureRig()
        rig.advance(to: 5)
        _ = rig.pose()
        let clock = ContinuousClock()
        // The median pose of 120, robust against a busy machine (a shared CI runner, another test's background work): a
        // preemption only ever makes a pose slower.
        var times: [Duration] = []
        for i in 1...120 {
            rig.advance(to: 5 + Double(i) / 60)
            let start = clock.now
            _ = rig.pose()
            times.append(clock.now - start)
        }
        let perPose = times.sorted()[times.count / 2]
        #if DEBUG
        #expect(perPose < .milliseconds(5), "\(perPose) a pose")
        #else
        #expect(perPose < .microseconds(500), "\(perPose) a pose")
        #endif
    }
}
