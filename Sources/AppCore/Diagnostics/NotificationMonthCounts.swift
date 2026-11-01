import Foundation

/// Notifications sent per local month and kind (research PR-3, 1 November 2026): how often the app actually alerts a person,
/// kept on the device and shown in the shareable diagnostics report, so TestFlight can check the replay's alert budget in real
/// use without anything leaving the phone. Built from the stored `notificationSent` events (`NotificationRecord`), so nothing
/// new is stored; a record counts in the local month of its delivery time. Only months and counts, no time, cycle or content.
public struct NotificationMonthCounts: Sendable, Equatable {
    /// Local month (`yyyy-MM`) → kind → notifications.
    public var months: [String: [NotificationKind: Int]]

    public init(months: [String: [NotificationKind: Int]] = [:]) {
        self.months = months
    }

    /// The counts of `records`, the latest `AppCoreConstants.Diagnostics.notificationMonths` local months that have any.
    public static func count(_ records: [NotificationRecord], calendar: Calendar) -> NotificationMonthCounts {
        var months: [String: [NotificationKind: Int]] = [:]
        for record in records {
            months[monthKey(for: record.deliverAt, calendar: calendar), default: [:]][record.kind, default: 0] += 1
        }
        let kept = Set(months.keys.sorted().suffix(AppCoreConstants.Diagnostics.notificationMonths))
        return NotificationMonthCounts(months: months.filter { kept.contains($0.key) })
    }

    /// Notifications of `kinds` over the kept months.
    public func total(_ kinds: Set<NotificationKind>) -> Int {
        months.values.reduce(0) { sum, counts in
            sum + counts.filter { kinds.contains($0.key) }.values.reduce(0, +)
        }
    }

    /// `yyyy-MM` of `date` in `calendar`.
    static func monthKey(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }
}
