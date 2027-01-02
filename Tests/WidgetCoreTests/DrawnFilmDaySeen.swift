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
        age = entry.age
        switch entry.shows {
        case .still(let posture):
            (him, ground, rests) = (posture.rawValue, "0", true)
        case .film(let place):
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

    /// Every change of entry that could be seen, every lane that leaves its hours, and a timeline that is too much for the widget.
    static func of(_ entries: [DrawnFilmEntry], in film: DrawnFilm, atMost: Int = 800) -> [String] {
        var found: [String] = []
        for (one, next) in zip(entries, entries.dropFirst()) {
            let before: [FilmSight] = (next.at - quiet...next.at).map { FilmSight(one, at: $0, in: film) }
            let after: [FilmSight] = (next.at..<next.at + quiet).map { FilmSight(next, at: $0, in: film) }
            let sights: Set<FilmSight> = Set(before + after)
            // An answer takes over in the same picture over the same ground: a step of the walk, or a rest. When it comes and goes is its own affair.
            let answers: [Bool] = [one, next].map { entry in entry.place.flatMap { film.ages[entry.age]?.busy($0, at: entry.at) } != nil }
            if answers[1], before.last == after.first { continue }
            if next.at - one.at < 50, !answers[0] { found.append("\(next.at): an entry \(next.at - one.at) tenths after the one before it") }
            // (Until the change of the person is played, the next one stands where the last one stood.)
            let isAnother: Bool = one.age != next.age && Set(before).count == 1 && Set(after).count == 1
                && [before, after].allSatisfy { $0.first?.him == "stand" && $0.first?.ground == "0" }
            if isAnother { continue }
            if sights.count != 1 || sights.first?.rests != true { found.append("\(next.at): \(sights.map(\.description).sorted())") }
        }
        for (index, entry) in entries.enumerated() {
            guard let place = entry.place else {
                if index + 1 != entries.count { found.append("\(entry.at): he stands still and something comes after it") }
                continue
            }
            guard let channel = film.channel(entry.age, place.channel) else { return found + ["\(entry.at): there is no \(place.channel)"] }
            if place.passed(at: entry.at) < 10 { found.append("\(entry.at): \(place.passed(at: entry.at)) tenths into the film, in another lane's hours") }
            let goes: Int = index + 1 < entries.count ? entries[index + 1].at : .max
            if goes >= place.origin + channel.hours * 36_000 { found.append("\(entry.at): his lanes leave their hours before the next entry") }
            // What is begun is brought to its end, in the rest it ends in: what comes after that in its film is another answer, or another moment.
            if let ends = film.ages[entry.age]?.busy(place, at: entry.at) {
                let rest: Int = channel.part(at: place.passed(at: ends)).map { channel.parts[$0].length } ?? 0
                let isEnded: Bool = index + 1 < entries.count && entries[index + 1].place != nil && goes < ends + rest
                if !isEnded { found.append("\(entry.at): what he begins in \(place.channel) has no end") }
            }
            let isEven: Bool = index == 0 || place.passed(at: entry.at) < 10 + channel.length
            if !isEven { found.append("\(entry.at): lanes older than they need to be") }
        }
        if entries.last?.place != nil { found.append("nothing stands still at the end") }
        let timers: Int = entries.reduce(0) { $0 + film.timers(of: $1) }
        if timers > atMost { found.append("\(timers) timers") }
        if let most = entries.map({ film.timers(of: $0) }).max(), most > 120 { found.append("an entry of \(most) timers") }
        return found
    }

    /// Where the timeline that goes on shows something else than the one before it, in the first five seconds or until its next entry.
    static func between(_ before: [DrawnFilmEntry], _ after: [DrawnFilmEntry], in film: DrawnFilm) -> [String] {
        guard let first = after.first, let old = before.last(where: { $0.at <= first.at }) else { return ["there is nothing to go on from"] }
        let other: Int = before.first { $0.at > first.at }?.at ?? .max
        for moment in first.at..<min(first.at + 50, other) {
            let sights: [FilmSight] = [FilmSight(old, at: moment, in: film), FilmSight(first, at: moment, in: film)]
            if sights[0] != sights[1] { return ["\(moment - first.at) tenths after \(first.at): \(sights[0]), then \(sights[1])"] }
        }
        return old.look.scene == first.look.scene ? [] : ["\(first.at): another picture round him at once"]
    }
}

// MARK: - A day as the app tells it

/// What becomes true in some days, and since when the app knows it: the pictures a widget is given at any moment of them.
struct FilmStory {
    struct Fact {
        let picture: SceneWidgetEntry
        let knownFrom: Date
        var at: Date { picture.date }
    }

    var facts: [Fact] = []
    var bedtime: Date?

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
        let morning: Date? = facts.last { $0.knownFrom <= now && $0.at == $0.knownFrom && $0.picture.placeholder == nil && Fixture.calendar.component(.hour, from: $0.at) == 7 }?.at
        return SceneWidgetTimeline(
            entries: (standing.map { [$0.picture] } ?? [.placeholder(.noScene, at: now)]) + ahead, policy: .atEnd, morningEnds: morning.map { $0.addingTimeInterval(4 * 3_600) },
            bedtime: bedtime, settledAt: morning
        )
    }

    /// The moments at which the app has something new and asks for a timeline.
    func news(after start: Date, until end: Date) -> [Date] { Set(facts.map(\.knownFrom)).filter { $0 > start && $0 < end }.sorted() }

    /// Days made up by a die: in each a new picture at seven, and after that now and then another sky, another thing to do, more energy or less, or no
    /// age; some of it known hours ahead, some only when it happens; and from four in the morning on a picture that waits.
    static func made(up seed: UInt64, days: Int) -> FilmStory {
        var dice = DrawnFilmSeen.Dice(state: seed)
        var story = FilmStory()
        var age: FigureAgeLevel = FigureAgeLevel.allCases.randomElement(using: &dice) ?? .child
        story.bedtime = Bool.random(using: &dice) ? Fixture.at(day: -1, hour: Double.random(in: 21...25, using: &dice)) : nil
        for day in 0..<days {
            let slope: SlopeTier = SlopeTier.allCases.randomElement(using: &dice) ?? .steady
            var hour: Double = 7 + Double.random(in: 0..<0.9, using: &dice)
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
                let known: Date = isForeseen ? max(Fixture.at(day: day, hour: 8), date.addingTimeInterval(-Double.random(in: 1...5, using: &dice) * 3_600)) : date
                story.facts.append(Fact(picture: picture, knownFrom: min(known, date)))
                isFirst = false
                hour += Double.random(in: 0.05...3, using: &dice)
                if Int.random(in: 0..<5, using: &dice) == 0 { age = FigureAgeLevel.allCases.randomElement(using: &dice) ?? age }
            }
            let waits: SceneWidgetEntry = .placeholder(.stale, at: Fixture.at(day: day + 1, hour: 4))
            story.facts.append(Fact(picture: waits, knownFrom: Fixture.at(day: day, hour: 8)))
        }
        story.facts.sort { $0.at < $1.at }
        return story
    }
}
