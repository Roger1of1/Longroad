import Foundation

/// The scene-day boundary shared by the app and the widget (LP4 design §4.3 rule 4, §5.1): local `SceneConstants.Scene.horizonHour`
/// (04:00). The calendar is always a parameter, never `Calendar.current`; the composer itself reads no calendar and receives the
/// horizon as a value (`SceneInputs.spiritHorizon`).
public enum SceneHorizon {

    /// The first local 04:00 strictly after `date` (the same rule and code as the widget snapshot horizon,
    /// `SceneWidgetPlanner.horizon(after:calendar:)`, which delegates here). A calendar that cannot answer gives `date` + 24 h.
    public static func after(_ date: Date, calendar: Calendar) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: SceneConstants.Scene.horizonHour, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(86_400)
    }

    /// The start of the scene day that contains `date`: the latest local 04:00 at or before it. Candidate spirit reports are those
    /// observed in `[dayStart(containing: now), now]`, so a 22:30 report stays a candidate after midnight until 04:00 and a 03:00
    /// report stops being one at 04:00. It is the same wall-clock 04:00 one calendar day before `after(date)` (23 or 25 hours earlier
    /// on a daylight-saving change day); a calendar that cannot answer, or an answer after `date`, gives `after(date) − 24 h`.
    public static func dayStart(containing date: Date, calendar: Calendar) -> Date {
        let end = after(date, calendar: calendar)
        let fallback = end.addingTimeInterval(-86_400)
        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: end), dayBefore <= date else { return fallback }
        return dayBefore
    }
}
