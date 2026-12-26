import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// The one road of the Recovery page's card (`RecoveryScale`).
@Suite("Recovery's one road")
struct RecoveryScaleTests {

    /// The page's own road (`RecoveryRoadPicture`) is the baked picture in the builds that have the coast: he must stand on its path.
    @Test("Each level stands where the coast's baked picture has it, over the middle of its word")
    func stands() throws {
        struct Table: Decodable {
            struct Scale: Decodable {
                let size: [Double]
                let stand: [String: [Double]]
            }
            let scale: Scale
        }
        let root: URL = (0..<4).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("App/Coast/coast.json"))
        let baked: Table.Scale = try JSONDecoder().decode(Table.self, from: data).scale
        #expect(baked.size == [RecoveryScale.width, RecoveryScale.height])
        #expect(baked.stand.count == RecoveryScale.tiers.count)
        for tier in RecoveryScale.tiers {
            let place: [Double] = try #require(baked.stand["\(tier)"])
            let stand = RecoveryScale.stand(tier)
            #expect(abs(stand.x - place[0]) < 1e-9 && abs(stand.y - place[1]) < 0.01, "\(tier)")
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
