import Foundation
import Ingestion
import os

/// HealthKit observer deliveries per type and local day (research BG-1, 1 November 2026): how often each type wakes the app,
/// the energy side of background delivery (`HealthKitBackgroundDelivery`). The composition root counts each delivery as it
/// arrives (`AppEnvironment.healthObserverFired`); the diagnostics report sums them per type (`perType`).
///
/// App Group UserDefaults (`AppCoreConstants.Diagnostics.observerDeliveriesKey`, JSON), the local days of the latest
/// `AppCoreConstants.Diagnostics.observerDeliveryDays` days only: a few dozen small numbers. Device-local, not in the encrypted
/// backup; Delete All Data clears it with the whole domain. Only type identifiers and counts, no sample and no time of day.
public struct ObserverDeliveryCounts: Sendable, Equatable, Codable {
    /// Local day (`yyyy-MM-dd`) → type identifier (`sleepAnalysis`, `stepCount`…) → deliveries.
    public var days: [String: [String: Int]]

    public init(days: [String: [String: Int]] = [:]) {
        self.days = days
    }

    /// One type over the kept days.
    public struct TypeSummary: Sendable, Equatable {
        public var type: String
        /// Days with at least one delivery.
        public var days: Int
        public var deliveries: Int
        public var mostInADay: Int
    }

    /// Per type over the kept days, ordered by type.
    public var perType: [TypeSummary] {
        var summaries: [String: TypeSummary] = [:]
        for counts in days.values {
            for (type, count) in counts where count > 0 {
                var summary = summaries[type] ?? TypeSummary(type: type, days: 0, deliveries: 0, mostInADay: 0)
                summary.days += 1
                summary.deliveries += count
                summary.mostInADay = max(summary.mostInADay, count)
                summaries[type] = summary
            }
        }
        return summaries.keys.sorted().compactMap { summaries[$0] }
    }

    /// 读；没有或解不开为空。
    public static func load(from defaults: SharedDefaults) -> ObserverDeliveryCounts {
        guard let data = defaults.data(forKey: AppCoreConstants.Diagnostics.observerDeliveriesKey),
              let counts = try? JSONDecoder().decode(ObserverDeliveryCounts.self, from: data) else { return ObserverDeliveryCounts() }
        return counts
    }

    /// A delivery for `identifier` arrived at `date`: counted on its local day.
    public static func record(_ identifier: String, in defaults: SharedDefaults, at date: Date, calendar: Calendar) {
        lock.withLockUnchecked {
            var counts = load(from: defaults)
            counts.add(identifier, at: date, calendar: calendar)
            guard let data = try? JSONEncoder().encode(counts) else { return }
            defaults.set(data, forKey: AppCoreConstants.Diagnostics.observerDeliveriesKey)
        }
    }

    /// Counts one delivery on `date`'s local day and keeps the window: the days from `observerDeliveryDays − 1` days before it
    /// on, at most that many (the latest, should the clock have moved back).
    mutating func add(_ identifier: String, at date: Date, calendar: Calendar) {
        let window = AppCoreConstants.Diagnostics.observerDeliveryDays
        days[WhoopRequestBudget.dayKey(for: date, calendar: calendar), default: [:]][identifier, default: 0] += 1
        if let first = calendar.date(byAdding: .day, value: -(window - 1), to: calendar.startOfDay(for: date)) {
            let firstDay = WhoopRequestBudget.dayKey(for: first, calendar: calendar)
            days = days.filter { $0.key >= firstDay }
        }
        if days.count > window {
            let kept = Set(days.keys.sorted().suffix(window))
            days = days.filter { kept.contains($0.key) }
        }
    }

    /// Serializes the read-modify-write cycles within the process.
    private static let lock = OSAllocatedUnfairLock()
}
