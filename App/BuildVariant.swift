import Foundation

/// Which variant of the app this binary is (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md, section 3).
///
/// A compile-time variant, never a runtime or remote switch (guideline 2.5.19: no hidden or dormant features):
/// - **Public** (the Release configuration, the App Store build): Apple Watch is the only night-data source. No WHOOP page, form,
///   wording or network call; the WHOOP reader, authorizer and credential store are not constructed.
/// - **Internal** (the Internal configuration = Release + `LONGROAD_WHOOP`) and **Debug** (`DEBUG LONGROAD_WHOOP`): WHOOP as before.
///
/// `SWIFT_ACTIVE_COMPILATION_CONDITIONS` (project.yml) reaches only the App and Widget targets, so this is the one place that reads
/// `LONGROAD_WHOOP`. The composition root takes the result as a plain `Bool` (`AppEnvironment.production(whoopAvailable:)`) and hands
/// it to the models that need it; package code takes it as a parameter and stays testable.
///
/// Debug builds also accept the launch argument `-DVPublicBuild YES`, which forces the public behaviour so UI tests and the
/// screenshot tour can cover it. The literal is compiled into Debug only (`tools/check-release-harness.sh` looks for it in Release).
enum BuildVariant {

    /// WHOOP is part of this build. Read once per process.
    static let whoopAvailable: Bool = {
        #if LONGROAD_WHOOP
        return !forcesPublicBuild
        #else
        return false
        #endif
    }()

    /// DEBUG only: `-DVPublicBuild` among the launch arguments (with or without a value). Release builds always answer false.
    static var forcesPublicBuild: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-DVPublicBuild")
        #else
        false
        #endif
    }
}
