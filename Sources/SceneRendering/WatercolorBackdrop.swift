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
    /// When the sky began to move: its pieces move slowly (`SkyLife`) on the picture's clock from then. Set on the app screen only
    /// (`SceneRenderContext.animatesLimbs`, which Reduce Motion, critical heat and every widget turn off); nil, the sky at its
    /// rest phase. Kept by `WatercolorSceneView`, so the sky's life goes on through a change of sides.
    var skyStart: Date? = nil

    /// The part whose answer stands on the scene Home (`SceneHighlight`); nil everywhere else, and the picture is as ever.
    @Environment(\.sceneHighlight) private var highlight

    var body: some View {
        ZStack(alignment: .topLeading) {
            sky
            if layout.showsGround {
                hill
                Canvas { context, _ in
                    Self.drawLines(in: &context, parameters: parameters, layout: layout, palette: palette, pencil: pencil)
                }
                if highlight == .hill {
                    answeringLine
                        .transition(.opacity)
                }
            }
            if let weather = visibleWeather, layout.showsSkyPiece {
                weatherArt(weather)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .animation(skyStart == nil ? nil : .easeOut(duration: SceneHighlight.duration), value: highlight)
    }

    /// The ground's line again, stronger, while the hill answers a touch (`SceneHighlight`): over the line, under the figure.
    private var answeringLine: some View {
        let line = Self.groundLine(parameters: parameters, palette: palette, pencil: pencil)
        var style: StrokeStyle = line.style
        style.lineWidth *= SceneHighlight.lineScale
        return Self.groundPath(layout)
            .stroke(line.color.color, style: style)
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

    /// Where the sky meets the hill, as a share of the picture's height (between the road's two ends; the bottom where there is no
    /// ground): the night's ramp and the glow's horizon colour are placed by it. Not the ground line's middle: on the medium
    /// widget's steep hills the line climbs on far past the short road, and the dusk's last light would stand as high as his head.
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
            if layout.hillTop > 0 {
                // The picture over the whole screen (`SceneComposition.fullScreen`): the hill wash fills the band the hill can
                // occupy, from its highest point to the bottom, in its own proportions, not the whole screen's height (a 2x
                // enlargement of a 420-px wash).
                ZStack(alignment: .topLeading) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: layout.size.width, height: layout.size.height - layout.hillTop)
                        .clipped()
                        .offset(y: layout.hillTop)
                }
                .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
                .mask { ground }
            } else {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: layout.size.width, height: layout.size.height)
                    .clipped()
                    .mask { ground }
            }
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
        if let skyStart, !monochrome {
            SkyLifeClock(start: skyStart, reach: CGRect(origin: .zero, size: layout.size)) { elapsed in
                weatherLayers(weather, elapsed: elapsed)
            }
        } else {
            weatherLayers(weather, elapsed: nil)
        }
    }

    /// The pieces at both places while the piece changes sides (`WeatherPlaceDissolve`), at `elapsed` seconds of the sky's life
    /// (nil: at rest).
    @ViewBuilder
    private func weatherLayers(_ weather: Weather, elapsed: Double?) -> some View {
        let blend: Double = placeBlend ?? Double(layout.weatherPlace(figureAt: parameters.position).side)
        let right: Double = min(max((blend + 1) / 2, 0), 1)
        if right > 0 {
            weatherPieces(weather, side: 1, elapsed: elapsed)
                .compositingGroup()
                .opacity(right)
        }
        if right < 1 {
            weatherPieces(weather, side: -1, elapsed: elapsed)
                .compositingGroup()
                .opacity(1 - right)
        }
    }

    /// The whole sky's piece at one of the two places. Between sides (`WeatherPlaceDissolve`) both are drawn, one fading out as
    /// the other fades in; at rest only one is.
    @ViewBuilder
    private func weatherPieces(_ weather: Weather, side: CGFloat, elapsed: Double?) -> some View {
        let pieces: [SkyPiece] = WatercolorSky.pieces(weather, in: layout, at: layout.weatherPlace(side: side))
        // The cloud the rain falls from sways with its rain.
        let drift: (dx: Double, opacity: Double) = Self.drift(of: pieces, weather: weather, elapsed: elapsed, frameWidth: Double(layout.size.width))
        ZStack(alignment: .topLeading) {
            ForEach(pieces.indices, id: \.self) { index in
                let piece: SkyPiece = pieces[index]
                switch piece.art {
                case .sun: sun(in: piece.rect, elapsed: elapsed)
                case .moon: moon(in: piece.rect, elapsed: elapsed)
                case .cloud:
                    art(piece.art, in: piece.rect, motion: SkyMotion(dx: drift.dx, opacity: drift.opacity))
                case .rain:
                    rain(in: piece.rect, drift: drift, elapsed: elapsed)
                }
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .scaleEffect(highlight == .sky ? SceneHighlight.skyScale : 1, anchor: growth(of: pieces, side: side))
    }

    /// What the sky's piece grows about while it answers a touch (`SceneHighlight.skyAnchor`), as a share of the picture.
    private func growth(of pieces: [SkyPiece], side: CGFloat) -> UnitPoint {
        guard layout.size.width > 0, layout.size.height > 0 else { return .center }
        let paint: CGRect = SceneGeometry.skyReach(pieces, weatherSize: layout.weatherSize)
        let corner: CGPoint = SceneHighlight.skyAnchor(paint, side: side)
        return UnitPoint(x: corner.x / layout.size.width, y: corner.y / layout.size.height)
    }

    /// How far the sky's cloud has swayed from its place (points) and how much of it shows (always all): none at rest and in a clear
    /// sky.
    static func drift(
        of pieces: [SkyPiece], weather: Weather, elapsed: Double?, frameWidth: Double
    ) -> (dx: Double, opacity: Double) {
        guard let elapsed, weather != .clear else { return (0, 1) }
        return (SkyLife.cloud(elapsed: elapsed, period: weather == .rain ? SkyLife.rainSwayPeriod : SkyLife.cloudySwayPeriod), 1)
    }

    /// The sun by day: warmer in the twilight's glow, sinking a little and fading at dusk, rising at dawn. Never with the moon
    /// (`SceneDaylight`). Alive, its rays breathe and turn about its middle while the disc stays (`SkyLife`).
    @ViewBuilder
    private func sun(in rect: CGRect, elapsed: Double?) -> some View {
        if daylight.sun > 0 {
            let drop: CGFloat = WatercolorArt.Daylight.sunDrop * layout.weatherSize * CGFloat(1 - daylight.sun)
            let rect: CGRect = rect.offsetBy(dx: 0, dy: drop)
            let tint: SceneColor = WatercolorArt.Daylight.sun(daylight)
            Group {
                if let elapsed {
                    let rays = SkyLife.rays(elapsed: elapsed)
                    ZStack(alignment: .topLeading) {
                        art(.sun, in: rect, crossfades: false, multiply: tint, part: .disc)
                        art(.sun, in: rect, crossfades: false, multiply: tint, part: .rays, motion: SkyMotion(scale: rays.scale, degrees: rays.degrees))
                    }
                    .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
                } else {
                    art(.sun, in: rect, crossfades: false, multiply: tint)
                }
            }
            .opacity(daylight.sun)
        }
    }

    /// The moon by night, in the sun's place. Alive, its three stars twinkle, each at its own period (`SkyLife`).
    @ViewBuilder
    private func moon(in rect: CGRect, elapsed: Double?) -> some View {
        if daylight.moon > 0 {
            Group {
                if let elapsed {
                    ZStack(alignment: .topLeading) {
                        art(.moon, in: rect, crossfades: false, part: .withoutStars)
                        ForEach(SkyLife.stars.indices, id: \.self) { index in
                            art(.moon, in: rect, crossfades: false, part: .star(index),
                                motion: SkyMotion(opacity: SkyLife.starOpacity(index, elapsed: elapsed)))
                        }
                    }
                    .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
                } else {
                    art(.moon, in: rect, crossfades: false)
                }
            }
            .opacity(daylight.moon)
        }
    }

    /// The rain: at rest the sheet as painted; alive, two copies of it slide down by a step a period, one fading out as the next
    /// fades in at its top, under its cloud's drift (`SkyLife`).
    @ViewBuilder
    private func rain(in rect: CGRect, drift: (dx: Double, opacity: Double), elapsed: Double?) -> some View {
        if let elapsed {
            let phase: Double = SkyLife.rainPhase(elapsed: elapsed)
            let step: CGFloat = SkyLife.rainStep * rect.height
            ZStack(alignment: .topLeading) {
                art(.rain, in: rect, motion: SkyMotion(dx: drift.dx, dy: CGFloat(phase) * step, opacity: drift.opacity * (1 - phase)))
                art(.rain, in: rect, motion: SkyMotion(dx: drift.dx, dy: CGFloat(phase - 1) * step, opacity: drift.opacity * phase))
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        } else {
            art(.rain, in: rect)
        }
    }

    /// Which part of a piece's sheet is drawn: all of it, or the part the sky's life moves on its own (`SkyLife`).
    enum SkyPart {
        case whole
        /// The sun inside `SkyLife.sunDiscCut`, and outside it (the rays).
        case disc, rays
        /// The moon without its stars, and one star's disc.
        case withoutStars
        case star(Int)
    }

    /// How a part of a sheet is moved: scaled and turned about its middle, moved, and faded.
    struct SkyMotion {
        var scale: CGFloat = 1
        var degrees: Double = 0
        var dx: Double = 0
        var dy: CGFloat = 0
        var opacity: Double = 1

        init(scale: Double = 1, degrees: Double = 0, dx: Double = 0, dy: CGFloat = 0, opacity: Double = 1) {
            self.scale = CGFloat(scale)
            self.degrees = degrees
            self.dx = dx
            self.dy = dy
            self.opacity = opacity
        }
    }

    /// Masks a sheet to its part; the whole sheet is drawn as it is, with no mask.
    private struct PartMask<Mask: View>: ViewModifier {
        let part: SkyPart
        @ViewBuilder let mask: () -> Mask

        @ViewBuilder
        func body(content: Content) -> some View {
            if case .whole = part {
                content
            } else {
                content.mask { mask() }
            }
        }
    }

    /// The mask of a part, in the frame of its sheet (`size` points).
    @ViewBuilder
    private func mask(of part: SkyPart, size: CGSize) -> some View {
        let w: CGFloat = size.width
        let h: CGFloat = size.height
        switch part {
        case .whole:
            Rectangle().frame(width: w, height: h)
        case .disc:
            Circle().frame(width: 2 * SkyLife.sunDiscCut * w, height: 2 * SkyLife.sunDiscCut * w).position(x: w / 2, y: h / 2)
                .frame(width: w, height: h)
        case .rays:
            Rectangle().frame(width: w, height: h)
                .overlay { Circle().frame(width: 2 * SkyLife.sunDiscCut * w, height: 2 * SkyLife.sunDiscCut * w).blendMode(.destinationOut) }
                .compositingGroup()
        case .withoutStars:
            Rectangle().frame(width: w, height: h)
                .overlay {
                    ForEach(SkyLife.stars.indices, id: \.self) { index in
                        let star = SkyLife.stars[index]
                        Circle().frame(width: 2 * star.radius * w, height: 2 * star.radius * w)
                            .position(x: star.x * w, y: star.y * h)
                            .blendMode(.destinationOut)
                    }
                    .frame(width: w, height: h)
                }
                .compositingGroup()
        case .star(let index):
            let star = SkyLife.stars[min(max(index, 0), SkyLife.stars.count - 1)]
            Circle().frame(width: 2 * star.radius * w, height: 2 * star.radius * w)
                .position(x: star.x * w, y: star.y * h)
                .frame(width: w, height: h)
        }
    }

    /// One piece of weather art drawn in `rect`: the day's art with the night's over it at the night's share (`crossfades`; the
    /// sun and the moon each have one), multiplied by `multiply`; an ink silhouette when monochrome. `part` and `motion`: the part of
    /// the sheet the living sky moves (`SkyLife`), and how.
    @ViewBuilder
    private func art(
        _ piece: SkyPiece.Art, in rect: CGRect, crossfades: Bool = true, multiply: SceneColor = .white, part: SkyPart = .whole,
        motion: SkyMotion = SkyMotion()
    ) -> some View {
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
            .modifier(PartMask(part: part, mask: { mask(of: part, size: rect.size) }))
            .scaleEffect(motion.scale)
            .rotationEffect(.degrees(motion.degrees))
            .offset(x: CGFloat(motion.dx), y: motion.dy)
            .opacity(motion.opacity)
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

    /// The ground line's path.
    private static func groundPath(_ layout: PlaceholderLayout) -> Path {
        var ground = Path()
        ground.addLines(layout.groundPolyline)
        return ground
    }

    /// How the ground line is drawn: `pencil`; ink when monochrome; dashed for a sketch.
    private static func groundLine(
        parameters: SceneParameters, palette: PlaceholderPalette, pencil: SceneColor
    ) -> (color: SceneColor, opacity: Double, style: StrokeStyle) {
        let dashed: Bool = parameters.sketch.contains(.dashedGround)
        let monochrome: Bool = palette.skyTop == nil
        let opacity: Double = palette.lineOpacity * (monochrome ? 1 : WatercolorArt.pencilOpacity)
        let width: CGFloat = dashed ? SceneTheme.sketchStrokeWidth : (monochrome ? SceneTheme.strokeWidth : WatercolorArt.pencilWidth)
        let style = StrokeStyle(
            lineWidth: width, lineCap: .round, lineJoin: .round, dash: dashed ? SceneTheme.dashedGroundPattern : []
        )
        return (monochrome ? palette.line : pencil, opacity, style)
    }

    /// The ground line and the projection's dashes and end dot.
    private static func drawLines(
        in context: inout GraphicsContext,
        parameters: SceneParameters,
        layout: PlaceholderLayout,
        palette: PlaceholderPalette,
        pencil: SceneColor
    ) {
        let line = groundLine(parameters: parameters, palette: palette, pencil: pencil)
        context.stroke(groundPath(layout), with: .color(line.color.color.opacity(line.opacity)), style: line.style)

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
