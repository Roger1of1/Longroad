import Foundation
import SceneEngine

/// Where the figure's drawn frames reach round its ground point: the space the scene Home keeps its words off (26 November 2026).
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
/// - **Bands of height.** The sides are kept band by band (`bandHeight` of the height each, from the ground up): what reaches out
///   at the hands' height does not push away a note beside the head. Band 0 also holds what lies under the ground point; the last
///   holds everything over its foot.
/// - **Two groups of postures.** Upright (standing, walking, running) and seated (resting, reading), each with the changes into it.
/// - **Not held:** the stretch after a focus session (the arms out and overhead for about 3 s, up to 1.25 of the height and 0.46
///   ahead), which plays while the session's summary sheet covers most of the picture.
/// - Shares of the body's own standing height (`SceneGeometry.figureHeight`), ahead being the way it walks (uphill, to the right).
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
    /// How far the paint reaches ahead of the ground point and behind it in each band, from the ground up (`bandCount` each).
    public let ahead: [Double]
    public let behind: [Double]

    /// A band's height, as a share of the standing height.
    public static let bandHeight: Double = 0.1
    /// The bands: 0.1 of the height each from the ground (band 0 also under it) to 1.2, and the last over that.
    public static let bandCount: Int = 13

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

    /// The band a height (a share of the standing height over the ground point) falls in.
    public static func band(at height: Double) -> Int {
        guard height.isFinite else { return 0 }
        return min(max(Int((height / bandHeight).rounded(.down)), 0), bandCount - 1)
    }

    /// The zones in points of a figure `height` points tall whose ground point is `ground`: one rect a band, from the top down,
    /// each from where the band begins (the paint's lowest, for band 0) to where it ends (the paint's highest, for the band it
    /// reaches into).
    public func zones(ground: CGPoint, height: CGFloat) -> [CGRect] {
        guard height.isFinite, height > 0, ground.x.isFinite, ground.y.isFinite, up > 0 else { return [] }
        var zones: [CGRect] = []
        for band in (0...Self.band(at: up)).reversed() {
            let lower: Double = band == 0 ? -down : Double(band) * Self.bandHeight
            let upper: Double = band == Self.bandCount - 1 ? up : min(Double(band + 1) * Self.bandHeight, up)
            guard upper > lower else { continue }
            let left: CGFloat = ground.x - CGFloat(behind[band]) * height
            let top: CGFloat = ground.y - CGFloat(upper) * height
            zones.append(CGRect(
                x: left, y: top, width: CGFloat(ahead[band] + behind[band]) * height, height: CGFloat(upper - lower) * height
            ))
        }
        return zones
    }

    /// The reach of the body `bodyID` (nil: the reference, the child) in `posture`. A body the table does not hold gets the widest
    /// row of its group in every band, which errs wide, never over the figure.
    public static func of(bodyID: String?, posture: Posture) -> FigureReach {
        let group = Group(posture)
        if let row = measured[bodyID ?? reference]?[group] { return row }
        return widest(group)
    }

    /// Every band of every body's row in `group` at its widest.
    static func widest(_ group: Group) -> FigureReach {
        let rows: [FigureReach] = measured.values.compactMap { $0[group] }
        func most(_ value: (FigureReach) -> Double) -> Double { rows.map(value).max() ?? 0 }
        return FigureReach(
            up: most(\.up), down: most(\.down),
            ahead: (0..<bandCount).map { band in most { $0.ahead[band] } },
            behind: (0..<bandCount).map { band in most { $0.behind[band] } }
        )
    }

    /// The table's key for the reference body (the child, the illustrator's first PSD).
    static let reference = "reference"

    /// The bodies' reach, as the probe measures it (each value rounded up to the next 0.005; the bands up to the one `up` lies
    /// in). Measured on 26 November 2026 at SceneRendering 3.27.0 (`run.sh check-reach` prints it again).
    static let measured: [String: [Group: FigureReach]] = [
        reference: [
            .upright: FigureReach(
                up: 1.240, down: 0.055,
                ahead: [0.390, 0.395, 0.365, 0.335, 0.375, 0.475, 0.475, 0.475, 0.475, 0.435, 0.385, 0.255, 0.105],
                behind: [0.275, 0.350, 0.350, 0.350, 0.275, 0.315, 0.315, 0.315, 0.230, 0.260, 0.260, 0.230, 0.215]
            ),
            .seated: FigureReach(
                up: 1.070, down: 0.055,
                ahead: [0.395, 0.400, 0.365, 0.335, 0.380, 0.390, 0.390, 0.370, 0.370, 0.345, 0.280],
                behind: [0.305, 0.365, 0.365, 0.365, 0.350, 0.315, 0.315, 0.315, 0.215, 0.145, 0.145]
            ),
        ],
        "middle": [
            .upright: FigureReach(
                up: 1.080, down: 0.085,
                ahead: [0.400, 0.435, 0.435, 0.360, 0.375, 0.390, 0.430, 0.430, 0.415, 0.350, 0.225],
                behind: [0.305, 0.310, 0.335, 0.335, 0.240, 0.290, 0.300, 0.300, 0.270, 0.200, 0.200]
            ),
            .seated: FigureReach(
                up: 1.080, down: 0.085,
                ahead: [0.400, 0.440, 0.440, 0.350, 0.385, 0.395, 0.395, 0.385, 0.355, 0.325, 0.200],
                behind: [0.345, 0.345, 0.345, 0.340, 0.305, 0.300, 0.300, 0.300, 0.265, 0.130, 0.130]
            ),
        ],
        "old": [
            .upright: FigureReach(
                up: 1.100, down: 0.090,
                ahead: [0.560, 0.620, 0.620, 0.620, 0.620, 0.620, 0.380, 0.380, 0.370, 0.335, 0.310],
                behind: [0.300, 0.320, 0.325, 0.330, 0.330, 0.270, 0.270, 0.255, 0.255, 0.165, 0.125]
            ),
            .seated: FigureReach(
                up: 1.085, down: 0.090,
                ahead: [0.560, 0.615, 0.615, 0.615, 0.615, 0.615, 0.380, 0.380, 0.370, 0.335, 0.300],
                behind: [0.300, 0.315, 0.325, 0.325, 0.325, 0.270, 0.270, 0.250, 0.240, 0.140, 0.080]
            ),
        ],
    ]
}
