import Foundation
import SceneEngine

/// Where the coast stands in a picture, and how far each of its layers has gone when the road has gone back a given way
/// (25 December 2026; docs/plans/2026-12-25-coast-and-pages.md, section 3.1).
///
/// The path's walking line is the picture's own ground line (`PlaceholderLayout`), so everything placed by that line stays where it
/// is. The path and the grass lean with the road, the dunes `Strip.lean` of it, each about the ground point he stands on: a shear, so
/// that upright edges stay upright, as his drawings are bent for the slope (`SceneFrameGround`). The bay is level whatever the road
/// does; on the scene Home it hangs from the screen's top, at the top of a page it stands on the walking line's height, or lower, so
/// that the whole lighthouse is in the picture.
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

    /// The evening's and the morning's light on the bay, in shares of the picture's height.
    struct Twilight: Sendable, Equatable {
        /// Where the sea meets the sky: it glows brightest there.
        let horizon: Double
        /// Under the horizon the water gives the sky back, and so stays water: where the horizon's gold has turned to the rose of the
        /// sky's middle, and where to the zenith's violet. In gold down to the dunes it looked like sand.
        let rose: Double
        let violet: Double
        /// How far down the night falls from the top, and how much of that way its soft edge takes (`SceneDaylight.nightStops(band:)`).
        let nightTo: Double
        let nightBand: Double
    }

    let bay: Row
    let dunes: Row
    let path: Row
    let bank: Row
    let twilight: Twilight

    /// The least the lighthouse begins ahead of him, a share of the width. On the last part of his road he would stand before it at
    /// `BayPlace.towerAt`, and none of his drawings reaches this far (`SceneCoastLayoutTests`).
    static let towerAhead: Double = 0.28
    /// The least sky over the lighthouse's lantern at the top of a page (points).
    static let overLantern: CGFloat = 8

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
        let onLine: CGFloat = max(stand.y - CGFloat(place.overGround) * unit, Self.overLantern - CGFloat(place.lantern) * unit)
        let bayLength: CGFloat = CGFloat(table.bay.length) * unit
        bay = Row(
            length: bayLength, depth: CGFloat(table.bay.depth) * unit, copies: Self.copies(width, length: bayLength, period: 2 * bayLength),
            mirrors: true, deep: 0, start: lighthouse - CGFloat(place.tower) * unit,
            speed: CGFloat(table.bay.speed), top: hangs ? 0 : min(onLine, 0), fall: 0, isInSight: true
        )
        let sea: CGFloat = bay.top + CGFloat(place.horizon) * unit
        let horizon: Double = layout.size.height > 0 ? min(max(Double(sea / layout.size.height), 0.05), 1) : 1
        // On the scene Home the night falls down to the sea, as over the painted sky, and the water has the rest of the screen to go
        // over in. At the top of a page the sky is a low strip: falling to the sea, the night would come as a dark band over a light
        // picture; it dims the whole of it, the top a little more. And the strip of sea is low too, so the water goes over sooner.
        twilight = hangs
            ? Twilight(
                horizon: horizon, rose: horizon + 0.35 * (1 - horizon), violet: 1, nightTo: horizon,
                nightBand: SceneRenderingConstants.Daylight.nightBand
            )
            : Twilight(horizon: horizon, rose: min(horizon + 0.05, 1), violet: min(horizon + 0.15, 1), nightTo: 1, nightBand: 1.5)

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

/// The light the coast stands in: which of the baked pictures (`SceneCoastTable`, `lights`) its layers show by day and by night, how much
/// of the night there is, and what a line drawn on them is drawn in. What is not known is pale (the plan, section 3.3): with no reading of
/// the energy the bay, with none of the recovery the path, the dunes and the grass.
struct SceneCoastLight: Sendable, Equatable {
    /// One layer's pictures: the day's, and the night's that comes over it.
    struct Names: Sendable, Equatable {
        let day: String
        let night: String
    }

    /// A thin line on the ground, in one of the inks of the words on it (the app's `SceneInk`), and how strong its stroke is.
    struct Line: Sendable, Equatable {
        static let ink: UInt32 = 0x2B2620
        static let chalk: UInt32 = 0xF2EAD8

        let ink: UInt32
        let strength: Double
    }

    let bay: Names
    let strips: Names
    let knowsRoad: Bool
    /// The night's share, 0 to 1 (`SceneDaylight.night`).
    let night: Double
    /// The day is about to give way to the night, or the night to the day (`SceneDaylight.changesSoon`).
    let changesSoon: Bool

    /// `weather`: the sky's, nil for a sky not known. `knowsRoad`: whether the ground is painted.
    init(weather: Weather?, knowsRoad: Bool, night: Double, changesSoon: Bool = false) {
        self.knowsRoad = knowsRoad
        self.changesSoon = changesSoon
        bay = weather.map { Names(day: $0.rawValue, night: "\($0.rawValue)-night") } ?? Names(day: "pale", night: "pale-night")
        strips = knowsRoad ? Names(day: (weather ?? .clear).rawValue, night: "night") : Names(day: "pale", night: "pale-night")
        self.night = min(max(night, 0), 1)
    }

    /// The light the picture of `parameters` stands in.
    init(_ parameters: SceneParameters, daylight: SceneDaylight) {
        self.init(
            weather: parameters.sketch.contains(.emptySky) ? nil : parameters.weather,
            knowsRoad: !parameters.sketch.contains(.dashedGround), night: daylight.night, changesSoon: daylight.changesSoon
        )
    }

    /// Whether the day's pictures show, and the night's.
    var showsDay: Bool { night < 1 }
    var showsNight: Bool { night > 0 }

    /// How many bytes of decoded pictures stay kept (4 a pixel; `SceneCoastStore`): all that can be on screen at once, Home's picture (19 MB
    /// in one light) and over it the Energy page's sky in the three weathers; in both lights while both show or are about to. With less
    /// room every minute's turn would decode on the main thread what the turn before it had let go.
    static let oneLight: Int = 40 << 20
    static let bothLights: Int = 70 << 20
    var room: Int { (showsDay && showsNight) || changesSoon ? Self.bothLights : Self.oneLight }

    /// The night's share at which the dashes of a road not known turn from ink to chalk, and their strength by day and by night.
    static let dashesTurn: Double = 0.62
    static let dashesStrength: Double = 0.6

    /// The dashes along a road that is not known; nil along one that is. The pale path passes from paper to night through a middle gray,
    /// and a pencil mixed of the day's ink and the night's chalk through the same: at a quarter to seven the dashes were gone. So they
    /// turn at once, as the words do, and are the firmer the nearer they are to it: 3:1 against the path at every hour
    /// (tools/coast/ink.py).
    var dashes: Line? {
        guard !knowsRoad else { return nil }
        let turn: Double = Self.dashesTurn
        let away: Double = night < turn ? (turn - night) / turn : (night - turn) / (1 - turn)
        return Line(ink: night < turn ? Line.ink : Line.chalk, strength: 1 - (1 - Self.dashesStrength) * away)
    }

    /// The night's share at which a focus session's line turns from ink to chalk, on a road that is known and on the pale one.
    static let trackTurn: Double = 0.3
    static let paleTrackTurn: Double = 0.55

    /// The ink of a focus session's line, which lies on the grass and the sand between its tufts: the one that is seen better there. By day
    /// that is ink; in chalk the line stood at 2:1 on the sunlit sand (until 26 December 2026). Half of what it lies on is 3:1 from it or
    /// more at every hour (tools/coast/ink.py).
    var track: UInt32 { night < (knowsRoad ? Self.trackTurn : Self.paleTrackTurn) ? Line.ink : Line.chalk }
}

extension SceneCoastTable {
    /// The files of the four layers in `light`: those it shows, or the day's and the night's of all.
    func files(in light: SceneCoastLight, both: Bool = false) -> Set<String> {
        let layers: [(strip: Strip, names: SceneCoastLight.Names)] = [
            (bay, light.bay), (dunes, light.strips), (path, light.strips), (bank, light.strips),
        ]
        let days: [String] = layers.compactMap { both || light.showsDay ? $0.strip.lights[$0.names.day]?.file : nil }
        let nights: [String] = layers.compactMap { both || light.showsNight ? $0.strip.lights[$0.names.night]?.file : nil }
        return Set(days + nights)
    }
}
