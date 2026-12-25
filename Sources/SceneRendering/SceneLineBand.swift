import Foundation

/// The band of sky the Home Screen widgets' one line of words stands in (25 December 2026, D-UI-25): along the picture's top, over
/// the sky's piece on either side, so that the words never touch the sun, the cloud or the rain.
///
/// Ruled values: 10 to 28 pt of a small widget 170 pt high, with words of 14 pt; 10 to 30 pt of a medium one, with words of 16 pt
/// (at 14 they look lost in its wider sky). The band is a share of the picture's height, so it keeps its place on every size of
/// widget; the inset and the words' size are points on all of them.
///
/// Foundation only, so the picture is held against it off the Mac (`SceneLineBandTests`); `tools/watercolor-art/scene_picture.py`
/// copies it (`LINE_BAND`): change both together.
public struct SceneLineBand: Sendable, Equatable {
    /// The band's top and its bottom, from the picture's top (pt).
    public let top: CGFloat
    public let bottom: CGFloat
    /// The room the words keep from the picture's left and right edge (pt).
    public let inset: CGFloat
    /// The words' size at the default text size (pt).
    public let textSize: CGFloat

    public var height: CGFloat { bottom - top }

    /// The band of a picture `size` large in the family `canvas`; nil for a family with no line of words in its sky (the Lock
    /// Screen's two, and the app's own screen, whose headline has a column of its own).
    public init?(canvas: SceneCanvas, size: CGSize) {
        let bottomShare: CGFloat
        switch canvas {
        case .systemSmall:
            bottomShare = 28.0 / 170
            textSize = 14
        case .systemMedium:
            bottomShare = 30.0 / 170
            textSize = 16
        case .accessoryRectangular, .accessoryCircular, .appScreen:
            return nil
        }
        let height: CGFloat = max(size.height, 0)
        top = height * 10 / 170
        bottom = height * bottomShare
        inset = 10
    }
}
