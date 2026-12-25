import Foundation

extension SceneParameters {

    /// These parameters without the mark of where the day is heading, the dashes and the small end dot ahead of his foot: for the
    /// pictures with no words beside them to say what the mark is, the scene Home and the Home Screen widgets (D-UI-25,
    /// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.1 and 3.10 (e): first-time users could not read it, and one took
    /// it for steps still to be walked). The Steps page keeps the mark, because it explains it there. Like
    /// `walkingByDay(focusActive:)` it is for the view: never for a stored snapshot, and he stays where he is on the road.
    public var withoutProjectedPosition: SceneParameters {
        projectedPosition == nil
            ? self
            : replacing(weather: weather, posture: posture, position: position, projectedPosition: nil, subtitle: subtitle)
    }
}
