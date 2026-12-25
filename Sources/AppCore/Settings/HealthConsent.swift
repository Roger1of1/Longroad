import Foundation

/// What the app does with Apple Health, by what the person said on the sample day's page (`HealthChoice`). Pure.
///
/// No means no: while the choice is `deferred`, a launch, a return to the app, an observer or the backfill neither shows Apple's sheet nor
/// reads anything. Two things end it: "Use my data", wherever it stands (`AppEnvironment.startUsingHealth()`), and an imported history
/// (`choice(afterImport:)`).
public enum HealthConsent {

    /// Whether Health may be asked for, read or observed, and the history read. No record admits it: that is what every version did.
    public static func admitsHealth(choice: HealthChoice?) -> Bool {
        choice != .deferred
    }

    /// Whether Health was requested, as the app's own screens say it (the Apple Health page in Settings offers its button by it, the probe
    /// reads by it). `bySystem` is what iOS remembers, nil on a device without Health. Put off reads as not requested even where iOS has
    /// an answer from before "Delete all data": the button has to stand, because it is the way back in.
    public static func wasRequested(bySystem requested: Bool?, choice: HealthChoice?) -> Bool? {
        guard let requested else { return nil }
        return requested && admitsHealth(choice: choice)
    }

    /// What the notification choice becomes with either button. Neither asks for notifications, and the start-up work must not ask in
    /// their place (`NotificationConsent.requestsAtStartup`), so "not now" is recorded where nothing is; the first focus session offers
    /// them. A choice already made stays.
    public static func notificationChoice(keeping choice: NotificationChoice?) -> NotificationChoice {
        choice ?? .deferred
    }

    /// A backup has been imported: Home now shows the person's own history, so looking around has ended, and Health is asked for as at
    /// any launch.
    public static func choice(afterImport choice: HealthChoice?) -> HealthChoice? {
        choice == .deferred ? nil : choice
    }
}
