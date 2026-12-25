import Foundation
import SceneEngine

/// Where the Home Screen widgets' words and the finger's places stand over one picture (25 December 2026, D-UI-25): the line in the
/// band along the top (`SceneLineBand`), the small second line with it, and the column he stands in. Worked out from the layout the
/// picture itself is drawn from, so they follow him on every slope, at every place on the road and on every size of widget.
///
/// Foundation only, so it is checked off the Mac (`SceneLineBandTests`).
public struct SceneLinePlaces: Sendable, Equatable {

    /// Where the small second line ("Tap for why") stands.
    public enum Hint: Sendable, Equatable {
        /// At the right end of the line itself: the medium widget's is wide enough for both, and nothing of the picture reaches into
        /// it.
        case beside
        /// Right under the line, from the same left edge: the small widget's.
        case under
    }

    /// The line: the band's height, from one edge's inset to the other's.
    public let words: CGRect
    /// The small second line's place; nil where his head or the sky's piece has it.
    public let hint: Hint?
    /// Him, for a finger: his column, from the line down to his feet and at least `leastTouch` wide, whole inside the picture.
    public let figure: CGRect

    /// Between the line and the small second line beside it (pt).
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
        let width: CGFloat = max(size.width, 0)
        words = CGRect(x: band.inset, y: band.top, width: max(width - 2 * band.inset, 0), height: band.height)

        if canvas == .systemMedium {
            hint = .beside
        } else {
            let under: CGRect = Self.under(band)
            let taken: [CGRect] = [Self.head(in: layout, at: parameters.position)] + Self.sky(of: parameters, in: layout)
            hint = taken.contains { $0.intersects(under) } ? nil : .under
        }

        let foot: CGPoint = layout.groundPoint(at: parameters.position)
        let columnWidth: CGFloat = min(max(Self.leastTouch, layout.figureSize), width)
        let left: CGFloat = min(max(foot.x - columnWidth / 2, 0), width - columnWidth)
        let bottom: CGFloat = min(foot.y + Self.underFeet, max(size.height, 0))
        figure = CGRect(x: left, y: band.bottom, width: columnWidth, height: max(bottom - band.bottom, 0))
    }

    /// What a touch on the words is: the strip of sky from the picture's top to the last of its lines, from edge to edge. `showsHint`:
    /// the small second line is drawn.
    public func strip(showsHint: Bool) -> CGRect {
        let second: CGFloat = showsHint && hint == .under ? SceneLineBand.hintHeight : 0
        return CGRect(x: 0, y: 0, width: words.maxX + words.minX, height: words.maxY + second)
    }

    /// The room of the small second line under the band.
    static func under(_ band: SceneLineBand) -> CGRect {
        CGRect(x: band.inset, y: band.bottom, width: SceneLineBand.hintWidth, height: SceneLineBand.hintHeight)
    }

    /// The room his head takes at the top of a step, whoever is drawn: the tallest body's hair, his box's width.
    static func head(in layout: PlaceholderLayout, at position: Double) -> CGRect {
        let foot: CGPoint = layout.groundPoint(at: position)
        let reach: CGFloat = layout.figureHeight * CGFloat(SceneLayoutMetrics.figureHeadroom)
        return CGRect(x: foot.x - layout.figureSize / 2, y: foot.y - reach, width: layout.figureSize, height: reach)
    }

    /// The paint of the sky's piece as the picture of `parameters` shows it; nothing on an empty sky.
    static func sky(of parameters: SceneParameters, in layout: PlaceholderLayout) -> [CGRect] {
        guard let weather = parameters.weather, !parameters.sketch.contains(.emptySky) else { return [] }
        return WatercolorSky.pieces(weather, in: layout, figureAt: parameters.position).map(\.paint)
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
