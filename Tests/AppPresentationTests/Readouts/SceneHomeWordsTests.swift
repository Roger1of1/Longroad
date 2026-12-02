import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The words of the scene Home's notes (`SceneHomeWords`). Since 1 December 2026 the scene Home draws no notes (D-UI-23); the
/// onboarding tour's example still names its sky and its slope in these words.
@Suite("Scene Home words")
struct SceneHomeWordsTests {

    @Test("Recovery in words follows the slope's tier")
    func recoveryFollowsTheSlope() {
        let tiers: [(SlopeTier, SceneHomeWords.Recovery)] = [
            (.flat, .fullyRecovered), (.gentle, .steady), (.uphill, .strained), (.steep, .underStrain),
        ]
        for (tier, recovery) in tiers {
            #expect(SceneHomeWords.Recovery(tier) == recovery, "\(tier)")
        }
    }

    @Test("Each note's kind opens its entry's page")
    func kindsOpenTheirEntries() {
        #expect(SceneHomeWords.Annotation.Kind.allCases.map(\.entry) == [.weather, .figureAge, .slope, .road])
    }
}
