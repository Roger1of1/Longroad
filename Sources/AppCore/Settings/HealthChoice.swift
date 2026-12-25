import Foundation

/// What the person said about Apple Health on the sample day's page, the first screen of the builds that draw the scene Home (D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, 3.1). Stored in `AppPreferences.healthChoice`; nil = no record: everyone who began
/// with an earlier version, and the builds whose first run is the tour.
public enum HealthChoice: String, Sendable, Equatable, Codable {
    /// "Use my data": Health has been asked for.
    case requested
    /// "Look around first": nothing asks for Health, reads it or waits for it until "Use my data".
    case deferred
}
