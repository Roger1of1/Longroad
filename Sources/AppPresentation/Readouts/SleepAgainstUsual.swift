import Foundation
import VitalsCore

/// Last night's sleep beside the person's usual night: the two numbers behind "You slept less" (D-UI-25, the plan's 3.10 b).
/// Both or neither: half of the pair answers nothing ("less than what?").
public struct SleepAgainstUsual: Sendable, Equatable {
    public let slept: DurationParts
    public let usual: DurationParts

    /// How many minutes longer than usual last night was, as the two are written; negative: shorter.
    public var difference: Int {
        (slept.hours - usual.hours) * 60 + slept.minutes - usual.minutes
    }

    /// The night is as long as usual, in the words of every sentence about it (`NightHours.mostMinutesAsUsual`).
    public var isAsUsual: Bool {
        abs(difference) <= NightHours.mostMinutesAsUsual
    }

    /// `sleptHours`: last night's time asleep (`HomeReadoutsModel.sleptHours(drawn:)`); `usualHours`: the sleep series' own usual
    /// (`NotebookWeek.usual(_:)`), the value the week's tab draws. nil unless both are there.
    public static func make(sleptHours: Double?, usualHours: Double?) -> SleepAgainstUsual? {
        guard let sleptHours, let usualHours, usualHours > 0,
              let slept = DurationParts.make(hours: sleptHours), let usual = DurationParts.make(hours: usualHours) else { return nil }
        return SleepAgainstUsual(slept: slept, usual: usual)
    }
}
