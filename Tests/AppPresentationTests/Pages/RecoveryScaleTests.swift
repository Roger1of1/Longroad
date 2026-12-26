import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// The one road of the Recovery page's card (`RecoveryScale`).
@Suite("Recovery's one road")
struct RecoveryScaleTests {

    @Test("Each level stands where the coast's baked picture has it (coast.json, scale), over the middle of its word")
    func stands() {
        let baked: [(tier: StatusTier, x: Double, y: Double)] = [
            (.go, 37.25, 69.05), (.steady, 111.75, 76), (.care, 186.25, 66.94), (.recover, 260.75, 37.87),
        ]
        for (tier, x, y) in baked {
            let stand = RecoveryScale.stand(tier)
            #expect(abs(stand.x - x) < 1e-9 && abs(stand.y - y) < 0.01, "\(tier)")
        }
    }

    @Test("From the second level on every level's road is steeper than the one before, and the lowest climbs most")
    func steepens() {
        let climbs: [Double] = RecoveryScale.tiers.map { tier in
            let x: Double = RecoveryScale.stand(tier).x
            return (RecoveryScale.ground(at: x - 12) - RecoveryScale.ground(at: x + 12)) / 24
        }
        #expect(climbs[0] < 0, "Good goes down")
        #expect(abs(climbs[1]) < 1e-9, "Normal is level")
        #expect(climbs[1] < climbs[2] && climbs[2] < climbs[3])
    }

    @Test("The road stays inside its picture from edge to edge, and so does the person at every level and age")
    func inside() {
        for x in stride(from: 0.0, through: RecoveryScale.width, by: 1) {
            #expect((0...RecoveryScale.height).contains(RecoveryScale.ground(at: x)))
        }
        for tier in RecoveryScale.tiers {
            for level in [FigureAgeLevel.child, .middle, .old] {
                #expect(RecoveryScale.stand(tier).y - RecoveryScale.personHeight(level) >= 0, "\(tier) \(level)")
            }
        }
    }

    @Test("Details' window holds the person whole and shows the picture from side to side")
    func window() {
        typealias Mark = RecoveryScale.Mark
        for tier in RecoveryScale.tiers {
            let left: Double = Mark.stand.x - RecoveryScale.stand(tier).x * Mark.scale
            #expect(left <= 0 && left + RecoveryScale.width * Mark.scale >= Mark.side, "\(tier)")
        }
        #expect(Mark.stand.y - RecoveryScale.personHeight(.middle) * Mark.scale >= 0)
    }
}
