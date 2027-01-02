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

/// What an entry of the film shows: him, moving or in one picture that stands still, the ground under him, and the picture round them. nil: he cannot be
/// drawn (no film, or his font is not registered), and the painted scene stands in.
@MainActor
struct DrawnFilmPicture {
    private let film: DrawnFilm
    private let entry: DrawnFilmEntry
    let shown: DrawnFilmShown
    /// Why nothing moves in it; nil: he moves.
    let still: DrawnFigureMotion.Still?
    /// How high he stands, in figure units: his face is kept straight on a hill by it. nil: it is not, as a tester can ask.
    let tall: Double?
    /// Him as the scene lays him on the road.
    let person: SceneDrawnPerson
    /// The ground that goes back under him; nil: the coast's own path and grass stand still there.
    let ground: SceneDrawnGround?
    /// How old he looks by the day's own word; nil: it does not say.
    private let told: FigureAgeLevel?

    init?(_ timelineEntry: DrawnFilmTimelineEntry, environment: DrawnFigureMotion.Environment) {
        guard let film = DrawnFilmTable.film, let entry = timelineEntry.film else { return nil }
        let pick: DrawnFilmPick? = timelineEntry.pick
        var still: DrawnFigureMotion.Still? = environment.still ?? (timelineEntry.isHeld ? .startingUp : nil)
        if still == nil, DrawnFilmTable.missing([film.shutter.font]) > 0 { still = .fontsMissing(1) }
        let groundMoves: Bool = timelineEntry.weight.groundMoves && pick?.leavesOut(.ground) != true
        guard let shown = film.shown(entry, moves: still == nil, groundMoves: groundMoves), DrawnFilmTable.missing([shown.channel.face.font]) == 0
        else { return nil }

        let tall: Double? = pick?.leavesOut(.straightFace) == true ? nil : film.ages[entry.age]?.tall
        guard let motion = Self.motion(shown, tall: tall, in: film) else { return nil }
        // (In one ink there is no coast, and no ground on it.)
        let hasGround: Bool = environment.rendering == .fullColor && pick?.leavesOut(.coast) != true
        self.film = film
        self.entry = entry
        self.shown = shown
        self.still = still
        self.tall = tall
        self.person = SceneDrawnPerson(motion)
        self.ground = hasGround ? shown.ground.flatMap { Self.ground($0, in: film) } : nil
        self.told = timelineEntry.scene.content.parameters.figureAge
    }

    /// How many timers count in it.
    var timers: Int { shown.timers(withGround: ground != nil) }

    /// Whether a touch on him is answered: he moves, or will in a moment. Where he stands still for good, it opens the app.
    var answersTouches: Bool { still == nil || still == .startingUp }

    /// How high he comes over the point he stands on, column by column: where a finger finds him, and the strokes over his hair.
    var outline: [SceneTouchPlace.Column] { film.outline(of: shown.channel) }

    /// The picture round him in a widget of `size`: the day's road and sky, and him at his place in it; with the age only where the day says it, for he
    /// may be there as he was (`DrawnFilmDay`), and that is no word about today.
    func parameters(canvas: SceneCanvas, size: CGSize) -> SceneParameters {
        let scene: DrawnFilmLook.Scene = entry.look.scene
        let position: Double = SceneLivingStand.position(canvas: canvas, slope: scene.slope, size: size)
        return scene.parameters(at: position, sits: shown.sits, age: told)
    }

    // MARK: - Him

    private static func motion(_ shown: DrawnFilmShown, tall: Double?, in film: DrawnFilm) -> SceneDrawnFigure.Motion? {
        let channel: DrawnFilm.Channel = shown.channel
        let font: String = channel.face.font
        let shutter: String = film.shutter.font
        let play: DrawnFilmShown.Play = shown.play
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
        let growth: Double = Double(film.scale) / Double(ground.scale)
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
