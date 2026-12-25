import Foundation
import SceneEngine
import VitalsCore

extension SceneWidgetTimeline {

    /// This timeline as the Home Screen widget with words draws it (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`,
    /// sections 3.8 and 3.13): every picture as that widget shows it (`SceneWidgetEntry.pictured`), with its words (`WidgetLine`).
    ///
    /// The words change where the picture does, because there is an entry there. Two moments have none and get a copy of the entry shown
    /// then, where the words change at it: the end of the morning, in which the line is last night, and the end of an answer.
    /// Placeholders stay as they are, with their own words.
    ///
    /// - `tap`: the last touch (`WidgetTap.stored(in:)`), `size`: the size of the widget this timeline is for ("small", "medium").
    public func withWords(tap: WidgetTap?, size: String, calendar: Calendar, language: CopyLanguage) -> SceneWidgetTimeline {
        var pictured: [SceneWidgetEntry] = []
        for entry in entries.map(\.pictured) {
            // Two pictures that differed only in what this widget does not draw (he stands or sits by day, the mark ahead of him).
            if let last = pictured.last, SceneWidgetPlanner.sameContent(last, entry, calendar: calendar) { continue }
            pictured.append(entry)
        }
        let answerEnds: Date? = tap?.size == size ? tap?.at.addingTimeInterval(WidgetTap.answerDuration) : nil
        let moments: Set<Date> = Set([morningEnds, answerEnds].compactMap { $0 }.filter { pictured.insertCopy(at: $0) })
        var worded: [SceneWidgetEntry] = []
        for entry in pictured {
            guard entry.placeholder == nil else {
                worded.append(entry)
                continue
            }
            let saying: WidgetFacts.Saying = WidgetFacts.saying(
                entry.parameters, session: entry.session, isMorning: morningEnds.map { entry.date < $0 } ?? false,
                energyUntil: Self.energyEnds(after: entry, in: pictured), at: entry.date, calendar: calendar, language: language
            )
            let line = WidgetLine(saying: saying, tap: tap, at: entry.date, size: size)
            if moments.contains(entry.date), worded.last?.line == line { continue }
            worded.append(entry.saying(line))
        }
        return SceneWidgetTimeline(entries: worded, policy: policy, freshPicture: freshPicture, morningEnds: morningEnds)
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
    /// Nothing, and false, where an entry already starts, before the first one, and over a placeholder.
    @discardableResult
    mutating func insertCopy(at date: Date) -> Bool {
        guard let shown = lastIndex(where: { $0.date <= date }), self[shown].date < date, self[shown].placeholder == nil else {
            return false
        }
        insert(self[shown].copy(at: date), at: shown + 1)
        return true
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
            focusActive: focusActive, focusTimer: focusTimer, session: session, placeholder: nil, line: line
        )
    }

    /// The entry with the words of `line` over its picture.
    func saying(_ line: WidgetLine) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date, parameters: parameters, showsAgeLine: showsAgeLine, focusActive: focusActive, focusTimer: focusTimer,
            session: session, placeholder: placeholder, line: line
        )
    }
}
