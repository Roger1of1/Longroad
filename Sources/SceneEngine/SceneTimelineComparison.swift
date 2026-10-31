import Foundation

/// Whether two snapshots draw the same picture over a window (30 October 2026, `docs/research/2026-10-30-update-latency.md`).
/// The app reloads the widget for a posture or position refresh only when the picture would differ from the one the widget was
/// last reloaded with, so a refresh that changes nothing visible spends no reload (spec 10.6 "刷新"). Pure and deterministic; it
/// reads snapshots and changes no output of the engine.
///
/// Both snapshots are expanded with `SceneTimelineBuilder.entries(snapshot:from:until:)` over the same window, the expansion the
/// widget draws. The pictures are the same when both have the same entry dates, age-line flags and parameters, except that the
/// position and the dashed projection may each differ by less than `positionTolerance` (a share of the road, `u ∈ [0, 1]`), and
/// the projection must be drawn in both or in neither. Callers compare with the snapshot of the last reload, not the previous
/// refresh, so small moves add up until they are visible.
public enum SceneTimelineComparison {

    public static func drawsSame(
        _ previous: SceneSnapshot, _ next: SceneSnapshot, from: Date, until: Date, positionTolerance: Double
    ) -> Bool {
        let lhs = SceneTimelineBuilder.entries(snapshot: previous, from: from, until: until)
        let rhs = SceneTimelineBuilder.entries(snapshot: next, from: from, until: until)
        guard lhs.count == rhs.count else { return false }
        for (left, right) in zip(lhs, rhs) {
            guard left.date == right.date, left.showsAgeLine == right.showsAgeLine,
                  drawsSame(left.parameters, right.parameters, positionTolerance: positionTolerance) else { return false }
        }
        return true
    }

    /// Every field equal, except position and projection within `positionTolerance` (the projection drawn in both or neither).
    static func drawsSame(_ lhs: SceneParameters, _ rhs: SceneParameters, positionTolerance: Double) -> Bool {
        guard abs(lhs.position - rhs.position) < positionTolerance else { return false }
        switch (lhs.projectedPosition, rhs.projectedPosition) {
        case (nil, nil):
            break
        case (let left?, let right?):
            guard abs(left - right) < positionTolerance else { return false }
        default:
            return false
        }
        let aligned = lhs.replacing(
            weather: lhs.weather, posture: lhs.posture, position: rhs.position, projectedPosition: rhs.projectedPosition,
            subtitle: lhs.subtitle
        )
        return aligned == rhs
    }
}
