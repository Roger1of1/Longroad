import Foundation

/// The one drawing of each age's walk that stands for him in a small still (`SceneFigureStill`): mid-step with both feet on the ground, the
/// drawing the sample was made with (D-UI-28, 25 December 2026; `docs/specs/ui-mocks/coast/pages.js`, `BODY`). Named by its share of the
/// walk, so that it is the same drawing whatever rate the walk is packed at (tools/drawn-home/pack.py). Foundation only.
public enum SceneStepStill {
    /// The walk itself: the child's day in the app may open with another clip (`SceneFrameReels`).
    public static func clip(_ age: SceneFrameAge) -> String { age.rawValue + ".walk" }

    /// How far through the walk the drawing is, 0 to 1.
    static func share(_ age: SceneFrameAge) -> Double {
        switch age {
        case .child: 0.2
        case .middle: 2.0 / 3
        case .old: 24.0 / 45
        }
    }

    /// The drawing's place among the walk's `count`; 0 for a walk without any.
    public static func frame(_ age: SceneFrameAge, of count: Int) -> Int {
        guard count > 1 else { return 0 }
        return min(Int((share(age) * Double(count)).rounded()), count - 1)
    }
}
