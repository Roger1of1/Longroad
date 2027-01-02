import CoreText
import Foundation
import os
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore

/// The table of the film (`drawn-film.json` in the widget's bundle, written by tools/widget-film with the fonts it names), read once in a process, and
/// whether those fonts are there.
enum DrawnFilmTable {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure")

    /// nil: missing, or it does not add up; the painted scene stands in then.
    static let film: DrawnFilm? = {
        guard let url = Bundle.main.url(forResource: DrawnFilm.fileName, withExtension: "json") else {
            logger.fault("the table of the film is not in the widget's bundle")
            return nil
        }
        do {
            return try DrawnFilm(json: Data(contentsOf: url))
        } catch {
            logger.fault("the table of the film cannot be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }()

    /// The fonts asked about in this process, and whether each is registered.
    @MainActor private static var known: [String: Bool] = [:]

    /// How many of `fonts` are not registered (the widget's `UIAppFonts`): a timer in one of them would show its digits.
    @MainActor static func missing(_ fonts: [String]) -> Int {
        var missing = 0
        for name in fonts {
            let isThere: Bool = known[name] ?? isRegistered(name)
            if known[name] == nil, !isThere {
                logger.fault("the font \(name, privacy: .public) is not registered")
            }
            known[name] = isThere
            if !isThere { missing += 1 }
        }
        return missing
    }

    /// CoreText answers a name it does not know with another font.
    private static func isRegistered(_ postScriptName: String) -> Bool {
        let font: CTFont = CTFontCreateWithName(postScriptName as CFString, 12, nil)
        let found: String = CTFontCopyPostScriptName(font) as String
        return found == postScriptName
    }
}

/// What an entry of the film shows: him, moving or in one picture that stands still, whoever goes or comes with him, the ground under them, and the
/// picture round them. nil: he cannot be drawn (no film, or his font is not registered), and the painted scene stands in.
@MainActor
struct DrawnFilmPicture {
    private let film: DrawnFilm
    private let entry: DrawnFilmEntry
    let shown: DrawnFilmShown
    /// Why nothing moves in it; nil: he moves.
    let still: DrawnFigureMotion.Still?
    /// How high he stands, in figure units: his face is kept straight on a hill by it. nil: it is not, as a tester can ask.
    let tall: Double?
    /// Everybody as the scene lays them on the road, he the last. Empty: the road alone, for a moment.
    let people: [SceneDrawnPerson]
    /// The ground that goes back under him; nil: the coast's own path and grass stand still there.
    let ground: SceneDrawnGround?
    /// How old he looks by the day's own word; nil: it does not say.
    private let told: FigureAgeLevel?

    init?(_ timelineEntry: DrawnFilmTimelineEntry, environment: DrawnFigureMotion.Environment) {
        let pick: DrawnFilmPick? = timelineEntry.pick
        guard let film = DrawnFilmTable.film, let entry = timelineEntry.film else { return nil }
        let hasPeople: Bool = pick?.leavesOut(.people) != true
        let groundMoves: Bool = timelineEntry.weight.groundMoves && pick?.leavesOut(.ground) != true
        var still: DrawnFigureMotion.Still? = environment.still ?? (timelineEntry.isHeld ? .startingUp : nil)
        var wanted: DrawnFilmShown? = film.shown(entry, moves: still == nil, groundMoves: groundMoves, hasPeople: hasPeople)
        // Where a font it moves with is not there he stands still, which takes his own alone.
        let missing: Int = wanted.map { DrawnFilmTable.missing(film.fonts(of: $0)) } ?? 0
        if still == nil, missing > 0 {
            still = .fontsMissing(missing)
            wanted = film.shown(entry, moves: false, groundMoves: groundMoves, hasPeople: hasPeople)
        }
        guard let shown = wanted, DrawnFilmTable.missing(film.fonts(of: shown)) == 0 else { return nil }

        let isStraight: Bool = pick?.leavesOut(.straightFace) != true
        guard let people = Self.people(shown, isStraight: isStraight, in: film) else { return nil }
        // (In one ink there is no coast, and no ground on it.)
        let hasGround: Bool = environment.rendering == .fullColor && pick?.leavesOut(.coast) != true
        self.film = film
        self.entry = entry
        self.shown = shown
        self.still = still
        self.tall = isStraight ? film.ages[entry.age]?.tall : nil
        self.people = people
        self.ground = hasGround ? shown.ground.flatMap { Self.ground($0, in: film) } : nil
        self.told = timelineEntry.scene.content.parameters.figureAge
    }

    /// How many timers count in it.
    var timers: Int { shown.timers(withGround: ground != nil) }

    /// Whether nobody is on the road, for two seconds between two people or because a tester has asked for it.
    var isAnEmptyRoad: Bool {
        if case .nobody = entry.shows, still == nil { return true }
        return people.isEmpty
    }

    /// Whether a touch on him is answered: he moves, or will in a moment. Where he stands still for good, or nobody is there, it opens the app.
    var answersTouches: Bool { !people.isEmpty && (still == nil || still == .startingUp) }

    /// How high he comes over the point he stands on, column by column: where a finger finds him, and the strokes over his hair.
    var outline: [SceneTouchPlace.Column] { shown.people.last.map { film.outline(of: $0.channel) } ?? [] }

    /// The picture round him in a widget of `size`: the day's road and sky, and him at his place in it; with the age only where the day says it, for he
    /// may be there as he was (`DrawnFilmDay`), and that is no word about today.
    func parameters(canvas: SceneCanvas, size: CGSize) -> SceneParameters {
        let scene: DrawnFilmLook.Scene = entry.look.scene
        let position: Double = SceneLivingStand.position(canvas: canvas, slope: scene.slope, size: size)
        return scene.parameters(at: position, sits: shown.sits, age: told)
    }

    // MARK: - Him, and whoever else is there

    /// How many times smaller than it is seen a picture of somebody's steps is laid out that is there for a moment alone: 2 pixels a point and not 3, for
    /// there are forty of them in an entry, and each has its room in the memory the system keeps the entry in.
    private static let growthOfASingle = 1.5

    /// Everybody on the road, as the scene lays them there; nil: one of them cannot be.
    private static func people(_ shown: DrawnFilmShown, isStraight: Bool, in film: DrawnFilm) -> [SceneDrawnPerson]? {
        // (Whose pool of shadow goes with them: of each body once, for it is asked for in the preferences.)
        var bodies: [FigureAgeLevel: SceneFigureBody] = [:]
        for age in Set(shown.people.filter { $0.pool == .own }.map(\.age)) { bodies[age] = WidgetStoreAccess.figureBody(level: age) }
        var people: [SceneDrawnPerson] = []
        for person in shown.people {
            let tall: Double? = isStraight ? film.ages[person.age]?.tall : nil
            guard let drawn = Self.person(person, tall: tall, body: bodies[person.age], in: film) else { return nil }
            people.append(drawn)
        }
        return people
    }

    private static func person(_ person: DrawnFilmShown.Person, tall: Double?, body: SceneFigureBody?, in film: DrawnFilm) -> SceneDrawnPerson? {
        let cover: SceneDrawnPerson.Cover? = cover(person.shutters, in: film)
        if case .shadow = person.play { return SceneDrawnPerson(shadowOf: body, id: person.id, cover: cover) }
        guard let motion = motion(person, tall: tall, in: film) else { return nil }
        let shadow: SceneDrawnPerson.Shadow
        switch person.pool {
        case .scene: shadow = .scene
        case .own: shadow = .own(body)
        case .none: shadow = .none
        }
        let isSingle: Bool = if case .once = person.play { true } else { false }
        return SceneDrawnPerson(
            motion, id: person.id, along: Double(person.along), shadow: shadow, growth: isSingle ? growthOfASingle : 1, cover: cover
        )
    }

    /// The shutters over somebody who is there for a while only; nil: there are none.
    private static func cover(_ shutters: [Int], in film: DrawnFilm) -> SceneDrawnPerson.Cover? {
        guard !shutters.isEmpty, let once = film.once else { return nil }
        let font: String = once.font
        return { person, size in
            let side: CGFloat = max(size.width, size.height)
            let square = DrawnFilmFace(font: font, size: CGSize(width: side, height: side))
            return AnyView(DrawnFilmPasser(person: person, shutters: shutters, shutter: square, seen: size.width))
        }
    }

    private static func motion(_ person: DrawnFilmShown.Person, tall: Double?, in film: DrawnFilm) -> SceneDrawnFigure.Motion? {
        let channel: DrawnFilm.Channel = person.channel
        let font: String = channel.face.font
        let shutter: String = film.shutter.font
        let play: DrawnFilmShown.Play = person.play
        return SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: channel.widthPx, height: channel.heightPx), pixelsPerUnit: film.pxPerUnit,
            originPixel: CGPoint(x: channel.originPx[0], y: channel.originPx[1]), tall: tall
        ) { size in
            let picture = DrawnFilmFace(font: font, size: size)
            switch play {
            case .lanes(let lanes):
                // (No tile of his is wider than high, so the square covers it.)
                let square = DrawnFilmFace(font: shutter, size: CGSize(width: size.height, height: size.height))
                return AnyView(DrawnFilmLanes(lanes: lanes, picture: picture, shutter: square, seen: size.width))
            case .still(let character):
                return AnyView(DrawnFilmGlyph(text: character, face: picture, seen: size.width))
            case .once(let moment):
                return AnyView(DrawnFilmGlyph(date: DrawnFilmLane.date(moment), face: picture, seen: size.width))
            case .shadow:
                return AnyView(EmptyView())
            }
        }
    }

    // MARK: - The ground

    /// The strip in its two layers, as it stands still and its lanes over that; nil where one of its fonts is not registered.
    ///
    /// Where they have fewer pixels a point than the picture they are laid out as much smaller, and the scene draws them that much larger.
    private static func ground(_ ground: DrawnFilmShown.Ground, in film: DrawnFilm) -> SceneDrawnGround? {
        let tile: DrawnFilm.Ground = ground.tile
        let shutters: [String] = ground.lanes.isEmpty ? [] : tile.shutters.map(\.face.font)
        guard DrawnFilmTable.missing([ground.font] + shutters) == 0, let strip = strip(ground, in: film) else { return nil }
        let growth: Double = Double(film.scale) / ground.scale
        let font: String = ground.font
        let still: String = ground.still
        let lanes: [DrawnFilmLane] = ground.lanes
        let under = SceneDrawnGround.Layer(growth: growth) { size, seen in
            AnyView(DrawnFilmGlyph(text: still, face: DrawnFilmFace(font: font, size: size), seen: seen))
        }
        guard !lanes.isEmpty else { return SceneDrawnGround(strip: strip, layers: [under]) }
        let over = SceneDrawnGround.Layer(growth: growth) { size, seen in
            let pixel: CGFloat = size.width / CGFloat(tile.widthPx)
            guard let shutter = tile.shutter(covering: Double(seen / pixel)) else { return AnyView(EmptyView()) }
            let square = DrawnFilmFace(font: shutter.face.font, size: CGSize(width: CGFloat(shutter.widthPx) * pixel, height: size.height))
            return AnyView(DrawnFilmLanes(lanes: lanes, picture: DrawnFilmFace(font: font, size: size), shutter: square, seen: seen))
        }
        return SceneDrawnGround(strip: strip, layers: [under, over])
    }

    private static func strip(_ ground: DrawnFilmShown.Ground, in film: DrawnFilm) -> SceneGroundStrip? {
        let tile: DrawnFilm.Ground = ground.tile
        return SceneGroundStrip(
            pixelSize: CGSize(width: tile.widthPx, height: tile.heightPx), pixelsPerUnit: film.pxPerUnit,
            originPixel: CGPoint(x: tile.originPx[0], y: tile.originPx[1]),
            below: ground.below.map { SceneGroundStrip.Below(row: Double($0.row), colour: $0.colour) }
        )
    }
}
