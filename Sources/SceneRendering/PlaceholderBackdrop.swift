import SceneEngine
import SwiftUI

/// 占位背景层：天空渐变、坡（填色 + 坡线，虚线坡面时只剩虚线）、投影虚线与终点、天气符号。A blank sky is left clear when
/// `fillsBlankSky` is false (a full sketch on Home's page, `SceneRenderContext.sketchesOnPage`), as the watercolor renderer does.
struct PlaceholderBackdrop: View {
    let parameters: SceneParameters
    let layout: PlaceholderLayout
    let palette: PlaceholderPalette
    let fillsBlankSky: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                Self.draw(
                    in: &context, parameters: parameters, layout: layout, palette: palette,
                    fillsSky: palette.paintsSky || fillsBlankSky
                )
            }
            if let weather = visibleWeather, layout.showsSkyPiece {
                Image(systemName: SceneSymbols.weather(weather))
                    .resizable()
                    .scaledToFit()
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(palette.weatherGlyph.color)
                    .frame(width: layout.weatherSize, height: layout.weatherSize)
                    .position(layout.weatherPlace(figureAt: parameters.position).center)
            }
        }
    }

    /// 天空空白（线稿态）或没有天气时不画符号（规格 10.1「天空平时是空的」）。
    private var visibleWeather: Weather? {
        parameters.sketch.contains(.emptySky) ? nil : parameters.weather
    }

    private static func draw(
        in context: inout GraphicsContext,
        parameters: SceneParameters,
        layout: PlaceholderLayout,
        palette: PlaceholderPalette,
        fillsSky: Bool
    ) {
        let size = layout.size
        if fillsSky, let top = palette.skyTop, let horizon = palette.skyHorizon {
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(colors: [top.color, horizon.color]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: max(layout.groundLowY, 1))
                )
            )
        }
        guard layout.showsGround else { return }

        var ground = Path()
        ground.addLines(layout.groundPolyline)
        if let fill = palette.groundFill {
            var body = ground
            body.addLine(to: CGPoint(x: size.width, y: size.height))
            body.addLine(to: CGPoint(x: 0, y: size.height))
            body.closeSubpath()
            context.fill(body, with: .color(fill.color))
        }
        let dashed = parameters.sketch.contains(.dashedGround)
        context.stroke(
            ground,
            with: .color(palette.line.color.opacity(palette.lineOpacity)),
            style: StrokeStyle(
                lineWidth: dashed ? SceneTheme.sketchStrokeWidth : SceneTheme.strokeWidth,
                lineCap: .round,
                lineJoin: .round,
                dash: dashed ? SceneTheme.dashedGroundPattern : []
            )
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
