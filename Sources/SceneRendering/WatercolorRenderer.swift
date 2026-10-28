import SceneEngine
import SwiftUI

/// The watercolor renderer (UI decision D-UI-13, 24 October 2026: the picture follows the illustrator's painting): her
/// figure on a hill, under a sky, sun, cloud and rain painted in the same manner (`WatercolorArt`).
///
/// - Geometry is the placeholder's (`PlaceholderLayout`): the slope at its tier's screen angle, the figure's soles on the
///   line at u, the projection to û, the weather at its corner. Which parts show and their colours follow
///   `PlaceholderPalette`. Only the drawing differs, so both renderers read every parameter the same way.
/// - The figure carries body and spirit on its pieces (`WatercolorFigureStyle`); only the walking pose is painted, so the
///   other postures are the same figure with a lean, a slump or a book until the illustrator paints them.
/// - Limb animation (ruling R-P6-6): with `context.animatesLimbs` the figure layer drives its own clock (`LimbClock`): the
///   walk's bob, the breath, the scarf's swing, and a walking segment's travel. Widgets and Reduce Motion stay still.
/// - When the art cannot be read (`WatercolorArt.isAvailable`), `SceneRendererRegistry` draws the placeholder instead.
struct WatercolorRenderer: SceneRenderer {
    var kind: SceneRendererKind { .watercolor }

    /// Whether this renderer's own clock drives the picture: only the context's flag (app screen true; widgets and Reduce
    /// Motion false), as for the placeholder.
    static func drivesLimbClock(in context: SceneRenderContext) -> Bool {
        context.animatesLimbs
    }

    @MainActor
    func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> WatercolorSceneView {
        WatercolorSceneView(parameters: parameters, context: context, theme: theme)
    }
}

/// The watercolor picture: backdrop (sky, hill, line, projection, weather, focus track) and figure, each by `context.layers`.
struct WatercolorSceneView: View {
    let parameters: SceneParameters
    let context: SceneRenderContext
    let theme: SceneTheme

    var body: some View {
        GeometryReader { proxy in
            let layout = PlaceholderLayout(
                size: proxy.size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets
            )
            let palette = PlaceholderPalette(theme: theme, parameters: parameters, monochrome: context.drawsMonochrome)
            ZStack(alignment: .topLeading) {
                if context.layers.contains(.backdrop) {
                    WatercolorBackdrop(
                        parameters: parameters, layout: layout, palette: palette, theme: theme,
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
                        layout: layout,
                        theme: theme,
                        silhouette: context.drawsMonochrome ? palette.figure : nil
                    )
                }
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        }
    }
}
