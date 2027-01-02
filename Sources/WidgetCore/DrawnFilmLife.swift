import Foundation
import SceneEngine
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
    /// How long after a tester has picked it a change of the person begins (tenths of a second): time enough to get from the Settings to the Home
    /// Screen.
    static let playsAfter = 120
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
    /// - `edges`: how far this widget shows a road of that slope round the place where he stands (`DrawnFilm.edges`): so far somebody walks who goes.
    /// - `record`: what the widget gave the system last, if it was this build.
    /// - `touch`: the last touch on the widget of this size.
    /// - `weight`: how much this phone draws (`DrawnFigureReceipt`).
    /// - `choice`: what the touch test needs: always this age, doing this.
    /// - `pick`: what a tester has picked in the Internal build's Settings, which counts for more. A change of the person is played once, by the first
    ///   timeline that hears of it.
    /// - `since`: when the widget came to the Home Screen, or this build of it; nil: long ago.
    /// - `age`: how old he looks in a picture, today or last; nil: it does not say it, and he stays who he was. A picture that waits has none.
    /// nil: nobody can be drawn.
    public init?(
        _ timeline: SceneWidgetTimeline, film: DrawnFilm, edges: @escaping @Sendable (SlopeTier) -> DrawnFilmEdges, calendar: Calendar,
        language: CopyLanguage, now: Date, build: String, record: DrawnFilmRecord? = nil, touch: WidgetTouch? = nil,
        weight: DrawnFigureWeight = .whole, choice: DrawnFilmMood? = nil, pick: DrawnFilmPick? = nil, since: Date? = nil,
        age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        let start: Int = DrawnFilmLane.tenth(now)
        let last: DrawnFilmRecord? = record.flatMap { $0.build == build ? $0 : nil }
        // (Another build's film is not gone on with, but he is who he was.)
        let day = DrawnFilmDay(
            timeline, hours: film.day, calendar: calendar, language: language, newUntil: since?.addingTimeInterval(Self.newFor),
            last: record?.shown(at: start)?.age, choice: pick?.mood ?? choice, age: age
        )
        let end: Date = now.addingTimeInterval(Self.ahead)
        let wishes: [DrawnFilmWish] = day?.wishes(from: now, until: end) ?? []
        guard let wish = wishes.first else { return nil }
        let isNew: Bool = pick != nil && last?.pick != pick?.rawValue
        let shown: DrawnFilmRecord.Shown? = (isNew ? Self.before(pick, wish, at: start, in: film) : nil) ?? last?.shown(at: start)
        guard let first = Self.first(wish, at: start, film: film, last: shown, weight) else { return nil }
        let met: DrawnFilmTouch.Met? = touch.flatMap { Self.answer(to: $0, by: first, film: film, last: last, now: now) }
        let asks: TimeInterval = met != nil || wish.look.scene.placeholder != nil ? Self.apart : Self.renewal
        let course = DrawnFilmCourse(
            film: film, weight: weight, edges: edges, wishes: wishes, firm: start + Int(Self.apart * 10),
            near: start + Int((asks + Self.late) * 10), until: start + Int(Self.ahead * 10)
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
        self.record = DrawnFilmRecord(build: build, at: start, entries: entries, answered: answered ?? last?.answered, pick: pick?.rawValue)
    }

    /// What is on the screen where a tester has picked a change of the person: the one who is to leave, seated by the road and about to get up, whoever
    /// was there. nil: another pick.
    private static func before(_ pick: DrawnFilmPick?, _ wish: DrawnFilmWish, at start: Int, in film: DrawnFilm) -> DrawnFilmRecord.Shown? {
        guard let leaves = pick?.leaves, let place = film.ages[leaves].flatMap({ DrawnFilmWays($0).place(standingAfter: playsAfter, at: start) })
        else { return nil }
        return DrawnFilmRecord.Shown(at: start, age: leaves, shows: .film(place), scene: wish.look.scene)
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
    ///
    /// **Where there is room for one entry only** (`DrawnFigureWeight.oneEntry`) nothing can wait for a rest. Then it is what the day wants now, in the
    /// day's own picture, and the film on the screen goes on only if that is it. For somebody else the road is empty first: nothing counts in that, so
    /// it has room beside what comes after it.
    private static func first(
        _ wish: DrawnFilmWish, at start: Int, film: DrawnFilm, last: DrawnFilmRecord.Shown?, _ weight: DrawnFigureWeight
    ) -> DrawnFilmEntry? {
        let isAlone: Bool = weight == .oneEntry
        var who: FigureAgeLevel? = film.ages[wish.mood.age] != nil ? wish.mood.age : film.ages.keys.min()
        if let last, !wish.look.ends(last.scene), let age = film.ages[last.age] {
            let isAnother: Bool = film.isAnother(wish.mood, than: last.age)
            if isAlone, isAnother {
                return DrawnFilmEntry(at: start, age: wish.mood.age, shows: .nobody(until: start + DrawnFilmCourse.empty), look: wish.look)
            }
            if let shows = goesOn(last, age, wish.mood.doing, at: start, in: film, weight), !isAlone || isWanted(shows, wish.mood.doing, by: age) {
                let look: DrawnFilmLook = isAlone ? wish.look : DrawnFilmLook(scene: last.scene, spoken: wish.look.spoken)
                return DrawnFilmEntry(at: start, age: last.age, shows: shows, look: look)
            }
            if isAlone { who = last.age }
        }
        guard let who, let age = film.ages[who], let doing = age.film(of: wish.mood.doing),
              let place = DrawnFilmWays(age).beginning(of: doing, at: start)
        else { return nil }
        return DrawnFilmEntry(at: start, age: who, shows: .film(place), look: wish.look)
    }

    /// Whether the day wants nothing else than what this is, so that it may stand alone; of a change of the person, what comes after it does.
    private static func isWanted(_ shows: DrawnFilmEntry.Shows, _ doing: DrawnFilmDoing, by age: DrawnFilm.Age) -> Bool {
        switch shows {
        case .film(let place): place.channel == age.film(of: doing)?.rawValue
        case .changes, .nobody: true
        case .still: false
        }
    }

    /// The film of `last` at the place where it is at `start`, or the change of the person as it goes on; out of a picture that stands still, a film
    /// that rests in it. nil: this film cannot.
    private static func goesOn(
        _ last: DrawnFilmRecord.Shown, _ age: DrawnFilm.Age, _ doing: DrawnFilmDoing, at start: Int, in film: DrawnFilm, _ weight: DrawnFigureWeight
    ) -> DrawnFilmEntry.Shows? {
        switch last.shows {
        case .film(let place):
            guard let playing = age.channels[place.channel], !playing.parts.isEmpty, place.passed(at: start) >= DrawnFilmPlace.begins else { return nil }
            if DrawnFilmDoing(rawValue: place.channel) == nil, age.busy(place, at: start) == nil {
                // An answer is over, and the day was about to take over in the rest it ended in.
                return playing.part(at: place.passed(at: start)).flatMap { playing.parts[$0].rest }.flatMap { rests(in: $0, age, doing, at: start) }
            }
            // Lanes with half of their hours behind them make room for younger ones: the system holds the picture now in any case.
            guard place.ends(playing) - start < playing.life / 2 else { return last.shows }
            return .film(DrawnFilmPlace(channel: place.channel, of: playing, at: place.passed(at: start), now: start))
        case .still(let posture):
            return rests(in: posture, age, doing, at: start)
        case .changes(let change):
            // (Until the next one stands there. And what the phone has not drawn it is not given again.)
            let stands: Int = film.crossing(change, to: last.age).map { $0.ends - DrawnFilm.Part.quiet } ?? start
            return weight == .whole && start < stands ? last.shows : rests(in: .stand, age, doing, at: start)
        case .nobody(let until):
            return start < until ? last.shows : rests(in: .stand, age, doing, at: start)
        }
    }

    /// Where he rests in `posture` and goes on to what the day wants.
    private static func rests(in posture: DrawnFilm.Posture, _ age: DrawnFilm.Age, _ doing: DrawnFilmDoing, at start: Int) -> DrawnFilmEntry.Shows? {
        age.film(of: doing).flatMap { DrawnFilmWays(age).place(to: .doing($0), from: posture, at: start) }.map { .film($0) }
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
    /// What a tester had picked for it, in the Internal build; nil in every other.
    let pick: String?

    init(build: String, at: Int, entries: [DrawnFilmEntry], answered: Answered?, pick: String? = nil) {
        self.build = build
        self.at = at
        self.answered = answered
        self.pick = pick
        self.shown = entries.map { Shown(at: $0.at, age: $0.age, shows: $0.shows, scene: $0.look.scene) }
    }

    public var date: Date { DrawnFilmLane.date(at) }

    /// What is on the screen at `now`; nil before the first entry.
    func shown(at now: Int) -> Shown? { shown.last { $0.at <= now } }
}
