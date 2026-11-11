import SceneEngine
import SwiftUI

/// The watercolor renderer's backdrop: the sky's wash for the weather, the hill's wash under the ground line, the line in
/// pencil, the projection's dashes and the weather painted at the layout's weather place for where the figure stands
/// (`PlaceholderLayout.weatherPlace(figureAt:)`). Which parts show and in which
/// colours is still `PlaceholderPalette`'s decision (empty sky, dashed ground, monochrome, a rainy day's heavier hill), so the
/// two renderers read the same parameters the same way; only the drawing differs.
///
/// The light follows the local time of day, not the appearance (UI decision D-UI-17, 9 November 2026; `SceneDaylight`): a
/// painted picture shows the art as painted by day and its `-dark` files by night (what the dark appearance drew before), the
/// night falling from the top of the sky down; the twilights multiply a glow over the sky and the hill
/// (`WatercolorArt.Daylight`); the sun sinks a little and fades at dusk, and the moon shows at night; the pencil turns chalky as
/// it gets dark. A full sketch (nothing painted) is pencil on the page and keeps the appearance's paper and pencil.
///
/// Monochrome (the Lock Screen and tinted widgets): no washes; the line in ink at the placeholder's width, the weather as an
/// ink silhouette (the sun by day, the moon by night), so the shapes alone carry the picture (spec 10.6).
///
/// A blank sky is paper, unless `fillsBlankSky` is false: a full sketch on Home is drawn on the page itself
/// (`SceneRenderContext.sketchesOnPage`), so its sky is left clear.
struct WatercolorBackdrop: View {
    let parameters: SceneParameters
    let layout: PlaceholderLayout
    let palette: PlaceholderPalette
    /// The appearance's theme: a full sketch's paper and pencil, drawn on the page.
    let theme: SceneTheme
    /// The time of day the painted picture is lit at (`SceneRenderContext.daylight`).
    let daylight: SceneDaylight
    let fillsBlankSky: Bool
    /// Where the sky's piece is between the weather place (1) and its mirror image (-1) while it changes sides
    /// (`WeatherPlaceDissolve`); nil, the side for where the figure stands.
    var placeBlend: Double? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            sky
            if layout.showsGround {
                hill
                Canvas { context, _ in
                    Self.drawLines(in: &context, parameters: parameters, layout: layout, palette: palette, pencil: pencil)
                }
            }
            if let weather = visibleWeather {
                weatherArt(weather)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    /// The appearance is dark (a sketch's pencil, the monochrome silhouettes' art).
    private var isDark: Bool { theme.paper.relativeLuminance < 0.5 }
    private var monochrome: Bool { palette.skyTop == nil }
    /// Something in the picture is painted, so it is lit by the time of day (false when monochrome).
    private var painted: Bool { palette.paintsWash }

    /// No weather on an empty sky (a sketch) or without a forecast (spec 10.1, "the sky is usually empty").
    private var visibleWeather: Weather? {
        parameters.sketch.contains(.emptySky) ? nil : parameters.weather
    }

    /// The hill's pencil: the time of day's when painted, the appearance's for a sketch on the page.
    private var pencil: SceneColor {
        painted ? WatercolorArt.Daylight.pencil(daylight) : WatercolorArt.pencil(dark: isDark)
    }

    /// The twilight glow's strength in this sky (muted under cloud and rain).
    private var glow: Double {
        WatercolorArt.Daylight.glowAmount(daylight, under: visibleWeather)
    }

    /// Where the sky meets the hill, as a share of the picture's height (between the slope's two ends; the bottom where there is
    /// no ground): the night's ramp and the glow's horizon colour are placed by it.
    private var horizon: Double {
        guard layout.showsGround, layout.size.height > 0 else { return 1 }
        let y: CGFloat = (layout.groundStart.y + layout.groundEnd.y) / 2
        return min(max(Double(y / layout.size.height), 0.05), 1)
    }

    // MARK: - Sky

    @ViewBuilder
    private var sky: some View {
        if !monochrome {
            if let weather = visibleWeather, let day = WatercolorArt.image("sky-" + Self.name(weather)) {
                wash(day)
                if daylight.night > 0, let night = WatercolorArt.image("sky-" + Self.name(weather), dark: true) {
                    wash(night)
                        .mask { nightFall }
                }
                if glow > 0 {
                    skyGlow
                }
            } else if fillsBlankSky {
                Rectangle()
                    .fill(blankSky.color)
            }
        }
    }

    /// A blank sky's paper: the page's in a sketch; in a painted picture the day's paper turning to the night's.
    private var blankSky: SceneColor {
        painted ? SceneTheme.light.paper.mixed(with: SceneTheme.dark.paper, by: daylight.night) : theme.paper
    }

    /// A full-bleed wash (the sky's art), filled to the picture.
    private func wash(_ image: CGImage) -> some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .scaledToFill()
            .frame(width: layout.size.width, height: layout.size.height)
            .clipped()
    }

    /// The night painting's mask: opaque from the top down to where the night has reached (`SceneDaylight.nightStops`, placed
    /// between the top and the horizon), flat below the horizon.
    private var nightFall: some View {
        let stops: [(location: Double, opacity: Double)] = daylight.nightStops
        var gradient: [Gradient.Stop] = stops.map {
            Gradient.Stop(color: .black.opacity($0.opacity), location: $0.location * horizon)
        }
        if horizon < 1, let last = stops.last {
            gradient.append(Gradient.Stop(color: .black.opacity(last.opacity), location: 1))
        }
        return LinearGradient(stops: gradient, startPoint: .top, endPoint: .bottom)
    }

    /// The twilight's glow over the sky, multiplied: the zenith's, the middle's and the horizon's colour, flat below.
    private var skyGlow: some View {
        let colors: [SceneColor] = WatercolorArt.Daylight.glow(daylight)
        let middle: Double = WatercolorArt.Daylight.glowMiddleAt * horizon
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: colors[0].color, location: 0),
            Gradient.Stop(color: colors[1].color, location: middle),
            Gradient.Stop(color: colors[2].color, location: horizon),
            Gradient.Stop(color: colors[2].color, location: 1),
        ]
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            .frame(width: layout.size.width, height: layout.size.height)
            .blendMode(.multiply)
            .opacity(glow)
            .allowsHitTesting(false)
    }

    // MARK: - Hill

    @ViewBuilder
    private var hill: some View {
        if palette.groundFill != nil, let day = WatercolorArt.image("hill") {
            let ground: Path = Self.groundArea(layout)
            hillWash(day, ground: ground, shade: Self.rainShade(.light))
            if daylight.night > 0, let night = WatercolorArt.image("hill", dark: true) {
                hillWash(night, ground: ground, shade: Self.rainShade(.dark))
                    .compositingGroup()
                    .opacity(daylight.night)
            }
            if glow > 0 {
                ground
                    .fill(WatercolorArt.Daylight.hillGlow.color)
                    .blendMode(.multiply)
                    .opacity(glow * WatercolorArt.Daylight.hillGlowShare)
            }
        }
    }

    /// One hill wash under the ground line, with a rainy day's shade (`shade`) over it.
    @ViewBuilder
    private func hillWash(_ image: CGImage, ground: Path, shade: SceneColor) -> some View {
        ZStack(alignment: .topLeading) {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: layout.size.width, height: layout.size.height)
                .clipped()
                .mask { ground }
            if parameters.weather == .rain && !parameters.sketch.contains(.emptySky) {
                ground
                    .fill(shade.color.opacity(WatercolorArt.rainHillShade))
            }
        }
    }

    /// The darker of gray-blue and the page, as the palette shades a rainy hill (the day's gray-blue, the night's paper).
    private static func rainShade(_ theme: SceneTheme) -> SceneColor {
        theme.grayBlue.relativeLuminance < theme.paper.relativeLuminance ? theme.grayBlue : theme.paper
    }

    // MARK: - Weather

    /// The sky's pieces for `weather`, back to front, each where `WatercolorSky` puts it: in the half of the sky the figure is
    /// not in (`PlaceholderLayout.weatherPlace`).
    @ViewBuilder
    private func weatherArt(_ weather: Weather) -> some View {
        let blend: Double = placeBlend ?? Double(layout.weatherPlace(figureAt: parameters.position).side)
        let right: Double = min(max((blend + 1) / 2, 0), 1)
        if right > 0 {
            weatherPieces(weather, side: 1)
                .compositingGroup()
                .opacity(right)
        }
        if right < 1 {
            weatherPieces(weather, side: -1)
                .compositingGroup()
                .opacity(1 - right)
        }
    }

    /// The whole sky's piece at one of the two places. Between sides (`WeatherPlaceDissolve`) both are drawn, one fading out as
    /// the other fades in; at rest only one is.
    @ViewBuilder
    private func weatherPieces(_ weather: Weather, side: CGFloat) -> some View {
        let pieces: [SkyPiece] = WatercolorSky.pieces(weather, in: layout, at: layout.weatherPlace(side: side))
        ZStack(alignment: .topLeading) {
            ForEach(pieces.indices, id: \.self) { index in
                let piece: SkyPiece = pieces[index]
                switch piece.art {
                case .sun: sun(in: piece.rect)
                case .moon: moon(in: piece.rect)
                case .cloud, .rain: art(piece.art, in: piece.rect)
                }
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    /// The sun by day: warmer in the twilight's glow, sinking a little and fading at dusk, rising at dawn. Never with the moon
    /// (`SceneDaylight`).
    @ViewBuilder
    private func sun(in rect: CGRect) -> some View {
        if daylight.sun > 0 {
            let drop: CGFloat = WatercolorArt.Daylight.sunDrop * layout.weatherSize * CGFloat(1 - daylight.sun)
            art(.sun, in: rect.offsetBy(dx: 0, dy: drop), crossfades: false, multiply: WatercolorArt.Daylight.sun(daylight))
                .opacity(daylight.sun)
        }
    }

    /// The moon by night, in the sun's place.
    @ViewBuilder
    private func moon(in rect: CGRect) -> some View {
        if daylight.moon > 0 {
            art(.moon, in: rect, crossfades: false)
                .opacity(daylight.moon)
        }
    }

    /// One piece of weather art drawn in `rect`: the day's art with the night's over it at the night's share (`crossfades`; the
    /// sun and the moon each have one), multiplied by `multiply`; an ink silhouette when monochrome.
    @ViewBuilder
    private func art(_ piece: SkyPiece.Art, in rect: CGRect, crossfades: Bool = true, multiply: SceneColor = .white) -> some View {
        if let image = WatercolorArt.image(piece.rawValue, dark: monochrome && isDark) {
            let picture = Image(decorative: image, scale: 1).resizable()
            Group {
                if monochrome {
                    Rectangle()
                        .fill(palette.weatherGlyph.color)
                        .mask { picture }
                } else {
                    ZStack {
                        picture
                        if crossfades, daylight.night > 0, let night = WatercolorArt.image(piece.rawValue, dark: true) {
                            Image(decorative: night, scale: 1)
                                .resizable()
                                .opacity(daylight.night)
                        }
                    }
                    .colorMultiply(multiply.color)
                }
            }
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
        }
    }

    private static func name(_ weather: Weather) -> String {
        switch weather {
        case .clear: "clear"
        case .cloudy: "cloudy"
        case .rain: "rain"
        }
    }

    /// Everything under the ground line, to the canvas's bottom edge.
    static func groundArea(_ layout: PlaceholderLayout) -> Path {
        var path = Path()
        path.addLines(layout.groundPolyline)
        path.addLine(to: CGPoint(x: layout.size.width, y: layout.size.height))
        path.addLine(to: CGPoint(x: 0, y: layout.size.height))
        path.closeSubpath()
        return path
    }

    /// The ground line (`pencil`; ink when monochrome; dashed for a sketch) and the projection's dashes and end dot.
    private static func drawLines(
        in context: inout GraphicsContext,
        parameters: SceneParameters,
        layout: PlaceholderLayout,
        palette: PlaceholderPalette,
        pencil: SceneColor
    ) {
        var ground = Path()
        ground.addLines(layout.groundPolyline)
        let dashed: Bool = parameters.sketch.contains(.dashedGround)
        let monochrome: Bool = palette.skyTop == nil
        let color: SceneColor = monochrome ? palette.line : pencil
        let opacity: Double = palette.lineOpacity * (monochrome ? 1 : WatercolorArt.pencilOpacity)
        let width: CGFloat = dashed ? SceneTheme.sketchStrokeWidth : (monochrome ? SceneTheme.strokeWidth : WatercolorArt.pencilWidth)
        context.stroke(
            ground,
            with: .color(color.color.opacity(opacity)),
            style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dashed ? SceneTheme.dashedGroundPattern : [])
        )

        guard let projected = parameters.projectedPosition else { return }
        let segment = layout.projectionSegment(from: parameters.position, to: projected)
        var projection = Path()
        projection.move(to: segment.start)
        projection.addLine(to: segment.end)
        let shading = GraphicsContext.Shading.color(palette.projection.color.opacity(SceneTheme.Placeholder.projectionOpacity))
        context.stroke(
            projection,
            with: shading,
            style: StrokeStyle(
                lineWidth: SceneTheme.Placeholder.projectionLineWidth,
                lineCap: .round,
                dash: SceneTheme.Placeholder.projectionDash
            )
        )
        let radius = SceneTheme.Placeholder.projectionEndRadius
        context.fill(
            Path(ellipseIn: CGRect(x: segment.end.x - radius, y: segment.end.y - radius, width: radius * 2, height: radius * 2)),
            with: shading
        )
    }
}
