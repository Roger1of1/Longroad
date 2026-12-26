import Foundation

/// Where the scene Home's text column stands over the picture: the date, a notification's landing card, the words and what stands
/// under them, set under the status bar. Pure geometry in points (Foundation only, checked on Linux): the host
/// measures the column and the strip at the foot and passes their real edges (20 November 2026, outside review A-1: nothing is
/// guessed); where the figure reaches is the picture's own (`SceneGeometry.figureZones`, from `FigureReach`, measured over every
/// frame Release draws).
///
/// - **On the picture** while the column's measured bottom stays `figureClearance` above the figure's highest reach (`clearsFigure`).
///   The composition keeps the figure under 0.29 of the height and the sky's piece under a quarter of it
///   (`SceneLayoutMetrics.FullScreen.topClearY`, `skyTopY`), so at the usual text sizes the column always stands there.
/// - **In a scroll view** where it would come down onto the figure (a large text size, a three-line verdict on a small screen, a
///   landing card): the column scrolls in a view that ends `figureClearance` above the figure, and never under the strip
///   (`scrollBottom`). No word is laid over the figure at any text size (26 November 2026; Roger, on his phone: the words over the
///   figure spoiled the reading).
///
/// Until 1 December 2026 this was the fallback of the four notes' placement (`SceneAnnotationLayout`: Energy, You today, Recovery
/// and Day so far on the picture, and their list under the verdict when they had no clear place). Roger removed the notes from the
/// scene Home that day (D-UI-23); the rule for the text column is the one the notes' layout kept for it.
public struct SceneTextColumn: Sendable, Equatable {

    /// How the host sets the column.
    public enum Placement: String, Sendable, Equatable {
        /// Under the status bar, on the picture: the column ends above the figure.
        case onPicture
        /// In a scroll view that ends above the figure (`scrollBottom`): on the picture it would come down onto the figure.
        case scrolls
    }

    /// The least air between the text and where the figure's frames reach.
    public static let figureClearance: CGFloat = 8

    /// The column's measured bottom, in the screen's points (the status bar's inset, the column's top air and its measured height).
    public let textBottom: CGFloat
    /// The measured top of what stands at the foot: the strip, or a focus session's card over it.
    public let stripTop: CGFloat
    /// Where the figure's frames reach (`SceneGeometry.figureZones`).
    public let figureZones: [CGRect]

    public init(textBottom: CGFloat, stripTop: CGFloat, figureZones: [CGRect]) {
        self.textBottom = textBottom
        self.stripTop = stripTop
        self.figureZones = figureZones
    }

    /// The column over the picture of `geometry`, between its measured bottom (`textBottom`) and the measured top of the foot
    /// (`stripTop`), both in the screen's points.
    public init(geometry: SceneGeometry, textBottom: CGFloat, stripTop: CGFloat) {
        self.init(textBottom: textBottom, stripTop: stripTop, figureZones: geometry.figureZones)
    }

    /// The lowest a word may come down to over the figure: its highest reach less `figureClearance`; nil where nothing of the
    /// figure is drawn.
    public var figureTop: CGFloat? {
        Self.figureTop(figureZones: figureZones)
    }

    /// Whether the column ends above the figure (`figureTop`), with a hundredth of a point for rounding; always where there is no
    /// figure.
    public var clearsFigure: Bool {
        guard let figureTop else { return true }
        return textBottom <= figureTop + 0.01
    }

    /// On the picture where the column clears the figure, else in a scroll view.
    public var placement: Placement {
        clearsFigure ? .onPicture : .scrolls
    }

    /// Where the column's scroll view ends, in the screen's points (`scrollBottom(figureZones:stripTop:)`).
    public var scrollBottom: CGFloat {
        Self.scrollBottom(figureZones: figureZones, stripTop: stripTop)
    }

    /// The figure's highest reach less `figureClearance`; nil for no zones.
    public static func figureTop(figureZones: [CGRect]) -> CGFloat? {
        figureZones.map(\.minY).min().map { $0 - figureClearance }
    }

    /// Where the column's scroll view ends, in the screen's points: `figureClearance` above the figure's highest reach, never
    /// under the top of the strip at the foot (`stripTop`), never above the screen's top. Before 26 November 2026 the list it
    /// grew from ran down to the strip, over the figure, on a veil.
    public static func scrollBottom(figureZones: [CGRect], stripTop: CGFloat) -> CGFloat {
        let top: CGFloat = figureTop(figureZones: figureZones) ?? stripTop
        return max(min(top, stripTop), 0)
    }
}
