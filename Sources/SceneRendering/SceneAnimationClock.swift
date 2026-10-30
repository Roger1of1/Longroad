import CoreGraphics
import SwiftUI

/// The app screen's animation clock (ruling R-P6-6), on which both figure layers draw their moving figure:
/// `TimelineView(.animation)` at 30 frames a second at most (`SceneRenderingConstants.Animation.minimumFrameInterval`, Roger's
/// cap), each frame's date handed to `content`.
///
/// It holds the last frame drawn while the figure cannot be seen, and goes on from the clock's time when it can: the rig and a
/// walking segment's travel follow the clock, so the figure is where it would have walked to. The walk draws about 184 strips a
/// frame (D-UI-16; the figure-animation handoff, backlog item 1, its cost). It holds
/// - while the app is not active (`scenePhase`: in the background, in the app switcher, under Control Center);
/// - while the host hides the picture (`sceneAnimationPaused`: Home under a full-height sheet);
/// - while `reach`, where the figure can draw, lies wholly outside where the scroll view that holds the picture shows its content
///   (Home scrolled down to its Notes; `SceneViewport`). Any overlap keeps it running, so a picture in sight looks the same.
struct SceneAnimationClock<Content: View>: View {
    /// Where the figure can draw, in this view's coordinates: a figure layer fills its scene, so these are the layout's.
    let reach: CGRect
    @ViewBuilder let content: (Date) -> Content

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.sceneAnimationPaused) private var hostPaused
    /// Some of `reach` lies where the scroll view shows its content, or there is no scroll view.
    @State private var inViewport = true

    var body: some View {
        let reach: CGRect = reach
        TimelineView(
            .animation(minimumInterval: SceneRenderingConstants.Animation.minimumFrameInterval, paused: isPaused)
        ) { timeline in
            content(timeline.date)
        }
        .onGeometryChange(for: Bool.self) { proxy in
            let viewport: CGRect? = SceneViewport.viewport(
                scrollBounds: proxy.bounds(of: .scrollView), windowTop: -proxy.frame(in: .global).minY
            )
            return SceneViewport.shows(reach, in: viewport)
        } action: { shows in
            inViewport = shows
        }
    }

    private var isPaused: Bool {
        scenePhase != .active || hostPaused || !inViewport
    }
}
