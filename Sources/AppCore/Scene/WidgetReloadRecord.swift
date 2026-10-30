import Foundation
import SceneEngine

/// The snapshot the widget was last reloaded with (30 October 2026, `docs/research/2026-10-30-update-latency.md`), kept in the App
/// Group (`AppCoreConstants.Reload.lastReloadDefaultsKey`) so that it outlives the process. `SceneService` compares a posture or
/// position refresh with it and reloads only when the widget would draw something else (`changes(to:at:calendar:)`), so a refresh
/// that changes nothing visible spends no reload. A missing or unreadable record counts as changed (the next reload writes one).
/// Device-local: not in backups (`AppStateBackup`); "Delete All Data" clears it with the App Group.
struct WidgetReloadRecord: Sendable {
    private let defaults: SharedDefaults

    init(defaults: SharedDefaults) {
        self.defaults = defaults
    }

    /// The snapshot of the last reload; nil when none was recorded or it does not decode.
    func load() -> SceneSnapshot? {
        guard let data = defaults.data(forKey: AppCoreConstants.Reload.lastReloadDefaultsKey) else { return nil }
        return try? SceneSnapshotCodec.decode(data)
    }

    /// Records `snapshot` as the one the widget reads after the reload just sent (the latest row written).
    func save(_ snapshot: SceneSnapshot) {
        guard let data = try? SceneSnapshotCodec.encode(snapshot) else { return }
        defaults.set(data, forKey: AppCoreConstants.Reload.lastReloadDefaultsKey)
    }

    /// Whether the widget would draw `snapshot` differently from the last reload's from `now` to the end of its timeline. Changed
    /// when there is no record, or when the record's timeline has ended (`widgetHorizon(after:calendar:)` of its generation time:
    /// the widget shows the stale placeholder now); otherwise the two expansions are compared (`SceneTimelineComparison`, position
    /// moves below `AppCoreConstants.Reload.visiblePositionChange` do not count).
    func changes(to snapshot: SceneSnapshot, at now: Date, calendar: Calendar) -> Bool {
        guard let last = load() else { return true }
        guard now < Self.widgetHorizon(after: last.generatedAt, calendar: calendar) else { return true }
        return !SceneTimelineComparison.drawsSame(
            last, snapshot, from: now, until: Self.widgetHorizon(after: snapshot.generatedAt, calendar: calendar),
            positionTolerance: AppCoreConstants.Reload.visiblePositionChange
        )
    }

    /// The end of the widget's timeline for a snapshot generated at `date`: the first local `widgetHorizonHour` strictly after it
    /// (the same rule as `WidgetCore.SceneWidgetPlanner.horizon(after:calendar:)`).
    static func widgetHorizon(after date: Date, calendar: Calendar) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: AppCoreConstants.Reload.widgetHorizonHour, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(86_400)
    }
}
