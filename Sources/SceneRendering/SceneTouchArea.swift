import SwiftUI

/// What a control laid over a widget's picture is filled with where it shows nothing: white of a thousandth, which nobody sees (28 December
/// 2026).
///
/// A control of which nothing at all is drawn is none on the Home Screen. `Color.clear` lets the touch through to the picture under it, and the
/// app opens; `contentShape` changes nothing there, because WidgetKit does not read it. So it was on the living widget at its first check on a
/// simulator (docs/handoffs/living-widget.md, "The touch"). `WidgetPictureGuardTests` keeps `Color.clear` out of the widget's controls.
public struct SceneTouchArea: View {
    public init() {}

    public var body: some View {
        Color.white.opacity(0.001)
    }
}
