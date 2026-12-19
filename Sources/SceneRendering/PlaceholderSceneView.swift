import SceneEngine
import SwiftUI

/// 占位画面的组装：背景层（天空、天气、坡、投影、计时细线）+ 小人层，各自按 `context.layers` 取舍；小人层在 app 满屏自己驱动
/// 肢体动画（`PlaceholderRenderer.drivesLimbClock`）。
struct PlaceholderSceneView: View {
    let parameters: SceneParameters
    let context: SceneRenderContext
    let theme: SceneTheme

    var body: some View {
        GeometryReader { proxy in
            let layout = PlaceholderLayout(
                size: proxy.size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets,
                composition: context.composition, screenBottomInset: context.screenBottomInset
            )
            let palette = PlaceholderPalette(theme: theme, parameters: parameters, monochrome: context.drawsMonochrome)
            ZStack(alignment: .topLeading) {
                if context.layers.contains(.backdrop) {
                    PlaceholderBackdrop(
                        parameters: parameters, layout: layout, palette: palette,
                        fillsBlankSky: !(context.sketchesOnPage && !palette.paintsWash)
                    )
                    if layout.showsGround, let timer = context.focusTimer {
                        PlaceholderTimerTrack(timer: timer, anchor: parameters.position, layout: layout, color: palette.track)
                    }
                }
                if context.layers.contains(.figure) {
                    PlaceholderFigureLayer(
                        parameters: parameters,
                        drivesLimbClock: PlaceholderRenderer.drivesLimbClock(in: context),
                        travel: context.focusTimer?.travel,
                        layout: layout,
                        palette: palette
                    )
                }
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        }
    }
}
