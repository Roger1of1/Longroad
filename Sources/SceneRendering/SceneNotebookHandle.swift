import Foundation

/// What stands on the grass at the foot of the scene Home, under the road (D-UI-30, 26 December 2026;
/// `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, section 2). On an ordinary day no card stands there, and these are all there is,
/// on one line in the ground's own ink: in the middle a short **grabber**, which shows the swipe up that opens the Notebook ("Details"); at the
/// right a small notebook, the **quick note** ("How do you feel?"); and, until the picture has been touched once, one quiet **line** over the
/// grabber that says it can be ("Tap the road, the sky or the person"). Over the grabber and not under it, because it speaks of the picture.
///
/// Where a **card** stands (the sample day's buttons, a focus session's row) there is room for one thing between the road and the card, and the
/// line comes first; once it has done its work the grabber stands in its place. The note's mark is not there: over the sample day the card
/// is what there is to do, and a session is left alone.
///
/// Everything here lies on the grass, clear of the road (`roadDepth`) and of the person, at any text size and on every screen; what has no
/// room there is left out, and the header's button and the swipe remain. A pure rule (Foundation only, tested on Linux); the host measures
/// the card and the line, which is allowed here: they are laid over the picture, and the picture never waits for them.
///
/// The grabber came on 21 November 2026 (`docs/reviews/2026-11-21-ui-plan-scene-home.md`), centred between the road and the card with the two
/// buttons, with a line under it: "Swipe up for the Notebook", and since 25 December the one about the picture (D-UI-29).
public enum SceneNotebookHandle {

    /// The grabber: 36 x 5 pt, fully rounded.
    public static let gripSize = CGSize(width: 36, height: 5)
    /// The least air above and below the line where a card stands under it.
    public static let air: CGFloat = 15
    /// The least air above and below the grabber where a card stands under it.
    public static let gripAir: CGFloat = 12
    /// The line keeps this far inside each edge of the screen.
    public static let sideMargin: CGFloat = 16
    /// How far under the ground line the road reaches, at most, in the child's drawn heights: the coast's path and the rough edge of its
    /// grass, 46.5 of the coast's units where the child is 224.3 tall (`docs/plans/2026-12-25-coast-and-pages.md`, section 3). What stands
    /// here begins under it, so that it lies on grass from the first letter to the last.
    static let roadDepth: CGFloat = 0.21
    /// A tap target's height and the note's width (the platform's least), and the grabber's width beyond the grabber on each side.
    public static let targetHeight: CGFloat = 44
    public static let targetPadding: CGFloat = 18
    /// From the bottom inset up to the middle of the grabber and of the note's mark, where no card stands; a screen without a home indicator
    /// counts as one with `leastInset`, so that a finger on the marks stays off its edge.
    static let markLift: CGFloat = 28
    static let leastInset: CGFloat = 14
    /// From the grabber's middle up to the foot of the line: clear of the grabber's target, so that a finger on the words means the road
    /// they speak of. The line grows upwards with the text size.
    static let captionLift: CGFloat = 25
    /// The note's mark keeps this far inside the screen's trailing edge, as the header's mark over it does.
    public static let noteMargin: CGFloat = 14
    /// What the grabber alone needs over a card.
    static var gripBand: CGFloat { gripSize.height + 2 * gripAir }

    /// What stands under these marks.
    public enum Foot: Equatable, Sendable {
        /// Nothing: Home's ordinary day. `bottomInset` is the screen's (the home indicator's).
        case open(bottomInset: CGFloat)
        /// A card, whose top is here.
        case card(top: CGFloat)
    }

    /// Where the grabber stands, and where it is touched.
    public struct Grabber: Equatable, Sendable {
        /// The grabber's rect.
        public let grip: CGRect
        /// The tap target: `targetHeight` tall, less only where a card leaves less room, centred on the grabber.
        public let target: CGRect
    }

    /// What stands at the foot.
    public struct Placed: Equatable, Sendable {
        /// Nil on a page that pulls nothing up, and where it has no room.
        public var grabber: Grabber?
        /// The line's rect; nil where it is not asked for or does not fit.
        public var caption: CGRect?
        /// The quick note's mark, as large as its target; nil where it is not asked for, and over a card.
        public var note: CGRect?
    }

    /// Where the grass begins from `minX` to `maxX`: under the road there, and under the figure's lowest reach where that is lower (its back
    /// foot under the line on a slope, `SceneGeometry.figureBounds`), so that nothing here stands on the one or over the other.
    public static func grassTop(geometry: SceneGeometry, from minX: CGFloat, to maxX: CGFloat) -> CGFloat {
        let road: CGFloat = max(geometry.groundY(at: minX), geometry.groundY(at: maxX)) + roadDepth * childHeight(geometry.size)
        let figure: CGRect = geometry.figureBounds
        return figure.isNull ? road : max(road, figure.maxY)
    }

    /// The child's drawn height on a screen of `size`, which the coast is drawn to scale with (`SceneLayoutMetrics.FullScreen`).
    private static func childHeight(_ size: CGSize) -> CGFloat {
        min(
            CGFloat(SceneLayoutMetrics.FullScreen.childHeight) * size.height,
            CGFloat(SceneLayoutMetrics.FullScreen.childHeightOfWidth) * size.width
        )
    }

    /// The height of the marks' middle where no card stands, on a screen `height` tall.
    public static func markLine(height: CGFloat, bottomInset: CGFloat) -> CGFloat {
        height - max(bottomInset, leastInset) - markLift
    }

    /// What stands over `foot`; nil for nothing. `hasGrabber`: the page pulls the Notebook up. `hasNote`: it offers the quick note. `caption`:
    /// the line's measured size at the current text size; nil where it is not to show.
    public static func place(
        geometry: SceneGeometry, foot: Foot, hasGrabber: Bool = true, hasNote: Bool = false, caption: CGSize? = nil
    ) -> Placed? {
        let size: CGSize = geometry.size
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }
        switch foot {
        case .open(let bottomInset):
            guard bottomInset.isFinite else { return nil }
            let middle: CGFloat = markLine(height: size.height, bottomInset: bottomInset)
            var placed = Placed()
            if hasGrabber { placed.grabber = grabber(middle: middle, width: size.width, top: middle - targetHeight / 2, bottom: size.height) }
            if hasNote {
                let x: CGFloat = size.width - noteMargin - targetHeight
                placed.note = CGRect(x: x, y: middle - targetHeight / 2, width: targetHeight, height: targetHeight)
            }
            if let words = caption, let line = lineOfWords(words, width: size.width, top: middle - captionLift - words.height),
               line.minY >= grassTop(geometry: geometry, from: line.minX, to: line.maxX) {
                placed.caption = line
            }
            return placed == Placed() ? nil : placed
        case .card(let top):
            guard top.isFinite else { return nil }
            if let words = caption, let line = lineOfWords(words, width: size.width, top: 0) {
                let grass: CGFloat = grassTop(geometry: geometry, from: line.minX, to: line.maxX)
                if top - grass >= line.height + 2 * air {
                    return Placed(caption: line.offsetBy(dx: 0, dy: (grass + top - line.height) / 2))
                }
            }
            guard hasGrabber else { return nil }
            let reach: CGFloat = targetWidth(on: size.width) / 2
            let grass: CGFloat = grassTop(geometry: geometry, from: size.width / 2 - reach, to: size.width / 2 + reach)
            guard top - grass >= gripBand else { return nil }
            return Placed(grabber: grabber(middle: (grass + top) / 2, width: size.width, top: grass, bottom: top))
        }
    }

    /// `words` in the middle of a screen `width` wide; nil where they do not fit between its margins, or have no size.
    private static func lineOfWords(_ words: CGSize, width: CGFloat, top: CGFloat) -> CGRect? {
        guard words.width > 0, words.height > 0, words.width <= width - 2 * sideMargin else { return nil }
        return CGRect(x: (width - words.width) / 2, y: top, width: words.width, height: words.height)
    }

    private static func targetWidth(on width: CGFloat) -> CGFloat {
        min(gripSize.width + 2 * targetPadding, width)
    }

    /// The grabber about `middle`, its target no higher than `top` and no lower than `bottom`.
    private static func grabber(middle: CGFloat, width: CGFloat, top: CGFloat, bottom: CGFloat) -> Grabber {
        let grip = CGRect(x: (width - gripSize.width) / 2, y: middle - gripSize.height / 2, width: gripSize.width, height: gripSize.height)
        let height: CGFloat = min(targetHeight, bottom - top)
        let target = CGRect(x: (width - targetWidth(on: width)) / 2, y: middle - height / 2, width: targetWidth(on: width), height: height)
        return Grabber(grip: grip, target: target)
    }
}
