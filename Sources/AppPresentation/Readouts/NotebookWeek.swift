import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The Notebook hub's "Last 7 days" ledger (product v3; the tab was "This week" until 21 November 2026, review A-19): the last seven days, today last, one row for each reading that has data.
/// Pure; it computes nothing the engine does not: recovery is each day's report's displayed tier, sleep and steps are the
/// series' own values, and the person's usual is the series' own summary (`SeriesSummary.previousFourWeekMean`, the four weeks
/// before the latest week). The figure's row (each day's head) is the figure-age page's week (`FigureAgePage.week`), set in
/// the columns by `people(_:)`.
///
/// - **A row with no data is left out** (`sleep` / `steps` nil; `recovery` empty when no day has a tier). A day without a value
///   inside a row that has others is `nil` (the view shows the notebook's dash).
/// - **Normalised for drawing**: bars are `value / scale` in 0...1 where `scale` is the larger of the row's biggest value and its
///   usual, so the dashed line and every bar fit one box from a common zero.
public struct NotebookWeek: Sendable, Equatable {

    /// The ledger's length: the last seven days.
    public static let dayCount = 7
    /// Days of series read for the usual: the latest week plus the four before it, with a day to spare.
    public static let usualLookbackDays = 35

    public struct Day: Sendable, Equatable {
        public let day: LocalDay
        public let isToday: Bool

        public init(day: LocalDay, isToday: Bool) {
            self.day = day
            self.isToday = isToday
        }
    }

    /// One row of bars (sleep in hours, steps in steps).
    public struct Bars: Sendable, Equatable {
        /// The stored values, one per day (oldest first); nil: none that day.
        public let values: [Double?]
        /// The values over `scale`, 0...1; nil where there is no value.
        public let normalised: [Double?]
        /// The person's usual in the same unit; nil when the engine has none.
        public let usual: Double?
        /// The usual over `scale`, 0...1.
        public let usualNormalised: Double?

        public init(values: [Double?], usual: Double?) {
            self.values = values
            self.usual = usual
            let present: [Double] = values.compactMap { $0 } + (usual.map { [$0] } ?? [])
            let scale: Double = present.max() ?? 0
            if scale > 0 {
                normalised = values.map { value in value.map { max(0, $0) / scale } }
                usualNormalised = usual.map { max(0, $0) / scale }
            } else {
                normalised = values.map { value in value.map { _ in 0.0 } }
                usualNormalised = usual.map { _ in 0.0 }
            }
        }
    }

    /// The seven days, oldest first, today last.
    public let days: [Day]
    /// Each day's displayed slope (oldest first); nil: not assessed that day. Empty when no day has one.
    public let recovery: [SlopeTier?]
    public let sleep: Bars?
    public let steps: Bars?

    public init(days: [Day], recovery: [SlopeTier?], sleep: Bars?, steps: Bars?) {
        self.days = days
        self.recovery = recovery
        self.sleep = sleep
        self.steps = steps
    }

    /// The person in each column (oldest first, today last): what was recorded for the night before that day, or a day with nothing
    /// recorded. A figure-age record is keyed by its night's anchor day (`FigureAgePage.Day.day`), as the sleep row's nights are,
    /// and a column is the day the person woke (21 November 2026: matched day for day, every head stood a column early and
    /// today's column showed the dash).
    public func people(_ heads: [FigureAgePage.Day]) -> [FigureAgePage.Day] {
        days.map { column in
            let night: LocalDay = column.day.adding(days: -1)
            return heads.first { $0.day == night } ?? FigureAgePage.Day(day: night, recorded: nil, isToday: column.isToday)
        }
    }

    /// No row at all (the ledger has nothing to show besides the figure's heads).
    public var isEmpty: Bool {
        recovery.isEmpty && sleep == nil && steps == nil
    }

    /// The seven days ending on `today`.
    public static func days(endingOn today: LocalDay) -> [Day] {
        (0..<dayCount).map { index in
            let back: Int = dayCount - 1 - index
            return Day(day: today.adding(days: -back), isToday: back == 0)
        }
    }

    /// The days of series each row reads: a night series is keyed by the night's anchor day (the evening it began), so the
    /// sleep read for a column is the night before it and ends yesterday; steps are keyed by their own day and end today.
    public static func sleepRange(today: LocalDay) -> ClosedRange<LocalDay> {
        today.adding(days: -usualLookbackDays - 1)...today.adding(days: -1)
    }

    public static func stepsRange(today: LocalDay) -> ClosedRange<LocalDay> {
        today.adding(days: -usualLookbackDays)...today
    }

    /// `tiers`: the displayed slope of each day that has an assessed report, keyed by the day the person woke (`TodayReport.wakeDay`);
    /// `sleep`: the night series over `sleepRange` (a column shows the night before it), `steps`: the series over `stepsRange`.
    public static func make(today: LocalDay, tiers: [LocalDay: SlopeTier], sleep: MetricSeries?, steps: MetricSeries?) -> NotebookWeek {
        let days: [Day] = days(endingOn: today)
        let recovery: [SlopeTier?] = days.map { tiers[$0.day] }
        return NotebookWeek(
            days: days,
            recovery: recovery.contains { $0 != nil } ? recovery : [],
            sleep: bars(sleep, days: days, dayOffset: -1),
            steps: bars(steps, days: days, dayOffset: 0)
        )
    }

    /// A row's bars from its series; nil when none of the seven days has a value.
    private static func bars(_ series: MetricSeries?, days: [Day], dayOffset: Int) -> Bars? {
        guard let series else { return nil }
        var byDay: [LocalDay: Double] = [:]
        for point in series.points {
            if let value = point.value, value.isFinite { byDay[point.day] = value }
        }
        let values: [Double?] = days.map { byDay[$0.day.adding(days: dayOffset)] }
        guard values.contains(where: { $0 != nil }) else { return nil }
        return Bars(values: values, usual: usual(series))
    }

    /// The person's usual: the series' own summary; nil when the engine has none. Home's fact about last night's sleep reads the
    /// same one (`HomeUsuals`), so the two never print different usuals.
    public static func usual(_ series: MetricSeries?) -> Double? {
        series?.summary.previousFourWeekMean.flatMap { mean in mean.isFinite && mean > 0 ? mean : nil }
    }
}
