import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// What an entry of the film puts on the screen (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, 3.2 and 3.4): his lanes or one
/// picture of him, the ground that goes back or stands still, and the picture round them.
@Suite("The widget's film: what an entry shows")
struct DrawnFilmShownTests {
    private static let film: DrawnFilm = MadeUpFilm.film
    private static let now: Int = DrawnFilmLane.tenth(Fixture.at(hour: 10))

    private static func look(
        _ slope: SlopeTier = .care, _ weather: Weather? = .clear, _ sketch: SketchFlags = [], minute: Int = 600, placeholder: SceneWidgetPlaceholder? = nil
    ) -> DrawnFilmLook {
        DrawnFilmLook(
            scene: DrawnFilmLook.Scene(slope: slope, weather: weather, sketch: sketch, minute: minute, placeholder: placeholder), spoken: "Spoken."
        )
    }

    private static func entry(_ age: FigureAgeLevel, _ channel: String, at tenth: Int = 300, look: DrawnFilmLook = look()) throws -> DrawnFilmEntry {
        let playing: DrawnFilm.Channel = try #require(film.channel(age, channel))
        return DrawnFilmEntry(at: now, age: age, shows: .film(DrawnFilmPlace(channel: channel, of: playing, at: tenth, now: now)), look: look)
    }

    private static func lanes(_ shown: DrawnFilmShown) -> [DrawnFilmLane] {
        if shown.people.count == 1, case .lanes(let lanes) = shown.people[0].play { return lanes }
        return []
    }

    private static func still(_ shown: DrawnFilmShown) -> String? {
        if shown.people.count == 1, case .still(let character) = shown.people[0].play { return character }
        return nil
    }

    /// The tile and the font of the one who is there.
    private static func channel(_ shown: DrawnFilmShown) -> DrawnFilm.Channel? { shown.people.count == 1 ? shown.people[0].channel : nil }

    @Test("out walking he and the ground have twenty lanes each, with the same dates, over a strip cut so low that none of it shows beside them")
    func walking() throws {
        for (age, film) in Self.film.ages {
            for name in ["walk", "walkTired", "walkAnswers"] {
                // (In the lead-in of the first answer, and somewhere on his way.)
                let entry: DrawnFilmEntry = try Self.entry(age, name, at: name == "walkAnswers" ? 12 : 300)
                let shown: DrawnFilmShown = try #require(Self.film.shown(entry, moves: true))
                let ground: DrawnFilmShown.Ground = try #require(shown.ground)
                let playing: DrawnFilm.Channel = try #require(Self.channel(shown))
                #expect(playing == film.channels[name] && !shown.sits && shown.people.allSatisfy { $0.age == age && $0.along == 0 && $0.shutters.isEmpty })
                #expect(Self.lanes(shown) == playing.lanes(from: try #require(entry.place).origin) && Self.lanes(shown).count == 20)
                #expect(ground.lanes == Self.lanes(shown) && ground.still == ground.tile.cut && ground.scale == 2)
                #expect(ground.font == film.ground?.fonts["clear"] && ground.below == film.ground?.below["clear"])
                #expect(Self.film.timers(of: entry) == 120)
            }
        }
    }

    @Test("over a ground that may not move he walks as before, and the whole strip lies under him, sharp")
    func aStillGround() throws {
        for name in ["walk", "seat"] {
            let entry: DrawnFilmEntry = try Self.entry(.old, name)
            let shown: DrawnFilmShown = try #require(Self.film.shown(entry, moves: true, groundMoves: false))
            #expect(Self.lanes(shown) == Self.lanes(try #require(Self.film.shown(entry, moves: true))))
            #expect(shown.ground?.lanes == [] && shown.ground?.still == "B" && shown.ground?.scale == 3)
        }
    }

    @Test("the fonts he cannot do without: his channel's, the shutters' where anything moves, and while the person changes everybody's; the ground's is asked about with it")
    func fonts() throws {
        let film: DrawnFilm = Self.film
        let walking: DrawnFilmEntry = try Self.entry(.old, "walk")
        let his: String = try #require(film.channel(.old, "walk")).face.font
        #expect(film.fonts(of: try #require(film.shown(walking, moves: true))) == [his, film.shutter.font].sorted())
        #expect(film.fonts(of: try #require(film.shown(walking, moves: false))) == [his])
        // (Where nobody is there for two seconds somebody stands there after them, in the font they will walk in.)
        let nobody = DrawnFilmEntry(at: Self.now, age: .old, shows: .nobody(until: Self.now + 20), look: Self.look())
        let once: String = try #require(film.once).font
        #expect(film.fonts(of: try #require(film.shown(nobody, moves: true))) == [his, once].sorted())
        // Somebody younger comes up from behind, and the film goes on with them; somebody older comes walking in, in single pictures to the end.
        for (one, next) in [(FigureAgeLevel.old, FigureAgeLevel.child), (.child, .old)] {
            let change = DrawnFilmChange(leaves: one, begins: Self.now, edges: FilmStory.edges(film)(.care))
            let entry = DrawnFilmEntry(at: Self.now, age: next, shows: .changes(change), look: Self.look())
            let shown: DrawnFilmShown = try #require(film.shown(entry, moves: true))
            let singles: [String] = try [one, next].map { try #require(film.channel($0, "frames")).face.font }
            let arrives: [String] = one == .old ? [try #require(film.channel(next, "arrive")).face.font, film.shutter.font] : []
            #expect(film.fonts(of: shown) == Set(singles + arrives + [once]).sorted(), "\(one) then \(next)")
        }
    }

    @Test("the road alone, as a tester can ask for it: nobody is there whatever the entry shows, and nothing counts")
    func nobody() throws {
        let change = DrawnFilmChange(leaves: .child, begins: Self.now, edges: FilmStory.edges(Self.film)(.care))
        let shows: [DrawnFilmEntry.Shows] = [.changes(change), .nobody(until: Self.now + 20), .still(.seat), try Self.entry(.old, "walk").shows]
        for shows in shows {
            let entry = DrawnFilmEntry(at: Self.now, age: .old, shows: shows, look: Self.look())
            for moves in [true, false] {
                let shown: DrawnFilmShown = try #require(Self.film.shown(entry, moves: moves, hasPeople: false))
                #expect(shown.people.isEmpty && shown.timers() == 0 && shown.ground?.still == "B" && Self.film.fonts(of: shown).isEmpty)
            }
        }
    }

    @Test("a tester's pick is somebody doing one thing, one who leaves for another, a layer left out, or the texts that are only counted; what another build wrote is the day as it is")
    func picks() {
        for age in FigureAgeLevel.allCases {
            for doing in DrawnFilmDoing.allCases {
                let pick = DrawnFilmPick.doing(DrawnFilmMood(age: age, doing: doing))
                #expect(pick.rawValue == "\(age.rawValue).\(doing.rawValue)" && DrawnFilmPick(rawValue: pick.rawValue) == pick)
                #expect(pick.mood == DrawnFilmMood(age: age, doing: doing) && !pick.leavesOut(.coast))
            }
        }
        for layer in DrawnFilmPick.Layer.allCases {
            let pick = DrawnFilmPick.without(layer)
            #expect(DrawnFilmPick(rawValue: "off.\(layer.rawValue)") == pick && pick.leavesOut(layer) && pick.mood == nil && pick.leaves == nil)
        }
        for (one, next) in DrawnFilmChangeTests.pairs {
            let pick = DrawnFilmPick.change(from: one, to: next)
            #expect(DrawnFilmPick(rawValue: "\(one.rawValue).\(next.rawValue)") == pick && pick.leaves == one)
            #expect(DrawnFilmPick(rawValue: pick.rawValue) == pick && pick.mood == DrawnFilmMood(age: next, doing: .walk))
        }
        #expect(DrawnFilmPick(rawValue: "try.rates") == .rates && DrawnFilmPick.rates.rawValue == "try.rates")
        #expect(DrawnFilmPick.rates.mood == nil && DrawnFilmPick.rates.leaves == nil)
        let others: [String] = [
            "", "off", "off.", "off.scenes", "middle", "middle.", "middle.stretch", "uncle.walk", "off.coast.walk", ".walk", "old.old", "old.uncle", "try", "try.walk",
        ]
        #expect(others.allSatisfy { DrawnFilmPick(rawValue: $0) == nil })
    }

    /// The app links no WidgetCore, so its row in the Internal build's Settings (`DrawnFigureClipPreviewSetting`, App/Home/DrawnFigure.swift) has the
    /// names as text: read here.
    @Test("the app's row offers every film and every layer the widget knows, in words of its own")
    func thePicksOfTheApp() throws {
        let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let app = try String(contentsOf: root.appendingPathComponent("App/Home/DrawnFigure.swift"), encoding: .utf8)
        func list(_ names: [String]) -> String { "[" + names.map { "\"\($0)\"" }.joined(separator: ", ") + "]" }
        let layers: [String] = DrawnFilmPick.Layer.allCases.map { DrawnFilmPick.without($0).rawValue }
        #expect(app.contains("static let ages: [String] = " + list(FigureAgeLevel.allCases.map(\.rawValue))))
        #expect(app.contains("static let doings: [String] = " + list(DrawnFilmDoing.allCases.map(\.rawValue))))
        #expect(app.contains("static let layers: [String] = " + list(layers)))
        for name in DrawnFilmDoing.allCases.map(\.rawValue) + layers + FigureAgeLevel.allCases.map(\.rawValue) {
            #expect(app.contains("case \"\(name)\": String(localized: \"settings.widgetClip."), "no words for \(name)")
        }
    }

    @Test("where he only sits or sleeps the whole strip stands still under him, no sharper than it was while it went back; where he goes a few steps now and then it has its lanes")
    func seated() throws {
        for age in FigureAgeLevel.allCases {
            for name in ["seat", "seatTired", "sleep", "seatAnswers", "sleepAnswers"] {
                let entry: DrawnFilmEntry = try Self.entry(age, name, at: 5)
                let shown: DrawnFilmShown = try #require(Self.film.shown(entry, moves: true))
                let ground: DrawnFilmShown.Ground = try #require(shown.ground)
                let goes: Bool = name == "seat"
                #expect(shown.sits && Self.lanes(shown).count == 20, "\(age) \(name)")
                #expect(ground.lanes.isEmpty != goes && ground.still == (goes ? ground.tile.cut : ground.tile.full) && ground.scale == 2, "\(age) \(name)")
                #expect(Self.film.timers(of: entry) == (goes ? 120 : 60))
            }
        }
    }

    @Test("where nothing may move he stands in the picture the film is mostly of, over the whole strip, sharp, and nothing counts")
    func nothingMoves() throws {
        let postures: [String: DrawnFilm.Posture] = [
            "walk": .walk, "walkTired": .walk, "seat": .seat, "seatTired": .seat, "seatAnswers": .seat, "sleep": .sleep, "run": .run,
            // (Woken by a finger he sits there awake for longer than he still sleeps.)
            "sleepAnswers": .seat,
        ]
        for (age, film) in Self.film.ages {
            for (name, channel) in film.channels where !channel.parts.isEmpty && name != "moments" {
                let posture: DrawnFilm.Posture = try #require(film.posture(in: name, at: 5))
                // (The answers out of the walk are as much standing as walking, and only what follows them in their film is the seat.)
                #expect(postures[name].map { $0 == posture } ?? !posture.sits, "\(age) \(name): \(posture)")
                let shown: DrawnFilmShown = try #require(Self.film.shown(try Self.entry(age, name, at: 5), moves: false))
                let ground: DrawnFilmShown.Ground = try #require(shown.ground)
                #expect(Self.still(shown) == channel.stills[posture] && Self.channel(shown) == channel, "\(age) \(name)")
                #expect(shown.sits == posture.sits && ground.lanes.isEmpty && ground.still == ground.tile.full && ground.scale == 3)
            }
        }
    }

    @Test("a moment of the day has the pool of shadow of the posture he is in for most of it, and where nothing may move the picture it ends in")
    func moments() throws {
        let walked: Set<DrawnFilm.Moment.Name> = [.up, .upShort, .workoutOver, .saidGood]
        for (age, film) in Self.film.ages {
            #expect(!film.moments.isEmpty)
            for moment in film.moments {
                let entry: DrawnFilmEntry = try Self.entry(age, moment.channel, at: moment.begin)
                let moves: DrawnFilmShown = try #require(Self.film.shown(entry, moves: true))
                let stands: DrawnFilmShown = try #require(Self.film.shown(entry, moves: false))
                // (Out of the stand he yawns on his feet when the energy drops, and sits down at the end of it.)
                let sits: Bool = !walked.contains(moment.name) && !(moment.name == .energyDrops && moment.from == .stand)
                #expect(moves.sits == sits && stands.sits == moment.to.sits, "\(age) \(moment.name) from \(moment.from)")
                #expect(Self.still(stands) == film.channels[moment.channel]?.stills[moment.to], "\(age) \(moment.name)")
                // Where nobody walks in it, the ground's lanes would count for nothing.
                #expect(Self.film.timers(of: entry) == (walked.contains(moment.name) ? 120 : 60), "\(age) \(moment.name) from \(moment.from)")
            }
        }
    }

    @Test("at the very end he stands in the picture of the rest he was in, as soft as all that moved before it")
    func theEnd() throws {
        for age in FigureAgeLevel.allCases {
            for posture in [DrawnFilm.Posture.stand, .seat, .sleep] {
                let entry = DrawnFilmEntry(at: Self.now, age: age, shows: .still(posture), look: Self.look())
                let shown: DrawnFilmShown = try #require(Self.film.shown(entry, moves: true))
                #expect(Self.still(shown) == Self.channel(shown)?.stills[posture] && shown.sits == posture.sits)
                #expect(shown.ground?.scale == 2 && shown.ground?.still == "B" && Self.film.timers(of: entry) == 0)
            }
        }
    }

    @Test("a font without the picture that stands still borrows it from another of his fonts, or shows the nearest to it; nobody else ever stands in")
    func borrowed() throws {
        let child: DrawnFilm.Age = try #require(Self.film.ages[.child])
        // His resting font has the seat under another character: the channel he is in comes first, and then those of his day.
        #expect(child.still(.seat, near: "seatAnswers")?.1 == "C" && child.still(.seat, near: "seat")?.1 == "B" && child.still(.seat, near: nil)?.1 == "C")
        #expect(child.still(.run, near: "sleep")?.1 == "D" && child.still(.walk, near: "sleep")?.1 == "A" && child.still(.sleep, near: "walk")?.1 == "C")
        func without(_ posture: DrawnFilm.Posture) -> DrawnFilm.Age {
            let channels: [String: DrawnFilm.Channel] = child.channels.mapValues { film in
                DrawnFilm.Channel(
                    face: film.face, stills: film.stills.filter { $0.key != posture }, hour: film.hour, hours: film.hours, minutes: film.minutes,
                    widthPx: film.widthPx, heightPx: film.heightPx, originPx: film.originPx, moves: film.moves, parts: film.parts
                )
            }
            return DrawnFilm.Age(tall: child.tall, channels: channels, answers: child.answers, moments: child.moments, ground: child.ground)
        }
        #expect(without(.run).still(.run, near: "run")?.1 == "A" && without(.sleep).still(.sleep, near: "sleep")?.1 == "B")
        #expect(without(.seat).still(.seat, near: "seat") == nil)
        let refused: [String] = DrawnFilm(
            pxPerUnit: 0.21, scale: 3, shutter: Self.film.shutter, once: nil, ages: [.child: without(.seat)]
        ).problems
        #expect(refused == ["child: there is no picture of somebody standing still as seat."])
    }

    @Test("the strip is the one that goes with the coast behind him: the weather's by day, the night's, and the pale ones where the road is not known")
    func lights() throws {
        let waits: SceneParameters = SceneWidgetPlaceholder.parameters
        let pale: DrawnFilmLook = Self.look(waits.slopeTier, waits.weather, waits.sketch, placeholder: .noScene)
        let paleAtNight: DrawnFilmLook = Self.look(waits.slopeTier, waits.weather, waits.sketch, minute: 1_380, placeholder: .noScene)
        let looks: [(DrawnFilmLook, String)] = [
            (Self.look(), "clear"), (Self.look(.go, .cloudy), "cloudy"), (Self.look(.recover, .rain), "rain"), (Self.look(.steady, .rain, minute: 1_380), "night"),
            (pale, "pale"), (paleAtNight, "pale-night"),
        ]
        for (look, name) in looks {
            let shown: DrawnFilmShown = try #require(Self.film.shown(try Self.entry(.middle, "walk", look: look), moves: true))
            #expect(shown.ground?.font == Self.film.ages[.middle]?.ground?.fonts[name], "\(name)")
            #expect(look.scene.strip == name)
        }
    }

    @Test("a light without a strip leaves the ground to the coast's own, and he moves over it")
    func aLightWithoutAStrip() throws {
        let child: DrawnFilm.Age = try #require(Self.film.ages[.child])
        let full: DrawnFilm.Ground = try #require(child.ground)
        let ground = DrawnFilm.Ground(
            strip: full.strip, widthPx: full.widthPx, heightPx: full.heightPx, originPx: full.originPx, scale: full.scale, cut: full.cut,
            full: full.full, shutters: full.shutters, fonts: full.fonts.filter { $0.key != "rain" }, below: full.below
        )
        let age = DrawnFilm.Age(tall: child.tall, channels: child.channels, answers: child.answers, ground: ground)
        let film = DrawnFilm(pxPerUnit: 0.21, scale: 3, shutter: Self.film.shutter, once: nil, ages: [.child: age])
        let inTheRain: DrawnFilmEntry = try Self.entry(.child, "walk", look: Self.look(.care, .rain))
        let shown: DrawnFilmShown = try #require(film.shown(inTheRain, moves: true))
        #expect(shown.ground == nil && Self.lanes(shown).count == 20 && film.timers(of: inTheRain) == 60)
        #expect(film.timers(of: try Self.entry(.child, "walk")) == 120)
        #expect(film.shown(try Self.entry(.old, "walk"), moves: true) == nil, "an age the film does not have")
    }

    @Test("round him stand the day's road and sky, and nothing else of the day: one place, one body, one spirit, no words")
    func thePicture() throws {
        let scene: DrawnFilmLook.Scene = Self.look(.recover, .rain, minute: 1_260).scene
        let walking: SceneParameters = scene.parameters(at: 0.3, age: .old)
        #expect(walking.slopeTier == .recover && walking.weather == .rain && walking.position == 0.3 && walking.posture == .walking)
        #expect(walking.projectedPosition == nil && walking.subtitle.isEmpty && walking.ageLine.isEmpty && walking.readout == nil && walking.advice == nil)
        #expect(scene.parameters(at: 0.3, sits: true).posture == .resting)
        #expect(walking.spirit == scene.parameters(sits: true).spirit && walking.figureAge == .old)
        // What the system may read out where it hides what is private: what can be seen.
        #expect(SceneVocabulary.livingLabel(for: walking, language: .en) == "Very steep, Rain, Person walking, looking old")
        let waits: SceneParameters = SceneWidgetPlaceholder.parameters
        let pale: SceneParameters = Self.look(waits.slopeTier, waits.weather, waits.sketch).scene.parameters(at: 0.4)
        #expect(SceneVocabulary.livingLabel(for: pale, language: .zhHans) == "平地，小人在走路，坡还没定")
    }

    @Test("under every entry lies the day's own picture, with the entry's date and words: for the Smart Stack, and for a widget that cannot draw him")
    func theDayUnderIt() throws {
        let morning: SceneWidgetEntry = FilmStory.picture(age: .old, weather: .clear, at: Fixture.at(hour: 9))
        let noon: SceneWidgetEntry = FilmStory.picture(age: .middle, weather: .rain, at: Fixture.at(hour: 12))
        let fresh = DateInterval(start: Fixture.at(hour: 9), end: Fixture.at(hour: 11))
        let day = SceneWidgetTimeline(entries: [morning, noon], policy: .atEnd, freshPicture: fresh)
        let walk: DrawnFilmPlace = try #require(try Self.entry(.old, "walk").place)
        let dates: [Date] = [Fixture.at(hour: 10), Fixture.at(hour: 12).addingTimeInterval(7.3)]
        let entries: [DrawnFilmEntry] = dates.map {
            DrawnFilmEntry(at: DrawnFilmLane.tenth($0), age: .old, shows: .film(walk), look: Self.look())
        }
        let pictures: SceneWidgetTimeline = day.pictures(under: entries)
        #expect(pictures.entries.map(\.date) == entries.map(\.date) && pictures.entries.map(\.spoken) == ["Spoken.", "Spoken."])
        #expect(pictures.entries.map(\.parameters) == [morning.parameters, noon.parameters])
        #expect(pictures.relevances.map(\.score) == [WidgetCoreConstants.Relevance.freshPictureScore, WidgetCoreConstants.Relevance.otherScore])
    }

    @Test("a finger finds him in the columns of his channel, and the strip's shutter is the narrowest that covers what is seen of it")
    func measures() throws {
        let walk: DrawnFilm.Channel = try #require(Self.film.channel(.child, "walk"))
        let columns: [SceneTouchPlace.Column] = Self.film.outline(of: walk)
        #expect(columns.count == walk.tops.heights.count && columns.first?.left == -80 / 0.21 && columns.map(\.top).max() == 220 / 0.21)
        #expect(zip(columns, columns.dropFirst()).allSatisfy { abs($0.right - $1.left) < 1e-9 })
        let ground: DrawnFilm.Ground = try #require(Self.film.ages[.child]?.ground)
        #expect([1, 516, 517, 1_160, 1_400].map { ground.shutter(covering: $0)?.widthPx } == [516, 516, 1_160, 1_160, 1_160])
    }
}
