import SceneEngine
import SwiftUI

/// The watercolor renderer's backdrop: the sky's wash for the weather, the hill's wash under the ground line, the line in
/// pencil, the projection's dashes and the weather painted at the layout's weather place. Which parts show and in which
/// colours is still `PlaceholderPalette`'s decision (empty sky, dashed ground, monochrome, a rainy day's heavier hill), so the
/// two renderers read the same parameters the same way; only the drawing differs.
///
/// Monochrome (the Lock Screen and tinted widgets): no washes; the line in ink at the placeholder's width, the weather as an
/// ink silhouette, so the shapes alone carry the picture (spec 10.6).
///
/// A blank sky is the theme's paper, unless `fillsBlankSky` is false: a full sketch on Home is drawn on the page itself
/// (`SceneRenderContext.sketchesOnPage`), so its sky is left clear.
struct WatercolorBackdrop: View {
    let parameters: SceneParameters
    let layout: PlaceholderLayout
    let palette: PlaceholderPalette
    let theme: SceneTheme
    let fillsBlankSky: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            sky
            if layout.showsGround {
                hill
                Canvas { context, _ in
                    Self.drawLines(in: &context, parameters: parameters, layout: layout, palette: palette, theme: theme)
                }
            }
            if let weather = visibleWeather {
                weatherArt(weather)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    private var isDark: Bool { theme.paper.relativeLuminance < 0.5 }
    private var monochrome: Bool { palette.skyTop == nil }

    /// No weather on an empty sky (a sketch) or without a forecast (spec 10.1, "the sky is usually empty").
    private var visibleWeather: Weather? {
        parameters.sketch.contains(.emptySky) ? nil : parameters.weather
    }

    @ViewBuilder
    private var sky: some View {
        if !monochrome {
            if let weather = visibleWeather, let image = WatercolorArt.image("sky-" + Self.name(weather), dark: isDark) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: layout.size.width, height: layout.size.height)
                    .clipped()
            } else if fillsBlankSky {
                Rectangle()
                    .fill(theme.paper.color)
            }
        }
    }

    @ViewBuilder
    private var hill: some View {
        if palette.groundFill != nil, let image = WatercolorArt.image("hill", dark: isDark) {
            let ground: Path = Self.groundArea(layout)
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: layout.size.width, height: layout.size.height)
                .clipped()
                .mask { ground }
            if parameters.weather == .rain && !parameters.sketch.contains(.emptySky) {
                ground
                    .fill(rainShade.color.opacity(WatercolorArt.rainHillShade))
            }
        }
    }

    /// The darker of gray-blue and the page, as the palette shades a rainy hill.
    private var rainShade: SceneColor {
        theme.grayBlue.relativeLuminance < theme.paper.relativeLuminance ? theme.grayBlue : theme.paper
    }

    @ViewBuilder
    private func weatherArt(_ weather: Weather) -> some View {
        let size: CGFloat = layout.weatherSize
        let center: CGPoint = layout.weatherCenter
        switch weather {
        case .clear:
            art("sun", width: size * WatercolorArt.Weather.sunWidth, at: center)
        case .cloudy:
            art("sun", width: size * WatercolorArt.Weather.sunWidth, at: center)
            art("cloud", width: size * WatercolorArt.Weather.cloudyCloudWidth,
                at: Self.offset(center, by: WatercolorArt.Weather.cloudyCloudOffset, size: size))
        case .rain:
            art("rain", width: size * WatercolorArt.Weather.rainWidth,
                at: Self.offset(center, by: WatercolorArt.Weather.rainOffset, size: size))
            art("cloud", width: size * WatercolorArt.Weather.rainCloudWidth, at: center)
        }
    }

    /// One piece of weather art, `width` points wide, centred at `center`; an ink silhouette when monochrome.
    @ViewBuilder
    private func art(_ name: String, width: CGFloat, at center: CGPoint) -> some View {
        if let image = WatercolorArt.image(name, dark: isDark) {
            let height: CGFloat = width * CGFloat(image.height) / CGFloat(max(image.width, 1))
            let picture = Image(decorative: image, scale: 1).resizable()
            Group {
                if monochrome {
                    Rectangle()
                        .fill(palette.weatherGlyph.color)
                        .mask { picture }
                } else {
                    picture
                }
            }
            .frame(width: width, height: height)
            .position(center)
        }
    }

    private static func name(_ weather: Weather) -> String {
        switch weather {
        case .clear: "clear"
        case .cloudy: "cloudy"
        case .rain: "rain"
        }
    }

    private static func offset(_ point: CGPoint, by vector: CGVector, size: CGFloat) -> CGPoint {
        CGPoint(x: point.x + vector.dx * size, y: point.y + vector.dy * size)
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

    /// The ground line (pencil; ink when monochrome; dashed for a sketch) and the projection's dashes and end dot.
    private static func drawLines(
        in context: inout GraphicsContext,
        parameters: SceneParameters,
        layout: PlaceholderLayout,
        palette: PlaceholderPalette,
        theme: SceneTheme
    ) {
        var ground = Path()
        ground.addLines(layout.groundPolyline)
        let dashed: Bool = parameters.sketch.contains(.dashedGround)
        let monochrome: Bool = palette.skyTop == nil
        let color: SceneColor = monochrome ? palette.line : WatercolorArt.pencil(dark: theme.paper.relativeLuminance < 0.5)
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
