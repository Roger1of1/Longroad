import Foundation

/// The Notebook's handle on the scene Home (21 November 2026; the lead's decision on Roger's look at the gaps of 20-21 November,
/// `docs/reviews/2026-11-21-ui-plan-scene-home.md`; the design source is `docs/specs/ui-mocks/product-v3`, `comp=b`): the Notebook,
/// where every number lives, opened only from a small header button or an unannounced swipe up. The handle shows the swipe: a short
/// grabber in the ground's own ink and, until the person has opened the Notebook a few times, one quiet line under it ("Swipe up for
/// the Notebook"), on the sand between the ground line and the strip, centred in that band with equal air above and below. Until
/// 1 December 2026 the band started under the ground notes (Recovery, Day so far), which left the scene Home that day (D-UI-23).
///
/// Where it goes and how much of it shows is this pure rule (Foundation only, tested on Linux); the host measures the foot, which
/// is allowed here: the handle is an overlay, not the picture, and the picture never waits for it.
/// - **full**: the band holds the grabber, 7 pt, the caption and `air` above and below, and the caption fits on one line inside
///   the side margins;
/// - **grip**: the grabber alone, with `gripAir` above and below (a large text size, a focus session's taller foot, or the
///   caption's life is over);
/// - **none**: not even that (at the largest text sizes the strip comes up over the ground): the header's button and the swipe
///   remain.
public enum SceneNotebookHandle {

    /// How much of the handle shows.
    public enum Mode: String, Sendable, CaseIterable, Equatable {
        case full
        case grip
        case none
    }

    /// The grabber: 36 x 5 pt, fully rounded.
    public static let gripSize = CGSize(width: 36, height: 5)
    /// From the grabber to the caption.
    public static let gripToCaption: CGFloat = 7
    /// The least air above and below the grabber and its caption. 15, not the prototype's 16: chosen on 21 November 2026, when
    /// both ground notes stood at their lowest on a flat road (52 pt under the line) and the ground's room over the foot (112 pt)
    /// left a band of 60 pt on the 375 x 667 and 390 x 844 pt screens. Without the notes (1 December 2026) the band is that room,
    /// less what the figure's feet reach under the road's low end, and the whole handle stands in it with far more air.
    public static let air: CGFloat = 15
    /// The least air above and below the grabber alone.
    public static let gripAir: CGFloat = 12
    /// The tap target's height (the platform's least), and its width beyond the content on each side.
    public static let targetHeight: CGFloat = 44
    public static let targetPadding: CGFloat = 18
    /// The caption keeps this far inside each edge of the screen.
    public static let sideMargin: CGFloat = 16
    /// How many openings of the Notebook teach the swipe: the caption shows until the person has opened it this many times, by any
    /// route; then only the grabber remains.
    public static let opensBeforeQuiet: Int = 3
    /// The band the grabber alone needs.
    public static var gripBand: CGFloat { gripSize.height + 2 * gripAir }

    /// Where the handle stands.
    public struct Placed: Equatable, Sendable {
        public let mode: Mode
        /// The grabber's rect (zero size when `mode` is `.none`).
        public let grip: CGRect
        /// The caption's rect, in `.full` only.
        public let caption: CGRect?
        /// The tap target: `targetHeight` tall (less only where the band is lower), centred on the content.
        public let target: CGRect

        static let nothing = Placed(mode: .none, grip: .zero, caption: nil, target: .zero)
    }

    /// Whether the caption still shows after `opens` openings of the Notebook. The host decides it when Home comes into sight, never
    /// while the person is looking at it.
    public static func showsCaption(afterOpens opens: Int) -> Bool {
        opens < opensBeforeQuiet
    }

    /// The top of the handle's band: the road's low end, or the figure's lowest reach where that is lower on the screen (its back
    /// foot under the line on a slope, `SceneGeometry.figureBounds`), so the handle never stands over the figure. The ground line
    /// itself runs lower still toward one edge of the screen; over the handle, in the middle, it is higher than the road's low end.
    public static func bandTop(geometry: SceneGeometry) -> CGFloat {
        let ground: CGFloat = max(geometry.groundStart.y, geometry.groundEnd.y)
        let figure: CGRect = geometry.figureBounds
        return figure.isNull ? ground : max(ground, figure.maxY)
    }

    /// The handle in the band from `bandTop` to `footTop` on a screen `width` wide. `caption`: the caption's measured size at the
    /// current text size, or nil where it is not to show (its life is over, or an accessibility text size).
    public static func place(bandTop: CGFloat, footTop: CGFloat, width: CGFloat, caption: CGSize?) -> Placed {
        guard bandTop.isFinite, footTop.isFinite, width.isFinite, width > 0 else { return .nothing }
        let band: CGFloat = footTop - bandTop
        let mode: Mode = self.mode(band: band, width: width, caption: caption)
        let content: CGFloat
        let contentWidth: CGFloat
        switch mode {
        case .none:
            return .nothing
        case .full:
            let words: CGSize = caption ?? .zero
            content = gripSize.height + gripToCaption + words.height
            contentWidth = max(gripSize.width, words.width)
        case .grip:
            content = gripSize.height
            contentWidth = gripSize.width
        }
        let middle: CGFloat = bandTop + band / 2
        let top: CGFloat = middle - content / 2
        let grip = CGRect(x: (width - gripSize.width) / 2, y: top, width: gripSize.width, height: gripSize.height)
        var captionRect: CGRect?
        if mode == .full, let words = caption {
            captionRect = CGRect(x: (width - words.width) / 2, y: grip.maxY + gripToCaption, width: words.width, height: words.height)
        }
        let targetWidth: CGFloat = min(contentWidth + 2 * targetPadding, width)
        let targetHeight: CGFloat = min(self.targetHeight, band)
        let target = CGRect(x: (width - targetWidth) / 2, y: middle - targetHeight / 2, width: targetWidth, height: targetHeight)
        return Placed(mode: mode, grip: grip, caption: captionRect, target: target)
    }

    /// The mode for a band `band` tall: the whole handle where it and its air fit and the caption fits one line, else the grabber
    /// where it and its air fit, else nothing.
    static func mode(band: CGFloat, width: CGFloat, caption: CGSize?) -> Mode {
        if let words = caption, words.width <= width - 2 * sideMargin,
            band >= gripSize.height + gripToCaption + words.height + 2 * air {
            return .full
        }
        return band >= gripBand ? .grip : .none
    }
}
