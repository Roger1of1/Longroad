import Foundation

/// The Notebook's handle on the scene Home (21 November 2026; the lead's decision on Roger's look at the gaps of 20-21 November,
/// `docs/reviews/2026-11-21-ui-plan-scene-home.md`; the design source is `docs/specs/ui-mocks/product-v3`, `comp=b`): a short grabber in
/// the ground's own ink, on the sand between the ground line and the foot's card, centred in that band with equal air above and
/// below. It shows the swipe up that opens the Notebook, where every number lives. Until 1 December 2026 the band started under the
/// ground notes (Recovery, Day so far), which left the scene Home that day (D-UI-23); until 25 December 2026 a line under the grabber
/// said "Swipe up for the Notebook" for the first three openings (D-UI-25: the key row and the header's "Details" say it better).
///
/// Where it goes is this pure rule (Foundation only, tested on Linux); the host measures the foot, which is allowed here: the handle
/// is an overlay, not the picture, and the picture never waits for it. A band that does not hold the grabber with `gripAir` above and
/// below holds nothing (at the largest text sizes the card comes up over the ground): the header's button and the swipe remain.
public enum SceneNotebookHandle {

    /// The grabber: 36 x 5 pt, fully rounded.
    public static let gripSize = CGSize(width: 36, height: 5)
    /// The least air above and below the grabber.
    public static let gripAir: CGFloat = 12
    /// The tap target's height (the platform's least), and its width beyond the grabber on each side.
    public static let targetHeight: CGFloat = 44
    public static let targetPadding: CGFloat = 18
    /// The band the grabber needs.
    public static var gripBand: CGFloat { gripSize.height + 2 * gripAir }

    /// Where the handle stands.
    public struct Placed: Equatable, Sendable {
        /// The grabber's rect.
        public let grip: CGRect
        /// The tap target: `targetHeight` tall (less only where the band is lower), centred on the grabber.
        public let target: CGRect
    }

    /// The top of the handle's band: the road's low end, or the figure's lowest reach where that is lower on the screen (its back
    /// foot under the line on a slope, `SceneGeometry.figureBounds`), so the handle never stands over the figure. The ground line
    /// itself runs lower still toward one edge of the screen; over the handle, in the middle, it is higher than the road's low end.
    public static func bandTop(geometry: SceneGeometry) -> CGFloat {
        let ground: CGFloat = max(geometry.groundStart.y, geometry.groundEnd.y)
        let figure: CGRect = geometry.figureBounds
        return figure.isNull ? ground : max(ground, figure.maxY)
    }

    /// The handle in the band from `bandTop` to `footTop` on a screen `width` wide; nil where the band does not hold it.
    public static func place(bandTop: CGFloat, footTop: CGFloat, width: CGFloat) -> Placed? {
        guard bandTop.isFinite, footTop.isFinite, width.isFinite, width > 0 else { return nil }
        let band: CGFloat = footTop - bandTop
        guard band >= gripBand else { return nil }
        let middle: CGFloat = bandTop + band / 2
        let grip = CGRect(
            x: (width - gripSize.width) / 2, y: middle - gripSize.height / 2, width: gripSize.width, height: gripSize.height
        )
        let targetWidth: CGFloat = min(gripSize.width + 2 * targetPadding, width)
        let targetHeight: CGFloat = min(self.targetHeight, band)
        let target = CGRect(x: (width - targetWidth) / 2, y: middle - targetHeight / 2, width: targetWidth, height: targetHeight)
        return Placed(grip: grip, target: target)
    }
}
