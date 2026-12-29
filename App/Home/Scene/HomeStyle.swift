import AppPresentation
import SwiftUI

/// Which Home the app draws: the scene Home (the picture over the whole screen with the verdict on it, product v3, 13 November 2026;
/// `HomeScenePage`) or the classic one (`HomePage`).
///
/// - **Every build a person gets (Release, Beta and Internal) draws the scene Home** (Release since 28 December 2026, D-UI-34; the other
///   two since 13 November 2026). There is no switch since UI plan lane 3 part 2 (U-1 step 2, 23 November 2026): the scene Home draws
///   every state itself (`SceneHomeSketch`; before the first picture a sample day, `SceneHomePageKind`), so Settings' "Home" row and its
///   stored choice are gone. A value an earlier Beta stored under `LongroadHomeStyle` is never read again.
/// - **DEBUG** reads `-DVHome scene|classic` instead (`DebugLaunchScreen.homeStyleIsScene`), classic by default for now: the UI suite
///   was written on the classic Home, runs on Roger's Mac alone and has to stay comparable. Turning it to the scene Home and removing the
///   classic one is U-1 step 3 (docs/handoffs/2026-11-24-ui-plan.md), with a Mac round.
enum SceneHome {

    /// The scene Home is chosen: in DEBUG `-DVHome scene`, in every other build always.
    @MainActor
    static var isChosen: Bool {
        #if DEBUG
        return DebugLaunchScreen.homeStyleIsScene
        #else
        return true
        #endif
    }

    /// Whether the line that says the picture can be touched still stands (`SceneTouchHint`; D-UI-25, 25 December 2026): the person's
    /// own Home and the sample day read and write the same one. It is kept in this app's user defaults (`TouchHintStore`). DEBUG keeps
    /// it for the run only and starts with it learned, so that the UI tests and the screenshots draw Home as it stays; `-DVTouchHint YES`
    /// starts with it new.
    @MainActor
    static var touchHint: SceneTouchHint {
        get {
            #if DEBUG
            return debugTouchHint
            #else
            return TouchHintStore.value
            #endif
        }
        set {
            #if DEBUG
            debugTouchHint = newValue
            #else
            TouchHintStore.value = newValue
            #endif
        }
    }

    #if DEBUG
    /// DEBUG's, for the run only.
    @MainActor private static var debugTouchHint: SceneTouchHint = DebugLaunchScreen.showsTouchHint ? .new : .learned
    #endif
}

/// The record of the hint (25 December 2026; `SceneHome.touchHint`): one number (`SceneTouchHint.rawValue`) in this app's user defaults
/// (`LongroadTouchHint`), never in the App Group, a backup or a record; additive (absent reads as new). Delete All Data makes it new
/// again.
///
/// It took the place of `LongroadNotebookOpens`, the count of the Notebook's openings (21 November to 25 December 2026), which ended
/// the line under the grabber while that said "Swipe up for the Notebook". A number an earlier build stored is never read.
@MainActor
enum TouchHintStore {
    static let key = "LongroadTouchHint"

    static var value: SceneTouchHint {
        get { SceneTouchHint(rawValue: UserDefaults.standard.integer(forKey: key)) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}
