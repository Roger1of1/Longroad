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

/// His head as a small square still (D-UI-30, 26 December 2026: "Last night" in Details): the same drawing as `SceneFigureStill`, so large that
/// the head and the scarf under it fill the square it is given. Decorative.
public struct SceneFigurePortrait: View {
    private let drawn: SceneDrawnFigure
    private let head: SceneStepStill.Head

    /// Nil without the drawn frames, as `SceneFigureStill`.
    public init?(_ age: SceneFrameAge, frames: SceneFigureFrames?) {
        guard let drawn = frames?.stepStill(age) else { return nil }
        self.drawn = drawn
        head = SceneStepStill.head(age)
    }

    public var body: some View {
        GeometryReader { proxy in
            let height: CGFloat = min(proxy.size.width, proxy.size.height) / CGFloat(head.side)
            drawn.image
                .resizable()
                .interpolation(.high)
                .frame(width: drawn.pixelSize.width * height / drawn.pixelSize.height, height: height)
                .offset(x: -CGFloat(head.left) * height)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}
