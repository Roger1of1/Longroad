import Foundation

/// When the widget first drew the current cycle's picture (WG-1, 1 November 2026): the start of the window in which that picture
/// is new (`SceneWidgetRelevance`). Every snapshot row carries the cycle of the settlement it was composed from, so the cycle
/// changes when the morning settlement's snapshot arrives and stays the same through the day's later refreshes; a reload during
/// the window therefore keeps the window instead of opening a new one.
///
/// Kept in the App Group (`WidgetCoreConstants.Defaults.freshPictureKey`) by the timeline provider in the widget process; the
/// main app neither reads nor writes it. A widget that has never drawn a cycle before (first placement, a fresh install, after
/// Delete All Data) records the cycle without a window: placing the widget is not news about the day.
public enum FreshPictureMark {

    struct Mark: Codable, Equatable {
        let cycleID: String
        let since: Date?
    }

    /// The window's start for `cycleID`'s picture, recording `now` when the cycle is new to the widget; nil when there is no window
    /// (see the type). A mark that does not decode counts as none.
    public static func since(cycleID: String, now: Date, in defaults: UserDefaults) -> Date? {
        let key = WidgetCoreConstants.Defaults.freshPictureKey
        let stored = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Mark.self, from: $0) }
        if let stored, stored.cycleID == cycleID {
            return stored.since
        }
        let since: Date? = stored == nil ? nil : now
        if let data = try? JSONEncoder().encode(Mark(cycleID: cycleID, since: since)) {
            defaults.set(data, forKey: key)
        }
        return since
    }

    /// The window that starts at `since`.
    public static func window(since: Date) -> DateInterval {
        DateInterval(start: since, duration: WidgetCoreConstants.Relevance.freshPictureWindow)
    }
}
