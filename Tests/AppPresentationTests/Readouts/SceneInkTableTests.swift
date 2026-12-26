import Foundation
import Testing
@testable import AppPresentation

/// The scene Home's ink table (`SceneInkTable`), the numbers `tools/watercolor-art/check_scene_ink.py` holds to 4.5:1. The sky's top (the
/// date and the verdict) and the ground (the Notebook's handle); the sky's middle went with the notes on 1 December 2026 (D-UI-23), and
/// the sky's foot came with the top of the Energy page (D-UI-28).
@Suite("Scene ink table")
struct SceneInkTableTests {

    @Test("Each zone flips to chalk at its own share of the night, the top of the sky before the ground")
    func flips() {
        #expect(SceneInkTable.Zone.allCases == [.skyTop, .skyFoot, .ground])
        #expect(SceneInkTable.flip(.skyTop) < SceneInkTable.flip(.ground))
        // The night reaches the foot of the sky last, just over where it stays light the longest.
        #expect(SceneInkTable.flip(.ground) < SceneInkTable.flip(.skyFoot))
        for zone in SceneInkTable.Zone.allCases {
            #expect(!SceneInkTable.usesChalk(zone, night: 0))
            #expect(SceneInkTable.usesChalk(zone, night: 1))
            #expect(!SceneInkTable.usesChalk(zone, night: SceneInkTable.flip(zone) - 0.001))
            #expect(SceneInkTable.usesChalk(zone, night: SceneInkTable.flip(zone)))
        }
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
}
