import SwiftUI

/// The coast he walks along, drawn (D-UI-27, 25 December 2026; `SceneCoast`, `SceneCoastLayout`): behind him the bay with its own sky,
/// the sky's piece, the dunes and the path; before him the grass, and a focus session's track on it. `WatercolorFigureLayer` draws both
/// parts and the figure between them from one tick of its clock, so the road goes back in the picture in which his shoe does.
///
/// - **Moving** costs a transform: a layer's copies and the colours under it are one view that never changes (`Row`), moved and leaned
///   by one `transformEffect`. By day and by night nothing is filtered, blurred or masked for a picture.
/// - **The light** (`SceneCoastLight`): by day and by night the baked pictures as they are. While the night falls or lifts, the bay's
///   night comes from the top down to the sea's horizon, as over the painted sky (`WatercolorNightFall`), the strips pass from one
///   picture to the other by the night's share, as the hill does, and the twilight glows over all of them (`WatercolorSkyGlow`, the
///   hill's warmth on the strips).
/// - **Not known**: no reading of the energy, a pale bay and no piece; none of the recovery, a pale level road with the pencil's
///   dashes along the line he walks on. They go back with the road.
///
/// Nothing of it can be touched and VoiceOver passes it by: the picture's own description says what it shows (`SceneView`).
@MainActor
struct WatercolorCoast {
    let place: SceneCoastLayout
    let pictures: SceneCoast.Pictures
    let size: CGSize
    let daylight: SceneDaylight
    /// The twilight glow's strength in this sky.
    let glow: Double
    /// The sun or the moon, the cloud, the rain, in the bay's sky (`under`).
    private(set) var piece: WatercolorBackdrop? = nil
    /// Where the road is not known, the pencil of its dashes; nil where it is.
    let dashes: SceneColor?
    /// The height of the line he walks on at the picture's left side.
    let line: CGFloat
    /// A focus session's track.
    let track: PlaceholderTimerTrack?

    /// How far under the horizon, a share of the way to the picture's foot, the evening's gold on the water has turned to the rose of the
    /// sky's middle; further down it goes over to the zenith's violet, so that the sea stays water. At the horizon's gold down to the
    /// dunes it looked like sand.
    static let sea: Double = 0.35

    /// The same coast under the sky's piece of `backdrop`.
    func under(_ backdrop: WatercolorBackdrop) -> WatercolorCoast {
        var coast: WatercolorCoast = self
        coast.piece = backdrop
        coast.piece?.drawsPieceAlone = true
        return coast
    }

    /// What stands behind him once the road has gone back `gone` points.
    func behind(gone: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            bay(gone: gone)
            piece
            strip(place.dunes, pictures.dunes, gone: gone)
            strip(place.path, pictures.path, gone: gone)
            if let dashes {
                let walking = Dashes(length: size.width + Dashes.period, pencil: dashes)
                walking.transformEffect(
                    Self.lean(place.path.fall, to: CGPoint(x: 0, y: line), along: -gone.truncatingRemainder(dividingBy: Dashes.period))
                )
            }
        }
        .modifier(Pane(size: size))
    }

    /// What stands before him.
    func before(gone: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            strip(place.bank, pictures.bank, gone: gone)
            track
        }
        .modifier(Pane(size: size))
    }

    /// The bay: the day's, the night's over it from the top down to the sea's horizon, and the evening's or the morning's glow on both.
    @ViewBuilder
    private func bay(gone: CGFloat) -> some View {
        if let day = pictures.bay.day {
            row(place.bay, day, gone: gone)
        }
        if let night = pictures.bay.night {
            if pictures.bay.day == nil {
                row(place.bay, night, gone: gone)
            } else {
                row(place.bay, night, gone: gone)
                    .modifier(Pane(size: size))
                    .mask { WatercolorNightFall(daylight: daylight, horizon: place.horizon) }
            }
        }
        if glow > 0 {
            WatercolorSkyGlow(daylight: daylight, strength: glow, horizon: place.horizon, sea: Self.sea)
        }
    }

    /// A strip of the ground: the day's or the night's picture; while the night falls or lifts both, each by its share, added up so that
    /// no soft edge shows the other through; under the low sun's warmth in the twilight.
    @ViewBuilder
    private func strip(_ place: SceneCoastLayout.Row, _ shown: SceneCoast.Shown, gone: CGFloat) -> some View {
        if let day = shown.day, let night = shown.night {
            ZStack(alignment: .topLeading) {
                row(place, day, gone: gone)
                    .opacity(1 - daylight.night)
                row(place, night, gone: gone)
                    .opacity(daylight.night)
                    .blendMode(.plusLighter)
            }
            .modifier(Pane(size: size))
            .compositingGroup()
            .colorMultiply(warmth.color)
        } else if let one = shown.day ?? shown.night {
            if glow > 0 {
                row(place, one, gone: gone)
                    .modifier(Pane(size: size))
                    .colorMultiply(warmth.color)
            } else {
                row(place, one, gone: gone)
            }
        }
    }

    /// The low sun's warmth on the ground, as on the painted hill: white outside the twilight.
    private var warmth: SceneColor {
        SceneColor.white.mixed(with: WatercolorArt.Daylight.hillGlow, by: glow * WatercolorArt.Daylight.hillGlowShare)
    }

    /// A layer in one of its pictures, where the road has brought it.
    private func row(_ place: SceneCoastLayout.Row, _ picture: SceneCoast.Picture, gone: CGFloat) -> some View {
        Row(place: place, picture: picture)
            .transformEffect(Self.lean(place.fall, to: place.corner(gone: gone), along: 0))
    }

    /// Moves a view's top left corner to `corner` and `along` further to the right, and leans it: down by `fall` for each point across.
    private static func lean(_ fall: CGFloat, to corner: CGPoint, along: CGFloat) -> CGAffineTransform {
        CGAffineTransform(a: 1, b: fall, c: 0, d: 1, tx: corner.x + along, ty: corner.y + along * fall)
    }

    /// A layer's copies side by side, every second one mirrored where its two ends do not meet, and under them its lowest colours. The
    /// same view for as long as the layout and the light are the same.
    private struct Row: View, Equatable {
        /// How far one copy, and the ground under it, reaches into the next, so that no line shows between them (points).
        private static let overlap: CGFloat = 0.5

        let place: SceneCoastLayout.Row
        let picture: SceneCoast.Picture

        var body: some View {
            ZStack(alignment: .topLeading) {
                ForEach(0..<place.copies, id: \.self) { copy in
                    let mirrored: Bool = place.mirrors && copy % 2 == 1
                    ZStack(alignment: .topLeading) {
                        if place.deep > 0, !picture.deep.isEmpty {
                            LinearGradient(stops: Self.along(picture.deep), startPoint: .leading, endPoint: .trailing)
                                .frame(width: place.length + Self.overlap, height: place.deep + 2 * Self.overlap)
                                .offset(y: place.depth - 2 * Self.overlap)
                        }
                        Image(decorative: picture.image, scale: 1)
                            .resizable()
                            .frame(width: place.length + Self.overlap, height: place.depth)
                            .scaleEffect(x: mirrored ? -1 : 1)
                    }
                    .offset(x: CGFloat(copy) * place.length)
                }
            }
        }

        /// The strip's lowest colours from its left end to its right, each in the middle of its part, and from the last back to the
        /// first across the join.
        private static func along(_ colours: [UInt32]) -> [Gradient.Stop] {
            guard let first = colours.first, let last = colours.last else { return [] }
            let join: Color = SceneColor(hex: last).mixed(with: SceneColor(hex: first), by: 0.5).color
            let parts: [Gradient.Stop] = colours.enumerated().map { index, colour in
                Gradient.Stop(color: SceneColor(hex: colour).color, location: (Double(index) + 0.5) / Double(colours.count))
            }
            return [Gradient.Stop(color: join, location: 0)] + parts + [Gradient.Stop(color: join, location: 1)]
        }
    }

    /// The dashes of a road not known, in pencil along the line he walks on, as the painted picture's dashed ground.
    private struct Dashes: View, Equatable {
        static let period: CGFloat = SceneTheme.dashedGroundPattern.reduce(0, +)

        let length: CGFloat
        let pencil: SceneColor

        var body: some View {
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: length, y: 0))
            }
            .stroke(
                pencil.color.opacity(SceneTheme.Placeholder.dashedGroundOpacity * WatercolorArt.pencilOpacity),
                style: StrokeStyle(lineWidth: SceneTheme.sketchStrokeWidth, lineCap: .round, dash: SceneTheme.dashedGroundPattern)
            )
        }
    }

    /// The picture's own size, cut at its edges: the layers are far wider.
    private struct Pane: ViewModifier {
        let size: CGSize

        func body(content: Content) -> some View {
            content
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .clipped()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
