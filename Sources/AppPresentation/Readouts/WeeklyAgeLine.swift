import Foundation
import Insights

/// The body-age page's chart in numbers (D-UI-25, 25 December 2026; plan of 24 December, section 3.5): one line through the
/// weekly body ages and one dashed line at the real age, nothing else. Pure, so that what the page draws is tested without a
/// screen; `WeeklyAgeChart` draws it.
///
/// - A week's body age is the real age plus the whole difference shown that week, so the line ends at the number on the page.
/// - Without a birthday there is no real age to draw it beside, and one week is a dot that the number above says already:
///   no line then, and the page leaves the chart out.
/// - Until then the chart also had each week's likely range, as a hatched band with a legend of its own.
public struct WeeklyAgeLine: Sendable, Equatable {

    /// One week on the line.
    public struct Week: Sendable, Equatable {
        public let day: LocalDay
        /// The body age in whole years.
        public let years: Int

        public init(day: LocalDay, years: Int) {
            self.day = day
            self.years = years
        }
    }

    /// The fewest weeks that make a line.
    public static let fewestWeeks = 2

    /// In the order of time, at least `fewestWeeks`.
    public let weeks: [Week]
    /// Where the dashed line stands.
    public let actualAge: Int
    /// Earlier weeks of the window had a number from an older formula and are left out, so the page says that the line begins with
    /// this one. False for everybody who has only had this formula: to them the line begins where their numbers begin.
    public let beginsWithNewFormula: Bool
    /// The years from the chart's foot to its top: the weeks and the dashed line, with a quarter of their spread over and under
    /// them. That keeps the dashed line a sixth of the plot away from its edge at the least, the room its words take there.
    public let domain: ClosedRange<Double>

    /// The weekly series (`InsightsPort.series(.bodyAge, days:)`: the difference shown each week; weeks without one are left out).
    public static func make(series: MetricSeries?, actualAge: Int?) -> WeeklyAgeLine? {
        guard let actualAge, let series else { return nil }
        let weeks: [Week] = series.points.compactMap { point in
            point.value.map { difference in Week(day: point.day, years: actualAge + BodyAgeFigures.rounded(difference)) }
        }
        let values: [Double] = weeks.map { week in Double(week.years) } + [Double(actualAge)]
        guard weeks.count >= fewestWeeks, let domain = ChartScale.paddedDomain(values, padding: 0.25, minimumSpan: 6) else { return nil }
        return WeeklyAgeLine(weeks: weeks, actualAge: actualAge, beginsWithNewFormula: isMarkedNew(series), domain: domain)
    }

    /// The new formula has one week so far and an older one had weeks before it. The number may have jumped, on any day of the week,
    /// and there is no line yet to say where it begins: the page says so under the number.
    public static func isFirstWeekOfNewFormula(_ series: MetricSeries?) -> Bool {
        guard let series, isMarkedNew(series) else { return false }
        let weeks: Int = series.points.filter { point in point.value != nil }.count
        return weeks < fewestWeeks
    }

    private static func isMarkedNew(_ series: MetricSeries) -> Bool {
        series.annotations.contains { annotation in annotation.kind == .formulaChange }
    }

    /// How far along the line a week stands, 0 the first and 1 the last, by its day: a week without a number leaves its gap.
    public func place(of week: Week) -> Double {
        guard let first = weeks.first?.day.dayNumber, let last = weeks.last?.day.dayNumber, last > first else { return 0 }
        return Double(week.day.dayNumber - first) / Double(last - first)
    }

    /// The dashed line's words stand at its start, on the side where the body age leaves them more room: over the dashed line,
    /// or under it when the body age runs over it. The weeks in the first half of the plot decide, as far as the words can reach.
    public var wordsGoUnder: Bool {
        let gaps: [Int] = weeks.filter { week in place(of: week) <= 0.5 }.map { week in week.years - actualAge }
        guard let lowest = gaps.min(), let highest = gaps.max() else { return false }
        let roomOver: Int = -highest
        let roomUnder: Int = lowest
        return roomUnder > roomOver
    }
}
