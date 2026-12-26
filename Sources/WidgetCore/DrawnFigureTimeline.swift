import Foundation

/// How the Home Screen widget in which he lives renews its timelines (23 November 2026; Roger, TestFlight 2062.2 on an iPhone 17 Pro: "过几天
/// widget会变黑要点进去再出来才能继续", after a few days the widget turned black until the app was opened). It rode the painted widget's timeline
/// then, which waits for the app wherever it shows a placeholder, so an entry the system could no longer draw stayed black until the
/// app reloaded it; and one entry could stay for days, its timers counting on from its day.
///
/// It never depends on the app now: it asks for its next timeline within `renewal` (a placeholder within `placeholderRetry`), and an entry
/// stands at every start of a UTC day for `anchorDays` past its last one, so no timer counts much past a day even when the system is late to
/// ask. A timeline the widget has not drawn moving lately starts with one still second (`warmUp`). Pure arithmetic; `DrawnFigureLife` applies
/// it. The public Release build's widget keeps its own policy (`SceneWidgetPlanner`).
public enum DrawnFigureTimeline {
    /// The longest a timeline lasts before the next one is asked for (plan 4.3). Most end sooner, when the parts of his day in them are over:
    /// without a touch about 21 a day for the grown-up and the older man and 15 for the child (simulated, 26 December 2026), and those of
    /// the touches and of the app come on top, in WidgetKit's budget of about 40 to 70. Where that is spent the system is late, and his day
    /// goes on without it (`DrawnFigureNews`). Three hours until 26 December 2026, when an entry did not change every quarter of an hour.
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

    // MARK: - The first second (23 November 2026; Roger, TestFlight 2062.2: "一开始下载进去会黑屏，卡住好几秒才正常")

    /// How long he stands still at the start of a timeline the widget has not drawn moving lately (just installed or updated, just added):
    /// one picture and no timers, the very picture he then goes on from, so the system has a cheap, finished picture on the screen while it
    /// makes the entry that moves, and the switch shows nothing. One second since 27 November 2026 (eight before: Roger waited "半天" for him
    /// to move).
    public static let warmUp: TimeInterval = 1
    /// How long after the last timeline that moved a new one goes straight on: a day and a renewal, so a renewal never shows the still again.
    public static let warmWithin: TimeInterval = day + renewal

    /// Whether a timeline made at `now` starts with the still: this build gave the widget of this kind and size none that moved within
    /// `warmWithin` (`last`: the last one's build and date, nil when there is none or it cannot be read). A new build starts still once, as an
    /// install or an update does.
    public static func startsStill(last: (build: String, date: Date)?, build: String, now: Date) -> Bool {
        guard let last, last.build == build else { return true }
        let since: TimeInterval = now.timeIntervalSince(last.date)
        return since < 0 || since > warmWithin
    }

    /// The moving entry's date in a timeline that starts with the still: `warmUp` after the first entry (or after `now`, when later), or nil
    /// when the timeline's next entry comes sooner than that (it moves anyway).
    public static func movingFrom(first: Date, next: Date?, now: Date) -> Date? {
        let moving: Date = max(first, now).addingTimeInterval(warmUp)
        if let next, next <= moving { return nil }
        return moving
    }
}
