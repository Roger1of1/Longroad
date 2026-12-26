import SwiftUI

/// The person as a small still on a page (D-UI-28, 25 December 2026): a morning's person on that night's bar, and today's on the road of the
/// Recovery page's card. One drawing of his own walk (`SceneStepStill`), `height` points tall, his feet at the middle of the view's foot.
/// Decorative: what it stands on says what it means.
public struct SceneFigureStill: View {
    private let drawn: SceneDrawnFigure
    private let height: CGFloat

    /// Nil without the drawn frames (the public build) or when their walk of `age` cannot be read: the caller draws something else.
    public init?(_ age: SceneFrameAge, frames: SceneFigureFrames?, height: CGFloat) {
        guard let drawn = frames?.stepStill(age) else { return nil }
        self.drawn = drawn
        self.height = height
    }

    public var body: some View {
        let scale: CGFloat = height / drawn.pixelSize.height
        let width: CGFloat = drawn.pixelSize.width * scale
        // His ground point, not the picture's middle, stands in the view's.
        let shift: CGFloat = width / 2 - drawn.originPixel.x * scale
        drawn.image
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: height)
            .offset(x: shift)
            .accessibilityHidden(true)
    }
}
