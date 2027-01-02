import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// The day's moments on the widget (2 January 2027, D-UI-36; docs/plans/2027-01-01-acts-by-reason.md, section 4): what he does once when something
/// happens in the owner's day, and when.
@Suite("The widget's film: the day's moments")
struct DrawnFilmMomentsTests {
    typealias Story = FilmStory
    typealias Person = SceneWidgetPersonDay

    private static let film: DrawnFilm = MadeUpFilm.film

    private static func life(
        _ entries: [SceneWidgetEntry], _ person: Person = Person(), now: Date, record: DrawnFilmRecord? = nil, since: Date? = nil, film: DrawnFilm = film
    ) throws -> DrawnFilmLife {
        try #require(DrawnFilmLife(
            SceneWidgetTimeline(entries: entries, policy: .atEnd, person: person), film: film, edges: FilmStory.edges(film), calendar: Fixture.calendar,
            language: .en, now: now, build: "1", record: record, since: since
        ) { $0.parameters.drawnFigureAge })
    }

    private static func doing(_ life: DrawnFilmLife, at date: Date) -> String? { life.entries.last { $0.date <= date }?.place?.channel }

    /// A moment of the day as a timeline has it: which, who plays it, and when it begins.
    private struct Played: Hashable {
        let name: DrawnFilm.Moment.Name
        let who: FigureAgeLevel
        let at: Date
    }

    private static func moments(_ life: DrawnFilmLife, in film: DrawnFilm = film) -> [Played] {
        life.entries.compactMap { entry in
            guard let place = entry.place, let (moment, began) = film.ages[entry.age]?.playing(place, at: entry.at) else { return nil }
            return Played(name: moment.name, who: entry.age, at: DrawnFilmLane.date(began))
        }
    }

    // MARK: - Getting up

    /// What the day has him do from noon to noon, and since which hour of the first day.
    private static func hours(_ person: Person, since: Date? = nil, from start: Date = Fixture.at(hour: 12)) -> [String] {
        let entries: [SceneWidgetEntry] = [Story.picture(spirit: .high, at: start), .placeholder(.stale, at: Fixture.at(hour: 28))]
        let day = DrawnFilmDay(
            SceneWidgetTimeline(entries: entries, policy: .atEnd, person: person), hours: film.day, calendar: Fixture.calendar, language: .en, since: since,
            last: nil, choice: nil, age: { $0.parameters.drawnFigureAge }
        )
        var found: [String] = []
        var last: DrawnFilmDoing?
        for wish in day?.wishes(from: start, until: start.addingTimeInterval(86_400)) ?? [] where wish.mood.doing != last {
            last = wish.mood.doing
            found.append("\(DrawnFilmLane.date(wish.at).timeIntervalSince(Fixture.day0) / 3_600) \(wish.mood.doing.rawValue)")
        }
        return found
    }

    @Test("he sits with a heavy head in the hour before the usual bedtime and sleeps from then on; where no new day comes he gets up by himself, two hours later by the clock than the owner did last, and at nine where nobody knows that")
    func byHimself() {
        func at(_ day: Int, _ hour: Double) -> Date { Fixture.at(day: day, hour: hour) }
        #expect(Self.hours(Person()) == ["12.0 walk", "22.0 seatTired", "23.0 sleep", "33.0 walk"])
        // By the clock, whichever day the picture is of, and after midnight too.
        #expect(Self.hours(Person(bedtime: at(0, 22.25), wokeAt: at(0, 6.5))) == ["12.0 walk", "21.25 seatTired", "22.25 sleep", "32.5 walk"])
        #expect(Self.hours(Person(bedtime: at(-2, 25.5), wokeAt: at(-3, 8))) == ["12.0 walk", "24.5 seatTired", "25.5 sleep", "34.0 walk"])
        #expect(Self.hours(Person(bedtime: at(0, 19), wokeAt: at(0, 4))) == ["12.0 walk", "18.0 seatTired", "19.0 sleep", "30.0 walk"])
        #expect(Self.hours(Person(wokeAt: at(0, 8.75))) == ["12.0 walk", "22.0 seatTired", "23.0 sleep", "34.75 walk"])
        // Whoever gets up in the afternoon or in the middle of the night says nothing of a morning.
        for hour in [0.5, 3.9, 14, 18.5] {
            #expect(Self.hours(Person(wokeAt: at(0, hour))) == ["12.0 walk", "22.0 seatTired", "23.0 sleep", "33.0 walk"], "\(hour)")
        }
        // But whoever works at night goes to bed in the morning and sleeps until the afternoon, and so does he.
        let evening: [String] = ["29.5 seatTired", "30.5 sleep"]
        #expect(Self.hours(Person(bedtime: at(0, 6.5), wokeAt: at(-1, 15))) == ["12.0 sleep", "17.0 walk"] + evening)
        #expect(Self.hours(Person(bedtime: at(0, 6.5), settledAt: at(0, 13.75), wokeAt: at(0, 13.5))) == ["12.0 sleep", "13.5 walk"] + evening)
        #expect(Self.hours(Person(bedtime: at(0, 6.5))) == ["12.0 sleep", "16.5 walk"] + evening)
    }

    @Test("a picture of the new day wakes him when it is there; one that was made in the evening, or before four, is of the last night still")
    func whatWakesHim() {
        func at(_ day: Int, _ hour: Double) -> Date { Fixture.at(day: day, hour: hour) }
        func up(_ person: Person) -> String? { Self.hours(person, from: at(0, 23.9)).first { $0.hasSuffix(" walk") } }
        #expect(up(Person(settledAt: at(1, 7.25), wokeAt: at(1, 6.75))) == "30.75 walk")
        #expect(up(Person(settledAt: at(1, 4), wokeAt: nil)) == "28.0 walk" && up(Person(settledAt: nil, wokeAt: at(1, 5.5))) == "29.5 walk")
        for late in [at(0, 20.25), at(0, 23.5), at(1, 0.75), at(1, 3.99)] {
            #expect(up(Person(settledAt: late, wokeAt: at(0, 7))) == "33.0 walk", "\(late)")
        }
        // By ten he was up by himself, and nothing wakes him twice.
        #expect(up(Person(settledAt: at(1, 10), wokeAt: at(0, 7))) == "33.0 walk" && up(Person(settledAt: at(1, 10), wokeAt: nil)) == "33.0 walk")
        // Somebody puts the widget there: at seven that one is up, and he walks on when it is no longer new; at two in the morning nobody is.
        #expect(Self.hours(Person(), since: at(1, 7.25), from: at(1, 7.25)) == ["31.25 walk", "46.0 seatTired", "47.0 sleep"])
        #expect(Self.hours(Person(), since: at(1, 2), from: at(1, 2)) == ["26.0 walk", "27.0 sleep", "33.0 walk", "46.0 seatTired", "47.0 sleep"])
    }

    @Test("the owner is up: he wakes, gets up and sets off as soon as the day's picture is there, with a stretch, to a tired day with a yawn; and only once, however often the widget asks", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func up(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        let evening: Date = Fixture.at(hour: 22.4)
        for (hour, spirit) in [(4.1, SpiritBand.steady), (6.93, .low), (9.2, .high), (11.35, .drained)] {
            let settledAt: Date = Fixture.at(day: 1, hour: hour)
            // (Last time it was later than this, or he would have got up by himself.)
            let before = Person(bedtime: Fixture.at(hour: 23.3), settledAt: Fixture.at(hour: 11.9), wokeAt: Fixture.at(hour: 11.7))
            let day: [SceneWidgetEntry] = [Story.picture(age: age, at: evening), .placeholder(.stale, at: Fixture.at(hour: 28))]
            let asleep = try Self.life(day, before, now: evening, film: film)
            #expect(Self.doing(asleep, at: settledAt) == "sleep" && Self.moments(asleep, in: film).first?.name == .asleep, "\(hour)")
            let after = Person(bedtime: Fixture.at(day: 1, hour: 23.2), settledAt: settledAt, wokeAt: settledAt.addingTimeInterval(-1_100))
            let picture: SceneWidgetEntry = Story.picture(age: age, spirit: spirit, at: settledAt)
            var now: Date = settledAt.addingTimeInterval(2.2)
            var life = try Self.life([picture], after, now: now, record: asleep.record, film: film)
            #expect(FilmTrouble.between(asleep.entries, life.entries, in: film) == [] && FilmTrouble.of(life.entries, in: film) == [], "\(hour)")
            let isTired: Bool = spirit == .low || spirit == .drained
            let has: Bool = film.ages[age]?.moments.contains { $0.name == .upShort } == true
            // The widget asks again at once, and every hour or so until the evening.
            var seen: Set<Played> = []
            for wait in [1.3, 9, 31, 600, 3_700, 7_200, 7_200] {
                let next: Date = now.addingTimeInterval(wait)
                let again = try Self.life([picture], after, now: next, record: life.record, film: film)
                #expect(FilmTrouble.between(life.entries, again.entries, in: film) == [] && FilmTrouble.of(again.entries, in: film) == [], "\(hour), \(wait)")
                seen.formUnion(Self.moments(life, in: film).filter { $0.at < next })
                (now, life) = (next, again)
            }
            let wakes: Played = try #require(seen.first)
            #expect(seen.count == 1 && wakes.name == (isTired && has ? .upShort : .up) && wakes.who == age, "\(hour): \(seen)")
            #expect(wakes.at > settledAt && wakes.at < settledAt.addingTimeInterval(40), "\(hour): \(wakes.at.timeIntervalSince(settledAt)) s")
            #expect(Self.doing(life, at: now) == (isTired ? "walkTired" : "walk"), "\(hour)")
        }
    }

    @Test("the night has made him somebody else: yesterday's one wakes and gets up, and there the other one comes; and where no day comes at all, he gets up by himself and waits for it out walking")
    func somebodyElse() throws {
        let evening: Date = Fixture.at(hour: 22.4)
        let before = Person(bedtime: Fixture.at(hour: 23), settledAt: Fixture.at(hour: 7.2), wokeAt: Fixture.at(hour: 6.8))
        let day: [SceneWidgetEntry] = [Story.picture(age: .old, spirit: .low, at: evening), .placeholder(.stale, at: Fixture.at(hour: 28))]
        let asleep = try Self.life(day, before, now: evening)
        let settledAt: Date = Fixture.at(day: 1, hour: 7.4)
        let after = Person(settledAt: settledAt, wokeAt: settledAt.addingTimeInterval(-900))
        let life = try Self.life([Story.picture(age: .middle, at: settledAt)], after, now: settledAt.addingTimeInterval(1), record: asleep.record)
        #expect(FilmTrouble.between(asleep.entries, life.entries, in: Self.film) == [] && FilmTrouble.of(life.entries, in: Self.film) == [])
        #expect(life.entries.prefix(3).map { $0.place?.channel } == ["sleep", "moments", nil] && life.entries.prefix(3).map(\.age) == [.old, .old, .middle])
        #expect(Self.moments(life).first?.name == .up && life.entries[2].at - life.entries[1].at < 150)
        // Nobody comes: in the evening's own timeline, and in one that is made in the night, when that picture's day is over.
        let waits: [SceneWidgetEntry] = [.placeholder(.stale, at: Fixture.at(hour: 29))]
        let nightly = try Self.life(waits, before, now: Fixture.at(hour: 29), record: asleep.record)
        for life in [asleep, nightly] {
            let wakes: Played = try #require(Self.moments(life).last)
            #expect(wakes.name == .up && wakes.who == .old && abs(wakes.at.timeIntervalSince(Fixture.at(hour: 32.8))) < 60)
            #expect(Self.doing(life, at: Fixture.at(hour: 32.9)) == "walk" && life.entries.last { $0.date < Fixture.at(hour: 33) }?.look.scene.placeholder == .stale)
        }
    }
}
