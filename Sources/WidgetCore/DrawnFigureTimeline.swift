import Foundation

/// How the drawn-figure widgets renew their timelines (23 November 2026; Roger, TestFlight 2062.2 on his iPhone 17 Pro: "过几天
/// widget会变黑要点进去再出来才能继续", after a few days the widget turns black until he opens the app and comes back). The
/// prototype rode the Hillside Walker's timeline, which waits for the app wherever it shows a placeholder (`.never`: no snapshot,
/// a version mismatch, an expired snapshot), so an entry the system could no longer draw stayed black until the app reloaded
/// it; and one entry could stay on screen for days, its lanes' timers counting on from its day (`DrawnFigureSequenceLanes`).
/// A drawn widget now never depends on the app: it asks for its next timeline within `renewal` (a placeholder within
/// `placeholderRetry`), and its timeline carries an entry at every start of a UTC day for `anchorDays` past its last entry, so
/// no entry's lanes count much past a day even when the system is late to ask. A timeline the widget has not drawn moving
/// lately starts with a still for `warmUp` (a cold start showed black for several seconds), since 27 November 2026 one second of
/// the clip's own first frame (`DrawnFigureStartFrame`). Pure arithmetic, tested anywhere (on Linux too); the widget target applies
/// it (`Widget/DrawnFigure/DrawnFigureWidget.swift`'s provider and `MotionTestProvider`).
/// The public Release build's Hillside Walker keeps its own policy (`SceneWidgetPlanner`).
public enum DrawnFigureTimeline {
    /// The longest a drawn widget's timeline lasts before it asks for the next one: a few hours, so a widget the system could not
    /// draw (black) comes back by itself. Eight timelines a day, well inside WidgetKit's budget of about 40 to 70.
    public static let renewal: TimeInterval = 3 * 3600
    /// How soon a placeholder (no snapshot yet, the store not readable yet, the snapshot expired) asks again: the app may have
    /// written a snapshot meanwhile without the reload reaching this widget (the reload budget, a restart before the first
    /// unlock).
    public static let placeholderRetry: TimeInterval = 3600
    /// The least time before the next timeline (a date asked for in the past or this instant would loop).
    public static let minimumWait: TimeInterval = 60
    /// How many UTC days past its last entry a drawn timeline carries an entry at each day's start (`anchorDates(for:)`).
    public static let anchorDays = 2
    /// Seconds in a day.
    static let day: TimeInterval = 86_400

    /// What a timeline asks for when it is over, as the widget's planner says it (`SceneWidgetTimeline.ReloadPolicy`).
    public enum Request: Sendable, Equatable {
        case atEnd
        case never
        case after(Date)
    }

    /// When a drawn widget asks for its next timeline, made at `now`: what the timeline itself asks for, but never later than
    /// `renewal` from now (`placeholderRetry` when the entry shown now is a placeholder), never `.never`, and never sooner than
    /// `minimumWait`. `.atEnd` is the last entry's date (`lastEntry`).
    public static func reloadDate(_ request: Request, lastEntry: Date?, placeholder: Bool, now: Date) -> Date {
        let latest: Date = now.addingTimeInterval(placeholder ? placeholderRetry : renewal)
        let soonest: Date = now.addingTimeInterval(minimumWait)
        let asked: Date
        switch request {
        case .never: asked = latest
        case .after(let date): asked = date
        case .atEnd: asked = lastEntry ?? latest
        }
        return max(min(asked, latest), soonest)
    }

    /// The start of each UTC day (where the lanes' reference turns over, `DrawnFigureSequenceLanes.reference(for:)`) after the
    /// first of `dates` and no later than `anchorDays` days after the last, that is not one of `dates` already: where a drawn
    /// timeline adds an entry, a copy of the one shown then, so no entry's timers count past a day and a minute. Empty for no
    /// dates. `dates` in order.
    public static func anchorDates(for dates: [Date]) -> [Date] {
        guard let first = dates.first, let last = dates.last else { return [] }
        let end: Double = last.timeIntervalSince1970 + Double(anchorDays) * day
        var start: Double = (first.timeIntervalSince1970 / day).rounded(.down) * day + day
        let known: Set<Double> = Set(dates.map(\.timeIntervalSince1970))
        var found: [Date] = []
        while start <= end {
            if !known.contains(start) {
                found.append(Date(timeIntervalSince1970: start))
            }
            start += day
        }
        return found
    }

    // MARK: - The first second (23 November 2026; Roger, TestFlight 2062.2: "一开始下载进去会黑屏，卡住好几秒才正常")

    /// How long the still shows at the start of a timeline the widget has not drawn moving lately (just installed or updated,
    /// just added): its first entry draws a still (one picture, no timers) and a copy that moves follows this much later, so the
    /// system has a cheap, finished picture on screen while it makes the heavy moving entry (dozens to hundreds of timer texts in
    /// fonts of picture glyphs) instead of showing nothing.
    ///
    /// One second since 27 November 2026 (Roger, TestFlight 2171.2 on his iPhone 17 Pro: both drawn widgets showed their picture
    /// at once and then stood still for a long, unpredictable while, "主要是想要杜绝……这种要等半天的这种落差感"). It was 8 s from
    /// 23 November, when the first picture after Add Widget was the placeholder WidgetKit masks into grey blocks and the still
    /// covered for a black start; once the placeholder was drawn finished (26 November, `unredactedSample`), those 8 s were only
    /// waiting. The still is now the clip's own first frame (`DrawnFigureStartFrame`), so its second ends in no visible switch.
    /// Kept, not removed: the still entry gives the system one cheap real picture to show while it renders the moving one.
    public static let warmUp: TimeInterval = 1
    /// How long after the last moving timeline of a widget kind and size a new timeline goes straight to the moving entry: a
    /// day and a renewal, so a renewal (every `renewal`, or late by up to a day) never shows the still again; its entries of the
    /// same UTC day count from the same reference, so nothing visibly restarts.
    public static let warmWithin: TimeInterval = day + renewal

    /// Whether a timeline made at `now` starts with the still: no moving timeline was delivered for this widget kind and size by
    /// this build (`build`, the bundle's version) within `warmWithin` (`lastBuild` and `lastDate`: the last one's, nil when
    /// none or not readable). A new build starts still once, as an install or an update does.
    public static func startsStill(lastBuild: String?, lastDate: Date?, build: String, now: Date) -> Bool {
        guard let lastBuild, let lastDate, lastBuild == build else { return true }
        let since: TimeInterval = now.timeIntervalSince(lastDate)
        return since < 0 || since > warmWithin
    }

    /// The moving entry's date in a timeline that starts with the still: `warmUp` after the first entry (or after `now`, when
    /// later), or nil when the timeline's next entry comes sooner than that (it moves anyway).
    public static func movingFrom(first: Date, next: Date?, now: Date) -> Date? {
        let moving: Date = max(first, now).addingTimeInterval(warmUp)
        if let next, next <= moving { return nil }
        return moving
    }

    /// The date whose frame a still-first entry draws (27 November 2026, `DrawnFigureStartFrame`): the date of the entry that
    /// follows it and moves (`movesAt`: the moving copy, `movingFrom`, or the timeline's next entry where that comes sooner), so
    /// the switch shows the next frame and nothing else; for an entry no moving one follows (the placeholder, the gallery's
    /// snapshot) its own date plus `warmUp`, where the moving entry of a timeline asked for right after it would start.
    public static func firstFrameDate(entry date: Date, movesAt: Date?) -> Date {
        movesAt ?? date.addingTimeInterval(warmUp)
    }

    /// The date whose frame a still that does not move on draws (25 December 2026: Reduce Motion, Always-On, "Moving widget" turned
    /// off, a clip that cannot play): the clip's first, whatever the hour, so he stands in the same pose all day and in every entry.
    /// The lanes count from the entry's day (`DrawnFigureSequenceLanes.reference(for:)`), and every clip and cycle's length divides a
    /// minute, so a minute after that reference each is at its first frame; at the reference itself nothing has been counted yet.
    public static func heldFrameDate(entry date: Date) -> Date {
        DrawnFigureSequenceLanes.reference(for: date).addingTimeInterval(60)
    }

    /// How long (seconds) the lanes of an entry made at `date` have counted at `now`: from the entry's reference
    /// (`DrawnFigureSequenceLanes.reference(for:)`); what `Text(.timer)` shows as hours, minutes and seconds.
    public static func countedSeconds(entry date: Date, at now: Date) -> TimeInterval {
        now.timeIntervalSince(DrawnFigureSequenceLanes.reference(for: date))
    }
}
