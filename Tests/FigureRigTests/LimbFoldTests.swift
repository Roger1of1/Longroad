import Foundation
import Testing
@testable import FigureRig

/// The limbs' folds (9 November 2026, `StripLayout` "The limbs' folds", docs/research/2026-11-09-run-cycle.md): a limb whose tile
/// turns over is cut finer and drawn without the seam's reach (`PartPose.creases`); the walk's limbs never turn a tile over, so
/// the walk is cut as before. `tools/figure-rig/app-probe/run.sh check` draws the run and the ground seat and counts their holes
/// and specks.
@Suite("FigureRig limb folds")
struct LimbFoldTests {
    static let limbs: Set<FigurePart> = [.thighNear, .thighFar, .shinNear, .shinFar, .upperArmNear, .upperArmFar, .forearmNear, .forearmFar]

    /// The poses of `parameters` over `seconds` of a settled rig, every `step` seconds.
    static func poses(_ parameters: WalkParameters, seconds: Double, step: Double) -> [FigurePose] {
        var rig = FigureRig(parameters: parameters)
        let start: Double = 8
        return (0..<Int((seconds / step).rounded())).map { k in
            rig.advance(to: start + Double(k) * step)
            return rig.pose()
        }
    }

    @Test("the walk's limbs never turn a tile over: no limb creases, on every body row and slope")
    func walkNeverFolds() {
        for body in [0, 2, 4] {
            for slope in [-6.0, 0, 11, 18] {
                let walk = WalkParameters(labBody: body, labSpirit: 1, gait: .c, slopeDegrees: slope)
                for pose in Self.poses(walk, seconds: 1.2, step: 1.0 / 120) {
                    for part in pose.parts where Self.limbs.contains(part.part) {
                        let least: Double = part.strips.map(\.areaScale).min() ?? 1
                        #expect(least > StripPose.turnArea, "body \(body), \(slope)°: \(part.part) keeps \(least)")
                        #expect(!part.creases, "body \(body), \(slope)°: \(part.part)")
                    }
                }
            }
        }
    }

    @Test("the run folds its limbs: those frames crease, their turned-over strips first in the fold's layer")
    func runFolds() {
        var folding = 0
        for pose in Self.poses(WalkParameters(labBody: 0, labSpirit: 1, gait: .run, slopeDegrees: 5), seconds: 0.7, step: 1.0 / 240) {
            for part in pose.parts where Self.limbs.contains(part.part) {
                let areas: [Double] = part.strips.map(\.areaScale)
                guard areas.contains(where: { $0 < StripPose.turnArea }) else {
                    #expect(!part.creases, "\(part.part): no strip turned over, no crease")
                    continue
                }
                folding += 1
                #expect(part.creases, "\(part.part): a strip turned over creases the part")
                // The fold's layer starts at the first strip under creaseArea; the turned-over ones (under foldArea) lead it.
                guard let crease = areas.firstIndex(where: { $0 < StripPose.creaseArea }) else {
                    Issue.record("\(part.part): turned over but no strip under the crease area")
                    continue
                }
                let layer = areas[crease...]
                let folded = layer.prefix { $0 < StripLayout.foldArea }.count
                #expect(layer.filter { $0 < StripLayout.foldArea }.count == folded, "\(part.part): the turned-over strips first")
            }
        }
        #expect(folding > 0, "the run's bent knee folds a limb in some frames")
    }
}
