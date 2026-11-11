import SwiftUI

/// The living sky's clock (`SkyLife`): hands `content` the seconds since the sky began, frame by frame, on the picture's own
/// clock (`SceneAnimationClock`), so it follows the picture's frame-rate policy to the letter: 30 frames a second at most
/// (`SceneRenderingConstants.Animation.minimumFrameInterval`, Roger's cap), 15 under Low Power Mode or when seriously hot, and
/// none while the app is not active, while the host pauses the picture (a sheet over Home), or while the picture is scrolled out
/// of sight. The first frame is at 0, the sky as painted; the context turns the clock off (`skyStart` nil) where there is
/// to be a still: widgets, Reduce Motion, critical heat.
struct SkyLifeClock<Content: View>: View {
    /// When the sky began (`WatercolorSceneView` keeps it).
    let start: Date
    /// Where the sky's pieces can draw, in this view's coordinates (the whole scene).
    let reach: CGRect
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        let start: Date = start
        SceneAnimationClock(reach: reach) { date in
            content(max(date.timeIntervalSince(start), 0))
        }
    }
}
