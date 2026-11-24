import SwiftUI

/// Which Home the app draws: the scene Home (the picture over the whole screen with its notes on it, product v3, 13 November 2026;
/// `HomeScenePage`) or the classic one (`HomePage`).
///
/// - **Release (the public build) always draws the classic Home** and holds none of the switch: the setting and its row exist only
///   where the build variant flag for the purchase-free builds is set (the Beta and Internal configurations), where the scene
///   Home is the default and Settings has a "Home" row to turn the classic one back on. `tools/check-release-harness.sh` looks for
///   the setting's name in Release, and `BuildVariantGuardTests` holds every use of it to this file's flagged blocks.
/// - **DEBUG** reads `-DVHome scene|classic` instead (`DebugLaunchScreen.homeStyleIsScene`), classic by default, so every existing
///   UI test and screenshot draws what it always did.
enum SceneHome {

    /// The scene Home is chosen.
    @MainActor
    static var isChosen: Bool {
        #if DEBUG
        return DebugLaunchScreen.homeStyleIsScene
        #else
        return betaChoice
        #endif
    }

    /// The beta builds' choice; the public build has none.
    @MainActor
    private static var betaChoice: Bool {
        #if LONGROAD_FREE
        return HomeStyleSetting.shared.style == .picture
        #else
        return false
        #endif
    }

    /// Settings' "Home" row in a beta build; nothing in any other build.
    @MainActor @ViewBuilder
    static var settingsRow: some View {
        #if LONGROAD_FREE
        HomeStyleRow()
        #else
        EmptyView()
        #endif
    }

    /// How often the Notebook has been opened, by any route (21 November 2026): the scene Home's Notebook handle shows its line
    /// ("Swipe up for the Notebook") until this reaches `SceneNotebookHandle.opensBeforeQuiet`. The beta builds keep it in this
    /// app's user defaults (`NotebookOpensCount`, beside the home style); DEBUG counts for the run only, so every UI test starts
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

#if LONGROAD_FREE
/// The beta builds' home style (13 November 2026): the picture (the default) or the classic page. Stored in this app's user defaults
/// (`LongroadHomeStyle`), never in the App Group, a backup or a record. Observable, so Home and the Settings row follow a change at
/// once.
@Observable @MainActor
final class HomeStyleSetting {
    enum Style: String {
        case picture = "scene"
        case classic
    }

    /// The user-defaults key. `tools/check-release-harness.sh` fails a Release build that contains it.
    static let key = "LongroadHomeStyle"

    static let shared = HomeStyleSetting()

    private(set) var style: Style

    private init() {
        style = UserDefaults.standard.string(forKey: Self.key).flatMap(Style.init(rawValue:)) ?? .picture
    }

    func choose(_ style: Style) {
        UserDefaults.standard.set(style.rawValue, forKey: Self.key)
        self.style = style
    }
}

/// "Home (beta)": a tap switches between the picture and the classic page; the value shows the choice.
struct HomeStyleRow: View {
    var body: some View {
        let setting: HomeStyleSetting = HomeStyleSetting.shared
        let style: HomeStyleSetting.Style = setting.style
        RuledRow(
            title: Text("settings.homeStyle.title"), subtitle: Text("settings.homeStyle.footer"),
            action: { setting.choose(style == .picture ? .classic : .picture) }
        ) {
            Text(Self.valueKey(style))
                .notebookText(.secondary)
        }
        .accessibilityValue(Text(Self.valueKey(style)))
        .accessibilityHint(Text("settings.homeStyle.hint"))
        .accessibilityIdentifier(AccessibilityID.Settings.homeStyleRow)
    }

    static func valueKey(_ style: HomeStyleSetting.Style) -> LocalizedStringKey {
        switch style {
        case .picture: "settings.homeStyle.picture"
        case .classic: "settings.homeStyle.classic"
        }
    }
}
#endif
