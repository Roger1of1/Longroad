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
/// **The last one plays on until this one is there**, for a second or two. What it has due in that time is on the screen first, so it is taken along
/// (`soon`): for three seconds both show the same, and no one sees which of them it is.
///
/// **A finger is answered in the same film's step** (`DrawnFilmTouch`), and when the answer is over the day goes on.
///
/// **What the owner says in the app is answered at once** (`DrawnFilmCall`): the app is in front of the widget then, and nobody sees him change.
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
    /// After how long where the last one was not drawn, or none yet of a widget that has just come (`DrawnFigureReceipt.Next.Pace`).
    static let again: TimeInterval = 300
    /// And after how long where the widget cannot read who was there. A phone that starts again by itself at night lies locked for hours, and the system
    /// allows a widget so many timelines a day: two dozen of them go in four hours, and the day has its own. (A request a minute would have used up all.)
    static let locked: TimeInterval = 600
    /// The least time before it, whoever asks: a date in the past or this instant would loop.
    static let minimumWait: TimeInterval = 60
    /// How long after the next one is asked for the system may take to come, every change still in its entry.
    static let late: TimeInterval = 600
    /// How far a timeline looks ahead.
    static let ahead: TimeInterval = 86_400
    /// So long after a timeline is made the last one may still be on the screen (tenths of a second): what that one has due until then goes into this one
    /// as it was. Whatever this one changes by itself comes later.
    static let soon = 30
    /// How long a widget that has just come, or come with a new build, is new: somebody is looking at it now, at whatever hour, so he is up and out
    /// walking (29 December 2026).
    static let newFor: TimeInterval = DrawnFigureReceipt.newFor
    /// A touch older than this is not answered any more: he would wave at nobody.
    static let forgotten: TimeInterval = 30
    /// How long after a tester has picked it a change of the person begins (tenths of a second): time enough to get from the Settings to the Home
    /// Screen.
    static let playsAfter = 120
    /// The timers of all its entries together: the system keeps every one of them drawn, and the widget's process has some 30 MB to make them in
    /// (plan, section 6). Kept for his evening, as much of it as is still to come: the night falls while he walks, he sits by the road and now and then
    /// goes a few steps, his head sinks, he sleeps. A timeline somebody waits for, with the finger still over him, holds less, has no entry for other words
    /// alone, and asks for the next one sooner; but his evening is in it too. (It was not, and if the system came late he walked on through the night:
    /// the review of 2 January 2027.) And a widget that has just come begins with what he does now and the next change (`isFirst`).
    static func room(_ weight: DrawnFigureWeight, touched: Bool = false, isFirst: Bool = false) -> DrawnFilmCourse.Room {
        switch weight {
        case .whole: isFirst ? DrawnFilmCourse.Room(timers: 240, evening: 0) : DrawnFilmCourse.Room(timers: touched ? 600 : 800, evening: 360)
        // (As many entries as in the whole: while he walks each has half as many.)
        case .stillGround: isFirst ? DrawnFilmCourse.Room(timers: 120, evening: 0) : DrawnFilmCourse.Room(timers: touched ? 360 : 420, evening: 240)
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
    /// - `touch`: the last touch on the widget of this size, however long ago: in the morning it has woken him.
    /// - `isLocked`: the record is there and cannot be read: nobody has unlocked the phone since it started. Who was there nobody knows then, and a child
    ///   may stand where somebody else was (the review of 2 January 2027); so the next one is asked for after ten minutes.
    /// - `weight`: how much this phone draws (`DrawnFigureReceipt`).
    /// - `pace`: how long a timeline it gets, and how soon the next one is asked for.
    /// - `choice`: what the touch test needs: always this age, doing this.
    /// - `pick`: what a tester has picked in the Internal build's Settings, which counts for more. A change of the person is played once, by the first
    ///   timeline that hears of it.
    /// - `since`: when the widget came to the Home Screen, or this build of it; nil: long ago.
    /// - `age`: how old he looks in a picture, today or last; nil: it does not say it, and he stays who he was. A picture that waits has none.
    /// nil: nobody can be drawn.
    public init?(
        _ timeline: SceneWidgetTimeline, film: DrawnFilm, edges: @escaping @Sendable (SlopeTier) -> DrawnFilmEdges, calendar: Calendar,
        language: CopyLanguage, now: Date, build: String, record: DrawnFilmRecord? = nil, isLocked: Bool = false, touch: WidgetTouch? = nil,
        weight: DrawnFigureWeight = .whole, pace: DrawnFigureReceipt.Next.Pace = .usual, choice: DrawnFilmMood? = nil, pick: DrawnFilmPick? = nil,
        since: Date? = nil,
        age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        let start: Int = DrawnFilmLane.tenth(now)
        let last: DrawnFilmRecord? = record.flatMap { $0.build == build ? $0 : nil }
        // (Another build's film is not gone on with, but he is who he was.)
        let day = DrawnFilmDay(
            timeline, hours: film.day, calendar: calendar, language: language, since: since, touched: touch.flatMap { $0.at <= now ? $0.at : nil },
            last: record?.shown(at: start)?.age, choice: pick?.mood ?? choice, age: age
        )
        let end: Date = now.addingTimeInterval(Self.ahead)
        let wishes: [DrawnFilmWish] = day?.wishes(from: now, until: end) ?? []
        guard let wish = wishes.first else { return nil }
        let isNew: Bool = pick != nil && last?.pick != pick?.rawValue
        let picked: DrawnFilmRecord.Shown? = isNew ? Self.before(pick, wish, at: start, in: film) : nil
        let due: DrawnFilmRecord.Shown? = picked == nil ? last?.due(after: start) : nil
        // (With what the last one has due just now, for that is taken along.)
        let played: [DrawnFilmPlayed] = last?.played(by: start + Self.soon) ?? []
        let said: DrawnFilmCall? = pick == nil ? day?.said(at: now).flatMap { $0.isAnswered(in: played) ? nil : $0 } : nil
        let says: Begun? = said.flatMap { Self.says($0, wish, by: last?.shown(at: start), at: start, in: film) }
        let heard: [DrawnFilmCall] = pick == nil ? day?.calls(at: now, heard: last?.heard ?? []) ?? [] : []
        let calls: [DrawnFilmCall] = day?.isNew(at: now) == true ? [] : heard
        guard let begun = says ?? Self.begun(wishes, at: start, film: film, last: picked ?? last?.shown(at: start), due: due, weight) else { return nil }
        let met: DrawnFilmTouch.Met? = says == nil ? touch.flatMap { Self.answer(to: $0, by: begun, film: film, last: last, now: now) } : nil
        // (An answer that was to come just now was taken along, and is this timeline's too.)
        let isToCome: Bool = touch.flatMap { last?.answered(DrawnFilmLane.tenth($0.at)) }.map { $0 > start && $0 <= begun.from } ?? false
        let isTouched: Bool = met != nil || isToCome
        let usual: TimeInterval = isTouched || wish.look.scene.placeholder != nil ? Self.apart : Self.renewal
        let asks: TimeInterval = isLocked ? Self.locked : pace == .usual ? usual : Self.again
        let course = DrawnFilmCourse(
            film: film, weight: weight, edges: edges, wishes: wishes, calls: calls, played: played, firm: start + Int(min(Self.apart, asks) * 10),
            near: start + Int((asks + Self.late) * 10), until: start + Int(Self.ahead * 10), speaks: !isTouched
        )
        guard let course else { return nil }
        // (What a tester has picked is played at once, and a change of the person alone has more timers than a first timeline.)
        let room: DrawnFilmCourse.Room = Self.room(weight, touched: isTouched, isFirst: pace == .first && pick == nil)
        let (entries, leftOut) = course.goesOn(from: Self.begins(begun, met), in: room)
        self.entries = entries
        self.weight = weight
        self.answers = isTouched ? touch?.row : nil
        self.reload = Self.reload(timeline.policy, within: asks, leftOut: leftOut, now: now)
        let answered: DrawnFilmRecord.Answered? = touch.flatMap { touch in
            met.map { DrawnFilmRecord.Answered(touched: DrawnFilmLane.tenth(touch.at), from: $0.at) }
        }
        self.record = DrawnFilmRecord(
            build: build, at: start, entries: entries, answered: answered ?? last?.answered,
            played: film.played(in: entries, for: [said].compactMap { $0 } + calls, after: played), heard: heard.filter { $0.from <= start },
            pick: pick?.rawValue
        )
    }

    /// He answers what the owner has just said, standing, whatever he was doing. Whoever is on the screen does; if the day wants somebody else, that one
    /// comes when it is over. nil: his film has no such moment.
    private static func says(
        _ call: DrawnFilmCall, _ wish: DrawnFilmWish, by last: DrawnFilmRecord.Shown?, at start: Int, in film: DrawnFilm
    ) -> Begun? {
        let who: FigureAgeLevel = last.flatMap { wish.look.ends($0.scene) ? nil : $0.age } ?? wish.mood.age
        guard let age = film.ages[who], let moment = age.moments.first(where: { $0.name == call.name && $0.from == .stand }),
              let playing = age.channels[moment.channel]
        else { return nil }
        let place = DrawnFilmPlace(channel: moment.channel, of: playing, at: moment.begin + DrawnFilmWays.settled, now: start)
        return Begun(entries: [DrawnFilmEntry(at: start, age: who, shows: .film(place), look: wish.look)], from: start)
    }

    /// What is on the screen where a tester has picked a change of the person: the one who is to leave, seated by the road and about to get up, whoever
    /// was there. nil: another pick.
    private static func before(_ pick: DrawnFilmPick?, _ wish: DrawnFilmWish, at start: Int, in film: DrawnFilm) -> DrawnFilmRecord.Shown? {
        guard let leaves = pick?.leaves, let place = film.ages[leaves].flatMap({ DrawnFilmWays($0).place(standingAfter: playsAfter, at: start) })
        else { return nil }
        return DrawnFilmRecord.Shown(at: start, age: leaves, shows: .film(place), scene: wish.look.scene)
    }

    /// His answer to `touch`; nil: it is an old one, or answered already, or he is in the middle of something that lasts.
    private static func answer(to touch: WidgetTouch, by begun: Begun, film: DrawnFilm, last: DrawnFilmRecord?, now: Date) -> DrawnFilmTouch.Met? {
        let touched: Int = DrawnFilmLane.tenth(touch.at)
        let isNew: Bool = touch.at <= now && now < touch.at.addingTimeInterval(forgotten)
        // (Answered is what is on the screen, or comes just now: an answer that was to come later than that is worked out again.)
        let isAnswered: Bool = last?.answered(touched).map { $0 <= begun.from } ?? false
        guard isNew, !isAnswered, let shown = begun.entries.last, let place = shown.place, let age = film.ages[shown.age] else { return nil }
        let order: Int = film.touch.answer(row: touch.row, earlier: touch.earlier)
        return DrawnFilmTouch(age, order: order, touched: touched, now: DrawnFilmLane.tenth(now)).met(in: place, from: shown.at)
    }

    /// What is on the screen, and the answer: at once, or when he has ended what he does.
    private static func begins(_ begun: Begun, _ met: DrawnFilmTouch.Met?) -> [DrawnFilmEntry] {
        guard let met, let last = begun.entries.last else { return begun.entries }
        let answer = DrawnFilmEntry(at: met.at, age: last.age, shows: .film(met.place), look: last.look)
        return begun.entries.filter { $0.at < met.at } + [answer]
    }

    /// What is on the screen until this timeline is there: what the last one shows at this moment, and what it has due right after it; or a beginning.
    private struct Begun {
        let entries: [DrawnFilmEntry]
        /// From when on the last of them is there in the last timeline; in this one it may be a little sooner.
        let from: Int
    }

    private static func begun(
        _ wishes: [DrawnFilmWish], at start: Int, film: DrawnFilm, last: DrawnFilmRecord.Shown?, due: DrawnFilmRecord.Shown?, _ weight: DrawnFigureWeight
    ) -> Begun? {
        // (A change of the person that this phone has not drawn is over: he stands there now, and goes on from there.)
        let isGone: Bool = if case .changes = last?.shows { weight != .whole } else { weight == .oneEntry }
        if let last, let due, !isGone, !wishes[0].look.ends(last.scene), !wishes[0].look.ends(due.scene),
           let next = taken(due, wishes.last { $0.at <= due.at } ?? wishes[0], film, weight) {
            if let posture = film.rest(last.age, last.shows, from: start, until: due.at), last.age == next.age,
               film.rest(next.age, next.shows, from: start, until: due.at) == posture {
                // He rests there already in the one film as in the other, and the next one can begin at once.
                return Begun(entries: [DrawnFilmEntry(at: start, age: next.age, shows: next.shows, look: next.look)], from: due.at)
            }
            if let first = first(wishes[0], at: start, film: film, last: last, isLeft: true, weight) { return Begun(entries: [first, next], from: due.at) }
        }
        return first(wishes[0], at: start, film: film, last: last, weight).map { Begun(entries: [$0], from: start) }
    }

    /// What the last timeline has due just now, for this one to take along; nil: it is not to be given again.
    private static func taken(_ due: DrawnFilmRecord.Shown, _ wish: DrawnFilmWish, _ film: DrawnFilm, _ weight: DrawnFigureWeight) -> DrawnFilmEntry? {
        guard let age = film.ages[due.age] else { return nil }
        let shows: DrawnFilmEntry.Shows? = switch due.shows {
        case .film(let place): age.channels[place.channel]?.parts.isEmpty == false && place.passed(at: due.at) >= DrawnFilmPlace.begins ? due.shows : nil
        // (The last picture of all stands still. There is more to come now.)
        case .still(let posture): rests(in: posture, age, wish.mood.doing, at: due.at)
        case .changes(let change): weight == .whole && film.crossing(change, to: due.age) != nil ? due.shows : nil
        case .nobody: due.shows
        }
        return shows.map { DrawnFilmEntry(at: due.at, age: due.age, shows: $0, look: DrawnFilmLook(scene: due.scene, spoken: wish.look.spoken)) }
    }

    /// The entry that is there at once: what the last timeline shows at this moment, film, place and picture, or a beginning.
    /// - `isLeft`: whether what comes after it is known already.
    ///
    /// **Where there is room for one entry only** (`DrawnFigureWeight.oneEntry`) nothing can wait for a rest. Then it is what the day wants now, in the
    /// day's own picture, and the film on the screen goes on only if that is it. For somebody else the road is empty first: one shutter counts in that, so
    /// it has room beside what comes after it.
    private static func first(
        _ wish: DrawnFilmWish, at start: Int, film: DrawnFilm, last: DrawnFilmRecord.Shown?, isLeft: Bool = false, _ weight: DrawnFigureWeight
    ) -> DrawnFilmEntry? {
        let isAlone: Bool = weight == .oneEntry
        var who: FigureAgeLevel? = film.ages[wish.mood.age] != nil ? wish.mood.age : film.ages.keys.min()
        if let last, !wish.look.ends(last.scene), let age = film.ages[last.age] {
            let isAnother: Bool = film.isAnother(wish.mood, than: last.age)
            if isAlone, isAnother {
                return DrawnFilmEntry(at: start, age: wish.mood.age, shows: .nobody(until: start + DrawnFilmCourse.empty), look: wish.look)
            }
            if let shows = goesOn(last, age, wish.mood.doing, at: start, in: film, isLeft: isLeft, weight), !isAlone || isWanted(shows, wish.mood.doing, by: age) {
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
        _ last: DrawnFilmRecord.Shown, _ age: DrawnFilm.Age, _ doing: DrawnFilmDoing, at start: Int, in film: DrawnFilm, isLeft: Bool,
        _ weight: DrawnFigureWeight
    ) -> DrawnFilmEntry.Shows? {
        switch last.shows {
        case .film(let place):
            guard let playing = age.channels[place.channel], !playing.parts.isEmpty, place.passed(at: start) >= DrawnFilmPlace.begins else { return nil }
            if !isLeft, DrawnFilmDoing(rawValue: place.channel) == nil, age.busy(place, at: start) == nil {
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
        age.film(of: doing).flatMap { DrawnFilmWays(age).waking(to: $0).place(to: .doing($0), from: posture, at: start) }.map { .film($0) }
    }

    /// After two hours; after one while the widget waits for the app, and after a touch; sooner than two where the near changes found no room, but not
    /// before one is over. After five minutes where the last one was not drawn, or none yet; after ten where the record cannot be read. And when the day
    /// itself asks: the store could not be read.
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
/// person's day it holds what can be seen on the widget, the road, the sky, how old he looks, what he has just played and what for, and no word and no
/// number; Delete All Data removes it.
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
    /// The moments of his day in it, and those that had begun before it; nil: the record is from before 2 January 2027.
    let played: [DrawnFilmPlayed]?
    /// What had happened in the owner's day that he answers at a rest, played or not, and since when the widget knew of it; nil: as above.
    let heard: [DrawnFilmCall]?
    /// What a tester had picked for it, in the Internal build; nil in every other.
    let pick: String?

    init(
        build: String, at: Int, entries: [DrawnFilmEntry], answered: Answered?, played: [DrawnFilmPlayed] = [], heard: [DrawnFilmCall] = [], pick: String? = nil
    ) {
        self.build = build
        self.at = at
        self.answered = answered
        self.played = played
        self.heard = heard
        self.pick = pick
        self.shown = entries.map { Shown(at: $0.at, age: $0.age, shows: $0.shows, scene: $0.look.scene) }
    }

    public var date: Date { DrawnFilmLane.date(at) }

    /// What is on the screen at `now`; nil before the first entry.
    func shown(at now: Int) -> Shown? { shown.last { $0.at <= now } }

    /// What comes after that, if it is due so soon that a timeline made now may not be there before it; nil: nothing does.
    func due(after now: Int) -> Shown? { shown.first { $0.at > now && $0.at <= now + DrawnFilmLife.soon } }

    /// The moments of his day that have begun by `now`, in the last hours. (What comes later in this timeline is not played if another one takes its place.)
    func played(by now: Int) -> [DrawnFilmPlayed] {
        (played ?? []).filter { $0.at <= now && $0.at > now - DrawnFilmPlayed.remembered }
    }

    /// From when on the answer to the finger of that moment is on the screen; nil: it is another one's, or there was none.
    func answered(_ touched: Int) -> Int? { answered.flatMap { $0.touched == touched ? $0.from : nil } }
}
