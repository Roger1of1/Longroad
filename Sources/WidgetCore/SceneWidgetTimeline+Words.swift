import Foundation
import SceneEngine
import VitalsCore

extension SceneWidgetTimeline {

    /// This timeline as the Home Screen widget with words draws it (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`,
    /// sections 3.8 and 3.12 (a)): every picture as that widget shows it (`SceneWidgetEntry.pictured`), with its line (`WidgetLine`).
    ///
    /// The words change where the picture does, because there is an entry there. Three moments have none and get a copy of the entry
    /// shown then: the end of the morning's hours in which the line says why he looks so, the end of an answer, and the end of a
    /// round of touches, from which a touch gives the first answer again. Placeholders stay as they are, with their own words.
    ///
    /// - `tap`: the touches so far (`WidgetTap.stored(in:)`), `size`: the size of the widget this timeline is for ("small", "medium").
    public func withWords(tap: WidgetTap?, size: String, calendar: Calendar, language: CopyLanguage) -> SceneWidgetTimeline {
        var pictured: [SceneWidgetEntry] = []
        for entry in entries.map(\.pictured) {
            // Two pictures that differed only in what this widget does not draw (he stands or sits by day, the mark ahead of him).
            if let last = pictured.last, SceneWidgetPlanner.sameContent(last, entry, calendar: calendar) { continue }
            pictured.append(entry)
        }
        let whyLeadsUntil: Date? = self.whyLeadsUntil
        let answered: Date? = tap?.size == size ? tap?.at : nil
        let moments: [Date?] = [
            whyLeadsUntil, answered?.addingTimeInterval(WidgetTap.answerDuration), answered?.addingTimeInterval(WidgetTap.roundDuration),
        ]
        for moment in moments.compactMap({ $0 }) {
            pictured.insertCopy(at: moment)
        }
        let worded: [SceneWidgetEntry] = pictured.map { entry in
            guard entry.placeholder == nil else { return entry }
            let words: WidgetFacts.Words = WidgetFacts.words(
                entry.parameters, saysWhyFirst: whyLeadsUntil.map { entry.date < $0 } ?? false,
                energyUntil: Self.energyEnds(after: entry, in: pictured), at: entry.date, calendar: calendar, language: language
            )
            return entry.saying(WidgetLine(words: words, tap: tap, at: entry.date, size: size, calendar: calendar))
        }
        return SceneWidgetTimeline(entries: worded, policy: policy, freshPicture: freshPicture, whyLeadsUntil: whyLeadsUntil)
    }

    /// When the energy `entry` draws ends today: the first later picture with another sky; nil: it lasts as long as the timeline does.
    static func energyEnds(after entry: SceneWidgetEntry, in entries: [SceneWidgetEntry]) -> Date? {
        entries.first { later in
            later.date > entry.date && later.placeholder == nil && later.parameters.weather != entry.parameters.weather
        }?.date
    }
}

extension [SceneWidgetEntry] {

    /// Puts a copy of the entry shown at `date` in at that date: the same picture, and the words or the timers start there anew.
    /// Nothing where an entry already starts, before the first one, and over a placeholder.
    mutating func insertCopy(at date: Date) {
        guard let shown = lastIndex(where: { $0.date <= date }), self[shown].date < date, self[shown].placeholder == nil else { return }
        insert(self[shown].copy(at: date), at: shown + 1)
    }
}

extension SceneWidgetEntry {

    /// The entry as the Home Screen widget with words shows it: he walks by day wherever nothing keeps him seated
    /// (`SceneParameters.walkingByDay(focusActive:)`), so that the widget is not a still picture all through a desk day, and without
    /// the mark of where the day is heading, which nothing on the widget explains (`withoutProjectedPosition`). Applied here, once,
    /// before any view reads the parameters: the clip, its ground, its shadow and the spoken label then agree.
    var pictured: SceneWidgetEntry {
        guard placeholder == nil else { return self }
        return SceneWidgetEntry(
            date: date, parameters: parameters.walkingByDay(focusActive: focusActive).withoutProjectedPosition, showsAgeLine: showsAgeLine,
            focusActive: focusActive, focusTimer: focusTimer, placeholder: nil, line: line
        )
    }

    /// The entry with `line` in its sky.
    func saying(_ line: WidgetLine) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date, parameters: parameters, showsAgeLine: showsAgeLine, focusActive: focusActive, focusTimer: focusTimer,
            placeholder: placeholder, line: line
        )
    }
}
