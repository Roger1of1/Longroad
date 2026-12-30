import Foundation

/// How much of his day a drawn widget gives the system at once (WidgetCore's `DrawnFigureLife.Room`), the least first.
public enum DrawnFigureWeight: String, Codable, Sendable, CaseIterable, Comparable {
    /// He walks, and does nothing else: a fifth of a light one. What a new widget and a new build begin with, and what is left for a phone that does
    /// not draw a light one to its end either.
    case bare
    /// About half of the whole, in minutes that each ask little of the phone.
    case light
    case whole

    private var step: Int {
        switch self {
        case .bare: 0
        case .light: 1
        case .whole: 2
        }
    }

    public static func < (one: Self, other: Self) -> Bool { one.step < other.step }

    /// The next heavier one; the heaviest is followed by itself.
    var more: Self { self == .bare ? .light : .whole }
    /// The next lighter one; so is the lightest.
    var less: Self { self == .whole ? .light : .bare }
}

/// What became of the last timeline a drawn widget of one kind and size gave the system (29 December 2026; Roger, Beta 2905.2 on the phone:
/// "完全就是静止不动的", it did not move at all).
///
/// WidgetKit draws a whole timeline at once, in the widget's process, into one file, and shows none of it before that is done. A phone that ends
/// the process on the way (it may hold some 30 MB) goes on showing what was there before: after an install the system's own placeholder, him standing
/// still, for good. Nothing tells the widget so, and nobody says how much a phone takes. So the widget notes how many entries its last timeline has
/// and which of them have been drawn, begins with the lightest there is, and gives more whenever one has been drawn to its end (`next`).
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
    /// The most this build gives this phone: less than the whole once two of a weight were not drawn to their end.
    public let most: DrawnFigureWeight
    /// The weights of which one was not.
    public let missed: [DrawnFigureWeight]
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
        self.most = next.most
        self.missed = next.missed
        self.since = next.since
        self.entries = entries
        self.texts = texts
        self.drawn = []
    }

    /// The system came to its end: the last entry has been drawn.
    public var isDrawnWhole: Bool { entries <= 0 || drawn.contains(entries - 1) }

    /// Its weight for the diagnostics report, with what this phone has not drawn to its end and the most it is given since.
    public var weightInWords: String {
        let failed: String = missed.isEmpty ? "" : ", missed " + missed.map(\.rawValue).joined(separator: " and ")
        return weight.rawValue + failed + (most == .whole ? "" : ", at most " + most.rawValue)
    }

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
        public let most: DrawnFigureWeight
        public let missed: [DrawnFigureWeight]
        public let since: Date

        public init(weight: DrawnFigureWeight, most: DrawnFigureWeight = .whole, missed: [DrawnFigureWeight] = [], since: Date) {
            self.weight = weight
            self.most = most
            self.missed = missed
            self.since = since
        }

        /// When the system is asked for the next one at the latest, because it may hold more than this one: five minutes from `now`, the least
        /// WidgetKit likes between two. Only in the first hour, while somebody is looking at the new widget; nil: his day says when.
        public func soon(after now: Date) -> Date? {
            weight < most && now < since.addingTimeInterval(3_600) ? now.addingTimeInterval(300) : nil
        }
    }

    /// How much the next timeline holds, made at `now` by `process` of `build`, after `last`.
    ///
    /// **A new widget and a new build begin with the lightest one there is**, whatever the phone bears: that he moves at once is what counts then
    /// (Roger, 29 December 2026: "你要确保新包出来的 widget 它是能动的", the next package's widget has to move). Each one that has been drawn to its end
    /// is followed by one a step heavier. One that another process finds was not is followed by one a step lighter, for the process that made
    /// it ended on the way; the second time at the same weight that is the most this build gives this phone. Until the lighter one is drawn the
    /// screen goes on with what it had, in which he moves.
    ///
    /// (The same process may be drawing the last one yet, and says nothing. And if a system does not draw ahead at all, he only walks: that too
    /// is a widget that moves.)
    public static func next(after last: DrawnFigureReceipt?, build: String, process: String, now: Date) -> Next {
        guard let last, last.build == build else { return Next(weight: .bare, since: now) }
        let since: Date = min(last.since, now)
        if last.isDrawnWhole { return Next(weight: min(last.weight.more, last.most), most: last.most, missed: last.missed, since: since) }
        guard last.process != process else { return Next(weight: last.weight, most: last.most, missed: last.missed, since: since) }
        let isSecond: Bool = last.missed.contains(last.weight)
        return Next(
            weight: last.weight.less, most: isSecond && last.weight > .bare ? last.weight.less : last.most,
            missed: isSecond ? last.missed : last.missed + [last.weight], since: since
        )
    }
}

/// That a drawn widget is being worked out (30 December 2026): a mark its provider leaves before it reads the person's day from the app's store,
/// and takes away with the answer.
///
/// Between the two a phone may end the widget's process, or the reading may never come back. WidgetKit is given no timeline then, says nothing of
/// it, and goes on showing the placeholder, him standing still, as often as it asks. No simulator check would find it, for none has a day to read.
/// So where two processes in a row did not come back the third gives him without his day: out walking, as he waits for one.
public struct DrawnFigureReading: Codable, Sendable, Equatable {
    public let build: String
    public let process: String
    /// How many processes in a row had set out before this one and not come back.
    public let lost: Int

    /// The mark `process` of `build` leaves where it finds `last`.
    public init(after last: DrawnFigureReading?, build: String, process: String) {
        self.build = build
        self.process = process
        guard let last, last.build == build else {
            lost = 0
            return
        }
        lost = last.process == process ? last.lost : last.lost + 1
    }

    /// He is given without his day this time.
    public var isWithoutDay: Bool { lost >= 2 }
}
