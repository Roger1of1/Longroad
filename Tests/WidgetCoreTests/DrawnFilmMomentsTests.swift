import Foundation
import SceneEngine
import SceneRendering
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
        _ entries: [SceneWidgetEntry], _ person: Person = Person(), now: Date, record: DrawnFilmRecord? = nil, touch: WidgetTouch? = nil,
        weight: DrawnFigureWeight = .whole, choice: DrawnFilmMood? = nil, pick: DrawnFilmPick? = nil, since: Date? = nil, film: DrawnFilm = film
    ) throws -> DrawnFilmLife {
        try #require(DrawnFilmLife(
            SceneWidgetTimeline(entries: entries, policy: .atEnd, person: person), film: film, edges: FilmStory.edges(film), calendar: Fixture.calendar,
            language: .en, now: now, build: "1", record: record, touch: touch, weight: weight, choice: choice, pick: pick, since: since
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

    @Test("he sits with a heavy head in the hour before the usual bedtime and sleeps from then on; where no new day comes he gets up by himself, half an hour later by the clock than the owner did last, and at seven where nobody knows that")
    func byHimself() {
        func at(_ day: Int, _ hour: Double) -> Date { Fixture.at(day: day, hour: hour) }
        #expect(Self.hours(Person()) == ["12.0 walk", "22.0 seatTired", "23.0 sleep", "31.0 walk"])
        // By the clock, whichever day the picture is of, and after midnight too.
        #expect(Self.hours(Person(bedtime: at(0, 22.25), wokeAt: at(0, 6.75))) == ["12.0 walk", "21.25 seatTired", "22.25 sleep", "31.25 walk"])
        #expect(Self.hours(Person(bedtime: at(-2, 25.5), wokeAt: at(-3, 8))) == ["12.0 walk", "24.5 seatTired", "25.5 sleep", "32.5 walk"])
        #expect(Self.hours(Person(bedtime: at(0, 19), wokeAt: at(0, 4))) == ["12.0 walk", "18.0 seatTired", "19.0 sleep", "28.5 walk"])
        #expect(Self.hours(Person(wokeAt: at(0, 8.75))) == ["12.0 walk", "22.0 seatTired", "23.0 sleep", "33.25 walk"])
        // Whoever gets up in the afternoon or in the middle of the night says nothing of a morning.
        for hour in [0.5, 3.9, 14, 18.5] {
            #expect(Self.hours(Person(wokeAt: at(0, hour))) == ["12.0 walk", "22.0 seatTired", "23.0 sleep", "31.0 walk"], "\(hour)")
        }
    }

    @Test("a picture of the new day wakes him when it is there; one that was made in the evening, or before four, is of the last night still")
    func whatWakesHim() {
        func at(_ day: Int, _ hour: Double) -> Date { Fixture.at(day: day, hour: hour) }
        func up(_ person: Person) -> String? { Self.hours(person, from: at(0, 23.9)).first { $0.hasSuffix(" walk") } }
        #expect(up(Person(settledAt: at(1, 7.25), wokeAt: at(1, 6.75))) == "30.75 walk")
        #expect(up(Person(settledAt: at(1, 4), wokeAt: nil)) == "28.0 walk" && up(Person(settledAt: nil, wokeAt: at(1, 5.5))) == "29.5 walk")
        for late in [at(0, 20.25), at(0, 23.5), at(1, 0.75), at(1, 3.99)] {
            #expect(up(Person(settledAt: late, wokeAt: at(0, 7.25))) == "31.75 walk", "\(late)")
        }
        // By ten he was up by himself, and nothing wakes him twice.
        #expect(up(Person(settledAt: at(1, 10), wokeAt: at(0, 7.25))) == "31.75 walk" && up(Person(settledAt: at(1, 10), wokeAt: nil)) == "31.0 walk")
        // Somebody puts the widget there: at six that one is up, and he walks on when it is no longer new; at two in the morning nobody is.
        #expect(Self.hours(Person(), since: at(1, 5.75), from: at(1, 5.75)) == ["29.75 walk", "46.0 seatTired", "47.0 sleep"])
        #expect(Self.hours(Person(), since: at(1, 2), from: at(1, 2)) == ["26.0 walk", "27.0 sleep", "31.0 walk", "46.0 seatTired", "47.0 sleep"])
        // So is whoever says in the app how they feel; but two hours before he gets up by himself they only lie awake.
        #expect(up(Person(saidAt: at(1, 5.1))) == "29.1 walk" && up(Person(saidAt: at(1, 4.9))) == "31.0 walk")
        #expect(up(Person(wokeAt: at(0, 9.5), saidAt: at(1, 7.9))) == "34.0 walk" && up(Person(wokeAt: at(0, 9.5), saidAt: at(1, 8.1))) == "32.1 walk")
        #expect(up(Person(settledAt: at(1, 7), wokeAt: at(1, 6.5), saidAt: at(1, 6.75))) == "30.5 walk")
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
        let settledAt: Date = Fixture.at(day: 1, hour: 7.2)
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
            #expect(wakes.name == .up && wakes.who == .old && abs(wakes.at.timeIntervalSince(Fixture.at(hour: 31.3))) < 60)
            #expect(Self.doing(life, at: Fixture.at(hour: 31.4)) == "walk" && life.entries.last { $0.date < Fixture.at(hour: 31.5) }?.look.scene.placeholder == .stale)
        }
    }

    @Test("a finger on him in the morning wakes him: he opens his eyes, and when that is over he gets up and sets off; the timelines after it find him up, and the one whom the day's picture makes of him comes once. In the middle of the night he only opens his eyes", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func aFinger(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        // (Yesterday the owner got up at ten past seven: he would at twenty to eight, and from twenty to six on a finger is somebody's who is up.)
        let person = Person(bedtime: Fixture.at(hour: 23), settledAt: Fixture.at(hour: 7.4), wokeAt: Fixture.at(hour: 7 + 1.0 / 6))
        let evening: Date = Fixture.at(hour: 22.4)
        let day: [SceneWidgetEntry] = [Story.picture(age: age, at: evening), .placeholder(.stale, at: Fixture.at(hour: 28))]
        let asleep = try Self.life(day, person, now: evening, film: film)
        for (hour, wakes) in [(25.3, false), (27, false), (29.6, false), (29.7, true), (30 + 2.0 / 3, true), (31.6, true)] {
            let touch = WidgetTouch(at: Fixture.at(hour: hour), row: 1, earlier: 0)
            let now: Date = touch.at.addingTimeInterval(0.4)
            let life = try Self.life(day, person, now: now, record: asleep.record, touch: touch, film: film)
            let seen: Range<Int> = DrawnFilmLane.tenth(now)..<DrawnFilmLane.tenth(touch.at) + DrawnFilmTouch.soonest
            #expect(FilmTrouble.between(asleep.entries, life.entries, in: film, seen) == [] && FilmTrouble.of(life.entries, in: film, touched: true) == [], "\(hour)")
            #expect(life.answers == 1 && life.entries.contains { $0.place?.channel == "sleepAnswers" }, "\(hour)")
            let up: Played = try #require(Self.moments(life, in: film).first { $0.name == .up })
            let wait: TimeInterval = up.at.timeIntervalSince(touch.at)
            #expect(wakes ? wait > 2 && wait < 40 : abs(up.at.timeIntervalSince(Fixture.at(hour: 31 + 2.0 / 3))) < 60, "\(hour): \(wait) s")
            #expect(Self.doing(life, at: touch.at.addingTimeInterval(150)) == (wakes ? "walk" : "sleep"), "\(hour)")
            guard wakes else { continue }
            // Another finger while the first one still wakes him: answered as anywhere, and he is up all the same.
            for wait in [3.1, 8.7, 15.2, 29.4, 61] {
                let second = WidgetTouch.after(touch, at: touch.at.addingTimeInterval(wait), peace: 240)
                let again = try Self.life(day, person, now: second.at.addingTimeInterval(0.4), record: life.record, touch: second, film: film)
                let seen: Range<Int> = DrawnFilmLane.tenth(second.at) + 4..<DrawnFilmLane.tenth(second.at) + DrawnFilmTouch.soonest
                #expect(FilmTrouble.between(life.entries, again.entries, in: film, seen) == [] && FilmTrouble.of(again.entries, in: film, touched: true) == [], "\(hour), \(wait)")
                #expect(again.answers == second.row && Self.doing(again, at: second.at.addingTimeInterval(150)) == "walk", "\(hour), \(wait): \(FilmTrouble.told(again.entries))")
                #expect(Self.moments(again, in: film).filter { $0.name == .up }.count <= 1 && !Self.moments(again, in: film).contains { $0.name == .upShort }, "\(hour), \(wait)")
            }
            // Five minutes later, at half past seven and after that, until there is a picture of the day.
            let (later, then, seenThen) = try Self.goes(life, now: now, [1.1, 11, 300, 3_000, 3_600], person, touch: touch, film: film) { _ in day }
            #expect(Self.doing(later, at: then) == "walk" && seenThen.filter { $0.name == .up }.count == 1 && !seenThen.contains { $0.name == .asleep }, "\(hour)")
            guard let next = FigureAgeLevel.allCases.first(where: { $0 != age }) else { continue }
            let settledAt: Date = then.addingTimeInterval(200)
            let news: [SceneWidgetEntry] = [Story.picture(age: next, at: settledAt)]
            let after = Person(bedtime: Fixture.at(day: 1, hour: 23), settledAt: settledAt, wokeAt: touch.at)
            let other = try Self.life(news, after, now: settledAt.addingTimeInterval(1.5), record: later.record, touch: touch, film: film)
            let (last, end, moments) = try Self.goes(other, now: settledAt.addingTimeInterval(1.5), [9, 1_200, 7_200], after, touch: touch, film: film) { _ in news }
            let changes: [DrawnFilmEntry] = other.entries.filter { if case .changes = $0.shows { true } else { false } }
            #expect(changes.map(\.age) == [next] && FilmTrouble.of(other.entries, in: film) == [], "\(hour)")
            #expect(last.entries.allSatisfy { $0.age == next && $0.place != nil || $0 == last.entries.last } && moments.isEmpty && Self.doing(last, at: end) == "walk", "\(hour)")
        }
    }

    // MARK: - What the owner says

    /// Timelines one after the other, each asked for so many seconds after the last; and every moment he has begun in them by then.
    private static func goes(
        _ life: DrawnFilmLife, now: Date, _ waits: [Double], _ person: Person = Person(), touch: WidgetTouch? = nil, film: DrawnFilm,
        _ entries: (Date) -> [SceneWidgetEntry]
    ) throws -> (life: DrawnFilmLife, now: Date, played: Set<Played>) {
        var (life, now): (DrawnFilmLife, Date) = (life, now)
        var played: Set<Played> = []
        for wait in waits {
            let next: Date = now.addingTimeInterval(wait)
            let again = try Self.life(entries(next), person, now: next, record: life.record, touch: touch, film: film)
            #expect(FilmTrouble.between(life.entries, again.entries, in: film) == [] && FilmTrouble.of(again.entries, in: film) == [], "\(wait) after \(now)")
            played.formUnion(moments(life, in: film).filter { $0.at < next })
            (now, life) = (next, again)
        }
        return (life, now, played)
    }

    @Test("the owner says in the app how they feel: he answers at once, whatever he was doing, and then has the page that goes with it; once, however often the widget asks", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func says(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        let person = Person(bedtime: Fixture.at(hour: 23))
        let hours: [(hour: Double, posture: Posture)] = [(10.317, .walking), (14.2, .resting), (16.05, .running), (22.4, .walking), (23.61, .walking)]
        for (index, (hour, posture)) in hours.enumerated() {
            for value in [5, 4, 2, 1] {
                let what = "\(age) at \(hour) says \(value)"
                let begins: Date = Fixture.at(hour: hour - 0.2)
                let before = try Self.life([Story.picture(posture, age: age, at: begins)], person, now: begins, film: film)
                let at: Date = Fixture.at(hour: hour).addingTimeInterval(Double(index * value) * 1.7)
                let now: Date = at.addingTimeInterval(1.4)
                let told: [SceneWidgetEntry] = [
                    Story.picture(posture, age: age, reading: Story.said(value, at: at), at: at), Story.picture(posture, age: age, at: at.addingTimeInterval(10_800)),
                ]
                let life = try Self.life(told, person, now: now, record: before.record, film: film)
                #expect(FilmTrouble.of(life.entries, in: film) == [], "\(what): \(FilmTrouble.told(life.entries))")
                let first: Played = try #require(Self.moments(life, in: film).first)
                let isGlad: Bool = value > 3
                #expect(life.entries[0].place?.channel == "moments" && first.name == (isGlad ? .saidGood : .saidTired) && first.who == age, "\(what)")
                #expect(abs(first.at.timeIntervalSince(now)) < 0.3, "\(what)")
                // He does all of it; after that his page is there.
                let moment: DrawnFilm.Moment = try #require(film.ages[age]?.moments.first { $0.name == first.name && $0.from == .stand })
                let lasts: Int = life.entries[1].at - life.entries[0].at
                #expect((moment.calm - moment.begin - 2...moment.calm - moment.begin + 15).contains(lasts), "\(what): \(lasts)")
                let tired: Bool = !isGlad || hour > 22
                let goal: DrawnFilmDoing = hour > 23 ? .sleep : posture == .running ? .run : posture == .resting || hour > 22 ? tired ? .seatTired : .seat : tired ? .walkTired : .walk
                #expect(Self.doing(life, at: now.addingTimeInterval(600)) == film.ages[age]?.film(of: goal)?.rawValue, "\(what)")
                let (_, _, played) = try Self.goes(life, now: now, [1.3, 9, 31, 60, 17, 200, 3_700], person, film: film) { _ in told }
                #expect(played.filter { $0.name == first.name }.count == 1 && played.allSatisfy { $0.name == first.name || $0.name == .asleep }, "\(what): \(played)")
            }
        }
    }

    @Test("he answers only what was said just now, and much or little of it: not a middling answer, not one of two minutes ago, none on a day of strain that lets him be no more than steady; not in the touch test, nor to a tester's pick")
    func saysNothing() throws {
        let at: Date = Fixture.at(hour: 11)
        func name(_ reading: SpiritReading?, after seconds: Double = 2, choice: DrawnFilmMood? = nil, pick: DrawnFilmPick? = nil) throws -> DrawnFilm.Moment.Name? {
            let before = try Self.life([Story.picture(at: at)], now: at.addingTimeInterval(-700), choice: choice)
            let life = try Self.life([Story.picture(reading: reading, at: at)], now: at.addingTimeInterval(seconds), record: before.record, choice: choice, pick: pick)
            return life.entries[0].place?.channel == "moments" ? Self.moments(life).first?.name : nil
        }
        #expect(try name(Story.said(5, at: at)) == .saidGood && name(Story.said(1, at: at)) == .saidTired)
        #expect(try name(Story.said(5, at: at), after: 0) == .saidGood && name(Story.said(2, at: at), after: 119) == .saidTired)
        #expect(try name(Story.said(3, at: at)) == nil && name(Story.said(5, at: at), after: 120) == nil && name(Story.said(1, at: at), after: 3_000) == nil)
        #expect(try name(Story.said(5, at: at).capped(at: .steady)) == nil && name(Story.said(1, at: at).capped(at: .steady)) == .saidTired)
        #expect(try name(SpiritReading(source: .predicted, band: .low, observedAt: at)) == nil && name(SpiritReading(source: .unknown)) == nil && name(nil) == nil)
        #expect(try name(Story.said(5, at: at), choice: DrawnFilmMood(age: .old, doing: .walk)) == nil)
        #expect(try name(Story.said(5, at: at), pick: DrawnFilmPick(rawValue: "old.walk")) == nil)
        // On a phone that draws one entry only he answers too, and his page comes after it.
        let alone = try Self.life([Story.picture(reading: Story.said(2, at: at), at: at)], now: at.addingTimeInterval(1), weight: .oneEntry)
        let troubles: [String] = FilmTrouble.of(alone.entries, in: Self.film, weight: .oneEntry)
        #expect(alone.entries.prefix(2).map { $0.place?.channel } == ["moments", "walkTired"] && troubles == ["[60, 60, 0] timers"], "\(troubles)")
    }

    @Test("whoever says something else a minute later gets the other answer at once; and a finger in the middle of it is answered, and he does not begin again")
    func saysAgain() throws {
        let at: Date = Fixture.at(hour: 11)
        let first = try Self.life([Story.picture(reading: Story.said(4, at: at), at: at)], now: at.addingTimeInterval(1))
        let later: Date = at.addingTimeInterval(61)
        let other = try Self.life([Story.picture(reading: Story.said(2, at: later), at: later)], now: later.addingTimeInterval(1), record: first.record)
        #expect(Self.moments(other).first?.name == .saidTired && other.entries[0].date == later.addingTimeInterval(1))
        for seconds in stride(from: 6.0, to: 118, by: 3.7) {
            let touched: Date = at.addingTimeInterval(seconds)
            let touch = WidgetTouch(at: touched, row: 1, earlier: 0)
            let now: Date = touched.addingTimeInterval(0.3)
            let told: [SceneWidgetEntry] = [Story.picture(reading: Story.said(4, at: at), at: at)]
            let answered = try Self.life(told, now: now, record: first.record, touch: touch)
            #expect(FilmTrouble.between(first.entries, answered.entries, in: Self.film, DrawnFilmLane.tenth(now)..<DrawnFilmLane.tenth(touched) + 18) == [], "\(seconds)")
            guard answered.answers != nil else { continue }
            let again = try Self.life(told, now: at.addingTimeInterval(119), record: answered.record)
            #expect(again.entries[0].place?.channel != "moments", "\(seconds)")
        }
    }

    @Test("out of the snapshot the app writes when somebody has said how they feel: his answer, the page that goes with it, and three hours later the day's own again")
    func outOfTheSnapshot() throws {
        let at: Date = Fixture.at(hour: 11)
        let reports: [CurrentEnergyReport] = [(5, 9.0), (2, 11.0)].map { value, hour in
            let date: Date = Fixture.at(hour: hour)
            return CurrentEnergyReport(value: value, observedAt: date, availableAt: date, surface: "app", questionVersion: 1, recordID: "\(hour)")
        }
        let inputs = CurrentEnergyInputs(
            reports: reports, knownSleepStarts: [], horizon: Fixture.at(hour: 28), predicted: [SpiritTransition(at: Fixture.at(hour: 7), band: .steady)]
        )
        let snapshot = SceneSnapshot(
            base: Story.picture(age: .old, reading: inputs.drawnReading(at: at)).parameters, generatedAt: at.addingTimeInterval(0.4), weatherTimeline: [],
            postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: inputs
        )
        let now: Date = at.addingTimeInterval(1.5)
        let timeline: SceneWidgetTimeline = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, now: now, calendar: Fixture.calendar
        ).alone(calendar: Fixture.calendar)
        #expect(timeline.person.saidAt == at)
        let life = try Self.life(timeline.entries, timeline.person, now: now)
        #expect(Self.moments(life).first?.name == .saidTired && Self.doing(life, at: at.addingTimeInterval(900)) == "walkTired")
        #expect(Self.doing(life, at: Fixture.at(hour: 14.2)) == "walk" && FilmTrouble.of(life.entries, in: Self.film) == [])
    }

    @Test("the one who is on the screen answers the owner; whom the day wants instead comes when that is over")
    func anotherOneAfterIt() throws {
        let at: Date = Fixture.at(hour: 11)
        let before = try Self.life([Story.picture(age: .old, at: at)], now: at.addingTimeInterval(-700))
        let told: [SceneWidgetEntry] = [Story.picture(age: .middle, reading: Story.said(5, at: at), at: at)]
        let life = try Self.life(told, now: at.addingTimeInterval(2), record: before.record)
        #expect(FilmTrouble.of(life.entries, in: Self.film) == [] && Self.moments(life) == [Played(name: .saidGood, who: .old, at: Self.moments(life)[0].at)])
        let comes: DrawnFilmEntry = try #require(life.entries.first { $0.place == nil })
        #expect(comes.age == .middle && comes.date > at.addingTimeInterval(120) && Self.doing(life, at: at.addingTimeInterval(1_500)) == "walk")
    }

    // MARK: - A workout

    /// What the app draws from `now` on after a hard workout: the body recovers until `end`, and then the day goes on.
    private static func recovers(until end: Date, age: FigureAgeLevel = .middle, from now: Date) -> [SceneWidgetEntry] {
        [Story.picture(.resting, age: age, recovering: true, at: now), Story.picture(age: age, at: end)]
    }

    @Test("a hard workout is over: at his next rest he is out of breath, once, however often the widget asks; then he sits until the body has recovered, and the day goes on", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func workoutOver(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        let bedtime: Date = Fixture.at(hour: 23)
        let hours: [(hour: Double, posture: Posture)] = [(9.1, .walking), (13.45, .resting), (17.05, .running), (22.15, .walking)]
        for (hour, posture) in hours {
            let begins: Date = Fixture.at(hour: hour - 0.6)
            let before = try Self.life([Story.picture(posture, age: age, at: begins)], Person(bedtime: bedtime), now: begins, film: film)
            // (The app hears of it when the watch has sent it, at once or after a while.)
            for late in [0.3, 11.2, 44.7] {
                let what = "\(age) at \(hour), \(late) minutes after it"
                let now: Date = Fixture.at(hour: hour).addingTimeInterval(late * 7.3)
                let end: Date = now.addingTimeInterval((62 - late) * 60)
                let person = Person(bedtime: bedtime, recoversUntil: end)
                let pictures: [SceneWidgetEntry] = Self.recovers(until: end, age: age, from: now)
                let life = try Self.life(pictures, person, now: now, record: before.record, film: film)
                #expect(FilmTrouble.between(before.entries, life.entries, in: film) == [] && FilmTrouble.of(life.entries, in: film) == [], "\(what)")
                let first: Played = try #require(Self.moments(life, in: film).first)
                let wait: TimeInterval = first.at.timeIntervalSince(now)
                #expect(first.name == .workoutOver && first.who == age && wait > 0 && wait < 420, "\(what): \(first.name) after \(wait) s")
                let rests: [Date] = [first.at.addingTimeInterval(60), end.addingTimeInterval(-60)].filter { $0 > first.at.addingTimeInterval(59) && $0 < bedtime }
                let isSeated: Bool = rests.allSatisfy { ["seat", "seatTired"].contains(Self.doing(life, at: $0) ?? "") }
                #expect(isSeated, "\(what): \(FilmTrouble.told(life.entries))")
                if hour < 20 { #expect(Self.doing(life, at: end.addingTimeInterval(400)) == "walk", "\(what)") }
                let (_, _, played) = try Self.goes(life, now: now, [1.3, 9, 31, 400, 90, 600], person, film: film) { _ in pictures }
                #expect(played.filter { $0.name == .workoutOver }.count == 1, "\(what): \(played)")
            }
        }
    }

    @Test("he is not out of breath in his sleep, nor while he runs, nor where nobody knows until when the body recovers, or it has; not in a widget that has just come, and not where a phone draws one entry only")
    func noWorkout() throws {
        func plays(_ hour: Double, _ person: Person, _ pictures: [SceneWidgetEntry]? = nil, weight: DrawnFigureWeight = .whole, since: Date? = nil) throws -> Bool {
            let now: Date = Fixture.at(hour: hour)
            let shown: [SceneWidgetEntry] = pictures ?? [Story.picture(.resting, recovering: true, at: now)]
            let life = try Self.life(shown, person, now: now, weight: weight, since: since)
            return Self.moments(life).contains { $0.name == .workoutOver }
        }
        func until(_ hour: Double) -> Person { Person(bedtime: Fixture.at(hour: 23), recoversUntil: Fixture.at(hour: hour)) }
        #expect(try plays(12, until(12.9)) && plays(12, until(12.9), weight: .stillGround) && plays(22.2, until(23.1)))
        #expect(try !plays(23.2, until(23.9)) && !plays(12, until(11.9)) && !plays(12, Person()))
        #expect(try !plays(12, until(12.9), weight: .oneEntry) && !plays(12, until(12.9), since: Fixture.at(hour: 11.7)))
        #expect(try plays(12, until(12.9), since: Fixture.at(hour: 10.9)))
        // The next one is under way already; and at the end of it, if that comes in time.
        let runs: SceneWidgetEntry = Story.picture(.running, recovering: true, at: Fixture.at(hour: 12))
        #expect(try !plays(12, until(12.9), [runs]))
        #expect(try plays(12, until(12.9), [runs, Story.picture(.resting, recovering: true, at: Fixture.at(hour: 12.3))]))
        #expect(try !plays(12, until(13.9), [runs, Story.picture(.resting, recovering: true, at: Fixture.at(hour: 12.8))]))
    }

    @Test("once for a workout, and another time for the next one; whom the day wants instead comes first, and is out of breath then; and a finger before it is answered")
    func onceForAWorkout() throws {
        let now: Date = Fixture.at(hour: 12)
        let end: Date = Fixture.at(hour: 13)
        let life = try Self.life(Self.recovers(until: end, from: now), Person(recoversUntil: end), now: now)
        func plays(_ hour: Double, until: Double) throws -> Bool {
            let then: Date = Fixture.at(hour: hour)
            let person = Person(recoversUntil: Fixture.at(hour: until))
            let again = try Self.life(Self.recovers(until: Fixture.at(hour: until), from: then), person, now: then, record: life.record)
            return Self.moments(again).contains { $0.name == .workoutOver }
        }
        // (More is known of the workout, and it ended ten minutes later. And an hour later there is another one.)
        #expect(try !plays(12.2, until: 13) && !plays(12.2, until: 13.15) && !plays(12.9, until: 13.15) && plays(13.2, until: 14.1))
        // Half an hour counts from when the widget first heard of it, though he ran then, or it had just come.
        func plays(later hour: Double, since: Double = 0) throws -> Bool {
            let (then, since): (Date, Date) = (Fixture.at(hour: hour), Fixture.at(hour: since))
            let ran = try Self.life([Story.picture(.running, recovering: true, at: now)], Person(recoversUntil: end), now: now, since: since)
            let rests = try Self.life(Self.recovers(until: end, from: then), Person(recoversUntil: end), now: then, record: ran.record, since: since)
            return Self.moments(rests).contains { $0.name == .workoutOver }
        }
        #expect(try plays(later: 12.3) && !plays(later: 12.52) && plays(later: 12.3, since: 11.2) && !plays(later: 12.7, since: 11.6))
        let before = try Self.life([Story.picture(age: .old, at: now.addingTimeInterval(-900))], now: now.addingTimeInterval(-900))
        let other = try Self.life(Self.recovers(until: end, age: .middle, from: now), Person(recoversUntil: end), now: now, record: before.record)
        let comes: Int = try #require(other.entries.firstIndex { $0.place == nil })
        let first: Played = try #require(Self.moments(other).first)
        #expect(first.name == .workoutOver && first.who == .middle && first.at > other.entries[comes].date && FilmTrouble.of(other.entries, in: Self.film) == [])
        // He walks when the widget hears of it, and a finger comes before he sits down.
        let walks = try Self.life([Story.picture(at: now.addingTimeInterval(-900))], now: now.addingTimeInterval(-900))
        let hears = try Self.life(Self.recovers(until: end, from: now), Person(recoversUntil: end), now: now, record: walks.record)
        let plan: Played = try #require(Self.moments(hears).first)
        let touched: Date = plan.at.addingTimeInterval(-3)
        let touch = WidgetTouch(at: touched, row: 1, earlier: 0)
        let pictures: [SceneWidgetEntry] = Self.recovers(until: end, from: now)
        let answered = try Self.life(pictures, Person(recoversUntil: end), now: touched.addingTimeInterval(0.4), record: hears.record, touch: touch)
        #expect(answered.answers == 1 && Self.moments(answered).map(\.name) == [.workoutOver], "\(FilmTrouble.told(answered.entries))")
        #expect(FilmTrouble.of(answered.entries, in: Self.film, touched: true) == [] && Self.moments(answered)[0].at > touched.addingTimeInterval(3))
    }

    // MARK: - Energy

    /// What the app draws ahead of a day on which the energy drops at `date`: another sky and a tired page from then on.
    private static func sinks(at date: Date, _ posture: Posture = .walking, age: FigureAgeLevel = .middle, to band: SpiritBand = .low, from now: Date) -> [SceneWidgetEntry] {
        [Story.picture(posture, age: age, at: now), Story.picture(posture, age: age, spirit: band, weather: .rain, at: date)]
    }

    @Test("energy drops: at his next rest he yawns while the sky changes, once, however often the widget asks, and has a tired day after it", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func energyDrops(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        for (hour, posture) in [(9.35, Posture.walking), (14.083, .resting), (14.25, .walking), (19.7, .resting), (20.5, .reading)] {
            let at: Date = Fixture.at(hour: hour)
            let bedtime: Date = Fixture.at(hour: 23)
            let person = Person(bedtime: bedtime, drops: [at])
            // (The widget asks before it, or the system brings a timeline minutes late, after one that knew nothing of it.)
            for before in [5_000, 2_500, 61, 4, -45, -200] {
                let what = "\(age) at \(hour), \(before) s before it"
                var now: Date = at.addingTimeInterval(-Double(before))
                let begins: Date = now.addingTimeInterval(-700)
                let first = try Self.life([Story.picture(posture, age: age, at: begins)], Person(bedtime: bedtime), now: begins, film: film)
                let pictures: [SceneWidgetEntry] = Self.sinks(at: at, posture, age: age, from: begins)
                var life = try Self.life(pictures, person, now: now, record: first.record, film: film)
                #expect(FilmTrouble.between(first.entries, life.entries, in: film) == [] && FilmTrouble.of(life.entries, in: film) == [], "\(what)")
                // (Where the lights of the dusk leave no room for it the next timeline has it, and is asked for before it.)
                if life.reload < at {
                    (life, now, _) = try Self.goes(life, now: now, [life.reload.timeIntervalSince(now)], person, film: film) { _ in pictures }
                }
                let plays: [Played] = Self.moments(life, in: film).filter { $0.at < at.addingTimeInterval(1_800) }
                let yawns: Played = try #require(plays.first, "\(what): \(FilmTrouble.told(life.entries))")
                let wait: TimeInterval = yawns.at.timeIntervalSince(max(at, now))
                #expect(plays.count == 1 && yawns.name == .energyDrops && yawns.who == age && wait > -1 && wait < 420, "\(what): \(plays), \(wait) s")
                // The sky changes with the moment, not before it; and then his day is a tired one.
                let sky: DrawnFilmEntry = try #require(life.entries.first { $0.look.scene.weather == .rain })
                #expect(abs(sky.date.timeIntervalSince(yawns.at)) < 1, "\(what)")
                let goal: DrawnFilmDoing = posture == .resting ? .seatTired : .walkTired
                #expect(Self.doing(life, at: yawns.at.addingTimeInterval(300)) == film.ages[age]?.film(of: goal)?.rawValue, "\(what)")
                let waits: [Double] = [1.3, 9, max(at.timeIntervalSince(now) - 30, 20), 45, 90, 300, 700, 1_500]
                let (_, _, played) = try Self.goes(life, now: now, waits, person, film: film) { _ in pictures }
                #expect(played.filter { $0.name == .energyDrops }.count == 1, "\(what): \(played)")
            }
        }
    }

    @Test("he does not yawn for it where the picture came too late, nor in the hour before bed, asleep, in a workout, in a widget that has just come, or where a phone draws one entry only; nor within half an hour of another moment")
    func noDrop() throws {
        let bedtime: Date = Fixture.at(hour: 23)
        /// When he does it, in minutes after the energy drops; nil: he does not.
        func yawns(
            _ hour: Double, _ posture: Posture = .walking, late: Double = -40, weight: DrawnFigureWeight = .whole, since: Date? = nil, recovers until: Double? = nil
        ) throws -> Double? {
            let at: Date = Fixture.at(hour: hour)
            let now: Date = at.addingTimeInterval(late * 60)
            let person = Person(bedtime: bedtime, recoversUntil: until.map { Fixture.at(hour: $0) }, drops: [at])
            var pictures: [SceneWidgetEntry] = Self.sinks(at: at, posture, from: now)
            if until != nil { pictures = pictures.map { Story.picture(.resting, recovering: true, at: $0.date) } }
            let before = try Self.life([Story.picture(posture, at: now)], Person(bedtime: bedtime), now: now.addingTimeInterval(-900), weight: weight, since: since)
            let life = try Self.life(pictures, person, now: now, record: before.record, weight: weight, since: since)
            #expect(FilmTrouble.of(life.entries, in: Self.film, weight: weight) == [] || weight == .oneEntry)
            return Self.moments(life).first { $0.name == .energyDrops }.map { $0.at.timeIntervalSince(at) / 60 }
        }
        #expect(try yawns(15) != nil && yawns(15, weight: .stillGround) != nil && yawns(15, weight: .oneEntry) == nil)
        // Ten minutes, and the page changes without it.
        #expect(try yawns(15, late: 4) != nil && yawns(15, late: 10) == nil && yawns(15, late: 60) == nil)
        #expect(try yawns(15, .running) == nil && yawns(15, since: Fixture.at(hour: 14.2)) == nil && yawns(15, since: Fixture.at(hour: 13.1)) != nil)
        #expect(try yawns(22.01) == nil && yawns(22.5) == nil && yawns(23.5) == nil && yawns(26) == nil)
        for hour in [21.9, 21.95, 21.98, 21.999] { #expect(try yawns(hour).map { hour + $0 / 60 < 22 } ?? true, "\(hour)") }
        // A workout is over forty minutes before it, and then twenty.
        #expect(try yawns(15, late: -40, recovers: 15.6) != nil && yawns(15, late: -20, recovers: 15.8) == nil)
    }

    @Test("a drop falls between two tenths of a second, as the hours of a forecast do: the yawn and the sky come in one entry, also where he sits and can begin at once")
    func betweenTenths() throws {
        let now: Date = Fixture.at(hour: 14)
        let first = try Self.life([Story.picture(.resting, at: now)], now: now)
        var atOnce = 0
        for index in 0..<40 {
            let drop: Date = now.addingTimeInterval(60 + Double(index) * 7.3 + 0.044)
            let life = try Self.life(Self.sinks(at: drop, .resting, from: now), Person(drops: [drop]), now: now.addingTimeInterval(20), record: first.record)
            let yawns: DrawnFilmEntry = try #require(life.entries.first { $0.place?.channel == "moments" }, "\(drop)")
            let sky: DrawnFilmEntry = try #require(life.entries.first { $0.look.scene.weather == .rain }, "\(drop)")
            #expect(yawns.at == sky.at && yawns.date > drop, "\(yawns.at - sky.at) tenths after the sky")
            if yawns.date.timeIntervalSince(drop) < 0.1 { atOnce += 1 }
        }
        #expect(atOnce > 3, "\(atOnce)")
    }

    @Test("the energy drops twice in a day, and he tells each; one that the next picture puts some minutes later is the same; and a finger just before it is answered first")
    func dropsAgain() throws {
        let (one, two): (Date, Date) = (Fixture.at(hour: 14), Fixture.at(hour: 14.9))
        let now: Date = one.addingTimeInterval(-600)
        let day: [SceneWidgetEntry] = Self.sinks(at: one, from: now) + [Story.picture(spirit: .drained, weather: .rain, at: two)]
        let life = try Self.life(day, Person(drops: [two, one]), now: now)
        func yawns(_ life: DrawnFilmLife) -> [Played] { Self.moments(life).filter { $0.name == .energyDrops } }
        // (For the second there may be no room beside his evening. Then it comes with the next timeline, which is asked for in time.)
        #expect(life.reload < two && FilmTrouble.of(life.entries, in: Self.film) == [])
        let (_, _, played) = try Self.goes(life, now: now, [life.reload.timeIntervalSince(now), 600, 900], Person(drops: [two, one]), film: Self.film) { _ in day }
        let seen: [Date] = played.filter { $0.name == .energyDrops }.map(\.at).sorted()
        #expect(seen.count == 2 && zip(seen, [one, two]).allSatisfy { $0 > $1 && $0 < $1.addingTimeInterval(420) }, "\(seen)")
        for (hour, plays) in [(14.3, false), (14.45, false), (14.9, true)] {
            let at: Date = Fixture.at(hour: hour)
            let then: Date = one.addingTimeInterval(700)
            let again = try Self.life([Story.picture(at: then)] + Self.sinks(at: at, from: then).suffix(1), Person(drops: [at]), now: then, record: life.record)
            #expect(yawns(again).contains { $0.at > then } == plays, "\(hour)")
        }
        let plan: Played = try #require(Self.moments(life).first)
        let touched: Date = plan.at.addingTimeInterval(-3)
        let touch = WidgetTouch(at: touched, row: 1, earlier: 0)
        let answered = try Self.life(day, Person(drops: [one, two]), now: touched.addingTimeInterval(0.4), record: life.record, touch: touch)
        #expect(answered.answers == 1 && Self.moments(answered).first?.name == .energyDrops && Self.moments(answered)[0].at > touched.addingTimeInterval(3))
        #expect(FilmTrouble.of(answered.entries, in: Self.film, touched: true) == [], "\(FilmTrouble.told(answered.entries))")
    }

    // MARK: - Two at once, and none

    @Test("two at once: the owner's answer first, then getting up, the workout, the drop, and nobody yawns right after any of them")
    func twoAtOnce() throws {
        let now: Date = Fixture.at(hour: 14)
        let end: Date = Fixture.at(hour: 15)
        func names(_ pictures: [SceneWidgetEntry], _ person: Person, at now: Date, after record: DrawnFilmRecord? = nil) throws -> [DrawnFilm.Moment.Name] {
            let life = try Self.life(pictures, person, now: now, record: record)
            #expect(FilmTrouble.of(life.entries, in: Self.film) == [], "\(FilmTrouble.told(life.entries))")
            return Self.moments(life).filter { $0.at < now.addingTimeInterval(3_000) }.map(\.name)
        }
        let tells: [SceneWidgetEntry] = [Story.picture(.resting, recovering: true, reading: Story.said(1, at: now), at: now), Story.picture(at: end)]
        #expect(try names(tells, Person(saidAt: now, recoversUntil: end), at: now.addingTimeInterval(1)) == [.saidTired, .workoutOver])
        let sinks: [SceneWidgetEntry] = [Story.picture(.resting, recovering: true, at: now), Story.picture(spirit: .low, at: now.addingTimeInterval(400))]
        #expect(try names(sinks, Person(recoversUntil: end, drops: [now.addingTimeInterval(400)]), at: now) == [.workoutOver])
        // Out training before the day's picture is there, and the forecast has the energy drop a quarter of an hour later.
        let night: Date = Fixture.at(hour: 25)
        let asleep = try Self.life([Story.picture(at: night), .placeholder(.stale, at: Fixture.at(hour: 28))], now: night)
        let up: Date = Fixture.at(day: 1, hour: 6.4)
        let day: [SceneWidgetEntry] = [Story.picture(.resting, recovering: true, at: up), Story.picture(spirit: .low, at: up.addingTimeInterval(900))]
        let person = Person(settledAt: up, wokeAt: up.addingTimeInterval(-4_000), recoversUntil: up.addingTimeInterval(1_800), drops: [up.addingTimeInterval(900)])
        #expect(try names(day, person, at: up.addingTimeInterval(1), after: asleep.record) == [.upShort, .workoutOver])
    }

    @Test("whose film has no row for a moment goes on without it, and the page that goes with it is there in time: so each can be taken out of the table alone")
    func noRow() throws {
        let ways: Set<DrawnFilm.Moment.Name> = [.asleep, .up, .upShort]
        let ages: [FigureAgeLevel: DrawnFilm.Age] = Self.film.ages.mapValues { age in
            DrawnFilm.Age(
                tall: age.tall, channels: age.channels, answers: age.answers, moments: age.moments.filter { ways.contains($0.name) }, ground: age.ground,
                passage: age.passage
            )
        }
        let film = DrawnFilm(
            pxPerUnit: Self.film.pxPerUnit, scale: Self.film.scale, shutter: Self.film.shutter, once: Self.film.once, ages: ages, day: Self.film.day,
            touch: Self.film.touch
        )
        let now: Date = Fixture.at(hour: 14)
        let (drop, end): (Date, Date) = (now.addingTimeInterval(60), Fixture.at(hour: 15))
        let days: [(name: String, person: Person, pictures: [SceneWidgetEntry], page: String)] = [
            ("much", Person(saidAt: now), [Story.picture(reading: Story.said(5, at: now), at: now)], "walk"),
            ("little", Person(saidAt: now), [Story.picture(reading: Story.said(1, at: now), at: now)], "walkTired"),
            ("a workout", Person(recoversUntil: end), Self.recovers(until: end, from: now), "seatTired"),
            ("a drop", Person(drops: [drop]), Self.sinks(at: drop, from: now), "walkTired"),
        ]
        for day in days {
            let before = try Self.life([Story.picture(at: now)], now: now.addingTimeInterval(-900), film: film)
            let life = try Self.life(day.pictures, day.person, now: now.addingTimeInterval(1), record: before.record, film: film)
            #expect(Self.moments(life, in: film).filter { !ways.contains($0.name) } == [] && FilmTrouble.of(life.entries, in: film) == [], "\(day.name)")
            #expect(FilmTrouble.between(before.entries, life.entries, in: film) == [], "\(day.name)")
            #expect(Self.doing(life, at: now.addingTimeInterval(500)) == day.page, "\(day.name): \(FilmTrouble.told(life.entries))")
        }
    }

    @Test("where the trial has ended, or the day's picture, nothing of the day shows: no moment either")
    func noPicture() throws {
        let now: Date = Fixture.at(hour: 14)
        let (drop, end): (Date, Date) = (now.addingTimeInterval(60), Fixture.at(hour: 15))
        for placeholder in [SceneWidgetPlaceholder.locked, .stale, .unavailable, .needsAppUpdate, .noScene] {
            for person in [Person(saidAt: now, recoversUntil: end), Person(drops: [drop]), Person(recoversUntil: end, drops: [drop])] {
                let before = try Self.life([Story.picture(at: now)], now: now.addingTimeInterval(-900))
                let life = try Self.life([.placeholder(placeholder, at: now)], person, now: now.addingTimeInterval(1), record: before.record)
                let day: [Played] = Self.moments(life).filter { $0.name != .asleep && $0.name != .up }
                #expect(day == [], "\(placeholder): \(FilmTrouble.told(life.entries))")
            }
        }
        // And out of the widget's own timeline, where the trial ends in the middle of the afternoon.
        let pictures: [SceneWidgetEntry] = Self.recovers(until: end, from: now)
        let trial = SceneWidgetTimeline(entries: pictures, policy: .atEnd, person: Person(recoversUntil: end)).capped(by: .trial(endsAt: now.addingTimeInterval(30)))
        #expect(trial.person.recoversUntil == end && trial.entries.contains { $0.placeholder == .locked })
        #expect(Self.moments(try Self.life(trial.entries, trial.person, now: now)).allSatisfy { $0.at < now.addingTimeInterval(30) || $0.name == .asleep || $0.name == .up })
    }
}
