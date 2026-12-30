import Foundation

/// How much of his day a drawn widget gives the system at once (WidgetCore's `DrawnFigureLife.Room`).
public enum DrawnFigureWeight: String, Codable, Sendable, CaseIterable {
    case whole
    /// About half as much, in minutes that each ask little of the phone: to begin with, and for a phone that did not draw the whole of it.
    case light
}

/// What became of the last timeline a drawn widget of one kind and size gave the system (29 December 2026; Roger, Beta 2905.2 on the phone:
/// "完全就是静止不动的", it did not move at all).
///
/// WidgetKit draws a whole timeline at once, in the widget's process, into one file, and shows none of it before that is done. A phone that ends
/// the process on the way (it may hold some 30 MB) goes on showing what was there before: after an install the system's own placeholder, him standing
/// still, for good. Nothing tells the widget so, and nobody says how much a phone takes. So the widget notes how many entries its last timeline has
/// and which of them have been drawn, begins with a light one, and gives the whole once that has been drawn to its end.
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
    /// A whole one was not drawn to its end: this build gives this phone light ones from there on.
    public let isFirm: Bool
    /// When the first timeline of this build was made: since then the widget, or the build, has been here.
    public let since: Date
    public let entries: Int
    /// The texts of all its entries (`DrawnFigureMinute.texts`): what it weighs.
    public let texts: Int
    /// The entries that have been drawn, by their places in the timeline.
    public private(set) var drawn: [Int]
    /// Why he stands still in the last one of them drawn, in one word; nil: he moves.
    public private(set) var still: String?

    public init(build: String, made: Date, process: String, next: Next, entries: Int, texts: Int) {
        self.build = build
        self.made = made
        self.process = process
        self.weight = next.weight
        self.isFirm = next.isFirm
        self.since = next.since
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

    /// What a timeline is made by.
    public struct Next: Sendable, Equatable {
        public let weight: DrawnFigureWeight
        public let isFirm: Bool
        public let since: Date

        public init(weight: DrawnFigureWeight, isFirm: Bool, since: Date) {
            self.weight = weight
            self.isFirm = isFirm
            self.since = since
        }
    }

    /// How long the system surely needs no more to draw a timeline (seconds): one that is overtaken sooner says nothing of its weight.
    static let drawnWithin: TimeInterval = 60

    /// How much the next timeline holds, made at `now` by `process` of `build`, after `last`.
    ///
    /// **A new widget and a new build begin with a light one**, whatever the phone bears: that he moves at once is what counts then. When one has
    /// been drawn to its end the whole day follows; where another process finds that a whole one was not, that was too much, for good. (The
    /// process that made it may be drawing it yet. And if the system does not draw ahead at all, it stays with light ones, which is no loss to
    /// the eye.)
    public static func next(after last: DrawnFigureReceipt?, build: String, process: String, now: Date) -> Next {
        guard let last, last.build == build else { return Next(weight: .light, isFirm: false, since: now) }
        let since: Date = min(last.since, now)
        let hadTime: Bool = last.process != process && now.timeIntervalSince(last.made) >= drawnWithin
        let wasTooMuch: Bool = last.weight == .whole && !last.isDrawnWhole && hadTime
        if last.isFirm || wasTooMuch { return Next(weight: .light, isFirm: true, since: since) }
        return Next(weight: last.isDrawnWhole ? .whole : last.weight, isFirm: false, since: since)
    }
}
