import Foundation

/// How the Home Screen widget in which he lives renews its timelines (23 November 2026; Roger, TestFlight 2062.2 on an iPhone 17 Pro: "过几天
/// widget会变黑要点进去再出来才能继续", after a few days the widget turned black until the app was opened). It rode the painted widget's timeline
/// then, which waits for the app wherever it shows a placeholder, so an entry the system could no longer draw stayed black until the
/// app reloaded it; and one entry could stay for days, its timers counting on from its day.
///
/// It never depends on the app now: it asks for its next timeline within `renewal` (a placeholder within `placeholderRetry`), and an entry
/// stands at every start of a UTC day for `anchorDays` past its last one, so no timer counts much past a day even when the system is late to
/// ask. Pure arithmetic; `DrawnFigureLife` applies it. The Lock Screen's painted widget keeps its own policy (`SceneWidgetPlanner`).
///
/// **No entry stands still, the first one neither** (30 December 2026). From 23 November on a widget that had not moved lately began with a still
/// picture, eight seconds of it and later one, and moved with the entry after it. That needs the system to put up the next entry when it is due,
/// and Roger's phone did not: with 2171.2 he stood there for a long time before he moved, with 2905.2 he never did, while 2062.2, whose first
/// entry moved, began within seconds. The still was to cover a black start, and the placeholder has been a finished picture since 26 November.
public enum DrawnFigureTimeline {
    /// The longest a timeline lasts before the next one is asked for (plan 4.3). Most end sooner, when the parts of his day in them are over:
    /// without a touch 24 to 38 a day (simulated, 29 December 2026, `DrawnFigureLife.Room`), and those of the touches and of the app come on
    /// top, in WidgetKit's budget of about 40 to 70. Where that is spent the system is late, and his day goes on without it
    /// (`DrawnFigureNews`).
    public static let renewal: TimeInterval = 2 * 3_600
    /// How soon a placeholder (no snapshot yet, the store not readable yet, the snapshot expired) asks again: the app may have written a
    /// snapshot meanwhile without the reload reaching this widget (the reload budget, a restart before the first unlock).
    public static let placeholderRetry: TimeInterval = 3_600
    /// The least time before the next timeline (a date asked for in the past or this instant would loop).
    public static let minimumWait: TimeInterval = 60
    /// How many UTC days past its last entry a timeline carries an entry at each day's start (`anchorDates(for:)`).
    public static let anchorDays = 2
    /// Seconds in a day.
    static let day: TimeInterval = 86_400

    /// When a timeline made at `now` asks for the next one: when his parts end (`ends`) or when the store asks (`policy`), never later than
    /// `renewal` from now (`placeholderRetry` while a placeholder shows), never never, and never sooner than `minimumWait`.
    public static func reloadDate(_ policy: SceneWidgetTimeline.ReloadPolicy, ends: Date, placeholder: Bool, now: Date) -> Date {
        var date: Date = min(ends, now.addingTimeInterval(placeholder ? placeholderRetry : renewal))
        if case .after(let asked) = policy { date = min(date, asked) }
        return max(date, now.addingTimeInterval(minimumWait))
    }

    /// The start of each UTC day (where the timers' reference turns over, `DrawnFigureMinute.reference(for:)`) after `first` and no later than
    /// `anchorDays` days after `last`: where a timeline adds an entry with what he does then, so that no timer counts past a day and a minute.
    public static func anchorDates(after first: Date, last: Date) -> [Date] {
        func number(_ date: Date) -> Int { Int((date.timeIntervalSince1970 / day).rounded(.down)) }
        guard first <= last else { return [] }
        return (number(first) + 1...number(last) + anchorDays).map { Date(timeIntervalSince1970: Double($0) * day) }
    }
}
