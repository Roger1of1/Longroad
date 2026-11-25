import Foundation

/// The scene Home in a Debug build (product v3, 13 November 2026): the DEBUG-only launch argument `-DVHome scene` draws the picture over
/// the whole screen with its notes on it (`HomeScenePage`) wherever Home is not locked, its first run included (23 November 2026).
/// Without it Debug keeps the classic Home, so every other test and screenshot is unchanged.
extension LaunchScenario {

    /// The launch arguments that choose the scene Home (`DebugLaunchScreen.homeStyleIsScene` in the app).
    static let sceneHomeArguments = ["-DVHome", "scene"]

    /// This scenario with the scene Home.
    func sceneHome() -> LaunchScenario {
        var scenario = self
        scenario.extraArguments += Self.sceneHomeArguments
        return scenario
    }
}
