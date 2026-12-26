import ActionEngine
import Foundation
import VitalsCore

/// The Steps page (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Pure.
public enum StepsPage {

    /// What the day has besides its steps.
    public struct Day: Sendable, Equatable {
        /// The person's steps for a day (`goal(ageYears:)`); nil while their age is not known.
        public let goal: Int?
        /// What Home's sentence asks for now (`SceneParameters.advice`).
        public let advice: DayAdvice?
        /// Where today comes to with the walk Home asks for (`SceneDayAdvice.stepsWithWalk`); nil where it is not known. The page says only
        /// whether that reaches the goal.
        public let withWalk: Int?
        /// Home says that yesterday's walk is worth keeping up ("Good walk. Same today").
        public let walkIsKeptUp: Bool
        public let call: DayCall
        public let isEvening: Bool

        public init(goal: Int?, advice: DayAdvice?, withWalk: Int?, walkIsKeptUp: Bool, call: DayCall, isEvening: Bool) {
            self.goal = goal
            self.advice = advice
            self.withWalk = withWalk
            self.walkIsKeptUp = walkIsKeptUp
            self.call = call
            self.isEvening = isEvening
        }
    }

    /// The goal the walk is measured against: one rule with the action engine's (8,000, and 6,000 from sixty).
    public static func goal(ageYears: Int?) -> Int? {
        ageYears.map { Int(ActionParameterCalculator.walkGoal(ageYears: Double($0)).rounded()) }
    }

    public static func answer(road: RoadReadout.State, day: Day) -> PageAnswer {
        guard case .reading(let today) = road else {
            return PageAnswer(
                headline: CatalogLine("detail.road.answer.none"), line: CatalogLine("detail.road.wait.line"),
                advice: CatalogLine("detail.road.do.access")
            ).yielding(to: day.call)
        }
        return PageAnswer(headline: headline(today.steps), line: line(today, goal: day.goal), advice: advice(today, day: day))
            .yielding(to: day.call)
    }

    private static func headline(_ steps: Int) -> CatalogLine {
        switch steps {
        case 0: CatalogLine("detail.road.answer.none")
        case 1: CatalogLine("detail.road.answer.one")
        default: CatalogLine("detail.road.answer \(CatalogLine.text)", .count(steps))
        }
    }

    /// Where today is heading, as far as it can be said (`RoadReadout.byBedtime`), and the goal, whichever of the two there is.
    private static func line(_ today: RoadReadout, goal: Int?) -> CatalogLine? {
        switch (today.byBedtime, goal) {
        case (let heading?, let goal?):
            CatalogLine("detail.road.line \(CatalogLine.text) \(CatalogLine.text)", .count(heading), .count(goal))
        case (let heading?, nil): CatalogLine("detail.road.line.pace \(CatalogLine.text)", .count(heading))
        case (nil, let goal?): CatalogLine("detail.road.line.goal \(CatalogLine.text)", .count(goal))
        case (nil, nil): nil
        }
    }

    /// The same on its card in Details, short enough for one line: "About 4,900 by bedtime, goal 8,000".
    public static func cardLine(_ today: RoadReadout, goal: Int?) -> CatalogLine? {
        guard let heading = today.byBedtime, let goal else { return line(today, goal: goal) }
        return CatalogLine("home.notebook.steps.line \(CatalogLine.text) \(CatalogLine.text)", .count(heading), .count(goal))
    }

    // MARK: The bar

    /// The page's one drawing: a plain bar towards the goal, filled as far as today has come, with a mark where the day is heading. Both are
    /// shares of its length, which ends at the goal, or past it where the day leads further.
    public struct Bar: Sendable, Equatable {
        public let steps: Double
        /// Nil: nothing says where the day is heading, or it is heading no further than it has come (`RoadReadout.byBedtime`).
        public let heading: Double?
        public let goal: Double

        public init(steps: Double, heading: Double?, goal: Double) {
            self.steps = steps
            self.heading = heading
            self.goal = goal
        }
    }

    /// Nil without a goal: a bar towards nothing says nothing.
    public static func bar(_ today: RoadReadout, goal: Int?) -> Bar? {
        guard let goal, goal > 0 else { return nil }
        let end = Double(max(goal, today.byBedtime ?? today.steps))
        return Bar(steps: Double(max(today.steps, 0)) / end, heading: today.byBedtime.map { Double($0) / end }, goal: Double(goal) / end)
    }

    // MARK: What to do

    /// Home's walk where it asks for one, with what it adds, or that it reaches the goal, where the day would not get there without it: a
    /// total ("today comes to about 7,400") beside "About 4,900 by bedtime" was a sum the first people who read it did not believe
    /// (25 December 2026). An easy day asks for no steps, but for the one after a short or a late night, when walking does no harm.
    /// Otherwise what is left to do for the goal: nothing, more of the same, or a walk; late in the evening the day is simply over.
    private static func advice(_ today: RoadReadout, day: Day) -> CatalogLine {
        // The pace as it is, also where the page does not give its number.
        let heading: Int = max(today.heading ?? 0, today.steps)
        if case .walk(let minutes) = day.advice {
            if let goal = day.goal, let total = day.withWalk, total >= goal, heading < goal {
                return CatalogLine("detail.road.do.walk.goal \(CatalogLine.number)", .count(minutes))
            }
            return CatalogLine("detail.road.do.walk.adds \(CatalogLine.number) \(CatalogLine.text)", .count(minutes), .count(steps(walking: minutes)))
        }
        if case .easy(let reason) = day.call, reason != .offDay { return CatalogLine("detail.road.do.easy") }
        if let bedtime = day.call.bedSentence { return bedtime }
        guard let goal = day.goal else { return CatalogLine(day.isEvening ? "detail.road.do.over" : "detail.road.do.any") }
        if today.steps >= goal { return CatalogLine("detail.road.do.reached") }
        if day.walkIsKeptUp { return CatalogLine("detail.road.do.keepUp") }
        if heading >= goal { return CatalogLine("detail.road.do.onPace") }
        return CatalogLine(day.isEvening ? "detail.road.do.over" : "detail.road.do.closer")
    }

    /// The steps in a walk of `minutes`, by the pace its length was worked out with (`ActionConstants.Parameters.walkStepsPerMinute`).
    public static func steps(walking minutes: Int) -> Int {
        Int((Double(minutes) * ActionConstants.Parameters.walkStepsPerMinute).rounded())
    }
}
