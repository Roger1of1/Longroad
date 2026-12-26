import Foundation
import SceneEngine
import VitalsCore

extension SceneWidgetTimeline {

    /// This timeline as the Home Screen widget draws it whose picture stands alone (26 December 2026, D-UI-31): every picture as that widget
    /// shows it (`SceneWidgetEntry.pictured`), and each once. What VoiceOver says over it changes with the hour too: `spoken(at:)`.
    public func alone(calendar: Calendar) -> SceneWidgetTimeline {
        var pictured: [SceneWidgetEntry] = []
        for entry in entries.map(\.pictured) {
            // Two pictures that differed only in what this widget does not draw (he stands or sits by day, the mark ahead of him).
            if let last = pictured.last, SceneWidgetPlanner.sameContent(last, entry, calendar: calendar) { continue }
            pictured.append(entry)
        }
        return SceneWidgetTimeline(
            entries: pictured, policy: policy, freshPicture: freshPicture, morningEnds: morningEnds, bedtime: bedtime, settledAt: settledAt
        )
    }

    /// The picture that stands at `date`.
    func picture(at date: Date) -> SceneWidgetEntry? {
        entries.last { $0.date <= date } ?? entries.first
    }

    /// What VoiceOver says over the picture at `date`: the words that stood on it from 25 to 26 December 2026 (`WidgetFacts`), the line and what a
    /// touch turned it into; over a picture that waits, what it waits for.
    func spoken(at date: Date, calendar: Calendar, language: CopyLanguage) -> String {
        guard let entry = picture(at: date) else { return "" }
        if let placeholder = entry.placeholder { return placeholder.message(language: language) }
        let saying: WidgetFacts.Saying = WidgetFacts.saying(
            entry.parameters, session: entry.session, isMorning: morningEnds.map { date < $0 } ?? false, energyUntil: energyEnds(after: entry),
            at: date, calendar: calendar, language: language
        )
        return saying.spoken(language)
    }

    /// When the energy `entry` draws ends today: the first later picture with another sky; nil: it lasts as long as the timeline does.
    func energyEnds(after entry: SceneWidgetEntry) -> Date? {
        entries.first { later in
            later.date > entry.date && later.placeholder == nil && later.parameters.weather != entry.parameters.weather
        }?.date
    }
}

extension SceneWidgetEntry {

    /// The entry as the Home Screen widget without words shows it: he walks by day wherever nothing keeps him seated
    /// (`SceneParameters.walkingByDay(focusActive:)`), so that the widget is not a still picture all through a desk day, and without
    /// the mark of where the day is heading, which nothing on the widget explains (`withoutProjectedPosition`). Applied here, once,
    /// before any view reads the parameters: what he does, his shadow and the spoken label then agree.
    var pictured: SceneWidgetEntry {
        guard placeholder == nil else { return self }
        return SceneWidgetEntry(
            date: date, parameters: parameters.walkingByDay(focusActive: focusActive).withoutProjectedPosition, showsAgeLine: showsAgeLine,
            focusActive: focusActive, focusTimer: focusTimer, session: session, placeholder: nil, spoken: spoken
        )
    }

    /// The same picture from `date` on with him in `posture`, and what VoiceOver says over it. Never the age line, whose three seconds belong to a
    /// touch on another widget.
    func with(posture: Posture, at date: Date, spoken: String?) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date, parameters: parameters.replacing(posture: posture), showsAgeLine: false, focusActive: focusActive,
            focusTimer: focusTimer, session: session, placeholder: placeholder, spoken: spoken
        )
    }
}
