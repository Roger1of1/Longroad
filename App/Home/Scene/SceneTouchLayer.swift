import AppPresentation
import SceneRendering
import SwiftUI

/// The clear layer over the scene Home's picture that hears its touches (D-UI-25, 25 December 2026). Where a touch lands is
/// `SceneTouchMap`'s to say; what it does is the page's (`HomeScenePage`). One layer, not a button on each part: the parts lie over one
/// another (his feet on the road, the road under the sky), and one place decides whose a point is.
///
/// A touch counts as the finger lifts, where it first came down, and only if it has stayed there: once it has moved
/// `NotebookMotion.Pull.startDistance` it is the Notebook's (`NotebookPull`, which hears the same finger) or nobody's.
///
/// Hidden from VoiceOver, which has the picture's own actions for the same pages (`ScenePictureActions`).
struct SceneTouchLayer: View {
    let map: SceneTouchMap
    /// What the touch landed on; nil: the picture where no part is.
    let touched: (SceneTouchMap.Target?) -> Void

    @State private var finger = Finger()

    var body: some View {
        Color.clear
            .contentShape(.rect)
            .gesture(touch)
            .accessibilityHidden(true)
    }

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { (value: DragGesture.Value) in
                finger.moved(value)
            }
            .onEnded { (value: DragGesture.Value) in
                finger.moved(value)
                if finger.lifted() { touched(map.target(at: value.startLocation)) }
            }
    }

    /// The finger on the picture: how far it has been from where it came down. Kept beside the view and not in its state, because
    /// nothing drawn depends on it. A finger the system took away (a call) never lifts; the next one starts afresh.
    @MainActor
    private final class Finger {
        private var start: CGPoint?
        private var farthest: Double = 0

        func moved(_ value: DragGesture.Value) {
            if start != value.startLocation {
                start = value.startLocation
                farthest = 0
            }
            let travel: Double = Double(hypot(value.translation.width, value.translation.height))
            farthest = max(farthest, travel)
        }

        /// Whether it stayed where it came down.
        func lifted() -> Bool {
            defer {
                start = nil
                farthest = 0
            }
            return SceneTouch.stayed(farthest: farthest)
        }
    }
}
