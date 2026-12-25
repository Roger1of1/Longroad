import Foundation

/// How the picture answers a touch on one of its parts (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`,
/// section 3.4). The host sets `EnvironmentValues.sceneHighlight` while the part's answer stands, and `WatercolorBackdrop` draws it:
/// - the sky: its piece stands a little larger, grown up and away from the figure (`skyAnchor`);
/// - the hill: the ground's pencil line is drawn stronger, in its own colour, behind the figure's feet;
/// - the person: nothing in the picture (the figure keeps to its own life);
/// - nil, the default: every picture exactly as it was, so no widget and no image test changes.
///
/// The change takes `duration` and never overshoots. Where the picture is still (Reduce Motion, a critically hot device), it
/// happens at once.
enum SceneHighlight {
    /// The sky's piece while it answers, as a multiple of its size.
    static let skyScale: CGFloat = 1.06

    /// The point the sky's piece grows about: the lower corner of its paint (`SceneGeometry.skyReach`) that faces the figure, who is in
    /// the other half of the sky and lower. So it comes no nearer to him than it stands at rest; about its middle the grown-up in
    /// mid-stride would have met its edge on the smallest phones. `side`: 1 where the piece is in the right half, -1 in the left.
    static func skyAnchor(_ paint: CGRect, side: CGFloat) -> CGPoint {
        CGPoint(x: side > 0 ? paint.minX : paint.maxX, y: paint.maxY)
    }

    /// The ground line while it answers: its width as a multiple of the line's own, at full strength.
    static let lineScale: CGFloat = 1.7
    /// How long the change takes, in seconds.
    static let duration: Double = 0.18
}
