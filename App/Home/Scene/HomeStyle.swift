import SwiftUI

/// Which Home the app draws: the scene Home (the picture over the whole screen with the verdict on it, product v3, 13 November 2026;
/// `HomeScenePage`) or the classic one (`HomePage`).
///
/// - **The purchase-free builds (Beta and Internal, `LONGROAD_FREE`) draw the scene Home.** Since UI plan lane 3 part 2 (U-1 step 2,
///   23 November 2026) there is no switch: the scene Home draws its own first run, morning without a sleep record and pending
///   seconds, so Settings' "Home" row and its stored choice are gone. A value an earlier Beta stored under `LongroadHomeStyle` is
///   never read again.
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

    /// How often the Notebook has been opened, by any route (21 November 2026): the scene Home's Notebook handle shows its line
    /// ("Swipe up for the Notebook") until this reaches `SceneNotebookHandle.opensBeforeQuiet`. The beta builds keep it in this
    /// app's user defaults (`NotebookOpensCount`); DEBUG counts for the run only, so every UI test starts
    /// at none; the public build, which never draws the scene Home, keeps nothing.
    @MainActor
    static var notebookOpens: Int {
        #if LONGROAD_FREE
        return NotebookOpensCount.value
        #elseif DEBUG
        return debugNotebookOpens
        #else
        return 0
        #endif
    }

    /// The Notebook has opened (`SceneScreenContent`, whatever opened it).
    @MainActor
    static func notebookOpened() {
        #if LONGROAD_FREE
        NotebookOpensCount.increment()
        #elseif DEBUG
        debugNotebookOpens += 1
        #endif
    }

    #if DEBUG
    /// DEBUG's count, for the run only.
    @MainActor private static var debugNotebookOpens = 0
    #endif
}

#if LONGROAD_FREE
/// The beta builds' count of the Notebook's openings (21 November 2026; `SceneHome.notebookOpens`): a number in this app's user
/// defaults (`LongroadNotebookOpens`), never in the App Group, a backup or a record; additive (absent reads as none). Counting stops
/// at a small cap: only "fewer than three" matters. `tools/check-release-harness.sh` fails a Release build that contains the key.
@MainActor
enum NotebookOpensCount {
    static let key = "LongroadNotebookOpens"
    /// Counting stops here.
    static let cap = 99

    static var value: Int {
        max(UserDefaults.standard.integer(forKey: key), 0)
    }

    static func increment() {
        let next: Int = min(value + 1, cap)
        UserDefaults.standard.set(next, forKey: key)
    }
}
#endif
