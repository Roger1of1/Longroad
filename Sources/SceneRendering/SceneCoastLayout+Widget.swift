import Foundation
import SceneEngine

/// The coast behind him in the Home Screen widget in which he lives (`SceneComposition.living`; 25 December 2026, in Home's composition
/// since the 26th; docs/handoffs/coast-widget.md): the scene Home's, standing still, in the widget's own small pictures (`Widget/Coast/`,
/// tools/coast/bake.py), and its lighthouse where there is room for one (`SceneCoastLighthouse`).
///
/// Foundation only, so it is checked off the Mac (`SceneCoastWidgetTests`). `tools/watercolor-art/widget_coast.py` copies it: change
/// both together (`render_living_widget.py layout` compares them).
extension SceneCoastLayout {
    /// The coast in a widget's picture of `parameters`, laid out in `layout`.
    init(table: SceneCoastTable, behind parameters: SceneParameters, in layout: PlaceholderLayout) {
        self.init(
            table: table, layout: layout, position: parameters.position,
            tower: SceneCoastLighthouse.place(in: layout, of: parameters, table: table)
        )
    }
}

extension SceneCoastLayout.Row {
    /// How far one copy reaches into the next, and the ground under a strip into the strip, so that no line shows between them (points).
    static let overlap: CGFloat = 0.5

    /// One copy of a layer's picture in a picture that stands still.
    struct Copy: Sendable, Hashable, Identifiable {
        /// Where it begins, from the picture's left side.
        let x: CGFloat
        let isMirrored: Bool

        var id: CGFloat { x }
    }

    /// The copies that are in sight before the road has moved, in a picture `width` wide. A moving picture keeps enough of them for any
    /// way the road has gone (`copies`); a widget's archive carries every picture it is given, so it is given none that lies outside.
    func copiesInSight(across width: CGFloat) -> [Copy] {
        guard length > 0 else { return [] }
        var found: [Copy] = []
        var index = Int((-start / length).rounded(.down))
        while true {
            let x: CGFloat = start + CGFloat(index) * length
            let isFilled: Bool = found.last.map { $0.x + length + Self.overlap >= width } ?? false
            guard x < width, !isFilled else { return found }
            found.append(Copy(x: x, isMirrored: mirrors && !index.isMultiple(of: 2)))
            index += 1
        }
    }
}

/// Where the lighthouse stands in a widget's picture, a small thing on the far shore: at the first of a few places at which it touches
/// neither him nor the sky's piece, wherever the sun has sunk to at dusk. A few places and not the best one for every step, so that it
/// stays where it is while the day's steps move him along the road.
enum SceneCoastLighthouse {
    /// Its paint, in the table's units, from its own column and the sea's horizon, down positive. (`tower_mask` in tools/coast/bake.py
    /// says what of the art it is; its tests hold the two together.)
    static let paint = CGRect(x: -17.8, y: -97.1, width: 34.4, height: 62.2)
    /// What it keeps from the sky's piece (points); from him it keeps `SceneFigureRoom`'s distance.
    static let air: CGFloat = 2
    /// Its place where it has none in the picture: beyond the right edge, and no mirrored copy of the bay shows another.
    static let outOfSight: Double = 1.1

    /// Its places on a family's picture by the road, shares of the width, the best first; none on the small widget, where he and the
    /// cloud leave it no room. On the medium one it stands between him and the sky's piece, on the steepest road left of that; the second
    /// place is for the end of the road, where he stands before the first one or is past it.
    static func places(_ canvas: SceneCanvas, _ slope: SlopeTier) -> [Double] {
        guard canvas == .systemMedium else { return [] }
        switch slope {
        case .go, .steady: return [0.6, 0.35]
        case .care: return [0.6]
        case .recover: return [0.3, 0.4]
        }
    }

    /// Its place in the picture of `parameters`, a share of the width.
    static func place(in layout: PlaceholderLayout, of parameters: SceneParameters, table: SceneCoastTable) -> Double {
        let him = SceneFigureRoom(in: layout, at: parameters.position, isRunning: parameters.posture == .running)
        let sky: [CGRect] = paint(of: parameters, in: layout)
        let coast = SceneCoastLayout(table: table, layout: layout, position: parameters.position)
        var places: [Double] = places(layout.canvas, parameters.slopeTier)
        // Once he is past the first place it is not taken again: the lighthouse would jump back behind him.
        let foot: CGFloat = layout.groundPoint(at: parameters.position).x
        if places.count > 1, foot > layout.size.width * CGFloat(places[0]) { places.removeFirst() }
        let free: Double? = places.first { share in
            let itself: CGRect = box(at: share, on: coast, in: layout, table: table)
            let room: CGRect = itself.insetBy(dx: -air, dy: -air)
            return !him.meets(itself) && !sky.contains { $0.intersects(room) }
        }
        return free ?? outOfSight
    }

    /// The box of its paint with its column at `share` of the width (points).
    static func box(at share: Double, on coast: SceneCoastLayout, in layout: PlaceholderLayout, table: SceneCoastTable) -> CGRect {
        let unit: CGFloat = layout.figureHeight * CGFloat(table.unit / table.child)
        let column: CGFloat = layout.size.width * CGFloat(share)
        let sea: CGFloat = coast.bay.top + CGFloat(table.bayPlace.horizon) * unit
        return CGRect(
            x: column + paint.minX * unit, y: sea + paint.minY * unit, width: paint.width * unit, height: paint.height * unit
        )
    }

    /// The paint of the sky's pieces, the sun's down to where it has sunk at dusk; none on an empty sky.
    private static func paint(of parameters: SceneParameters, in layout: PlaceholderLayout) -> [CGRect] {
        guard let weather = parameters.weather, !parameters.sketch.contains(.emptySky) else { return [] }
        let place: WeatherPlace = layout.weatherPlaceOverGrass(figureAt: parameters.position)
        return WatercolorSky.pieces(weather, in: layout, at: place).map { piece in
            let drop: CGFloat = piece.art == .sun ? SceneGeometry.sunDrop * layout.weatherSize : 0
            return CGRect(x: piece.paint.minX, y: piece.paint.minY, width: piece.paint.width, height: piece.paint.height + drop)
        }
    }
}
