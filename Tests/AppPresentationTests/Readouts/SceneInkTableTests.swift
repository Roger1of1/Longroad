import Foundation
import Testing
@testable import AppPresentation

/// The scene Home's ink table (`SceneInkTable`), the numbers `tools/watercolor-art/check_scene_ink.py` holds to 4.5:1.
@Suite("Scene ink table")
struct SceneInkTableTests {

    @Test("Each zone flips to chalk at its own share of the night, the top of the sky first and the ground last but one")
    func flips() {
        #expect(SceneInkTable.flip(.skyTop) < SceneInkTable.flip(.ground))
        #expect(SceneInkTable.flip(.ground) < SceneInkTable.flip(.skyMiddle))
        for zone in SceneInkTable.Zone.allCases {
            #expect(!SceneInkTable.usesChalk(zone, night: 0))
            #expect(SceneInkTable.usesChalk(zone, night: 1))
            #expect(!SceneInkTable.usesChalk(zone, night: SceneInkTable.flip(zone) - 0.001))
            #expect(SceneInkTable.usesChalk(zone, night: SceneInkTable.flip(zone)))
        }
    }

    @Test("The veil is strongest round the flip and gone once the night is deep; the day has none on the sky's middle")
    func veil() {
        #expect(SceneInkTable.veilStrength(.skyMiddle, night: 0) == 0)
        #expect(SceneInkTable.veilStrength(.skyTop, night: 1) == 0 && SceneInkTable.veilStrength(.ground, night: 1) == 0)
        for zone in SceneInkTable.Zone.allCases {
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
}
