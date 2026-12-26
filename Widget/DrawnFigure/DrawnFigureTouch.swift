#if LONGROAD_FREE
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// A finger on him (26 December 2026, D-UI-31; docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.4): at once three short pencil
/// strokes stand over his head, and with the next timeline, a moment later, he answers (`TouchHimIntent`, `DrawnFigureLife`).
///
/// A toggle, because WidgetKit keeps both its states drawn: a touch shows the other one without waiting for this process, and the new
/// timeline brings it back. No word stands on it and VoiceOver passes it by: the picture is one element, whose action opens the app.
struct DrawnFigureTouch: View {
    let place: SceneTouchPlace
    let daylight: SceneDaylight
    let isOneInk: Bool
    /// The Internal build can leave the strokes out, to see what they cost (`DrawnFigureTesterPick`).
    let hasStrokes: Bool
    let intent: TouchHimIntent

    var body: some View {
        let column: CGRect = place.column
        Toggle(isOn: false, intent: intent) {
            EmptyView()
        }
        .toggleStyle(DrawnFigureTouchStyle { isOn in face(isOn) })
        .frame(width: column.width, height: column.height)
        .contentShape(.rect)
        .offset(x: column.minX, y: column.minY)
        .transition(.identity)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func face(_ isOn: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if isOn, hasStrokes {
                // Laid in the picture's own coordinates.
                SceneTouchStrokes(place: place, daylight: daylight, isOneInk: isOneInk)
                    .offset(x: -place.column.minX, y: -place.column.minY)
            }
        }
        .contentShape(.rect)
        .contentTransition(.identity)
    }
}

/// The toggle drawn as its face alone.
private struct DrawnFigureTouchStyle<Face: View>: ToggleStyle {
    /// What it draws: `false` before the touch, `true` from the touch until the next timeline.
    @ViewBuilder let face: (Bool) -> Face

    func makeBody(configuration: Configuration) -> some View {
        face(configuration.isOn)
    }
}
#endif
