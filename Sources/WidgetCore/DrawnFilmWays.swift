import Foundation
import VitalsCore

/// What the day has him do on the whole. Each is a channel of the film, by its name.
public enum DrawnFilmDoing: String, Sendable, Codable, CaseIterable, Hashable {
    /// Out walking, as he is wherever nothing else is true.
    case walk
    case walkTired
    /// Seated by the road.
    case seat
    case seatTired
    /// Asleep by the road.
    case sleep
    /// A workout.
    case run

    /// What is as true where somebody has no such film, the nearest first: the older man walks while the others run.
    var others: [DrawnFilmDoing] {
        switch self {
        case .walk, .seat: []
        case .walkTired, .run: [.walk]
        case .seatTired: [.seat]
        case .sleep: [.seatTired, .seat]
        }
    }

    /// The posture he is in, where it is a rest.
    var rest: DrawnFilm.Posture? {
        switch self {
        case .walk, .walkTired, .run: nil
        case .seat, .seatTired: .seat
        case .sleep: .sleep
        }
    }

    /// Whether it is the page of somebody with little energy.
    var isTired: Bool { self == .walkTired || self == .seatTired }

    /// Whether he does it in this part of his film, and not something on the way to it or between.
    func isDone(in part: DrawnFilm.Part) -> Bool {
        switch self {
        case .walk, .walkTired: part.isSteady
        // (He walks into the run and out of it: in its film that is the workout too.)
        case .run: part.goesRound
        case .seat, .seatTired: part.rest == .seat
        case .sleep: part.rest == .sleep
        }
    }
}

extension DrawnFilm.Age {
    /// The film in which he does it, or the next one that is as true; nil: he is in none.
    func film(of doing: DrawnFilmDoing) -> DrawnFilmDoing? {
        ([doing] + doing.others + [.walk, .seat]).first { channels[$0.rawValue]?.parts.isEmpty == false }
    }
}

/// Where entries may change in the films of one age, and how he gets from one thing to the next by himself
/// (docs/plans/2027-01-01-widget-film.md, 3.3 and 5).
///
/// **An entry changes in a rest.** The system holds the picture at every change, for some tenths of a second and sometimes longer. Where one
/// picture stands for `DrawnFilm.Part.quiet` tenths before and after, nobody sees it. And the system may be late with an entry, so where he sits or
/// sleeps both films rest on for three seconds more (`restsOn`): before the review of 2 January 2027 it was one, and with a later entry he had got up
/// already when it sat him down again.
///
/// **A way leads through the films themselves.** Where two of them rest in the same picture the one may go over into the other. Out walking he sits
/// down now and then, so he comes to the seat by staying seated in the seat's film; in that one he stands now and then, and out of the stand he sets
/// off for a workout. Into sleep and out of it no film of the day leads: nobody wakes in it. There he goes through two moments of the day, in which
/// his head sinks (`asleep`) and in which he wakes and gets up: with a yawn to a tired day (`upShort`), with a stretch to any other (`up`).
///
/// Every moment is a number of tenths of a second since 1970.
struct DrawnFilmWays: Sendable {
    typealias Posture = DrawnFilm.Posture

    /// A rest in which an entry may change, in the film's tenths.
    struct Rest: Sendable, Equatable {
        let posture: Posture
        let at: Int
        let end: Int

        init(posture: Posture, at: Int, end: Int) {
            self.posture = posture
            self.at = at
            self.end = end
        }

        init?(_ part: DrawnFilm.Part) {
            guard part.takesAChange, let posture = part.rest else { return nil }
            self.init(posture: posture, at: part.at, end: part.end)
        }

        /// The tenths at which it may: the picture has stood for a while, and will for a while.
        var open: ClosedRange<Int> { (at + DrawnFilm.Part.quiet)...(end - DrawnFilm.Part.quiet) }
    }

    /// An entry may change at this moment, in this rest.
    struct Turn: Sendable, Equatable {
        let at: Int
        let rest: Rest
    }

    /// A film he can go over into: one of his day, or a moment that finds him in this posture. (On his way never an answer's, and only the moments that lead
    /// into sleep and out of it: what he does in the others means something.)
    enum Film: Hashable, Sendable {
        case day(DrawnFilmDoing)
        case moment(DrawnFilm.Moment.Name, from: Posture)
    }

    /// What a way leads to.
    enum Aim: Hashable, Sendable {
        /// He does what the day has him do, in the channel of that name.
        case doing(DrawnFilmDoing)
        /// He rests in this posture, whatever the channel.
        case posture(Posture)
    }

    /// The next film on his way, entered at one of its rests and played on until the next turn.
    struct Leg: Sendable, Equatable {
        let film: Film
        let aim: Aim
        /// How long it takes from here until he is where he is to be, in tenths; an entry more counts as `entryCosts` of them.
        let cost: Int
    }

    /// A film entered at a rest in one posture, for what comes in it.
    private struct Door: Hashable {
        let film: Film
        let from: Posture
        let aim: Aim
    }

    /// A rest by which it may be entered, and how long after it that comes.
    private struct Entrance: Sendable {
        let rest: Rest
        let wait: Int
    }

    private static let postures: [Posture] = [.stand, .seat, .sleep]
    /// From asleep into the run it takes three: he wakes and sits down, gets up, runs.
    private static let legsAtMost = 3
    /// An entry more on his way is worth a minute: each is as heavy as the next, and the system holds the picture at each.
    private static let entryCosts = 600
    /// How much longer than the shortest a way may take, so that he does not take the same one every time.
    private static let slack = 50
    /// How long he still rests when another film takes over, in the one as in the other. The day can wait for a seat in which he does. (A stand is never so
    /// long, for nobody stands about for nothing; it is taken as early as it can be.)
    static let restsOn = 30
    /// Another film comes into a rest so long after it has begun: past the last picture of what led to it, which one of the lanes still shows at first.
    static let settled = 2
    /// How long somebody rests whom nobody has seen yet, before he does something.
    private static let waits = 10

    private let films: [String: DrawnFilm.Channel]
    /// By channel, in the film's order.
    private let rests: [String: [Rest]]
    /// The films a way may lead through, and the channel of each there is.
    private var order: [Film]
    private let channels: [Film: String]
    private let doors: [Door: [Entrance]]
    /// How long the nearest entrance of each takes.
    private let least: [Door: Int]

    init(_ age: DrawnFilm.Age) {
        films = age.channels
        rests = age.channels.mapValues { $0.parts.compactMap(Rest.init) }
        var channels: [Film: String] = [:]
        var doors: [Door: [Entrance]] = [:]
        for doing in DrawnFilmDoing.allCases {
            guard let film = age.channels[doing.rawValue], !film.parts.isEmpty else { continue }
            channels[.day(doing)] = doing.rawValue
            let aims: [Aim] = [.doing(doing)] + Self.postures.map(Aim.posture)
            for aim in aims {
                for entrance in Self.entrances(of: film, for: aim) {
                    doors[Door(film: .day(doing), from: entrance.rest.posture, aim: aim), default: []].append(entrance)
                }
            }
        }
        for moment in age.moments {
            guard let film = age.channels[moment.channel], let first = film.part(at: moment.begin) else { continue }
            let way: Film = .moment(moment.name, from: moment.from)
            let rest = Rest(posture: moment.from, at: moment.begin, end: film.parts[first].end)
            channels[way] = moment.channel
            doors[Door(film: way, from: rest.posture, aim: .posture(moment.to))] = [Entrance(rest: rest, wait: moment.calm - rest.end)]
            if let stand = age.stand(in: moment) {
                doors[Door(film: way, from: rest.posture, aim: .posture(.stand))] = [Entrance(rest: rest, wait: stand.at - rest.end)]
            }
        }
        self.channels = channels
        self.doors = doors
        self.least = doors.compactMapValues { $0.map(\.wait).min() }
        self.order = Self.order(of: channels, waking: .walk)
    }

    /// The same ways where this is what he gets up for.
    func waking(to doing: DrawnFilmDoing) -> DrawnFilmWays {
        var ways: DrawnFilmWays = self
        ways.order = Self.order(of: channels, waking: doing)
        return ways
    }

    /// The films of his day, and the moments on the way into sleep and out of it: to a tired day he wakes with a yawn, to any other with a stretch; where
    /// the film has only one of the two, with that.
    private static func order(of channels: [Film: String], waking doing: DrawnFilmDoing) -> [Film] {
        let days: [Film] = DrawnFilmDoing.allCases.map(Film.day)
        let sinks: Film = .moment(.asleep, from: .seat)
        let names: [DrawnFilm.Moment.Name] = doing.isTired ? [.upShort, .up] : [.up, .upShort]
        let wakes: Film? = names.map { Film.moment($0, from: .sleep) }.first { channels[$0] != nil }
        return (days + [sinks]).filter { channels[$0] != nil } + [wakes].compactMap { $0 }
    }

    /// Every rest of `film` with how long after its end `aim` is reached, as the film goes round.
    private static func entrances(of film: DrawnFilm.Channel, for aim: Aim) -> [Entrance] {
        let parts: [DrawnFilm.Part] = film.parts
        func isThere(_ part: DrawnFilm.Part) -> Bool {
            switch aim {
            case .doing(let doing): doing.isDone(in: part)
            case .posture(let posture): part.takesAChange && part.rest == posture
            }
        }
        /// He need not leave the rest he comes in by.
        func isThereAlready(_ rest: Rest) -> Bool {
            if case .doing(let doing) = aim { return doing.rest == rest.posture }
            return false
        }
        var found: [Entrance] = []
        var next: Int?
        // Backwards through the film and the round after it, so that each part is looked at twice and no more.
        for index in stride(from: 2 * parts.count - 1, through: 0, by: -1) {
            let part: DrawnFilm.Part = parts[index % parts.count]
            let isLater: Bool = index >= parts.count
            let begins: Int = part.at + (isLater ? film.length : 0)
            if !isLater, let rest = Rest(part) {
                if isThereAlready(rest) {
                    found.append(Entrance(rest: rest, wait: 0))
                } else if let next {
                    found.append(Entrance(rest: rest, wait: next - part.end))
                }
            }
            if isThere(part) { next = begins }
        }
        return found.reversed()
    }

    // MARK: - Where an entry may change

    /// The first turn in the film of `place` from `moment` on, in `posture` if one is asked for, after which he rests for `long` tenths more; nil: there
    /// is none in it.
    func turn(in place: DrawnFilmPlace, from moment: Int, posture: Posture? = nil, resting long: Int = DrawnFilm.Part.quiet) -> Turn? {
        guard let film = films[place.channel], film.length > 0 else { return nil }
        let rests: [Rest] = (rests[place.channel] ?? []).filter { rest in
            (posture == nil || rest.posture == posture) && rest.end - long >= rest.open.lowerBound
        }
        guard let first = rests.first else { return nil }
        let passed: Int = place.passed(at: moment)
        let tenth: Int = film.tenth(passed)
        /// The moment at which this round of the film began.
        let round: Int = moment - tenth
        if let rest = rests.first(where: { $0.end - long >= tenth }) {
            return Turn(at: round + max(rest.open.lowerBound, tenth), rest: rest)
        }
        return Turn(at: round + film.length + first.open.lowerBound, rest: first)
    }

    /// The first turn in the film of `place` from `moment` on after which he rests for three seconds more, whenever the entry comes; where he does so
    /// nowhere, the first there is. (Out of an answer and out of a moment of the day that is the one in any case: after the rest in which it ends its film
    /// goes on with another one.)
    func calm(in place: DrawnFilmPlace, from moment: Int, posture: Posture) -> Turn? {
        let isOfTheDay: Bool = DrawnFilmDoing(rawValue: place.channel) != nil
        let long: Turn? = isOfTheDay ? turn(in: place, from: moment, posture: posture, resting: Self.restsOn) : nil
        return long ?? turn(in: place, from: moment, posture: posture)
    }

    // MARK: - His way

    /// The next film to go over into from every posture, so that he reaches `aim` soonest.
    private func legs(to aim: Aim) -> [Posture: Leg] {
        var best: [Posture: Leg] = [:]
        for _ in 0..<Self.legsAtMost {
            var better: [Posture: Leg] = best
            for posture in Self.postures {
                for leg in order.flatMap({ legs(through: $0, from: posture, to: aim, then: best) }) where leg.cost < better[posture]?.cost ?? .max {
                    better[posture] = leg
                }
            }
            best = better
        }
        return best
    }

    /// The ways that begin with `film`: straight to the aim, or to another posture, and on from there as `then` has it.
    private func legs(through film: Film, from posture: Posture, to aim: Aim, then: [Posture: Leg]) -> [Leg] {
        func least(_ aim: Aim) -> Int? { self.least[Door(film: film, from: posture, aim: aim)] }
        var found: [Leg] = []
        if let wait = least(aim) { found.append(Leg(film: film, aim: aim, cost: Self.entryCosts + wait)) }
        for other in Self.postures where other != posture && aim != .posture(other) {
            // (Where he stands after getting up only somebody else may come: for himself a moment is over when it is over.)
            if case .moment = film, other == .stand { continue }
            guard let onward = then[other], let wait = least(.posture(other)) else { continue }
            found.append(Leg(film: film, aim: .posture(other), cost: Self.entryCosts + wait + onward.cost))
        }
        return found
    }

    /// The next turn on his way from `place` to `aim`, from `moment` on, and the film he goes over into there; no film: he rests in the posture
    /// that was asked for. nil: no way leads there.
    ///
    /// Out of an answer's film, and a moment's, the way begins at the first turn there is, the rest it ends in: what comes after it is another one.
    func next(from place: DrawnFilmPlace, after moment: Int, to aim: Aim) -> (turn: Turn, leg: Leg?)? {
        let legs: [Posture: Leg] = legs(to: aim)
        let isOfTheDay: Bool = DrawnFilmDoing(rawValue: place.channel) != nil
        let postures: [Posture] = isOfTheDay ? Self.postures : turn(in: place, from: moment).map { [$0.rest.posture] } ?? []
        var best: (turn: Turn, leg: Leg?)?
        var least: Int = .max
        for posture in postures {
            guard let turn = calm(in: place, from: moment, posture: posture) else { continue }
            let leg: Leg? = aim == .posture(posture) ? nil : legs[posture]
            guard leg != nil || aim == .posture(posture) else { continue }
            let cost: Int = turn.at - moment + (leg?.cost ?? 0)
            if cost < least {
                least = cost
                best = (turn, leg)
            }
        }
        return best
    }

    /// Where a moment of his day can begin out of the film of `place`, from `moment` on: at the first rest in a posture in which it finds him. nil: he has no
    /// such moment, or never rests so in this film.
    func turn(to name: DrawnFilm.Moment.Name, from place: DrawnFilmPlace, after moment: Int) -> (at: Int, place: DrawnFilmPlace)? {
        let found: [(at: Int, place: DrawnFilmPlace)] = Self.postures.compactMap { posture in
            guard let turn = calm(in: place, from: moment, posture: posture) else { return nil }
            let begins: DrawnFilmPlace? = self.place(in: .moment(name, from: posture), resting: posture, for: .posture(name.to), at: turn.at)
            return begins.map { (turn.at, $0) }
        }
        return found.min { $0.at < $1.at }
    }

    /// The place in `film` at which he rests in `posture` at `moment` and goes on to `aim` soon: another one at another hour of the day, and one in which
    /// he rests long enough for a late system before any other.
    func place(in film: Film, resting posture: Posture, for aim: Aim, at moment: Int) -> DrawnFilmPlace? {
        let door = Door(film: film, from: posture, aim: aim)
        guard let channel = channels[film], let playing = films[channel], let all = doors[door], let least = least[door] else { return nil }
        let soon: [Entrance] = all.filter { $0.wait <= least + Self.slack }
        let long: [Entrance] = soon.filter { $0.rest.end - Self.restsOn >= $0.rest.at + Self.settled }
        let good: [Entrance] = long.isEmpty ? soon : long
        let hour: Int = playing.tenth(moment)
        guard let entrance = good.first(where: { $0.rest.at >= hour }) ?? good.first else { return nil }
        return place(in: channel, of: playing, resting: entrance.rest, at: moment)
    }

    /// The place at which somebody who rests in `posture` at `moment` is on the way to `aim`; nil: no film leads there from it.
    func place(to aim: Aim, from posture: Posture, at moment: Int) -> DrawnFilmPlace? {
        legs(to: aim)[posture].flatMap { place(in: $0.film, resting: posture, for: $0.aim, at: moment) }
    }

    /// The place in a film of his day, a seat's before any other, from which he gets to a stand in which an entry may change `wait` tenths after
    /// `moment`; nil: he never stands for so long.
    func place(standingAfter wait: Int, at moment: Int) -> DrawnFilmPlace? {
        for doing in [DrawnFilmDoing.seat, .seatTired, .walk, .walkTired] {
            let channel: String = doing.rawValue
            guard let film = films[channel], let stand = rests[channel]?.first(where: { $0.posture == .stand }) else { continue }
            return DrawnFilmPlace(channel: channel, of: film, at: stand.open.lowerBound - wait, now: moment)
        }
        return nil
    }

    private func place(
        in channel: String, of film: DrawnFilm.Channel, resting rest: Rest, for long: Int = restsOn, at moment: Int
    ) -> DrawnFilmPlace {
        DrawnFilmPlace(channel: channel, of: film, at: max(rest.at + Self.settled, rest.end - long), now: moment)
    }

    /// Where the film of `doing` begins for somebody who has seen nothing of him yet: he is under way, or about to do something; another place at
    /// another hour of the day.
    func beginning(of doing: DrawnFilmDoing, at moment: Int) -> DrawnFilmPlace? {
        let channel: String = doing.rawValue
        guard let film = films[channel], let first = film.parts.first else { return nil }
        let hour: Int = film.tenth(moment)
        func after<Found>(_ all: [Found], _ at: (Found) -> Int) -> Found? { all.first { at($0) >= hour } ?? all.first }
        let home: [Rest] = (rests[channel] ?? []).filter { $0.posture == doing.rest }
        if let rest = after(home, { $0.at }) { return place(in: channel, of: film, resting: rest, for: Self.waits, at: moment) }
        let under: DrawnFilm.Part = after(film.parts.filter { doing.isDone(in: $0) }, { $0.at }) ?? first
        return DrawnFilmPlace(channel: channel, of: film, at: under.at, now: moment)
    }
}
