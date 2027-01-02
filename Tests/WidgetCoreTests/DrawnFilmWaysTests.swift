import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// Where an entry may change in a film, and how he gets from one thing to the next by himself (1 January 2027,
/// docs/plans/2027-01-01-widget-film.md, 3.3).
@Suite("The widget's film: his ways")
struct DrawnFilmWaysTests {
    private static let film: DrawnFilm = MadeUpFilm.film
    private static let now = 17_988_264_000

    private static func place(_ age: FigureAgeLevel, _ channel: String, at tenth: Int) throws -> DrawnFilmPlace {
        DrawnFilmPlace(channel: channel, of: try #require(film.channel(age, channel)), at: tenth, now: now)
    }

    /// Whether the picture stands for so long before `tenth` and after it, over the ground that is the same at every rest.
    private static func isQuiet(_ channel: DrawnFilm.Channel, _ tenth: Int, before: Int = 7, after: Int = 7) -> DrawnFilm.Posture? {
        guard let index = channel.part(at: tenth) else { return nil }
        let part: DrawnFilm.Part = channel.parts[index]
        let inside: Int = channel.tenth(tenth) - part.at
        guard let rest = part.rest, part.place == 0, inside >= before, part.length - inside >= after else { return nil }
        return rest
    }

    /// Whether he comes into a film at a rest in `posture` that lasts long enough for a late system: three seconds more where he sits or sleeps. A stand, and
    /// the rest in which a moment of the day begins, are shorter, and he comes in at their beginning.
    private static func isEntered(_ film: DrawnFilm.Channel, _ tenth: Int, in posture: DrawnFilm.Posture, isOfTheDay: Bool) -> Bool {
        let length: Int = film.part(at: tenth).map { film.parts[$0].length } ?? 0
        return isQuiet(film, tenth, before: 2, after: isOfTheDay && posture != .stand ? 30 : min(30, length - 2)) == posture
    }

    @Test("the next turn in a film is the first tenth at which the picture has stood for seven tenths and will for seven more, from every tenth of every film", arguments: FigureAgeLevel.allCases)
    func turns(age: FigureAgeLevel) throws {
        let ways = DrawnFilmWays(try #require(Self.film.ages[age]))
        for (name, channel) in try #require(Self.film.ages[age]?.channels) where !channel.parts.isEmpty {
            // Backwards through two rounds of the film: where the next one is.
            var next: Int?
            for tenth in stride(from: 2 * channel.length + 9, through: 10, by: -1) {
                if Self.isQuiet(channel, tenth) != nil { next = tenth }
                guard tenth < channel.length + 10, tenth % 7 == 3 || tenth < 60 || next == tenth, let next else { continue }
                let place = DrawnFilmPlace(channel: name, origin: Self.now - tenth)
                let turn = try #require(ways.turn(in: place, from: Self.now))
                #expect(turn.at - Self.now == next - tenth, "\(age) \(name) at \(tenth)")
                #expect(Self.isQuiet(channel, next) == turn.rest.posture, "\(age) \(name) at \(tenth)")
            }
        }
    }

    @Test("from everything he can do to everything else, from every answer and every moment: through two other films at the most, each change in one picture that stands in both, for three seconds more where he sits or sleeps, and none later than six minutes", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func ways(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let him: DrawnFilm.Age = try #require(played.film.ages[age])
        let ways = DrawnFilmWays(him)
        for (from, channel) in him.channels where !channel.parts.isEmpty {
            for doing in DrawnFilmDoing.allCases {
                let goal: DrawnFilmDoing = try #require(him.film(of: doing))
                for tenth in stride(from: 10, to: channel.length + 10, by: 97) where from != goal.rawValue {
                    var place = DrawnFilmPlace(channel: from, origin: Self.now - tenth)
                    var moment: Int = Self.now
                    var turns = 0
                    let what = "\(age): from \(from) at \(tenth) to \(doing)"
                    while place.channel != goal.rawValue, turns < 5 {
                        // (What he has begun he brings to its end.)
                        let free: Int = him.busy(place, at: moment) ?? moment
                        let (turn, next) = try #require(ways.next(from: place, after: free, to: .doing(goal)), "\(what)")
                        let leg: DrawnFilmWays.Leg = try #require(next, "\(what)")
                        #expect(turn.at >= free && turn.at - free <= 3_600, "\(what): \(turn.at - free) tenths")
                        let here: DrawnFilm.Channel = try #require(him.channels[place.channel])
                        #expect(Self.isQuiet(here, place.passed(at: turn.at)) == turn.rest.posture, "\(what)")
                        // (The rest an answer or a moment ends in is taken as it is.)
                        let isLong: Bool = him.channels[place.channel]?.parts.contains { $0.rest == turn.rest.posture && $0.place == 0 && $0.length >= 37 } ?? false
                        if isLong, turn.rest.posture != .stand, DrawnFilmDoing(rawValue: place.channel) != nil {
                            #expect(Self.isQuiet(here, place.passed(at: turn.at), after: 30) != nil, "\(what)")
                        }
                        place = try #require(ways.place(in: leg.film, resting: turn.rest.posture, for: leg.aim, at: turn.at), "\(what)")
                        let there: DrawnFilm.Channel = try #require(him.channels[place.channel])
                        let isOfTheDay: Bool = DrawnFilmDoing(rawValue: place.channel) != nil
                        #expect(Self.isEntered(there, place.passed(at: turn.at), in: turn.rest.posture, isOfTheDay: isOfTheDay), "\(what)")
                        #expect(place.passed(at: turn.at) >= 10, "\(what)")
                        moment = turn.at
                        turns += 1
                    }
                    #expect(place.channel == goal.rawValue && turns <= 3, "\(what): \(turns) turns")
                    // And there he does it soon: he gets up and sets off, or sits or sleeps already. (The older man goes a few steps before he sits down.)
                    let film: DrawnFilm.Channel = try #require(him.channels[goal.rawValue])
                    let soon: Int? = (0...600).first { ahead in
                        film.part(at: place.passed(at: moment + ahead)).map { goal.isDone(in: film.parts[$0]) } ?? false
                    }
                    #expect(soon ?? 600 <= 300, "\(what): \(soon ?? 600) tenths")
                }
            }
        }
    }

    @Test("out of one posture into another whatever he does then, and no film where none leads there")
    func postures() throws {
        let him: DrawnFilm.Age = try #require(Self.film.ages[.old])
        let ways = DrawnFilmWays(him)
        // Asleep, and somebody else is to come: he wakes and gets up, and there he stands, before he sets off.
        let asleep: DrawnFilmPlace = try Self.place(.old, "sleep", at: 60)
        let (wakes, up) = try #require(ways.next(from: asleep, after: Self.now, to: .posture(.stand)))
        let isUp: DrawnFilmWays.Film = .moment(.up, from: .sleep)
        #expect(wakes.rest.posture == .sleep && up == DrawnFilmWays.Leg(film: isUp, aim: .posture(.stand), cost: up?.cost ?? 0))
        let waking: DrawnFilmPlace = try #require(ways.place(in: isUp, resting: .sleep, for: .posture(.stand), at: wakes.at))
        let stands: Int = try #require(him.stands(waking, at: wakes.at))
        let (here, more) = try #require(ways.next(from: waking, after: stands, to: .posture(.stand)))
        #expect(here.rest.posture == .stand && more == nil && here.at == stands + 7 && here.at - wakes.at < 150)
        // To a tired day he gets up in the other way, and where the film has only one of them, in that.
        func films(_ age: DrawnFilm.Age, _ doing: DrawnFilmDoing) -> DrawnFilmWays.Film? {
            DrawnFilmWays(age).waking(to: doing).next(from: asleep, after: Self.now, to: .doing(doing))?.leg?.film
        }
        let short: DrawnFilmWays.Film = .moment(.upShort, from: .sleep)
        let often = DrawnFilm.Age(tall: him.tall, channels: him.channels, moments: him.moments.filter { $0.name != .upShort }, ground: him.ground)
        #expect(films(him, .walk) == isUp && films(him, .seat) == isUp && films(him, .walkTired) == short && films(him, .seatTired) == short)
        #expect(films(often, .walkTired) == isUp)
        // A film in which nobody ever wakes: no way leads from it.
        let sleeper = DrawnFilm.Age(tall: him.tall, channels: him.channels.filter { $0.key == "sleep" || $0.key == "sleepAnswers" })
        let none = DrawnFilmWays(sleeper)
        #expect(none.next(from: asleep, after: Self.now, to: .posture(.stand)) == nil && none.place(to: .doing(.walk), from: .seat, at: Self.now) == nil)
        #expect(none.beginning(of: .walk, at: Self.now) == nil && none.beginning(of: .sleep, at: Self.now) != nil)
    }

    @Test("he begins where he does what the day wants, at another place of the film at another hour, and never in another lane's hours", arguments: FigureAgeLevel.allCases)
    func beginnings(age: FigureAgeLevel) throws {
        let him: DrawnFilm.Age = try #require(Self.film.ages[age])
        let ways = DrawnFilmWays(him)
        for doing in DrawnFilmDoing.allCases {
            let goal: DrawnFilmDoing = try #require(him.film(of: doing))
            let film: DrawnFilm.Channel = try #require(him.channels[goal.rawValue])
            var places: Set<Int> = []
            for minute in 0..<60 {
                let moment: Int = Self.now + minute * 617
                let place: DrawnFilmPlace = try #require(ways.beginning(of: goal, at: moment))
                let passed: Int = place.passed(at: moment)
                places.insert(film.tenth(passed))
                #expect(passed >= 10 && passed < film.length + 10)
                #expect(film.part(at: passed).map { goal.isDone(in: film.parts[$0]) } == true, "\(age) \(goal)")
            }
            #expect(places.count > 1 || goal == .run, "\(age) \(goal)")
        }
    }
}
