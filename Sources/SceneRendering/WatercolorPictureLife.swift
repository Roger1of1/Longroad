import FigureRig
import SceneEngine
import SwiftUI

/// What the picture gives the figure's frames besides the figure itself (picture 2, 10 November 2026): the figure's light,
/// and the ground its shadow falls on. `WatercolorSceneView` makes one from the scene's parameters and the time of day;
/// `WatercolorFigureLayer` draws with it, frame by frame, so the pool under the feet follows the pose the figure is drawn in.
struct WatercolorPictureLife {
    /// The figure's light, multiplied over it (`WatercolorArt.Daylight.figure`): white by day, in a sketch and in monochrome.
    var light: SceneColor = .white
    /// The light the pool of ground pigment under the figure is seen in; nil where there is no pool
    /// (`WatercolorSceneView.ground`).
    var ground: FigureGroundShadow.Light? = nil

    /// The pool under `pose` while the figure stands at `position` (`body`: another body than the reference, for its scale), under the
    /// ground line, or `onPath`, round his shoes on the coast's; nothing where the picture has none.
    @MainActor @ViewBuilder
    func shadow(
        under pose: FigurePose, at position: Double, layout: PlaceholderLayout, body: FigureBody?, onPath: Bool = false
    ) -> some View {
        if let ground {
            let pool: FigureGroundShadow = FigureGroundShadow
                .pool(under: pose, slopeDegrees: layout.figureSlopeDegrees, bodyHeight: FigureGroundShadow.bodyHeight(of: body))
                .lit(by: ground)
            let placement: FigurePlacement = FigurePlacement.scene(layout, at: position, bodyScale: FigureBodyFit.scale(of: body))
            if onPath {
                WatercolorPathShadow(pool: pool.onPath, placement: placement, layout: layout)
            } else {
                WatercolorGroundShadow(pool: pool, placement: placement, layout: layout)
            }
        }
    }
}
