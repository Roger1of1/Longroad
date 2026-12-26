import Foundation
import SceneEngine

/// The coast behind the figure of the moving Home Screen widget (25 December 2026; docs/handoffs/coast-widget.md): the scene Home's,
/// standing still, in the widget's own small pictures (`Widget/Coast/`, tools/coast/bake.py), and its lighthouse where there is room
/// for one (`SceneCoastLighthouse`).
///
/// Foundation only, so it is checked off the Mac (`SceneCoastWidgetTests`). `tools/watercolor-art/widget_coast.py` copies it: change
/// both together (`render_widget_words.py layout` compares them).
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

/// Where the lighthouse stands in a widget's picture: at the first of a few places at which it touches neither him, nor the sky's piece,
/// wherever the sun has sunk to at dusk, nor a word, at rest or after a touch. A few places and not the best one for every step, so that
/// it stays where it is while the day's steps move him along the road: it changes its place where the sky's piece changes its side, and
/// at most once more on a hill.
enum SceneCoastLighthouse {
    /// Its paint, in the table's units, from its own column and the sea's horizon, down positive. (`tower_mask` in tools/coast/bake.py
    /// says what of the art it is; its tests hold the two together.)
    static let paint = CGRect(x: -17.8, y: -97.1, width: 34.4, height: 62.2)
    /// What it keeps from the sky's piece and from a word (points); from him it keeps a word's distance (`SceneFigureRoom`).
    static let air: CGFloat = 2
    /// Its place where it has none in the picture: beyond the right edge, and no mirrored copy of the bay shows another.
    static let outOfSight: Double = 1.1

    /// A place on the picture, a share of its width, and how far up the road he may be with it there: on a hill the dunes rise with him
    /// and hide it further on.
    struct Place: Sendable, Equatable {
        let share: Double
        var until: Double = 1
    }

    /// The places on a family's picture by the road, the best first. Seen on the pictures: ahead of him near the edge while there is
    /// water behind it there; on the medium widget's hills, whose right half is ground, in the middle and then behind him.
    static func places(_ canvas: SceneCanvas, _ slope: SlopeTier) -> [Place] {
        switch (canvas, slope) {
        case (.systemMedium, .go), (.systemMedium, .steady): [Place(share: 0.96), Place(share: 0.975)]
        case (.systemMedium, .care): [Place(share: 0.58, until: 0.8), Place(share: 0.35)]
        case (.systemMedium, .recover): [Place(share: 0.42, until: 0.9), Place(share: 0.2)]
        case (_, .recover): [Place(share: 0.92, until: 0.85), Place(share: 0.65), Place(share: 0.42)]
        case (_, .go), (_, .steady), (_, .care): [Place(share: 0.92), Place(share: 0.65)]
        }
    }

    /// Its place in the picture of `parameters`, a share of the width.
    static func place(in layout: PlaceholderLayout, of parameters: SceneParameters, table: SceneCoastTable) -> Double {
        guard let words = SceneLinePlaces(parameters: parameters, canvas: layout.canvas, size: layout.size) else { return outOfSight }
        let him = SceneFigureRoom(in: layout, at: parameters.position, isRunning: parameters.posture == .running)
        let taken: [CGRect] = words.rooms + SceneLinePlaces.sky(of: parameters, in: layout).map { piece in
            let drop: CGFloat = piece.art == .sun ? SceneGeometry.sunDrop * layout.weatherSize : 0
            return CGRect(x: piece.paint.minX, y: piece.paint.minY, width: piece.paint.width, height: piece.paint.height + drop)
        }
        let coast = SceneCoastLayout(table: table, layout: layout, position: parameters.position)
        let free: Place? = places(layout.canvas, parameters.slopeTier).first { place in
            guard parameters.position <= place.until else { return false }
            let itself: CGRect = box(at: place.share, on: coast, in: layout, table: table)
            let room: CGRect = itself.insetBy(dx: -air, dy: -air)
            return !him.meets(itself) && !taken.contains { $0.intersects(room) }
        }
        return free?.share ?? outOfSight
    }

    /// The box of its paint with its column at `share` of the width (points).
    static func box(at share: Double, on coast: SceneCoastLayout, in layout: PlaceholderLayout, table: SceneCoastTable) -> CGRect {
        let unit: CGFloat = layout.figureHeight * CGFloat(table.unit / table.child)
        let column: CGFloat = layout.size.width * CGFloat(share)
        let sea: CGFloat = layout.size.height * CGFloat(coast.twilight.horizon)
        return CGRect(
            x: column + paint.minX * unit, y: sea + paint.minY * unit, width: paint.width * unit, height: paint.height * unit
        )
    }
}
