import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// His answer to a finger (1 January 2027, docs/plans/2027-01-01-widget-film.md, 3.3): soon, in the same step, over the same ground, whatever he is
/// doing; and the day goes on after it.
@Suite("The widget's film: his answer to a finger")
struct DrawnFilmTouchTests {
    typealias Story = FilmStory

    private static let film: DrawnFilm = MadeUpFilm.film
    private static let now = 17_988_264_000

    /// What is shown of an entry from `from` to `until`: the kinds of its film's parts, and where in an answer it is.
    private static func parts(_ place: DrawnFilmPlace, _ age: FigureAgeLevel, in film: DrawnFilm, from: Int, until: Int) throws -> [DrawnFilm.Part] {
        let channel: DrawnFilm.Channel = try #require(film.channel(age, place.channel))
        return (from..<until).compactMap { channel.part(at: place.passed(at: $0)) }.map { channel.parts[$0] }
    }

    @Test("wherever he is in any film of his day, two to five tenths of a second after the finger: in the same step he goes on to the answer, which begins 1.8 to 2.8 s after it, the older man's up to 3.3; in the middle of something he ends that first", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func everywhere(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        let him: DrawnFilm.Age = try #require(film.ages[age])
        let round: Int = him.channels.values.flatMap(\.parts).filter(\.isSteady).map(\.round).max() ?? 0
        for (name, channel) in him.channels where DrawnFilmDoing(rawValue: name) != nil {
            var (soon, later, none) = (0, 0, 0)
            for tenth in stride(from: 10, to: channel.length + 10, by: 3) {
                let now: Int = Self.now
                let touched: Int = now - 2 - tenth % 4
                let order: Int = 1 + tenth % 5
                let place = DrawnFilmPlace(channel: name, origin: now - tenth)
                let what = "\(age) \(name) at \(tenth)"
                let index: Int = try #require(channel.part(at: tenth))
                let here: DrawnFilm.Part = channel.parts[index]
                let inside: Int = channel.tenth(tenth) - here.at
                guard let met = DrawnFilmTouch(him, order: order, touched: touched, now: now).met(in: place) else {
                    // Only in a workout nobody is kept waiting for an answer.
                    #expect(name == "run", "\(what)")
                    none += 1
                    continue
                }
                let old = DrawnFilmEntry(at: now, age: age, shows: .film(place), look: Self.look)
                let new = DrawnFilmEntry(at: met.at, age: age, shows: .film(met.place), look: Self.look)
                // The same picture over the same ground, and nothing of the answer yet.
                #expect(FilmSight(old, at: met.at, in: film) == FilmSight(new, at: met.at, in: film), "\(what)")
                let before: [DrawnFilm.Part] = try Self.parts(met.place, age, in: film, from: met.at, until: met.begins)
                #expect(before.allSatisfy { $0.isSteady || $0.rest != nil } && before.count >= 8, "\(what)")
                let act: DrawnFilm.Part = try #require(Self.parts(met.place, age, in: film, from: met.begins, until: met.begins + 1).first)
                #expect(act.at == met.answer.act, "\(what)")
                // The one it is the turn of; where he has fewer, the last.
                let orders: [Int] = him.answers.filter { $0.from == met.answer.from }.map(\.order)
                #expect(met.answer.order == orders.filter { $0 <= order }.max(), "\(what): \(met.answer)")
                #expect(met.place.passed(at: met.at) >= 10, "\(what)")
                // A steady walk goes on for a round at least where the answer waits for its first picture.
                let wait: Int = met.begins - touched
                let isFree: Bool = (here.isSteady || here.rest != nil) && here.length - inside >= 6
                if isFree {
                    soon += 1
                    let most: Int = here.isSteady ? 18 + round - 1 : 18
                    #expect(met.at == now && wait >= 18 && wait <= most, "\(what): \(wait) tenths after the finger")
                } else {
                    later += 1
                    #expect(met.at > now, "\(what)")
                    #expect(wait >= 18 && met.at <= touched + DrawnFilmTouch.patience && met.begins - met.at <= 18 + round, "\(what): \(wait) tenths")
                    // It takes the first rest of three tenths there is, or the first six tenths of a walk.
                    let there: DrawnFilm.Part = try #require(channel.part(at: place.passed(at: met.at)).map { channel.parts[$0] })
                    #expect(there.isSteady && there.length >= 6 || there.rest != nil && there.length >= 3, "\(what): \(there)")
                    let between: [DrawnFilm.Part] = try Self.parts(place, age, in: film, from: now + here.length - inside, until: met.at)
                    #expect(between.allSatisfy { !$0.isSteady && $0.rest == nil || $0.length < 6 }, "\(what)")
                }
            }
            #expect(soon > 0 && later > 0 && (none > 0) == (name == "run"), "\(age) \(name): \(soon) at once, \(later) later, \(none) never")
        }
    }

    private static let look = DrawnFilmLook(scene: DrawnFilmLook.Scene(slope: .steady, weather: .clear, sketch: [], minute: 600, placeholder: nil), spoken: "")

    private static func life(
        _ story: SceneWidgetTimeline, now: Date, record: DrawnFilmRecord? = nil, touch: WidgetTouch? = nil, film: DrawnFilm = film
    ) throws -> DrawnFilmLife {
        try #require(DrawnFilmLife(
            story, film: film, edges: FilmStory.edges(film), calendar: Fixture.calendar, language: .en, now: now, build: "1", record: record, touch: touch
        ) { $0.parameters.drawnFigureAge })
    }

    @Test("any day, touched at any moment, sometimes again and again, the app asking in between: every touch is answered once, no step is lost and no change can be seen, and after the answer the day goes on", arguments: FilmUnderTest.all, 1...16)
    func anyDay(played: FilmUnderTest, seed: Int) throws {
        let film: DrawnFilm = played.film
        var dice = DrawnFilmSeen.Dice(state: UInt64(seed) &* 104_729)
        let story = Story.made(up: UInt64(seed + 100), days: 1)
        var now: Date = Fixture.at(hour: 8.5)
        var life: DrawnFilmLife = try Self.life(story.timeline(at: now), now: now, film: film)
        var touch: WidgetTouch?
        var (touches, answers) = (0, 0)
        while now < Fixture.at(hour: 23.9) {
            // A finger, some seconds or an hour after the last one; the timeline a little later; and now and then another one nobody asked for.
            let pause: Double = [0.9, 2.2, 4, 9, 300, 4_000].randomElement(using: &dice) ?? 1
            let finger: Date = now.addingTimeInterval(Double.random(in: pause / 2...pause, using: &dice))
            touch = WidgetTouch.after(touch, at: finger, peace: 60)
            let then: Date = finger.addingTimeInterval(Double.random(in: 0.05...0.6, using: &dice))
            let after: DrawnFilmLife = try Self.life(story.timeline(at: then), now: then, record: life.record, touch: touch, film: film)
            let what = "seed \(seed), touched at \(finger)"
            touches += 1
            #expect(FilmTrouble.of(after.entries, in: film, touched: after.answers != nil) == [], "\(what)")
            #expect(after.answers == nil || after.answers == touch?.row)
            #expect(after.reload.timeIntervalSince(then) == 3_600 || after.answers == nil, "\(what)")
            // The film on the screen goes on until the answer's takes over, and so do his steps in that one.
            let start: Int = DrawnFilmLane.tenth(then)
            let old: DrawnFilmEntry = try #require(life.entries.last { $0.at <= start })
            let first: DrawnFilmEntry = try #require(after.entries.first)
            #expect(FilmSight(old, at: start, in: film) == FilmSight(first, at: start, in: film), "\(what)")
            if after.answers != nil {
                answers += 1
                let latest: Int = start + DrawnFilmTouch.patience
                let entry: DrawnFilmEntry = try #require(after.entries.last { $0.at <= latest && Self.answer(in: $0, of: film) != nil })
                let answer: DrawnFilm.Answer = try #require(Self.answer(in: entry, of: film))
                let begins: Int = (entry.place?.origin ?? 0) + answer.act + Self.rounds(entry, in: film)
                let wait: Int = begins - DrawnFilmLane.tenth(finger)
                #expect(wait >= 18 && wait <= DrawnFilmTouch.patience + 2 + 18 + 15, "\(what): \(wait) tenths")
                // And the day takes over in the rest it ends in.
                let next: DrawnFilmEntry = try #require(after.entries.first { $0.at > entry.at })
                let isOfTheDay: Bool = next.place.map { DrawnFilmDoing(rawValue: $0.channel) != nil || $0.channel == "moments" } ?? false
                #expect(next.at == begins - answer.act + answer.calm + 7 && isOfTheDay, "\(what)")
                // Another timeline, asked for by the app before the answer has come or in the middle of it, tells nobody twice.
                let soon: Date = then.addingTimeInterval(Double.random(in: 0.1...12, using: &dice))
                let again: DrawnFilmLife = try Self.life(story.timeline(at: soon), now: soon, record: after.record, touch: touch, film: film)
                let here: Int = DrawnFilmLane.tenth(soon)
                let before: DrawnFilmEntry = try #require(after.entries.last { $0.at <= here })
                #expect(FilmSight(before, at: here, in: film) == (try FilmSight(#require(again.entries.first), at: here, in: film)), "\(what)")
                #expect((again.answers == nil) == (here >= entry.at), "\(what), asked again at \(soon)")
                #expect(FilmTrouble.of(again.entries, in: film) == [], "\(what), asked again at \(soon)")
                (now, life) = Bool.random(using: &dice) ? (soon, again) : (then, after)
            } else {
                (now, life) = (then, after)
            }
        }
        #expect(touches > 10 && answers * 10 > touches * 7, "\(answers) of \(touches)")
    }

    /// The answer `entry` gives, and how often its film had gone round.
    private static func answer(in entry: DrawnFilmEntry, of film: DrawnFilm = film) -> DrawnFilm.Answer? {
        guard let place = entry.place, let channel = film.channel(entry.age, place.channel) else { return nil }
        let tenth: Int = channel.tenth(place.passed(at: entry.at))
        return film.ages[entry.age]?.answers.first { $0.channel == place.channel && tenth >= $0.lead && tenth < $0.calm }
    }

    private static func rounds(_ entry: DrawnFilmEntry, in film: DrawnFilm) -> Int {
        guard let place = entry.place, let channel = film.channel(entry.age, place.channel) else { return 0 }
        return place.passed(at: entry.at) - channel.tenth(place.passed(at: entry.at))
    }

    @Test("the touches of a row get one answer after the other, and the next row begins with another one")
    func rows() throws {
        let now: Date = Fixture.at(hour: 10)
        let story = SceneWidgetTimeline(entries: [Story.picture(age: .child, at: now)], policy: .atEnd)
        func order(_ row: Int, _ earlier: Int) throws -> Int {
            let touch = WidgetTouch(at: now.addingTimeInterval(-0.3), row: row, earlier: earlier)
            let life = try Self.life(story, now: now, touch: touch)
            return try #require(life.entries.compactMap { Self.answer(in: $0) }.first).order
        }
        #expect(try [1, 2, 3, 4, 5, 9].map { try order($0, 0) } == [1, 2, 3, 4, 4, 4] && [0, 1, 2, 3, 4].map { try order(1, $0) } == [1, 2, 1, 3, 1])
    }

    @Test("an old touch, one that was answered, and one from a clock that was set back are nobody's any more")
    func old() throws {
        let now: Date = Fixture.at(hour: 10)
        let story = SceneWidgetTimeline(entries: [Story.picture(age: .middle, at: now)], policy: .atEnd)
        for seconds in [-31.0, -3_600, 5] {
            #expect(try Self.life(story, now: now, touch: WidgetTouch(at: now.addingTimeInterval(seconds), row: 1)).answers == nil, "\(seconds)")
        }
        let touch = WidgetTouch(at: now.addingTimeInterval(-0.4), row: 1)
        let answered = try Self.life(story, now: now, touch: touch)
        #expect(answered.answers == 1)
        let after = try Self.life(story, now: now.addingTimeInterval(3), record: answered.record, touch: touch)
        #expect(after.answers == nil && after.record.answered == answered.record.answered)
        // (And it stays answered when still another one is asked for.)
        #expect(try Self.life(story, now: now.addingTimeInterval(20), record: after.record, touch: touch).answers == nil)
    }

    @Test("asleep his eyes open and close again, seated he stays seated, and where a film holds no answer out of a posture he goes on until he walks")
    func postures() throws {
        let night: Date = Fixture.at(hour: 25)
        let story = SceneWidgetTimeline(entries: [Story.picture(age: .old, at: night)], policy: .atEnd)
        let asleep = try Self.life(story, now: night)
        let touch = WidgetTouch(at: night.addingTimeInterval(40), row: 1)
        let woken = try Self.life(story, now: night.addingTimeInterval(40.3), record: asleep.record, touch: touch)
        #expect(woken.answers == 1 && woken.entries.first?.place?.channel == "sleepAnswers" && woken.entries.dropFirst().first?.place?.channel == "sleep")
        // The film of an age that has only answers out of the walk.
        let him: DrawnFilm.Age = try #require(Self.film.ages[.child])
        let walker = DrawnFilm.Age(tall: him.tall, channels: him.channels, answers: him.answers.filter { $0.from == .walk }, ground: him.ground)
        let walk: DrawnFilm.Channel = try #require(him.channels["walk"])
        let rest: DrawnFilm.Part = try #require(walk.parts.first { $0.rest == .stand && $0.length >= 7 })
        let place = DrawnFilmPlace(channel: "walk", origin: Self.now - rest.at - 1)
        let met = try #require(DrawnFilmTouch(walker, order: 1, touched: Self.now - 3, now: Self.now).met(in: place))
        #expect(met.answer.from == .walk && met.at > Self.now + 20)
        // And nobody at all where nobody has an answer.
        let silent = DrawnFilm.Age(tall: him.tall, channels: him.channels, ground: him.ground)
        #expect(DrawnFilmTouch(silent, order: 1, touched: Self.now - 3, now: Self.now).met(in: place) == nil)
    }
}
