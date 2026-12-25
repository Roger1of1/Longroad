import Foundation

extension SceneWidgetTimeline {

    /// This timeline as a drawn-figure widget gives it to WidgetKit (23 November 2026, `DrawnFigureTimeline`): the same entries,
    /// with a copy of the entry shown at each start of a UTC day in its span and for `DrawnFigureTimeline.anchorDays` after it
    /// (so the lanes' timers never count much past a day), and `.after` a date no later than `DrawnFigureTimeline.renewal` from
    /// `now` (`placeholderRetry` when the entry shown now is a placeholder) instead of `.never` or a far end. A copy never shows
    /// the age line (its three seconds belong to the tap). The Hillside Walker's own timeline is unchanged.
    public func renewedForDrawnFigure(now: Date) -> SceneWidgetTimeline {
        let request: DrawnFigureTimeline.Request
        switch policy {
        case .atEnd: request = .atEnd
        case .never: request = .never
        case .after(let date): request = .after(date)
        }
        let shownNow: SceneWidgetEntry? = entries.last { $0.date <= now } ?? entries.first
        let reload: Date = DrawnFigureTimeline.reloadDate(
            request, lastEntry: entries.last?.date, placeholder: shownNow?.placeholder != nil, now: now
        )
        var renewed: [SceneWidgetEntry] = entries
        for anchor in DrawnFigureTimeline.anchorDates(for: entries.map(\.date)) {
            guard let shown = renewed.last(where: { $0.date < anchor }) else { continue }
            let at: Int = renewed.firstIndex { $0.date > anchor } ?? renewed.endIndex
            renewed.insert(shown.copy(at: anchor), at: at)
        }
        return SceneWidgetTimeline(entries: renewed, policy: .after(reload), freshPicture: freshPicture, morningEnds: morningEnds)
    }
}

extension SceneWidgetEntry {
    /// The same picture at `date` (a drawn-figure timeline's anchor, or its moving entry after the still's first seconds,
    /// `DrawnFigureTimeline`): everything as it is but the date, and never the age line (its three seconds belong to the tap).
    public func copy(at date: Date) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date, parameters: parameters, showsAgeLine: false, focusActive: focusActive, focusTimer: focusTimer, session: session,
            placeholder: placeholder, line: line
        )
    }
}
