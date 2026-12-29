import Foundation

/// What the app does with Apple Health, by what the person said on the sample day's page (`HealthChoice`). Pure.
///
/// No means no: while the choice is `deferred`, a launch, a return to the app, an observer or the backfill neither shows Apple's sheet nor
/// reads anything. Three things end it: "Use my data", wherever it stands (`AppEnvironment.startUsingHealth()`), an imported history, and
/// a build that has no sample day to look at (`choice(withoutSampleDay:)`).
///
/// And no answer is not a yes (25 December 2026): before the first screen is answered nothing is read either (`admitsReading`), not by an
/// unlock and not by what iOS still allows from before "Delete all data".
public enum HealthConsent {

    /// Whether Health may be asked for. No record admits it: that is what every version did.
    public static func admitsHealth(choice: HealthChoice?) -> Bool {
        choice != .deferred
    }

    /// Whether Health may be read or observed now. Without a stored choice that takes onboarding's end, as in every version, or the
    /// request itself, made in this run (`hasAsked`: the button on the tour's Health page, which stores no choice).
    public static func admitsReading(choice: HealthChoice?, onboardingCompleted: Bool, hasAsked: Bool) -> Bool {
        switch choice {
        case .deferred?: false
        case .requested?: true
        case nil: onboardingCompleted || hasAsked
        }
    }

    /// Whether Health was requested, as the app's own screens say it (the Apple Health page in Settings and the tour's offer their button
    /// by it, the probe reads by it). `bySystem` is what iOS remembers, nil on a device without Health. Where nothing may be read
    /// (`admitsReading`) it was not, even with an answer iOS keeps from before "Delete all data": the button has to stand, because it is
    /// the way back in.
    public static func wasRequested(bySystem requested: Bool?, admitsReading: Bool) -> Bool? {
        guard let requested else { return nil }
        return requested && admitsReading
    }

    /// What the notification choice becomes with either button. Neither asks for notifications, and the start-up work must not ask in
    /// their place (`NotificationConsent.requestsAtStartup`), so "not now" is recorded where nothing is; the first focus session offers
    /// them. A choice already made stays.
    public static func notificationChoice(keeping choice: NotificationChoice?) -> NotificationChoice {
        choice ?? .deferred
    }

    /// The sample day is not on Home any more, and nobody has tapped "Use my data": a backup was imported, so Home shows the person's own
    /// history; or this is DEBUG's classic Home, which has no sample (until 28 December 2026 the App Store build's, D-UI-34). There is
    /// nothing left to look around on, and Health is asked for as at any launch.
    public static func choice(withoutSampleDay choice: HealthChoice?) -> HealthChoice? {
        choice == .deferred ? nil : choice
    }
}
