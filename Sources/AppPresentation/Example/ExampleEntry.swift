import Foundation

/// Where "See an example" is offered (`ExampleHome`; Roger, 31 October 2026). Pure.
///
/// - **Onboarding:** on the night-data page's Apple Watch path, the page every public install passes (the App Store build has no
///   other path), in its footer, so it is on screen without scrolling.
/// - **Home:** until Home has its first settled picture, on the verdict's card under the first-run sentence ("Getting your
///   history", "The first hillside comes tomorrow morning") or whatever the verdict says meanwhile (a setup prompt, a notice);
///   on a locked Home that never had a picture (the trial skipped during onboarding), under the lock card. Not while the
///   entitlement is pending (Home shows the picture alone then) and not during a focus session: the example is the answer to
///   "there is nothing of mine to see yet", and it goes once there is.
public enum ExampleEntry {

    /// Where the example was opened from: the way back is named after it ("Back to my data" from Home, "Close example" from
    /// onboarding, where there is no data yet).
    public enum Origin: Sendable, Equatable {
        case onboarding
        case home
    }

    /// Whether Home offers the example now. `access` is Home's (`HomeLayout.Access`), `hasSettledSnapshot` the scene model's
    /// (`SceneScreenModel.hasSettledSnapshot`), `stage` the focus session's (`HomeLayout.SessionStage`).
    public static func offersOnHome(access: HomeLayout.Access, hasSettledSnapshot: Bool, stage: HomeLayout.SessionStage) -> Bool {
        access != .pendingEntitlement && !hasSettledSnapshot && stage == .idle
    }
}
