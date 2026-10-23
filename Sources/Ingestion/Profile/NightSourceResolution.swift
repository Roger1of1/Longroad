import Foundation
import VitalsCore

/// The night source the composition root uses (lane I, ruling R-P7-I10), including the public release scope
/// (docs/plans/2026-10-22-public-release-apple-watch-only.md): a build without WHOOP always reads Apple Watch nights.
///
/// Pure, so the composition decision is testable without the app: the App passes `whoopAvailable` (its compile-time variant,
/// `BuildVariant.whoopAvailable`) and the facts it read from settings, the store and the keychain.
public enum NightSourceResolution {

    /// - `whoopAvailable == false` (the public build): Apple Watch, whatever the settings or the store say. A WHOOP choice or WHOOP
    ///   history left by an internal build stays stored and untouched; it is just not used.
    /// - Otherwise R-P7-I10: a choice in the profile settings wins; without one, the latest stored cycle decides (an Apple night
    ///   means Apple Watch, any other cycle means WHOOP); with no cycle yet, WHOOP when connected, else Apple Watch.
    ///
    /// `latestCycleIsAppleNight`: nil = no cycle stored yet. `whoopConnected` is only consulted when nothing else decides.
    public static func resolve(
        whoopAvailable: Bool,
        settings: ProfileSettings,
        latestCycleIsAppleNight: Bool?,
        whoopConnected: @autoclosure () -> Bool
    ) -> NightSource {
        guard whoopAvailable else { return .appleWatch }
        if let chosen = settings.nightSource { return chosen }
        if let latestCycleIsAppleNight {
            return latestCycleIsAppleNight ? .appleWatch : .whoop
        }
        return settings.resolvedNightSource(whoopConnected: whoopConnected())
    }

    /// The source used before the first resolution (the composition root's initial value): the stored choice in a build with
    /// WHOOP (WHOOP when nothing was chosen, as before), Apple Watch in the public build.
    public static func initial(whoopAvailable: Bool, settings: ProfileSettings) -> NightSource {
        guard whoopAvailable else { return .appleWatch }
        return settings.nightSource ?? .whoop
    }
}
