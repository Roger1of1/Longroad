import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// The widget's day in the film (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, 3.3): what the day has him do and when, entries that
/// change where nobody sees it, a timeline that goes on where the last one was, and what it costs.
@Suite("The widget's film: its day on the Home Screen")
struct DrawnFilmLifeTests {
    typealias Story = FilmStory

    private static let film: DrawnFilm = MadeUpFilm.film

    private static func life(
        _ timeline: SceneWidgetTimeline, now: Date, record: DrawnFilmRecord? = nil, isLocked: Bool = false, touch: WidgetTouch? = nil,
        weight: DrawnFigureWeight = .whole, pace: DrawnFigureReceipt.Next.Pace = .usual, choice: DrawnFilmMood? = nil, since: Date? = nil,
        build: String = "1", film: DrawnFilm = film
    ) throws -> DrawnFilmLife {
        try #require(DrawnFilmLife(
            timeline, film: film, edges: FilmStory.edges(film), calendar: Fixture.calendar, language: .en, now: now, build: build, record: record,
            isLocked: isLocked, touch: touch, weight: weight, pace: pace, choice: choice, since: since
        ) { $0.parameters.drawnFigureAge })
    }

    private static func life(
        _ entries: [SceneWidgetEntry], now: Date, record: DrawnFilmRecord? = nil, choice: DrawnFilmMood? = nil, since: Date? = nil,
        policy: SceneWidgetTimeline.ReloadPolicy = .atEnd
    ) throws -> DrawnFilmLife {
        try life(SceneWidgetTimeline(entries: entries, policy: policy), now: now, record: record, choice: choice, since: since)
    }

    private static func shown(_ life: DrawnFilmLife, at date: Date) -> DrawnFilmEntry? { life.entries.last { $0.date <= date } }
    private static func doing(_ life: DrawnFilmLife, at date: Date) -> String? { shown(life, at: date)?.place?.channel }
    private static func sight(_ life: DrawnFilmLife, at date: Date) throws -> FilmSight {
        FilmSight(try #require(shown(life, at: date)), at: DrawnFilmLane.tenth(date), in: film)
    }

    /// Where the timeline does not show for a while what the day wants: the next one is at `end`.
    private static func missed(
        _ life: DrawnFilmLife, of timeline: SceneWidgetTimeline, in film: DrawnFilm, last: FigureAgeLevel?, from start: Date, until end: Date
    ) -> [String] {
        let day = DrawnFilmDay(
            timeline, hours: film.day, calendar: Fixture.calendar, language: .en, since: nil, last: last, choice: nil, age: { $0.parameters.drawnFigureAge }
        )
        let wishes: [DrawnFilmWish] = day?.wishes(from: start, until: end) ?? []
        // Every change until the next timeline was asked for; what comes after that only as far as there is room for it, and so in an hour in which
        // the person changes, for that takes a third of all there is.
        let near: Int = DrawnFilmLane.tenth(life.reload)
        let timers: Int = life.entries.reduce(0) { $0 + film.timers(of: $1) }
        let isFull: Bool = life.entries.contains { if case .changes = $0.shows { true } else { false } }
        return wishes.enumerated().compactMap { index, wish in
            let until: Int = index + 1 < wishes.count ? wishes[index + 1].at : DrawnFilmLane.tenth(end)
            // The way there takes a door of the film he is in, three minutes off at the most, and the way itself; for a stand, into a workout or where
            // somebody else is to come, a door of the seat's film after it, and after what he has begun meanwhile.
            guard until - wish.at > 6_000, let entry = life.entries.last(where: { $0.at < until }), let place = entry.place else { return nil }
            // (Somebody else takes a third of the room, and a page after that.)
            let isAnother: Bool = entry.age != wish.mood.age
            guard until <= near && !isFull && timers + (isAnother ? 380 : 0) <= 800 || timers + (isAnother ? 500 : 120) <= 800 else { return nil }
            let goal: String? = film.ages[entry.age]?.film(of: wish.mood.doing)?.rawValue
            if place.channel != goal { return "\(wish.at): \(wish.mood) is asked for, and he is in \(place.channel)" }
            if entry.age != wish.mood.age, goal != "sleep" { return "\(wish.at): \(entry.age), not \(wish.mood.age)" }
            if entry.look != wish.look, until <= near { return "\(wish.at): \(wish.look) is asked for, and \(entry.look) is there" }
            return nil
        }
    }

    /// The drops of energy that the timeline says nothing of, though it is there for ten minutes after them (until `end`) and nothing is in their way: no
    /// other moment of his day in the half hour before, no run and no night, nothing else that the day wants meanwhile, and nobody else who is to come (for
    /// that takes a third of all the room there is).
    private static func silent(
        _ life: DrawnFilmLife, of timeline: SceneWidgetTimeline, in film: DrawnFilm, last: FigureAgeLevel?, until end: Date
    ) -> [Date] {
        let day = DrawnFilmDay(
            timeline, hours: film.day, calendar: Fixture.calendar, language: .en, since: nil, last: last, choice: nil, age: { $0.parameters.drawnFigureAge }
        )
        let moments: [DrawnFilmPlayed] = life.record.played ?? []
        let isFull: Bool = life.entries.contains { if case .changes = $0.shows { true } else { false } }
        return timeline.person.drops.filter { drop in
            guard !isFull, drop > life.record.date, drop <= life.reload, drop.addingTimeInterval(600) < end else { return false }
            let at: Int = DrawnFilmLane.due(drop)
            let wishes: [DrawnFilmWish] = day?.wishes(from: drop.addingTimeInterval(-300), until: drop.addingTimeInterval(600)) ?? []
            let doing: Set<DrawnFilmDoing> = Set(wishes.map(\.mood.doing))
            let isCrowded: Bool = moments.contains { $0.name != .energyDrops && $0.at > at - 18_000 && $0.at < at + 6_000 }
            let isQuiet: Bool = wishes.count == 2 && doing.isDisjoint(with: [.run, .sleep]) && wishes[1].mood.age == shown(life, at: drop)?.age
            let hour: Double = drop.timeIntervalSince(Fixture.day0).truncatingRemainder(dividingBy: 86_400) / 3_600
            guard !isCrowded, isQuiet, (10..<20).contains(hour) else { return false }
            return !moments.contains { $0.name == .energyDrops && (at - DrawnFilm.Part.quiet...at + 6_000).contains($0.at) }
        }
    }

    /// Two dozen, and those out of eight hundred in which something was found (2 January 2027), in the engine or in what was asked of it here.
    static let seeds: [Int] = [Int](1...24) + [35, 46, 90, 96, 133, 162, 522, 642]

    @Test("two days of anybody's, the system late or the app asking at any moment: no change can be seen, the day's wishes are on the screen, its moments come in their time and once, and no timeline is more than the widget bears", arguments: FilmUnderTest.all, DrawnFilmLifeTests.seeds)
    func anyDay(played: FilmUnderTest, seed: Int) throws {
        let film: DrawnFilm = played.film
        var dice = DrawnFilmSeen.Dice(state: UInt64(seed) &* 7_919)
        let story = Story.made(up: UInt64(seed), days: 2)
        let end: Date = Fixture.at(day: 2, hour: 12)
        var now: Date = Fixture.at(hour: Double.random(in: 7...23, using: &dice)).addingTimeInterval(Double(Int.random(in: 0..<10, using: &dice)) / 10)
        var timeline: SceneWidgetTimeline = story.timeline(at: now)
        var life: DrawnFilmLife = try Self.life(timeline, now: now, film: film)
        var last: FigureAgeLevel?
        let begins: Date = now
        var played: Set<DrawnFilmPlayed> = []
        while now < end {
            #expect(FilmTrouble.of(life.entries, in: film) == [], "seed \(seed) at \(now): \(FilmTrouble.told(life.entries))")
            #expect(life.reload.timeIntervalSince(now) >= 3_600 && life.reload.timeIntervalSince(now) <= 7_200, "seed \(seed) at \(now)")
            // The app asks when it has something new, now and then for nothing, and the system comes late, sometimes by hours.
            let late: Double = Int.random(in: 0..<6, using: &dice) == 0 ? Double.random(in: 0...20_000, using: &dice) : Double.random(in: 0...600, using: &dice)
            let news: Date? = story.news(after: now, until: end).first?.addingTimeInterval(Double.random(in: 0.3...20, using: &dice))
            let whim: Date = now.addingTimeInterval(Double.random(in: 0.5...30_000, using: &dice))
            let next: Date = min(life.reload.addingTimeInterval(late), news ?? .distantFuture, whim)
            #expect(Self.missed(life, of: timeline, in: film, last: last, from: now, until: next) == [], "seed \(seed) from \(DrawnFilmLane.tenth(now)) until \(DrawnFilmLane.tenth(next)): \(FilmTrouble.told(life.entries))")
            #expect(Self.silent(life, of: timeline, in: film, last: last, until: next) == [], "seed \(seed) at \(now): \(FilmTrouble.told(life.entries))")
            last = life.record.shown(at: DrawnFilmLane.tenth(next))?.age
            timeline = story.timeline(at: next)
            let after: DrawnFilmLife = try Self.life(timeline, now: next, record: life.record, film: film)
            let what = "seed \(seed), \(DrawnFilmLane.tenth(next) - DrawnFilmLane.tenth(now)) tenths later"
            // (He answers the owner at once: the app is in front of the widget then.)
            let (old, new) = (life.record, after.record)
            let begun: Set<DrawnFilmPlayed> = Set(new.played(by: new.at)).subtracting(old.played(by: new.at))
            let says: Bool = begun.contains { $0.name == .saidGood || $0.name == .saidTired }
            if !says {
                #expect(FilmTrouble.between(life.entries, after.entries, in: film) == [], "\(what): \(FilmTrouble.told(life.entries)), then \(FilmTrouble.told(after.entries))")
            }
            // (Out of both: what the old one had begun it forgets after three hours, and the system may come later than that.)
            played.formUnion((old.played ?? []).filter { $0.at <= new.at } + new.played(by: new.at))
            (now, life) = (next, after)
        }
        #expect(story.untimely(played, from: begins, until: now) == [], "seed \(seed)")
    }

    @Test("asked for just before something was due, the next timeline brings that as it was, whatever the app has to say by then: whichever of the two is on the screen, it shows the same", arguments: FilmUnderTest.all, [DrawnFigureWeight.whole, .stillGround])
    func justBefore(played: FilmUnderTest, weight: DrawnFigureWeight) throws {
        let film: DrawnFilm = played.film
        var kinds: Set<String> = []
        for seed in 1...6 {
            let story = Story.made(up: UInt64(seed), days: 1)
            let now: Date = Fixture.at(hour: 7 + 2.3 * Double(seed))
            let life = try Self.life(story.timeline(at: now), now: now, weight: weight, film: film)
            for due in life.entries.dropFirst() {
                for tenths in [1, 5, 9, 16, 23, 30] {
                    let then: Date = DrawnFilmLane.date(due.at - tenths)
                    // (Another road and another sky than any the day has had.)
                    let news: SceneWidgetEntry = Story.picture(age: due.age, weather: .rain, slope: .go, at: then)
                    let after = try Self.life(
                        SceneWidgetTimeline(entries: [news], policy: .atEnd), now: then, record: life.record, weight: weight, film: film
                    )
                    let what = "seed \(seed), \(tenths) tenths before \(due.at): \(FilmTrouble.told(life.entries)), then \(FilmTrouble.told(after.entries))"
                    #expect(FilmTrouble.between(life.entries, after.entries, in: film) == [], "\(what)")
                    #expect(FilmTrouble.of(after.entries, in: film, weight: weight) == [], "\(what)")
                    // It comes when it was to come, or a little sooner out of the same rest. (A last picture that stands still is no longer the last.)
                    let taken: DrawnFilmEntry = try #require(after.entries.last { $0.at <= due.at })
                    if case .still = due.shows { kinds.insert("still") } else {
                        #expect(taken.shows == due.shows && taken.age == due.age, "\(what)")
                        kinds.insert(taken.at == due.at ? "then" : "at once")
                    }
                    #expect(taken.look.scene == due.look.scene, "\(what)")
                    // And what the app has to say comes after it.
                    #expect(after.entries.contains { $0.look.scene.slope == .go && $0.at >= due.at + 50 }, "\(what)")
                }
            }
        }
        #expect(kinds == ["still", "then", "at once"])
    }

    /// A day as the app draws it ahead: the half hours of the dusk, rain from ten past six on, and the picture that waits from four on.
    private static func aWholeDay(_ age: FigureAgeLevel, from now: Date) -> [SceneWidgetEntry] {
        let hours: [Double] = [17, 17.5, 18, 18 + 1.0 / 6, 18.5, 19, 19.5, 20]
        let dusk: [SceneWidgetEntry] = hours.map { Story.picture(age: age, weather: $0 > 18 ? .rain : .clear, at: Fixture.at(hour: $0)) }
        let first: SceneWidgetEntry = Story.picture(age: age, at: now)
        return [first] + dusk.filter { $0.date > now } + [.placeholder(.stale, at: Fixture.at(day: 1, hour: 4))]
    }

    @Test("nobody asks again until the next morning: the rain comes, the night falls, he sits down, sleeps and waits for the day, each at its hour", arguments: FigureAgeLevel.allCases)
    func nobodyAsks(age: FigureAgeLevel) throws {
        for hour in [10.2, 14.08, 16.33, 17.67, 18.9] {
            let now: Date = Fixture.at(hour: hour)
            let life = try Self.life(Self.aWholeDay(age, from: now), now: now)
            let what = "\(age), made at \(hour)"
            #expect(FilmTrouble.of(life.entries, in: Self.film) == [], "\(what)")
            #expect(Self.doing(life, at: Fixture.at(hour: 21.9)) == "walk", "\(what)")
            #expect(Self.shown(life, at: Fixture.at(hour: 21.9))?.look.scene.light.paintsNight == true, "\(what)")
            #expect(Self.doing(life, at: Fixture.at(hour: 22.1)) == "seatTired", "\(what)")
            #expect(Self.shown(life, at: Fixture.at(hour: 22.1))?.look.scene.weather == .rain, "\(what)")
            #expect(Self.doing(life, at: Fixture.at(hour: 23.1)) == "sleep", "\(what)")
            #expect(Self.shown(life, at: Fixture.at(hour: 28.1))?.look.scene.placeholder == .stale || hour > 17, "\(what)")
            // And at the very end one picture that stands, whoever still looks.
            #expect(life.entries.last?.place == nil && life.entries.last?.shows != nil, "\(what)")
            #expect(try Self.sight(life, at: Fixture.at(day: 3, hour: 12)).rests, "\(what)")
        }
    }

    @Test("a timeline made in the middle of another one comes to the same entries: what counts is where he is")
    func inTheMiddle() throws {
        for seed in 1...6 {
            let story = Story.made(up: UInt64(seed), days: 1)
            let now: Date = Fixture.at(hour: 9 + Double(seed))
            let life = try Self.life(story.timeline(at: now), now: now)
            for seconds in stride(from: 11.3, to: 6_000, by: 731.7) {
                let later: Date = now.addingTimeInterval(seconds)
                // The same pictures as before, whatever the app has learned since.
                let again = try Self.life(story.timeline(at: now), now: later, record: life.record)
                // (Until the next one was asked for. Where that is sooner than in two hours, this one had no more room.)
                let between: Range<Int> = DrawnFilmLane.tenth(later) + 1..<max(DrawnFilmLane.tenth(life.reload), DrawnFilmLane.tenth(later) + 1)
                func rest(_ life: DrawnFilmLife) -> [String] {
                    life.entries.filter { between.contains($0.at) }.map { entry in
                        let sight = FilmSight(entry, at: entry.at + 40, in: Self.film)
                        return "\(entry.at) \(entry.place?.channel ?? "") \(sight) \(entry.look.scene.minute) \(entry.look.scene.weather.map(\.rawValue) ?? "")"
                    }
                }
                #expect(rest(again) == rest(life), "seed \(seed), \(seconds) s later")
            }
        }
    }

    @Test("what the day has him do: a workout runs, a very low morning sits, a workout not got over and the hour before bed with a heavy head, a desk day walks, a tired one slowly")
    func moods() {
        func doing(
            _ posture: Posture = .walking, _ spirit: SpiritBand = .steady, recovering: Bool = false, focus: Bool = false, evening: Bool = false,
            asleep: Bool = false, new: Bool = false
        ) -> DrawnFilmDoing {
            let picture: SceneWidgetEntry = Story.picture(posture, spirit: spirit, recovering: recovering, focusActive: focus)
            return DrawnFilmMood(picture, age: .middle, isEvening: evening, isAsleep: asleep, isNew: new).doing
        }
        #expect(doing() == .walk && doing(.standing) == .walk && doing(.reading) == .walk && doing(.resting) == .seat && doing(.running) == .run)
        #expect(SpiritBand.allCases.map { doing(.walking, $0) } == [.walk, .walk, .walkTired, .walkTired])
        #expect(SpiritBand.allCases.map { doing(.resting, $0) } == [.seat, .seat, .seatTired, .seatTired])
        #expect(doing(recovering: true) == .seatTired && doing(.walking, .drained, recovering: true) == .seatTired)
        #expect(doing(evening: true) == .seatTired && doing(.running, .high, evening: true) == .seatTired && doing(evening: true, asleep: true) == .sleep)
        // In a focus session he does what it has the person do, at any hour.
        #expect(doing(.reading, focus: true, evening: true, asleep: true) == .seat && doing(.walking, focus: true, evening: true) == .walk)
        #expect(doing(.running, focus: true) == .run && doing(.standing, .low, focus: true) == .walkTired)
        // New: up and out walking, whatever the hour.
        #expect(doing(evening: true, asleep: true, new: true) == .walk && doing(.resting, recovering: true, new: true) == .walk)
        func waits(_ reason: SceneWidgetPlaceholder, evening: Bool = false, asleep: Bool = false) -> DrawnFilmDoing {
            DrawnFilmMood(.placeholder(reason, at: Fixture.day0), age: .child, isEvening: evening, isAsleep: asleep, isNew: false).doing
        }
        #expect(waits(.noScene) == .walk && waits(.stale) == .walk && waits(.stale, asleep: true) == .sleep && waits(.noScene, evening: true) == .seatTired)
        #expect(waits(.locked) == .seat && waits(.unavailable) == .walk)
    }

    @Test("the widget is new for an hour, at night too: he is out walking; then the hour has its way, and he sits down and sleeps")
    func new() throws {
        let now: Date = Fixture.at(hour: 23.5)
        let life = try Self.life([Story.picture(at: now)], now: now, since: now.addingTimeInterval(-60))
        #expect(Self.doing(life, at: now) == "walk" && Self.doing(life, at: now.addingTimeInterval(3_500)) == "walk")
        #expect(Self.doing(life, at: now.addingTimeInterval(3_600 + 200)) == "sleep" && FilmTrouble.of(life.entries, in: Self.film) == [])
        // Nobody knows him yet, and there is not one picture: he walks all the same, and a child does.
        let empty = try Self.life([.placeholder(.noScene, at: Fixture.at(hour: 10))], now: Fixture.at(hour: 10), since: nil)
        #expect(Self.doing(empty, at: Fixture.at(hour: 10)) == "walk" && empty.entries.allSatisfy { $0.age == .child })
        #expect(empty.reload == Fixture.at(hour: 11))
    }

    @Test("a picture that waits keeps him as old as he was; nothing of him is shown where the trial has ended or everything was deleted, at once")
    func placeholders() throws {
        let now: Date = Fixture.at(hour: 10)
        let old = try Self.life([Story.picture(age: .old, weather: .rain, at: now)], now: now)
        let later: Date = now.addingTimeInterval(1_000)
        for reason in SceneWidgetPlaceholder.allCases {
            let life = try Self.life([.placeholder(reason, at: later)], now: later, record: old.record)
            let hides: Bool = reason == .locked || reason == .noScene
            #expect(life.entries.allSatisfy { $0.age == (hides ? .child : .old) }, "\(reason)")
            #expect(life.entries.first?.look.scene.placeholder == (hides ? reason : nil), "\(reason)")
            #expect(Self.shown(life, at: later.addingTimeInterval(200))?.look.scene.placeholder == reason)
            #expect(FilmTrouble.of(life.entries, in: Self.film) == [] && life.reload == later.addingTimeInterval(3_600))
            #expect(hides || FilmTrouble.between(old.entries, life.entries, in: Self.film) == [], "\(reason)")
        }
        // The same picture that waits goes on like any other.
        let locked = try Self.life([.placeholder(.locked, at: now)], now: now)
        let still = try Self.life([.placeholder(.locked, at: later)], now: later, record: locked.record)
        #expect(FilmTrouble.between(locked.entries, still.entries, in: Self.film) == [] && Self.doing(still, at: later) == "seat")
    }

    /// Who is there from `start` on, each with when they come (in hours after it).
    private static func people(_ life: DrawnFilmLife, from start: Date) -> [String] {
        var seen: [(who: FigureAgeLevel, at: Date)] = []
        for entry in life.entries where entry.age != seen.last?.who { seen.append((entry.age, entry.date)) }
        return seen.map { "\($0.who.rawValue) \(($0.at.timeIntervalSince(start) / 3_600 * 10).rounded(.down) / 10)" }
    }

    @Test("an age that is not known never changes the person: he stays who he was, until the day says it again; only where nobody was ever known is he the child")
    func unknownAge() throws {
        let now: Date = Fixture.at(hour: 9)
        func at(_ hours: Double) -> Date { now.addingTimeInterval(hours * 3_600) }
        let gap: [SceneWidgetEntry] = [Story.picture(age: .old, at: now), Story.picture(age: nil, weather: .rain, at: at(1)), Story.picture(age: .middle, at: at(2))]
        let life = try Self.life(gap, now: now)
        #expect(Self.people(life, from: now) == ["old 0.0", "middle 2.0"] && FilmTrouble.of(life.entries, in: Self.film) == [])
        #expect(Self.shown(life, at: at(1.1))?.look.scene.weather == .rain, "the day goes on without it")
        // Until the end of the timeline, and through a picture that waits.
        let open: [SceneWidgetEntry] = [Story.picture(age: .old, at: now), Story.picture(age: nil, at: at(1)), .placeholder(.stale, at: at(3)), Story.picture(age: nil, at: at(5))]
        #expect(Self.people(try Self.life(open, now: now), from: now) == ["old 0.0"])
        // The next timeline begins without one: he is who is on the screen, in the same film, and in another build's too.
        let later: Date = at(1.5)
        let unknown: [SceneWidgetEntry] = [Story.picture(age: nil, at: at(1))]
        let next = try Self.life(unknown, now: later, record: life.record)
        #expect(Self.people(next, from: later) == ["old 0.0"] && FilmTrouble.between(life.entries, next.entries, in: Self.film) == [])
        let updated = try Self.life(SceneWidgetTimeline(entries: unknown, policy: .atEnd), now: later, record: life.record, build: "2")
        #expect(Self.people(updated, from: later) == ["old 0.0"])
        // Who he was last the app knows better than the widget: the picture says it, and the record is asked only where it does not.
        let told: [SceneWidgetEntry] = [Story.picture(age: nil, last: .old, at: at(1))]
        #expect(Self.people(try Self.life(told, now: later), from: later) == ["old 0.0"], "a widget put on the Home Screen just now")
        let young = try Self.life([Story.picture(age: .child, at: now)], now: now)
        #expect(Self.people(try Self.life(unknown, now: later, record: young.record), from: later) == ["child 0.0"])
        let corrected = try Self.life(told, now: later, record: young.record)
        #expect(Self.people(corrected, from: later).map { String($0.prefix(3)) } == ["chi", "old"] && FilmTrouble.of(corrected.entries, in: Self.film) == [])
        // Nobody was ever known, or nothing of the last day may show.
        #expect(Self.people(try Self.life(unknown, now: later), from: later) == ["child 0.0"])
        for reason in [SceneWidgetPlaceholder.locked, .noScene] {
            let hidden = try Self.life([.placeholder(reason, at: at(1))], now: later, record: life.record)
            #expect(Self.people(hidden, from: later) == ["child 0.0"], "\(reason)")
        }
    }

    @Test("nothing is said of the age of a person who is only kept: the words are the day's own, whoever stands there")
    func unspokenAge() throws {
        let now: Date = Fixture.at(hour: 9)
        let ages: [LocalizedCopy] = [
            WidgetFacts.Why.child, WidgetFacts.Why.usualSelf, WidgetFacts.Why.old, WidgetFacts.Why.unwell, WidgetFacts.Why.childSlept, WidgetFacts.Why.oldSlept,
        ]
        // A morning with a night and without, with a sentence and without.
        for subtitle in ["", "Take a 25-min walk"] {
            for night in [NightHours(asleepHours: 5.8, usualHours: 7.6), nil] {
                let day = SceneWidgetEntry(
                    date: now, parameters: Self.parameters(subtitle: subtitle, night: night), showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
                )
                let timeline = SceneWidgetTimeline(entries: [day], policy: .atEnd, morningEnds: now.addingTimeInterval(7_200))
                var said: Set<String> = []
                for who in FigureAgeLevel.allCases {
                    let before = try Self.life([Story.picture(age: who, at: now.addingTimeInterval(-3_600))], now: now.addingTimeInterval(-3_600))
                    let life = try Self.life(timeline, now: now, record: before.record)
                    #expect(life.entries.allSatisfy { $0.age == who })
                    said.formUnion(life.entries.prefix(1).map(\.look.spoken))
                }
                let words: String = try #require(said.first)
                #expect(said.count == 1 && !words.isEmpty && ages.allSatisfy { !words.contains($0.en) }, "\(said)")
            }
        }
    }

    /// The Internal build's touch test (Widget/DrawnFigure/TouchTestWidget.swift), which tools/widget-sim-check.sh touches and finds by these words
    /// (`touchTestLabel` in UITests/WidgetSimCheckTests.swift; `WidgetFactsTests` holds the three together).
    @Test("the touch test's old man is out walking at every hour, a made-up morning long, and his words begin as the check looks for them")
    func theTouchTest() throws {
        let morning = SceneParameters(
            slopeTier: .care, position: 0.08, projectedPosition: nil, weather: .cloudy, body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version, figureAge: .old,
            figureAgeCause: .sleepLength, readout: DayReadout(night: NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
        )
        for hour in stride(from: 0.4, to: 24, by: 3.1) {
            let now: Date = Fixture.at(hour: hour)
            let picture = SceneWidgetEntry(date: now, parameters: morning, showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil)
            let day = SceneWidgetTimeline(entries: [picture], policy: .never, morningEnds: now.addingTimeInterval(2 * 86_400)).alone(calendar: Fixture.calendar)
            let life = try Self.life(day, now: now, choice: DrawnFilmMood(age: .old, doing: .walk))
            #expect(life.entries.dropLast().allSatisfy { $0.age == .old && $0.place?.channel == "walk" }, "at \(hour)")
            #expect(life.entries.allSatisfy { $0.look.spoken.hasPrefix("Slept 5h 50m, so you look old") }, "at \(hour)")
        }
    }

    private static func parameters(subtitle: String, night: NightHours?) -> SceneParameters {
        SceneParameters(
            slopeTier: .care, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: subtitle, ageLine: "", sceneVersion: SceneEngine.version,
            figureAge: nil, readout: DayReadout(night: night)
        )
    }

    @Test("somebody of another age comes where he stands, and nobody is woken for it")
    func anotherAge() throws {
        let now: Date = Fixture.at(hour: 10)
        for (one, next) in [(FigureAgeLevel.old, FigureAgeLevel.child), (.child, .old), (.middle, .child)] {
            let change: Date = now.addingTimeInterval(1_800)
            let day: [SceneWidgetEntry] = [Story.picture(age: one, at: now), Story.picture(age: next, at: change)]
            let life = try Self.life(day, now: now)
            // (The next seat, three minutes off at the most, and there the next stand, four at the most.)
            let first: DrawnFilmEntry = try #require(life.entries.first { $0.age == next })
            #expect(first.date >= change && first.date < change.addingTimeInterval(430))
            #expect(try Self.sight(life, at: first.date).him == "stand" && Self.sight(life, at: first.date.addingTimeInterval(-0.5)).him == "stand")
            // In the morning he wakes and gets up, and there, before he sets off, the other one comes: a quarter of a minute after he was asleep. (Nobody
            // has told the widget of the night, so he gets up by himself.)
            let night: Date = Fixture.at(hour: 25)
            let asleep: [SceneWidgetEntry] = [Story.picture(age: one, at: night), Story.picture(age: next, at: night.addingTimeInterval(600))]
            let nightly = try Self.life(asleep, now: night)
            #expect(Self.shown(nightly, at: Fixture.at(hour: 30.99))?.age == one && Self.doing(nightly, at: Fixture.at(hour: 30.99)) == "sleep")
            let wakes: DrawnFilmEntry = try #require(nightly.entries.first { $0.place?.channel == "moments" })
            let comes: DrawnFilmEntry = try #require(nightly.entries.first { $0.age == next })
            #expect(wakes.age == one && comes.at - wakes.at > 50 && comes.at - wakes.at < 150 && wakes.date < Fixture.at(hour: 31).addingTimeInterval(90))
            #expect(Self.shown(nightly, at: Fixture.at(hour: 31.2))?.age == next && Self.doing(nightly, at: Fixture.at(hour: 31.2)) == "walk")
        }
    }

    @Test("the day makes him somebody else while he wakes and gets up: the other one comes before he sets off; a moment later, at the next stand there is")
    func anotherWhileHeGetsUp() throws {
        let night: Date = Fixture.at(hour: 25)
        let nightly = try Self.life([Story.picture(age: .old, at: night)], now: night)
        let wakes: DrawnFilmEntry = try #require(nightly.entries.first { $0.place?.channel == "moments" })
        let place: DrawnFilmPlace = try #require(wakes.place)
        let stands: Int = try #require(Self.film.ages[.old]?.stands(place, at: wakes.at))
        for tenths in stride(from: 1, to: 400, by: 13) {
            let known: Date = DrawnFilmLane.date(wakes.at + tenths)
            let life = try Self.life([Story.picture(age: .child, at: known)], now: known, record: nightly.record)
            #expect(FilmTrouble.of(life.entries, in: Self.film) == [], "\(tenths): \(FilmTrouble.told(life.entries))")
            #expect(FilmTrouble.between(nightly.entries, life.entries, in: Self.film) == [], "\(tenths)")
            let comes: DrawnFilmEntry = try #require(life.entries.first { $0.age == .child })
            // (He stands there for a second and a half, seven tenths before the change and seven after it. Nobody comes in the first five seconds of a
            // timeline, in which the system may still have the last one on the screen.)
            let inTime: Bool = wakes.at + tenths <= stands - 50
            #expect(inTime ? (stands + 7...stands + 8).contains(comes.at) : comes.at > stands + 200 && comes.at < stands + 6_000, "\(tenths): \(comes.at - stands)")
        }
    }

    @Test("a workout: he sets off into the run, and when it is over he sits with a heavy head until he has got over it")
    func workout() throws {
        let now: Date = Fixture.at(hour: 17.2)
        let day: [SceneWidgetEntry] = [
            Story.picture(age: .child, at: now), Story.picture(.running, age: .child, at: now.addingTimeInterval(600)),
            Story.picture(age: .child, recovering: true, at: now.addingTimeInterval(3_000)), Story.picture(age: .child, at: now.addingTimeInterval(5_400)),
        ]
        let life = try Self.life(day, now: now)
        #expect([590, 1_030, 2_990, 3_110, 5_390].map { Self.doing(life, at: now.addingTimeInterval($0)) } == ["walk", "run", "run", "seatTired", "seatTired"])
        // (That he is up again has no room beside his evening: it comes with the next timeline, which is asked for before that.)
        #expect(life.reload >= now.addingTimeInterval(3_600) && life.reload <= now.addingTimeInterval(5_100))
        let next = try Self.life(Array(day.dropFirst(2)), now: life.reload, record: life.record)
        #expect(Self.doing(next, at: now.addingTimeInterval(5_390)) == "seatTired" && Self.doing(next, at: now.addingTimeInterval(5_590)) == "walk")
        let older = try Self.life(day.map { Story.picture($0.parameters.posture, age: .old, recovering: $0.parameters.recovering, at: $0.date) }, now: now)
        #expect(Self.doing(older, at: now.addingTimeInterval(700)) == "walk", "the older man has no run")
        #expect(FilmTrouble.of(life.entries + [], in: Self.film) == [] && FilmTrouble.of(older.entries, in: Self.film) == [])
    }

    @Test("more changes than a timeline bears: what does not fit comes with the next one, which is asked for sooner, but never within the hour")
    func tooMany() throws {
        let now: Date = Fixture.at(hour: 12)
        let weathers: [Weather] = [.clear, .cloudy, .rain]
        func sky(every minutes: Int) -> [SceneWidgetEntry] {
            (0..<13).map { Story.picture(weather: weathers[$0 % 3], at: now.addingTimeInterval(Double($0 * minutes) * 60)) }
        }
        let quarters = try Self.life(sky(every: 15), now: now)
        // The fifth sky comes after an hour and a quarter, and there is no room for it beside his evening: five minutes before it.
        #expect(FilmTrouble.of(quarters.entries, in: Self.film) == [] && quarters.reload == now.addingTimeInterval(4_200))
        // Four more skies within the hour, where no other timeline can be; for a system that does not come, the night, as he walks.
        let hours: [Double] = quarters.entries.dropFirst().dropLast().map { ($0.date.timeIntervalSince(now) / 900).rounded(.down) / 4 }
        #expect(hours == [0.25, 0.5, 0.75, 1, 6.75] && quarters.entries.dropLast().last?.place?.channel == "walk", "\(hours)")
        // Two within the hour, and the third after it; then his evening, until he sleeps.
        let halves = try Self.life(sky(every: 25), now: now)
        #expect(halves.reload == now.addingTimeInterval(3 * 1_500 - 300) && halves.entries.count == 9, "\(halves.entries.count)")
        #expect(halves.entries.dropLast().last?.place?.channel == "sleep", "\(halves.entries.map { $0.place?.channel ?? "" })")
        let fives = try Self.life(sky(every: 5), now: now)
        #expect(FilmTrouble.of(fives.entries, in: Self.film) == [] && fives.reload == now.addingTimeInterval(3_600))
        // And when the day itself asks, it is asked: the store could not be read.
        let soon = try Self.life([.placeholder(.unavailable, at: now)], now: now, policy: .after(now.addingTimeInterval(900)))
        let past = try Self.life([.placeholder(.unavailable, at: now)], now: now, policy: .after(now.addingTimeInterval(-900)))
        #expect(soon.reload == now.addingTimeInterval(900) && past.reload == now.addingTimeInterval(60))
    }

    @Test("a phone that does not draw the whole gets his day over a still ground, half of what counts; one that does not draw that either gets what he does now, and the next change when it comes")
    func lighter() throws {
        for age in FigureAgeLevel.allCases {
            let now: Date = Fixture.at(hour: 16.33)
            let day = SceneWidgetTimeline(entries: Self.aWholeDay(age, from: now), policy: .atEnd)
            func timers(_ life: DrawnFilmLife) -> [Int] { life.entries.map { Self.film.timers(of: $0, life.weight) } }
            let whole = try Self.life(day, now: now)
            let still = try Self.life(day, now: now, weight: .stillGround)
            #expect(whole.weight == .whole && still.weight == .stillGround && timers(whole).max() == 120 && timers(still).max() == 60)
            #expect(FilmTrouble.of(still.entries, in: Self.film, weight: .stillGround) == [], "\(age): \(timers(still))")
            for hour in [16.5, 19.1, 21.9, 22.1, 23.1] {
                #expect(Self.doing(still, at: Fixture.at(hour: hour)) == Self.doing(whole, at: Fixture.at(hour: hour)), "\(age) at \(hour)")
            }
            // (The dusk begins at five: the next timeline is asked for a little before that, but not within the hour.)
            let one = try Self.life(day, now: now, weight: .oneEntry)
            #expect(one.entries.count == 2 && one.entries.last?.place == nil && timers(one) == [60, 0], "\(age)")
            #expect(FilmTrouble.of(one.entries, in: Self.film, weight: .oneEntry) == [] && one.entries.first?.shows == whole.entries.first?.shows)
            #expect(one.reload == now.addingTimeInterval(3_600), "\(age)")
        }
    }

    @Test("a finger is answered in the lightest one too, and the day is there after the answer")
    func lighterTouched() throws {
        let begun: Date = Fixture.at(hour: 10)
        let day = SceneWidgetTimeline(entries: [Story.picture(at: begun), Story.picture(weather: .rain, at: begun.addingTimeInterval(2_400))], policy: .atEnd)
        for weight in DrawnFigureWeight.allCases {
            let before = try Self.life(day, now: begun, weight: weight)
            let now: Date = begun.addingTimeInterval(1_000)
            let touch = WidgetTouch(at: now.addingTimeInterval(-0.2), row: 1)
            let life = try Self.life(day, now: now, record: before.record, touch: touch, weight: weight)
            let channels: [String?] = life.entries.map { $0.place?.channel }
            let isLeast: Bool = weight == .oneEntry
            #expect(life.answers == 1 && channels.contains { $0?.hasSuffix("Answers") == true }, "\(weight)")
            #expect(life.entries.dropLast().contains { $0.look.scene.weather == .rain } != isLeast, "\(weight): \(channels)")
            #expect(channels.last == .some(nil) && channels.dropLast().last == "walk" && life.entries.count <= (isLeast ? 4 : 7), "\(weight): \(channels)")
        }
    }

    @Test("the first timeline of a widget that has just come shows him and the ground that moves as every other does, holds what he does now and the next change, and is over in five minutes; a finger is answered in it", arguments: FilmUnderTest.all, FigureAgeLevel.allCases)
    func theFirstOne(played: FilmUnderTest, age: FigureAgeLevel) throws {
        let film: DrawnFilm = played.film
        for (weight, most) in [(DrawnFigureWeight.whole, 240), (.stillGround, 120)] {
            for hour in [0.3, 7.2, 10.2, 14.08, 17.67, 18.9, 21.95, 23.6] {
                let now: Date = Fixture.at(hour: hour)
                let day = SceneWidgetTimeline(entries: Self.aWholeDay(age, from: now), policy: .atEnd)
                let usual = try Self.life(day, now: now, weight: weight, since: now, film: film)
                let first = try Self.life(day, now: now, weight: weight, pace: .first, since: now, film: film)
                let what = "\(age) at \(hour), \(weight): \(FilmTrouble.told(first.entries))"
                let timers: [Int] = first.entries.map { film.timers(of: $0, weight) }
                #expect(first.entries.first?.shows == usual.entries.first?.shows && first.weight == weight && timers.first == most / 2, "\(what)")
                // (Where the next change is his sleep, his head sinks first, in an entry of its own.)
                #expect(timers.reduce(0, +) <= most && first.entries.count <= 4 && FilmTrouble.of(first.entries, in: film, weight: weight) == [], "\(what)")
                #expect(first.reload == now.addingTimeInterval(300) && usual.reload >= now.addingTimeInterval(3_600), "\(what)")
                // And the next one goes on with the same film, and has his day.
                let next = try Self.life(day, now: first.reload, record: first.record, weight: weight, since: now, film: film)
                #expect(FilmTrouble.between(first.entries, next.entries, in: film) == [] && next.entries.count > 3, "\(what)")
                let touch = WidgetTouch(at: now.addingTimeInterval(59.7), row: 1)
                let touched = try Self.life(
                    day, now: now.addingTimeInterval(60), record: first.record, touch: touch, weight: weight, pace: .first, since: now, film: film
                )
                #expect(touched.answers == 1 && touched.reload == now.addingTimeInterval(360), "\(what)")
                #expect(FilmTrouble.of(touched.entries, in: film, weight: weight, touched: true) == [], "\(what)")
            }
        }
    }

    @Test("after a timeline that was not drawn to its end the next one is asked for in five minutes, at whatever hour; and where the record cannot be read before the first unlock, in ten")
    func asksSoon() throws {
        for hour in [3.0, 10.2, 22.4] {
            let now: Date = Fixture.at(hour: hour)
            let day = SceneWidgetTimeline(entries: Self.aWholeDay(.old, from: now), policy: .atEnd)
            for weight in DrawnFigureWeight.allCases {
                let soon = try Self.life(day, now: now, weight: weight, pace: .soon)
                #expect(soon.reload == now.addingTimeInterval(300) && FilmTrouble.of(soon.entries, in: Self.film, weight: weight) == [], "\(hour), \(weight)")
            }
            #expect(try Self.doing(Self.life(day, now: now, pace: .soon), at: now.addingTimeInterval(9_000)) == (hour == 10.2 ? "walk" : "sleep"))
            // The store could not be read either, and the app's picture says half an hour.
            let waits = SceneWidgetTimeline(entries: [.placeholder(.unavailable, at: now)], policy: .after(now.addingTimeInterval(1_800)))
            let locked = try Self.life(waits, now: now, isLocked: true, pace: .first, since: now)
            #expect(locked.reload == now.addingTimeInterval(600) && locked.entries.allSatisfy { $0.age == .child })
            #expect(try Self.life(waits, now: now, pace: .first, since: now).reload == now.addingTimeInterval(300))
            #expect(try Self.life(waits, now: now).reload == now.addingTimeInterval(1_800))
        }
    }

    @Test("whoever touches him after eight and looks again in the night finds him asleep, though no other timeline has come", arguments: FilmUnderTest.all, [DrawnFigureWeight.whole, .stillGround])
    func eveningAfterATouch(played: FilmUnderTest, weight: DrawnFigureWeight) throws {
        let film: DrawnFilm = played.film
        for age in FigureAgeLevel.allCases {
            // (Before that the dusk has the room, and the next timeline is asked for after an hour.)
            for hour in stride(from: 20.01, to: 23.9, by: 0.063) {
                let begun: Date = Fixture.at(hour: hour)
                let day = SceneWidgetTimeline(entries: Self.aWholeDay(age, from: begun), policy: .atEnd)
                let before = try Self.life(day, now: begun, weight: weight, film: film)
                let now: Date = begun.addingTimeInterval(313.3)
                let touch = WidgetTouch(at: now.addingTimeInterval(-0.3), row: 1)
                let life = try Self.life(day, now: now, record: before.record, touch: touch, weight: weight, film: film)
                let what = "\(age) at \(hour): \(FilmTrouble.told(life.entries))"
                #expect(life.answers == 1 && FilmTrouble.of(life.entries, in: film, weight: weight, touched: true) == [], "\(what)")
                #expect(life.reload == now.addingTimeInterval(3_600) && Self.doing(life, at: Fixture.at(hour: 26)) == "sleep", "\(what)")
            }
        }
    }

    @Test("other words alone bring an entry, for somebody who listens; but not after a touch, whose timeline is over in an hour")
    func wordsAlone() throws {
        let now: Date = Fixture.at(hour: 9)
        let parameters: SceneParameters = Self.parameters(subtitle: "", night: NightHours(asleepHours: 5.8, usualHours: 7.6))
        let picture = SceneWidgetEntry(date: now, parameters: parameters, showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil)
        let ends: Date = now.addingTimeInterval(1_800)
        let day = SceneWidgetTimeline(entries: [picture], policy: .atEnd, morningEnds: ends)
        func changes(_ life: DrawnFilmLife) -> [DrawnFilmEntry] { life.entries.filter { $0.date >= ends && $0.date < ends.addingTimeInterval(400) } }
        let life = try Self.life(day, now: now)
        let change: DrawnFilmEntry = try #require(changes(life).first)
        #expect(change.look.scene == life.entries.first?.look.scene && change.look.spoken != life.entries.first?.look.spoken)
        let touch = WidgetTouch(at: now.addingTimeInterval(299.8), row: 1)
        let touched = try Self.life(day, now: now.addingTimeInterval(300), record: life.record, touch: touch)
        #expect(touched.answers == 1 && changes(touched).isEmpty && touched.entries.count >= 4)
        // The next one says them.
        let next = try Self.life(day, now: touched.reload, record: touched.record, touch: touch)
        #expect(next.entries.first?.look.spoken == change.look.spoken)
    }

    @Test("the record goes through the widget's file and holds no word and no number of the day; another build's is not gone on from")
    func record() throws {
        let now: Date = Fixture.at(hour: 18.4)
        let life = try Self.life(Self.aWholeDay(.old, from: now), now: now)
        let data: Data = try JSONEncoder().encode(life.record)
        #expect(try JSONDecoder().decode(DrawnFilmRecord.self, from: data) == life.record)
        let text: String = String(decoding: data, as: UTF8.self)
        #expect(!text.contains("walk\"}") || !text.contains("25-min"), "\(text)")
        #expect(["spirit", "position", "subtitle", "age line", "spoken"].allSatisfy { !text.contains($0) }, "\(text)")
        let later: Date = now.addingTimeInterval(1_234.5)
        let same = try Self.life(Self.aWholeDay(.old, from: later), now: later, record: life.record)
        #expect(FilmTrouble.between(life.entries, same.entries, in: Self.film) == [])
        let timeline = SceneWidgetTimeline(entries: Self.aWholeDay(.old, from: later), policy: .atEnd)
        let other = try Self.life(timeline, now: later, record: life.record, build: "2")
        #expect(other.entries == (try Self.life(timeline, now: later, build: "2").entries))
        // One from before the day's moments has neither of their lists, and is gone on from as well.
        var old: [String: Any] = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(old.removeValue(forKey: "played") != nil && old.removeValue(forKey: "heard") != nil)
        let before = try JSONDecoder().decode(DrawnFilmRecord.self, from: JSONSerialization.data(withJSONObject: old))
        let goes = try Self.life(timeline, now: later, record: before)
        #expect(before.played == nil && before.heard == nil && goes.entries == same.entries)
    }

    @Test("a film on lanes with half of their hours gone goes on at the same place on young ones; a widget that stood still at the end of its timeline gets up out of that picture")
    func goesOn() throws {
        let now: Date = Fixture.at(hour: 9)
        let life = try Self.life([Story.picture(age: .child, at: now)], now: now)
        let first: DrawnFilmPlace = try #require(life.entries.first?.place)
        for hours in [2.9, 3.1, 5.0] {
            let later: Date = now.addingTimeInterval(hours * 3_600)
            let next = try Self.life([Story.picture(age: .child, at: later)], now: later, record: life.record)
            #expect(FilmTrouble.between(life.entries, next.entries, in: Self.film) == [], "\(hours) h")
            #expect((next.entries.first?.place == first) == (hours < 3), "\(hours) h")
        }
        // Three days later: what it shows is the last entry, which stands still.
        for (age, hour) in [(FigureAgeLevel.old, 10.0), (.child, 23.5), (.middle, 22.5)] {
            let begun: Date = Fixture.at(hour: hour)
            let slept = try Self.life([Story.picture(age: age, at: begun)], now: begun)
            let late: Date = Fixture.at(day: 3, hour: 11)
            let next = try Self.life([Story.picture(age: age, weather: .rain, at: late)], now: late, record: slept.record)
            let was: FilmSight = try Self.sight(slept, at: late)
            #expect(try was.rests && Self.sight(next, at: late) == was && Self.sight(next, at: late.addingTimeInterval(0.6)) == was, "\(age) from \(hour)")
            #expect(next.entries.first?.look.scene == slept.entries.last?.look.scene && Self.doing(next, at: late.addingTimeInterval(200)) == "walk")
            #expect(Self.shown(next, at: late.addingTimeInterval(200))?.look.scene.weather == .rain)
        }
    }

    @Test("a tester's choice, and the touch test's: always that age, and out walking all night")
    func choice() throws {
        let now: Date = Fixture.at(hour: 21)
        let life = try Self.life([Story.picture(age: .old, spirit: .drained, at: now)], now: now, choice: DrawnFilmMood(age: .child, doing: .walk))
        #expect(life.entries.allSatisfy { $0.age == .child && $0.place?.channel ?? "walk" == "walk" } && FilmTrouble.of(life.entries, in: Self.film) == [])
    }

    @Test("the log's lines name each entry, so that whoever has the table knows every picture of it")
    func lines() {
        func entry(_ at: Int, _ age: FigureAgeLevel, _ shows: DrawnFilmEntry.Shows, minute: Int = 600) -> DrawnFilmEntry {
            let scene = DrawnFilmLook.Scene(slope: .go, weather: .rain, sketch: [], minute: minute, placeholder: nil)
            return DrawnFilmEntry(at: at, age: age, shows: shows, look: DrawnFilmLook(scene: scene, spoken: "words"))
        }
        let change = DrawnFilmChange(leaves: .old, begins: 17_988_000_200, edges: DrawnFilmEdges(behind: 183, before: 327))
        let entries: [DrawnFilmEntry] = [
            entry(17_988_000_000, .old, .film(DrawnFilmPlace(channel: "seatTired", origin: 17_987_999_000))),
            entry(17_988_000_200, .child, .changes(change)),
            entry(17_988_000_400, .child, .still(.seat), minute: 1_290),
            entry(17_988_000_600, .middle, .nobody(until: 17_988_000_620), minute: 1_290),
        ]
        #expect(DrawnFilmEntry.lines(entries) == [
            "0 17988000000 other old film seatTired 17987999000",
            "1 17988000200 same child change old 17988000200 183 327",
            "2 17988000400 other child still seat",
            "3 17988000600 same middle nobody 17988000620",
        ])
    }

    @Test("what VoiceOver says over it goes with the picture that is there and the hour")
    func spoken() throws {
        let now: Date = Fixture.at(hour: 10)
        let day: [SceneWidgetEntry] = [
            Story.picture(weather: .clear, at: now), Story.picture(weather: .rain, at: now.addingTimeInterval(1_800)),
            .placeholder(.stale, at: now.addingTimeInterval(5_400)),
        ]
        let life = try Self.life(day, now: now)
        let timeline = SceneWidgetTimeline(entries: day, policy: .atEnd)
        for (seconds, wish) in [(0.0, 0.0), (1_700, 0), (2_000, 1_800), (5_600, 5_400)] {
            let words: String = timeline.spoken(at: now.addingTimeInterval(wish), calendar: Fixture.calendar, language: .en)
            #expect(Self.shown(life, at: now.addingTimeInterval(seconds))?.look.spoken == words && !words.isEmpty)
        }
    }
}
