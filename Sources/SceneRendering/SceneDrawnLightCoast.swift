import SceneEngine
import SwiftUI

/// The coast behind the figure of the Home Screen widget in which he lives, drawn (D-UI-27, 25 December 2026; docs/handoffs/coast-widget.md):
/// the scene Home's bay with its own sky, the dunes, the path and the grass, in place of the light picture's wash and hill
/// (`SceneDrawnLightBackdrop`), in the widget's own small pictures (`SceneCoast`, where they stand: `SceneCoastLayout+Widget`).
///
/// - **Plain.** Every piece is a picture under one transform and nothing else: no blend, mask, opacity or group, and none of it over his
///   clip, whose timer texts bear none of these (docs/handoffs/widget-animation.md).
/// - **At rest.** He walks and the coast stands still. So the grass is behind him here, not before him: where his soles come there is none
///   (`SceneCoastWidgetTests`, tools/widget-bake/tests/test_clip_bake.py). Where the host gives the ground that goes back under him
///   (`SceneDrawnGround`, 1 January 2027), the path and the grass are that strip's, and the bay and the dunes alone stand here: they are far away.
/// - **One light:** the day's until the middle of dusk, then the night's, as the light picture's art turns
///   (`SceneDaylight.paintsNight`). What is not known is pale, as on Home.
@MainActor
struct SceneDrawnLightCoast {
    /// The dashes of a road not known, in the ink that shows on its pale path (3:1, as on Home); nil along one that is.
    let dashes: SceneCoastLight.Line?
    private let place: SceneCoastLayout
    private let pictures: SceneCoast.Pictures
    private let size: CGSize

    /// `coast` in the light picture of `parameters`; nil without one, in any other composition than the one its pictures are cut for
    /// (`SceneComposition.living`), in one ink and when its art cannot be read: the wash and the hill are painted then. A day not known yet
    /// has the pale coast, like a day whose road is not known: he waits on it (26 December 2026). `hasRoad`: whether the path and the grass are
    /// its own; those of a strip's are neither drawn nor read.
    init?(
        _ coast: SceneCoast?, behind parameters: SceneParameters, layout: PlaceholderLayout, daylight: SceneDaylight, monochrome: Bool,
        hasRoad: Bool
    ) {
        guard let coast, layout.composition == .living, !monochrome else { return nil }
        let place = SceneCoastLayout(table: coast.table, behind: parameters, in: layout)
        let light = SceneCoastLight(atRest: parameters, daylight: daylight)
        guard let pictures = coast.pictures(in: light, of: place, hasRoad: hasRoad) else { return nil }
        dashes = light.dashes
        self.place = place
        self.pictures = pictures
        self.size = layout.size
    }

    /// The bay with its own sky. The sky's piece stands in it, before the dunes.
    var bay: some View { layer(place.bay, pictures.bay) }
    var dunes: some View { layer(place.dunes, pictures.dunes) }
    /// Under his feet; the dashes and his pool of shadow lie on it.
    var path: some View { layer(place.path, pictures.path) }
    var grass: some View { layer(place.bank, pictures.bank) }

    /// A layer's copies in sight, each a plain picture, and under each the colours that run on; cut at the picture's edges, as the wash is.
    private func layer(_ row: SceneCoastLayout.Row, _ shown: SceneCoast.Shown) -> some View {
        ZStack(alignment: .topLeading) {
            if let picture = shown.day ?? shown.night {
                let width: CGFloat = row.length + SceneCoastLayout.Row.overlap
                let deep: CGFloat = row.depth - 2 * SceneCoastLayout.Row.overlap
                ForEach(row.copiesInSight(across: size.width)) { copy in
                    if row.deep > 0 {
                        picture.under
                            .frame(width: width, height: row.deep + 2 * SceneCoastLayout.Row.overlap)
                            .transformEffect(Self.laid(row, at: copy.x, down: deep))
                    }
                    Image(decorative: picture.image, scale: 1)
                        .resizable()
                        .frame(width: width, height: row.depth)
                        .transformEffect(copy.isMirrored ? Self.mirrored(row, at: copy.x + width) : Self.laid(row, at: copy.x, down: 0))
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    /// Lays a view's top left corner `down` under the row's top edge at `x`, and leans it with the row.
    private static func laid(_ row: SceneCoastLayout.Row, at x: CGFloat, down: CGFloat) -> CGAffineTransform {
        CGAffineTransform(a: 1, b: row.fall, c: 0, d: 1, tx: x, ty: row.topEdge(at: x) + down)
    }

    /// The same from its right end at `end` back to the left. (Only the bay is mirrored, and it is level.)
    private static func mirrored(_ row: SceneCoastLayout.Row, at end: CGFloat) -> CGAffineTransform {
        CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: end, ty: row.top)
    }
}

extension SceneCoast.Picture {
    /// What runs on under the picture: its lowest colours from its left end to its right, each in the middle of its part, and from the
    /// last back to the first across the join, as the scene Home draws them (`WatercolorCoast`).
    @MainActor fileprivate var under: LinearGradient {
        var stops: [Gradient.Stop] = deep.enumerated().map { index, colour in
            Gradient.Stop(color: SceneColor(hex: colour).color, location: (Double(index) + 0.5) / Double(deep.count))
        }
        if let first = deep.first, let last = deep.last {
            let join: Color = SceneColor(hex: last).mixed(with: SceneColor(hex: first), by: 0.5).color
            stops = [Gradient.Stop(color: join, location: 0)] + stops + [Gradient.Stop(color: join, location: 1)]
        }
        return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
    }
}
