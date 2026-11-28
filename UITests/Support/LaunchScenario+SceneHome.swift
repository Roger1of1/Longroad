import Foundation

/// The scene Home in a Debug build (product v3, 13 November 2026): the DEBUG-only launch argument `-DVHome scene` draws the picture over
/// the whole screen with its notes on it (`HomeScenePage`) wherever Home is not locked, its first run included (23 November 2026).
/// Without it Debug keeps the classic Home, so every other test and screenshot is unchanged.
extension LaunchScenario {

    /// The launch arguments that choose the scene Home (`DebugLaunchScreen.homeStyleIsScene` in the app).
    static let sceneHomeArguments = ["-DVHome", "scene"]

    /// What the scene Home's tests and stops wait for, there once the readouts are read: the Recovery note (on the picture or as a
    /// row of the notes' list; every sample day the tests use has one). Until 28 November 2026 they waited for the why line under
    /// the verdict (`Scene.summary`), which Roger removed (the UI text audit's L1): the notes say it.
    static let sceneReadoutsAnchor = AccessibilityID.Scene.annotation("slope")

    /// This scenario with the scene Home.
    func sceneHome() -> LaunchScenario {
        var scenario = self
        scenario.extraArguments += Self.sceneHomeArguments
        return scenario
    }
}
