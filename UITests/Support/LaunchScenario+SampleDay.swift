import Foundation

/// The sample day (D-UI-25, 25 December 2026): what a new person's first launch and first Home are in a build that draws the scene Home.
/// Its tests and stops run in the clothes of the build new people get (the Beta: no WHOOP, no purchase), where the first page's own
/// words and the outlook of the first day (`-DVFirstPicture`) apply; with WHOOP's nights the sample waits without an outlook.
extension LaunchScenario {

    /// The launch arguments of the Beta build with the scene Home.
    static let sampleHomeArguments = betaBuildArguments + sceneHomeArguments

    /// Counts what the app asked the system for, as an invisible element (`DebugLaunchScreen.marksRequests`, `AccessibilityID.Root.requests`).
    /// Not for the audits or the screenshots: it is not for VoiceOver.
    static let requestMarkArguments = ["-DVRequestMark", "YES"]

    /// Apple's sheet goes away without an answer the first time it is up, as when it is swiped down (`DebugLaunchScreen.dismissesHealthSheet`).
    static let dismissedSheetArguments = ["-DVHealthSheet", "dismissed"]

    /// Which sample day is drawn first (`DebugLaunchScreen.sampleDay`): `rested`, `usual` or `wornOut`, marked as if it had been touched.
    static func sampleDayArguments(_ day: String) -> [String] { ["-DVSampleDay", day] }

    /// This scenario in the Beta build with the scene Home.
    func sampleHome() -> LaunchScenario {
        betaBuild().sceneHome()
    }
}
