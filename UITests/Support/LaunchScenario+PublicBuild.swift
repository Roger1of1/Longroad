import Foundation

/// The public build's behaviour in a Debug build (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md):
/// the DEBUG-only launch argument `-DVPublicBuild` makes the app compose itself as the App Store build (no WHOOP anywhere), so the UI
/// tests and the screenshot tour can cover it. Without it, Debug keeps WHOOP and the existing WHOOP tests run as before.
extension LaunchScenario {

    /// The launch arguments that force the public behaviour (`BuildVariant.forcesPublicBuild` in the app).
    static let publicBuildArguments = ["-DVPublicBuild", "YES"]

    /// This scenario with the public behaviour.
    func publicBuild() -> LaunchScenario {
        var scenario = self
        scenario.extraArguments += Self.publicBuildArguments
        return scenario
    }
}
