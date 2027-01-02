import Foundation
import SceneEngine

/// Where he stands on the Home Screen widget whose road goes back under his steps (1 January 2027, D-UI-35;
/// docs/plans/2027-01-01-widget-film.md, 3.4): always at the same place of the picture. The road moves now, so the picture follows him, as a
/// film follows somebody who walks. How far the day's steps have taken him, Home and the painted widgets say as before.
///
/// Behind him there is room for the seated child, who leans on a hand, and for the older man's cane; the rest of the picture lies before him.
/// On the medium widget's steepest road that place lies past the road's end, where his hair would leave the picture: there he stands at the
/// end, at 0.27 of the width.
///
/// Foundation only, so it is checked off the Mac (`SceneGroundStripTests`).
public enum SceneLivingStand {
    /// How far from the picture's left edge he stands, a share of its width.
    public static func share(_ canvas: SceneCanvas) -> Double {
        canvas == .systemSmall ? 0.36 : 0.32
    }

    /// The position on the road (`SceneParameters.position`, 0 to 1) at which he stands there, on a road of `slope` in a picture of `size`; the
    /// road's end where it is shorter.
    public static func position(canvas: SceneCanvas, slope: SlopeTier, size: CGSize) -> Double {
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
        let start: CGFloat = layout.groundPoint(at: 0).x
        let length: CGFloat = layout.groundPoint(at: 1).x - start
        guard length > 0 else { return 0 }
        let along: CGFloat = (size.width * CGFloat(share(canvas)) - start) / length
        return min(max(Double(along), 0), 1)
    }

    /// How far a picture of `size` shows the road behind that place and before it, measured along its width in units of the drawn people: who comes
    /// or goes is in it only there.
    public static func reach(canvas: SceneCanvas, slope: SlopeTier, size: CGSize) -> (behind: Double, before: Double) {
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
        let unit: CGFloat = layout.figureHeight / CGFloat(SceneTouchPlace.childUnits)
        guard unit > 0 else { return (0, 0) }
        let x: CGFloat = layout.groundPoint(at: position(canvas: canvas, slope: slope, size: size)).x
        return (Double(x / unit), Double((size.width - x) / unit))
    }
}
