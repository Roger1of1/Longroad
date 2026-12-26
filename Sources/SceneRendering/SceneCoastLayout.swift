import Foundation
import SceneEngine

/// Where the coast stands in a picture, and how far each of its layers has gone when the road has gone back a given way
/// (25 December 2026; docs/plans/2026-12-25-coast-and-pages.md, section 3.1).
///
/// The path's walking line is the picture's own ground line (`PlaceholderLayout`), so everything placed by that line stays where it
/// is. The path and the grass lean with the road, the dunes `Strip.lean` of it, each about the ground point he stands on: a shear, so
/// that upright edges stay upright, as his drawings are bent for the slope (`SceneFrameGround`). The bay is level whatever the road
/// does; on the scene Home it hangs from the screen's top, in a close-up it stands on the walking line's height.
///
/// Pure arithmetic: which picture lies where; `WatercolorCoast` draws them, and the probe composes them off the Mac.
struct SceneCoastLayout: Sendable, Equatable {
    /// One layer: copies of its picture side by side, moved and leaned as one (points).
    struct Row: Sendable, Equatable {
        /// One copy's size, and how many copies there are: enough to fill the picture wherever the road is.
        let length: CGFloat
        let depth: CGFloat
        let copies: Int
        /// Whether every second copy is mirrored: the bay's, whose two ends do not meet.
        let mirrors: Bool
        /// How far its lowest colour runs on under it.
        let deep: CGFloat
        /// Where its first copy begins before the road has moved, and how far it moves for each point the road does.
        let start: CGFloat
        let speed: CGFloat
        /// The height of its top edge at the picture's left side, and how far that falls for each point across (climbing: below 0).
        let top: CGFloat
        let fall: CGFloat
        /// Whether any of it lies in the picture: in a close-up the ground can lie under the picture's foot.
        let isInSight: Bool

        /// How far it moves until it looks the same again.
        var period: CGFloat { mirrors ? 2 * length : length }

        /// Where the first copy's top left corner is once the road has gone back `gone` points: at the picture's left side or up to a
        /// period to the left of it, on the top edge's line.
        func corner(gone: CGFloat) -> CGPoint {
            let place: CGFloat = start - gone * speed
            let x: CGFloat = place - (place / period).rounded(.up) * period
            return CGPoint(x: x, y: topEdge(at: x))
        }

        /// The height of its top edge at `x`.
        func topEdge(at x: CGFloat) -> CGFloat { top + fall * x }
    }

    let bay: Row
    let dunes: Row
    let path: Row
    let bank: Row
    /// Where the sea meets the sky, as a share of the picture's height: the night falls to it, and the evening glows brightest there.
    let horizon: Double

    /// The least the lighthouse begins ahead of him, a share of the width. On the last part of his road he would stand before it at
    /// `BayPlace.towerAt`, and none of his drawings reaches this far (`SceneCoastLayoutTests`).
    static let towerAhead: Double = 0.25

    /// The coast in `layout`, for a figure standing at `position`. `began`: where he stood when the picture appeared
    /// (`SceneFigurePlayer.began`; nil, `position`): the lighthouse begins ahead of that place, so the bay stays where it is when the
    /// day's steps move him on. `tower`: where across the picture the lighthouse stands before the road has moved, a share of the width;
    /// nil, Home's place.
    init(table: SceneCoastTable, layout: PlaceholderLayout, position: Double, began: Double? = nil, tower: Double? = nil) {
        let unit: CGFloat = layout.figureHeight * CGFloat(table.unit / table.child)
        let width: CGFloat = layout.size.width
        let stand: CGPoint = layout.groundPoint(at: position)

        let place: SceneCoastTable.BayPlace = table.bayPlace
        let ahead: CGFloat = layout.groundPoint(at: began ?? position).x + width * CGFloat(Self.towerAhead)
        let lighthouse: CGFloat = tower.map { width * CGFloat($0) } ?? max(width * CGFloat(place.towerAt), ahead)
        let hangs: Bool = layout.composition == .fullScreen
        let bayLength: CGFloat = CGFloat(table.bay.length) * unit
        bay = Row(
            length: bayLength, depth: CGFloat(table.bay.depth) * unit, copies: Self.copies(width, length: bayLength, period: 2 * bayLength),
            mirrors: true, deep: 0, start: lighthouse - CGFloat(place.tower) * unit,
            speed: CGFloat(table.bay.speed), top: hangs ? 0 : min(stand.y - CGFloat(place.overGround) * unit, 0), fall: 0,
            isInSight: true
        )
        let sea: CGFloat = bay.top + CGFloat(place.horizon) * unit
        horizon = layout.size.height > 0 ? min(max(Double(sea / layout.size.height), 0.05), 1) : 1

        let slope: CGFloat = layout.figureShear
        let row: (SceneCoastTable.Strip) -> Row = { strip in
            let length: CGFloat = CGFloat(strip.length) * unit
            let fall: CGFloat = slope * CGFloat(strip.lean)
            let top: CGFloat = stand.y + CGFloat(strip.edge) * unit - fall * stand.x
            return Row(
                length: length, depth: CGFloat(strip.depth) * unit, copies: Self.copies(width, length: length, period: length),
                mirrors: false, deep: CGFloat(strip.deep) * unit, start: 0, speed: CGFloat(strip.speed), top: top, fall: fall,
                isInSight: min(top, top + fall * width) < layout.size.height
            )
        }
        dunes = row(table.dunes)
        path = row(table.path)
        bank = row(table.bank)
    }

    /// How many copies fill a picture `width` wide when the first may begin up to a `period` before it; 1 where nothing is drawn.
    private static func copies(_ width: CGFloat, length: CGFloat, period: CGFloat) -> Int {
        guard length > 0, width > 0 else { return 1 }
        return Int(((width + period) / length).rounded(.up))
    }
}

/// The light the coast stands in: which of the baked pictures (`SceneCoastTable`, `lights`) its layers show by day and by night, and how
/// much of the night there is. What is not known is pale (the plan, section 3.3): with no reading of the energy the bay, with none of
/// the recovery the path, the dunes and the grass.
struct SceneCoastLight: Sendable, Equatable {
    /// One layer's pictures: the day's, and the night's that comes over it.
    struct Names: Sendable, Equatable {
        let day: String
        let night: String
    }

    let bay: Names
    let strips: Names
    /// The night's share, 0 to 1 (`SceneDaylight.night`).
    let night: Double

    /// `weather`: the sky's, nil for a sky not known. `knowsRoad`: whether the ground is painted.
    init(weather: Weather?, knowsRoad: Bool, night: Double) {
        bay = weather.map { Names(day: $0.rawValue, night: "\($0.rawValue)-night") } ?? Names(day: "pale", night: "pale-night")
        strips = knowsRoad ? Names(day: (weather ?? .clear).rawValue, night: "night") : Names(day: "pale", night: "pale-night")
        self.night = min(max(night, 0), 1)
    }

    /// Whether the day's pictures show, and the night's.
    var showsDay: Bool { night < 1 }
    var showsNight: Bool { night > 0 }
}
