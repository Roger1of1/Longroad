import Foundation

/// A measured number on its way to rest (docs/specs/notebook-motion.md, "Measured numbers settle"): the hero readout of a card
/// (6,240 steps; 46 ms; 4 h 10 m) starts at `NotebookMotion.Number.startShare` of its value and settles on it. Pure: what is
/// shown at each moment of the way; the view formats it as it formats the value itself.
public enum SettlingAmount {

    /// The whole number shown when `progress` (0…1) of the way from the starting share to `value` is done. It never leaves the
    /// range between the two, and it is `value` exactly at the end. Small values start on their value (92 % of 5 is 5).
    public static func shown(_ value: Int, progress: Double, startShare: Double = NotebookMotion.Number.startShare) -> Int {
        guard progress.isFinite, progress < 1 else { return value }
        let start: Double = (Double(value) * startShare).rounded()
        let travelled: Double = start + (Double(value) - start) * max(progress, 0)
        let lower: Double = min(start, Double(value))
        let upper: Double = max(start, Double(value))
        return Int(min(max(travelled.rounded(), lower), upper))
    }

    /// Whether `value` moves at all as it settles: a value whose starting share rounds to itself stays still.
    public static func travels(_ value: Int, startShare: Double = NotebookMotion.Number.startShare) -> Bool {
        shown(value, progress: 0, startShare: startShare) != value
    }

    /// A duration on its way to rest, in whole minutes split as the readout prints it. `keepsHours` holds the hours' place
    /// while less than an hour is shown (4 h 10 m settles from 3 h 50 m; 1 h 2 m from 0 h 57 m), so the readout keeps its shape
    /// while it moves.
    public static func duration(minutes: Int, progress: Double, keepsHours: Bool) -> DurationParts {
        let total: Int = max(shown(minutes, progress: progress), 0)
        guard keepsHours || total >= 60 else { return DurationParts(hours: 0, minutes: total) }
        return DurationParts(hours: total / 60, minutes: total % 60)
    }

    /// Which way a readout slides when its value changes from `old` to `new`: 1 up (it rose), -1 down, 0 for no change.
    public static func direction(from old: Int, to new: Int) -> Int {
        new > old ? 1 : (new < old ? -1 : 0)
    }
}
