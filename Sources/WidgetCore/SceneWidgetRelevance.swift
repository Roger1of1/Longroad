import Foundation

/// Smart Stack relevance of one timeline entry (WG-1, 1 November 2026), which the widget target hands to WidgetKit as
/// `TimelineEntryRelevance`: "When the date of an entry arrives, and for the duration you specify, WidgetKit may rotate your widget
/// to the top of the stack." It changes nothing the widget draws.
///
/// The picture is news in the morning, once the settlement has drawn the day: a scene entry inside the fresh-picture window
/// (`FreshPictureMark`, `WidgetCoreConstants.Relevance.freshPictureWindow` from the moment the widget first drew the new cycle)
/// scores high for the rest of that window. Every other entry, and every placeholder (a sketch that asks to open the app, the
/// lock), scores low for as long as it is the entry shown. Relevance is a hint among the system's own signals, not a command.
public struct SceneWidgetRelevance: Sendable, Equatable {
    /// On the fixed scale of `WidgetCoreConstants.Relevance`.
    public let score: Float
    /// Seconds after the entry's date during which WidgetKit may rotate the widget up.
    public let duration: TimeInterval

    public init(score: Float, duration: TimeInterval) {
        self.score = score
        self.duration = duration
    }

    /// One relevance per entry, in order (entries are in date order). `freshPicture`: the window in which today's picture is new;
    /// nil = none (no new cycle drawn yet, or no scene).
    public static func relevances(for entries: [SceneWidgetEntry], freshPicture: DateInterval?) -> [SceneWidgetRelevance] {
        var result: [SceneWidgetRelevance] = []
        result.reserveCapacity(entries.count)
        for (index, entry) in entries.enumerated() {
            if entry.placeholder == nil, let window = freshPicture, window.start <= entry.date, entry.date < window.end {
                result.append(SceneWidgetRelevance(
                    score: WidgetCoreConstants.Relevance.freshPictureScore, duration: window.end.timeIntervalSince(entry.date)
                ))
                continue
            }
            let next: Date? = index + 1 < entries.count ? entries[index + 1].date : nil
            let shown: TimeInterval = next.map { max(0, $0.timeIntervalSince(entry.date)) } ?? 0
            result.append(SceneWidgetRelevance(score: WidgetCoreConstants.Relevance.otherScore, duration: shown))
        }
        return result
    }
}
