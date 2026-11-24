import Foundation

/// What the first day holds for this person (UI plan lane 3, 21 November 2026; `docs/reviews/2026-11-21-ui-plan-first-day.md`):
/// whether the watch already holds a record of nights, whether the first picture can come today, and when the slope will follow the
/// person's own normal. One pure model for the onboarding's last page (`FinaleStep`), Home's first-run page (`FirstRunDetailPage`)
/// and Home's first-run line, so the three never contradict each other. Pure: the composition root's probe gives the facts
/// (`Inputs`, from `Ingestion.NightHistorySummary`) and the backfill's progress gives the reading (`ReadingInput`;
/// `FirstPictureOutlook+Ingestion.swift` maps both).
///
/// **Under-promise, never over-promise** (Roger: "用户要确定性"): the slope is promised to follow the person's own normal from
/// today only when every condition of a drawn band the nights can show holds (`Inputs.bandExpected`); otherwise a count of nights
/// is given while the gate is short, and no count once the gate is open but another condition is not met.
public enum FirstPictureOutlook: Sendable, Equatable {
    /// The probe has not answered yet (Health access not requested, the source lists not ready, the phone locked): today's page,
    /// its first stop saying that earlier nights are being looked for.
    case checking
    /// No scored night on record (no Apple Watch, access refused, a WHOOP night source, or a new watch): today's page.
    case noHistory
    /// The watch holds a record of nights.
    case history(History)

    public struct History: Sendable, Equatable {
        /// The scored nights on record, the latest one included ("19 nights so far").
        public let scoredNights: Int
        /// How far the reading of the history has come (the first stop when last night is on record).
        public let reading: Reading
        /// The second stop.
        public let second: SecondStop
        /// The latest night ended within `lastNightWindow` of now: the first picture can come today. False: none from last
        /// night, the first picture comes after tonight ("Your first picture arrives tomorrow").
        public let hasLastNight: Bool

        public init(scoredNights: Int, reading: Reading, second: SecondStop, hasLastNight: Bool) {
            self.scoredNights = scoredNights
            self.reading = reading
            self.second = second
            self.hasLastNight = hasLastNight
        }
    }

    public enum Reading: Sendable, Equatable {
        /// Reading the last 90 days; `fill` is the backfill's rule (0...1, `BackfillFill`).
        case inProgress(fill: Double)
        /// Read ("Your last 90 days are read."): waiting for its one replay at Get started, completed, or not needed.
        case done
    }

    public enum SecondStop: Sendable, Equatable {
        /// Every condition of a drawn band holds for the latest night's day: "From today, the slope follows your own normal".
        case ownNormal
        /// The gate needs this many more worn, scored nights (at least 1): "After n more nights".
        case nightsToGo(Int)
        /// The gate is open, but another condition is not met (too few nights with HRV, a new watch): no count is promised.
        case whenEnough
    }

    /// What the reading has done (`FirstPictureOutlook+Ingestion.swift` maps the backfill's phase).
    public enum ReadingInput: Sendable, Equatable {
        /// Not started (nothing decided yet, or a gate that holds pipelines): reading at 0.
        case notStarted
        case inProgress(fill: Double)
        /// At the replay, completed, or not needed.
        case done
    }

    /// The probe's facts (`NightHistorySummary` in Ingestion, as plain values).
    public struct Inputs: Sendable, Equatable {
        public let nightsFound: Int
        public let scoredNightsBeforeLatest: Int
        public let latestNightScored: Bool
        public let latestNightEnd: Date?
        public let bandExpected: Bool

        public init(nightsFound: Int, scoredNightsBeforeLatest: Int, latestNightScored: Bool, latestNightEnd: Date?, bandExpected: Bool) {
            self.nightsFound = nightsFound
            self.scoredNightsBeforeLatest = scoredNightsBeforeLatest
            self.latestNightScored = latestNightScored
            self.latestNightEnd = latestNightEnd
            self.bandExpected = bandExpected
        }
    }

    /// How long after its end the latest night still counts as last night (20 hours): a night that ended this morning, read at
    /// any time until late tonight. Older, the first picture waits for tonight's night (decided in this lane; the settlement's own
    /// rule for a stale night is not reproduced here, so this errs towards "tomorrow").
    public static let lastNightWindow: TimeInterval = 20 * 3600

    /// The outlook from the probe's facts (`inputs`; nil: the probe has not answered), the reading, now, and the band's gate
    /// (`needed`: `EngineParameters.SWC.establishmentWindowCycles`, 28; `FirstPictureOutlook+Ingestion.swift` passes it).
    ///
    /// `nightsToGo = max(1, needed − scoredNightsBeforeLatest − (latestNightScored ? 1 : 0) + 1)`: the band is first drawn on the
    /// morning after the night that makes `needed` scored nights before it. 19 nights so far, the latest scored: 18 before it, so
    /// the gate counts 19 tomorrow and 28 after 9 more nights, and that morning is the 10th: "After 10 more nights".
    public static func make(_ inputs: Inputs?, reading: ReadingInput, now: Date, needed: Int) -> FirstPictureOutlook {
        guard let inputs else { return .checking }
        let latest: Int = inputs.latestNightScored ? 1 : 0
        let scoredNights: Int = inputs.scoredNightsBeforeLatest + latest
        guard inputs.nightsFound > 0, scoredNights > 0 else { return .noHistory }
        let second: SecondStop
        if inputs.bandExpected {
            second = .ownNormal
        } else if inputs.scoredNightsBeforeLatest < needed {
            second = .nightsToGo(max(1, needed - inputs.scoredNightsBeforeLatest - latest + 1))
        } else {
            second = .whenEnough
        }
        let hasLastNight: Bool = inputs.latestNightEnd.map { end in
            now.timeIntervalSince(end) <= lastNightWindow
        } ?? false
        let readingState: Reading
        switch reading {
        case .notStarted: readingState = .inProgress(fill: 0)
        case .inProgress(let fill): readingState = .inProgress(fill: min(max(fill, 0), 1))
        case .done: readingState = .done
        }
        return .history(History(scoredNights: scoredNights, reading: readingState, second: second, hasLastNight: hasLastNight))
    }

    /// The history, if any.
    public var history: History? {
        if case .history(let history) = self { return history }
        return nil
    }

    /// The first picture can come today: a history with last night on record.
    public var picturesToday: Bool {
        history?.hasLastNight == true
    }

    /// Nothing more to wait for on the last page: no history, or a history whose first stop no longer changes (read, or no last
    /// night on record, where the first stop is tomorrow's). Checking and a reading in progress are not settled.
    public var isSettled: Bool {
        switch self {
        case .checking:
            return false
        case .noHistory:
            return true
        case .history(let history):
            return history.reading == .done || !history.hasLastNight
        }
    }
}
