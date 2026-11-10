import SceneEngine
import SwiftUI

/// The watercolor renderer (UI decision D-UI-13, 24 October 2026: the picture follows the illustrator's painting): her
/// figure on a hill, under a sky, sun, cloud and rain painted in the same manner (`WatercolorArt`).
///
/// - Geometry is the placeholder's (`PlaceholderLayout`): the slope at its tier's screen angle, the figure's ground point on
///   the line at u, the projection to û, the weather in the half of the sky the figure is not in. Which parts show and their
///   colours follow `PlaceholderPalette`. Only the drawing differs, so both renderers read every parameter the same way.
/// - The figure is the illustrator's 20 parts in a pose from `poseSource` (`FigurePoseSources.current`: the skeleton's walk,
///   the PSD's drawn pose for the other postures), drawn strip by strip (`WatercolorFigure`); the source reads posture, body
///   and spirit.
/// - Limb animation (ruling R-P6-6): with `context.animatesLimbs` the figure layer drives its own clock and asks the pose source
///   for every frame, and a walking segment travels along the line; after a focus session's end (`context.focusEnd`) the
///   walking figure stretches first. Widgets and Reduce Motion draw the settled still pose.
/// - The light follows the local time of day (UI decision D-UI-17, `context.daylight`): a painted picture is drawn in the day's
///   or the night's colours whatever the appearance (`SceneTheme.picture`, `WatercolorBackdrop`), and the figure takes the
///   light's colour (`WatercolorArt.Daylight.figure`: white by day, so the day's figure is exactly the painting).
/// - When the art cannot be read (`WatercolorArt.isAvailable`), `SceneRendererRegistry` draws the placeholder instead.
struct WatercolorRenderer: SceneRenderer {
    var kind: SceneRendererKind { .watercolor }
    var poseSource: any FigurePoseSource = FigurePoseSources.current

    /// Whether this renderer's own clock drives the picture: only the context's flag (app screen true; widgets and Reduce
    /// Motion false), as for the placeholder.
    static func drivesLimbClock(in context: SceneRenderContext) -> Bool {
        context.animatesLimbs
    }

    @MainActor
    func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> WatercolorSceneView {
        WatercolorSceneView(parameters: parameters, context: context, theme: theme, poseSource: poseSource)
    }
}

/// The watercolor picture: backdrop (sky, hill, line, projection, weather, focus track) and figure, each by `context.layers`.
struct WatercolorSceneView: View {
    let parameters: SceneParameters
    let context: SceneRenderContext
    let theme: SceneTheme
    var poseSource: any FigurePoseSource = FigurePoseSources.current

    var body: some View {
        GeometryReader { proxy in
            let layout = PlaceholderLayout(
                size: proxy.size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets
            )
            let picture: SceneTheme = SceneTheme.picture(
                theme, parameters: parameters, monochrome: context.drawsMonochrome, daylight: context.daylight
            )
            let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: context.drawsMonochrome)
            ZStack(alignment: .topLeading) {
                if context.layers.contains(.backdrop) {
                    WatercolorBackdrop(
                        parameters: parameters, layout: layout, palette: palette, theme: theme, daylight: context.daylight,
                        fillsBlankSky: !(context.sketchesOnPage && !palette.paintsWash)
                    )
                    if layout.showsGround, let timer = context.focusTimer {
                        PlaceholderTimerTrack(timer: timer, anchor: parameters.position, layout: layout, color: palette.track)
                    }
                }
                if context.layers.contains(.figure) {
                    WatercolorFigureLayer(
                        parameters: parameters,
                        drivesLimbClock: WatercolorRenderer.drivesLimbClock(in: context),
                        travel: context.focusTimer?.travel,
                        focusEnd: context.focusEnd,
                        layout: layout,
                        theme: picture,
                        silhouette: context.drawsMonochrome ? palette.figure : nil,
                        poseSource: poseSource
                    )
                    // Always applied (white by day and in a sketch), so the figure's identity and its clock never change with
                    // the light.
                    .colorMultiply(Self.figureLight(parameters: parameters, palette: palette, daylight: context.daylight).color)
                }
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        }
    }

    /// The figure's light: the time of day's in a painted picture (its glow muted under cloud and rain), white (none) in a
    /// sketch and in monochrome.
    static func figureLight(parameters: SceneParameters, palette: PlaceholderPalette, daylight: SceneDaylight) -> SceneColor {
        guard palette.paintsWash else { return .white }
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        return WatercolorArt.Daylight.figure(daylight, under: weather)
    }
}
