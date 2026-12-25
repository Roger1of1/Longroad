import AgeEngine
import Foundation
import Insights

/// Body age as every place shows it (its page, the Notebook's card, the classic Home's entry, the sample): one number, how it
/// stands to the real age, or what it waits for (D-UI-25, 25 December 2026; plan of 24 December, section 3.5). Pure functions.
///
/// - **The number** (`point`) is the real age in whole years by the calendar (`UserProfileBuilder.ageYears`) plus the shown whole
///   difference Δ. Without a birthday there is only Δ, and it is shown with its sign.
/// - **The words** come from that shown difference, to the year (`comparison`): younger, older, the same. Until then they came
///   from the engine's `BodyAgePresentation`, which calls four years either way "on par with your peers" (D-UI-10 item 7,
///   R-P7-33): the page printed 37 beside a real age of 40 and said "on par". That class stays as it is in storage, reports and
///   exports.
/// - **No range is shown.** The interval is still worked out, stored and exported with the estimate (`BaselineAgeEstimate`,
///   `BodyAgeSummary`); D-UI-10 items 3 and 4 and A4 had it beside the number until then.
/// - **Which of the three** (`state`): the report's body age; without one the latest weekly estimate: what the person still needs
///   when it has no number (`Wait`), a settled number once the engine shows one, an early number while it calibrates (A10,
///   `EarlyBodyAgeEstimate`). Body age turned off is the caller's to hold back before this.
public struct BodyAgeFigures: Sendable, Equatable {

    /// The real age in whole years; nil: the birthday is not known.
    public let actualAge: Int?
    /// The shown whole difference in years (negative: the body age is the lower one).
    public let delta: Int
    /// The body age: the real age plus the difference; nil without a birthday.
    public let point: Int?
    /// The week the number is from ("Week of Oct 6").
    public let weekIndex: Int

    public init(actualAge: Int?, delta: Int, weekIndex: Int) {
        self.actualAge = actualAge
        self.delta = delta
        point = actualAge.map { $0 + delta }
        self.weekIndex = weekIndex
    }

    /// The body age in a day's report.
    public static func make(summary: BodyAgeSummary, actualAge: Int?) -> BodyAgeFigures {
        BodyAgeFigures(actualAge: actualAge, delta: summary.displayDelta, weekIndex: summary.weekIndex)
    }

    /// The weekly estimate once the engine shows a number for it (while there is no report yet; the same week's number as the
    /// report's); nil while it calibrates or has no whole number.
    public static func make(estimate: BaselineAgeEstimate, actualAge: Int?) -> BodyAgeFigures? {
        guard !estimate.isCalibrating, let displayed = estimate.displayedDelta else { return nil }
        return BodyAgeFigures(actualAge: actualAge, delta: displayed, weekIndex: estimate.weekIndex)
    }

    /// Half away from zero; a value that is not finite counts as 0 (the engine keeps the difference finite: this only guards).
    public static func rounded(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        return Int(value.rounded(.toNearestOrAwayFromZero))
    }

    // MARK: - How it stands to the real age

    /// The body age beside the real age, to the year: what the line under the number says (`ReadoutText.bodyAgeTitle`,
    /// `ReadoutText.bodyAgeLine`). The years are always positive.
    public enum Comparison: Sendable, Equatable {
        case younger(years: Int)
        case older(years: Int)
        case same
    }

    /// From the shown difference, so the words and the two numbers on the page always agree.
    public var comparison: Comparison {
        if delta < 0 { return .younger(years: -delta) }
        if delta > 0 { return .older(years: delta) }
        return .same
    }

    // MARK: - A number, an early number, or what is missing

    public enum State: Sendable, Equatable {
        /// A settled number.
        case released(BodyAgeFigures)
        /// An early number, while the engine still calibrates (A10): marked "Early" beside it.
        case early(EarlyBodyAgeEstimate)
        /// No number yet, and what it takes.
        case waiting(Wait)
    }

    /// Why there is no number: one text each, said in the number's place (`ReadoutText.bodyAgeWait`).
    public enum Wait: Sendable, Equatable, CaseIterable {
        /// Health gives no birthday or no sex. The engine needs both and does not run without them, so the number would never come,
        /// however many nights there are.
        case profile
        /// Not enough nights: wear the watch to sleep for a week.
        case nights
        /// No cardio fitness reading in the last 90 days: a few brisk walks outdoors. Without one the formula would give nearly
        /// everyone their own age back, so AgeEngine gives no number (3.7.1; plan, section 4.3).
        case cardioFitness
        /// Nothing read yet: the person's history is still being read (`state`), or the readouts are not there
        /// (`HomeReadouts.make`). Asking for a week of nights would be wrong to someone whose nights are on their way in.
        case notRead
    }

    /// `summary`: the body age in today's report. `latestEstimate`: the latest weekly estimate (`InsightsPort.latestAgeWeekly()`).
    /// `isReadingHistory`: the first read of the person's past nights is under way; what is missing then may be on its way in, so a
    /// wait is "not read yet". Without a report and an estimate the nights are not in yet. `needsProfile`: the birthday or the sex is
    /// not in Health; asked before the history, whose reading stands still for the want of them.
    public static func state(
        summary: BodyAgeSummary?, latestEstimate: BaselineAgeEstimate?, actualAge: Int?, isReadingHistory: Bool = false,
        needsProfile: Bool = false
    ) -> State {
        if let summary {
            return .released(make(summary: summary, actualAge: actualAge))
        }
        if let latestEstimate {
            if let released = make(estimate: latestEstimate, actualAge: actualAge) {
                return .released(released)
            }
            if let early = EarlyBodyAgeEstimate.make(estimate: latestEstimate, actualAge: actualAge) {
                return .early(early)
            }
        }
        guard !needsProfile else { return .waiting(.profile) }
        guard !isReadingHistory else { return .waiting(.notRead) }
        switch latestEstimate?.stillNeeds {
        case .cardioFitness: return .waiting(.cardioFitness)
        case .nights, nil: return .waiting(.nights)
        }
    }

    // MARK: - What makes it younger or older

    public enum Effect: Sendable, Equatable, CaseIterable {
        /// The signal lowers the body age (its years are below 0).
        case younger
        /// The signal raises it.
        case older
    }

    /// One signal that moves the number.
    public struct Factor: Sendable, Equatable {
        public let metric: AgeMetric
        public let effect: Effect

        public init(metric: AgeMetric, effect: Effect) {
            self.metric = metric
            self.effect = effect
        }
    }

    /// The signals that move the estimate, the biggest effect first; equal effects in `AgeMetric`'s order. Only what counts is
    /// listed: a signal without a reading, or without weight at this age (walking speed under 50), has no row (until 25 December
    /// 2026 it had one that said "Not counted"), and one exactly on its reference moves nothing.
    public static func factors(_ contributions: [MetricContribution]) -> [Factor] {
        let counted: [MetricContribution] = AgeMetric.allCases.compactMap { metric in
            contributions.first { contribution in
                contribution.metric == metric && !contribution.isGreyed && contribution.weight != 0 && contribution.years != 0
            }
        }
        // `sorted` keeps no order between equals, so the place in `AgeMetric.allCases` decides.
        let ranked = counted.enumerated().sorted { first, second in
            let sizes: (Double, Double) = (abs(first.element.years), abs(second.element.years))
            return sizes.0 == sizes.1 ? first.offset < second.offset : sizes.0 > sizes.1
        }
        return ranked.map { place in
            Factor(metric: place.element.metric, effect: place.element.years < 0 ? .younger : .older)
        }
    }
}
