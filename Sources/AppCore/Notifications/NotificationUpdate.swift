import Foundation

/// A later red night of an acute cluster whose push has gone out (Roger, 1 November 2026, decision 12, F3: one push per red
/// cluster; spec 7.1 and 7.4). It is not pushed: when the person opens the cluster's notification, the landing card shows this
/// night's facts instead of the push's (`NotificationLandingResolver`), without the first push's health-professional line (F13).
/// The detail of a `notificationUpdated` event (`CanonicalJSON`), at most one per night and content (`NotificationCoordinator`).
public struct NotificationUpdate: Sendable, Equatable, Codable {
    /// The cluster's pushed notification (`NotificationRecord.id`), whose card this updates.
    public let notificationID: String
    /// The later red night: its cycle and row index (`DailyEngineOutput.dayIndex`).
    public let cycleID: String
    public let dayIndex: Int
    /// What the card says for that night.
    public let facts: NotificationFacts
    public let updatedAt: Date

    public init(notificationID: String, cycleID: String, dayIndex: Int, facts: NotificationFacts, updatedAt: Date) {
        self.notificationID = notificationID
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.facts = facts
        self.updatedAt = updatedAt
    }

    /// The same night and the same words: a later settlement of that night (provisional to final) that changes nothing is not
    /// logged again.
    func repeats(_ other: NotificationUpdate) -> Bool {
        notificationID == other.notificationID && cycleID == other.cycleID && dayIndex == other.dayIndex && facts == other.facts
    }
}
