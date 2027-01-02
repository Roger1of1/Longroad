import Foundation
import VitalsCore
@testable import WidgetCore

/// What a phone shows of the people in a change of the person, worked out from their timers alone as the plan has it
/// (docs/plans/2027-01-01-widget-film.md, 3.5 and section 5): a timer writes a text, a font makes a picture or a square of it. Nothing here is the
/// engine's own arithmetic.
///
/// Times are milliseconds since 1970, as in `DrawnFilmSeen`.
struct DrawnFilmPeopleSeen {
    /// Somebody on the road: in which picture, and how far along it from the place where the widget's person stands (pixels of the film).
    struct One: Hashable, CustomStringConvertible {
        let age: FigureAgeLevel
        let picture: String
        let x: Int
        var description: String { "\(age.rawValue) \(picture) at \(x)" }
    }

    /// Someone who is seen from a moment until another.
    struct Sight { let one: One; let from: Int; let until: Int }

    let sights: [Sight]
    /// What is wrong with the texts themselves, in words.
    private(set) var troubles: [String] = []

    /// Everybody in `shown` between two moments, each timer as late as `late` says.
    init(_ shown: DrawnFilmShown, in film: DrawnFilm, from: Int, until: Int, late: DrawnFilmSeen.Late, seed: UInt64 = 1) {
        var dice = DrawnFilmSeen.Dice(state: seed)
        var sights: [Sight] = []
        for person in shown.people {
            func timer(_ date: Int) -> DrawnFilmSeen.Timer { DrawnFilmSeen.Timer(date, from: from, until: until, late: late, dice: &dice) }
            let shutters: [DrawnFilmSeen.Timer] = person.shutters.map(timer)
            let isOpen: [[Bool]] = shutters.map { $0.texts.map { Self.isFull($0, film.once) } }
            switch person.play {
            case .shadow: continue
            case .still(let character):
                let posture: DrawnFilm.Posture? = person.channel.stills.first { $0.value == character }?.key
                let one = One(age: person.age, picture: posture?.rawValue ?? "nothing", x: person.along)
                sights += Self.open(shutters.map(\.changes), isOpen, from, until) { _ in one }
            case .once(let date):
                let picture: DrawnFilmSeen.Timer = timer(date)
                let ones: [One?] = picture.texts.map { Self.picture($0, of: person, in: film) }
                let isThere: [Bool] = Array(repeating: true, count: picture.texts.count)
                sights += Self.open(shutters.map(\.changes) + [picture.changes], isOpen + [isThere], from, until) { at in at.last.flatMap { ones[$0] } }
            case .lanes(let lanes):
                let channels: [String: DrawnFilm.Channel] = film.ages[person.age]?.channels ?? [:]
                let seen = DrawnFilmSeen.sights(of: lanes, in: channels, from: from, until: until, late: [late, late, late], seed: seed &+ 7)
                for sight in seen {
                    guard let channel = channels[sight.channel], let index = channel.part(at: sight.tenth) else { continue }
                    guard channel.parts[index].kind != .nobody else { continue }
                    let one = One(age: person.age, picture: "\(sight.channel) \(sight.tenth)", x: 0)
                    sights.append(Sight(one: one, from: sight.from, until: sight.until))
                }
            }
        }
        self.sights = sights
    }

    func seen(at moment: Int) -> Set<One> { Set(sights.filter { $0.from <= moment && moment < $0.until }.map(\.one)) }

    /// Every moment at which something changes.
    var moments: [Int] { Set(sights.flatMap { [$0.from, $0.until] }).sorted() }

    /// The square of the shutter for what is seen once: in one second of its timer, and from one on up to another.
    private static func isFull(_ text: String, _ once: DrawnFilm.Once?) -> Bool {
        let numbers: [Int] = text.split(separator: ":").compactMap { Int($0) }
        guard let once, numbers.count == 3 else { return false }
        let seconds: Int = numbers[0] * 3_600 + numbers[1] * 60 + numbers[2]
        return seconds == once.second || (once.from..<once.until).contains(seconds)
    }

    /// The single picture a font shows for a text, and where on the road it is seen: the tile lies at its own picture's place, and the picture
    /// before it stands in the tile where that one stood.
    private static func picture(_ text: String, of person: DrawnFilmShown.Person, in film: DrawnFilm) -> One? {
        let numbers: [Int] = text.split(separator: ":").compactMap { Int($0) }
        guard numbers.count == 3, person.channel.allHours.contains(numbers[0]), let passage = film.ages[person.age]?.passage else { return nil }
        let value: Int = numbers[1] * 60 + numbers[2]
        for (name, way) in ways(of: passage) where (way.first..<way.first + 2 * way.x.count).contains(value) {
            let index: Int = (value - way.first) / 2
            guard way.x[index] == person.along else { return One(age: person.age, picture: "\(name) \(index) in another's place", x: person.along) }
            if (value - way.first) % 2 == 1 { return One(age: person.age, picture: "\(name) \(index)", x: way.x[index]) }
            if index > 0 { return One(age: person.age, picture: "\(name) \(index - 1)", x: way.x[index - 1]) }
            return name == "walkOut" || name.hasPrefix("behind") ? One(age: person.age, picture: "stand", x: 0) : nil
        }
        return One(age: person.age, picture: "nothing", x: person.along)
    }

    static func ways(of passage: DrawnFilm.Passage) -> [(name: String, way: DrawnFilm.Passage.Pictures)] {
        let named: [(String, DrawnFilm.Passage.Pictures?)] = [("walkOut", passage.walkOut), ("walkIn", passage.walkIn), ("comeUp", passage.comeUp)]
        return named.compactMap { name, way in way.map { (name, $0) } } + passage.behind.map { ("behind the \($0.key.rawValue)", $0.value) }
    }

    /// The stretches in which all of some timers are open, and what stands there. `changes`: the moments at which each one's text changes; `what`: by
    /// the number of the text each of them shows.
    private static func open(_ changes: [[Int]], _ isOpen: [[Bool]], _ from: Int, _ until: Int, _ what: ([Int]) -> One?) -> [Sight] {
        var sights: [Sight] = []
        let moments: [Int] = Set(changes.flatMap { $0 } + [from, until]).filter { $0 >= from && $0 <= until }.sorted()
        var at: [Int] = changes.map { _ in 0 }
        for (moment, next) in zip(moments, moments.dropFirst()) {
            for which in changes.indices {
                while at[which] + 1 < changes[which].count, changes[which][at[which] + 1] <= moment { at[which] += 1 }
            }
            guard zip(isOpen, at).allSatisfy({ $0[$1] }), let one = what(at) else { continue }
            if let last = sights.last, last.until == moment, last.one == one {
                sights[sights.count - 1] = Sight(one: one, from: last.from, until: next)
            } else {
                sights.append(Sight(one: one, from: moment, until: next))
            }
        }
        return sights
    }
}
