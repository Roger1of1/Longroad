import Foundation

/// How much a drawn widget gives the system at once, the least first. In each of them he is in the film of his day and moves; the names stand in the
/// diagnostics report.
public enum DrawnFigureWeight: String, Codable, Sendable, CaseIterable, Comparable {
    /// What he does now, over a ground that stands still, and nothing after it: a timeline of one entry, the least a widget that moves can have.
    case oneEntry = "one entry"
    /// His day, over a ground that stands still: half of what counts in the whole while he walks.
    case stillGround = "still ground"
    /// His day, and the ground that goes back with his steps.
    case whole

    private var step: Int {
        switch self {
        case .oneEntry: 0
        case .stillGround: 1
        case .whole: 2
        }
    }

    public static func < (one: Self, other: Self) -> Bool { one.step < other.step }

    /// Whether the ground goes back under him.
    public var groundMoves: Bool { self == .whole }

    /// The next heavier one; the heaviest is followed by itself.
    var more: Self { self == .oneEntry ? .stillGround : .whole }
    /// The next lighter one; the lightest is, too.
    var less: Self { self == .whole ? .stillGround : .oneEntry }
}

/// What became of the last timeline a drawn widget of one kind and size gave the system (29 December 2026; Roger, Beta 2905.2 on the phone:
/// "完全就是静止不动的", it did not move at all).
///
/// WidgetKit draws a whole timeline at once, in the widget's process, into one file, and shows none of it before that is done. A phone that ends
/// the process on the way (it may hold some 30 MB) goes on showing what was there before: after an install the system's own placeholder, him standing
/// still, for good. Nothing tells the widget so, and nobody says how much a phone takes. So the widget notes how many entries its last timeline has
/// and which of them have been drawn, and gives less after one that was not drawn to its end (`next`).
///
/// Here and not in WidgetCore because the app links this package alone: it lists the receipts in the diagnostics report a person may choose to
/// share, so that a widget that stands still says why. Counts, the build and when: nothing of the person's day.
public struct DrawnFigureReceipt: Codable, Sendable, Equatable {
    /// How long a widget that has just come, or come with a new build, is new (29 December 2026).
    public static let newFor: TimeInterval = 3_600
    /// How long the process that made a timeline may be at drawing it; after that it was not drawn, though the process is still there.
    static let drawsFor: TimeInterval = 60

    /// The build that made it. What was too much of one build's day need not be of the next one's.
    public let build: String
    public let made: Date
    /// The process that made it, and that draws it, by a name of its own.
    public let process: String
    public let weight: DrawnFigureWeight
    /// The most this build gives this phone: less than the whole once two of a weight, one after the other, were not drawn to their end.
    public let most: DrawnFigureWeight
    /// The weights of which the last one was not.
    public let missed: [DrawnFigureWeight]
    /// When the first timeline of this build was made: since then the widget, or the build, has been here.
    public let since: Date
    /// Whether one of this build's timelines before it was drawn to its end; nil in a receipt of a build that did not ask yet.
    let hadDrawn: Bool?
    public let entries: Int
    /// The timers of all its entries: what it weighs.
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
        self.hadDrawn = next.hasDrawn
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
        /// How long a timeline is, and how soon the next one is asked for (the review of 2 January 2027).
        public enum Pace: Sendable, Equatable {
            /// As long as his day, and the next one in an hour or two.
            case usual
            /// The last one was not drawn to its end, and this one may not be either: the next one soon. But none comes sooner once there is nothing
            /// lighter to give: where no timeline is ever said to be drawn, the system's allowance for the day would be used up by noon.
            case soon
            /// The widget or its build has just come, and none of its timelines has been drawn to its end yet: a short one that shows all there is, and
            /// the next one soon. If a phone ended the process over a long one, the system's placeholder would stand still for two hours.
            case first
        }

        public let weight: DrawnFigureWeight
        public let most: DrawnFigureWeight
        public let missed: [DrawnFigureWeight]
        public let since: Date
        public let pace: Pace
        /// Whether one of this build's timelines has been drawn to its end.
        public let hasDrawn: Bool

        public init(
            weight: DrawnFigureWeight, most: DrawnFigureWeight = .whole, missed: [DrawnFigureWeight] = [], since: Date, pace: Pace = .usual,
            hasDrawn: Bool = true
        ) {
            self.weight = weight
            self.most = most
            self.missed = missed
            self.since = since
            self.pace = pace
            self.hasDrawn = hasDrawn
        }
    }

    /// How much the next timeline holds, made at `now` by `process` of `build`, after `last`.
    ///
    /// **A new widget and a new build begin with the whole** (1 January 2027): in the film it is lighter than what the phone moved the day before,
    /// and what somebody who has just put it there wants to see is the road that goes by. One that was not drawn to its end is followed by one a step
    /// lighter, for mostly the process that made it ended on the way. Once that one is drawn the heavier one is tried again, for a process may end for
    /// many reasons; if it is not drawn then either, the lighter one is the most this build gives this phone. Until one is drawn the screen goes on
    /// with what it had.
    ///
    /// **Its first ones are short, and come quickly after each other,** until one is drawn to its end (`Next.Pace`).
    ///
    /// (The process that made the last one may be drawing it yet, for a minute, and says nothing. And if a system does not draw ahead at all, it gets
    /// one entry after the other: that too is a widget that moves.)
    /// - `keeps`: whether the widget can write its files at all. Where it cannot, nobody will ever know that one was drawn, and nothing comes sooner for it.
    public static func next(after last: DrawnFigureReceipt?, build: String, process: String, keeps: Bool = true, now: Date) -> Next {
        guard let last, last.build == build else { return Next(weight: .whole, since: now, pace: keeps ? .first : .usual, hasDrawn: false) }
        let since: Date = min(last.since, now)
        let hasDrawn: Bool = last.hadDrawn == true || last.isDrawnWhole
        let isDrawing: Bool = last.process == process && now.timeIntervalSince(last.made) < drawsFor
        let isNew: Bool = !hasDrawn && now < since.addingTimeInterval(newFor)
        let pace: Next.Pace = isNew ? .first : last.isDrawnWhole || isDrawing || last.weight == .oneEntry ? .usual : .soon
        if last.isDrawnWhole {
            // (What has been drawn once more was not too much when it was missed.)
            let missed: [DrawnFigureWeight] = last.missed.filter { $0 > last.weight }
            return Next(weight: min(last.weight.more, last.most), most: last.most, missed: missed, since: since, pace: pace, hasDrawn: hasDrawn)
        }
        guard !isDrawing else {
            return Next(weight: last.weight, most: last.most, missed: last.missed, since: since, pace: pace, hasDrawn: hasDrawn)
        }
        let isSecond: Bool = last.missed.contains(last.weight)
        return Next(
            weight: last.weight.less, most: isSecond && last.weight > .oneEntry ? last.weight.less : last.most,
            missed: isSecond ? last.missed : last.missed + [last.weight], since: since, pace: pace, hasDrawn: hasDrawn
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
