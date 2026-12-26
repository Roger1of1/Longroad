import Foundation

/// What stands on the ground of the scene Home, between the road and the foot's card (21 November 2026; the lead's decision on Roger's
/// look at the gaps of 20-21 November, `docs/reviews/2026-11-21-ui-plan-scene-home.md`; the design source is
/// `docs/specs/ui-mocks/product-v3`, `comp=b`): a short grabber in the ground's own ink, which shows the swipe up that opens the Notebook,
/// where every number lives; and, until the picture has been touched once, one quiet line under it that says it can be ("Tap the road,
/// the sky or the person"). Centred in the band between the two, with equal air above and below.
///
/// The line under the grabber was "Swipe up for the Notebook" for the first three openings until 25 December 2026, when it went for the
/// key row (D-UI-25), and came back later that day with other words, when the row went (D-UI-29: Home stays as clear as it was;
/// `docs/plans/2026-12-25-coast-and-pages.md`, section 8). On the first screen of a fresh install there is nothing to pull up yet: the
/// line stands there alone, in the grabber's place.
///
/// Where they go, and what gives way first, is this pure rule (Foundation only, tested on Linux); the host measures the foot and the
/// line, which is allowed here: they are laid over the picture, and the picture never waits for them.
/// - **the grabber and the line** where the band holds both with `air` above and below, the line fits between the side margins, and all
///   of it lies on the ground beside the road (`roadDepth`);
/// - **the grabber alone**, with `gripAir` above and below, where the line does not fit (a large text size, a focus session's taller
///   foot) or is not asked for;
/// - **nothing** where not even that fits (at the largest text sizes the card comes up over the ground): the header's button and the
///   swipe remain.
public enum SceneNotebookHandle {

    /// The grabber: 36 x 5 pt, fully rounded.
    public static let gripSize = CGSize(width: 36, height: 5)
    /// From the grabber to the line under it.
    public static let gripToCaption: CGFloat = 7
    /// The least air above and below the grabber with its line, and the line alone.
    public static let air: CGFloat = 15
    /// The least air above and below the grabber alone.
    public static let gripAir: CGFloat = 12
    /// The line keeps this far inside each edge of the screen.
    public static let sideMargin: CGFloat = 16
    /// How far under the ground line the road reaches, at most, in the child's drawn heights: the coast's path and the rough edge of its
    /// grass, 46.5 of the coast's units where the child is 224.3 tall (`docs/plans/2026-12-25-coast-and-pages.md`, section 3). The line
    /// begins under it, so that its words lie on grass from the first letter to the last.
    static let roadDepth: CGFloat = 0.21
    /// The tap target's height (the platform's least), and its width beyond the grabber on each side.
    public static let targetHeight: CGFloat = 44
    public static let targetPadding: CGFloat = 18
    /// The band the grabber alone needs.
    public static var gripBand: CGFloat { gripSize.height + 2 * gripAir }

    /// Where the grabber stands, and where it is touched.
    public struct Grabber: Equatable, Sendable {
        /// The grabber's rect.
        public let grip: CGRect
        /// The tap target: `targetHeight` tall (less only where the band is lower), centred on the grabber; over a line it ends at the
        /// line's top as far as the band has the room, so that a finger on the words means the road they lie on and not the Notebook.
        public let target: CGRect
    }

    /// What stands in the band.
    public struct Placed: Equatable, Sendable {
        /// Nil on a page that pulls nothing up.
        public let grabber: Grabber?
        /// The line's rect; nil where it is not asked for or does not fit.
        public let caption: CGRect?
    }

    /// The top of the band: the road's low end, or the figure's lowest reach where that is lower on the screen (its back
    /// foot under the line on a slope, `SceneGeometry.figureBounds`), so that nothing here stands over the figure. The ground line
    /// itself runs lower still toward one edge of the screen; where the grabber and its line stand, it keeps above them
    /// (`SceneNotebookHandleTests`).
    public static func bandTop(geometry: SceneGeometry) -> CGFloat {
        let ground: CGFloat = max(geometry.groundStart.y, geometry.groundEnd.y)
        let figure: CGRect = geometry.figureBounds
        return figure.isNull ? ground : max(ground, figure.maxY)
    }

    /// What stands between the picture's road and the foot's card, whose top is `footTop`; nil for nothing. `hasGrabber`: the page pulls
    /// the Notebook up. `caption`: the line's measured size at the current text size; nil where it is not to show.
    ///
    /// The ground line is one straight line from edge to edge (D-UI-26), so on a hill it comes down to one end of a long line: where the
    /// road would run into the words there, they are left out.
    public static func place(geometry: SceneGeometry, footTop: CGFloat, hasGrabber: Bool = true, caption: CGSize? = nil) -> Placed? {
        let top: CGFloat = bandTop(geometry: geometry)
        let width: CGFloat = geometry.size.width
        guard let placed = place(bandTop: top, footTop: footTop, width: width, hasGrabber: hasGrabber, caption: caption) else { return nil }
        guard let line = placed.caption else { return placed }
        let road: CGFloat = max(geometry.groundY(at: line.minX), geometry.groundY(at: line.maxX)) + roadDepth * childHeight(geometry.size)
        return line.minY >= road ? placed : place(bandTop: top, footTop: footTop, width: width, hasGrabber: hasGrabber)
    }

    /// The child's drawn height on a screen of `size`, which the coast is drawn to scale with (`SceneLayoutMetrics.FullScreen`).
    private static func childHeight(_ size: CGSize) -> CGFloat {
        min(
            CGFloat(SceneLayoutMetrics.FullScreen.childHeight) * size.height,
            CGFloat(SceneLayoutMetrics.FullScreen.childHeightOfWidth) * size.width
        )
    }

    /// What stands in the band from `bandTop` to `footTop` on a screen `width` wide; nil for nothing.
    static func place(bandTop: CGFloat, footTop: CGFloat, width: CGFloat, hasGrabber: Bool = true, caption: CGSize? = nil) -> Placed? {
        guard bandTop.isFinite, footTop.isFinite, width.isFinite, width > 0 else { return nil }
        let band: CGFloat = footTop - bandTop
        let middle: CGFloat = bandTop + band / 2
        let overCaption: CGFloat = hasGrabber ? gripSize.height + gripToCaption : 0
        if let words = caption, words.width <= width - 2 * sideMargin, band >= overCaption + words.height + 2 * air {
            let top: CGFloat = middle - (overCaption + words.height) / 2
            let line = CGRect(x: (width - words.width) / 2, y: top + overCaption, width: words.width, height: words.height)
            guard hasGrabber else { return Placed(grabber: nil, caption: line) }
            let grabber = grabber(gripTop: top, targetTop: max(line.minY - targetHeight, bandTop), footTop: footTop, width: width)
            return Placed(grabber: grabber, caption: line)
        }
        guard hasGrabber, band >= gripBand else { return nil }
        let grabber = grabber(
            gripTop: middle - gripSize.height / 2, targetTop: max(middle - targetHeight / 2, bandTop), footTop: footTop, width: width
        )
        return Placed(grabber: grabber, caption: nil)
    }

    private static func grabber(gripTop: CGFloat, targetTop: CGFloat, footTop: CGFloat, width: CGFloat) -> Grabber {
        let grip = CGRect(x: (width - gripSize.width) / 2, y: gripTop, width: gripSize.width, height: gripSize.height)
        let targetWidth: CGFloat = min(gripSize.width + 2 * targetPadding, width)
        let height: CGFloat = min(targetHeight, footTop - targetTop)
        return Grabber(grip: grip, target: CGRect(x: (width - targetWidth) / 2, y: targetTop, width: targetWidth, height: height))
    }
}
