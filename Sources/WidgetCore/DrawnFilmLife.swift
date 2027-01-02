import Foundation
import VitalsCore

/// The Home Screen widget's timeline (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md; docs/handoffs/widget-film-engine.md): what the
/// day wants, from the pictures the app's snapshot gives (`DrawnFilmDay`), and where in the film of his day he is in each entry
/// (`DrawnFilmCourse`).
///
/// **It goes on where the last one was.** The widget keeps what it gave the system (`DrawnFilmRecord`), so a timeline asked for in the middle of
/// anything begins with the very film, at the very place, in the very picture that is on the screen; what is new comes at the next rest.
///
/// **It asks seldom.** Every new timeline costs a hold of the picture that nobody can place, so the next one is asked for after two hours, and it
/// never waits for the app. Where the system is late he goes on by himself: the evening and the night are in the timeline, and at its very end he
/// stands still rather than count past his lanes' hours.
///
/// Pure: the clock, the calendar, the film and the record come from outside.
public struct DrawnFilmLife: Sendable, Equatable {

    /// When the next timeline is asked for, and never sooner than `apart` unless the day itself asks (the store could not be read).
    static let renewal: TimeInterval = 7_200
    static let apart: TimeInterval = 3_600
    /// The least time before it, whoever asks: a date in the past or this instant would loop.
    static let minimumWait: TimeInterval = 60
    /// How long after the next one is asked for the system may take to come, every change still in its entry.
    static let late: TimeInterval = 600
    /// How far a timeline looks ahead.
    static let ahead: TimeInterval = 86_400
    /// How long a widget that has just come, or come with a new build, is new: somebody is looking at it now, at whatever hour, so he is up and out
    /// walking (29 December 2026).
    static let newFor: TimeInterval = 3_600
    /// The timers of all its entries together: the system keeps every one of them drawn, and the widget's process has some 30 MB to make them in
    /// (plan, section 6).
    static let timersAtMost = 800

    public let entries: [DrawnFilmEntry]
    /// When the widget asks for its next timeline.
    public let reload: Date
    public let record: DrawnFilmRecord

    /// - `timeline`: the pictures, as this widget shows them (`SceneWidgetTimeline.alone`).
    /// - `record`: what the widget gave the system last, if it was this build.
    /// - `choice`: what a tester has chosen in the Internal build's Settings, or the touch test needs: always this age, doing this.
    /// - `since`: when the widget came to the Home Screen, or this build of it; nil: long ago.
    /// - `age`: how old he looks in a picture; nil: the body Home draws without an age, the child. A picture that waits has none.
    /// nil: nobody can be drawn.
    public init?(
        _ timeline: SceneWidgetTimeline, film: DrawnFilm, calendar: Calendar, language: CopyLanguage, now: Date, build: String,
        record: DrawnFilmRecord? = nil, choice: DrawnFilmMood? = nil, since: Date? = nil, age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        let start: Int = DrawnFilmLane.tenth(now)
        let last: DrawnFilmRecord? = record.flatMap { $0.build == build ? $0 : nil }
        let day = DrawnFilmDay(
            timeline, hours: film.day, calendar: calendar, language: language, newUntil: since?.addingTimeInterval(Self.newFor),
            last: last?.shown(at: start)?.age, choice: choice, age: age
        )
        let end: Date = now.addingTimeInterval(Self.ahead)
        let wishes: [DrawnFilmWish] = day?.wishes(from: now, until: end) ?? []
        let near: Date = now.addingTimeInterval(Self.renewal + Self.late)
        guard let wish = wishes.first, let first = Self.first(wish, at: start, film: film, last: last?.shown(at: start)),
              let course = DrawnFilmCourse(film: film, wishes: wishes, near: DrawnFilmLane.tenth(near), until: DrawnFilmLane.tenth(end))
        else { return nil }
        let (entries, leftOut) = course.goesOn(from: [first], atMost: Self.timersAtMost)
        self.entries = entries
        self.reload = Self.reload(timeline.policy, leftOut: leftOut, isWaiting: wish.look.scene.placeholder != nil, now: now)
        self.record = DrawnFilmRecord(build: build, at: start, entries: entries, answered: nil)
    }

    /// The entry that is there at once: what the last timeline shows at this moment, film, place and picture, or a beginning.
    private static func first(_ wish: DrawnFilmWish, at start: Int, film: DrawnFilm, last: DrawnFilmRecord.Shown?) -> DrawnFilmEntry? {
        if let last, !wish.look.ends(last.scene), let age = film.ages[last.age], let place = goesOn(last, age, wish.mood.doing, at: start) {
            let look = DrawnFilmLook(scene: last.scene, spoken: wish.look.spoken)
            return DrawnFilmEntry(at: start, age: last.age, shows: .film(place), look: look)
        }
        let who: FigureAgeLevel? = film.ages[wish.mood.age] != nil ? wish.mood.age : film.ages.keys.min()
        guard let who, let age = film.ages[who], let doing = age.film(of: wish.mood.doing),
              let place = DrawnFilmWays(age).beginning(of: doing, at: start)
        else { return nil }
        return DrawnFilmEntry(at: start, age: who, shows: .film(place), look: wish.look)
    }

    /// The film of `last` at the place where it is at `start`; out of a still picture, a film that rests in it. nil: this film cannot.
    private static func goesOn(_ last: DrawnFilmRecord.Shown, _ age: DrawnFilm.Age, _ doing: DrawnFilmDoing, at start: Int) -> DrawnFilmPlace? {
        switch last.shows {
        case .film(let place):
            guard let playing = age.channels[place.channel], !playing.parts.isEmpty, place.passed(at: start) >= DrawnFilmPlace.begins else { return nil }
            // Lanes with half of their hours behind them make room for younger ones: the system holds the picture now in any case.
            guard place.ends(playing) - start < playing.life / 2 else { return place }
            return DrawnFilmPlace(channel: place.channel, of: playing, at: place.passed(at: start), now: start)
        case .still(let posture):
            return age.film(of: doing).flatMap { DrawnFilmWays(age).place(to: .doing($0), from: posture, at: start) }
        }
    }

    /// In two hours; within one while the widget waits for the app; sooner where the near changes found no room, but not before an hour is over. And
    /// when the day itself asks: the store could not be read.
    private static func reload(_ policy: SceneWidgetTimeline.ReloadPolicy, leftOut: Int?, isWaiting: Bool, now: Date) -> Date {
        var wait: TimeInterval = isWaiting ? apart : renewal
        if let leftOut { wait = min(wait, max(apart, DrawnFilmLane.date(leftOut).timeIntervalSince(now) - late / 2)) }
        if case .after(let asked) = policy { wait = min(wait, asked.timeIntervalSince(now)) }
        return now.addingTimeInterval(max(wait, minimumWait))
    }
}

// MARK: - What the widget gave the system

/// The entries a widget of one kind and size gave the system last, and the last touch it answered: kept in the App Group's Caches
/// (`DrawnFigureRecords`, in the widget), so that the next timeline goes on from what is on the screen, whenever the system comes for it. Of the
/// person's day it holds what can be seen on the widget, the road, the sky and how old he looks, and no word and no number; Delete All Data
/// removes it.
public struct DrawnFilmRecord: Codable, Sendable, Equatable {
    struct Shown: Codable, Sendable, Equatable {
        let at: Int
        let age: FigureAgeLevel
        let shows: DrawnFilmEntry.Shows
        let scene: DrawnFilmLook.Scene
    }

    /// The build whose film it is.
    public let build: String
    /// When the timeline was made (tenths of a second since 1970).
    public let at: Int
    let shown: [Shown]
    let answered: Int?

    init(build: String, at: Int, entries: [DrawnFilmEntry], answered: Int?) {
        self.build = build
        self.at = at
        self.answered = answered
        self.shown = entries.map { Shown(at: $0.at, age: $0.age, shows: $0.shows, scene: $0.look.scene) }
    }

    public var date: Date { DrawnFilmLane.date(at) }

    /// What is on the screen at `now`; nil before the first entry.
    func shown(at now: Int) -> Shown? { shown.last { $0.at <= now } }
}
