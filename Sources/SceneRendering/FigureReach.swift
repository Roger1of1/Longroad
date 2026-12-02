import Foundation
import SceneEngine

/// Where the figure's drawn frames reach round its ground point: the space the scene Home keeps its words off (26 November 2026).
/// Since 1 December 2026, when the notes left the scene Home (D-UI-23), that is the text column (`SceneTextColumn`) and the Notebook's
/// handle (`SceneNotebookHandle.bandTop`); the bands below were cut for the notes beside and under the figure.
///
/// Roger, on his phone: the notes on the picture stood over the figure and spoiled the reading. The notes' placement kept its words
/// off a box only 0.2 of the figure's height either side of the feet (plus 10 pt), and the figure's own note, "You, today", was
/// not held to it at all. What the figure really draws reaches further: its arms swing up to 0.48 of its height ahead and 0.37
/// behind, a hand rises to 1.24 of its height, the older man's cane goes 0.62 ahead, and the feet go 0.09 under the ground point on
/// a slope. So the reach is measured, as a silhouette.
///
/// - **Measured, not guessed.** `tools/figure-rig/app-probe/run.sh check` (`checkFigureReach`) plays every frame Release draws on
///   Home for each body (the child with the child's packs and with none, the grown-up, the older man), on the four slope tiers,
///   through every posture and every change between two of them (the sitting down and the getting up included), across the
///   energy bands and recovering, and holds this table to the strips it draws: no frame outside it, and no band more than 0.03 of
///   the height wider than its widest frame. The probe prints the table it measures, as Swift.
/// - **Bands of height.** The sides are kept band by band (`bandHeight` of the height each, from the ground point up): what
///   reaches out at the hands' height does not push away a note beside the head. Band 0 is what lies under the ground point (the
///   back foot on a slope), kept apart from the front foot over it, so that the notes under the line ahead of the figure are not
///   held off by a stride that never reaches down there; the last band holds everything over its foot.
/// - **Two groups of postures, four slopes.** Upright (standing, walking, running) and seated (resting, reading), each with the
///   changes into it; and each slope tier apart, because the ground rises or falls ahead of the figure: on a steep road nothing
///   is drawn at the feet's height far ahead (it would be inside the hill), where on the flat a stride is, and on Go's downhill
///   (since SceneEngine 3.14.0) the front foot reaches under the ground point. The table is
///   `FigureReach+Measured.swift`, written from the probe's output.
/// - **Not held:** the stretch after a focus session (the arms out and overhead for about 3 s, up to 1.25 of the height and 0.46
///   ahead), which plays while the session's summary sheet covers most of the picture.
/// - Shares of the body's own standing height (`SceneGeometry.figureHeight`), ahead being the way it walks (to the right, up an
///   uphill and down Go's downhill).
public struct FigureReach: Sendable, Equatable {

    /// The postures whose frames share a reach.
    public enum Group: String, Sendable, CaseIterable {
        case upright
        case seated

        public init(_ posture: Posture) {
            switch posture {
            case .resting, .reading: self = .seated
            case .standing, .walking, .running: self = .upright
            }
        }
    }

    /// The highest paint over the ground point, and the lowest under it.
    public let up: Double
    public let down: Double
    /// How far the paint reaches ahead of the ground point and behind it in each band, from under the ground point up
    /// (`bandCount` each).
    public let ahead: [Double]
    public let behind: [Double]

    /// A band's height, as a share of the standing height.
    public static let bandHeight: Double = 0.1
    /// The bands: under the ground point (band 0), then 0.1 of the height each from the ground point to 1.2, and the last over that.
    public static let bandCount: Int = 14

    public init(up: Double, down: Double, ahead: [Double], behind: [Double]) {
        self.up = up
        self.down = down
        self.ahead = Self.banded(ahead)
        self.behind = Self.banded(behind)
    }

    /// `values` as exactly `bandCount` bands: a short list goes on with its last value, a long one is cut.
    private static func banded(_ values: [Double]) -> [Double] {
        let fill: Double = values.last ?? 0
        return (0..<bandCount).map { $0 < values.count ? values[$0] : fill }
    }

    /// The band a height (a share of the standing height over the ground point) falls in: 0 under the ground point.
    public static func band(at height: Double) -> Int {
        guard height.isFinite, height >= 0 else { return 0 }
        // A hair over the quotient, so that 1.2 / 0.1 (11.999…) is the band that starts at 1.2.
        let above = Int((height / bandHeight + 1e-9).rounded(.down))
        return min(1 + above, bandCount - 1)
    }

    /// The zones in points of a figure `height` points tall whose ground point is `ground`: one rect a band, from the top down,
    /// each from where the band begins to where it ends; band 0 from the paint's lowest up to the ground point, the band `up` lies
    /// in up to the paint's highest.
    public func zones(ground: CGPoint, height: CGFloat) -> [CGRect] {
        guard height.isFinite, height > 0, ground.x.isFinite, ground.y.isFinite, up > 0 else { return [] }
        var zones: [CGRect] = []
        for band in (0...Self.band(at: up)).reversed() {
            let lower: Double = band == 0 ? -down : Double(band - 1) * Self.bandHeight
            let upper: Double = band == 0 ? 0 : band == Self.bandCount - 1 ? up : min(Double(band) * Self.bandHeight, up)
            guard upper > lower else { continue }
            let left: CGFloat = ground.x - CGFloat(behind[band]) * height
            let top: CGFloat = ground.y - CGFloat(upper) * height
            zones.append(CGRect(
                x: left, y: top, width: CGFloat(ahead[band] + behind[band]) * height, height: CGFloat(upper - lower) * height
            ))
        }
        return zones
    }

    /// The reach of the body `bodyID` (nil: the reference, the child) in `posture` on a road of `slope`. A body the table does
    /// not hold gets the widest row of its group on that slope in every band, which errs wide, never over the figure.
    public static func of(bodyID: String?, posture: Posture, slope: SlopeTier) -> FigureReach {
        let group = Group(posture)
        if let row = measured[bodyID ?? reference]?[group]?[slope] { return row }
        return widest(group, slope)
    }

    /// Every band of every body's row in `group` on `slope` at its widest.
    static func widest(_ group: Group, _ slope: SlopeTier) -> FigureReach {
        let rows: [FigureReach] = measured.values.compactMap { $0[group]?[slope] }
        func most(_ value: (FigureReach) -> Double) -> Double { rows.map(value).max() ?? 0 }
        return FigureReach(
            up: most(\.up), down: most(\.down),
            ahead: (0..<bandCount).map { band in most { $0.ahead[band] } },
            behind: (0..<bandCount).map { band in most { $0.behind[band] } }
        )
    }

    /// The table's key for the reference body (the child, the illustrator's first PSD).
    static let reference = "reference"
}
