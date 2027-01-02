import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// What the day wants of him at every moment: the app's pictures, the hours of his day, the light. It is the same from one change to the next, so a
/// timeline made in between comes to the same.
struct DrawnFilmDay {
    private let timeline: SceneWidgetTimeline
    private let clock: DrawnFigureDayClock
    private let calendar: Calendar
    private let language: CopyLanguage
    /// How old he looks in each of the timeline's pictures; nil where the picture does not say it, or waits for the app.
    private let ages: [FigureAgeLevel?]
    private let last: FigureAgeLevel?
    private let choice: DrawnFilmMood?

    /// - `hours`: when he sits down in the evening, sleeps and gets up (`DrawnFilm.day`).
    /// - `newUntil`: until when the widget is new (`DrawnFilmLife.newFor`).
    /// - `last`: how old he looks on the screen now, for a picture that does not say it.
    /// - `age`: how old he looks in a picture, today or last (`SceneParameters.drawnFigureAge`); nil: nobody knows it.
    /// - `choice`: always this, whatever the day says.
    /// nil: there is not one picture.
    init?(
        _ timeline: SceneWidgetTimeline, hours: DrawnFigureDay, calendar: Calendar, language: CopyLanguage, newUntil: Date?, last: FigureAgeLevel?,
        choice: DrawnFilmMood?, age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        guard !timeline.entries.isEmpty else { return nil }
        self.timeline = timeline
        self.clock = DrawnFigureDayClock(timeline: timeline, day: hours, calendar: calendar, newUntil: newUntil)
        self.calendar = calendar
        self.language = language
        self.ages = timeline.entries.map { $0.placeholder == nil ? age($0) : nil }
        self.last = last
        self.choice = choice
    }

    /// What it wants from `start` to `end`, in order, each that differs from the one before it.
    func wishes(from start: Date, until end: Date) -> [DrawnFilmWish] {
        let lights: [Date] = SceneDaylight.moments(after: start, before: end, calendar: calendar)
        let hours: [Date] = clock.changes(from: start, until: end)
        let words: [Date] = [timeline.morningEnds].compactMap { $0 }
        let changes: [Date] = (timeline.entries.map(\.date) + hours + lights + words).filter { $0 > start && $0 < end }
        var wishes: [DrawnFilmWish] = []
        for date in [start] + changes.sorted() {
            let wish: DrawnFilmWish = wish(at: date)
            if let last = wishes.last, last.mood == wish.mood, last.look == wish.look { continue }
            wishes.append(wish)
        }
        return wishes
    }

    private func wish(at date: Date) -> DrawnFilmWish {
        let index: Int = timeline.entries.lastIndex { $0.date <= date } ?? 0
        let picture: SceneWidgetEntry = timeline.entries[index]
        let mood = DrawnFilmMood(
            picture, age: level(index), isEvening: clock.isEvening(date), isAsleep: clock.isAsleep(date), isNew: clock.isNew(date)
        )
        let time: DateComponents = calendar.dateComponents([.hour, .minute], from: date)
        let minute: Int = (time.hour ?? 12) * 60 + (time.minute ?? 0)
        let scene = DrawnFilmLook.Scene(
            slope: picture.parameters.slopeTier, weather: picture.parameters.weather, sketch: picture.parameters.sketch, minute: minute - minute % 30,
            placeholder: picture.placeholder
        )
        let look = DrawnFilmLook(scene: scene, spoken: timeline.spoken(at: date, calendar: calendar, language: language))
        // (Never before it: a change that falls between two tenths is there at the next one.)
        let at: Int = Int((date.timeIntervalSince1970 * 10 - 0.001).rounded(.up))
        return DrawnFilmWish(at: at, mood: choice ?? mood, look: look)
    }

    /// How old he looks in the picture at `index`.
    ///
    /// **An age that is not known never changes the person** (1 January 2027; Roger, of Beta 2932.2: an older man was suddenly a child). The day has
    /// none more often than one would think: until a night is scored, from twenty hours after he got up, all through a day without the watch. He
    /// stays who he was then: the picture itself says who that is (SceneEngine 3.16.0), and where it does not, one from before that or one that
    /// waits, the last picture that did, or the screen. Only where nobody was ever known is he the child.
    ///
    /// With no picture at all (a new install, everything deleted) nothing is known of him, and where the trial has ended and nothing is bought
    /// nothing of the last day may show, his age neither (D-UI-34, 28 December 2026): there he is the child too.
    private func level(_ index: Int) -> FigureAgeLevel {
        switch timeline.entries[index].placeholder {
        case .noScene, .locked: .child
        case nil, .stale, .needsAppUpdate, .unavailable: ages[...index].compactMap { $0 }.last ?? last ?? .child
        }
    }
}

extension DrawnFilmMood {
    /// What he is like in `picture`. Not a gesture says anything the day does not: he runs in a workout, sits by the road where the day has him rest
    /// (`PostureMapper`: a very low morning, before bed), until he has got over a workout, and late in the evening, and is out walking at every
    /// other hour he is up, on a tired day too and while he waits for the day. Where the trial has ended he does not walk on: he sits there and
    /// waits (D-UI-34).
    ///
    /// `isNew`: the widget has just come, and he is up and out walking whatever the hour, on a day for resting too (`DrawnFilmLife.newFor`).
    init(_ picture: SceneWidgetEntry, age: FigureAgeLevel, isEvening: Bool, isAsleep: Bool, isNew: Bool) {
        let parameters: SceneParameters = picture.parameters
        let band: SpiritBand = parameters.figureEnergyBand
        let isTired: Bool = picture.placeholder == nil && band != .high && band != .steady
        let walks: DrawnFilmDoing = isTired ? .walkTired : .walk
        let sits: DrawnFilmDoing = isTired ? .seatTired : .seat
        let doing: DrawnFilmDoing
        if picture.focusActive {
            switch parameters.posture {
            case .running: doing = .run
            case .reading, .resting: doing = sits
            case .walking, .standing: doing = walks
            }
        } else if isAsleep, !isNew {
            doing = .sleep
        } else if (isEvening && !isNew) || picture.placeholder == .locked {
            doing = sits
        } else if picture.placeholder != nil {
            doing = .walk
        } else if parameters.posture == .running {
            doing = .run
        } else if !isNew, parameters.recovering || parameters.posture == .resting {
            doing = sits
        } else {
            doing = walks
        }
        self.init(age: age, doing: doing)
    }
}
