import Foundation
import SceneEngine
import SceneRendering
import VitalsCore
@testable import WidgetCore

/// What stands on the widget at a moment: who, in which picture, over which ground. Two that are the same picture are equal, whichever film they are
/// from: a rest is its posture, and the steady walk the picture of its round.
struct FilmSight: Hashable, CustomStringConvertible {
    let age: FigureAgeLevel
    let him: String
    let ground: String
    /// Whether one picture stands there for a while.
    let rests: Bool

    var description: String { "\(age.rawValue) \(him) over \(ground)" }

    init(_ entry: DrawnFilmEntry, at moment: Int, in film: DrawnFilm) {
        switch entry.shows {
        case .still(let posture):
            (age, him, ground, rests) = (entry.age, posture.rawValue, "0", true)
        case .nobody(let until):
            (age, him, ground, rests) = (entry.age, moment < until ? "nobody" : "stand", "0", true)
        case .changes(let change):
            // The one who leaves stands there, and at the end the one who comes; what is between `DrawnFilmChangeTests` looks at.
            guard let crossing = film.crossing(change, to: entry.age) else {
                (age, him, ground, rests) = (entry.age, "nothing", "0", false)
                return
            }
            let isBegun: Bool = moment >= change.begins + 8
            let isOver: Bool = moment >= crossing.ends - 7
            age = isBegun ? entry.age : change.leaves
            (him, ground, rests) = isBegun && !isOver ? ("changes \(moment - change.begins)", "0", false) : ("stand", "0", true)
        case .film(let place):
            age = entry.age
            guard let channel = film.channel(entry.age, place.channel), let index = channel.part(at: place.passed(at: moment)) else {
                (him, ground, rests) = ("nothing", "0", false)
                return
            }
            let part: DrawnFilm.Part = channel.parts[index]
            let tenth: Int = channel.tenth(place.passed(at: moment))
            let here: String = "\(place.channel) \(tenth)"
            rests = part.rest != nil
            if let posture = part.rest {
                him = posture.rawValue
            } else if part.goesRound, !part.walks, let step = part.step(at: tenth) {
                him = "\(part.name.isEmpty ? "walk" : part.name) \(step)"
            } else {
                him = part.kind == .nobody ? "nobody" : here
            }
            let strip: Int = film.ages[entry.age]?.ground?.strip ?? 0
            ground = channel.moves ? part.ground(at: tenth, strip: strip).map(String.init) ?? here : "0"
        }
    }
}

/// What is wrong with a timeline of the widget's, in words.
enum FilmTrouble {
    /// How long the picture has to stand on both sides of a change (tenths): the system holds it for some tenths of a second there.
    static let quiet = 7
    /// How many timers an entry may have, and how many while somebody goes and somebody else comes (the plan, section 6).
    static let timers = 120
    static let timersOfAChange = 260

    /// Every change of entry that could be seen, every lane that leaves its hours, and a timeline that is too much for the widget.
    static func of(_ entries: [DrawnFilmEntry], in film: DrawnFilm, weight: DrawnFigureWeight = .whole, touched: Bool = false) -> [String] {
        var found: [String] = []
        let atMost: Int = switch weight {
        case .whole: touched ? 600 : 800
        case .stillGround: touched ? 360 : 420
        // (And the shutter under which somebody else comes.)
        case .oneEntry: 61
        }
        for (one, next) in zip(entries, entries.dropFirst()) {
            let before: [FilmSight] = (next.at - quiet...next.at).map { FilmSight(one, at: $0, in: film) }
            let after: [FilmSight] = (next.at..<next.at + quiet).map { FilmSight(next, at: $0, in: film) }
            let sights: Set<FilmSight> = Set(before + after)
            // Where a phone does not draw the whole the road is empty between two people for two seconds: each of them stands there. The next one does from
            // then on, however late the system is with that one's own entry.
            let isEmpty: [Bool] = [one, next].map { if case .nobody = $0.shows { true } else { false } }
            if isEmpty[0] != isEmpty[1] {
                let other: Set<FilmSight> = Set(isEmpty[0] ? after + [0, 1, 600, 36_000].map { FilmSight(one, at: next.at + $0, in: film) } : before)
                let stands: Bool = other.count == 1 && other.first?.rests == true && other.first?.ground == "0"
                if !stands || one.age == next.age && isEmpty[1] { found.append("\(next.at): \(sights.map(\.description).sorted())") }
                if isEmpty[0], !(1...20).contains(next.at - one.at) { found.append("\(one.at): nobody for \(next.at - one.at) tenths") }
                continue
            }
            // An answer takes over in the same picture over the same ground: a step of the walk, or a rest. When it comes and goes is its own affair.
            let answers: [Bool] = [one, next].map { entry in entry.place.flatMap { film.ages[entry.age]?.busy($0, at: entry.at) } != nil }
            if answers[1], before.last == after.first { continue }
            // (A timeline made while somebody comes begins with what is left of that; and one made just before the day changes, with what was there until then.)
            let isLeft: Bool = one == entries.first && next.at - one.at <= DrawnFilmLife.soon
            let isShort: Bool = if case .changes = one.shows { true } else { answers[0] || isLeft }
            if next.at - one.at < 50, !isShort { found.append("\(next.at): an entry \(next.at - one.at) tenths after the one before it") }
            if sights.count != 1 || sights.first?.rests != true { found.append("\(next.at): \(sights.map(\.description).sorted())") }
            if let late = lateAtMost(one, next, in: film) { found.append("\(next.at): one sees the change where it comes \(late) tenths late") }
        }
        for (index, entry) in entries.enumerated() {
            let after: DrawnFilmEntry? = index + 1 < entries.count ? entries[index + 1] : nil
            switch entry.shows {
            case .still: if after != nil { found.append("\(entry.at): he stands still and something comes after it") }
            case .nobody(let until): if after?.at != until || after?.age != entry.age || after?.place == nil { found.append("\(entry.at): nobody comes") }
            case .changes(let change):
                let ends: Int? = film.crossing(change, to: entry.age)?.ends
                if ends == nil || after?.at != ends || after?.age != entry.age || after?.place == nil { found.append("\(entry.at): the change has no end") }
            case .film: break
            }
            guard let place = entry.place else { continue }
            guard let channel = film.channel(entry.age, place.channel) else { return found + ["\(entry.at): there is no \(place.channel)"] }
            if place.passed(at: entry.at) < 10 { found.append("\(entry.at): \(place.passed(at: entry.at)) tenths into the film, in another lane's hours") }
            let goes: Int = index + 1 < entries.count ? entries[index + 1].at : .max
            if goes >= place.origin + channel.hours * 36_000 { found.append("\(entry.at): his lanes leave their hours before the next entry") }
            // What is begun is brought to its end, in the rest it ends in: what comes after that in its film is another answer, or another moment.
            if let ends = film.ages[entry.age]?.busy(place, at: entry.at) {
                let rest: Int = channel.part(at: place.passed(at: ends)).map { channel.parts[$0].length } ?? 0
                // (Who gets up in the morning may go as soon as he stands, if somebody else comes there: what is seen at that change is looked at above.)
                let isLeft: Bool = after.map { $0.age != entry.age && $0.place == nil && goes < ends } ?? false
                let isEnded: Bool = after?.place != nil && goes < ends + rest
                if !isEnded, !isLeft { found.append("\(entry.at): what he begins in \(place.channel) has no end") }
                // However late the system is with what comes after it, for thirteen seconds he only rests on: nobody has touched him again.
                if isEnded, ends + rest - goes < 130 { found.append("\(entry.at): in \(ends + rest - goes) tenths he begins it anew") }
            }
            let isEven: Bool = index == 0 || place.passed(at: entry.at) < 10 + channel.length
            if !isEven { found.append("\(entry.at): lanes older than they need to be") }
        }
        if entries.last?.place != nil { found.append("nothing stands still at the end") }
        let timers: [Int] = entries.map { film.timers(of: $0, weight) }
        if timers.reduce(0, +) > atMost { found.append("\(timers) timers") }
        for (entry, count) in zip(entries, timers) {
            let isAChange: Bool = if case .changes = entry.shows { true } else { false }
            if count > (isAChange ? timersOfAChange : Self.timers) { found.append("\(entry.at): an entry of \(count) timers") }
        }
        return found
    }

    /// How late an entry may come and nobody sees it, if that is less than it ought to be: three seconds where he sits or sleeps. nil: it is long enough.
    /// (A stand lasts a second and a half, and the rest in which a moment of the day begins two. And of a film in which he never rests for so long nothing
    /// more can be had.)
    private static func lateAtMost(_ one: DrawnFilmEntry, _ next: DrawnFilmEntry, in film: DrawnFilm) -> Int? {
        guard let place = next.place, let old = one.place, let playing = film.channel(next.age, place.channel), let played = film.channel(one.age, old.channel),
              let posture = film.rest(next.age, next.shows, from: next.at, until: next.at + 1), posture != .stand
        else { return nil }
        let isOfTheDay: Bool = DrawnFilmDoing(rawValue: place.channel) != nil
        let rest: Int = playing.part(at: place.passed(at: next.at)).map { playing.parts[$0].end - playing.tenth(place.passed(at: next.at)) } ?? 0
        let hasLong: Bool = played.parts.contains { $0.rest == posture && $0.place == 0 && $0.length >= 37 }
        let least: Int = hasLong ? isOfTheDay ? 30 : min(30, rest) : quiet
        return (0..<least).first { FilmSight(one, at: next.at + $0, in: film) != FilmSight(next, at: next.at + $0, in: film) }
    }

    /// A timeline in a few words, for a test that fails: when each entry begins, in tenths after the first, who is there, and in what.
    static func told(_ entries: [DrawnFilmEntry]) -> String {
        entries.map { entry in
            let what: String = switch entry.shows {
            case .film(let place): "\(place.channel) \(place.passed(at: entry.at))"
            case .still(let posture): "still \(posture.rawValue)"
            case .changes(let change): "after \(change.leaves.rawValue) from \(change.begins - entry.at)"
            case .nobody(let until): "nobody until \(until - entry.at)"
            }
            return "\(entry.at - (entries.first?.at ?? 0)) \(entry.age.rawValue) \(what)"
        }.joined(separator: "; ")
    }

    /// What stands on the widget at a moment of a timeline.
    static func sight(_ entries: [DrawnFilmEntry], at moment: Int, in film: DrawnFilm) -> FilmSight? {
        entries.last { $0.at <= moment }.map { FilmSight($0, at: moment, in: film) }
    }

    /// Where a timeline shows something else than the one before it while that one may still be on the screen: for three seconds after it is made, or for
    /// as long as `tenths` has it.
    static func between(_ before: [DrawnFilmEntry], _ after: [DrawnFilmEntry], in film: DrawnFilm, _ tenths: Range<Int>? = nil) -> [String] {
        guard let first = after.first, let old = before.last(where: { $0.at <= first.at }) else { return ["there is nothing to go on from"] }
        for moment in tenths ?? first.at..<first.at + DrawnFilmLife.soon {
            // (In the last picture of a timeline he stays for good. Out of that he goes on to do something: soon where he stands, and a moment of the day
            // begins in a rest of two seconds.)
            if let was = before.last(where: { $0.at <= moment }), case .still(let posture) = was.shows {
                let isAMoment: Bool = after.last { $0.at <= moment }?.place?.channel == "moments"
                let stays: Int = posture == .stand ? quiet : isAMoment ? 17 : DrawnFilmLife.soon
                if moment >= max(was.at, first.at) + stays { break }
            }
            let sights: [FilmSight?] = [before, after].map { sight($0, at: moment, in: film) }
            if sights[0] != sights[1] {
                return ["\(moment - first.at) tenths after \(first.at): \(sights.map { $0?.description ?? "nothing" }.joined(separator: ", then "))"]
            }
        }
        // (What was due just then may be taken along a little sooner.)
        let scenes: [DrawnFilmLook.Scene] = [old.look.scene] + before.filter { $0.at > first.at && $0.at <= first.at + DrawnFilmLife.soon }.map(\.look.scene)
        return scenes.contains(first.look.scene) ? [] : ["\(first.at): another picture round him at once"]
    }
}

// MARK: - A day as the app tells it

/// What becomes true in some days, and since when the app knows it: the pictures a widget is given at any moment of them.
struct FilmStory {
    /// How much of a road a medium widget of the largest size shows, which shows the most.
    static func edges(_ film: DrawnFilm) -> @Sendable (SlopeTier) -> DrawnFilmEdges {
        { film.edges(canvas: .systemMedium, slope: $0, size: CGSize(width: 364, height: 170)) }
    }

    struct Fact {
        let picture: SceneWidgetEntry
        let knownFrom: Date
        var at: Date { picture.date }
    }

    var facts: [Fact] = []
    var bedtime: Date?
    /// The nights the app has heard of: when the person got up, and when the day's picture was made of it.
    var nights: [(wokeAt: Date, settledAt: Date)] = []

    static func picture(
        _ posture: Posture = .walking, age: FigureAgeLevel? = .middle, last: FigureAgeLevel? = nil, spirit: SpiritBand = .steady, recovering: Bool = false,
        focusActive: Bool = false, weather: Weather = .clear, slope: SlopeTier = .steady, at date: Date = Fixture.at(hour: 10)
    ) -> SceneWidgetEntry {
        let parameters = SceneParameters(
            slopeTier: slope, position: 0.4, projectedPosition: nil, weather: weather, body: .level, spirit: spirit.spirit, posture: posture,
            keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "Take a 25-min walk", ageLine: "", sceneVersion: SceneEngine.version,
            figureAge: age, lastFigureAge: last, recovering: recovering
        )
        return SceneWidgetEntry(
            date: date, parameters: parameters, showsAgeLine: false, focusActive: focusActive, focusTimer: nil, placeholder: nil
        ).pictured
    }

    /// The pictures the widget is given at `now`: the one that stands, and those the app knows of ahead.
    func timeline(at now: Date) -> SceneWidgetTimeline {
        let known: [Fact] = facts.filter { $0.knownFrom <= now }
        let standing: Fact? = known.last { $0.at <= now }
        let ahead: [SceneWidgetEntry] = known.filter { $0.at > now }.map(\.picture)
        let night: (wokeAt: Date, settledAt: Date)? = nights.last { $0.settledAt <= now }
        return SceneWidgetTimeline(
            entries: (standing.map { [$0.picture] } ?? [.placeholder(.noScene, at: now)]) + ahead, policy: .atEnd,
            morningEnds: night?.settledAt.addingTimeInterval(4 * 3_600),
            person: SceneWidgetPersonDay(bedtime: bedtime, settledAt: night?.settledAt, wokeAt: night?.wokeAt)
        )
    }

    /// The moments at which the app has something new and asks for a timeline.
    func news(after start: Date, until end: Date) -> [Date] { Set(facts.map(\.knownFrom)).filter { $0 > start && $0 < end }.sorted() }

    /// Days made up by a die: in each a new picture in the morning, mostly at seven and mostly out of the night's record, and after that now and then another
    /// sky, another thing to do, more energy or less, or no age; some of it known hours ahead, some only when it happens; and from four in the morning on a
    /// picture that waits.
    static func made(up seed: UInt64, days: Int) -> FilmStory {
        var dice = DrawnFilmSeen.Dice(state: seed)
        var story = FilmStory()
        var age: FigureAgeLevel = FigureAgeLevel.allCases.randomElement(using: &dice) ?? .child
        story.bedtime = Bool.random(using: &dice) ? Fixture.at(day: -1, hour: Double.random(in: 21...25, using: &dice)) : nil
        for day in 0..<days {
            let slope: SlopeTier = SlopeTier.allCases.randomElement(using: &dice) ?? .steady
            let isEarlyOrLate: Bool = Int.random(in: 0..<4, using: &dice) == 0
            var hour: Double = isEarlyOrLate ? Double.random(in: 4.2...11.9, using: &dice) : 7 + Double.random(in: 0..<0.9, using: &dice)
            let morning: Date = Fixture.at(day: day, hour: hour)
            if Int.random(in: 0..<5, using: &dice) > 0 {
                story.nights.append((wokeAt: morning.addingTimeInterval(-Double.random(in: 60...4_000, using: &dice)), settledAt: morning))
            }
            var isFirst = true
            while hour < 23.5 {
                let doing: Posture = [.walking, .walking, .walking, .walking, .standing, .reading, .resting, .running].randomElement(using: &dice) ?? .walking
                let date: Date = Fixture.at(day: day, hour: hour)
                let isUnknown: Bool = Int.random(in: 0..<6, using: &dice) == 0
                let picture: SceneWidgetEntry = picture(
                    doing, age: isUnknown ? nil : age, spirit: SpiritBand.allCases.randomElement(using: &dice) ?? .steady, recovering: Int.random(in: 0..<8, using: &dice) == 0,
                    focusActive: Int.random(in: 0..<8, using: &dice) == 0, weather: Weather.allCases.randomElement(using: &dice) ?? .clear, slope: slope, at: date
                )
                let isForeseen: Bool = !isFirst && Bool.random(using: &dice)
                let known: Date = isForeseen ? max(morning, date.addingTimeInterval(-Double.random(in: 1...5, using: &dice) * 3_600)) : date
                story.facts.append(Fact(picture: picture, knownFrom: min(known, date)))
                isFirst = false
                hour += Double.random(in: 0.05...3, using: &dice)
                if Int.random(in: 0..<5, using: &dice) == 0 { age = FigureAgeLevel.allCases.randomElement(using: &dice) ?? age }
            }
            let waits: SceneWidgetEntry = .placeholder(.stale, at: Fixture.at(day: day + 1, hour: 4))
            story.facts.append(Fact(picture: waits, knownFrom: morning))
        }
        story.facts.sort { $0.at < $1.at }
        return story
    }
}
