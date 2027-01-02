import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// One goes and another comes (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, 3.5): what the texts of that entry show at every
/// moment, held against the table's own lists; what it costs; and a day in which it happens.
@Suite("The widget's film: the change of the person")
struct DrawnFilmChangeTests {
    typealias Story = FilmStory
    typealias Seen = DrawnFilmPeopleSeen

    private static let begins: Int = DrawnFilmLane.tenth(Fixture.at(hour: 10.1)) + 3
    /// The widgets' sizes on every iPhone Longroad runs on (`HomeScreenWidgets.sizes`, in SceneRendering's tests).
    private static let sizes: [(canvas: SceneCanvas, size: CGSize)] = {
        let small: [Double] = [170, 169, 159, 158, 155, 148, 141]
        let medium: [(Double, Double)] = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]
        return small.map { (.systemSmall, CGSize(width: $0, height: $0)) } + medium.map { (.systemMedium, CGSize(width: $0.0, height: $0.1)) }
    }()
    /// Who goes and who comes.
    static let pairs: [(one: FigureAgeLevel, next: FigureAgeLevel)] = FigureAgeLevel.allCases.flatMap { one in
        FigureAgeLevel.allCases.filter { $0 != one }.map { (one, $0) }
    }

    private static func look(_ slope: SlopeTier = .steady) -> DrawnFilmLook {
        DrawnFilmLook(scene: DrawnFilmLook.Scene(slope: slope, weather: .clear, sketch: [], minute: 600, placeholder: nil), spoken: "")
    }

    private static func entry(
        _ one: FigureAgeLevel, _ next: FigureAgeLevel, in film: DrawnFilm, _ edges: DrawnFilmEdges? = nil, at moment: Int = begins
    ) -> DrawnFilmEntry {
        let change = DrawnFilmChange(leaves: one, begins: begins, edges: edges ?? FilmStory.edges(film)(.steady))
        return DrawnFilmEntry(at: moment, age: next, shows: .changes(change), look: look())
    }

    private static func ends(_ entry: DrawnFilmEntry, in film: DrawnFilm) throws -> Int {
        guard case .changes(let change) = entry.shows else { return 0 }
        return try #require(film.crossing(change, to: entry.age)).ends
    }

    /// Whether a picture of a way shows something in a widget, by the edges of its tile.
    private static func isInside(_ x: Int, _ age: FigureAgeLevel, in film: DrawnFilm, _ edges: DrawnFilmEdges) throws -> Bool {
        let tile: DrawnFilm.Channel = try #require(film.channel(age, "frames"))
        return x - tile.originPx[0] < edges.before && x - tile.originPx[0] + tile.widthPx > -edges.behind
    }

    @Test("tenth by tenth, every timer on time: the one who was there stands, each picture of a way is there when it is due, at its place on the road, and the next one stands at the end", arguments: FilmUnderTest.all, 0..<6)
    func onTime(played: FilmUnderTest, pair: Int) throws {
        let film: DrawnFilm = played.film
        let (one, next): (FigureAgeLevel, FigureAgeLevel) = Self.pairs[pair]
        for (canvas, size) in [Self.sizes[0], Self.sizes[7]] {
            let edges: DrawnFilmEdges = film.edges(canvas: canvas, slope: .steady, size: size)
            let entry: DrawnFilmEntry = Self.entry(one, next, in: film, edges)
            let ends: Int = try Self.ends(entry, in: film)
            let shown: DrawnFilmShown = try #require(film.shown(entry, moves: true))
            let seen = Seen(shown, in: film, from: Self.begins * 100, until: (ends + 20) * 100, late: .never)
            let what = "\(one) then \(next), \(canvas)"
            // Within a tenth nothing changes but that the next lane opens on the picture that is there.
            for tenth in Self.begins..<ends + 20 {
                let all: [Set<Seen.One>] = [0, 1, 50, 99].map { seen.seen(at: tenth * 100 + $0) }
                #expect(Set(all).count == 1, "\(what), \(tenth - Self.begins): \(all)")
            }
            func there(_ tenth: Int, _ age: FigureAgeLevel) throws -> [Seen.One] {
                // (A lane opens a tenth early on the picture before its own, and the first of them on one that is still outside.)
                let all: [Seen.One] = seen.seen(at: (Self.begins + tenth) * 100 + 50).filter { $0.age == age }.sorted { $0.x < $1.x }
                return try all.filter { try Self.isInside($0.x, age, in: film, edges) }
            }
            let stand = (one: Seen.One(age: one, picture: "stand", x: 0), next: Seen.One(age: next, picture: "stand", x: 0))
            for tenth in 0..<8 { #expect(try there(tenth, one) == [stand.one] && there(tenth, next).isEmpty, "\(what), \(tenth)") }
            for tenth in (ends - Self.begins - 7)..<(ends - Self.begins) where next > one {
                #expect(try there(tenth, one).isEmpty && there(tenth, next) == [stand.next], "\(what), \(tenth)")
            }
            let passage: DrawnFilm.Passage = try #require(film.ages[one]?.passage)
            let coming: DrawnFilm.Passage = try #require(film.ages[next]?.passage)
            /// Holds one of them against a way of the table whose first picture is due at `start`, as far as the widget shows it.
            func goes(_ age: FigureAgeLevel, _ name: String, _ way: DrawnFilm.Passage.Pictures, from start: Int) throws -> [Int] {
                var tenths: [Int] = []
                for (index, x) in way.x.enumerated() {
                    let gone: Int = index + 1 < way.at.count ? way.at[index + 1] : way.length
                    for tenth in start + way.at[index]..<start + gone {
                        let isInside: Bool = try Self.isInside(x, age, in: film, edges)
                        // (At its end a stand comes a tenth too soon, so that a late timer leaves nobody out.)
                        let here: [Seen.One] = try there(tenth, age).filter { $0.picture != "stand" && !$0.picture.hasPrefix("arrive") }
                        #expect(here == (isInside ? [Seen.One(age: age, picture: "\(name) \(index)", x: x)] : []), "\(what), \(tenth): \(here), not \(name) \(index)")
                        if isInside { tenths.append(tenth) }
                    }
                }
                return tenths
            }
            if next > one {
                let out: [Int] = try goes(one, "walkOut", try #require(passage.walkOut), from: 8)
                let way: DrawnFilm.Passage.Pictures = try #require(coming.walkIn)
                let comes: Int = ends - Self.begins - 7 - way.length
                let into: [Int] = try goes(next, "walkIn", way, from: comes)
                #expect(Set(out).intersection(into).count == 8 && out.first == 8 && into.first == (out.last ?? 0) - 7, "\(what): \(out.last ?? 0), \(into.first ?? 0)")
                #expect(shown.ground?.lanes.isEmpty == true && shown.ground?.scale == 2 && shown.ground?.still == "B", "the road lies still")
            } else {
                let arrive: DrawnFilm.Passage.Arrive = try #require(coming.arrive)
                let film: Int = ends - Self.begins - 7 - arrive.calm
                let up: DrawnFilm.Passage.Pictures = try #require(coming.comeUp)
                let into: [Int] = try goes(next, "comeUp", up, from: film + arrive.film - (up.at.last ?? 0))
                #expect(into.first == 8 && into.last == film + arrive.film, "\(what): \(into.first ?? 0)")
                for tenth in 8..<film + arrive.comes + 1 { #expect(try there(tenth, one) == [stand.one], "\(what), \(tenth)") }
                _ = try goes(one, "behind the \(next.rawValue)", try #require(passage.behind[next]), from: film + arrive.comes + 1)
                for tenth in film + arrive.film..<film + arrive.calm + 7 {
                    let here: [Seen.One] = try there(tenth, next).filter { !$0.picture.hasPrefix("comeUp") }
                    #expect(here == [Seen.One(age: next, picture: "arrive \(tenth - film)", x: 0)], "\(what), \(tenth): \(here)")
                }
                // The ground goes with the one who comes, in the lanes of that one's film, and softer than ever else.
                let lanes: [DrawnFilmLane] = shown.people.compactMap { if case .lanes(let lanes) = $0.play { lanes } else { nil } }.first ?? []
                #expect(lanes.count == 20 && shown.ground?.lanes == lanes && shown.ground?.scale == 1.5 && shown.ground?.still == "A", "\(what)")
            }
        }
    }

    @Test("with every timer up to a tenth of a second late on its own, or all of them: nobody is missing, and nobody is in another picture than the one due and the one before it", arguments: FilmUnderTest.all, 0..<6)
    func late(played: FilmUnderTest, pair: Int) throws {
        let film: DrawnFilm = played.film
        let (one, next): (FigureAgeLevel, FigureAgeLevel) = Self.pairs[pair]
        let entry: DrawnFilmEntry = Self.entry(one, next, in: film)
        let (from, until): (Int, Int) = (Self.begins * 100, (try Self.ends(entry, in: film) + 10) * 100)
        let shown: DrawnFilmShown = try #require(film.shown(entry, moves: true))
        let due = Seen(shown, in: film, from: from, until: until, late: .never)
        for (round, late) in [DrawnFilmSeen.Late.always, .anyTime, .anyTime, .anyTime].enumerated() {
            let seen = Seen(shown, in: film, from: from, until: until, late: late, seed: UInt64(pair * 10 + round))
            // (The first tenth belongs to the system, which draws the entry then.)
            for moment in Set(seen.moments + seen.moments.map { $0 - 1 }).filter({ $0 >= from + 100 && $0 < until }).sorted() {
                let here: Set<Seen.One> = seen.seen(at: moment)
                let now: Set<Seen.One> = due.seen(at: moment)
                let before: Set<Seen.One> = due.seen(at: moment - 100)
                #expect(here.subtracting(now.union(before)).isEmpty, "\(one) then \(next), \(late), \(moment - from) ms: \(here), not \(now) after \(before)")
                for age in [one, next] where now.contains(where: { $0.age == age }) && before.contains(where: { $0.age == age }) {
                    #expect(here.contains { $0.age == age }, "\(one) then \(next), \(late), \(moment - from) ms: \(age) is missing")
                }
                #expect(!here.isEmpty, "\(one) then \(next), \(late), \(moment - from) ms: nobody is there")
            }
        }
    }

    @Test("on every widget and every road it has no more timers and no more memory than the system may be given while another one comes, and it is over in time", arguments: FilmUnderTest.all)
    func budget(played: FilmUnderTest) throws {
        let film: DrawnFilm = played.film
        var most: [String: (timers: Int, megabytes: Double)] = [:]
        for (canvas, size) in Self.sizes {
            for slope in SlopeTier.allCases {
                let edges: DrawnFilmEdges = film.edges(canvas: canvas, slope: slope, size: size)
                for (one, next) in Self.pairs {
                    let entry: DrawnFilmEntry = Self.entry(one, next, in: film, edges)
                    let count: Int = film.timers(of: entry)
                    let shown: DrawnFilmShown = try #require(film.shown(entry, moves: true))
                    let megabytes: Double = FilmLayers.bytes(of: shown, in: film, on: size) / 1_000_000
                    let what = "\(canvas.rawValue), \(one.rawValue) then \(next.rawValue)"
                    let known: (timers: Int, megabytes: Double) = most[what] ?? (0, 0)
                    most[what] = (max(known.timers, count), max(known.megabytes, megabytes))
                    #expect(count <= 260 && count > 60, "\(what), \(size), \(slope): \(count) timers")
                    #expect(megabytes <= 40 || !played.isBaked, "\(what), \(size), \(slope): \(megabytes) MB")
                    #expect(try Self.ends(entry, in: film) - Self.begins < 400, "\(what), \(size), \(slope)")
                }
            }
        }
        let told: [String] = most.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.timers) timers, \((10 * $0.value.megabytes).rounded() / 10) MB" }
        print("a change of the person in \(played.name):", told.joined(separator: "; "))
    }

    @Test("a timeline made in the middle of it asks for the very texts that are on the screen, without those that are over", arguments: FilmUnderTest.all)
    func goesOn(played: FilmUnderTest) throws {
        let film: DrawnFilm = played.film
        for (one, next) in Self.pairs {
            let first: DrawnFilmShown = try #require(film.shown(Self.entry(one, next, in: film), moves: true))
            let ends: Int = try Self.ends(Self.entry(one, next, in: film), in: film)
            var last: Int = first.people.count
            for moment in stride(from: Self.begins, to: ends, by: 7) {
                let later: DrawnFilmShown = try #require(film.shown(Self.entry(one, next, in: film, at: moment), moves: true))
                #expect(later.people == Array(first.people.filter { later.people.contains($0) }) && later.ground == first.ground)
                #expect(later.people.count <= last)
                last = later.people.count
                let seen: [Set<Seen.One>] = [first, later].map {
                    Seen($0, in: film, from: (moment - 20) * 100, until: (ends + 10) * 100, late: .never).seen(at: moment * 100 + 50)
                }
                #expect(seen[0] == seen[1] && !seen[0].isEmpty, "\(one) then \(next), \(moment - Self.begins)")
            }
        }
    }

    // MARK: - In the day

    private static func life(
        _ story: [SceneWidgetEntry], now: Date, record: DrawnFilmRecord? = nil, touch: WidgetTouch? = nil, weight: DrawnFigureWeight = .whole,
        pace: DrawnFigureReceipt.Next.Pace = .usual, pick: DrawnFilmPick? = nil, film: DrawnFilm = MadeUpFilm.film
    ) throws -> DrawnFilmLife {
        try #require(DrawnFilmLife(
            SceneWidgetTimeline(entries: story, policy: .atEnd), film: film, edges: FilmStory.edges(film), calendar: Fixture.calendar,
            language: .en, now: now, build: "1", record: record, touch: touch, weight: weight, pace: pace, pick: pick
        ) { $0.parameters.drawnFigureAge })
    }

    private static func isChange(_ entry: DrawnFilmEntry) -> Bool { if case .changes = entry.shows { true } else { false } }
    private static func isEmpty(_ entry: DrawnFilmEntry) -> Bool { if case .nobody = entry.shows { true } else { false } }

    @Test("the day makes somebody else of the person: one entry shows both, and after it the next one does what the day wants; asked for anew in the middle, it goes on", arguments: FilmUnderTest.all)
    func inTheDay(played: FilmUnderTest) throws {
        let film: DrawnFilm = played.film
        let now: Date = Fixture.at(hour: 10)
        for (one, next) in Self.pairs {
            let story: [SceneWidgetEntry] = [Story.picture(age: one, at: now), Story.picture(age: next, slope: .care, at: now.addingTimeInterval(1_800))]
            let life = try Self.life(story, now: now, film: film)
            let index: Int = try #require(life.entries.firstIndex(where: Self.isChange))
            let change: DrawnFilmEntry = life.entries[index]
            #expect(life.entries.filter(Self.isChange).count == 1 && !life.entries.contains(where: Self.isEmpty) && change.age == next)
            #expect(life.entries[..<index].allSatisfy { $0.age == one } && life.entries[index...].allSatisfy { $0.age == next })
            // The edges are those of the road that comes with that entry.
            if case .changes(let change) = change.shows { #expect(change.leaves == one && change.edges == FilmStory.edges(film)(.care)) }
            #expect(change.look.scene.slope == .care && FilmTrouble.of(life.entries, in: film) == [], "\(one) then \(next)")
            let ends: Int = life.entries[index + 1].at
            for moment in stride(from: change.at, to: ends + 20, by: 9) {
                let later: Date = DrawnFilmLane.date(moment)
                // A finger is felt there, and has no answer: two people are on the way. Only in its last three seconds, when what comes after it is in
                // this timeline too, he who has come gives one where he stands.
                let touch = WidgetTouch(at: later.addingTimeInterval(-0.3), row: 1)
                let again = try Self.life(story, now: later, record: life.record, touch: moment < ends ? touch : nil, film: film)
                let what = "\(one) then \(next), \(moment - change.at): \(FilmTrouble.told(again.entries))"
                let answer: Int? = again.entries.first { $0.place?.channel.hasSuffix("Answers") ?? false }?.at
                #expect((answer != nil) == (moment < ends && moment >= ends - DrawnFilmLife.soon) && (again.answers != nil) == (answer != nil), "\(what)")
                let same: Range<Int> = moment..<min(answer ?? .max, moment + DrawnFilmLife.soon)
                #expect(FilmTrouble.between(life.entries, again.entries, in: film, same) == [] && answer ?? ends >= ends - 7, "\(what)")
                #expect(FilmTrouble.of(again.entries, in: film, touched: again.answers != nil) == [], "\(what)")
                #expect(again.entries.first?.age == next && (moment >= ends - 7 || again.entries.first?.shows == change.shows), "\(what)")
                #expect(moment >= ends - 7 || again.entries.dropFirst().first?.at == ends, "\(what)")
            }
        }
    }

    @Test("picked by a tester: whoever is there, the one who is to leave sits by the road, gets up, and twelve seconds later the other one comes; once", arguments: FilmUnderTest.all)
    func onDemand(played: FilmUnderTest) throws {
        let film: DrawnFilm = played.film
        for hour in [10.0, 23.5] {
            let now: Date = Fixture.at(hour: hour)
            let start: Int = DrawnFilmLane.tenth(now)
            // (A picture that waits for its first day, as on a simulator, where nobody is known.)
            let stories: [[SceneWidgetEntry]] = [[Story.picture(age: .middle, spirit: .drained, at: now)], [.placeholder(.noScene, at: now)]]
            for (one, next) in Self.pairs {
                for story in stories {
                    let before = try Self.life(story, now: now.addingTimeInterval(-60), film: film)
                    let pick = DrawnFilmPick.change(from: one, to: next)
                    let life = try Self.life(story, now: now, record: before.record, pick: pick, film: film)
                    let first: DrawnFilmEntry = try #require(life.entries.first)
                    let change: DrawnFilmEntry = try #require(life.entries.dropFirst().first)
                    #expect(first.at == start && first.age == one && DrawnFilmDoing(rawValue: first.place?.channel ?? "") != nil)
                    #expect(Self.isChange(change) && change.at == start + DrawnFilmLife.playsAfter && change.age == next, "\(one) then \(next)")
                    #expect(first.look.scene == change.look.scene && FilmTrouble.of(life.entries, in: film) == [], "\(one) then \(next)")
                    // A widget that has just come plays it too, though its first timeline is a short one.
                    let new = try Self.life(story, now: now, record: before.record, pace: .first, pick: pick, film: film)
                    #expect(new.entries.prefix(3) == life.entries.prefix(3) && new.reload == now.addingTimeInterval(300), "\(one) then \(next)")
                    let after: Date = DrawnFilmLane.date(change.at + 600)
                    // Asked again with the same pick it goes on; picked anew after something else it is played anew.
                    let again = try Self.life(story, now: after, record: life.record, pick: pick, film: film)
                    #expect(again.entries.allSatisfy { $0.age == next } && FilmTrouble.between(life.entries, again.entries, in: film) == [])
                    let other = try Self.life(story, now: after, record: again.record, pick: .without(.coast), film: film)
                    #expect(other.record.pick == "off.coast")
                    #expect(try Self.life(story, now: after, record: other.record, pick: pick, film: film).entries.first?.age == one)
                }
            }
        }
    }

    @Test("the record of it goes through the widget's file")
    func record() throws {
        let now: Date = Fixture.at(hour: 10)
        for weight in DrawnFigureWeight.allCases {
            let story: [SceneWidgetEntry] = [Story.picture(age: .old, at: now), Story.picture(age: .child, at: now.addingTimeInterval(600))]
            let life = try Self.life(story, now: now, weight: weight)
            let data: Data = try JSONEncoder().encode(life.record)
            #expect(try JSONDecoder().decode(DrawnFilmRecord.self, from: data) == life.record)
        }
    }

    @Test("a phone that does not draw the whole sees nobody for two seconds between two people, and not longer where the system is late; one on which the change was not drawn goes on with the next one standing there")
    func lighter() throws {
        let film: DrawnFilm = MadeUpFilm.film
        let now: Date = Fixture.at(hour: 10)
        for (one, next) in Self.pairs {
            let story: [SceneWidgetEntry] = [Story.picture(age: one, at: now), Story.picture(age: next, at: now.addingTimeInterval(1_800))]
            let life = try Self.life(story, now: now, weight: .stillGround)
            let index: Int = try #require(life.entries.firstIndex(where: Self.isEmpty))
            let empty: DrawnFilmEntry = life.entries[index]
            #expect(!life.entries.contains(where: Self.isChange) && empty.shows == .nobody(until: empty.at + 20) && life.entries[index + 1].at == empty.at + 20)
            #expect(film.timers(of: empty, .stillGround) == 1)
            #expect(FilmTrouble.of(life.entries, in: film, weight: .stillGround) == [], "\(one) then \(next): \(FilmTrouble.told(life.entries))")
            let shown: DrawnFilmShown = try #require(film.shown(empty, moves: true, groundMoves: false))
            #expect(shown.people.count == 1 && shown.people[0].age == next && shown.ground?.still == "B" && !shown.sits)
            // What its one shutter does: nobody for two seconds, and then somebody, whether the entry after it comes or not.
            for late in [DrawnFilmSeen.Late.never, .always] {
                let seen = Seen(shown, in: film, from: empty.at * 100, until: (empty.at + 36_000) * 100, late: late)
                let stand = Seen.One(age: next, picture: "stand", x: 0)
                for tenth in 0..<20 { #expect(seen.seen(at: (empty.at + tenth) * 100 + 50).isEmpty, "\(one) then \(next), \(tenth)") }
                for tenth in [21, 22, 30, 100, 1_000, 35_990] {
                    #expect(seen.seen(at: (empty.at + tenth) * 100 + 50) == [stand], "\(one) then \(next), \(tenth)")
                }
            }
            // Made while nobody is there, and when the two seconds are over.
            for tenths in [0, 9, 19, 20, 25] {
                let again = try Self.life(story, now: DrawnFilmLane.date(empty.at + tenths), record: life.record, weight: .stillGround)
                #expect(again.entries.first.map { Self.isEmpty($0) == (tenths < 20) && $0.age == next } == true)
                #expect(FilmTrouble.of(again.entries, in: film, weight: .stillGround) == [], "\(one) then \(next), \(tenths): \(FilmTrouble.told(again.entries))")
            }
            // The change was asked for and not drawn: lighter now, and he is there.
            let whole = try Self.life(story, now: now)
            let change: DrawnFilmEntry = try #require(whole.entries.first(where: Self.isChange))
            let stepped = try Self.life(story, now: DrawnFilmLane.date(change.at + 60), record: whole.record, weight: .stillGround)
            #expect(stepped.entries.first?.age == next && stepped.entries.first?.place != nil)
            #expect(FilmTrouble.of(stepped.entries, in: film, weight: .stillGround) == [], "\(one) then \(next): \(FilmTrouble.told(stepped.entries))")
        }
    }

    @Test("where there is room for one entry only it is what the day wants now, in the day's own light: another person after an empty road, the seat, the night; and the film on the screen goes on where that is it")
    func alone() throws {
        let film: DrawnFilm = MadeUpFilm.film
        let day: [SceneWidgetEntry] = [
            Story.picture(age: .old, at: Fixture.at(hour: 10)), Story.picture(age: .child, weather: .rain, at: Fixture.at(hour: 13.2)),
            Story.picture(.running, age: .child, at: Fixture.at(hour: 15.1)), Story.picture(age: .child, recovering: true, at: Fixture.at(hour: 16.3)),
            Story.picture(age: .middle, slope: .care, at: Fixture.at(hour: 19.9)), Story.picture(age: .old, at: Fixture.at(hour: 24.5)),
        ]
        var now: Date = Fixture.at(hour: 10)
        var life = try Self.life(day, now: now, weight: .oneEntry)
        var seen: [String] = []
        while now < Fixture.at(hour: 27) {
            let known: DrawnFilmDay = try #require(DrawnFilmDay(
                SceneWidgetTimeline(entries: day, policy: .atEnd), hours: film.day, calendar: Fixture.calendar, language: .en, since: nil,
                last: nil, choice: nil, age: { $0.parameters.drawnFigureAge }
            ))
            let wish: DrawnFilmWish = try #require(known.wishes(from: now, until: now.addingTimeInterval(10)).first)
            let him: DrawnFilmEntry = try #require(life.entries.first { $0.place != nil })
            // (Nobody is woken to be somebody else.)
            let isAsleep: Bool = wish.mood.doing == .sleep
            #expect(isAsleep || him.age == wish.mood.age, "\(now): \(him.age), not \(wish.mood)")
            #expect(him.place?.channel == film.ages[him.age]?.film(of: wish.mood.doing)?.rawValue, "\(now): \(him.place?.channel ?? ""), not \(wish.mood)")
            #expect(him.look == wish.look, "\(now): \(him.look), not \(wish.look)")
            #expect(life.entries.filter { film.timers(of: $0, .oneEntry) > 1 }.count == 1 && life.entries.count <= 3)
            seen.append((life.entries.first.map(Self.isEmpty) == true ? "nobody, " : "") + "\(him.age.rawValue) \(him.place?.channel ?? "")")
            now = life.reload
            life = try Self.life(day, now: now, record: life.record, weight: .oneEntry)
        }
        var changes: [String] = []
        for one in seen where one != changes.last { changes.append(one) }
        #expect(changes == ["old walk", "nobody, child walk", "child run", "child seatTired", "nobody, middle walk", "middle walk", "middle seatTired", "middle sleep"], "\(changes)")
    }

    @Test("where nothing may move the next one stands there; and a table that does not have the change shows nobody instead")
    func without() throws {
        let film: DrawnFilm = MadeUpFilm.film
        let entry: DrawnFilmEntry = Self.entry(.old, .child, in: film)
        for shows in [entry.shows, .nobody(until: Self.begins + 20)] {
            let still: DrawnFilmShown = try #require(film.shown(DrawnFilmEntry(at: Self.begins, age: .child, shows: shows, look: Self.look()), moves: false))
            guard let person = still.people.first, case .still(let character) = person.play else {
                Issue.record("nobody stands there")
                continue
            }
            #expect(still.people.count == 1 && person.age == .child && person.channel.stills[.stand] == character && person.pool == .scene)
            #expect(still.timers() == 0 && still.ground?.scale == 3)
        }
        let ages: [FigureAgeLevel: DrawnFilm.Age] = film.ages
        let noShutter = DrawnFilm(pxPerUnit: 0.21, scale: 3, shutter: film.shutter, once: nil, ages: ages, day: film.day, touch: film.touch)
        let now: Date = Fixture.at(hour: 10)
        let story: [SceneWidgetEntry] = [Story.picture(age: .old, at: now), Story.picture(age: .child, at: now.addingTimeInterval(600))]
        let life = try #require(DrawnFilmLife(
            SceneWidgetTimeline(entries: story, policy: .atEnd), film: noShutter, edges: FilmStory.edges(film), calendar: Fixture.calendar, language: .en, now: now,
            build: "1"
        ) { $0.parameters.drawnFigureAge })
        #expect(life.entries.contains(where: Self.isEmpty) && !life.entries.contains(where: Self.isChange) && life.entries.contains { $0.age == .child && $0.place != nil })
    }
}
