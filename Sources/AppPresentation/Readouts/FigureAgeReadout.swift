import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The "Today's age" readout (the figure's daily age, phase 2, 11 November 2026; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §8): the age the picture draws today, a child's, a grown-up's or an
/// old-timer's day, with the one-line reason the morning's record gives. Pure.
///
/// - **The level** is the drawn snapshot's (`SceneParameters.figureAge`, the morning's recorded level, fixed for the day), so the
///   words never disagree with the picture. A preview chosen in a beta build's Settings changes the drawing only, never this.
/// - **The reason** is the record's (`FigureAgeShadow.reason`: the stand-out part in the level's direction, or the override): the
///   latest record by day whose level is the drawn one. No such record (a snapshot drawn before the record was read): the level
///   alone, with the level's plain line.
/// - **Waiting**: no snapshot, or a snapshot without a level (no record this morning, a sketched figure, body age's snapshot
///   from before phase 2): the entry says "Not set yet".
public struct FigureAgeReadout: Sendable, Equatable {

    public enum State: Sendable, Equatable {
        case reading(FigureAgeReadout)
        case waiting
    }

    /// The age drawn today.
    public let level: FigureAgeLevel
    /// Why, as the morning's record says (`DailyFigureAge.Reason`); `.usual` when there is no record to read it from.
    public let reason: DailyFigureAge.Reason

    public init(level: FigureAgeLevel, reason: DailyFigureAge.Reason) {
        self.level = level
        self.reason = reason
    }

    /// `drawn`: the snapshot the picture draws (nil while locked or before the first one); `records`: the stored records (any order).
    public static func make(drawn: SceneSnapshot?, records: [FigureAgeShadow]) -> State {
        guard let level = drawn?.base.figureAge else { return .waiting }
        return .reading(FigureAgeReadout(level: level, reason: todayRecord(level: level, records: records)?.reason ?? .usual))
    }

    /// The record the drawn level came from: the latest by day (then by recording time) whose level is `level`.
    public static func todayRecord(level: FigureAgeLevel, records: [FigureAgeShadow]) -> FigureAgeShadow? {
        latest(records).flatMap { $0.level == level ? $0 : nil }
    }

    /// The latest record by day, then by recording time.
    static func latest(_ records: [FigureAgeShadow]) -> FigureAgeShadow? {
        records.max { ($0.day, $0.recordedAt) < ($1.day, $1.recordedAt) }
    }

    /// The reason the line names: one the level can have (the rule never gives a child's day a late bedtime, nor a grown-up's day a
    /// stand-out part), else `.usual`.
    public var shownReason: DailyFigureAge.Reason {
        switch (level, reason) {
        case (.child, .nightHeart), (.child, .sleepLength), (.child, .movement): reason
        case (.middle, .travel): reason
        case (.old, .nightHeart), (.old, .sleepLength), (.old, .lateBedtime), (.old, .movement), (.old, .strain), (.old, .unwell): reason
        default: .usual
        }
    }
}

/// The "Today's age" page (phase 2): the reason, the three parts in plain words, the last seven days and one method sentence
/// (the app's copy). Pure; the app draws each day's head from the person's figure family at that day's level.
///
/// - **The parts** come from the record's weighted parts (`FigureAgeShadow.night`, `sleepLength` + `bedtime`, `movement`; each
///   already a share of the score, against the person's own usual): above `aboutBand` "better than your usual", below −`aboutBand`
///   "below your usual", between "about your usual"; a part the record has no reading for is left out. No numbers. A travel day
///   is not compared, so it shows none.
/// - **The week** is the seven days ending on today's record's day (else the latest record's, else `today`), each with its
///   recorded level or none, today marked. It reads records only: the backfill (`FigureAgeShadowLog.backfill`) has written the
///   missing ones before the page asks.
public struct FigureAgePage: Sendable, Equatable {

    /// How a part compared with the person's own usual.
    public enum Comparison: String, Sendable, Equatable, CaseIterable {
        case better
        case about
        case below
    }

    /// The three parts of the score, in the page's order.
    public enum PartKind: String, Sendable, Equatable, CaseIterable {
        /// Last night's heart.
        case heart
        /// Last night's sleep (length and bedtime).
        case sleep
        /// Yesterday's movement (steps).
        case movement
    }

    public struct Part: Sendable, Equatable {
        public let kind: PartKind
        public let comparison: Comparison

        public init(kind: PartKind, comparison: Comparison) {
            self.kind = kind
            self.comparison = comparison
        }
    }

    public struct Day: Sendable, Equatable {
        public let day: LocalDay
        /// The level recorded for that day; nil: none (no level that morning, or no settlement).
        public let level: FigureAgeLevel?
        public let isToday: Bool

        public init(day: LocalDay, level: FigureAgeLevel?, isToday: Bool) {
            self.day = day
            self.level = level
            self.isToday = isToday
        }
    }

    /// Weighted parts within ±0.1 of zero read as "about your usual": a part's share of the score, so 0.1 is about a quarter of a
    /// standard deviation of the night's heart at its full weight (product judgement, confidence low, like the rule's weights).
    public static let aboutBand = 0.1
    /// The strip's length: the last seven mornings.
    public static let weekDays = 7

    /// Today's readout; nil while there is no level.
    public let today: FigureAgeReadout?
    public let parts: [Part]
    public let week: [Day]

    public init(today: FigureAgeReadout?, parts: [Part], week: [Day]) {
        self.today = today
        self.parts = parts
        self.week = week
    }

    /// `drawn` is the snapshot the picture draws; `records` the stored records; `today` the local day now.
    public static func make(drawn: SceneSnapshot?, records: [FigureAgeShadow], today: LocalDay) -> FigureAgePage {
        let readout: FigureAgeReadout?
        let record: FigureAgeShadow?
        switch FigureAgeReadout.make(drawn: drawn, records: records) {
        case .reading(let value):
            readout = value
            record = FigureAgeReadout.todayRecord(level: value.level, records: records)
        case .waiting:
            readout = nil
            record = nil
        }
        let end: LocalDay = record?.day ?? FigureAgeReadout.latest(records)?.day ?? today
        return FigureAgePage(today: readout, parts: parts(record), week: week(records, endingOn: end))
    }

    /// The parts a record compares (none on a travel day, which is not compared).
    public static func parts(_ record: FigureAgeShadow?) -> [Part] {
        guard let record, record.reason != .travel else { return [] }
        let sleep: Double? = switch (record.sleepLength, record.bedtime) {
        case (nil, nil): nil
        case let (length, bedtime): (length ?? 0) + (bedtime ?? 0)
        }
        let values: [(PartKind, Double?)] = [(.heart, record.night), (.sleep, sleep), (.movement, record.movement)]
        return values.compactMap { kind, value in value.map { Part(kind: kind, comparison: comparison($0)) } }
    }

    /// One weighted part against the band.
    public static func comparison(_ value: Double) -> Comparison {
        if value > aboutBand { return .better }
        if value < -aboutBand { return .below }
        return .about
    }

    /// The seven days ending on `end`, oldest first, each with its recorded level (the earliest record per cycle; a day with two
    /// cycles takes the later one's).
    public static func week(_ records: [FigureAgeShadow], endingOn end: LocalDay) -> [Day] {
        var byDay: [LocalDay: FigureAgeShadow] = [:]
        for record in FigureAgeShadow.uniqueRecords(records) {
            if let known = byDay[record.day], known.recordedAt > record.recordedAt { continue }
            byDay[record.day] = record
        }
        return (0..<weekDays).reversed().map { back in
            let day = end.adding(days: -back)
            return Day(day: day, level: byDay[day]?.level, isToday: back == 0)
        }
    }
}
