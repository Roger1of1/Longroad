import Foundation
import SceneEngine

/// Where the Home Screen widgets' words and the finger's places stand over one picture (25 December 2026, D-UI-25;
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.1 and 3.13 (b)): the line in the band along the top (`SceneLineBand`),
/// the small second line with it, the column he stands in, and after a touch the word by the sky's piece and the word in the hill.
/// Worked out from the layout the picture itself is drawn from, so they follow him, the sky's piece and the ground line on every slope,
/// at every place on the road and on every size of widget.
///
/// Every room is free: no word meets him, the paint of the sky's piece, the ground line, another word or the picture's edge. The rooms
/// are as wide as the longest word needs (`WidgetWordsWidthTests` holds the words against them).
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

    /// The line at rest: the band's height, from one edge's inset to the other's; beside his hair where a runner's comes up to it.
    public let words: CGRect
    /// The small second line's place; nil where his head or the sky's piece has it.
    public let hint: Hint?
    /// Him, for a finger: his column, from the line down to his feet and at least `leastTouch` wide, whole inside the picture.
    public let figure: CGRect
    /// The line after a touch: `words`, shorter where the word of the sky's piece stands at its end.
    public let answer: CGRect
    /// By the sky's piece; nil on a sky without a reading.
    public let energy: Word?
    /// In the hill, on the side where there is more of it.
    public let recovery: Word
    /// The picture's width (pt).
    private let width: CGFloat

    /// Between the line and what stands beside it (pt): the small second line, a word, a runner's hair.
    public static let hintGap: CGFloat = 8
    /// The narrowest his column gets (pt). He is drawn about 50 wide on the largest small widget; a finger needs 44.
    static let leastTouch: CGFloat = 64
    /// How far his column goes on under his feet (pt), so that a touch on his shoes is one on him.
    static let underFeet: CGFloat = 8

    /// The places over the picture of `parameters`, `size` large in the family `canvas`; nil for a family without a line
    /// (`SceneLineBand`).
    public init?(parameters: SceneParameters, canvas: SceneCanvas, size: CGSize) {
        guard let band = SceneLineBand(canvas: canvas, size: size) else { return nil }
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier)
        let him = SceneFigureRoom(in: layout, at: parameters.position, isRunning: parameters.posture == .running)
        let sky: [SkyPiece] = Self.sky(of: parameters, in: layout)
        width = max(size.width, 0)
        let hair: ClosedRange<CGFloat>? = him.head(over: band.bottom)
        let line: CGRect = Self.line(band, to: width - band.inset, beside: hair)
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
        figure = CGRect(x: left, y: band.bottom, width: columnWidth, height: max(bottom - band.bottom, 0))

        let place: WeatherPlace = layout.weatherPlace(figureAt: parameters.position)
        if sky.isEmpty {
            energy = nil
            answer = line
        } else if canvas == .systemMedium {
            let word: Word = Self.besideTheSky(sky, place: place, him: him, hair: hair, band: band, layout: layout)
            energy = word
            // Only the last of its places is in the line's own band.
            answer = word.room.minY < line.minY + 1 ? Self.line(band, to: word.room.minX - Self.hintGap, beside: hair) : line
        } else {
            energy = Self.overTheSky(place: place, him: him, band: band, layout: layout)
            answer = line
        }
        recovery = Self.inTheHill(band: band, layout: layout)
    }

    /// What a touch on the words is: the strip of sky from the picture's top to the last of its lines, from edge to edge. `showsHint`:
    /// the small second line is drawn.
    public func strip(showsHint: Bool) -> CGRect {
        let second: CGFloat = showsHint && hint == .under ? SceneLineBand.hintHeight : 0
        return CGRect(x: 0, y: 0, width: width, height: words.maxY + second)
    }

    /// The band from its inset to `end`, or the larger part of it beside `hair`. Only a runner's reaches into it, at the top of a steep
    /// road: everyone else's stays under it (`SceneLayoutMetrics.figureHeadroom`).
    private static func line(_ band: SceneLineBand, to end: CGFloat, beside hair: ClosedRange<CGFloat>?) -> CGRect {
        var left: CGFloat = band.inset
        var right: CGFloat = max(end, left)
        if let hair {
            if hair.lowerBound - left > right - hair.upperBound {
                right = max(min(right, hair.lowerBound), left)
            } else {
                left = min(max(left, hair.upperBound), right)
            }
        }
        return CGRect(x: left, y: band.top, width: right - left, height: band.height)
    }

    /// The room of the small second line under the band.
    static func under(_ band: SceneLineBand) -> CGRect {
        CGRect(x: band.inset, y: band.bottom, width: SceneLineBand.hintWidth, height: SceneLineBand.hintHeight)
    }

    /// The sky's piece as the picture of `parameters` shows it; nothing on an empty sky.
    static func sky(of parameters: SceneParameters, in layout: PlaceholderLayout) -> [SkyPiece] {
        guard let weather = parameters.weather, !parameters.sketch.contains(.emptySky) else { return [] }
        return WatercolorSky.pieces(weather, in: layout, figureAt: parameters.position)
    }
}

// MARK: - The two words

extension SceneLinePlaces {

    /// Between a word's room and what is drawn next to it (pt): the ground line, and the sky's piece beside it.
    static let gap: CGFloat = 3

    /// The small widget's: between the band and the sky's piece, at the margin on the piece's side, so right over it. It stands at the
    /// same height in every weather, over the sun's rays, the highest paint there is. Where his head comes up to it (high on the steep
    /// hill, the piece across from him) the room ends short of his hair.
    private static func overTheSky(place: WeatherPlace, him: SceneFigureRoom, band: SceneLineBand, layout: PlaceholderLayout) -> Word {
        let rays: CGFloat = place.center.y - WatercolorSky.sunWidth * WatercolorSky.lightReach * layout.weatherSize
        let bottom: CGFloat = max(rays - 1, band.bottom)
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
    /// he passes there, and lower than the sun sinks at dusk; on its outer side, over the steep hill, as high as the ground line asks.
    ///
    /// Where none is free: over a piece at the right, in the line's own band, which is then shorter (`answer`), as near to the piece as
    /// the longest line and his hair (`hair`: a runner's) leave it. Under one at the left, where the line begins: close under it, and
    /// while the sun fades at dusk it sinks behind the word's top.
    private static func besideTheSky(
        _ sky: [SkyPiece], place: WeatherPlace, him: SceneFigureRoom, hair: ClosedRange<CGFloat>?, band: SceneLineBand,
        layout: PlaceholderLayout
    ) -> Word {
        let paint: CGRect = sky.reduce(CGRect.null) { $0.union($1.paint) }
        let drop: CGFloat = SceneGeometry.sunDrop * layout.weatherSize
        let lowest: CGFloat = sky.map { $0.paint.maxY + ($0.art == .sun ? drop : 0) }.max() ?? paint.maxY
        let width: CGFloat = SceneLineBand.longestEnergyWord * band.wordSize
        let isRight: Bool = place.side > 0
        let leftOfIt: CGFloat = paint.minX - gap - width
        let rightOfIt: CGFloat = paint.maxX + gap

        let height: CGFloat = 18
        let level: CGFloat = place.center.y - height / 2
        let beside = Word(
            room: CGRect(x: isRight ? leftOfIt : rightOfIt, y: level, width: width, height: height), edge: isRight ? .right : .left
        )
        let middle: CGFloat = place.center.x - width / 2
        let under = Word(room: CGRect(x: middle, y: lowest + 1, width: width, height: height), edge: .middle)

        let outerX: CGFloat = isRight ? rightOfIt : leftOfIt
        let ground: CGFloat = min(layout.groundY(at: outerX), layout.groundY(at: outerX + width))
        let outerBottom: CGFloat = min(level + height, ground - gap - 1)
        let outerTop: CGFloat = max(outerBottom - height, band.bottom - 1)
        let outer = Word(
            room: CGRect(x: outerX, y: outerTop, width: width, height: max(outerBottom - outerTop, 0)), edge: isRight ? .left : .right
        )

        let free: Word? = [beside, under, outer].first { isFree($0.room, of: him, band: band, layout: layout) }
        if let free { return free }
        guard isRight else { return Word(room: CGRect(x: middle, y: paint.maxY + 1, width: width, height: height), edge: .middle) }
        let lineEnd: CGFloat = band.inset + SceneLineBand.longestAnswer * band.textSize + hintGap
        let nearest: CGFloat = max(middle, lineEnd, hair?.upperBound ?? 0)
        let x: CGFloat = min(nearest, layout.size.width - band.inset - width)
        return Word(room: CGRect(x: x, y: band.top, width: width, height: band.height), edge: .left)
    }

    /// Whether a word may stand in `room`: high enough for it, inside the picture, under the line, over the ground and beside him.
    private static func isFree(_ room: CGRect, of him: SceneFigureRoom, band: SceneLineBand, layout: PlaceholderLayout) -> Bool {
        guard room.height >= band.wordSize * SceneLineBand.inkHeight, room.minX >= band.inset,
              room.maxX <= layout.size.width - band.inset, room.minY >= band.bottom - 1 else { return false }
        let ground: CGFloat = min(layout.groundY(at: room.minX), layout.groundY(at: room.maxX))
        return room.maxY + gap <= ground && !him.meets(room)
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
        let top: CGFloat = min(ground + gap, bottom)
        return Word(room: CGRect(x: left, y: top, width: width, height: bottom - top), edge: isRight ? .right : .left)
    }
}

// MARK: - What the words keep clear of

/// The room he takes on a widget's picture, whoever is drawn (the clips of `tools/widget-bake`, measured on 25 December 2026): a disc
/// for his head and hair, and under it a column as wide as his box.
struct SceneFigureRoom: Sendable, Equatable {
    /// The head's middle and its reach, with the air a word keeps from the hair.
    private let center: CGPoint
    private let reach: CGFloat
    private let body: CGRect

    /// A head by his height on the picture (`PlaceholderLayout.figureHeight`).
    private struct Head {
        let dx: CGFloat
        let up: CGFloat
        let reach: CGFloat
    }

    /// Walking, standing or seated: the tallest hair is 1.26 of the height over his foot, and 0.46 wide.
    private static let walker = Head(dx: 0.04, up: 1.04, reach: 0.237)
    /// In the air between two steps, his hair flying behind him: up to 1.36 (the grown-up's run).
    private static let runner = Head(dx: 0.05, up: 1.075, reach: 0.327)
    /// No arm comes higher.
    private static let shoulder: CGFloat = 0.82
    private static let air: CGFloat = 2

    init(in layout: PlaceholderLayout, at position: Double, isRunning: Bool) {
        let foot: CGPoint = layout.groundPoint(at: position)
        let height: CGFloat = layout.figureHeight
        let head: Head = isRunning ? Self.runner : Self.walker
        center = CGPoint(x: foot.x + head.dx * height, y: foot.y - head.up * height)
        reach = head.reach * height + Self.air
        let half: CGFloat = layout.figureSize / 2 + Self.air
        body = CGRect(x: foot.x - half, y: foot.y - Self.shoulder * height, width: 2 * half, height: Self.shoulder * height)
    }

    /// How wide his head is over the height `y`; nil: it does not come up to it.
    func head(over y: CGFloat) -> ClosedRange<CGFloat>? {
        let down: CGFloat = max(center.y - y, 0)
        guard down < reach else { return nil }
        let half: CGFloat = (reach * reach - down * down).squareRoot()
        return (center.x - half)...(center.x + half)
    }

    /// Whether `rect` reaches into his room.
    func meets(_ rect: CGRect) -> Bool {
        let dx: CGFloat = max(rect.minX - center.x, center.x - rect.maxX, 0)
        let dy: CGFloat = max(rect.minY - center.y, center.y - rect.maxY, 0)
        return dx * dx + dy * dy < reach * reach || body.intersects(rect)
    }
}

extension SkyPiece {
    /// The box of the piece's paint (points): the sun's and the moon's disc with its rays (`WatercolorSky.lightReach`), which leaves a
    /// margin on its sheet all round, and the cloud's and the rain's own (`paintRect`).
    var paint: CGRect {
        guard art == .sun || art == .moon else { return paintRect }
        let reach: CGFloat = rect.width * WatercolorSky.lightReach
        return CGRect(x: rect.midX - reach, y: rect.midY - reach, width: 2 * reach, height: 2 * reach)
    }
}
