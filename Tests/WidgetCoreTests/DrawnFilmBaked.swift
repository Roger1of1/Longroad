import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// A film the day's tests play: the one made up for them, and the one that goes into the app, as soon as there is one. That is the widget's own table
/// (`Widget/DrawnFigure/drawn-film.json`), or before it is there the file named by LONGROAD_DRAWN_FILM: what the film lane has baked last.
struct FilmUnderTest: Sendable, CustomTestStringConvertible {
    let name: String
    let film: DrawnFilm
    /// Drawn and baked, so that what its pictures take of the phone's memory says something.
    var isBaked = false

    var testDescription: String { name }

    static let madeUp = FilmUnderTest(name: "the made-up film", film: MadeUpFilm.film)
    /// nil: nothing has been baked yet, or it does not add up (`DrawnFilmBakedTests.addsUp` says why).
    static let baked: FilmUnderTest? = file.flatMap { try? DrawnFilm(json: Data(contentsOf: $0)) }.map { FilmUnderTest(name: "the baked film", film: $0, isBaked: true) }
    static let all: [FilmUnderTest] = [madeUp] + [baked].compactMap { $0 }

    /// Where the baked table lies; nil: it does not yet.
    static let file: URL? = {
        let root: URL = (0..<3).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let named: URL? = ProcessInfo.processInfo.environment["LONGROAD_DRAWN_FILM"].map { URL(fileURLWithPath: $0) }
        let own: URL = root.appendingPathComponent("Widget/DrawnFigure/\(DrawnFilm.fileName).json")
        return [named, own].compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.path) }
    }()
}

/// The film that goes into the app, held against the plan's budgets and against what the widget needs of it beside them
/// (docs/plans/2027-01-01-widget-film.md, sections 5 and 6). Skipped until there is one.
@Suite("The widget's film: the one that goes into the app", .enabled(if: FilmUnderTest.file != nil))
struct DrawnFilmBakedTests {
    @Test("its table adds up")
    func addsUp() throws {
        let file: URL = try #require(FilmUnderTest.file)
        #expect(throws: Never.self) { try DrawnFilm(json: Data(contentsOf: file)) }
    }

    @Test("everything he does is there, at every age, with his ground in every light, his answers and the day's moments, and both can change into one another")
    func isWhole() throws {
        let film: DrawnFilm = try #require(FilmUnderTest.baked?.film)
        #expect(film.once != nil)
        for (level, age) in film.ages {
            let missing: [DrawnFilmDoing] = DrawnFilmDoing.allCases.filter { age.channels[$0.rawValue] == nil }
            // (The older man does not run: he walks while the others do.)
            #expect(missing == (level == .old ? [.run] : []), "\(level): \(missing)")
            #expect(age.ground?.fonts.count == 6 && !age.answers.isEmpty && !age.moments.isEmpty && age.passage != nil, "\(level)")
        }
        #expect(film.ages.count == FigureAgeLevel.allCases.count)
    }

    @Test("an entry of his day has no more timers and no more memory than the system may be given, on every widget")
    func budget() throws {
        let film: DrawnFilm = try #require(FilmUnderTest.baked?.film)
        var most: [Bool: (megabytes: Double, what: String)] = [:]
        for (level, age) in film.ages {
            for (name, channel) in age.channels where !channel.parts.isEmpty {
                for isMedium in [false, true] {
                    let place = DrawnFilmPlace(channel: name, origin: 17_988_264_000 - 10)
                    let scene = DrawnFilmLook.Scene(slope: .steady, weather: .clear, sketch: [], minute: 600, placeholder: nil)
                    let entry = DrawnFilmEntry(at: 17_988_264_000, age: level, shows: .film(place), look: DrawnFilmLook(scene: scene, spoken: ""))
                    let shown: DrawnFilmShown = try #require(film.shown(entry, moves: true))
                    let megabytes: Double = FilmLayers.bytes(of: shown, in: film, on: CGSize(width: isMedium ? 364 : 170, height: 170)) / 1_000_000
                    let what = "\(level.rawValue).\(name)"
                    #expect(shown.timers() <= 120 && megabytes <= (isMedium ? 35 : 30), "\(what): \(shown.timers()) timers, \(megabytes) MB")
                    if megabytes > most[isMedium]?.megabytes ?? 0 { most[isMedium] = (megabytes, what) }
                }
            }
        }
        for (isMedium, one) in most { print("an entry of the day, \(isMedium ? "medium" : "small"): \((10 * one.megabytes).rounded() / 10) MB at the most, \(one.what)") }
    }
}
