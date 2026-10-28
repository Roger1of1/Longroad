import Foundation
import Testing
@testable import FigureRig

/// The strips against the lab's own deformation (`FigureSkin.deform`, matched to the lab by `LabGoldenTests`), over a settled
/// cycle of five walks: the normal walk on 0° and 5°, young and going hard on the level, old and recovering on 18°, and the
/// round-3 arm swing.
@Suite("FigureRig strips")
struct StripTests {

    @Test("the default strips stay within 4 px of the lab's deformation, leave no seam open and number about 300 a pose")
    func followTheLab() {
        // Measured on Linux: at most 3.7 px off (the lab's own 22-px mesh strays up to 5 px from it), every seam covered with
        // at least 0.2 px to spare, 300 strips a pose on average and 356 at most.
        let result = StripMeasure.worst(samples: 8, cellStep: 2)
        #expect(result.parts.count == 12)
        for (part, m) in result.parts {
            #expect(m.fitError < 4, "\(part): \(m.fitError) px off the lab's deformation")
            #expect(m.gap <= 0, "\(part): a seam opens \(m.gap) px")
        }
        #expect(result.meanStrips > 150 && result.meanStrips < 400, "\(result.meanStrips) strips a pose")
        #expect(result.maxStrips < 450)
    }

    @Test("a coarser tolerance costs fewer strips and still leaves no seam open")
    func coarser() {
        var rig = FigureRig(parameters: WalkParameters(labBody: 0, labSpirit: 0, slopeDegrees: 0))
        rig.advance(to: 4.3)
        let skin = FigureSkin(joints: rig.skeleton(), flex: 0.8)
        let fine = StripLayout(), coarse = StripLayout(tolerance: 4)
        #expect(coarse.overlap == 4 && fine.overlap == StripLayout.minimumOverlap)
        let count = { (layout: StripLayout) in layout.pose(skin).parts.reduce(0) { $0 + $1.strips.count } }
        #expect(count(coarse) < count(fine))
        for part in coarse.parts where part.bends {
            let m = StripMeasure.measure(part, coarse.strips(for: part, skin).strips, coarse.leaves(for: part, skin), skin)
            #expect(m.gap <= 0, "\(part.part): \(m.gap)")
            #expect(m.fitError < 8, "\(part.part): \(m.fitError)")
        }
    }

    @Test("tiles split where the limb bends: a bent knee gets small tiles, the straight torso top keeps large ones")
    func adaptive() {
        let walk = WalkParameters()
        var rig = FigureRig(parameters: walk)
        rig.advance(to: 4.6 * walk.cycleDuration)   // the near leg in swing, knee bent
        let skin = FigureSkin(joints: rig.skeleton(), flex: walk.flex)
        let layout = StripLayout()
        let shin = layout.parts.first { $0.part == .shinNear }!
        let torso = layout.parts.first { $0.part == .torso }!
        #expect(layout.leaves(for: shin, skin).contains { $0.size <= 2 })
        #expect(layout.leaves(for: torso, skin).contains { $0.size == 1 << StripLayout.defaultLevels })
    }
}

@Suite("FigureRig performance")
struct FigureRigPerformanceTests {

    @Test("a pose with its strips takes under 5 ms in a debug build, 0.5 ms optimized")
    func pose() {
        // Measured on Linux (x86-64): about 1.4 ms debug, 0.2 ms release.
        var rig = FigureRig()
        rig.advance(to: 5)
        _ = rig.pose()
        let clock = ContinuousClock()
        var elapsed = Duration.zero
        for i in 1...120 {
            rig.advance(to: 5 + Double(i) / 60)
            let start = clock.now
            _ = rig.pose()
            elapsed += clock.now - start
        }
        let perPose = elapsed / 120
        #if DEBUG
        #expect(perPose < .milliseconds(5), "\(perPose) a pose")
        #else
        #expect(perPose < .microseconds(500), "\(perPose) a pose")
        #endif
    }
}
