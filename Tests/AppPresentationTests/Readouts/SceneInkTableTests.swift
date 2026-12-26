import Foundation
import Testing
@testable import AppPresentation

/// The scene Home's ink table (`SceneInkTable`), the numbers `tools/watercolor-art/check_scene_ink.py` holds to 4.5:1 over the painted
/// picture and `tools/coast/ink.py` over the coast. The sky's top (the date, and with it the verdict until the coast came) and the ground
/// (the Notebook's handle); the sky's middle went with the notes on 1 December 2026 (D-UI-23), and the sky's foot came with the top of the
/// Energy page (D-UI-28).
@Suite("Scene ink table")
struct SceneInkTableTests {

    private static let pictures: [SceneInkTable.Picture] = [.painted, .coast(knowsRoad: true), .coast(knowsRoad: false), .coastCloseUp]

    @Test("Each zone flips to chalk at its own share of the night, the top of the sky before the ground")
    func flips() {
        #expect(SceneInkTable.Zone.allCases == [.skyTop, .sentence, .skyFoot, .ground])
        #expect(SceneInkTable.flip(.skyTop) < SceneInkTable.flip(.ground))
        // The night reaches the foot of the sky last, just over where it stays light the longest.
        #expect(SceneInkTable.flip(.ground) < SceneInkTable.flip(.skyFoot))
        for picture in Self.pictures {
            for zone in SceneInkTable.Zone.allCases {
                let flip: Double = SceneInkTable.flip(zone, on: picture)
                #expect(SceneInkTable.usesChalk(zone, on: picture, night: 1))
                #expect(SceneInkTable.usesChalk(zone, on: picture, night: flip))
                #expect(!SceneInkTable.usesChalk(zone, on: picture, night: flip - 0.001))
                #expect(SceneInkTable.usesChalk(zone, on: picture, night: 0) == SceneInkTable.isGrass(zone, on: picture), "\(picture) \(zone)")
            }
        }
    }

    /// The date and the sentence are one block over the painted sky and turn together; over the coast the night falls to the sea's horizon
    /// only and is on the sentence later. The words on its grass are chalk by day too, unless the road is not known: that grass is as pale
    /// as the hill's wash. (26 December 2026, D-UI-27.)
    @Test("The coast has its own hours, and the painted picture keeps the ones it had")
    func coast() {
        #expect(SceneInkTable.flip(.skyTop) == 0.3 && SceneInkTable.flip(.sentence) == 0.3)
        #expect(SceneInkTable.flip(.skyFoot) == 0.67 && SceneInkTable.flip(.ground) == 0.45)
        let home = SceneInkTable.Picture.coast(knowsRoad: true)
        #expect(SceneInkTable.flip(.skyTop, on: home) < SceneInkTable.flip(.sentence, on: home))
        #expect(SceneInkTable.flip(.ground, on: home) == 0 && SceneInkTable.usesChalk(.ground, on: home, night: .nan))
        let unknown = SceneInkTable.Picture.coast(knowsRoad: false)
        #expect(SceneInkTable.flip(.ground, on: unknown) == SceneInkTable.flip(.ground))
        #expect(SceneInkTable.veilStrength(.ground, on: unknown, night: 0.3) == SceneInkTable.veilStrength(.ground, night: 0.3))
        for zone in [SceneInkTable.Zone.skyTop, .sentence] {
            #expect(SceneInkTable.flip(zone, on: unknown) == SceneInkTable.flip(zone, on: home), "the sky is the same over either road")
        }
        #expect(SceneInkTable.flip(.skyTop, on: .coastCloseUp) < SceneInkTable.flip(.skyFoot, on: .coastCloseUp))
        #expect(Self.pictures.map { SceneInkTable.isGrass(.ground, on: $0) } == [false, true, false, false])
        #expect(!SceneInkTable.isGrass(.sentence, on: home))
    }

    @Test("The veil is strongest round the flip and gone once the night is deep")
    func veil() {
        for zone in SceneInkTable.Zone.allCases {
            #expect(SceneInkTable.veilStrength(zone, night: 1) == 0)
            let atFlip = SceneInkTable.veilStrength(zone, night: SceneInkTable.flip(zone))
            #expect(atFlip >= 0.3 && atFlip <= 0.65)
            for step in 0...100 {
                let strength = SceneInkTable.veilStrength(zone, night: Double(step) / 100)
                #expect(strength >= 0 && strength <= 0.65)
            }
        }
        #expect(abs(SceneInkTable.veilStrength(.skyTop, night: 0.05) - 0.125) < 1e-12)
        #expect(SceneInkTable.veilStrength(.skyTop, night: .nan) == 0)
    }

    /// By day and by night the picture is the baked art as it is, so little or nothing lies over it: the words on the grass are the one
    /// exception, whose veil is the grass's own colour.
    @Test("Over the coast too, never more than two thirds of the picture away, and next to nothing by day or by night but on the grass")
    func veilOverTheCoast() {
        for picture in Self.pictures.dropFirst() {
            for zone in SceneInkTable.Zone.allCases {
                let flip: Double = SceneInkTable.flip(zone, on: picture)
                let shares: [Double] = (0...100).map { SceneInkTable.veilStrength(zone, on: picture, night: Double($0) / 100) }
                #expect(shares.allSatisfy { $0 >= 0 && $0 <= 0.67 }, "\(picture) \(zone)")
                #expect(shares.max() == SceneInkTable.veilStrength(zone, on: picture, night: flip), "\(picture) \(zone): strongest at the flip")
                #expect(shares[100] <= 0.1, "\(picture) \(zone)")
                if !SceneInkTable.isGrass(zone, on: picture) { #expect(shares[0] <= 0.1, "\(picture) \(zone)") }
            }
        }
    }

    @Test("Over the coast the quieter words take the main ink while the night falls or lifts; on the painted picture never")
    func oneInk() {
        for step in 0...10 {
            let night = Double(step) / 10
            #expect(!SceneInkTable.usesMainInkOnly(on: .painted, night: night))
            #expect(SceneInkTable.usesMainInkOnly(on: .coast(knowsRoad: true), night: night) == (0 < step && step < 10))
        }
    }
}
