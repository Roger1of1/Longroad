import Foundation
import Ingestion
import Testing
import VitalsCore

/// The composition decision for the night source (R-P7-I10 and the public release scope,
/// docs/plans/2026-10-22-public-release-apple-watch-only.md): without WHOOP in the build, Apple Watch always.
@Suite("Night source resolution")
struct NightSourceResolutionTests {

    @Test("Public build: Apple Watch whatever the stored choice, the stored history or the keychain say")
    func publicBuildIsAlwaysAppleWatch() {
        for chosen in [NightSource?.none, .whoop, .appleWatch] {
            for latest in [Bool?.none, true, false] {
                for connected in [false, true] {
                    let resolved = NightSourceResolution.resolve(
                        whoopAvailable: false, settings: ProfileSettings(nightSource: chosen),
                        latestCycleIsAppleNight: latest, whoopConnected: connected
                    )
                    #expect(resolved == .appleWatch, "chosen \(String(describing: chosen)), latest \(String(describing: latest)), connected \(connected)")
                }
            }
            #expect(NightSourceResolution.initial(whoopAvailable: false, settings: ProfileSettings(nightSource: chosen)) == .appleWatch)
        }
    }

    @Test("Public build never asks the keychain")
    func publicBuildDoesNotReadCredentials() {
        var asked = false
        let resolved = NightSourceResolution.resolve(
            whoopAvailable: false, settings: ProfileSettings(), latestCycleIsAppleNight: nil,
            whoopConnected: { asked = true; return true }()
        )
        #expect(resolved == .appleWatch)
        #expect(!asked)
    }

    @Test("Build with WHOOP: a stored choice wins, then the latest cycle, then the connection (R-P7-I10, unchanged)")
    func internalBuildFollowsTheRuling() {
        #expect(NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings(nightSource: .appleWatch), latestCycleIsAppleNight: false, whoopConnected: true
        ) == .appleWatch)
        #expect(NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings(nightSource: .whoop), latestCycleIsAppleNight: true, whoopConnected: false
        ) == .whoop)
        #expect(NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings(), latestCycleIsAppleNight: true, whoopConnected: true
        ) == .appleWatch)
        #expect(NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings(), latestCycleIsAppleNight: false, whoopConnected: false
        ) == .whoop)
        #expect(NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings(), latestCycleIsAppleNight: nil, whoopConnected: true
        ) == .whoop)
        #expect(NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings(), latestCycleIsAppleNight: nil, whoopConnected: false
        ) == .appleWatch)
    }

    @Test("Initial source in a build with WHOOP: the stored choice, WHOOP when nothing was chosen (as before)")
    func internalInitialSource() {
        #expect(NightSourceResolution.initial(whoopAvailable: true, settings: ProfileSettings()) == .whoop)
        #expect(NightSourceResolution.initial(whoopAvailable: true, settings: ProfileSettings(nightSource: .appleWatch)) == .appleWatch)
    }
}
