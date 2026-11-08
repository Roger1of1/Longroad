import Foundation

/// An ascending sequence of moments with a few more merged in, each moment once (8 November 2026, UI review U5): Home's text
/// schedule is the picture's (endless: the snapshot's transitions and every minute) with a focus session's boundaries
/// (`FocusPanelState.boundaries(of:)`), so that the session entry changes its stretch on the second. Pure; the app's
/// `HomeTextSchedule` wraps it around `SceneSchedule`'s entries.
public struct MergedMoments<Base: IteratorProtocol>: Sequence, IteratorProtocol where Base.Element == Date {
    private var base: Base
    private var extra: ArraySlice<Date>
    /// The base's next moment, read but not yet given out (an extra one came first).
    private var held: Date?

    /// `base`: ascending; `extra`: any order (sorted here), those not after `start` dropped (the base starts there).
    public init(_ base: Base, merging extra: [Date], after start: Date) {
        self.base = base
        self.extra = Set(extra.filter { $0 > start }).sorted()[...]
    }

    public mutating func next() -> Date? {
        let tick: Date? = held ?? base.next()
        held = nil
        guard let moment = extra.first else { return tick }
        guard let tick else {
            extra.removeFirst()
            return moment
        }
        if moment < tick {
            extra.removeFirst()
            held = tick
            return moment
        }
        if moment == tick {
            extra.removeFirst()
        }
        return tick
    }
}

extension MergedMoments: Sendable where Base: Sendable {}
