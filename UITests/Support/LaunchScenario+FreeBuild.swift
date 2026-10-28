import Foundation

/// The purchase-free behaviour in a Debug build (decision of 27 October 2026): the DEBUG-only launch argument `-DVFreeBuild` makes the
/// app compose itself without the App Store purchase (no trial, lock, paywall, price or restore). Together with `-DVPublicBuild` it
/// composes the Beta configuration (Release + `LONGROAD_FREE`); alone, the Internal one (WHOOP, no purchase). Without it, Debug keeps
/// the purchase and the paywall tests run as before.
extension LaunchScenario {

    /// The launch arguments that force the purchase-free behaviour (`BuildVariant.forcesFreeBuild` in the app).
    static let freeBuildArguments = ["-DVFreeBuild", "YES"]

    /// The Beta build: public (no WHOOP) and purchase-free.
    static let betaBuildArguments = publicBuildArguments + freeBuildArguments

    /// This scenario without the purchase (the Internal build when WHOOP stays on).
    func freeBuild() -> LaunchScenario {
        var scenario = self
        scenario.extraArguments += Self.freeBuildArguments
        return scenario
    }

    /// This scenario as the Beta build.
    func betaBuild() -> LaunchScenario {
        publicBuild().freeBuild()
    }
}
