import Foundation
import SceneEngine

/// Where the Home Screen widgets' words and the finger's places stand over one picture (25 December 2026, D-UI-25;
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.1 and 3.13 (b)): the line in the band along the top (`SceneLineBand`),
/// the small second line with it, the column he stands in, and after a touch the word by the sky's piece and the word in the hill.
/// Worked out from the layout the picture itself is drawn from, so they follow him, the sky's piece and the ground line on every slope,
/// at every place on the road and on every size of widget.
///
/// Every room is free: no word meets him, the paint of the sky's piece, the grass along the path, another word or the picture's edge. The
/// rooms are as wide as the longest word needs (`WidgetWordsWidthTests` holds the words against them). The coast's lighthouse keeps clear
/// of them in its turn (`SceneCoastLighthouse`).
///
/// Foundation only, so it is checked off the Mac (`SceneLinePlacesTests`).
public struct SceneLinePlaces: Sendable, Equatable {

    /// Where the small second line ("Tap for more") stands.
    public enum Hint: Sendable, Equatable {
        /// At the right end of the line itself: the medium widget's is wide enough for both, and nothing of the picture reaches into
        /// it.
        case beside
        /// Right under the line, from the same left edge: the small widget's.
        case under
    }

    /// One of the two words a touch writes on the picture: its room, and where in the room's width it stands.
    public struct Word: Sendable, Equatable {
        public enum Edge: Sendable, Equatable {
            case left, middle, right
        }

        public let room: CGRect
        public let edge: Edge
    }

    /// The line at rest: the band, from one edge's inset to the other's, or to the grass of the steepest hill; a little higher where a
    /// runner's hair comes up into it.
    public let words: CGRect
    /// The small second line's place; nil where his head or the sky's piece has it.
    public let hint: Hint?
    /// Him, for a finger: his column, from the line down to his feet and at least `leastTouch` wide, whole inside the picture.
    public let figure: CGRect
    /// The line after a touch: `words`, shorter where the word by the sky's piece reaches up beside its end.
    public let answer: CGRect
    /// By the sky's piece; nil on a sky without a reading.
    public let energy: Word?
    /// In the hill, on the side where there is more of it.
    public let recovery: Word
    /// The picture's width, and the height of the small second line's room (pt).
    private let width: CGFloat
    private let hintHeight: CGFloat

    /// Between the line and what stands beside it (pt): the small second line, or a word.
    public static let hintGap: CGFloat = 8
    /// The narrowest his column gets (pt). He is drawn about 50 wide on the largest small widget; a finger needs 44.
    static let leastTouch: CGFloat = 64
    /// How far his column goes on under his feet (pt), so that a touch on his shoes is one on him.
    static let underFeet: CGFloat = 8

    /// The places over the picture of `parameters`, `size` large in the family `canvas`; nil for a family without a line
    /// (`SceneLineBand`). `isPainted`: the painted scene stands in for the light picture (`SceneDrawnLightView`), and the sky's piece in its
    /// own place there.
    public init?(parameters: SceneParameters, canvas: SceneCanvas, size: CGSize, isPainted: Bool = false) {
        guard let band = SceneLineBand(canvas: canvas, size: size) else { return nil }
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
        let him = SceneFigureRoom(in: layout, at: parameters.position, isRunning: parameters.posture == .running)
        let place: WeatherPlace = isPainted
            ? layout.weatherPlace(figureAt: parameters.position) : layout.weatherPlaceOverGrass(figureAt: parameters.position)
        let sky: [SkyPiece] = Self.sky(of: parameters, in: layout, at: place)
        width = max(size.width, 0)
        hintHeight = band.hintHeight
        // Everyone else's head stays under the band (`SceneLayoutMetrics.figureHeadroom`); a runner's flying hair reaches a few points
        // into it at the end of a steep road, and the line then stands that much higher, as wide and as large as ever.
        let rise: CGFloat = max(band.bottom - him.top, 0)
        let clear: CGFloat = layout.groundStaysUnder(band.bottom + Self.gap + Self.grass * layout.figureHeight)
        let right: CGFloat = min(width - band.inset, clear)
        let line = CGRect(x: band.inset, y: band.top - rise, width: max(right - band.inset, 0), height: band.height)
        words = line

        if canvas == .systemMedium {
            hint = .beside
        } else {
            let under: CGRect = Self.under(band)
            hint = him.meets(under) || sky.contains { $0.paint.intersects(under) } ? nil : .under
        }

        let foot: CGPoint = layout.groundPoint(at: parameters.position)
        let columnWidth: CGFloat = min(max(Self.leastTouch, layout.figureSize), width)
        let left: CGFloat = min(max(foot.x - columnWidth / 2, 0), width - columnWidth)
        let bottom: CGFloat = min(foot.y + Self.underFeet, max(size.height, 0))
        figure = CGRect(x: left, y: line.maxY, width: columnWidth, height: max(bottom - line.maxY, 0))

        if sky.isEmpty {
            energy = nil
            answer = line
        } else if canvas == .systemMedium {
            let word: Word = Self.besideTheSky(sky, place: place, him: him, line: line, band: band, layout: layout)
            energy = word
            let end: CGFloat = word.room.minY < line.maxY ? word.room.minX - Self.hintGap : line.maxX
            answer = CGRect(x: line.minX, y: line.minY, width: max(end - line.minX, 0), height: line.height)
        } else {
            energy = Self.overTheSky(place: place, him: him, band: band, layout: layout)
            answer = line
        }
        recovery = Self.inTheHill(band: band, layout: layout)
    }

    /// Every room a word stands in, at rest or after a touch.
    var rooms: [CGRect] {
        let second: CGRect? = hint == .under
            ? CGRect(x: words.minX, y: words.maxY, width: SceneLineBand.hintWidth, height: hintHeight) : nil
        return [words, recovery.room] + [second, energy?.room].compactMap { $0 }
    }

    /// What a touch on the words is: the strip of sky from the picture's top to the last of its lines, from edge to edge. `showsHint`:
    /// the small second line is drawn.
    public func strip(showsHint: Bool) -> CGRect {
        let second: CGFloat = showsHint && hint == .under ? hintHeight : 0
        return CGRect(x: 0, y: 0, width: width, height: words.maxY + second)
    }

    /// The room of the small second line under the band.
    static func under(_ band: SceneLineBand) -> CGRect {
        CGRect(x: band.inset, y: band.bottom, width: SceneLineBand.hintWidth, height: band.hintHeight)
    }

    /// The sky's piece as the light picture of `parameters` shows it; nothing on an empty sky.
    static func sky(of parameters: SceneParameters, in layout: PlaceholderLayout) -> [SkyPiece] {
        sky(of: parameters, in: layout, at: layout.weatherPlaceOverGrass(figureAt: parameters.position))
    }

    private static func sky(of parameters: SceneParameters, in layout: PlaceholderLayout, at place: WeatherPlace) -> [SkyPiece] {
        guard let weather = parameters.weather, !parameters.sketch.contains(.emptySky) else { return [] }
        return WatercolorSky.pieces(weather, in: layout, at: place)
    }
}

// MARK: - The two words

extension SceneLinePlaces {

    /// The least sky between the grass along the path and what stands over it, a word's room or the sky's piece (pt).
    static let gap: CGFloat = 3
    /// How high that grass stands over the line he walks on, a share of his height: nine tenths of it ends lower (12.9 pt on a widget
    /// 170 pt high). `tools/watercolor-art/render_widget_words.py check` measures the sky left over the grass as it is painted.
    static let grass: CGFloat = 0.21
    /// How far under the ground line the room of the word in the hill begins, a share of his height: a word there keeps clear of the
    /// path and of the grass's light edge (3.7 pt on a widget 170 pt high; 3 on every size until the coast, 25 December 2026).
    static let underTheLine: CGFloat = 0.06
    /// Between a word and the sky's piece at its side (pt): at 3 it looks stuck to the cloud.
    static let besideThePiece: CGFloat = 5
    /// How far down the line's band a word past its end begins, a share of the band's height: where the line's own letters stand, so that
    /// the two are read as two rows and not as one sentence.
    static let rowOfItsOwn: CGFloat = 0.75

    /// The small widget's: between the band and the sky's piece, at the margin on the piece's side, so right over it. It stands at the
    /// same height in every weather, over the sun's light, the highest paint there is. Where his head comes up to it (high on the steep
    /// hill, the piece across from him) the room ends short of his hair.
    private static func overTheSky(place: WeatherPlace, him: SceneFigureRoom, band: SceneLineBand, layout: PlaceholderLayout) -> Word {
        let light: CGFloat = place.center.y - layout.sunReach
        let bottom: CGFloat = max(light - 1, band.bottom)
        let isRight: Bool = place.side > 0
        var left: CGFloat = band.inset
        var right: CGFloat = max(layout.size.width - band.inset, left)
        if let hair = him.head(over: bottom) {
            if isRight {
                left = min(max(left, hair.upperBound), right)
            } else {
                right = max(min(right, hair.lowerBound), left)
            }
        }
        let room = CGRect(x: left, y: band.bottom, width: right - left, height: bottom - band.bottom)
        return Word(room: room, edge: isRight ? .right : .left)
    }

    /// The medium widget's: the first free one of the places round the piece. Beside it toward the middle, at its height; under it, while
    /// he passes there, and lower than the sun sinks at dusk; at the right, on its outer side, over the steepest hill: as high as the grass
    /// asks, past the end of the `line`, which is then shorter (`answer`), and in a row of its own.
    ///
    /// Where none is free: over a piece at the right, in the band of the `line` itself, as near to the piece as the longest line leaves it.
    /// Under one at the left, where the line begins: close under it, and while the sun fades at dusk it sinks behind the word's top.
    private static func besideTheSky(
        _ sky: [SkyPiece], place: WeatherPlace, him: SceneFigureRoom, line: CGRect, band: SceneLineBand, layout: PlaceholderLayout
    ) -> Word {
        let paint: CGRect = sky.reduce(CGRect.null) { $0.union($1.paint) }
        let drop: CGFloat = SceneGeometry.sunDrop * layout.weatherSize
        let lowest: CGFloat = sky.map { $0.paint.maxY + ($0.art == .sun ? drop : 0) }.max() ?? paint.maxY
        let width: CGFloat = SceneLineBand.longestEnergyWord * band.wordSize
        let isRight: Bool = place.side > 0
        let inner: CGFloat = isRight ? paint.minX - besideThePiece - width : paint.maxX + besideThePiece

        let height: CGFloat = 18
        let level: CGFloat = place.center.y - height / 2
        let middle: CGFloat = place.center.x - width / 2
        var places: [Word] = [
            Word(room: CGRect(x: inner, y: level, width: width, height: height), edge: isRight ? .right : .left),
            Word(room: CGRect(x: middle, y: lowest + 1, width: width, height: height), edge: .middle),
        ]
        if isRight {
            let x: CGFloat = paint.maxX + besideThePiece
            let bottom: CGFloat = min(level + height, layout.grassTop(from: x, to: x + width) - gap)
            let top: CGFloat = max(bottom - height, band.top + rowOfItsOwn * band.height)
            places.append(Word(room: CGRect(x: x, y: top, width: width, height: max(bottom - top, 0)), edge: .left))
        }
        if let free = places.first(where: { isFree($0.room, of: him, band: band, layout: layout) }) { return free }

        guard isRight else {
            let top: CGFloat = paint.maxY + 1
            // No lower than the grass lets it, and high enough for the word at its size.
            let least: CGFloat = band.wordSize * SceneLineBand.inkHeight
            let room: CGFloat = min(height, max(layout.grassTop(from: middle, to: middle + width) - gap - top, least))
            return Word(room: CGRect(x: middle, y: top, width: width, height: room), edge: .middle)
        }
        let lineEnd: CGFloat = line.minX + SceneLineBand.answerRoom * band.textSize + hintGap
        let x: CGFloat = min(max(middle, lineEnd), line.maxX - width)
        return Word(room: CGRect(x: x, y: line.minY, width: width, height: line.height), edge: .left)
    }

    /// Whether a word may stand in `room`: high enough for it, inside the picture, over the grass and beside him.
    private static func isFree(_ room: CGRect, of him: SceneFigureRoom, band: SceneLineBand, layout: PlaceholderLayout) -> Bool {
        guard room.height >= band.wordSize * SceneLineBand.inkHeight, room.minX >= band.inset,
              room.maxX <= layout.size.width - band.inset else { return false }
        return room.maxY + gap <= layout.grassTop(from: room.minX, to: room.maxX) && !him.meets(room)
    }

    /// In the hill, along the picture's bottom, on the side where there is more of it: the left on a level road and downhill, the right
    /// uphill.
    private static func inTheHill(band: SceneLineBand, layout: PlaceholderLayout) -> Word {
        let size: CGSize = layout.size
        let isRight: Bool = layout.groundY(at: 0) > layout.groundY(at: size.width)
        let width: CGFloat = max(min(SceneLineBand.longestRecoveryWord * band.wordSize, size.width - 2 * band.hillInset), 0)
        let left: CGFloat = isRight ? size.width - band.hillInset - width : band.hillInset
        let ground: CGFloat = max(layout.groundY(at: left), layout.groundY(at: left + width))
        let bottom: CGFloat = size.height - band.hillBottom
        let top: CGFloat = min(ground + underTheLine * layout.figureHeight, bottom)
        return Word(room: CGRect(x: left, y: top, width: width, height: bottom - top), edge: isRight ? .right : .left)
    }
}

// MARK: - What the words keep clear of

/// The room he takes on a widget's picture, whoever is drawn: his outline, bent to the slope as the widgets bend him
/// (`PlaceholderLayout.figureShear`).
struct SceneFigureRoom: Sendable, Equatable {
    /// Each column of the outline, from its top down to the ground under it.
    private let columns: [CGRect]

    /// How high his ink comes over the ground at its highest, over every frame of every clip the widgets play: in columns across him from
    /// `start` on, his foot at 0, as shares of his height on the picture (`PlaceholderLayout.figureHeight`), rounded up. Measured from the
    /// drawn frames; `tools/widget-bake/tests/test_drawn_clear_of_sky.py` holds the two against them.
    struct Outline {
        let start: CGFloat
        let tops: [CGFloat]

        static let column: CGFloat = 0.04
        /// The three ages walking, standing and seated. Without the child's long stretch, whose arms reach wider: it belongs to a fine
        /// child standing still, and on the widget he walks then (`SceneParameters.walkingByDay(focusActive:)`); no session leaves him
        /// standing either (`SessionOverride`).
        static let walker = Outline(start: -0.52, tops: [
            0.38, 0.42, 0.42, 0.42, 0.41, 0.64, 0.75, 0.99, 1.05, 1.07, 1.16, 1.23, 1.25, 1.26, 1.26, 1.26, 1.23, 1.04, 1.02, 0.8, 0.71, 0.58, 0.06,
        ])
        /// The child and the grown-up in a run, in the air between two steps, the scarf and the hair flying.
        static let runner = Outline(start: -0.4, tops: [
            0.37, 0.81, 0.82, 1.14, 1.17, 1.18, 1.18, 1.13, 1.13, 1.31, 1.35, 1.36, 1.36, 1.36, 1.35, 1.31, 0.97, 1.01, 1.01, 1.0,
        ])
    }

    /// What a word keeps from him (pt).
    private static let air: CGFloat = 2
    /// How far ahead of his foot his widest clip reaches where it is nearest to the sky's piece, a share of his height: the child's stretch
    /// at the end of the steepest road. `tools/widget-bake/tests/test_drawn_clear_of_sky.py` holds the piece 3 pt from every clip's frames.
    static let widestReach: CGFloat = 0.407

    init(in layout: PlaceholderLayout, at position: Double, isRunning: Bool) {
        let foot: CGPoint = layout.groundPoint(at: position)
        let height: CGFloat = layout.figureHeight
        let outline: Outline = isRunning ? .runner : .walker
        let width: CGFloat = Outline.column * height
        columns = outline.tops.enumerated().map { index, top in
            let left: CGFloat = foot.x + (outline.start + CGFloat(index) * Outline.column) * height
            let ground: CGFloat = min(layout.groundY(at: left), layout.groundY(at: left + width))
            return CGRect(x: left, y: ground - top * height, width: width, height: top * height)
        }
    }

    /// How high his hair comes on the picture.
    var top: CGFloat { columns.map(\.minY).min() ?? .infinity }

    /// What he takes of a room that ends at the height `y`, from side to side; nil: he does not come up into it. (A word's ink ends
    /// 1.5 pt over its room's end, so under it the room is the air.)
    func head(over y: CGFloat) -> ClosedRange<CGFloat>? {
        let over: [CGRect] = columns.filter { $0.minY < y }
        guard let left = over.map(\.minX).min(), let right = over.map(\.maxX).max() else { return nil }
        return (left - Self.air)...(right + Self.air)
    }

    /// Whether a word in `room` would touch him.
    func meets(_ room: CGRect) -> Bool {
        let near: CGRect = room.insetBy(dx: -Self.air, dy: -Self.air)
        return columns.contains { $0.intersects(near) }
    }
}

extension PlaceholderLayout {
    /// Where the sky's piece stands on the moving widget: at `weatherPlace(figureAt:)`, but on a hill so much nearer to the middle that the
    /// sun's light keeps `SceneLinePlaces.gap` from the grass along the path (`SceneLinePlaces.grass`), which the painted scene's hill
    /// does not have. The steepest hill has no such place: there it goes as near as it keeps the same `gap` from him at the road's end,
    /// and a tenth of a point higher, which leaves as much over the grass where it is painted. The words' band leaves no room to go higher.
    /// The living widget's own place is over the grass already (`weatherPlace(side:)`).
    func weatherPlaceOverGrass(figureAt u: Double) -> WeatherPlace {
        let place: WeatherPlace = weatherPlace(figureAt: u)
        guard composition != .living else { return place }
        let room: CGFloat = sunReach + SceneLinePlaces.gap
        let under: CGFloat = room / CGFloat(cos(slopeRadians)) + SceneLinePlaces.grass * figureHeight
        let byGrass: CGFloat = groundStaysUnder(place.center.y + under)
        let byHim: CGFloat = groundPoint(at: 1).x + SceneFigureRoom.widestReach * figureHeight + room
        let x: CGFloat = max(byGrass, byHim)
        guard x < place.center.x else { return place }
        let lift: CGFloat = 0.1
        return WeatherPlace(center: CGPoint(x: x, y: place.center.y - lift), side: place.side)
    }

    /// How far the sun's light is seen from its middle (points): of all a sky's paint, the furthest toward the ground.
    var sunReach: CGFloat { WatercolorSky.sunWidth * WatercolorSky.lightReach * weatherSize }

    /// The height up to which the grass along the path reaches between `left` and `right`.
    func grassTop(from left: CGFloat, to right: CGFloat) -> CGFloat {
        min(groundY(at: left), groundY(at: right)) - SceneLinePlaces.grass * figureHeight
    }

    /// How far to the right the ground line stays at the height `y` or lower; without end on a road that does not climb.
    func groundStaysUnder(_ y: CGFloat) -> CGFloat {
        figureShear < 0 ? groundStart.x + (y - groundStart.y) / figureShear : .infinity
    }
}

extension SkyPiece {
    /// The box of the piece's paint (points): the sun's and the moon's disc with its light (`WatercolorSky.lightReach`), and the clouds'
    /// and the rain's own (`paintRect`).
    var paint: CGRect {
        guard art == .sun || art == .moon else { return paintRect }
        let reach: CGFloat = paintRect.width * WatercolorSky.lightReach
        return CGRect(x: rect.midX - reach, y: rect.midY - reach, width: 2 * reach, height: 2 * reach)
    }

    /// How round the corners of that box are (a radius in points): the light is a disc, the fair cloud a low bank with round ends; the
    /// rain and its cloud may fill theirs. `check_scene_picture.py` holds it against the files.
    var paintCorner: CGFloat {
        switch art {
        case .sun, .moon: paint.height / 2
        case .cloud: paint.height * 0.35
        case .rainCloud, .rain: 0
        }
    }
}
