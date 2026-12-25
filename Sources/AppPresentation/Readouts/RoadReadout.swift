import Foundation
import SceneEngine

/// Today's steps, as Home's entry, the card in Details and the Steps page say them (the road in the picture; D-UI-10 item 8, in the
/// words of D-UI-25, 25 December 2026). Pure: it selects and rounds, nothing is worked out again here.
///
/// - **Steps**: today's steps so far (`SceneTodayDetail.stepsNow`), a whole number.
/// - **By bedtime**: where today's pace leads (`StepsCurve.projection`, the dashed line's end), to the hundred, while that is more
///   than there are already; nil without a pace or a usual bedtime, and once that bedtime has passed.
/// - **Position**: where the person stands on the road (`SceneParameters.position`, a session's walk included), for the small drawing.
/// - **Waiting**: no picture (locked, no snapshot yet; the caller passes nil), or no step sample today.
///
/// Until 25 December 2026 the reading was the position in per cent, "62% of today's road": a place on a curve that also counts sleep,
/// which was read as a share of a goal. Last night's hours stood beside it; they are on the person's own card and page now.
public struct RoadReadout: Sendable, Equatable {

    public enum State: Sendable, Equatable {
        case reading(RoadReadout)
        case waiting
    }

    /// 0…1.
    public let position: Double
    public let steps: Int
    public let byBedtime: Int?

    public init(position: Double, steps: Int, byBedtime: Int?) {
        self.position = position
        self.steps = steps
        self.byBedtime = byBedtime
    }

    /// `parameters`: what the picture draws now (nil without a picture); `stepsNow`: today's steps so far; `projection`: the dashed
    /// line `StepsCurve.projection` gives for the same moment.
    public static func make(parameters: SceneParameters?, stepsNow: Double?, projection: [StepsCurve.Point]?) -> State {
        guard let parameters, parameters.position.isFinite, let stepsNow, stepsNow.isFinite, stepsNow >= 0 else { return .waiting }
        let steps = Int(stepsNow.rounded())
        let byBedtime: Int? = projection?.last.map { StepsCurve.estimate($0.steps) }.flatMap { $0 > steps ? $0 : nil }
        return .reading(RoadReadout(position: min(max(parameters.position, 0), 1), steps: steps, byBedtime: byBedtime))
    }
}
