import AppPresentation
import SwiftUI

/// Which Home the app draws: the scene Home (the picture over the whole screen with the verdict on it, product v3, 13 November 2026;
/// `HomeScenePage`) or the classic one (`HomePage`).
///
/// - **The purchase-free builds (Beta and Internal, `LONGROAD_FREE`) draw the scene Home.** Since UI plan lane 3 part 2 (U-1 step 2,
///   23 November 2026) there is no switch: the scene Home draws every state itself (`SceneHomeSketch`; before the first picture a
///   sample day, `SceneHomePageKind`), so Settings' "Home" row and its stored choice are gone. A value an earlier Beta stored under
///   `LongroadHomeStyle` is never read again.
/// - **Release (the public build) always draws the classic Home.**
/// - **DEBUG** reads `-DVHome scene|classic` instead (`DebugLaunchScreen.homeStyleIsScene`), classic by default: the UI suite's
///   classic tests stand for Release, which still draws the classic Home. Turning DEBUG's default to the scene belongs to U-1 step 3,
///   with a Mac round.
enum SceneHome {

    /// The scene Home is chosen: DEBUG's `-DVHome scene`, every purchase-free build, never the public build.
    @MainActor
    static var isChosen: Bool {
        #if DEBUG
        return DebugLaunchScreen.homeStyleIsScene
        #elseif LONGROAD_FREE
        return true
        #else
        return false
        #endif
    }

    /// Whether the line that says the picture can be touched still stands (`SceneTouchHint`; D-UI-25, 25 December 2026): the person's
    /// own Home and the sample day read and write the same one. The beta builds keep it in this app's user defaults
    /// (`TouchHintStore`). DEBUG keeps it for the run only and starts with it learned, so that the UI tests and the screenshots draw
    /// Home as it stays; `-DVTouchHint YES` starts with it new. The public build never draws the scene Home and keeps nothing.
    @MainActor
    static var touchHint: SceneTouchHint {
        get {
            #if LONGROAD_FREE
            return TouchHintStore.value
            #elseif DEBUG
            return debugTouchHint
            #else
            return .learned
            #endif
        }
        set {
            #if LONGROAD_FREE
            TouchHintStore.value = newValue
            #elseif DEBUG
            debugTouchHint = newValue
            #endif
        }
    }

    #if DEBUG
    /// DEBUG's, for the run only.
    @MainActor private static var debugTouchHint: SceneTouchHint = DebugLaunchScreen.showsTouchHint ? .new : .learned
    #endif
}

#if LONGROAD_FREE
/// The beta builds' record of the hint (25 December 2026; `SceneHome.touchHint`): one number (`SceneTouchHint.rawValue`) in this app's
/// user defaults (`LongroadTouchHint`), never in the App Group, a backup or a record; additive (absent reads as new). Delete All Data
/// makes it new again.
/// `tools/check-release-harness.sh` fails a Release build that contains the key.
///
/// It took the place of `LongroadNotebookOpens`, the count of the Notebook's openings (21 November to 25 December 2026), which ended
/// the line under the grabber ("Swipe up for the Notebook"). The line is gone, and a number an earlier build stored is never read.
@MainActor
enum TouchHintStore {
    static let key = "LongroadTouchHint"

    static var value: SceneTouchHint {
        get { SceneTouchHint(rawValue: UserDefaults.standard.integer(forKey: key)) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}
#endif
