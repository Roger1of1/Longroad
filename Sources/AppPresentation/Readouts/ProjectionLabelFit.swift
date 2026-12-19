import Foundation

/// Where the value at the end of a dashed projection goes ("~9,100" / "约 9,100": the steps today's pace leads to by bedtime), on
/// the Notebook hub's road card (`NotebookHubRoadLine`) and the Day so far page's chart (`StepsChart`). The rule is pure; the
/// views measure the label and draw (U-8, Roger on 20 November 2026: "约 9,100" ran past the hub's card in Chinese, because the
/// room beside the line was a guess, 70 pt scaled with the text, and the label did not know how much of the card was left).
///
/// - **Beside the end** when the line keeps at least `minimumPlotShare` of the width: the plot takes what the label and the gap
///   leave, so the label always ends inside the drawing's frame, whatever its language and text size.
/// - **Over the end**, on a line of its own, when it does not: the plot takes the whole width less `endAllowance` (the end's
///   ring), and the label's trailing edge is at the frame's trailing edge, over the ring. The number is never cut or shrunk.
/// - **Calm:** the room is the wider of the label and a five-digit `reference` label in the same face (the digits are
///   monospaced), so the plot does not move when the projection crosses from 9,999 to 10,000 between refreshes. Only a
///   six-digit projection would widen it.
public enum ProjectionLabelFit {

    /// The least share of the width the plot keeps with the label beside it; below it the label goes over the end.
    public static let minimumPlotShare: Double = 0.5
    /// A five-digit count, the reference label's number: the widest a day's projection usually gets.
    public static let referenceSteps: Int = 88_888

    public enum Placement: Sendable, Equatable {
        /// The label follows the line's end on the same height, `gap` after it.
        case beside
        /// The label is on a line of its own over the line's end.
        case above
    }

    public struct Fit: Sendable, Equatable {
        public let placement: Placement
        /// The plot's width: the line's end is at its trailing edge.
        public let plotWidth: Double
        /// The room kept for the label (beside: after the plot and the gap; above: the frame's trailing edge is the label's).
        public let labelRoom: Double

        public init(placement: Placement, plotWidth: Double, labelRoom: Double) {
            self.placement = placement
            self.plotWidth = plotWidth
            self.labelRoom = labelRoom
        }

        /// Where the label's leading edge goes, for a label `width` wide: `gap` after the plot beside it; over the end, so that
        /// its trailing edge is the frame's (`frameWidth`), and never before the frame's leading edge.
        public func labelLeading(width: Double, frameWidth: Double, gap: Double) -> Double {
            switch placement {
            case .beside: plotWidth + gap
            case .above: max(0, frameWidth - width)
            }
        }
    }

    /// The fit for a frame `width` wide (the plot and its label; a chart's leading axis inset is not part of it): `labelWidth`
    /// and `referenceWidth` are the label's and the reference label's ideal widths, `gap` the paper between the line's end and
    /// the label beside it, `endAllowance` the room the end's ring takes past the plot when the label is over it.
    public static func fit(width: Double, labelWidth: Double, referenceWidth: Double, gap: Double, endAllowance: Double) -> Fit {
        let frame: Double = finite(width)
        let room: Double = max(finite(labelWidth), finite(referenceWidth))
        let besidePlot: Double = frame - finite(gap) - room
        if frame > 0, besidePlot >= minimumPlotShare * frame {
            return Fit(placement: .beside, plotWidth: besidePlot, labelRoom: room)
        }
        return Fit(placement: .above, plotWidth: max(0, frame - finite(endAllowance)), labelRoom: room)
    }

    /// How far a value beside the line's end reaches past the plot: over its top and under its bottom, for a value
    /// `valueHeight` tall centred `centreY` from the plot's top in a plot `plotHeight` tall. The drawing's frame grows by as much,
    /// so the value stays inside it (the end is near the plot's top whenever the projection is the day's highest number).
    public static func overhang(valueHeight: Double, centreY: Double, plotHeight: Double) -> (top: Double, bottom: Double) {
        let half: Double = finite(valueHeight) / 2
        let centre: Double = centreY.isFinite ? centreY : 0
        return (max(0, half - centre), max(0, centre + half - finite(plotHeight)))
    }

    /// A measured length as a length: not finite or negative reads 0.
    private static func finite(_ value: Double) -> Double {
        value.isFinite ? max(0, value) : 0
    }
}
