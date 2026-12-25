import Foundation

/// The scene Home in a Debug build (product v3, 13 November 2026): the DEBUG-only launch argument `-DVHome scene` draws the picture over
/// the whole screen with the verdict on it (`HomeScenePage`) wherever Home is not locked, its first run included (23 November 2026).
/// Without it Debug keeps the classic Home, so every other test and screenshot is unchanged.
extension LaunchScenario {

    /// The launch arguments that choose the scene Home (`DebugLaunchScreen.homeStyleIsScene` in the app).
    static let sceneHomeArguments = ["-DVHome", "scene"]

    /// DEBUG's marks for the scene Home's tests (`DebugLaunchScreen.marksScene`): where the figure's frames reach, where the three
    /// parts of the picture answer a touch, and where the Notebook's handle takes its own, as invisible elements
    /// (`AccessibilityID.Scene.figureReach`; `.skyPiece`, `.hill`, `.figure`; `.handleMark`). Not for the audits or the screenshots:
    /// the marks are not for VoiceOver.
    static let sceneMarksArguments = ["-DVSceneMarks", "YES"]

    /// The scene Home as on a new phone, with the line that says the picture can be touched (`DebugLaunchScreen.showsTouchHint`,
    /// 25 December 2026). Without it a test's Home starts with that line learned.
    static let touchHintArguments = ["-DVTouchHint", "YES"]

    /// What the scene Home's tests and stops wait for: the day's verdict (`AccessibilityID.Scene.dayVerdict`), there only once a
    /// settled picture is in (every sample day the tests use has one), never on the first run. Until 28 November 2026 they waited
    /// for the why line under the verdict (`Scene.summary`), which Roger removed (the UI text audit's L1), then until 1 December
    /// 2026 for the Recovery note, there once the readouts were read; the notes left the scene Home that day (D-UI-23). Since
    /// 25 December 2026 (D-UI-25) the key row's cells are there once the readouts are read (`AccessibilityID.Scene.keyCell`): a test
    /// that touches a part waits for them (`HomeAnswersTests`).
    static let sceneSettledAnchor = AccessibilityID.Scene.dayVerdict

    /// This scenario with the scene Home.
    func sceneHome() -> LaunchScenario {
        var scenario = self
        scenario.extraArguments += Self.sceneHomeArguments
        return scenario
    }
}
