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

    /// - `hours`: when he sits down in the evening and sleeps, where the picture does not know the person's own hours (`DrawnFilm.day`).
    /// - `since`: when the widget came to the Home Screen, or this build of it; nil: long ago.
    /// - `touched`: when a finger was on him last.
    /// - `last`: how old he looks on the screen now, for a picture that does not say it.
    /// - `age`: how old he looks in a picture, today or last (`SceneParameters.drawnFigureAge`); nil: nobody knows it.
    /// - `choice`: always this, whatever the day says.
    /// nil: there is not one picture.
    init?(
        _ timeline: SceneWidgetTimeline, hours: DrawnFigureDay, calendar: Calendar, language: CopyLanguage, since: Date?, touched: Date? = nil,
        last: FigureAgeLevel?, choice: DrawnFilmMood?, age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        guard !timeline.entries.isEmpty else { return nil }
        self.timeline = timeline
        self.clock = DrawnFigureDayClock(person: timeline.person, day: hours, calendar: calendar, since: since, touched: touched)
        self.calendar = calendar
        self.language = language
        self.ages = timeline.entries.map { $0.placeholder == nil ? age($0) : nil }
        self.last = last
        self.choice = choice
    }

    /// What it wants from `start` to `end`, in order, each that differs from the one before it.
    func wishes(from start: Date, until end: Date) -> [DrawnFilmWish] {
        let lights: [Date] = SceneDaylight.moments(after: start, before: end, calendar: calendar)
        let nights: [DrawnFigureDayClock.Night] = clock.nights(from: start, until: end)
        let hours: [Date] = clock.changes(from: start, until: end, nights)
        let words: [Date] = [timeline.morningEnds].compactMap { $0 }
        let changes: [Date] = (timeline.entries.map(\.date) + hours + lights + words).filter { $0 > start && $0 < end }
        var wishes: [DrawnFilmWish] = []
        for date in [start] + changes.sorted() {
            let wish: DrawnFilmWish = wish(at: date, nights.first { $0.evening <= date && date < $0.ends })
            if let last = wishes.last, last.mood == wish.mood, last.look == wish.look { continue }
            wishes.append(wish)
        }
        return wishes
    }

    /// The owner has just said in the app how much energy they have, and he answers: gladly where it is much, with a yawn where it is little. To an answer
    /// between the two he has nothing to say, and on a day of strain not to much either, as on Home (`SpiritReading.capped(at:)`, `FigurePacks.cues`).
    /// nil: there is nothing to answer, or no longer.
    func said(at now: Date) -> DrawnFilmCall? {
        guard choice == nil, let picture = timeline.picture(at: now), picture.placeholder == nil, let reading = picture.parameters.spiritReading,
              reading.source == .reported, let at = reading.observedAt.map(DrawnFilmLane.tenth)
        else { return nil }
        let name: DrawnFilm.Moment.Name? = switch reading.band {
        case .high: .saidGood
        case .low, .drained: .saidTired
        case .steady, nil: nil
        }
        let isNew: Bool = (at..<at + DrawnFilmCall.said).contains(DrawnFilmLane.tenth(now))
        return isNew ? name.map { DrawnFilmCall(name: $0, of: at, from: at, until: at + DrawnFilmCall.said) } : nil
    }

    /// What else has happened in the owner's day by `now`, or is to happen, that he answers at his next rest, the more important first. `heard`: what the
    /// widget knew of already, and since when.
    func calls(at now: Date, heard: [DrawnFilmCall]) -> [DrawnFilmCall] {
        choice == nil ? [workout(at: now, heard: heard)].compactMap { $0 } + timeline.person.drops.sorted().compactMap { drop($0, now: now) } : []
    }

    /// A hard or a long workout is over: he stops, out of breath, and sits down, and his page is the seat until the body has recovered. The widget may hear of
    /// it late, when a watch has sent it.
    private func workout(at now: Date, heard: [DrawnFilmCall]) -> DrawnFilmCall? {
        guard let until = timeline.person.recoversUntil, now < until else { return nil }
        let end: Int = DrawnFilmLane.tenth(until)
        func call(from: Int) -> DrawnFilmCall {
            DrawnFilmCall(name: .workoutOver, of: end, from: from, until: min(from + DrawnFilmCall.workout, end))
        }
        let new: DrawnFilmCall = call(from: DrawnFilmLane.tenth(now))
        return heard.first { $0.isSame(as: new) }.map { call(from: $0.from) } ?? new
    }

    /// The energy that the day is predicted to have drops at `date`: he yawns and sits down while the sky changes, and then he has the page of a tired day. In
    /// the hour before bed that page tells it already, and then he sleeps.
    private func drop(_ date: Date, now: Date) -> DrawnFilmCall? {
        let over: Date = date.addingTimeInterval(Double(DrawnFilmCall.drop) / 10)
        let until: Date = min(over, clock.nights(from: date, until: over).first?.evening ?? over)
        guard now < until, date < until else { return nil }
        let at: Int = DrawnFilmLane.tenth(date)
        return DrawnFilmCall(name: .energyDrops, of: at, from: at, until: DrawnFilmLane.tenth(until))
    }

    /// Whether the widget has only just come to the Home Screen: somebody is out walking there for an hour, whatever has happened.
    func isNew(at now: Date) -> Bool { clock.isNew(now) }

    /// - `night`: the one it is then, or in an hour; nil: it is day.
    private func wish(at date: Date, _ night: DrawnFigureDayClock.Night?) -> DrawnFilmWish {
        let index: Int = timeline.entries.lastIndex { $0.date <= date } ?? 0
        let picture: SceneWidgetEntry = timeline.entries[index]
        let mood = DrawnFilmMood(
            picture, age: level(index), isEvening: night != nil, isAsleep: night.map { $0.begins <= date } ?? false, isNew: clock.isNew(date)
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
    /// (`PostureMapper`: a very low morning, before bed), sits there with a heavy head until the body has recovered from a hard workout, on a good day too,
    /// and in the hour before bed, and is out walking at every other hour he is up, on a tired day too and while he waits for the day. Where the trial has
    /// ended he does not walk on: he sits there and waits (D-UI-34).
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
        } else if isEvening, !isNew {
            doing = .seatTired
        } else if picture.placeholder == .locked {
            doing = .seat
        } else if picture.placeholder != nil {
            doing = .walk
        } else if parameters.posture == .running {
            doing = .run
        } else if !isNew, parameters.recovering {
            doing = .seatTired
        } else if !isNew, parameters.posture == .resting {
            doing = sits
        } else {
            doing = walks
        }
        self.init(age: age, doing: doing)
    }
}
