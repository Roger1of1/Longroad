import SwiftUI

/// Whether Home's figure is drawn from drawn frames where the child's bank has them (D-UI-21's prototype, 16 November 2026: the
/// child sitting down on the ground, resting and rising, as AI key drawings instead of the rig's parts; SceneRendering's
/// `sceneFigureFrames`). Both Homes' pictures put it in the environment (`HomePicture`, `SceneHomePicture`).
///
/// - **Release (the public build) never draws it** and holds none of the switch: the setting and its row exist only where the
///   build variant flag for the purchase-free builds is set (the Beta and Internal configurations, the ones Roger tests through
///   TestFlight), where it is on by default and Settings has a "Drawn figure (beta)" row to turn it off. The pattern is the scene
///   Home's (`SceneHome`, `HomeStyle.swift`): `tools/check-release-harness.sh` looks for the setting's names in Release, and
///   `BuildVariantGuardTests` holds every use of them to this file's flagged blocks.
/// - **DEBUG** reads `-DVFigureFrames on` instead (`DebugLaunchScreen.figureFramesOn`), off by default, so every existing UI test
///   and screenshot draws what it always did.
enum FigureFrames {

    /// The drawn figure is on.
    @MainActor
    static var isOn: Bool {
        #if DEBUG
        return DebugLaunchScreen.figureFramesOn
        #else
        return betaChoice
        #endif
    }

    /// The beta builds' choice; the public build has none.
    @MainActor
    private static var betaChoice: Bool {
        #if LONGROAD_FREE
        return FigureFramesSetting.shared.isOn
        #else
        return false
        #endif
    }

    /// Settings' "Drawn figure (beta)" row in a beta build; nothing in any other build.
    @MainActor @ViewBuilder
    static var settingsRow: some View {
        #if LONGROAD_FREE
        FigureFramesRow()
        #else
        EmptyView()
        #endif
    }
}

#if LONGROAD_FREE
/// The beta builds' drawn figure (16 November 2026): on (the default) or off. Stored in this app's user defaults
/// (`LongroadFigureFrames`), never in the App Group, a backup or a record; the widgets never draw it. Observable, so Home and the
/// Settings row follow a change at once.
@Observable @MainActor
final class FigureFramesSetting {
    /// The user-defaults key. `tools/check-release-harness.sh` fails a Release build that contains it.
    static let key = "LongroadFigureFrames"

    static let shared = FigureFramesSetting()

    private var stored: Bool

    /// On or off; a change is written to the user defaults at once.
    var isOn: Bool {
        get { stored }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.key)
            stored = newValue
        }
    }

    private init() {
        stored = UserDefaults.standard.object(forKey: Self.key) as? Bool ?? true
    }
}

/// "Drawn figure (beta)": a tick box.
struct FigureFramesRow: View {
    @State private var setting: FigureFramesSetting = .shared

    var body: some View {
        TickBoxRow(title: Text("settings.figureFrames.title"), isOn: $setting.isOn)
    }
}
#endif
