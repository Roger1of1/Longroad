import Foundation

/// The figure's current-energy reading (LP4 design §4–§5, `docs/plans/2026-10-22-lp4-scene-axes-design.md`; LP4-D10 as changed by
/// Roger on 30 October 2026). Pure and deterministic: the result depends only on the values passed in, never on their order, and
/// the policy reads no clock and no calendar (the horizon arrives as a value).
///
/// **Reported** (LP4-D1–D5, D15). A report is a candidate at `now` when `availableAt ≤ now`, `observedAt ≤ now`, its value is 1…5 and
/// its question version is the one the band mapping covers. Candidates are sorted by (`observedAt`, `recordID`); one followed by a
/// newer candidate at most `correctionWindow` (5 min) later is a correction and is dropped. A candidate is valid while
/// `now < expiresAt`, `expiresAt = min(observedAt + validity (3 h), the first known sleep start strictly after observedAt, horizon)`.
/// Known sleep starts are those of recorded episodes (`end <= now`), so a sleep cuts a report only from the first recompose after
/// its record exists; the horizon is the end of the current scene day (`SceneHorizon.after`). Older reports never outlast newer ones
/// (all three cuts are monotone in `observedAt`), so the newest candidate decides: valid → `.reported`.
///
/// **Predicted** (LP4-D10, 30 October 2026). Otherwise, under the `.predicted` fallback, the reading is the predicted band at `now`
/// from `predicted`, the spirit timeline the same forecast inputs and personal parameters give on the sky's grid
/// (`predictedTimeline`, rules in `SceneConstants.Scene.CurrentEnergy.drainedThetaOffset`). `observedAt` is when that band began,
/// `expiresAt` the next predicted change, cut by the horizon (nil when neither exists: the band holds). `noReport` says whether a
/// candidate existed (`.expired`, with `lastReportAt`) or not (`.notReported`). Before the timeline's first point, or with an empty
/// timeline (no forecast: the sky is blank too), there is no prediction.
///
/// **Unknown**: no valid report and no prediction, or the `.unknown` fallback. The picture draws the Steady vector.
public enum CurrentEnergyPolicy {

    /// What spirit shows when no report is valid (LP4-D10).
    public enum Fallback: String, Sendable, Codable, CaseIterable {
        /// Predicted from the body (the two-process forecast), marked `.predicted`.
        case predicted
        /// Unknown: neutral picture, "not noted" in text (the design's original recommendation).
        case unknown
    }

    /// Roger, 30 October 2026: predicted. Changing this one line to `.unknown` restores the design's original LP4-D10 default.
    public static let fallback: Fallback = .predicted

    private typealias Rules = SceneConstants.Scene.CurrentEnergy

    // MARK: - Reading

    /// The reading at `now` (type comment). `fallback` defaults to the build's `fallback`; tests pass both.
    public static func reading(
        reports: [CurrentEnergyReport],
        knownSleepStarts: [Date],
        horizon: Date?,
        predicted: [SpiritTransition],
        now: Date,
        fallback: Fallback = CurrentEnergyPolicy.fallback
    ) -> SpiritReading {
        let candidates = candidates(reports, at: now)
        if let newest = candidates.last {
            let expiry = expiresAt(newest, knownSleepStarts: knownSleepStarts, horizon: horizon)
            if now < expiry, let band = newest.band {
                return SpiritReading(source: .reported, band: band, value: newest.value, observedAt: newest.observedAt, expiresAt: expiry)
            }
        }
        let noReport: SpiritReading.NoReport = candidates.isEmpty ? .notReported : .expired
        let lastReportAt = candidates.last?.observedAt
        if fallback == .predicted, let prediction = prediction(predicted, at: now, horizon: horizon) {
            return SpiritReading(
                source: .predicted, band: prediction.band, observedAt: prediction.since, expiresAt: prediction.until,
                noReport: noReport, lastReportAt: lastReportAt
            )
        }
        return SpiritReading(source: .unknown, noReport: noReport, lastReportAt: lastReportAt)
    }

    /// The candidates at `now` (type comment), corrections dropped, oldest first.
    public static func candidates(_ reports: [CurrentEnergyReport], at now: Date) -> [CurrentEnergyReport] {
        let usable = reports
            .filter { $0.availableAt <= now && $0.observedAt <= now && $0.band != nil }
            .sorted(by: CurrentEnergyReport.isEarlier)
        return withoutCorrections(usable)
    }

    /// Drops every report followed by a newer one at most `correctionWindow` later (LP4-D15). `sorted` must be in policy order.
    static func withoutCorrections(_ sorted: [CurrentEnergyReport]) -> [CurrentEnergyReport] {
        sorted.indices.compactMap { index in
            let next = sorted.index(after: index)
            if next < sorted.endIndex, sorted[next].observedAt.timeIntervalSince(sorted[index].observedAt) <= Rules.correctionWindow {
                return nil
            }
            return sorted[index]
        }
    }

    /// `min(observedAt + validity, first known sleep start strictly after observedAt, horizon)` (LP4-D2, D4).
    public static func expiresAt(_ report: CurrentEnergyReport, knownSleepStarts: [Date], horizon: Date?) -> Date {
        var expiry = report.observedAt.addingTimeInterval(Rules.validity)
        if let sleep = knownSleepStarts.filter({ $0 > report.observedAt }).min(), sleep < expiry {
            expiry = sleep
        }
        if let horizon, horizon < expiry {
            expiry = horizon
        }
        return expiry
    }

    // MARK: - Prediction

    /// The predicted band at `now`: the last change at or before `now`, when it began, and the next change (cut by the horizon).
    static func prediction(
        _ transitions: [SpiritTransition], at now: Date, horizon: Date?
    ) -> (band: SpiritBand, since: Date, until: Date?)? {
        let changes = normalized(transitions)
        guard let index = changes.lastIndex(where: { $0.at <= now }) else { return nil }
        let next = changes.index(after: index) < changes.endIndex ? changes[changes.index(after: index)].at : nil
        let until: Date? = switch (next, horizon) {
        case let (next?, horizon?): Swift.min(next, horizon)
        case let (next?, nil): next
        case let (nil, horizon?): horizon
        case (nil, nil): nil
        }
        return (changes[index].band, changes[index].at, until)
    }

    /// Sorted by time; a point that repeats the previous band is not a change and is dropped (so `since` is when the band began).
    /// Two points at the same instant keep the deeper band (an order-independent choice; the builder never produces them).
    static func normalized(_ transitions: [SpiritTransition]) -> [SpiritTransition] {
        let sorted = transitions.sorted { lhs, rhs in
            lhs.at != rhs.at ? lhs.at < rhs.at : lhs.band.depth < rhs.band.depth
        }
        var changes: [SpiritTransition] = []
        for transition in sorted {
            if let last = changes.last, last.at == transition.at {
                changes.removeLast()
            }
            if changes.last?.band != transition.band {
                changes.append(transition)
            }
        }
        return changes
    }

    /// The predicted spirit timeline from `start` to `end` (inclusive) on the sky's 5-minute grid (`SceneConstants.Forecast
    /// .timelineStep`), state carried from `start` like the sky's rain; only changes are returned (the first point always). Call it
    /// with the sky's window and inputs (`WeatherForecaster.timeline(from: wakeTime, …)`) so both read the same R at the same
    /// instants: then the trough holds exactly when the sky rains, and a clear sky implies high spirit (`SpiritTimelineTests`).
    /// `end < start` → empty.
    public static func predictedTimeline(
        from start: Date, until end: Date, inputs: ForecastInputs, parameters: ForecastParameters
    ) -> [SpiritTransition] {
        guard end >= start else { return [] }
        let step = SceneConstants.Forecast.timelineStep
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: parameters)
        let evaluator = TwoProcessModel.Evaluator(inputs: inputs, s0: s0, parameters: parameters)
        var transitions: [SpiritTransition] = []
        var previous: SpiritBand?
        var index = 0
        var t = start
        while t <= end {
            let band = classify(resistance: evaluator.resistance(at: t), previous: previous, parameters: parameters)
            if band != previous {
                transitions.append(SpiritTransition(at: t, band: band))
            }
            previous = band
            index += 1
            t = start.addingTimeInterval(Double(index) * step)
        }
        return transitions
    }

    /// The band rule for one grid point (`SceneConstants.Scene.CurrentEnergy.drainedThetaOffset` table). `previous` is the band of the
    /// grid point before (nil at the first point: no memory, as the sky starts without one).
    public static func classify(resistance r: Double, previous: SpiritBand?, parameters: ForecastParameters) -> SpiritBand {
        let theta = parameters.theta
        let h = parameters.hysteresis
        let wasInTrough = previous == .low || previous == .drained
        let inTrough = wasInTrough ? r >= theta - h : r >= theta + h
        if inTrough {
            let drainedTheta = theta + Rules.drainedThetaOffset
            let isDrained = previous == .drained ? r >= drainedTheta - h : r >= drainedTheta + h
            return isDrained ? .drained : .low
        }
        return r < theta - h ? .high : .steady
    }
}
