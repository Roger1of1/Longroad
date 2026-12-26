import ActionEngine
import Foundation
import Insights
import VitalsCore

/// The steps of a typical day (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (e)): one rule for
/// everyone who says them: the Steps page ("your usual day, 5,800 steps", and its words on the day's walk, `WalkReason` and
/// `SceneDayAdvice`), and the Home Screen widget ("5,800 steps a day, goal 8,000").
///
/// In AppCore because the rule needs both the action engine's numbers and the step series (Insights). Pure: it reads no store.
public enum TypicalSteps {

    /// A typical day as the action engine reckons it for the walk's length (`ActionParameterCalculator`): the median of the four weeks
    /// before `today`, from two weeks of days up, without the days no baseline counts (travel, days marked unwell). `steps`: the series of
    /// `MetricID.steps` over at least those days. nil with too few of them.
    public static func of(_ steps: MetricSeries?, today: LocalDay) -> Double? {
        typealias Rule = ActionConstants.Parameters
        let window: ClosedRange<LocalDay> = today.adding(days: -Rule.typicalStepsWindowDays)...today.adding(days: -1)
        let days: [Double] = (steps?.points ?? [])
            .filter { window.contains($0.day) && SeriesSummarizer.isComparable($0) }
            .compactMap(\.value)
            .filter(\.isFinite)
        return days.count >= Rule.typicalStepsMinimumDays ? DeterministicStats.median(days) : nil
    }

    /// The typical day beside the goal, where they are what gave a walk of `minutes` its length: in the first months the length is the
    /// same for everyone (`ActionConstants.Parameters.walkColdStartMinutes`), and a day that reaches the goal gives the shortest walk
    /// there is. nil then, and where the typical day or the age is not known.
    public static func behindWalk(minutes: Int, typical: Double?, ageYears: Double?) -> WalkSteps? {
        guard let typical, let ageYears,
              ActionParameterCalculator.walkMinutes(typicalSteps: typical, ageYears: ageYears) == minutes else { return nil }
        return WalkSteps(typical: typical, goal: ActionParameterCalculator.walkGoal(ageYears: ageYears))
    }
}
