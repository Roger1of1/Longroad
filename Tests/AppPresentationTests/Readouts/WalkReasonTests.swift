import ActionEngine
import AppPresentation
import Insights
import Testing
import VitalsCore

/// Where the length of the day's walk comes from, as the Steps page says it (D-UI-25, 25 December 2026; the plan's 3.13 b).
struct WalkReasonTests {

    private static func reason(_ minutes: Double?, steps: Double?, age: Int? = 34, id: ActionID = .walk) -> WalkReason? {
        let fact = ActionLineFact(actionKey: id.rawValue, variant: 0, sourceKey: nil, parameter: minutes, basisDays: nil)
        return WalkReason.make(action: fact, typicalSteps: steps, ageYears: age)
    }

    @Test("The walk closes the gap between the usual day and the goal, or, where it is as long as a walk gets, brings the two closer")
    func gap() throws {
        let closes = try #require(Self.reason(25, steps: 5_640))
        #expect(closes.minutes == 25 && closes.steps.typical == 5_600 && closes.steps.goal == 8_000 && closes.reachesGoal)
        let closer = try #require(Self.reason(45, steps: 1_210))
        #expect(closer.minutes == 45 && closer.steps.typical == 1_200 && closer.steps.goal == 8_000 && !closer.reachesGoal)
        // From sixty on the goal is 6,000.
        let older = try #require(Self.reason(20, steps: 4_050, age: 64))
        #expect(older.steps.goal == 6_000 && older.reachesGoal)
    }

    @Test("Nothing is claimed where the steps did not give the walk its length")
    func silent() {
        #expect(Self.reason(20, steps: 5_640) == nil, "a walk of another length than these steps give (the first months, another day's)")
        #expect(Self.reason(15, steps: 8_340) == nil, "a day that reaches the goal has no gap")
        #expect(Self.reason(25, steps: nil) == nil && Self.reason(25, steps: 5_640, age: nil) == nil && Self.reason(nil, steps: 5_640) == nil)
        #expect(Self.reason(25, steps: 5_640, id: .easyDay) == nil)
        #expect(WalkReason.make(action: nil, typicalSteps: 5_640, ageYears: 34) == nil)
    }

    @Test("A walk of every length the engine gives reaches the goal, but for the longest")
    func onlyTheLongestFallsShort() throws {
        for steps in stride(from: 500.0, through: 7_900, by: 100) {
            let minutes: Int = ActionParameterCalculator.walkMinutes(typicalSteps: steps, ageYears: 34)
            let reason = try #require(Self.reason(Double(minutes), steps: steps), "\(steps) steps")
            #expect(reason.reachesGoal || minutes == ActionConstants.Parameters.walkMinutesRange.upperBound, "\(steps) steps, \(minutes) min")
        }
    }
}
