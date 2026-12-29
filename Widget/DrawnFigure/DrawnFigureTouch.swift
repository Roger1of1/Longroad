#if LONGROAD_FREE
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// A finger on him (26 December 2026, D-UI-31; docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.4): at once he turns his head
/// and looks at us, three short pencil strokes over his hair, and with the next timeline, a moment later, he goes on from there and answers
/// (`TouchHimIntent`, `DrawnFigureLife`).
///
/// A toggle, because WidgetKit keeps both its states drawn: a touch shows the other one without waiting for this process, and the new
/// timeline brings it back. The state everybody sees all day shows nothing: he and his picture lie under it, not in it. In the other one
/// stand `look`, whose timers count whether it is seen or not, and the strokes. No word stands on it.
///
/// Under the toggle lies a button with the same intent, for a touch the toggle does not take: he answers then too, only without the look at
/// once. At its first two checks on a simulator (28 December 2026) the toggle took none and the app opened. The widget's log says which of the
/// two a finger found (`TouchHimIntent.Control`); `TouchKindsView` asks the system which controls it touches at all.
///
/// Neither shows anything, but neither is empty (`SceneTouchArea`), and neither is hidden from VoiceOver.
struct DrawnFigureTouch<Look: View>: View {
    let place: SceneTouchPlace
    /// The picture's size.
    let size: CGSize
    let daylight: SceneDaylight
    let isOneInk: Bool
    /// The Internal build can leave the strokes out, to see what they cost (`DrawnFigureTesterPick`).
    let hasStrokes: Bool
    /// Whose touch it is.
    let widget: DrawnFigureWidgetName
    /// Him looking at us, over his place in a picture `size` large (`DrawnFigureLooksView`); nothing where he does not.
    @ViewBuilder let look: Look

    var body: some View {
        let column: CGRect = place.column
        let name: String = WidgetCopy.figure.text(WidgetLanguage.current)
        ZStack(alignment: .topLeading) {
            Button(intent: TouchHimIntent(widget, through: .button)) {
                SceneTouchArea()
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(name)
            Toggle(isOn: false, intent: TouchHimIntent(widget, through: .toggle)) {
                SceneTouchArea()
            }
            .toggleStyle(DrawnFigureTouchStyle { shown })
            .accessibilityLabel(name)
        }
        .frame(width: column.width, height: column.height)
        .offset(x: column.minX, y: column.minY)
        .transition(.identity)
    }

    /// What a touch shows until the next timeline.
    @ViewBuilder
    private var shown: some View {
        // Both laid in the picture's own coordinates, which begin over and before the column's. The look goes as it came, from one tenth to
        // the next: a fade, WidgetKit's own way from one entry to another, would be an opacity over live timers.
        look
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .offset(x: -place.column.minX, y: -place.column.minY)
            .frame(width: place.column.width, height: place.column.height, alignment: .topLeading)
            .transition(.identity)
        if hasStrokes {
            SceneTouchStrokes(place: place, daylight: daylight, isOneInk: isOneInk)
                .offset(x: -place.column.minX, y: -place.column.minY)
        }
    }
}

/// The toggle drawn without a switch: its label, which is where a finger finds it, and over that, from the touch until the next timeline, what
/// the touch shows.
private struct DrawnFigureTouchStyle<Shown: View>: ToggleStyle {
    @ViewBuilder let shown: Shown

    func makeBody(configuration: Configuration) -> some View {
        ZStack(alignment: .topLeading) {
            configuration.label
            if configuration.isOn { shown }
        }
        .contentTransition(.identity)
    }
}
#endif
