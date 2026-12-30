import Foundation

/// How much of his day a drawn widget gives the system at once (WidgetCore's `DrawnFigureLife.Room`).
public enum DrawnFigureWeight: String, Codable, Sendable, CaseIterable {
    case whole
    /// About half as much: for a phone that did not draw the whole of it.
    case light
}

/// What became of the last timeline a drawn widget of one kind and size gave the system (29 December 2026; Roger, Beta 2905.2 on the phone:
/// "完全就是静止不动的", it did not move at all).
///
/// WidgetKit draws a whole timeline at once, in the widget's process, into one file, and shows none of it before that is done. A phone that ends
/// the process on the way (it may hold some 30 MB) goes on showing what was there before: after an install the system's own placeholder, him standing
/// still, for good. Nothing tells the widget so, and nobody says how much a phone takes. So the widget notes how many entries its last timeline has
/// and which of them have been drawn; where another process finds that the last of them never was, it gives about half as much.
///
/// Here and not in WidgetCore because the app links this package alone: it lists the receipts in the diagnostics report a person may choose to
/// share, so that a widget that stands still says why. Counts, the build and when: nothing of the person's day.
public struct DrawnFigureReceipt: Codable, Sendable, Equatable {
    /// The build that made it. What was too much of one build's day need not be of the next one's.
    public let build: String
    public let made: Date
    /// The process that made it, and that draws it, by a name of its own.
    public let process: String
    public let weight: DrawnFigureWeight
    /// The light one was not drawn to its end either, so it is not the weight: this build gives the whole and tries no other any more.
    public let isFirm: Bool
    public let entries: Int
    /// The texts of all its entries (`DrawnFigureMinute.texts`): what it weighs.
    public let texts: Int
    /// The entries that have been drawn, by their places in the timeline.
    public private(set) var drawn: [Int]
    /// Why he stands still in the last one of them drawn, in one word; nil: he moves.
    public private(set) var still: String?

    public init(build: String, made: Date, process: String, weight: DrawnFigureWeight, isFirm: Bool = false, entries: Int, texts: Int) {
        self.build = build
        self.made = made
        self.process = process
        self.weight = weight
        self.isFirm = isFirm
        self.entries = entries
        self.texts = texts
        self.drawn = []
    }

    /// The system came to its end: the last entry has been drawn.
    public var isDrawnWhole: Bool { entries <= 0 || drawn.contains(entries - 1) }

    /// The entry at `place` has been drawn. false: it had been before (WidgetKit draws an entry in every light and ink it may need).
    public mutating func drew(_ place: Int, still: String?) -> Bool {
        guard place >= 0, place < entries, !drawn.contains(place) else { return false }
        drawn.append(place)
        self.still = still
        return true
    }

    /// How much the next timeline holds, made by `process` of `build`, after `last`. The process that made `last` may be drawing it yet, so where
    /// it is still the same one nothing changes; and what was light stays light.
    public static func next(after last: DrawnFigureReceipt?, build: String, process: String) -> (weight: DrawnFigureWeight, isFirm: Bool) {
        guard let last, last.build == build else { return (.whole, false) }
        guard !last.isFirm, !last.isDrawnWhole, last.process != process else { return (last.weight, last.isFirm) }
        return last.weight == .whole ? (.light, false) : (.whole, true)
    }
}
