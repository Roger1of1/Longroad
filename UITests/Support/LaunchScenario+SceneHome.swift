import Foundation

/// The scene Home in a Debug build (product v3, 13 November 2026): the DEBUG-only launch argument `-DVHome scene` draws the picture over
/// the whole screen (`HomeScenePage`) wherever Home is not locked, its first run included (23 November 2026).
/// Without it Debug keeps the classic Home, so every other test and screenshot is unchanged.
extension LaunchScenario {

    /// The launch arguments that choose the scene Home (`DebugLaunchScreen.homeStyleIsScene` in the app).
    static let sceneHomeArguments = ["-DVHome", "scene"]

    /// DEBUG's marks for the scene Home's tests (`DebugLaunchScreen.marksScene`): where the figure's frames reach, where the three
    /// parts of the picture open their pages at a touch, and where the Notebook's handle takes its own, as invisible elements
    /// (`AccessibilityID.Scene.figureReach`; `.skyPiece`, `.hill`, `.figure`; `.handleMark`). Not for the audits or the screenshots:
    /// the marks are not for VoiceOver.
    static let sceneMarksArguments = ["-DVSceneMarks", "YES"]

    /// The scene Home as on a new phone, with the line that says the picture can be touched (`DebugLaunchScreen.showsTouchHint`,
    /// 25 December 2026). Without it a test's Home starts with that line learned.
    static let touchHintArguments = ["-DVTouchHint", "YES"]

    /// Hands `link` to Home once it is read, as the system hands over a widget's (`DebugLaunchScreen.link`).
    static func linkArguments(_ link: String) -> [String] { ["-DVLink", link] }

    /// What the scene Home's tests and stops wait for: the quick note's mark at its foot (`AccessibilityID.Scene.checkInLink`), there only
    /// once a settled picture is in (`SceneHomeSketch.Plan.showsMarks`; every sample day the tests use has one), and not while a focus
    /// session's card stands in its place. Until 26 December 2026 they waited for the day's verdict, which an ordinary Home no longer says
    /// (D-UI-30). What a part of the picture opens is there once the readouts are read: a test that touches one waits for its mark
    /// (`sceneMarksArguments`; `HomeTouchTests`).
    static let sceneSettledAnchor = AccessibilityID.Scene.checkInLink

    /// This scenario with the scene Home.
    func sceneHome() -> LaunchScenario {
        var scenario = self
        scenario.extraArguments += Self.sceneHomeArguments
        return scenario
    }
}
