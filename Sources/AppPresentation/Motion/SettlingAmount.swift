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

    /// A duration on its way to rest, in whole minutes split as the readout prints it. It settles within its hour (4 h 55 m
    /// from 4 h 31 m, 4 h 10 m from 4 h 0 m, 45 m from 41 m): the hours stand still and the minutes never show more digits than
    /// they end with, so the readout keeps its shape while it moves.
    public static func duration(minutes: Int, progress: Double) -> DurationParts {
        let total: Int = max(minutes, 0)
        let hours: Int = total / 60
        let onTheWay: Int = max(shown(total, progress: progress), hours * 60)
        return DurationParts(hours: hours, minutes: min(onTheWay, total) - hours * 60)
    }

    /// Which way a readout slides when its value changes from `old` to `new`: 1 up (it rose), -1 down, 0 for no change.
    public static func direction(from old: Int, to new: Int) -> Int {
        new > old ? 1 : (new < old ? -1 : 0)
    }
}
