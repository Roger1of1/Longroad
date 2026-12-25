import Foundation

/// The preferences Home reads (the figure family since the daily age's phase 2) (8 November 2026, UI review U15): body age switched off, its line hidden on Home, and
/// self-ratings (the walk break's rating on the session entry). The composition root keeps them as a value of its own beside
/// `AppPreferences`, set only when one of them changes, so that the rest of Settings (the walk-rhythm table's steppers, the
/// notification layers) can change without re-evaluating Home under the Settings sheet (`SettingsPort.homePreferences`).
public struct HomePreferences: Sendable, Equatable {
    public let bodyAgeOptOut: Bool
    public let hidesAgeLine: Bool
    public let selfRatingEnabled: Bool
    /// The person has been asked about notifications: a first focus session no longer offers its reminder (D-UI-25).
    public let notificationsRequested: Bool
    /// The figure's family, which Home's picture resolves the day's body in (the daily age's phase 2; `AppPreferences.figureFamily`).
    public let figureFamily: String
    /// Focus has been taught (`AppPreferences.focusIntroduced`): the session entry's first-use lines are gone.
    public let focusIntroduced: Bool
    /// "Look around first" (`HealthChoice.deferred`): the scene Home shows the sample day.
    public let isLookingAround: Bool

    public init(_ preferences: AppPreferences) {
        bodyAgeOptOut = preferences.bodyAgeOptOut
        hidesAgeLine = preferences.hidesAgeLine
        selfRatingEnabled = preferences.selfRatingEnabled
        notificationsRequested = preferences.notificationChoice == .requested
        figureFamily = preferences.figureFamily
        focusIntroduced = preferences.focusIntroduced
        isLookingAround = !HealthConsent.admitsHealth(choice: preferences.healthChoice)
    }
}
