import SceneEngine
import SwiftUI

/// Puts the watercolor figure on the hill: the point between its soles on the ground line at u (`WatercolorArt.feet`). Where
/// there is no ground (the circular family) it stands centred in the layout's figure box. Widgets show it still at the
/// parameters' position.
///
/// On the app screen (`drivesLimbClock`, ruling R-P6-6) this layer drives its own clock: `TimelineView(.animation)` gives the
/// limb phase (`LimbClock`) for the bob, the breath and the scarf, and a walking segment moves on along the line
/// (`Travel.position(at:)`). Under Reduce Motion the context has already turned that off.
struct WatercolorFigureLayer: View {
    let parameters: SceneParameters
    let drivesLimbClock: Bool
    let travel: SceneFocusTimer.Travel?
    let layout: PlaceholderLayout
    let theme: SceneTheme
    let silhouette: SceneColor?

    var body: some View {
        if drivesLimbClock {
            TimelineView(.animation(minimumInterval: SceneRenderingConstants.Animation.minimumFrameInterval)) { timeline in
                let phase = LimbClock.phase(at: timeline.date, posture: parameters.posture, spirit: parameters.spirit)
                placed(
                    WatercolorFigureStyle(parameters: parameters, animatesLimbs: true, limbPhase: phase),
                    at: position(at: timeline.date)
                )
            }
        } else {
            placed(WatercolorFigureStyle(parameters: parameters, animatesLimbs: false), at: parameters.position)
        }
    }

    /// A walking segment's continuous position along the line (families with a ground line only).
    private func position(at date: Date) -> Double {
        guard layout.showsGround, let travel else { return parameters.position }
        return travel.position(at: date)
    }

    private func placed(_ style: WatercolorFigureStyle, at position: Double) -> some View {
        let height: CGFloat = layout.figureSize * WatercolorArt.figureHeightShare
        let size: CGSize = WatercolorFigure.size(height: height)
        let scale: CGFloat = height / WatercolorArt.figurePixels.height
        let center: CGPoint
        if layout.showsGround {
            let foot: CGPoint = layout.groundPoint(at: position)
            center = CGPoint(
                x: foot.x - WatercolorArt.feet.x * scale + size.width / 2,
                y: foot.y - WatercolorArt.feet.y * scale + size.height / 2
            )
        } else {
            let box: CGRect = layout.figureFrame(at: position)
            center = CGPoint(x: box.midX, y: box.midY)
        }
        return WatercolorFigure(style: style, height: height, theme: theme, silhouette: silhouette)
            .scaleEffect(style.breathScale, anchor: WatercolorFigure.anchor(WatercolorArt.feet))
            .frame(width: size.width, height: size.height)
            .sceneFigureAnchor()
            .position(x: center.x, y: center.y + style.bobOffset * height)
    }
}
