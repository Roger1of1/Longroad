import Foundation

/// Which variant of the app this binary is (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md, section 3).
///
/// A compile-time variant, never a runtime or remote switch (guideline 2.5.19: no hidden or dormant features):
/// - **Public** (the Release configuration, the App Store build): Apple Watch is the only night-data source. No WHOOP page, form,
///   wording or network call; the WHOOP reader, authorizer and credential store are not constructed. The 14-day trial and the
///   one-time unlock are in, as App Review tests them.
/// - **Beta** (the Beta configuration = Release + `LONGROAD_FREE`; decision of 27 October 2026): the public build without any purchase,
///   for TestFlight. Unlocked for good: no trial clock, lock, paywall, price or restore; the StoreKit purchase store is not constructed.
/// - **Internal** (the Internal configuration = Beta + `LONGROAD_WHOOP` + `LONGROAD_MOTION_TEST`): Roger's build, with WHOOP as before
///   and the testers' tools.
/// - **Debug** (`DEBUG LONGROAD_WHOOP`): WHOOP and the purchase, so the WHOOP and paywall UI tests keep running.
///
/// **The purchase is the whole difference between Public and Beta** (Roger, 28 December 2026: "测试版总是要放到正式版上的，这是不用商量的";
/// D-UI-34). `LONGROAD_FREE` says that one thing, so it is read here, in the widget's `WidgetStoreAccess`, and nowhere else: what the
/// testers get the App Store gets (`BuildVariantGuardTests`). What is not ready for the App Store is not ready for the Beta either: it
/// stays on its branch.
///
/// `SWIFT_ACTIVE_COMPILATION_CONDITIONS` (project.yml) reaches only the App and Widget targets, so this is the one place in the App
/// that reads `LONGROAD_WHOOP` and `LONGROAD_FREE`. The composition root takes the results as plain `Bool`s
/// (`AppEnvironment.production(whoopAvailable:purchasesAvailable:)`) and hands them to the models that need them; package code takes
/// them as parameters and stays testable.
///
/// Debug builds also accept the launch arguments `-DVPublicBuild YES` (the public behaviour: no WHOOP) and `-DVFreeBuild YES` (no
/// purchase), so UI tests and the screenshot tour can cover both; together they compose the Beta build. The literals are compiled into
/// Debug only (`tools/check-release-harness.sh` looks for them in Release).
enum BuildVariant {

    /// WHOOP is part of this build. Read once per process.
    static let whoopAvailable: Bool = {
        #if LONGROAD_WHOOP
        return !forcesPublicBuild
        #else
        return false
        #endif
    }()

    /// The App Store purchase (the free trial and the one-time unlock) is part of this build. Read once per process.
    static let purchasesAvailable: Bool = {
        #if LONGROAD_FREE
        return false
        #else
        return !forcesFreeBuild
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

    /// DEBUG only: `-DVFreeBuild` among the launch arguments (with or without a value). Release builds always answer false. It reaches
    /// the app process only: a Debug widget keeps reading the App Group's access cache.
    static var forcesFreeBuild: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-DVFreeBuild")
        #else
        false
        #endif
    }
}
