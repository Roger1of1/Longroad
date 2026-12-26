import Foundation

/// The band of sky the Home Screen widgets' one line of words stands in (25 December 2026, D-UI-25): along the picture's top, over
/// the sky's piece on either side, so that the words never touch the sun, the cloud or the rain.
///
/// Ruled values: 10 to 28 pt of a small widget 170 pt high, with words of 14 pt; 10 to 30 pt of a medium one, with words of 16 pt
/// (at 14 they look lost in its wider sky). The band, the room of the small second line under it and what the hill's word keeps from the
/// bottom are shares of the picture's height, as the picture itself is, so they keep their places on every size of widget; the insets and
/// the words' sizes are points on all of them.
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
    /// The size of the two words a touch writes on the picture, by the sky's piece and in the hill, at the default text size (pt).
    public let wordSize: CGFloat
    /// What the hill's word keeps from the picture's side and from its bottom (pt).
    let hillInset: CGFloat
    let hillBottom: CGFloat
    /// The height of the small second line's room under the band (pt).
    public let hintHeight: CGFloat

    /// The small second line's size at the default text size, and the width of its room (pt): "Tap for more" and its translation, at the
    /// largest that room's height holds.
    public static let hintSize: CGFloat = 12
    static let hintWidth: CGFloat = 90
    /// The longest word by the sky's piece ("Medium energy") and in the hill ("7-night recovery: very low"), in either language, as
    /// multiples of their size.
    static let longestEnergyWord: CGFloat = 6.35
    static let longestRecoveryWord: CGFloat = 10.2
    /// What a word that shares the line's band leaves the line after a touch, in the same way: enough for a usual morning's hours at their
    /// full size ("Slept 5h 50m, usually 7h 36m"), and for the longest line there is at 0.94 of it ("Slept 10h 40m, usually 8h 40m").
    /// With more the word would stand too far from the sky's piece.
    static let answerRoom: CGFloat = 11.3
    /// How far a line too long for the picture is set smaller, as a share of its size: far enough for every line at every size of
    /// text and widget, so none is ever cut (`WidgetWordsWidthTests`).
    public static let smallestScale: CGFloat = 0.55
    /// The height of a line's ink, from its tallest letter to its longest tail, as a share of its size (the app's own face).
    static let inkHeight: CGFloat = 0.95

    public var height: CGFloat { bottom - top }

    /// The words' size where the person's text size asks for `scale` times the default one: as large as it asks, and no larger than
    /// the band is high, so that larger words do not reach the sun or his head either.
    public func wordsSize(scale: CGFloat) -> CGFloat {
        min(textSize * max(scale, 0), height / Self.inkHeight)
    }

    /// The size of one of the two words at that text size, in a room `roomHeight` high (`SceneLinePlaces.Word`), in the same way.
    public func wordSize(scale: CGFloat, roomHeight: CGFloat) -> CGFloat {
        min(wordSize * max(scale, 0), max(roomHeight, 0) / Self.inkHeight)
    }

    /// The small second line's size at that text size, in the same way.
    public func hintSize(scale: CGFloat) -> CGFloat {
        min(Self.hintSize * max(scale, 0), hintHeight / Self.inkHeight)
    }

    /// The band of a picture `size` large in the family `canvas`; nil for a family with no line of words in its sky (the Lock
    /// Screen's two, and the app's own screen, whose headline has a column of its own).
    public init?(canvas: SceneCanvas, size: CGSize) {
        let bottomShare: CGFloat
        let hillShare: CGFloat
        switch canvas {
        case .systemSmall:
            bottomShare = 28.0 / 170
            hillShare = 6.0 / 170
            textSize = 14
            wordSize = 12.5
            hillInset = 12
        case .systemMedium:
            bottomShare = 30.0 / 170
            hillShare = 7.0 / 170
            textSize = 16
            wordSize = 14
            hillInset = 16
        case .accessoryRectangular, .accessoryCircular, .appScreen:
            return nil
        }
        let height: CGFloat = max(size.height, 0)
        top = height * 10 / 170
        bottom = height * bottomShare
        hillBottom = height * hillShare
        hintHeight = height * 14 / 170
        inset = 10
    }
}
