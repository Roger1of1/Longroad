import Foundation
import SceneRendering
import VitalsCore

/// The Home Screen widget's timeline (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md; docs/handoffs/widget-film-engine.md): what the
/// day wants, from the pictures the app's snapshot gives (`DrawnFilmDay`), and where in the film of his day he is in each entry
/// (`DrawnFilmCourse`).
///
/// **It goes on where the last one was.** The widget keeps what it gave the system (`DrawnFilmRecord`), so a timeline asked for in the middle of
/// anything begins with the very film, at the very place, in the very picture that is on the screen; what is new comes at the next rest.
///
/// **A finger is answered in the same film's step** (`DrawnFilmTouch`), and when the answer is over the day goes on.
///
/// **It asks seldom.** Every new timeline costs a hold of the picture that nobody can place, so the next one is asked for after two hours, and it
/// never waits for the app. Where the system is late he goes on by himself: the evening and the night are in the timeline, and at its very end he
/// stands still rather than count past his lanes' hours.
///
/// Pure: the clock, the calendar, the film and the record come from outside.
public struct DrawnFilmLife: Sendable, Equatable {

    /// When the next timeline is asked for, and never sooner than `apart` unless the day itself asks (the store could not be read).
    public static let renewal: TimeInterval = 7_200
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
    /// A touch older than this is not answered any more: he would wave at nobody.
    static let forgotten: TimeInterval = 30
    /// The timers of all its entries together: the system keeps every one of them drawn, and the widget's process has some 30 MB to make them in
    /// (plan, section 6). Kept for his evening, as much of it as is still to come: the night falls while he walks, he sits by the road and now and then
    /// goes a few steps, his head sinks, he sleeps. A timeline somebody waits for, with the finger still over him, holds less and asks for the next one
    /// sooner.
    static func room(_ weight: DrawnFigureWeight, touched: Bool = false) -> DrawnFilmCourse.Room {
        switch weight {
        case .whole: DrawnFilmCourse.Room(timers: touched ? 480 : 800, evening: touched ? 0 : 360)
        // (As many entries as in the whole: while he walks each has half as many.)
        case .stillGround: DrawnFilmCourse.Room(timers: touched ? 240 : 420, evening: touched ? 0 : 240)
        case .oneEntry: DrawnFilmCourse.Room(timers: 0, evening: 0)
        }
    }

    public let entries: [DrawnFilmEntry]
    /// What it is made to weigh: whether the ground goes back in it, and whether his day is in it at all.
    public let weight: DrawnFigureWeight
    /// When the widget asks for its next timeline.
    public let reload: Date
    /// Which touch in a row this timeline answers; nil: none.
    public let answers: Int?
    public let record: DrawnFilmRecord

    /// - `timeline`: the pictures, as this widget shows them (`SceneWidgetTimeline.alone`).
    /// - `record`: what the widget gave the system last, if it was this build.
    /// - `touch`: the last touch on the widget of this size.
    /// - `weight`: how much this phone draws (`DrawnFigureReceipt`).
    /// - `choice`: what a tester has chosen in the Internal build's Settings, or the touch test needs: always this age, doing this.
    /// - `since`: when the widget came to the Home Screen, or this build of it; nil: long ago.
    /// - `age`: how old he looks in a picture, today or last; nil: it does not say it, and he stays who he was. A picture that waits has none.
    /// nil: nobody can be drawn.
    public init?(
        _ timeline: SceneWidgetTimeline, film: DrawnFilm, calendar: Calendar, language: CopyLanguage, now: Date, build: String,
        record: DrawnFilmRecord? = nil, touch: WidgetTouch? = nil, weight: DrawnFigureWeight = .whole, choice: DrawnFilmMood? = nil,
        since: Date? = nil, age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        let start: Int = DrawnFilmLane.tenth(now)
        let last: DrawnFilmRecord? = record.flatMap { $0.build == build ? $0 : nil }
        // (Another build's film is not gone on with, but he is who he was.)
        let day = DrawnFilmDay(
            timeline, hours: film.day, calendar: calendar, language: language, newUntil: since?.addingTimeInterval(Self.newFor),
            last: record?.shown(at: start)?.age, choice: choice, age: age
        )
        let end: Date = now.addingTimeInterval(Self.ahead)
        let wishes: [DrawnFilmWish] = day?.wishes(from: now, until: end) ?? []
        guard let wish = wishes.first, let first = Self.first(wish, at: start, film: film, last: last?.shown(at: start)) else { return nil }
        let met: DrawnFilmTouch.Met? = touch.flatMap { Self.answer(to: $0, by: first, film: film, last: last, now: now) }
        let asks: TimeInterval = met != nil || wish.look.scene.placeholder != nil ? Self.apart : Self.renewal
        let course = DrawnFilmCourse(
            film: film, weight: weight, wishes: wishes, firm: start + Int(Self.apart * 10), near: start + Int((asks + Self.late) * 10),
            until: start + Int(Self.ahead * 10)
        )
        guard let course else { return nil }
        let (entries, leftOut) = course.goesOn(from: Self.begins(first, met), in: Self.room(weight, touched: met != nil))
        self.entries = entries
        self.weight = weight
        self.answers = met == nil ? nil : touch?.row
        self.reload = Self.reload(timeline.policy, within: asks, leftOut: leftOut, now: now)
        let answered: DrawnFilmRecord.Answered? = touch.flatMap { touch in
            met.map { DrawnFilmRecord.Answered(touched: DrawnFilmLane.tenth(touch.at), from: $0.at) }
        }
        self.record = DrawnFilmRecord(build: build, at: start, entries: entries, answered: answered ?? last?.answered)
    }

    /// His answer to `touch`; nil: it is an old one, or answered already, or he is in the middle of something that lasts.
    private static func answer(to touch: WidgetTouch, by first: DrawnFilmEntry, film: DrawnFilm, last: DrawnFilmRecord?, now: Date) -> DrawnFilmTouch.Met? {
        let start: Int = DrawnFilmLane.tenth(now)
        let touched: Int = DrawnFilmLane.tenth(touch.at)
        let isNew: Bool = touch.at <= now && now < touch.at.addingTimeInterval(forgotten)
        // (Answered is what is on the screen: an answer that was still to come when this timeline was asked for is worked out again.)
        let isAnswered: Bool = last?.answered.map { $0.touched == touched && $0.from <= start } ?? false
        guard isNew, !isAnswered, let place = first.place, let age = film.ages[first.age] else { return nil }
        let order: Int = film.touch.answer(row: touch.row, earlier: touch.earlier)
        return DrawnFilmTouch(age, order: order, touched: touched, now: start).met(in: place)
    }

    /// What is on the screen, and the answer: at once, or when he has ended what he does.
    private static func begins(_ first: DrawnFilmEntry, _ met: DrawnFilmTouch.Met?) -> [DrawnFilmEntry] {
        guard let met else { return [first] }
        let answer = DrawnFilmEntry(at: met.at, age: first.age, shows: .film(met.place), look: first.look)
        return met.at > first.at ? [first, answer] : [answer]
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
            if DrawnFilmDoing(rawValue: place.channel) == nil, age.busy(place, at: start) == nil {
                // An answer is over, and the day was about to take over in the rest it ended in.
                return playing.part(at: place.passed(at: start)).flatMap { playing.parts[$0].rest }.flatMap { rests(in: $0, age, doing, at: start) }
            }
            // Lanes with half of their hours behind them make room for younger ones: the system holds the picture now in any case.
            guard place.ends(playing) - start < playing.life / 2 else { return place }
            return DrawnFilmPlace(channel: place.channel, of: playing, at: place.passed(at: start), now: start)
        case .still(let posture):
            return rests(in: posture, age, doing, at: start)
        }
    }

    /// Where he rests in `posture` and goes on to what the day wants.
    private static func rests(in posture: DrawnFilm.Posture, _ age: DrawnFilm.Age, _ doing: DrawnFilmDoing, at start: Int) -> DrawnFilmPlace? {
        age.film(of: doing).flatMap { DrawnFilmWays(age).place(to: .doing($0), from: posture, at: start) }
    }

    /// After two hours; after one while the widget waits for the app, and after a touch; sooner than two where the near changes found no room, but not
    /// before one is over. And when the day itself asks: the store could not be read.
    private static func reload(_ policy: SceneWidgetTimeline.ReloadPolicy, within asks: TimeInterval, leftOut: Int?, now: Date) -> Date {
        var wait: TimeInterval = asks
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

    /// The last touch that was answered, and since when the answer is on the screen (both in tenths of a second since 1970).
    struct Answered: Codable, Sendable, Equatable {
        let touched: Int
        let from: Int
    }

    /// The build whose film it is.
    public let build: String
    /// When the timeline was made (tenths of a second since 1970).
    public let at: Int
    let shown: [Shown]
    let answered: Answered?

    init(build: String, at: Int, entries: [DrawnFilmEntry], answered: Answered?) {
        self.build = build
        self.at = at
        self.answered = answered
        self.shown = entries.map { Shown(at: $0.at, age: $0.age, shows: $0.shows, scene: $0.look.scene) }
    }

    public var date: Date { DrawnFilmLane.date(at) }

    /// What is on the screen at `now`; nil before the first entry.
    func shown(at now: Int) -> Shown? { shown.last { $0.at <= now } }
}
