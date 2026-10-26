import CoreGraphics
import Foundation

/// Where a picture's scene is laid out inside its canvas, as fractions of the canvas's height (top, bottom) and width (leading,
/// trailing): the slope, the figure and the weather go in the inset rect, while the sky, the hill and the ground line still fill
/// the whole canvas (`PlaceholderLayout`). Zero, the default, lays the scene out over the whole canvas, as every widget does.
///
/// Home's picture "painted on the page" (D-UI-14, variant P1) ends in a ragged wash edge about 9 pt inside its frame, so the app
/// insets its scene (22 pt at the top and 16 pt at the other sides of the 386 x 428 pt frame) and the edge only ever cuts wash
/// and the ends of the ground line, never the sun or the figure. Fractions keep that proportion on every iPhone, as the edge's
/// mask does: it is stretched over the frame.
public struct SceneLayoutInsets: Sendable, Equatable {
    public var top: Double
    public var leading: Double
    public var bottom: Double
    public var trailing: Double

    public init(top: Double, leading: Double, bottom: Double, trailing: Double) {
        self.top = top
        self.leading = leading
        self.bottom = bottom
        self.trailing = trailing
    }

    /// The scene over the whole canvas.
    public static let zero = SceneLayoutInsets(top: 0, leading: 0, bottom: 0, trailing: 0)

    /// The rect the scene is laid out in, for a canvas of `size` (never negative; an inset pair of 1 or more leaves no room).
    func frame(in size: CGSize) -> CGRect {
        let width = max(size.width, 0)
        let height = max(size.height, 0)
        let x = width * CGFloat(Self.unit(leading))
        let y = height * CGFloat(Self.unit(top))
        let innerWidth = max(width - x - width * CGFloat(Self.unit(trailing)), 0)
        let innerHeight = max(height - y - height * CGFloat(Self.unit(bottom)), 0)
        return CGRect(x: x, y: y, width: innerWidth, height: innerHeight)
    }

    /// A fraction clamped to [0, 1] (not finite: 0).
    private static func unit(_ value: Double) -> Double {
        value.isFinite ? min(max(value, 0), 1) : 0
    }
}
